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

La prueba carga primero el nivel como lo hace el juego (`_cargar_como_el_juego`). Un script de prueba no equivale a una partida: si algo falla solo al jugar, arranca el juego real (`godot_console --path .`) sobre una copia con trazas.

Las sensaciones de juego (peso del fusil, ritmo, tensión) solo las puede validar el usuario jugando.

## Arquitectura

- `escenas/nivel.tscn`: escena principal. El escenario son nodos `CSGBox3D` editables en el editor. Es un `NavigationRegion3D`: la malla de navegación la calcula `nivel.gd` al empezar a partir de las medidas de los `CSGBox3D`, así que mover cubos no obliga a regenerarla. Tiene que hacerse en `_ready` y sin `bake_navigation_mesh()`: de otro modo sale vacía al abrir el juego y nadie se mueve. Las referencias entre nodos se asignan con `@export`; los bandos se buscan por grupo (`aliados`, `enemigos`, `coberturas`).
- `scripts/nivel.gd`: estado del objetivo y reinicio.
- `scripts/jugador.gd`: movimiento, cámara y disparo por rayo.
- `scripts/fusil.gd` + `escenas/fusil.tscn`: fusil en pantalla. Munición, cerrojo, recarga, apuntado y su animación por código. El origen del nodo es la línea de mira. Sus materiales usan `z_clip_scale` para no atravesar paredes.
- `scripts/arma.gd` + `datos/*.tres`: cada arma es una ficha de datos (`Resource`). Un arma nueva es un `.tres`, no código.
- `scripts/salud.gd`: componente reutilizable. Todo cuerpo con un nodo hijo `Salud` puede recibir daño; emite `herido` y `agotada`.
- `scripts/ametralladora.gd`: dispara al aliado visible más cercano. Quien le dispara retiene su atención 2 s aunque se esconda.
- `scripts/soldado.gd` + `escenas/soldado.tscn`: base común de los soldados. Máquina de estados (sin cobertura, ir a cobertura, cubierto, asomado) con `NavigationAgent3D`; elige rival y cobertura cada 0,25 s. Los bandos heredan la escena y concretan los métodos del final del script:
  - `scripts/companero.gd`: sigue al jugador y atrae el fuego. No hiere (`punteria = 0`) ni puede morir (`Salud.minima = 1`).
  - `scripts/soldado_enemigo.gd`: defiende un radio alrededor de donde se coloca en `nivel.tscn`, bajo `Soldados`.
- Todo combatiente (soldados, ametralladora, jugador) está en el grupo de su bando, tiene la propiedad `salud` y ofrece `punto_apuntado()`, `posicion_boca()` y `llamar_atencion()`. Un tipo nuevo de combatiente debe cumplirlo.
- `scripts/punto_cobertura.gd`: marcador colocado a mano junto a cada cobertura, válido para ambos bandos; protege si lo tapa un obstáculo a menos de 2,5 m. Si se mueve un cubo, hay que mover también sus puntos.
- `scripts/vision.gd`: líneas de tiro contra el escenario.
- `scripts/hud.gd`: interfaz dibujada en `_draw`. Los `Control` deben llevar `mouse_filter = 2` o se tragan los clics del juego.
- `scripts/efectos.gd` y `scripts/sonidos.gd`: funciones estáticas con efectos y sonidos provisionales generados por código.

## Convenciones

- Medidas en metros. **-Z** es el avance hacia el enemigo, +X la derecha, +Y arriba.
- Capas de física: 1 escenario, 2 jugador, 3 enemigos, 4 aliados (máscaras 1, 2, 4 y 8).
- Las cadencias se cuentan con `delta` en `_physics_process`, no con el reloj del sistema, para que las pruebas puedan ir aceleradas.
- Acciones de entrada en `project.godot`.
- Prefiere composición (nodos y componentes) a jerarquías de clases, y tipado estático en GDScript.
- Los ficheros `.uid` que genera Godot se versionan; `.godot/` no.
