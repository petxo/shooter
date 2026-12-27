# WW1 Prototype

Primer tramo jugable de **La granja de Saint-Martin**, un shooter en primera persona ambientado en un frente ficticio de 1918. El diseño de la misión completa está en [docs/prototipo/README.md](docs/prototipo/README.md).

## Estado actual

El código genera un escenario de prueba en un mapa vacío: suelo, coberturas, parapeto, una posición de ametralladora y un marcador de compañero. El jugador puede moverse, mirar, saltar y disparar un fusil de cerrojo. La ametralladora daña al jugador cuando tiene línea de visión; dos impactos la neutralizan. La interfaz muestra salud, objetivo y controles.

Este tramo es una **maqueta jugable**, sin modelos, sonido, animación ni IA de escuadra. El compañero es por ahora un marcador que sigue al jugador.

## Requisitos e instalación

1. Instalar Unreal Engine **5.8** desde Epic Games Launcher.
2. En Windows, instalar Visual Studio con la carga de trabajo **Desarrollo de juegos con C++** y el SDK de Windows.
3. Abrir `WW1Prototype.uproject`. Aceptar la generación/compilación de los módulos si Unreal la solicita.
4. Crear un nivel **Empty Level** en el editor y pulsar **Play**. El escenario se genera automáticamente al iniciar la partida. No hace falta guardar el nivel para probarlo.

## Controles

| Acción | Tecla |
| --- | --- |
| Moverse | W, A, S, D |
| Mirar | Ratón |
| Disparar | Clic izquierdo |
| Saltar | Espacio |

## Siguiente hito

Probar este tramo en Unreal y corregir cualquier problema de compilación o juego. Después, sustituir el marcador de compañero por navegación y animación, añadir feedback audiovisual al disparo y diseñar el cruce de tierra de nadie.

**Verificación pendiente:** Unreal Engine no estaba instalado en este equipo al crear el proyecto, así que todavía no se ha podido compilar ni ejecutar.
