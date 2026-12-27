#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "SquadMate.generated.h"

class UStaticMeshComponent;

UCLASS()
class WW1PROTOTYPE_API ASquadMate : public AActor
{
    GENERATED_BODY()

public:
    ASquadMate();
    virtual void BeginPlay() override;
    virtual void Tick(float DeltaSeconds) override;

private:
    UPROPERTY(VisibleAnywhere)
    TObjectPtr<UStaticMeshComponent> Mesh;
};
