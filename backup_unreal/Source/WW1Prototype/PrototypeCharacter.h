#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "PrototypeCharacter.generated.h"

class UCameraComponent;
class USoundBase;

UCLASS()
class WW1PROTOTYPE_API APrototypeCharacter : public ACharacter
{
    GENERATED_BODY()

public:
    APrototypeCharacter();
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;
    virtual float TakeDamage(float DamageAmount, struct FDamageEvent const& DamageEvent,
        class AController* EventInstigator, AActor* DamageCauser) override;

    int32 GetHealth() const { return Health; }
    bool IsAlive() const { return Health > 0; }

    // 0 justo después de disparar, 1 cuando el cerrojo vuelve a estar listo.
    float GetBoltReadyFraction() const;
    float GetLastHitTime() const { return LastHitTime; }
    float GetLastDamageTime() const { return LastDamageTime; }

private:
    void MoveForward(float Value);
    void MoveRight(float Value);
    void Fire();
    void SpawnMuzzleFlash(const FVector& Location);
    void SpawnImpactMark(const FHitResult& Hit);

    UPROPERTY(VisibleAnywhere)
    TObjectPtr<UCameraComponent> Camera;

    UPROPERTY()
    TObjectPtr<USoundBase> HitMetalSound;

    int32 Health = 100;
    float NextShotTime = 0.0f;
    float LastHitTime = -100.0f;
    float LastDamageTime = -100.0f;

    static constexpr float BoltCycleSeconds = 1.2f;
    static constexpr float MuzzleFlashLifeSeconds = 0.08f;
    static constexpr float ImpactMarkLifeSeconds = 8.0f;
};
