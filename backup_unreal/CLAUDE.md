# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Proyecto

Prototipo en Unreal Engine **5.8** (C++) de un shooter en primera persona ambientado en 1918: el primer tramo jugable de la misión «La granja de Saint-Martin». El diseño completo de la misión (secuencias, sistemas a validar, dirección técnica) está en `docs/prototipo/README.md`. La documentación, los comentarios y los textos de la interfaz están en español; mantén ese idioma.

El módulo compila con UE 5.8 (instalado en `C:\Program Files\Epic Games\UE_5.8`), pero el juego aún no se ha probado en el editor. Compila tras cada cambio de C++; el comportamiento en partida solo se verifica jugando en el editor.

## Compilar y ejecutar

No hay tests, linter ni scripts propios. El flujo previsto es abrir `WW1Prototype.uproject` en el editor (que compila el módulo), crear un **Empty Level** y pulsar **Play**. Compilación por línea de comandos con UnrealBuildTool:

```bash
"/c/Program Files/Epic Games/UE_5.8/Engine/Build/BatchFiles/Build.bat" WW1PrototypeEditor Win64 Development -Project="C:\Users\Sergio\Projectes\locuras\callofduty\WW1Prototype.uproject" -WaitMutex
```

Con el editor abierto, cerrarlo antes o usar Live Coding (Ctrl+Alt+F11). Los detalles de un fallo de compilación están en `%LOCALAPPDATA%\UnrealBuildTool\Log.txt` (el diálogo del editor no los muestra). Los `*.Target.cs` deben usar `BuildSettingsVersion.Latest` y `EngineIncludeOrderVersion.Latest`: con ajustes antiguos, UE 5.8 rechaza el target del editor. `Binaries/`, `Intermediate/`, `Saved/`, `DerivedDataCache/` y los `.sln` están ignorados y son generados.

## Arquitectura

Un único módulo de runtime, `Source/WW1Prototype` (dependencias: Core, CoreUObject, Engine, InputCore). No hay ningún asset en `Content/`: todo el escenario se construye desde C++ en tiempo de ejecución, usando solo `/Engine/BasicShapes/Cube.Cube` coloreado con `ApplyPrototypeColor` (`PrototypeColors.h`, instancia dinámica de `BasicShapeMaterial`). Las trazadoras e impactos se dibujan con `DrawDebugLine`/`DrawDebugPoint`, que no existen en builds Shipping.

- **`APrototypeGameMode`** es el punto de entrada (fijado como `GlobalDefaultGameMode` en `Config/DefaultEngine.ini`). En `BeginPlay` genera el suelo, coberturas y parapeto con `SpawnBlock`, la ametralladora, el compañero y una luz direccional; en `RestartPlayer` coloca al jugador en el origen. Guarda el estado del objetivo (`CompleteObjective` / `IsObjectiveComplete`). Para cambiar el mapa de prueba se editan las coordenadas aquí (centímetros, eje X = hacia el enemigo).
- **`APrototypeCharacter`**: pawn en primera persona con cámara, salud entera y un fusil de cerrojo por *line trace* (`ECC_Visibility`, 50 de daño, cadencia 1,2 s). Al llegar a 0 de salud se desactiva el movimiento; no hay reaparición.
- **`AMachineGunNest`**: dispara ráfagas imprecisas al jugador si está a menos de 2200 cm y tiene línea de visión. La cápsula del jugador (perfil Pawn) ignora el canal `ECC_Visibility`, así que en ese canal cualquier impacto que no sea el jugador cuenta como cobertura. Al destruirse llama a `CompleteObjective()` del GameMode.
- **`ASquadMate`**: marcador sin colisión que se mantiene por delante y a la izquierda del jugador (hacia +X) en `Tick`. Es provisional; sustituirlo por navegación/IA es el siguiente hito.
- **`APrototypeHUD`**: dibuja con `Canvas` (sin UMG) la mira, la salud, el objetivo y los controles leyendo el estado del personaje y del GameMode.

El daño fluye por el sistema estándar de Unreal (`ApplyDamage` / `ApplyPointDamage` → `TakeDamage`). La entrada usa el sistema **antiguo** de Action/Axis mappings (`Config/DefaultInput.ini` + `BindAxis`/`BindAction`), no Enhanced Input; si se añade una acción hay que registrarla en ambos sitios. Los actores se obtienen con `UGameplayStatics::GetPlayerCharacter(this, 0)` / `GetGameMode`, asumiendo un solo jugador local.

La dirección técnica prevista (docs) es C++ para sistemas reutilizables y Blueprints para secuencias y montaje de la misión; ampliar a la misión completa solo después de validar este tramo.
