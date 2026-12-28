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

## Siguiente hito

Ajustar la dificultad y las sensaciones del fusil jugando.
