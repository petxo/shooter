#pragma once

#include "CoreMinimal.h"
#include "Sound/SoundWaveProcedural.h"
#include "ProceduralGunshotSound.generated.h"

// Sonido de disparo generado proceduralmente: ruido blanco con envolvente descendente.
UCLASS()
class WW1PROTOTYPE_API UProceduralGunshotSound : public USoundWaveProcedural
{
    GENERATED_BODY()

public:
    UProceduralGunshotSound(const FObjectInitializer& ObjectInitializer);

    // Genera y encola una nueva ráfaga de audio para reproducir.
    void BuildShot();

private:
    static constexpr float DurationSeconds = 0.18f;
    static constexpr int32 SampleRateValue = 44100;
    static constexpr int32 NumChannelsValue = 1;
};
