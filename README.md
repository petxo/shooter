# La granja de Saint-Martin

Shooter en primera persona ambientado en un frente ficticio de 1918, hecho con **Godot 4.8** y GDScript. El diseño de la misión está en [docs/prototipo/README.md](docs/prototipo/README.md).

## Estado actual

Primer tramo jugable: trinchera de salida con bombardeo y orden de ataque, terreno con cráteres, sacos, ruinas y alambradas generados por código, movimiento (también agachado), fusil de cerrojo con apuntado y recarga, una ametralladora y tres soldados enemigos que se cubren, un compañero que se cubre y atrae su fuego, objetivo e interfaz. Los soldados son figuras low-poly animadas por código; los sonidos son provisionales (los crea `herramientas/generar_sonidos.py`).

## Jugar

1. Instalar Godot: `winget install --id GodotEngine.GodotEngine -e`.
2. Jugar con doble clic en `jugar.cmd` (o `.\jugar.cmd` en la terminal). Para abrir el editor, `editor.cmd`, y allí **F5** para jugar.

| Acción | Tecla |
| --- | --- |
| Moverse | W, A, S, D |
| Mirar | Ratón |
| Disparar | Clic izquierdo |
| Apuntar | Clic derecho (mantener) |
| Recargar | R |
| Saltar | Espacio |
| Agacharse | Ctrl izquierdo (mantener) |
| Reintentar (desde el punto de control, si lo hay) | Intro |
| Empezar de cero | Mayús + Intro |
| Soltar el ratón | Esc (un clic lo recupera) |

## Carpetas

- `godot/`: el juego.
- `herramientas/`: generador de los sonidos provisionales y lanzador de las pruebas.
- `docs/`: diseño de la misión.
- `backup_unreal/`: versión anterior en Unreal Engine 5.8. Solo como referencia; se eliminará más adelante.

## Créditos

Fusil: «[FREE French Berthier Rifle WW1-WW2 Weapon](https://sketchfab.com/3d-models/free-french-berthier-rifle-ww1-ww2-weapon-0c9c743d81f647b6999571aec2e4c3d3)», de [remidoes3d](https://sketchfab.com/remidoes3d), modificado, con licencia [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/). Las texturas (Poly Haven) y los movimientos (Quaternius) son CC0.

## Siguiente hito

Ajustar la dificultad y las sensaciones del fusil jugando.
