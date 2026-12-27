#include "MachineGunNest.h"

#include "PrototypeCharacter.h"
#include "PrototypeColors.h"
#include "PrototypeGameMode.h"
#include "Components/StaticMeshComponent.h"
#include "DrawDebugHelpers.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "GameFramework/DamageType.h"
#include "Kismet/GameplayStatics.h"
#include "TimerManager.h"
#include "UObject/ConstructorHelpers.h"

AMachineGunNest::AMachineGunNest()
{
    Mesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("NestTarget"));
    SetRootComponent(Mesh);
    static ConstructorHelpers::FObjectFinder<UStaticMesh> Cube(TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (Cube.Succeeded())
    {
        Mesh->SetStaticMesh(Cube.Object);
    }
    Mesh->SetMobility(EComponentMobility::Movable);
    Mesh->SetWorldScale3D(FVector(0.8f, 0.8f, 1.7f));
    Mesh->SetCollisionProfileName(TEXT("BlockAll"));
}

void AMachineGunNest::BeginPlay()
{
    Super::BeginPlay();
    ApplyPrototypeColor(Mesh, FLinearColor(0.6f, 0.05f, 0.03f));
    GetWorldTimerManager().SetTimer(FireTimer, this, &AMachineGunNest::FireAtPlayer, 0.25f, true, 1.5f);
}

void AMachineGunNest::FireAtPlayer()
{
    APrototypeCharacter* Player = Cast<APrototypeCharacter>(UGameplayStatics::GetPlayerCharacter(this, 0));
    if (!Player || !Player->IsAlive())
    {
        return;
    }

    const FVector Start = GetActorLocation() + FVector(0.0f, 0.0f, 40.0f);
    const FVector End = Player->GetActorLocation() + FVector(0.0f, 0.0f, 55.0f);
    if (FVector::DistSquared(Start, End) > FMath::Square(2200.0f))
    {
        return;
    }

    // La cápsula del jugador ignora Visibility, así que cualquier impacto distinto del jugador es una cobertura.
    FHitResult Hit;
    FCollisionQueryParams Query(SCENE_QUERY_STAT(NestSight), true, this);
    if (GetWorld()->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Query) && Hit.GetActor() != Player)
    {
        return;
    }

    // Ráfaga imprecisa: no todas las balas aciertan.
    FVector TracerEnd = End;
    if (FMath::FRand() < 0.4f)
    {
        UGameplayStatics::ApplyDamage(Player, 3.0f, nullptr, this, UDamageType::StaticClass());
    }
    else
    {
        TracerEnd += FMath::VRand() * 120.0f;
    }
    DrawDebugLine(GetWorld(), Start, TracerEnd, FColor(255, 140, 40), false, 0.06f, 0, 2.0f);
}

float AMachineGunNest::TakeDamage(float DamageAmount, FDamageEvent const& DamageEvent,
    AController* EventInstigator, AActor* DamageCauser)
{
    const float Applied = Super::TakeDamage(DamageAmount, DamageEvent, EventInstigator, DamageCauser);
    Health -= Applied;
    if (Health <= 0.0f)
    {
        if (APrototypeGameMode* Mode = Cast<APrototypeGameMode>(UGameplayStatics::GetGameMode(this)))
        {
            Mode->CompleteObjective();
        }
        Destroy();
    }
    return Applied;
}
