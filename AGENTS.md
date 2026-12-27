# Guía para agentes de código

Shooter en primera persona ambientado en 1918: el primer tramo de la misión «La granja de Saint-Martin» (diseño en `docs/prototipo/README.md`). Se desarrolla en **Godot 4.8** con **GDScript**, en `godot/`. La documentación, los comentarios, los nombres y los textos de la interfaz están en español; mantén ese idioma.

`backup_unreal/` es la versión anterior en Unreal 5.8. No la modifiques ni la uses como código vivo; el usuario la eliminará en un futuro.

Lo hace una sola persona con ayuda de IA, sin artistas: prioriza estilo low-poly, piezas reutilizables y pocos assets.

## Comandos

El usuario juega con `jugar.cmd` y abre el editor con `editor.cmd`. En este equipo no existen los comandos `godot` ni `godot_console` (winget no pudo crear los alias): en los ejemplos, `godot_console` es `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v*_win64_console.exe`. Desde `godot/`:

```bash
# Tras crear scripts con class_name o añadir assets (también en un clon nuevo)
godot_console --headless --path . --import

# Prueba automática, unos segundos. Ejecutar tras cada cambio.
godot_console --headless --fixed-fps 120 --path . --script res://pruebas/prueba_tramo.gd

# Igual, con ventana: prueba también el ratón y guarda imágenes en capturas/
godot_console --fixed-fps 60 --disable-vsync --path . --script res://pruebas/prueba_tramo.gd -- --capturas
```

Las sensaciones de juego (peso del fusil, ritmo, tensión) solo las puede validar el usuario jugando.

## Arquitectura

- `escenas/nivel.tscn`: escena principal. El escenario son nodos `CSGBox3D` editables en el editor. Es un `NavigationRegion3D`: la malla de navegación se calcula al empezar la partida, así que mover cubos no obliga a regenerarla (Godot muestra por ello un aviso de rendimiento, inofensivo con pocos cubos). Las referencias entre nodos se asignan con `@export`; los bandos se buscan por grupo (`aliados`, `enemigos`, `coberturas`).
- `scripts/nivel.gd`: estado del objetivo y reinicio.
- `scripts/jugador.gd`: movimiento, cámara y disparo por rayo.
- `scripts/arma.gd` + `datos/*.tres`: cada arma es una ficha de datos (`Resource`). Un arma nueva es un `.tres`, no código.
- `scripts/salud.gd`: componente reutilizable. Todo cuerpo con un nodo hijo `Salud` puede recibir daño; emite `herido` y `agotada`.
- `scripts/ametralladora.gd`: dispara al aliado visible más cercano. Quien le dispara retiene su atención 2 s aunque se esconda.
- `scripts/companero.gd`: máquina de estados (seguir, ir a cobertura, cubierto, asomado) con `NavigationAgent3D`. Distrae a la ametralladora para que el jugador flanquee; no la hiere ni puede morir (`Salud.minima = 1`).
- `scripts/punto_cobertura.gd`: marcador que se coloca a mano detrás de cada cobertura, con el desplazamiento para asomarse. Si se mueve un cubo, hay que mover también su punto.
- `scripts/hud.gd`: interfaz dibujada en `_draw`. Los `Control` deben llevar `mouse_filter = 2` o se tragan los clics del juego.
- `scripts/efectos.gd` y `scripts/sonidos.gd`: funciones estáticas con efectos y sonidos provisionales generados por código.

## Convenciones

- Medidas en metros. **-Z** es el avance hacia el enemigo, +X la derecha, +Y arriba.
- Capas de física: 1 escenario, 2 jugador, 3 enemigos, 4 aliados (máscaras 1, 2, 4 y 8).
- Las cadencias se cuentan con `delta` en `_physics_process`, no con el reloj del sistema, para que las pruebas puedan ir aceleradas.
- Acciones de entrada en `project.godot`.
- Prefiere composición (nodos y componentes) a jerarquías de clases, y tipado estático en GDScript.
- Los ficheros `.uid` que genera Godot se versionan; `.godot/` no.
