"""Prepara la MG 08 de D_U (CC BY 4.0) para el nido enemigo.

    python herramientas/preparar_mg08.py CARPETA_DEL_GLTF

Deja el arma y la horquilla de su trípode, sin patas, munición ni mecanismo interior. La pasa a
metros, con el origen entre los puños y la boca hacia -Z, y pinta los vértices como los soldados.
"""
import json
import sys
from pathlib import Path

from preparar_berthier import escribir, leer, piezas

SALIDA = Path(__file__).resolve().parent.parent / "godot" / "modelos" / "mg08"
ESCALA = 0.095
PUNOS = (-6.58, -0.13, 0.0)
VERDE = (0.29, 0.31, 0.25)
METAL = (0.2, 0.2, 0.21)
MADERA = (0.36, 0.22, 0.12)
USADAS = ("barrel", "receiver", "trigga", "flash hider", "top cover", "rear iron sight", "charging handle", "tripod")
# Por delante de aquí, el cajón de mecanismos pasa a ser la camisa de agua.
CAMISA = -1.35


def main():
    carpeta = Path(sys.argv[1])
    SALIDA.mkdir(parents=True, exist_ok=True)
    j = json.loads((carpeta / "scene.gltf").read_text(encoding="utf-8"))
    puntos, normales, uvs, ternas, colores = [], [], [], [], []
    for nodo in j["nodes"]:
        if not any(nombre in nodo.get("name", "") for nombre in USADAS):
            continue
        # Todos van solo desplazados, salvo el alza, girada para levantarla: sin el giro queda plegada.
        sitio = nodo["matrix"][12:15]
        for hijo in nodo["children"]:
            malla = j["nodes"][hijo]["mesh"]
            p, n, u, indices = leer(carpeta, malla)
            p = [tuple(a + b for a, b in zip(q, sitio)) for q in p]
            grupos = piezas(p, indices)
            if "tripod" in nodo["name"]:
                grupos = [g for g in grupos if min(p[i][1] for t in g for i in t) > -3.6]
            madera = j["materials"][j["meshes"][malla]["primitives"][0]["material"]]["name"].startswith("wood")
            base = len(puntos)
            ternas += [[base + i for i in t] for g in grupos for t in g]
            puntos += p
            normales += n
            uvs += u
            colores += [MADERA if madera else VERDE if "tripod" in nodo["name"] or q[0] > CAMISA and "receiver" in nodo["name"] else METAL for q in p]
    # En el original la boca mira a +X y +Z es la derecha.
    puntos = [((z - PUNOS[2]) * ESCALA, (y - PUNOS[1]) * ESCALA, (PUNOS[0] - x) * ESCALA) for x, y, z in puntos]
    normales = [(z, y, -x) for x, y, z in normales]
    escribir(SALIDA / "mg08.obj", "MG 08 de D_U", ternas, [p + c for p, c in zip(puntos, colores)], normales, uvs)
    usados = [puntos[i] for t in ternas for i in t]
    for k, eje in enumerate("xyz"):
        print(eje, "%.3f a %.3f" % (min(p[k] for p in usados), max(p[k] for p in usados)))


if __name__ == "__main__":
    main()
