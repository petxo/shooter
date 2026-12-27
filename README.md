# La granja de Saint-Martin

Shooter en primera persona ambientado en un frente ficticio de 1918, hecho con **Godot 4.8** y GDScript. El diseño de la misión está en [docs/prototipo/README.md](docs/prototipo/README.md).

## Estado actual

Primer tramo jugable, hecho con cubos: movimiento, fusil de cerrojo con apuntado y recarga, una ametralladora y tres soldados enemigos que se cubren, un compañero que se cubre y atrae su fuego, objetivo e interfaz. No hay modelos ni animación; los sonidos son provisionales y se generan por código.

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
| Reiniciar | Intro |
| Soltar el ratón | Esc (un clic lo recupera) |

## Carpetas

- `godot/`: el juego.
- `docs/`: diseño de la misión.
- `backup_unreal/`: versión anterior en Unreal Engine 5.8. Solo como referencia; se eliminará más adelante.

## Siguiente hito

Ajustar la dificultad y las sensaciones del fusil jugando.
