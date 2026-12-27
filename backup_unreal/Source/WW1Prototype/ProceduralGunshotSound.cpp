#include "ProceduralGunshotSound.h"

UProceduralGunshotSound::UProceduralGunshotSound(const FObjectInitializer& ObjectInitializer)
    : Super(ObjectInitializer)
{
    NumChannels = NumChannelsValue;
    SampleRate = static_cast<float>(SampleRateValue);
    Duration = DurationSeconds;
    SoundGroup = SOUNDGROUP_Default;
    bLooping = false;
    bProcedural = true;
    SampleByteSize = sizeof(int16);
}

void UProceduralGunshotSound::BuildShot()
{
    ResetAudio();

    const int32 SampleCount = FMath::RoundToInt(SampleRateValue * DurationSeconds) * NumChannelsValue;
    TArray<uint8> PCM;
    PCM.SetNumUninitialized(SampleCount * sizeof(int16));

    FRandomStream RandomStream;
    RandomStream.GenerateNewSeed();

    int16* Samples = reinterpret_cast<int16*>(PCM.GetData());
    for (int32 i = 0; i < SampleCount; ++i)
    {
        const float Progress = static_cast<float>(i) / static_cast<float>(TotalSamples);
        // Envolve descendente muy rápida: empieza fuerte y se desvanece.
        const float Envelope = FMath::Exp(-Progress * 8.0f);
        // Ruido blanco entre -1 y 1.
        const float Noise = RandomStream.FRandRange(-1.0f, 1.0f);
        // Clip suave para que suene redondo.
        const float Sample = FMath::Clamp(Noise * Envelope * 0.7f, -1.0f, 1.0f);
        Samples[i] = static_cast<int16>(Sample * 32767.0f);
    }

    QueueAudio(PCM.GetData(), PCM.Num());
}
