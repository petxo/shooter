#include "PrototypeCharacter.h"

#include "MachineGunNest.h"
#include "ProceduralGunshotSound.h"
#include "PrototypeColors.h"
#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/InputComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SceneComponent.h"
#include "DrawDebugHelpers.h"
#include "Engine/StaticMesh.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "Math/RotationMatrix.h"
#include "Sound/SoundBase.h"
#include "TimerManager.h"
#include "UObject/ConstructorHelpers.h"

APrototypeCharacter::APrototypeCharacter()
{
    GetCapsuleComponent()->InitCapsuleSize(42.0f, 88.0f);
    // La cápsula bloquea Visibility por defecto; la ametralladora necesita ver a través de ella.
    GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_Visibility, ECR_Ignore);
    Camera = CreateDefaultSubobject<UCameraComponent>(TEXT("FirstPersonCamera"));
    Camera->SetupAttachment(GetCapsuleComponent());
    Camera->SetRelativeLocation(FVector(0.0f, 0.0f, 64.0f));
    Camera->bUsePawnControlRotation = true;
    bUseControllerRotationYaw = true;
    GetCharacterMovement()->bOrientRotationToMovement = false;
    GetCharacterMovement()->MaxWalkSpeed = 430.0f;

    static ConstructorHelpers::FObjectFinder<USoundBase> MetalAsset(TEXT("/Engine/EngineSounds/1kSineTonePing.1kSineTonePing"));
    if (MetalAsset.Succeeded())
    {
        HitMetalSound = MetalAsset.Object;
    }
}

void APrototypeCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
    Super::SetupPlayerInputComponent(PlayerInputComponent);
    PlayerInputComponent->BindAxis("MoveForward", this, &APrototypeCharacter::MoveForward);
    PlayerInputComponent->BindAxis("MoveRight", this, &APrototypeCharacter::MoveRight);
    PlayerInputComponent->BindAxis("Turn", this, &APawn::AddControllerYawInput);
    PlayerInputComponent->BindAxis("LookUp", this, &APawn::AddControllerPitchInput);
    PlayerInputComponent->BindAction("Jump", IE_Pressed, this, &ACharacter::Jump);
    PlayerInputComponent->BindAction("Jump", IE_Released, this, &ACharacter::StopJumping);
    PlayerInputComponent->BindAction("Fire", IE_Pressed, this, &APrototypeCharacter::Fire);
}

void APrototypeCharacter::MoveForward(float Value)
{
    if (Controller && !FMath::IsNearlyZero(Value) && IsAlive())
    {
        const FRotator Yaw(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
        AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::X), Value);
    }
}

void APrototypeCharacter::MoveRight(float Value)
{
    if (Controller && !FMath::IsNearlyZero(Value) && IsAlive())
    {
        const FRotator Yaw(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
        AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::Y), Value);
    }
}

void APrototypeCharacter::Fire()
{
    if (!IsAlive() || !GetWorld() || !Camera || GetWorld()->GetTimeSeconds() < NextShotTime)
    {
        return;
    }

    NextShotTime = GetWorld()->GetTimeSeconds() + BoltCycleSeconds; // Fusil de cerrojo.
    const FVector Start = Camera->GetComponentLocation();
    const FVector End = Start + Camera->GetForwardVector() * 5000.0f;
    FHitResult Hit;
    FCollisionQueryParams Query(SCENE_QUERY_STAT(RifleShot), true, this);
    const bool bHit = GetWorld()->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Query);

    AActor* HitActor = bHit ? Hit.GetActor() : nullptr;
    if (HitActor)
    {
        UGameplayStatics::ApplyPointDamage(HitActor, 50.0f, Camera->GetForwardVector(),
            Hit, GetController(), this, nullptr);
        if (IsValid(HitActor) && HitActor->IsA<AMachineGunNest>())
        {
            LastHitTime = GetWorld()->GetTimeSeconds();
            if (HitMetalSound)
            {
                UGameplayStatics::PlaySoundAtLocation(this, HitMetalSound, Hit.ImpactPoint);
            }
        }
    }

    // Feedback provisional hasta tener efectos y sonido: trazadora, marca de impacto y retroceso.
    const FVector Muzzle = Start + Camera->GetForwardVector() * 40.0f + Camera->GetRightVector() * 12.0f
        - Camera->GetUpVector() * 10.0f;
    const FVector ImpactPoint = bHit ? Hit.ImpactPoint : End;
    DrawDebugLine(GetWorld(), Muzzle, ImpactPoint, FColor(255, 230, 150), false, 0.08f, 0, 1.0f);
    if (bHit)
    {
        DrawDebugPoint(GetWorld(), ImpactPoint, 10.0f, FColor(255, 200, 60), false, 0.6f);
        SpawnImpactMark(Hit);
    }
    SpawnMuzzleFlash(Muzzle);
    if (UProceduralGunshotSound* Shot = NewObject<UProceduralGunshotSound>(this))
    {
        Shot->BuildShot();
        UGameplayStatics::PlaySoundAtLocation(this, Shot, Muzzle);
    }
    if (Controller)
    {
        FRotator Aim = Controller->GetControlRotation();
        Aim.Pitch += 1.8f;
        Aim.Yaw += FMath::FRandRange(-0.4f, 0.4f);
        Controller->SetControlRotation(Aim);
    }
}

void APrototypeCharacter::SpawnMuzzleFlash(const FVector& Location)
{
    AActor* Flash = GetWorld()->SpawnActor<AActor>(Location, FRotator::ZeroRotator);
    if (!Flash)
    {
        return;
    }

    USceneComponent* Root = NewObject<USceneComponent>(Flash);
    Root->RegisterComponent();
    Flash->SetRootComponent(Root);

    UPointLightComponent* Light = NewObject<UPointLightComponent>(Flash);
    Light->SetupAttachment(Root);
    Light->SetLightColor(FColor(255, 180, 80));
    Light->SetIntensity(100000.0f);
    Light->SetAttenuationRadius(600.0f);
    Light->SetSourceRadius(8.0f);
    Light->SetCastShadows(false);
    Light->RegisterComponent();
    Light->SetVisibility(true);
    Flash->SetLifeSpan(MuzzleFlashLifeSeconds);
}

void APrototypeCharacter::SpawnImpactMark(const FHitResult& Hit)
{
    static UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (!Cube)
    {
        return;
    }

    AStaticMeshActor* Mark = GetWorld()->SpawnActor<AStaticMeshActor>(Hit.ImpactPoint, FRotator::ZeroRotator);
    if (!Mark)
    {
        return;
    }

    UStaticMeshComponent* MarkMesh = Mark->GetStaticMeshComponent();
    MarkMesh->SetMobility(EComponentMobility::Movable);
    MarkMesh->SetStaticMesh(Cube);
    MarkMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
    MarkMesh->SetWorldScale3D(FVector(0.18f, 0.18f, 0.03f));
    ApplyPrototypeColor(MarkMesh, FLinearColor(0.35f, 0.08f, 0.05f));

    // Orientar la marca según la normal de la superficie impactada y alejarla un poco para evitar z-fighting.
    const FVector Normal = Hit.ImpactNormal.GetSafeNormal();
    const FRotator Alignment = FRotationMatrix::MakeFromZ(Normal).Rotator();
    Mark->SetActorRotation(Alignment);
    Mark->SetActorLocation(Hit.ImpactPoint + Normal * 1.5f);
    Mark->SetLifeSpan(ImpactMarkLifeSeconds);
}

float APrototypeCharacter::GetBoltReadyFraction() const
{
    if (!GetWorld())
    {
        return 1.0f;
    }
    const float Remaining = NextShotTime - GetWorld()->GetTimeSeconds();
    return FMath::Clamp(1.0f - Remaining / BoltCycleSeconds, 0.0f, 1.0f);
}

float APrototypeCharacter::TakeDamage(float DamageAmount, FDamageEvent const& DamageEvent,
    AController* EventInstigator, AActor* DamageCauser)
{
    const float Applied = Super::TakeDamage(DamageAmount, DamageEvent, EventInstigator, DamageCauser);
    Health = FMath::Max(0, Health - FMath::RoundToInt(Applied));
    LastDamageTime = GetWorld() ? GetWorld()->GetTimeSeconds() : 0.0f;
    if (Health == 0)
    {
        GetCharacterMovement()->DisableMovement();
        if (APlayerController* PC = Cast<APlayerController>(Controller))
        {
            DisableInput(PC);
        }
    }
    return Applied;
}
