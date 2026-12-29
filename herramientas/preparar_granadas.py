"""Prepara las granadas de thomasvansteelandt (CC BY 4.0): la del jugador y la de palo enemiga.

    python herramientas/preparar_granadas.py CARPETA_DEL_GLTF

Las pasa a metros, de pie y con el origen en el centro, y reduce las texturas. Necesita Pillow.
"""
import sys
from pathlib import Path

from PIL import Image

from preparar_berthier import escribir, leer

SALIDA = Path(__file__).resolve().parent.parent / "godot" / "modelos" / "granadas"
LADO = 1024
# Nombre, malla en la descarga y nombre de sus texturas. La malla 1, esférica, no se usa.
GRANADAS = [("palo", 0, "Hand"), ("palanca", 2, "material")]


def main():
    carpeta = Path(sys.argv[1])
    SALIDA.mkdir(parents=True, exist_ok=True)
    for nombre, malla, textura in GRANADAS:
        puntos, normales, uvs, indices = leer(carpeta, malla)
        abajo, arriba = min(p[1] for p in puntos), max(p[1] for p in puntos)
        # El eje sale de la base: arriba, la anilla y el gancho lo descentrarían.
        base = [p for p in puntos if p[1] < abajo + (arriba - abajo) * 0.25]
        x, z = ((min(p[k] for p in base) + max(p[k] for p in base)) / 2 for k in (0, 2))
        centro = (x, (abajo + arriba) / 2, z)
        puntos = [tuple((a - b) * 0.01 for a, b in zip(p, centro)) for p in puntos]
        ternas = [indices[i:i + 3] for i in range(0, len(indices), 3)]
        escribir(SALIDA / f"{nombre}.obj", "Granada de thomasvansteelandt", ternas, puntos, normales, uvs)
        for origen, destino in {"baseColor": "color", "metallicRoughness": "arm", "normal": "normal"}.items():
            imagen = Image.open(carpeta / "textures" / f"{textura}_{origen}.png").convert("RGB")
            imagen.resize((LADO, LADO), Image.LANCZOS).save(SALIDA / f"{nombre}_{destino}.jpg", quality=92)


if __name__ == "__main__":
    main()
