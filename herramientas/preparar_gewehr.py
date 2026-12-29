"""Prepara el Gewehr 98 de Janovich (CC BY 4.0) para los soldados enemigos.

    python herramientas/preparar_gewehr.py CARPETA_DEL_GLTF

Lo pasa a su tamaño real, con el origen en la empuñadura y la boca hacia -Z, y reduce las texturas.
Necesita Pillow.
"""
import sys
from pathlib import Path

from PIL import Image

from preparar_berthier import escribir, leer

SALIDA = Path(__file__).resolve().parent.parent / "godot" / "modelos" / "gewehr"
LADO = 1024
# El original mide 1,43 m; el arma real, 1,25.
ESCALA = 1.25 / 1.429
# Lleva la garganta de la culata a la mano derecha de figura.gd.
SITIO = (0.001, 0.005, 0.01)


def main():
    carpeta = Path(sys.argv[1])
    SALIDA.mkdir(parents=True, exist_ok=True)
    puntos, normales, uvs, indices = leer(carpeta)
    # En el original la boca mira a -Y, +Z es arriba y -X la derecha.
    puntos = [(-x * ESCALA + SITIO[0], z * ESCALA + SITIO[1], y * ESCALA + SITIO[2]) for x, y, z in puntos]
    normales = [(-x, z, y) for x, y, z in normales]
    ternas = [indices[i:i + 3] for i in range(0, len(indices), 3)]
    escribir(SALIDA / "gewehr.obj", "Gewehr 98 de Janovich", ternas, puntos, normales, uvs)
    for origen, destino in {"baseColor.jpeg": "color", "metallicRoughness.png": "arm", "normal.png": "normal"}.items():
        imagen = Image.open(carpeta / "textures" / f"Gewehr98_mat_{origen}").convert("RGB")
        imagen.resize((LADO, LADO), Image.LANCZOS).save(SALIDA / f"{destino}.jpg", quality=92)


if __name__ == "__main__":
    main()
