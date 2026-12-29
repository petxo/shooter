"""Prepara el fusil Berthier de remidoes3d (CC BY 4.0) para escenas/fusil.tscn.

    python herramientas/preparar_berthier.py CARPETA_DEL_GLTF

Separa el cerrojo del resto, lo pasa a metros con la línea de mira en y = 0 y la boca hacia -Z, reduce
las texturas y saca un relieve del color, porque la descarga no lo trae. Necesita Pillow.
"""
import json
import math
import struct
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter, ImageOps

SALIDA = Path(__file__).resolve().parent.parent / "godot" / "modelos" / "berthier"
LADO = 2048
ESCALA = 0.065
# En unidades del original: qué punto queda en el origen a lo largo, y la punta de la mira.
ORIGEN = -1.863
MIRA = (6.44, 0.45, -0.0045)
# Baja un poco la parte de atrás, para que el cajón no tape la mira.
CABECEO = math.radians(0.6)
# Eje del cerrojo (altura y lado) y sus piezas, reconocidas por el centro de su caja.
EJE = (0.2475, 0.08)
CERROJO = [(-1.841, -0.266), (-1.804, 0.25), (-0.958, 0.248), (-1.443, 0.247)]


def leer(carpeta, malla=0):
    j = json.loads((carpeta / "scene.gltf").read_text(encoding="utf-8"))
    b = (carpeta / "scene.bin").read_bytes()

    def lista(k):
        a = j["accessors"][k]
        v = j["bufferViews"][a["bufferView"]]
        m = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        letra = {5126: "f", 5125: "I"}[a["componentType"]]
        inicio = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return [struct.unpack_from(f"<{m}{letra}", b, inicio + i * v.get("byteStride", m * 4)) for i in range(a["count"])]
    p = j["meshes"][malla]["primitives"][0]
    t = p["attributes"]
    return lista(t["POSITION"]), lista(t["NORMAL"]), lista(t["TEXCOORD_0"]), [i[0] for i in lista(p["indices"])]


def piezas(puntos, indices):
    """Triángulos agrupados por pieza suelta."""
    sitios = {}
    de = [sitios.setdefault(tuple(round(c, 5) for c in p), len(sitios)) for p in puntos]
    padre = list(range(len(sitios)))

    def raiz(x):
        while padre[x] != x:
            padre[x] = padre[padre[x]]
            x = padre[x]
        return x
    ternas = [indices[i:i + 3] for i in range(0, len(indices), 3)]
    for a, b, c in ternas:
        padre[raiz(de[b])] = raiz(de[a])
        padre[raiz(de[c])] = raiz(de[a])
    grupos = {}
    for t in ternas:
        grupos.setdefault(raiz(de[t[0]]), []).append(t)
    return list(grupos.values())


def girar(y, z):
    return y * math.cos(CABECEO) - z * math.sin(CABECEO), y * math.sin(CABECEO) + z * math.cos(CABECEO)


def colocar(p):
    """Del original (+X boca, +Z derecha) al nodo Fusil (-Z boca, +X derecha)."""
    lejos = -(MIRA[0] - ORIGEN) * ESCALA
    y, z = girar((p[1] - MIRA[1]) * ESCALA, -(p[0] - MIRA[0]) * ESCALA)
    return (p[2] - MIRA[2]) * ESCALA, y, z + lejos


def escribir(ruta, titulo, ternas, puntos, normales, uvs):
    """Guarda los triángulos en OBJ, solo con los vértices que usan. Cada punto puede llevar detrás su color."""
    orden = {}
    for t in ternas:
        for i in t:
            orden.setdefault(i, len(orden) + 1)
    lineas = [f"# {titulo}, CC BY 4.0. Ver LICENCIA.md", f"o {ruta.stem}"]
    lineas += ["v " + " ".join("%.5f" % c for c in puntos[i]) for i in orden]
    lineas += ["vt %.5f %.5f" % (uvs[i][0], 1.0 - uvs[i][1]) for i in orden]
    lineas += ["vn %.4f %.4f %.4f" % tuple(normales[i]) for i in orden]
    lineas += ["f " + " ".join(f"{orden[i]}/{orden[i]}/{orden[i]}" for i in t) for t in ternas]
    ruta.write_text("\n".join(lineas) + "\n", encoding="utf-8", newline="\n")
    print(ruta.name, len(ternas), "triángulos")


def guardar(nombre, ternas, puntos, normales, uvs, centro):
    colocados = [tuple(a - b for a, b in zip(colocar(p), centro)) for p in puntos]
    girados = [(n[2], *girar(n[1], -n[0])) for n in normales]
    escribir(SALIDA / f"{nombre}.obj", "Berthier de remidoes3d", ternas, colocados, girados, uvs)


def relieve(color):
    alto = ImageOps.grayscale(color).filter(ImageFilter.GaussianBlur(0.8))
    # El color claro también varía a gran escala; solo interesa el detalle.
    alto = ImageChops.subtract(alto, alto.filter(ImageFilter.GaussianBlur(12)), 1, 128)
    fuerza = 1.6

    def cambio(dx, dy):
        a = ImageChops.offset(alto, dx, dy)
        b = ImageChops.offset(alto, -dx, -dy)
        return ImageChops.subtract(a, b, 1 / fuerza, 128)
    return Image.merge("RGB", (cambio(1, 0), cambio(0, -1), Image.new("L", color.size, 255)))


def entonar(color, metal):
    """Con la luz cálida del nivel, el acero original parece latón y la madera, naranja."""
    gris = ImageOps.grayscale(color)
    acero = Image.merge("RGB", [gris.point(lambda v, k=k: int(v * k)) for k in (0.66, 0.69, 0.74)])
    madera = Image.blend(color, Image.merge("RGB", [gris] * 3), 0.2).point(lambda v: int(v * 0.8))
    return Image.composite(acero, madera, metal)


def main():
    carpeta = Path(sys.argv[1])
    SALIDA.mkdir(parents=True, exist_ok=True)
    puntos, normales, uvs, indices = leer(carpeta)
    cuerpo, cerrojo = [], []
    for grupo in piezas(puntos, indices):
        v = [puntos[i] for t in grupo for i in t]
        x, y = ((min(p[k] for p in v) + max(p[k] for p in v)) / 2 for k in (0, 1))
        suya = any(abs(x - a) < 0.02 and abs(y - b) < 0.02 for a, b in CERROJO)
        (cerrojo if suya else cuerpo).extend(grupo)
    centro = colocar((ORIGEN, EJE[0], EJE[1]))
    guardar("cuerpo", cuerpo, puntos, normales, uvs, (0.0, 0.0, 0.0))
    guardar("cerrojo", cerrojo, puntos, normales, uvs, centro)
    print("Posición del nodo Cerrojo: %.4f, %.4f, %.4f" % centro)
    print("Pomo, respecto a él:", ["%.4f" % (a - b) for a, b in zip(colocar((-1.841, -0.72, 0.39)), centro)])
    print("Boca:", ["%.4f" % c for c in colocar((6.63, 0.0, -0.0045))])
    color = Image.open(carpeta / "textures/Material.002_baseColor.png").convert("RGB").resize((LADO, LADO), Image.LANCZOS)
    arm = Image.open(carpeta / "textures/Material.002_metallicRoughness.png").convert("RGB").resize((LADO, LADO), Image.LANCZOS)
    entonar(color, arm.getchannel("B")).save(SALIDA / "color.jpg", quality=92)
    relieve(color).save(SALIDA / "normal.jpg", quality=92)
    arm.save(SALIDA / "arm.jpg", quality=92)


if __name__ == "__main__":
    main()
