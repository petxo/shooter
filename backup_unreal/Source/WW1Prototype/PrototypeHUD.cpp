#include "PrototypeHUD.h"

#include "PrototypeCharacter.h"
#include "PrototypeGameMode.h"
#include "Engine/Canvas.h"
#include "Kismet/GameplayStatics.h"

void APrototypeHUD::DrawHUD()
{
    Super::DrawHUD();
    if (!Canvas)
    {
        return;
    }

    const float X = Canvas->ClipX * 0.5f;
    const float Y = Canvas->ClipY * 0.5f;
    const APrototypeCharacter* Player = Cast<APrototypeCharacter>(UGameplayStatics::GetPlayerCharacter(this, 0));
    const float Now = GetWorld() ? GetWorld()->GetTimeSeconds() : 0.0f;

    if (Player && Now - Player->GetLastDamageTime() < 0.15f)
    {
        DrawRect(FLinearColor(0.8f, 0.0f, 0.0f, 0.25f), 0.0f, 0.0f, Canvas->ClipX, Canvas->ClipY);
    }

    DrawLine(X - 7.0f, Y, X + 7.0f, Y, FLinearColor::White, 1.0f);
    DrawLine(X, Y - 7.0f, X, Y + 7.0f, FLinearColor::White, 1.0f);

    // Marca de impacto en la ametralladora.
    if (Player && Now - Player->GetLastHitTime() < 0.3f)
    {
        const FLinearColor Red(1.0f, 0.2f, 0.1f);
        DrawLine(X - 16.0f, Y - 16.0f, X - 9.0f, Y - 9.0f, Red, 2.0f);
        DrawLine(X + 16.0f, Y - 16.0f, X + 9.0f, Y - 9.0f, Red, 2.0f);
        DrawLine(X - 16.0f, Y + 16.0f, X - 9.0f, Y + 9.0f, Red, 2.0f);
        DrawLine(X + 16.0f, Y + 16.0f, X + 9.0f, Y + 9.0f, Red, 2.0f);
    }

    // Barra del cerrojo bajo la mira mientras el fusil no puede disparar.
    if (Player && Player->GetBoltReadyFraction() < 1.0f)
    {
        DrawRect(FLinearColor(0.0f, 0.0f, 0.0f, 0.5f), X - 30.0f, Y + 24.0f, 60.0f, 4.0f);
        DrawRect(FLinearColor::White, X - 30.0f, Y + 24.0f, 60.0f * Player->GetBoltReadyFraction(), 4.0f);
    }

    const APrototypeGameMode* Mode = Cast<APrototypeGameMode>(UGameplayStatics::GetGameMode(this));
    DrawText(FString::Printf(TEXT("SALUD: %d"), Player ? Player->GetHealth() : 0),
        FLinearColor::White, 30.0f, Canvas->ClipY - 55.0f);

    const FString Objective = !Player || !Player->IsAlive()
        ? TEXT("Has caído. Detén la partida y vuelve a pulsar Jugar.")
        : Mode && Mode->IsObjectiveComplete()
            ? TEXT("Objetivo cumplido: posición neutralizada.")
            : TEXT("Objetivo: flanquea la cobertura y elimina la ametralladora (2 impactos). ");
    DrawText(Objective, FLinearColor::White, 30.0f, 30.0f);
    DrawText(TEXT("WASD mover | Ratón mirar | Clic izquierdo disparar | Espacio saltar"),
        FLinearColor::White, 30.0f, 55.0f);
}
