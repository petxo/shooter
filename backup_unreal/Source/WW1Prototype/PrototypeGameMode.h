#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "PrototypeGameMode.generated.h"

UCLASS()
class WW1PROTOTYPE_API APrototypeGameMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    APrototypeGameMode();
    virtual void BeginPlay() override;
    virtual void RestartPlayer(AController* NewPlayer) override;

    void CompleteObjective() { bObjectiveComplete = true; }
    bool IsObjectiveComplete() const { return bObjectiveComplete; }

private:
    void SpawnBlock(UStaticMesh* Cube, const FVector& Location, const FVector& Scale,
        const FLinearColor& Color = FLinearColor(0.32f, 0.26f, 0.18f));

    bool bObjectiveComplete = false;
};
