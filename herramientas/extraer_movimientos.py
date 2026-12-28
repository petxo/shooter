"""Saca de las bibliotecas de Quaternius los movimientos de los soldados.

Solo guarda, por fotograma, dónde están las articulaciones que usa scripts/movimientos.gd, ya en la
escala y los ejes del juego (frente en -Z). No hace falta importar los modelos originales en Godot.

    python herramientas/extraer_movimientos.py AnimationLibrary_Godot_Standard.glb UAL2_Standard.glb

Los originales no están en el repositorio: ver godot/animaciones/LICENCIA.md.
"""
import json
import math
import struct
import sys
from pathlib import Path

SALIDA = Path(__file__).resolve().parent.parent / "godot" / "animaciones" / "soldado.json"
FPS = 30
# Largo de piernas y brazos de nuestros soldados (piezas_soldado.gd) entre el del maniquí.
ESCALA = (0.44 + 0.42) / (0.4 + 0.429)
ESCALA_BRAZO = (0.29 + 0.31) / (0.274 + 0.273)
TOBILLO = 0.1
CLIPS = {
    "quieto": (0, "Idle_Loop", True), "andar": (0, "Walk_Loop", True), "trotar": (0, "Jog_Fwd_Loop", True),
    "agachado": (0, "Crouch_Idle_Loop", True), "andar_agachado": (0, "Crouch_Fwd_Loop", True),
    "golpe_pecho": (0, "Hit_Chest", False), "golpe_cabeza": (0, "Hit_Head", False),
    "muerte": (0, "Death01", False), "derribo": (1, "Hit_Knockback", False), "lanzar": (1, "OverhandThrow", False),
}
HUESOS = [
    {"cuello": "DEF-neck", "cabeza": "DEF-head", "muslo": "DEF-thigh.", "pierna": "DEF-shin.", "pie": "DEF-foot.",
     "brazo": "DEF-upper_arm.", "antebrazo": "DEF-forearm.", "mano": "DEF-hand.", "lados": "LR"},
    {"cuello": "neck_01", "cabeza": "Head", "muslo": "thigh_", "pierna": "calf_", "pie": "foot_",
     "brazo": "upperarm_", "antebrazo": "lowerarm_", "mano": "hand_", "lados": "lr"},
]


def por(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)


def girar(q, v):
    x, y, z, w = q
    t = (2 * (y * v[2] - z * v[1]), 2 * (z * v[0] - x * v[2]), 2 * (x * v[1] - y * v[0]))
    return (v[0] + w * t[0] + y * t[2] - z * t[1], v[1] + w * t[1] + z * t[0] - x * t[2], v[2] + w * t[2] + x * t[1] - y * t[0])


def unidad(v):
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / n for c in v)


def resta(a, b):
    return tuple(p - q for p, q in zip(a, b))


def cruz(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def cuaternion(x, y, z):
    """De los ejes de una base a cuaternión."""
    m = [[x[i], y[i], z[i]] for i in range(3)]
    traza = m[0][0] + m[1][1] + m[2][2]
    if traza > 0:
        s = math.sqrt(traza + 1) * 2
        return ((m[2][1] - m[1][2]) / s, (m[0][2] - m[2][0]) / s, (m[1][0] - m[0][1]) / s, s / 4)
    i = max(range(3), key=lambda k: m[k][k])
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(m[i][i] - m[j][j] - m[k][k] + 1) * 2
    q = [0.0] * 4
    q[i], q[j], q[k], q[3] = s / 4, (m[j][i] + m[i][j]) / s, (m[k][i] + m[i][k]) / s, (m[k][j] - m[j][k]) / s
    return tuple(q)


class Biblioteca:
    def __init__(self, ruta, huesos):
        datos = Path(ruta).read_bytes()
        largo = struct.unpack("<I", datos[12:16])[0]
        self.j = json.loads(datos[20:20 + largo])
        self.b = datos[28 + largo:]
        self.h = huesos
        self.n = self.j["nodes"]
        self.indice = {n["name"]: i for i, n in enumerate(self.n)}
        self.padre = {h: i for i, n in enumerate(self.n) for h in n.get("children", [])}
        self.leidos = {}
        self.reposo = self.articulaciones({})

    def lista(self, k):
        if k not in self.leidos:
            a = self.j["accessors"][k]
            v = self.j["bufferViews"][a["bufferView"]]
            m = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
            d = struct.unpack_from(f"<{a['count'] * m}f", self.b, v.get("byteOffset", 0) + a.get("byteOffset", 0))
            self.leidos[k] = [d[i * m:i * m + m] for i in range(a["count"])]
        return self.leidos[k]

    def animacion(self, nombre):
        return next(a for a in self.j["animations"] if a["name"] == nombre)

    def duracion(self, a):
        return max(self.lista(s["input"])[-1][0] for s in a["samplers"])

    def valores(self, a, t):
        salida = {}
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]
            ts, vs = self.lista(s["input"]), self.lista(s["output"])
            k = 0
            while k < len(ts) - 1 and ts[k + 1][0] <= t:
                k += 1
            q = min(k + 1, len(ts) - 1)
            f = 0.0 if q == k else min(1.0, max(0.0, (t - ts[k][0]) / (ts[q][0] - ts[k][0])))
            p, r = vs[k], vs[q]
            if len(p) == 4 and sum(x * y for x, y in zip(p, r)) < 0:
                r = tuple(-x for x in r)
            v = tuple(x + (y - x) * f for x, y in zip(p, r))
            salida[(c["target"]["node"], c["target"]["path"])] = unidad(v) if len(v) == 4 else v
        return salida

    def articulaciones(self, local):
        hechos = {}

        def mundo(i):
            if i not in hechos:
                n = self.n[i]
                r = local.get((i, "rotation"), n.get("rotation", (0, 0, 0, 1)))
                p = local.get((i, "translation"), n.get("translation", (0, 0, 0)))
                e = local.get((i, "scale"), n.get("scale", (1, 1, 1)))[0]
                if i in self.padre:
                    pp, pq, pe = mundo(self.padre[i])
                    p = tuple(a + b for a, b in zip(pp, girar(pq, [c * pe for c in p])))
                    r, e = por(pq, r), pe * e
                hechos[i] = (tuple(p), tuple(r), e)
            return hechos[i]
        salida = {}
        for clave, nombre in self.h.items():
            if clave == "lados":
                continue
            for lado, letra in zip("id", self.h["lados"]) if clave not in ("cuello", "cabeza") else [("", "")]:
                p, q, _ = mundo(self.indice[nombre + letra])
                # El maniquí mira a +Z: media vuelta.
                salida[clave + lado] = ((-p[0], p[1], -p[2]), (-q[0], q[1], -q[2], q[3]))
        return salida


def fotograma(bib, local):
    a = bib.articulaciones(local)
    p = {k: v[0] for k, v in a.items()}

    def giro(clave):
        r = bib.reposo[clave][1]
        q = unidad(por(a[clave][1], (-r[0], -r[1], -r[2], r[3])))
        return q if q[3] >= 0 else tuple(-c for c in q)
    cadera = tuple((x + y) / 2 for x, y in zip(p["musloi"], p["muslod"]))
    y = unidad(resta(p["cuello"], cadera))
    x = resta(p["brazod"], p["brazoi"])
    x = unidad(resta(x, tuple(c * sum(m * n for m, n in zip(x, y)) for c in y)))
    tronco = cuaternion(x, y, cruz(x, y))
    if tronco[3] < 0:
        tronco = tuple(-c for c in tronco)

    def pierna(v):
        return tuple(c * ESCALA for c in v)

    def brazo(v, hombro):
        return tuple(c * ESCALA_BRAZO for c in resta(v, hombro))

    def pie(v):
        return (v[0] * ESCALA, (v[1] - TOBILLO) * ESCALA, v[2] * ESCALA)
    # Mismo orden que lee movimientos.gd: nueve puntos y cuatro giros.
    partes = [pierna(cadera), pie(p["piei"]), pie(p["pied"]), pierna(p["piernai"]), pierna(p["piernad"]),
              brazo(p["manoi"], p["brazoi"]), brazo(p["manod"], p["brazod"]),
              brazo(p["antebrazoi"], p["brazoi"]), brazo(p["antebrazod"], p["brazod"]),
              tronco, giro("cabeza"), giro("piei"), giro("pied")]
    return [round(c, 4) for parte in partes for c in parte]


def avance(cuadros, duracion):
    """Metros por ciclo con los que el pie apoyado no resbala."""
    pasos = []
    for col in (3, 6):
        bajo = min(c[col + 1] for c in cuadros)
        for a, b in zip(cuadros, cuadros[1:]):
            if max(a[col + 1], b[col + 1]) < bajo + 0.025 and b[col + 2] > a[col + 2]:
                pasos.append(b[col + 2] - a[col + 2])
    pasos.sort()
    return pasos[len(pasos) // 2] * (len(cuadros) - 1) if pasos else 0.0


def main():
    bibs = [Biblioteca(r, h) for r, h in zip(sys.argv[1:3], HUESOS)]
    salida = {}
    for nombre, (cual, original, bucle) in CLIPS.items():
        a = bibs[cual].animacion(original)
        dur = bibs[cual].duracion(a)
        n = max(2, round(dur * FPS))
        cuadros = [fotograma(bibs[cual], bibs[cual].valores(a, dur * i / n)) for i in range(n + 1)]
        ciclo = round(avance(cuadros, dur), 3) if nombre.startswith(("andar", "trotar")) else 0.0
        salida[nombre] = {"duracion": round(dur, 4), "bucle": bucle, "avance": ciclo, "cuadros": cuadros}
        print(f"{nombre}: {n + 1} cuadros, {dur:.2f} s" + (f", {ciclo / dur:.2f} m/s" if ciclo else ""))
    SALIDA.write_text(json.dumps(salida, separators=(",", ":")), encoding="utf-8")
    print(SALIDA, SALIDA.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
