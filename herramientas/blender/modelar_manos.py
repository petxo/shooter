"""Modela la mano y la manga del jugador y las lleva al juego.

    blender --background --factory-startup --python herramientas/blender/modelar_manos.py
    blender --background --factory-startup --python herramientas/blender/modelar_manos.py -- exportar

Lo primero crea modelado/manos/manos.blend desde cero, con una forma (shape key) por postura, y lo
exporta. Con «exportar» solo exporta: es lo que hay que lanzar tras retocar el .blend a mano.

Es una mano izquierda; la derecha es la misma en espejo. Ejes de Godot: el origen es la muñeca, los
dedos van hacia -Z, la palma mira a -Y y el pulgar está hacia +X. Los dedos se cierran solos hasta tocar
lo que agarran (fusil, cerrojo o granada), así que al cambiar esos modelos o AGARRES hay que relanzarlo.
Junto a la malla deja manos.json, con el sitio de cada mano, que lee scripts/manos.gd.
"""
import itertools
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import volumen as vol  # noqa: E402
from volumen import suave  # noqa: E402

RAIZ = Path(__file__).resolve().parents[2]
BLEND = RAIZ / "modelado" / "manos" / "manos.blend"
SALIDA = RAIZ / "godot" / "modelos" / "manos"

# Tamaño respecto a una mano media: el fusil es una carabina corta y fina, y de cerca la mano se come todo.
ESCALA = 0.86
PASO = 0.0017

PIEL = np.array((0.50, 0.395, 0.33))
ROJIZA = np.array((0.50, 0.345, 0.285))
MUGRE = np.array((0.23, 0.185, 0.15))
UNA = np.array((0.50, 0.43, 0.37))
PANO = np.array((0.325, 0.385, 0.475))

# Arranque, largo de los tres huesos, radio y apertura en reposo (grados), del índice al meñique.
DEDOS = [
    ((0.0290, 0.0010, -0.089), (0.037, 0.024, 0.018), 0.0088, -5.0),
    ((0.0098, 0.0030, -0.093), (0.041, 0.027, 0.019), 0.0090, -1.0),
    ((-0.0095, 0.0015, -0.090), (0.038, 0.025, 0.018), 0.0086, 4.0),
    ((-0.0270, -0.0020, -0.082), (0.029, 0.019, 0.016), 0.0076, 10.0)]
REPOSO = (9.0, 13.0, 8.0)
TOPES = (86.0, 100.0, 62.0)
PULGAR = (0.0215, -0.0065, -0.027)
HUESOS_PULGAR = (0.041, 0.031, 0.025)
RADIO_PULGAR = 0.0104
# Hacia dónde se dobla el pulgar.
CIERRE = np.array((-0.86, -0.48, -0.1))

# Qué agarra cada postura y cómo se coloca la mano: dedos y palma en los ejes del fusil, y qué punto de
# la mano va a qué punto del fusil. «pulgar»: adónde va su yema, en los ejes de la mano (sin escalar).
PALMA = (0.0, -0.0165, -0.058)
AGARRES = {
    "cana": dict(derecha=False, dedos=(0.80, 0.12, -0.58), palma=(0.12, 1.0, 0.05), punto=PALMA, destino=(-0.004, -0.056, -0.19), pulgar=(0.034, -0.052, -0.088)),
    "empunar": dict(derecha=True, dedos=(-0.12, -0.45, -0.88), palma=(-1.0, 0.0, 0.1), punto=(0.002, -0.0165, -0.066), destino=(0.0175, -0.083, 0.163), pulgar=(0.032, -0.060, -0.062)),
}


def unidad(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def giro(eje, grados):
    a = math.radians(grados)
    x, y, z = unidad(eje)
    k = np.array(((0, -z, y), (z, 0, -x), (-y, x, 0)))
    return np.eye(3) + math.sin(a) * k + (1 - math.cos(a)) * k @ k


def a_lineal(c):
    return np.asarray(c) ** 2.2


# --- Esqueleto -------------------------------------------------------------------------------------

def dedo(i, dobleces, apertura):
    """Articulaciones del dedo y el giro de cada hueso."""
    p = np.array(DEDOS[i][0])
    lado = giro((0, 1, 0), apertura)
    puntos, giros, total = [p], [], 0.0
    for largo, doblez in zip(DEDOS[i][1], dobleces):
        total += doblez
        g = lado @ giro((1, 0, 0), -total)
        giros.append(g)
        p = p + g @ np.array((0, 0, -largo))
        puntos.append(p)
    return np.array(puntos), giros


def pulgar(direccion, dobleces):
    d = unidad(direccion)
    dentro = unidad(CIERRE - d * (CIERRE @ d))
    eje = np.cross(d, dentro)
    p = np.array(PULGAR)
    puntos, giros, total = [p], [], 0.0
    for largo, doblez in zip(HUESOS_PULGAR, (0.0, *dobleces)):
        total += doblez
        g = giro(eje, total)
        z, y = g @ -d, g @ -dentro
        giros.append(np.stack((np.cross(y, z), y, z), 1))
        p = p + g @ d * largo
        puntos.append(p)
    return np.array(puntos), giros


PULGAR_REPOSO = ((0.66, -0.36, -0.66), (14.0, 10.0))


class Postura:
    def __init__(self, dobleces, pulgar_, aperturas):
        self.cadenas = [dedo(i, dobleces[i], aperturas[i]) for i in range(4)] + [pulgar(*pulgar_)]


def radios(d):
    """Radio en cada articulación y en la yema."""
    r = RADIO_PULGAR if d == 4 else DEDOS[d][2]
    return (r * 1.22, r * 1.02, r * 0.98, r * 0.74) if d == 4 else (r * 1.08, r * 1.0, r * 0.9, r * 0.72)


def distancia_dedo(p, puntos, d):
    r = radios(d)
    total = None
    for h in range(3):
        a, b = puntos[h], puntos[h + 1]
        fin = b - unidad(b - a) * r[3] if h == 2 else b
        # Cada falange se estrecha un poco entre las articulaciones.
        medio = (a + fin) / 2
        fino = (r[h] + r[h + 1]) / 2 * (0.94 if h < 2 else 1.03)
        for s in (vol.cono(p, a, medio, r[h], fino), vol.cono(p, medio, fin, fino, r[h + 1])):
            total = s if total is None else vol.fundir(total, s, 0.003)
    return total


def distancia_palma(p):
    total = None
    muneca = [(0.011, 0.0, 0.0), (0.004, 0.001, 0.0), (-0.004, 0.001, 0.0), (-0.011, 0.0, 0.0)]
    for i in range(4):
        fin = np.array(DEDOS[i][0]) + (0, -0.0015, 0.002)
        s = vol.cono(p, muneca[i], fin, 0.0155, DEDOS[i][2] * 1.14)
        total = s if total is None else vol.fundir(total, s, 0.012)
    # Borde del meñique, almohadillas de la base de los dedos y tendones del dorso.
    total = vol.fundir(total, vol.cono(p, (-0.017, -0.006, -0.016), (-0.0275, -0.006, -0.062), 0.0125, 0.0095), 0.012)
    for i in range(4):
        x, y, z = DEDOS[i][0]
        total = vol.fundir(total, np.linalg.norm(p - (x * 0.97, y - 0.0075, z + 0.009), axis=-1) - 0.0068, 0.008)
        total = vol.fundir(total, np.linalg.norm(p - (x, y + 0.0042, z + 0.001), axis=-1) - 0.0068, 0.006)
        total = vol.fundir(total, vol.cono(p, (x * 0.3, 0.0128, -0.02), (x, y + 0.0078, z + 0.006), 0.0016, 0.0022), 0.005)
    return vol.restar(total, np.linalg.norm(p - (-0.004, -0.050, -0.055), axis=-1) - 0.0365, 0.012)


# --- Agarres ---------------------------------------------------------------------------------------

def leer_obj(ruta):
    puntos, caras = [], []
    for linea in ruta.read_text().splitlines():
        if linea.startswith("v "):
            puntos.append([float(x) for x in linea.split()[1:4]])
        elif linea.startswith("f "):
            c = [int(x.split("/")[0]) - 1 for x in linea.split()[1:]]
            caras += [(c[0], c[i], c[i + 1]) for i in range(1, len(c) - 1)]
    return np.array(puntos), caras


def sitio(a):
    """Base y origen de la muñeca en los ejes del fusil, como hace Mano.sitio()."""
    z = -unidad(a["dedos"])
    palma = np.array(a["palma"], float)
    y = -unidad(palma - z * (palma @ z))
    base = np.stack((np.cross(y, z), y, z), 1)
    punto = np.array(a["punto"]) * ESCALA * ((-1 if a["derecha"] else 1), 1, 1)
    return base, np.array(a["destino"]) - base @ punto


def objeto_en_mano(puntos, caras, a):
    base, origen = sitio(a)
    local = (puntos - origen) @ base
    if a["derecha"]:
        local = local * (-1, 1, 1)
    return BVHTree.FromPolygons([Vector(p / ESCALA) for p in local], caras)


def hueco(arbol, puntos, radio):
    """Lo que falta para tocar el objeto; negativo, si está metido en él."""
    peor = 1.0
    if arbol is None:
        return peor
    for p in puntos:
        cerca, _, _, d = arbol.find_nearest(Vector(p), 0.06)
        if cerca is not None:
            peor = min(peor, d - radio)
    return peor


def tramo(a, b, n=6):
    return [a + (b - a) * t for t in np.linspace(0.1, 1.0, n)]


def cerrar(arbol, i, abierto=(0.0, 0.0, 0.0), topes=TOPES, apertura=0.0, holgura=0.0):
    """Dobla el dedo hasta que cada falange toca el objeto o la palma."""
    angulos, libres = list(abierto), [True, True, True]
    ritmo = np.array((1.0, 1.15, 0.7))
    r = radios(i)
    while any(libres):
        for h in range(3):
            if not libres[h]:
                continue
            nuevo = angulos.copy()
            nuevo[h] = min(topes[h], nuevo[h] + ritmo[h] * 2.0)
            puntos, _ = dedo(i, nuevo, apertura)
            choca = False
            for k in range(h, 3):
                muestras = tramo(puntos[k], puntos[k + 1])
                if hueco(arbol, muestras, r[k + 1] * 0.92 + holgura) < 0:
                    choca = True
                # La yema se apoya en la palma, no la atraviesa.
                if k > 0 and any(p[1] > -0.0125 - r[k + 1] and p[2] > -0.08 for p in muestras):
                    choca = True
            if choca or nuevo[h] >= topes[h]:
                libres[h] = False
                if choca:
                    libres[:h] = [False] * h
            if not choca:
                angulos = nuevo
    return tuple(angulos)


def buscar_pulgar(arbol, destino, radio_yema=0.0):
    """La postura del pulgar que lleva su yema a «destino» sin atravesar el objeto."""
    destino = np.array(destino, float)
    candidatas = []
    for x, y, z in itertools.product(np.linspace(-0.2, 1.0, 9), np.linspace(-1.0, 0.1, 9), np.linspace(-1.0, -0.15, 7)):
        if math.sqrt(x * x + y * y + z * z) < 0.3 or unidad((x, y, z)) @ unidad(PULGAR_REPOSO[0]) < 0.55:
            continue
        for q1, q2 in itertools.product((0, 15, 30, 45), (0, 15, 30, 50)):
            puntos, _ = pulgar((x, y, z), (q1, q2))
            coste = np.linalg.norm(puntos[3] - destino) + 0.00008 * (q1 + q2) + 0.006 * (1 - unidad((x, y, z)) @ unidad(PULGAR_REPOSO[0]))
            candidatas.append((coste, (x, y, z), (q1, q2), puntos))
    candidatas.sort(key=lambda c: c[0])
    mejor = None
    for coste, d, q, puntos in candidatas[:900]:
        r = radios(4)
        for k in (0, 1, 2):
            coste += 6.0 * max(0.0, -hueco(arbol, tramo(puntos[k], puntos[k + 1], 5), r[k + 1] * 0.92))
        if mejor is None or coste < mejor[0]:
            mejor = (coste, d, q)
    return mejor[1:]


def posturas():
    cuerpo = leer_obj(RAIZ / "godot/modelos/berthier/cuerpo.obj")
    cerrojo = leer_obj(RAIZ / "godot/modelos/berthier/cerrojo.obj")
    granada = leer_obj(RAIZ / "godot/modelos/granadas/palanca.obj")
    hechas, datos = {}, {"escala": ESCALA, "sitios": {}, "puntos": {}}

    def anotar(nombre, dobleces, pul, aperturas=(0, 0, 0, 0)):
        print(nombre, [tuple(round(x) for x in d) for d in dobleces], [round(x, 2) for x in pul[0]], pul[1])
        hechas[nombre] = Postura(dobleces, pul, aperturas)

    for nombre, a in AGARRES.items():
        arbol = objeto_en_mano(*cuerpo, a)
        base, origen = sitio(a)
        datos["sitios"][nombre] = {"x": list(base[:, 0]), "y": list(base[:, 1]), "z": list(base[:, 2]), "origen": list(origen)}
        dobleces = [cerrar(arbol, i) for i in range(4)]
        if nombre == "empunar":
            # El índice queda delante del gatillo.
            dobleces[0] = cerrar(arbol, 0, topes=(34.0, 46.0, 30.0))
        anotar(nombre, dobleces, buscar_pulgar(arbol, a["pulgar"]))

    # Cerrojo: el puño se cierra sobre la palanca, que entra por el lado del pulgar, con el pomo en la palma.
    pomo = np.array((0.002, -0.0265, -0.071))
    datos["puntos"]["cerrojo"] = list(pomo * ESCALA)
    puntos, caras = cerrojo
    centro = np.array((0.0166, -0.0623, -0.0022))
    # La palanca apunta hacia abajo en el modelo: aquí va hacia -X, del pulgar a la palma.
    baja = unidad((centro[0], centro[1], 0.0))
    base = np.stack((-baja, np.cross((0, 0, 1.0), baja), (0, 0, 1.0)), 1)
    arbol = BVHTree.FromPolygons([Vector(p) for p in ((puntos - centro) @ base) / ESCALA + pomo], caras)
    dobleces = [cerrar(arbol, i, topes=t) for i, t in enumerate(((78, 92, 48), (84, 96, 55), (86, 98, 58), (86, 98, 58)))]
    anotar("cerrojo", dobleces, buscar_pulgar(arbol, (0.016, -0.055, -0.083)))

    # Pinza, para el peine: el pulgar busca la yema del índice y deja sitio para la chapa.
    dobleces = [(50, 46, 22), (56, 52, 26), (64, 62, 34), (68, 70, 40)]
    punta, giros = dedo(0, dobleces[0], 0.0)
    yema = punta[3] + giros[2] @ np.array((0, -0.016, 0.006))
    pul = buscar_pulgar(None, yema)
    anotar("pinza", dobleces, pul)
    datos["puntos"]["pinza"] = list((punta[3] + pulgar(*pul)[0][3]) / 2 * ESCALA)

    # Granada, atravesada en la palma.
    centro = np.array((0.004, -0.047, -0.066))
    datos["puntos"]["granada"] = list(centro * ESCALA)
    puntos, caras = granada
    # El eje Y de la granada va hacia +X, como la coloca manos.gd.
    en_mano = np.stack((puntos[:, 1], -puntos[:, 0], puntos[:, 2]), 1)
    arbol = BVHTree.FromPolygons([Vector(p) for p in en_mano / ESCALA + centro], caras)
    anotar("granada", [cerrar(arbol, i) for i in range(4)], buscar_pulgar(arbol, (0.024, -0.075, -0.075)))
    return hechas, datos


# --- Malla -----------------------------------------------------------------------------------------

def mano():
    reposo = Postura([REPOSO] * 4, PULGAR_REPOSO, [d[3] for d in DEDOS])
    minimo, maximo = (-0.062, -0.075, -0.2), (0.105, 0.032, 0.026)
    p = vol.rejilla(minimo, maximo, PASO)
    palma = distancia_palma(p)
    campos = [distancia_dedo(p, reposo.cadenas[d][0], d) for d in range(5)]
    dedos = campos[0]
    for d in range(1, 4):
        dedos = vol.fundir(dedos, campos[d], 0.0025)
    todo = vol.fundir(palma, dedos, 0.007)
    # El pulgar arrastra la bola de la palma y la membrana con el índice.
    todo = vol.fundir(todo, vol.fundir(campos[4], vol.cono(p, (0.012, -0.008, -0.022), reposo.cadenas[4][0][1] + (-0.004, 0, 0), 0.0135, 0.0105), 0.008), 0.014)
    puntos, caras = vol.malla(todo, minimo, PASO)
    aristas = vol.vecinos(caras)
    puntos = vol.alisar(puntos, aristas, 3, 0.4)
    n = vol.normales(puntos, caras)

    # A qué dedo pertenece cada vértice y cuánto sigue a cada hueso.
    d_dedos = np.stack([distancia_dedo(puntos, reposo.cadenas[d][0], d) for d in range(5)], 1)
    pesos = np.zeros((len(puntos), 16))
    parte = np.exp(-np.maximum(d_dedos[:, :4] - d_dedos[:, :4].min(1, keepdims=True), 0) / 0.0012)
    parte /= parte.sum(1, keepdims=True)
    union = suave(d_dedos[:, :4].min(1), 0.012, 0.004)
    del_pulgar = suave(distancia_palma(puntos) - d_dedos[:, 4], -0.005, 0.006)
    largos = np.zeros((len(puntos), 5))
    for d in range(5):
        cadena, giros = reposo.cadenas[d]
        r = radios(d)
        cuota = del_pulgar if d == 4 else parte[:, d] * union * (1 - del_pulgar)
        pasa = []
        for h in range(3):
            eje = -giros[h][:, 2] if h == 0 else unidad(-giros[h][:, 2] - giros[h - 1][:, 2])
            avance = (puntos - cadena[h]) @ eje
            ancho = r[h] * (1.0 if h else (1.5 if d == 4 else 1.1))
            pasa.append(suave(avance, -ancho, ancho))
        pesos[:, 1 + d * 3] = cuota * pasa[0] * (1 - pasa[1])
        pesos[:, 2 + d * 3] = cuota * pasa[0] * pasa[1] * (1 - pasa[2])
        pesos[:, 3 + d * 3] = cuota * pasa[0] * pasa[1] * pasa[2]
    pesos = vol.alisar(pesos, aristas, 3)
    pesos[:, 0] = 0
    pesos[:, 0] = np.maximum(0, 1 - pesos.sum(1))
    pesos /= pesos.sum(1, keepdims=True)

    color, relieve = pintar(puntos, n, reposo, d_dedos, todo, minimo)
    puntos = puntos + n * relieve[:, None]
    return puntos, caras, aristas, pesos, color, reposo


def pintar(puntos, n, reposo, d_dedos, todo, minimo):
    color = np.tile(PIEL, (len(puntos), 1))
    relieve = np.zeros(len(puntos))

    def mezclar(tono, cuanto):
        color[:] = color + (tono - color) * np.clip(cuanto, 0, 1)[:, None]

    ruido = np.array([noise.noise(Vector(q * 45)) for q in puntos])
    fino = np.array([noise.noise(Vector(q * 260)) for q in puntos])
    mezclar(ROJIZA, 0.35 * suave(-n[:, 1], 0.1, 0.8) + 0.25 * ruido)
    cual = d_dedos.argmin(1)
    for d in range(5):
        cadena, giros = reposo.cadenas[d]
        r = radios(d)
        mio = (cual == d) & (d_dedos[:, d] < 0.004)
        for h in range(3):
            local = (puntos - cadena[h]) @ giros[h]
            dorso = n @ giros[h][:, 1]
            cerca = np.exp(-(local[:, 2] / (r[h] * 0.75)) ** 2)
            ancho = mio if h or d == 4 else d_dedos[:, d] < 0.008
            mezclar(ROJIZA, 0.75 * cerca * ancho * suave(dorso, 0.0, 0.7))
            if h:
                # Arrugas sobre los nudillos y pliegues por dentro.
                arrugas = np.sin(local[:, 2] / r[h] * 9.0) * cerca * mio * suave(dorso, 0.3, 0.8)
                relieve += arrugas * 0.00016
                mezclar(MUGRE, 0.35 * np.maximum(arrugas * -1, 0))
                pliegue = np.exp(-(local[:, 2] / 0.0011) ** 2) * mio * suave(-dorso, 0.1, 0.6)
                relieve -= pliegue * 0.0004
                mezclar(MUGRE, 0.5 * pliegue)
        # Uña: placa algo levantada, con mugre en el borde.
        largo = np.linalg.norm(cadena[3] - cadena[2])
        local = (puntos - cadena[2]) @ giros[2]
        u = local[:, 0] / (r[3] * 0.86)
        v = (-local[:, 2] - largo * 0.68) / (r[3] * 0.98)
        forma = (np.abs(u) ** 3 + np.abs(v) ** 3) ** (1 / 3)
        encima = mio * suave(n @ giros[2][:, 1], 0.05, 0.3)
        placa = suave(forma, 1.05, 0.88) * encima
        relieve += placa * 0.00035
        mezclar(UNA, placa)
        mezclar(MUGRE, 0.75 * np.exp(-((forma - 1.05) / 0.12) ** 2) * encima)
    # Sombra y mugre en los rincones: cuánto volumen hay enfrente de cada punto.
    tapado = np.zeros(len(puntos))
    for lejos in (0.004, 0.009):
        q = np.round((puntos + n * lejos - minimo) / PASO).astype(int)
        q = np.clip(q, 0, np.array(todo.shape) - 1)
        tapado += np.clip(1 - todo[q[:, 0], q[:, 1], q[:, 2]] / lejos, 0, 1) * 0.5
    mezclar(MUGRE, 0.75 * suave(tapado, 0.12, 0.8))
    mezclar(MUGRE, 0.3 * suave(ruido + fino * 0.7, -0.15, 0.9))
    return color, relieve


def posar(puntos, pesos, reposo, postura):
    salida = puntos * pesos[:, :1]
    for d in range(5):
        for h in range(3):
            de, a = reposo.cadenas[d], postura.cadenas[d]
            g = a[1][h] @ de[1][h].T
            salida += pesos[:, 1 + d * 3 + h:2 + d * 3 + h] * ((puntos - de[0][h]) @ g.T + a[0][h])
    # Al doblar, los codos de los dedos se aplastan: se devuelve su grosor.
    antes = np.stack([distancia_dedo(puntos, reposo.cadenas[d][0], d) for d in range(5)], 1)
    for d in range(5):
        cuota = pesos[:, 2 + d * 3] + pesos[:, 3 + d * 3] + 0.5 * pesos[:, 1 + d * 3]
        cuota = suave(cuota, 0.45, 0.95) * (np.abs(antes[:, d]) < 0.003)
        if not cuota.any():
            continue
        for _ in range(2):
            e = 0.0002
            f = lambda q: distancia_dedo(q, postura.cadenas[d][0], d)  # noqa: E731
            ahora = f(salida)
            g = np.stack([f(salida + np.eye(3)[k] * e) - ahora for k in range(3)], 1) / e
            falta = np.clip(antes[:, d] - ahora, 0, 0.004)
            salida += g * (falta * cuota)[:, None]
    return salida


def manga():
    """Muñeca, puño vuelto y manga con pliegues. Va hacia +Z desde la muñeca."""
    vueltas = 56
    a = np.arange(vueltas) * 2 * math.pi / vueltas
    filas, colores = [], []

    def fila(z, ancho, alto, tono, bulto=0.0, y=0.0):
        r = 1.0 + bulto
        filas.append(np.stack((np.cos(a) * ancho * r, np.sin(a) * alto * r + y, np.full(vueltas, z) if np.isscalar(z) else z), 1))
        colores.append(np.tile(tono, (vueltas, 1)) if np.ndim(tono) == 1 else tono)

    grupos = []
    for z, k in ((-0.0125, 0.05), (-0.012, 0.35), (-0.0095, 0.65), (-0.005, 0.87), (0.002, 0.98), (0.012, 1.0), (0.05, 1.08)):
        fila(z, 0.0232 * k, 0.0135 * k, PIEL * (1 - suave(z, 0.0, 0.025) * 0.55))
    grupos.append(len(filas))
    borde = PANO * 0.55
    for z, w in ((0.045, 0.0255), (0.0215, 0.0265)):
        fila(z, w, w * 0.8, borde * 0.7)
    onda = 0.025 * np.sin(a * 3 + 0.6) + 0.015 * np.sin(a * 5 + 2)
    for z, w, t in ((0.0195, 0.0305, 0.75), (0.0200, 0.0322, 0.95), (0.026, 0.0332, 1.0), (0.044, 0.0340, 1.03), (0.062, 0.0349, 1.0), (0.0735, 0.0353, 0.95), (0.0755, 0.0345, 0.7), (0.0752, 0.0325, 0.45)):
        fila(z + onda * 0.02, w * 0.92, w * 0.78, PANO * t, onda * suave(z, 0.02, 0.06))
    for i in range(110):
        z = 0.0755 + i * 0.0034
        s = (z - 0.0755) / 0.374
        ancho = 0.0296 + 0.0165 * suave(s, 0.0, 0.8)
        # Pliegues en diagonal, más hondos cerca del puño y del codo.
        fuerza = 0.55 + 0.6 * math.exp(-((s - 0.08) / 0.12) ** 2) + 0.7 * math.exp(-((s - 0.72) / 0.2) ** 2)
        f1 = z * 165 + 1.7 * np.sin(a + 0.5) + 0.8 * np.sin(a * 2 + s * 7)
        f2 = z * 92 - 2.1 * np.sin(a - 0.9) + 1.1 * np.sin(a * 2 - s * 5 + 1)
        zona1 = 0.5 + 0.5 * np.sin(a * 1.0 + z * 21)
        zona2 = 0.5 + 0.5 * np.sin(a * 2.0 - z * 27 + 2)
        pliegue = zona1 * (1 - np.abs(np.sin(f1 / 2)) * 2) * 0.026 + zona2 * (1 - np.abs(np.sin(f2 / 2)) * 2) * 0.034
        pliegue = pliegue * fuerza + 0.012 * np.sin(a * 3 + z * 40)
        entrada = suave(z, 0.0755, 0.088)
        tono = PANO * np.clip(0.93 + pliegue * 5.5, 0.6, 1.12)[:, None]
        # Barro seco en la parte de abajo.
        barro = np.array([noise.noise(Vector((math.cos(x) * 1.2, math.sin(x) * 1.2, z * 24))) for x in a])
        tono = tono + (np.array((0.30, 0.255, 0.195)) - tono) * (0.6 * suave(barro - 0.25 * np.sin(a), 0.15, 0.65))[:, None]
        fila(z, ancho, ancho * 0.88, tono * (0.55 + 0.45 * entrada), pliegue * entrada)
    puntos, color = np.concatenate(filas), np.concatenate(colores)
    # El paño llega casi a la mano y tapa la muñeca cuando se dobla.
    puntos[grupos[0] * vueltas:, 2] -= 0.009
    caras = []
    for i in range(len(filas) - 1):
        if i + 1 == grupos[0]:
            continue
        for g in range(vueltas):
            h = (g + 1) % vueltas
            caras.append([i * vueltas + g, i * vueltas + h, (i + 1) * vueltas + h, (i + 1) * vueltas + g])
    caras.append(list(range(vueltas))[::-1])
    # Dos botones en el costado del puño.
    for z in (0.026, 0.049):
        for radio, alto, tono in ((0.0044, 0.0, 0.5), (0.0044, 0.0018, 0.8), (0.0028, 0.0023, 0.95)):
            b = np.arange(12) * 2 * math.pi / 12
            inicio = len(puntos)
            y = 0.0262 + alto
            puntos = np.concatenate((puntos, np.stack((-0.004 + np.cos(b) * radio, np.full(12, y + 0.0002), z + np.sin(b) * radio), 1)))
            color = np.concatenate((color, np.tile(np.array((0.33, 0.28, 0.19)) * tono, (12, 1))))
            if alto:
                caras += [[inicio - 12 + k, inicio - 12 + (k + 1) % 12, inicio + (k + 1) % 12, inicio + k][::-1] for k in range(12)]
        caras.append([inicio + k for k in range(12)][::-1])
    return puntos, caras, color


# --- Blender ---------------------------------------------------------------------------------------

def a_blender(p):
    return np.stack((p[:, 0], -p[:, 2], p[:, 1]), 1)


def crear(nombre, puntos, caras, color):
    malla = bpy.data.meshes.new(nombre)
    malla.from_pydata(a_blender(puntos).tolist(), [], caras)
    capa = malla.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    capa.data.foreach_set("color", np.concatenate((a_lineal(np.clip(color, 0, 1)), np.ones((len(color), 1))), 1).astype(np.float32).ravel())
    malla.polygons.foreach_set("use_smooth", [True] * len(caras))
    malla.update()
    objeto = bpy.data.objects.new(nombre, malla)
    bpy.context.scene.collection.objects.link(objeto)
    return objeto


def modelar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hechas, datos = posturas()
    puntos, caras, _, pesos, color, reposo = mano()
    objeto = crear("mano", puntos * ESCALA, caras, color)
    objeto.shape_key_add(name="reposo")
    for nombre, postura in hechas.items():
        clave = objeto.shape_key_add(name=nombre, from_mix=False)
        clave.value = 0.0
        clave.data.foreach_set("co", a_blender(posar(puntos, pesos, reposo, postura) * ESCALA).astype(np.float32).ravel())
    print("mano", len(puntos), "vértices")
    crear("manga", *manga())
    bpy.context.scene["agarres"] = json.dumps(datos)
    BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), compress=True)


def exportar():
    bpy.ops.wm.open_mainfile(filepath=str(BLEND))
    SALIDA.mkdir(parents=True, exist_ok=True)
    datos = json.loads(bpy.context.scene["agarres"])

    def corto(x):
        return {k: corto(v) for k, v in x.items()} if isinstance(x, dict) else [round(v, 5) for v in x] if isinstance(x, list) else x
    (SALIDA / "manos.json").write_text(json.dumps(corto(datos), indent="\t") + "\n", encoding="utf-8", newline="\n")
    bpy.ops.export_scene.gltf(
        filepath=str(SALIDA / "manos.glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False,
        export_morph=True, export_morph_normal=True, export_morph_tangent=False, export_texcoords=False, export_skins=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False)


if "exportar" not in sys.argv:
    modelar()
exportar()
