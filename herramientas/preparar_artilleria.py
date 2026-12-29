"""Prepara los cañones de Lukas Bobor (CC BY 4.0) para scripts/canon.gd.

    python herramientas/preparar_artilleria.py CARPETA_DEL_GLTF

Los pasa a metros, con el origen en el suelo bajo el eje y la boca hacia +Z. Separa la rueda derecha,
que se suelta al volarlo, y el tubo del de campaña, que retrocede al disparar. Reduce las texturas y
apaga el verde. Necesita Pillow.
"""
import sys
from pathlib import Path

from PIL import Image, ImageOps

from preparar_berthier import escribir, leer, piezas

SALIDA = Path(__file__).resolve().parent.parent / "godot" / "modelos" / "artilleria"
LADO = 1024
ESCALA = 100.0
# Nombre, malla y textura en la descarga, y a partir de qué x empieza la rueda derecha.
CANONES = [("campana", 0, "Artillery_V1_Mat", 0.74), ("largo", 1, "Artillery_V2_Mat", 0.82)]


def caja(grupo, puntos):
    v = [puntos[i] for t in grupo for i in t]
    return [min(p[k] for p in v) for k in range(3)], [max(p[k] for p in v) for k in range(3)]


def entonar(color):
    """El verde original es demasiado vivo para la luz del nivel."""
    gris = ImageOps.grayscale(color)
    apagado = Image.blend(color, Image.merge("RGB", [gris] * 3), 0.55)
    return Image.merge("RGB", [c.point(lambda v, k=k: min(255, int(v * k))) for c, k in zip(apagado.split(), (1.08, 0.98, 0.84))])


def main():
    carpeta = Path(sys.argv[1])
    SALIDA.mkdir(parents=True, exist_ok=True)
    for nombre, malla, textura, borde in CANONES:
        puntos, normales, uvs, indices = leer(carpeta, malla)
        puntos = [tuple(c * ESCALA for c in p) for p in puntos]
        partes = {"cuerpo": [], "rueda": [], "tubo": []}
        for grupo in piezas(puntos, indices):
            menor, mayor = caja(grupo, puntos)
            if menor[0] > borde and menor[2] > -0.8 and mayor[2] < 0.8:
                partes["rueda"] += grupo
            elif nombre == "campana" and max(-menor[0], mayor[0]) < 0.125 and menor[1] > 0.9:
                partes["tubo"] += grupo
            else:
                partes["cuerpo"] += grupo
        for parte, ternas in partes.items():
            if ternas:
                escribir(SALIDA / f"{nombre}_{parte}.obj", "Cañón de Lukas Bobor", ternas, puntos, normales, uvs)
        for origen, destino in {"baseColor.jpeg": "color", "metallicRoughness.png": "arm", "normal.png": "normal"}.items():
            imagen = Image.open(carpeta / "textures" / f"{textura}_{origen}").convert("RGB").resize((LADO, LADO), Image.LANCZOS)
            if destino == "color":
                imagen = entonar(imagen)
            imagen.save(SALIDA / f"{nombre}_{destino}.jpg", quality=92)


if __name__ == "__main__":
    main()
