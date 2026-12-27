#include "PrototypeGameMode.h"

#include "MachineGunNest.h"
#include "PrototypeCharacter.h"
#include "PrototypeColors.h"
#include "PrototypeHUD.h"
#include "SquadMate.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/DirectionalLight.h"
#include "Engine/StaticMesh.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/World.h"
#include "GameFramework/Controller.h"

APrototypeGameMode::APrototypeGameMode()
{
    DefaultPawnClass = APrototypeCharacter::StaticClass();
    HUDClass = APrototypeHUD::StaticClass();
}

void APrototypeGameMode::BeginPlay()
{
    Super::BeginPlay();

    // Todas las medidas están en centímetros. El escenario se genera en un mapa vacío.
    UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (!Cube)
    {
        return;
    }

    SpawnBlock(Cube, FVector(1250.0f, 0.0f, -50.0f), FVector(30.0f, 24.0f, 1.0f), FLinearColor(0.12f, 0.1f, 0.07f)); // Suelo.
    SpawnBlock(Cube, FVector(1150.0f, -450.0f, 105.0f), FVector(0.8f, 2.0f, 2.1f));
    SpawnBlock(Cube, FVector(1150.0f, 450.0f, 105.0f), FVector(0.8f, 2.0f, 2.1f));
    SpawnBlock(Cube, FVector(1550.0f, 0.0f, 75.0f), FVector(1.0f, 2.0f, 1.5f)); // Cobertura intermedia.
    // Parapeto de sacos a la altura del pecho: la ametralladora asoma por encima.
    SpawnBlock(Cube, FVector(1750.0f, 0.0f, 50.0f), FVector(0.6f, 6.0f, 1.0f), FLinearColor(0.45f, 0.38f, 0.25f));
    SpawnBlock(Cube, FVector(2150.0f, -650.0f, 100.0f), FVector(0.8f, 1.0f, 2.0f));
    SpawnBlock(Cube, FVector(2150.0f, 650.0f, 100.0f), FVector(0.8f, 1.0f, 2.0f));

    GetWorld()->SpawnActor<AMachineGunNest>(FVector(1900.0f, 0.0f, 85.0f), FRotator::ZeroRotator);
    GetWorld()->SpawnActor<ASquadMate>(FVector(220.0f, -180.0f, 85.0f), FRotator::ZeroRotator);

    GetWorld()->SpawnActor<ADirectionalLight>(FVector(0.0f, 0.0f, 1000.0f),
        FRotator(-45.0f, -30.0f, 0.0f));
}

void APrototypeGameMode::RestartPlayer(AController* NewPlayer)
{
    Super::RestartPlayer(NewPlayer);
    if (NewPlayer && NewPlayer->GetPawn())
    {
        // HalfHeight de la cápsula = 88; colocamos el centro justo sobre el suelo para evitar la caída inicial.
        NewPlayer->GetPawn()->SetActorLocationAndRotation(
            FVector(0.0f, 0.0f, 88.0f), FRotator::ZeroRotator);
    }
}

void APrototypeGameMode::SpawnBlock(UStaticMesh* Cube, const FVector& Location, const FVector& Scale, const FLinearColor& Color)
{
    AStaticMeshActor* Block = GetWorld()->SpawnActor<AStaticMeshActor>(Location, FRotator::ZeroRotator);
    if (!Block || !Cube)
    {
        return;
    }

    UStaticMeshComponent* Mesh = Block->GetStaticMeshComponent();
    Mesh->SetMobility(EComponentMobility::Static);
    Mesh->SetStaticMesh(Cube);
    Mesh->SetCollisionProfileName(TEXT("BlockAll"));
    Block->SetActorScale3D(Scale);
    ApplyPrototypeColor(Mesh, Color);
}
