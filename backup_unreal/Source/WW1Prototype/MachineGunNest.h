#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "TimerManager.h"
#include "MachineGunNest.generated.h"

class UStaticMeshComponent;

UCLASS()
class WW1PROTOTYPE_API AMachineGunNest : public AActor
{
    GENERATED_BODY()

public:
    AMachineGunNest();
    virtual void BeginPlay() override;
    virtual float TakeDamage(float DamageAmount, struct FDamageEvent const& DamageEvent,
        class AController* EventInstigator, AActor* DamageCauser) override;

private:
    void FireAtPlayer();

    UPROPERTY(VisibleAnywhere)
    TObjectPtr<UStaticMeshComponent> Mesh;

    float Health = 100.0f;
    FTimerHandle FireTimer;
};
