# Guía para agentes de código — WW1Prototype

Este documento resume la arquitectura, el flujo de trabajo y las convenciones del proyecto para cualquier agente de IA que vaya a modificar el código. El proyecto está documentado en español; mantén ese idioma en comentarios, nombres de variables auxiliares y textos de interfaz.

## Resumen del proyecto

**WW1Prototype** es un prototipo jugable en **Unreal Engine 5.8** (C++) de un shooter en primera persona ambientado en un frente ficticio de 1918. Es el primer tramo de la misión «La granja de Saint-Martin». El diseño completo de la misión está en `docs/prototipo/README.md`.

- Motor: Unreal Engine 5.8.
- Lenguaje principal: C++.
- Un único módulo de runtime: `WW1Prototype`.
- No hay assets en `Content/`: todo el escenario se genera desde C++ en tiempo de ejecución usando formas básicas del motor (`/Engine/BasicShapes/Cube.Cube`) coloreadas dinámicamente.
- El prototipo actual valida movimiento, disparo con fusil de cerrojo, una ametralladora enemiga y un marcador de compañero. No incluye modelos, sonido, animación ni IA de escuadra todavía.

## Estructura del proyecto

```
WW1Prototype.uproject          # Descriptor del proyecto (FileVersion 3, UE 5.8, módulo Runtime)
Source/
  WW1Prototype.Target.cs       # Target de juego
  WW1PrototypeEditor.Target.cs # Target de editor
  WW1Prototype/
    WW1Prototype.Build.cs      # Reglas del módulo
    WW1Prototype.cpp           # Punto de entrada del módulo
    PrototypeGameMode.h/.cpp   # GameMode: genera el nivel, objetivo, spawn del jugador
    PrototypeCharacter.h/.cpp  # Pawn FPS: movimiento, salud, disparo
    MachineGunNest.h/.cpp      # Ametralladora enemiga
    SquadMate.h/.cpp           # Marcador provisional de compañero
    PrototypeHUD.h/.cpp        # HUD con Canvas (sin UMG)
    PrototypeColors.h          # Helper para colorear formas básicas
Config/
  DefaultEngine.ini            # GameMode por defecto y ajustes del motor
  DefaultInput.ini             # Mapeos legacy de acciones y ejes
Content/                       # Vacío; todo es procedural
```

## Tecnología y arquitectura

### Módulo de C++

`Source/WW1Prototype/WW1Prototype.Build.cs` declara las dependencias:

```csharp
PublicDependencyModuleNames.AddRange(new[] { "Core", "CoreUObject", "Engine", "InputCore" });
```

Los targets (`*.Target.cs`) usan siempre:

```csharp
DefaultBuildSettings = BuildSettingsVersion.Latest;
IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
```

Con ajustes antiguos, UE 5.8 rechaza el target del editor.

### Actores principales

- **`APrototypeGameMode`** (`Config/DefaultEngine.ini` lo define como `GlobalDefaultGameMode`). En `BeginPlay` genera el suelo, coberturas, parapeto, ametralladora, compañero y luz direccional. En `RestartPlayer` coloca al jugador en el origen. Gestiona el estado del objetivo (`CompleteObjective` / `IsObjectiveComplete`).
- **`APrototypeCharacter`**: pawn FPS con cámara, salud entera (`0–100`) y fusil de cerrojo. Dispara con *line trace* por canal `ECC_Visibility` (50 de daño, cadencia 1,2 s). Al morir desactiva el movimiento; no hay reaparición.
- **`AMachineGunNest`**: dispara ráfagas imprecisas si el jugador está a menos de 2200 cm y tiene línea de visión. Destruirla completa el objetivo. La cápsula del jugador ignora `ECC_Visibility`, así que cualquier impacto en ese canal que no sea el jugador cuenta como cobertura.
- **`ASquadMate`**: marcador sin colisión que se mantiene por delante y a la izquierda del jugador (dirección +X). Es provisional; el siguiente hito prevé reemplazarlo por navegación y animación.
- **`APrototypeHUD`**: dibuja con `Canvas` la mira, salud, objetivo, controles y feedback de daño/impacto. No usa UMG.

### Sistemas comunes

- **Colores**: `PrototypeColors.h` contiene `ApplyPrototypeColor`, que crea una instancia dinámica de `BasicShapeMaterial` y le ajusta el parámetro `Color`.
- **Daño**: flujo estándar de Unreal (`ApplyDamage` / `ApplyPointDamage` → `TakeDamage`).
- **Entrada**: usa el sistema **legacy** de Action/Axis mappings (`Config/DefaultEngine.ini` + `BindAxis`/`BindAction` en C++), no Enhanced Input. Si se añade una acción, regístrala en el `.ini` y en el código.
- **Depuración visual**: trazadoras e impactos se dibujan con `DrawDebugLine`/`DrawDebugPoint`, que no existen en builds Shipping.
- **Single-player local**: se asume un único jugador (`UGameplayStatics::GetPlayerCharacter(this, 0)` / `GetGameMode`).

## Compilación y ejecución

### Requisitos

1. Unreal Engine 5.8 instalado (ruta esperada: `C:\Program Files\Epic Games\UE_5.8`).
2. Windows con Visual Studio y la carga de trabajo **Desarrollo de juegos con C++** más el SDK de Windows.

### Método recomendado

1. Abrir `WW1Prototype.uproject`.
2. Aceptar la generación/compilación de módulos si el editor la solicita.
3. Crear un nivel **Empty Level** y pulsar **Play**. El escenario se genera automáticamente al iniciar la partida.

### Compilación por línea de comandos

```bash
"/c/Program Files/Epic Games/UE_5.8/Engine/Build/BatchFiles/Build.bat" WW1PrototypeEditor Win64 Development -Project="C:\Users\Sergio\Projectes\locuras\callofduty\WW1Prototype.uproject" -WaitMutex
```

Con el editor abierto, ciérralo antes de compilar o usa **Live Coding** (`Ctrl+Alt+F11`).

### Diagnóstico de errores

Si la compilación falla, el diálogo del editor no muestra los detalles. Consulta:

```
%LOCALAPPDATA%\UnrealBuildTool\Log.txt
```

## Convenciones de estilo

- **Idioma**: documentación, comentarios y textos de interfaz en **español**.
- **Todas las medidas en centímetros**, coherente con Unreal Engine.
- **Eje X**: dirección hacia el enemigo / avance de la misión.
- Prefijos de Unreal para clases generadas (`A...`, `U...`, `F...`).
- Nombres de archivos: `PascalCase.h` / `PascalCase.cpp`.
- Propiedades `UPROPERTY` con `VisibleAnywhere` para componentes.
- `TObjectPtr<>` para punteros a objetos de UObject.
- Constantes de tiempo/daño como `static constexpr` cuando es posible.
- Comentarios breves que expliquen la intención, no la obviedad.

## Pruebas

- **No hay tests automatizados** (ni unitarios ni de integración).
- La verificación es manual: compilar y jugar el nivel vacío en el editor.
- Tras cambios de C++: compilar, pulsar **Play** en un Empty Level y comprobar:
  - El jugador aparece en el origen y puede moverse, mirar, saltar y disparar.
  - La ametralladora daña al jugador cuando tiene línea de visión.
  - Dos impactos de fusil destruyen la ametralladora y completan el objetivo.
  - El HUD muestra salud, objetivo y controles correctamente.

## Consideraciones de seguridad y builds

- `DrawDebugLine`/`DrawDebugPoint` se eliminan en Shipping. No los uses para lógica de juego crítica.
- Los assets de `Content/` están vacíos; no se versionan binarios de motor ni builds generados (ver `.gitignore`).
- No se almacenan credenciales ni claves en el repositorio.
- El token de seguridad de `AndroidFileServerRuntimeSettings` en `Config/DefaultEngine.ini` es un valor generado por el motor; no contiene secretos del proyecto.

## Notas para cambios futuros

- Si se añade una nueva acción de entrada, hacerlo tanto en `Config/DefaultInput.ini` como en `PrototypeCharacter::SetupPlayerInputComponent`.
- Si se migra a Enhanced Input, eliminar los mapeos legacy y actualizar esta guía.
- El hito inmediato es reemplazar `ASquadMate` por navegación/IA, añadir feedback audiovisual al disparo y diseñar el cruce de tierra de nadie.
- La dirección técnica prevista es C++ para sistemas reutilizables y Blueprints para secuencias y montaje de la misión completa.
