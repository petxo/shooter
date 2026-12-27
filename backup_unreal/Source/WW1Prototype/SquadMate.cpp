#include "SquadMate.h"

#include "PrototypeCharacter.h"
#include "PrototypeColors.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Kismet/GameplayStatics.h"
#include "UObject/ConstructorHelpers.h"

ASquadMate::ASquadMate()
{
    PrimaryActorTick.bCanEverTick = true;
    Mesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Placeholder"));
    SetRootComponent(Mesh);
    static ConstructorHelpers::FObjectFinder<UStaticMesh> Cube(TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (Cube.Succeeded())
    {
        Mesh->SetStaticMesh(Cube.Object);
    }
    Mesh->SetMobility(EComponentMobility::Movable);
    Mesh->SetWorldScale3D(FVector(0.55f, 0.55f, 1.7f));
    Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
}

void ASquadMate::BeginPlay()
{
    Super::BeginPlay();
    ApplyPrototypeColor(Mesh, FLinearColor(0.15f, 0.3f, 0.6f));
}

void ASquadMate::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);
    const APrototypeCharacter* Player = Cast<APrototypeCharacter>(UGameplayStatics::GetPlayerPawn(this, 0));
    if (!Player || !Player->IsAlive())
    {
        return;
    }

    // Marcador de escuadra provisional: avanza por delante y a la izquierda del jugador, hacia el enemigo (+X),
    // para que se vea en primera persona. La navegación y animación vendrán después.
    FVector Desired = Player->GetActorLocation() + FVector(220.0f, -180.0f, 0.0f);
    Desired.Z = GetActorLocation().Z;
    if (FVector::DistSquared(GetActorLocation(), Desired) > FMath::Square(60.0f))
    {
        const FVector Next = FMath::VInterpConstantTo(GetActorLocation(), Desired, DeltaSeconds, 380.0f);
        SetActorLocation(Next);
    }
}
