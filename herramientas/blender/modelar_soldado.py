"""Modela a los soldados y los lleva al juego: frances, aleman (guerrera) y aleman_abrigo.

    blender --background --factory-startup --python herramientas/blender/modelar_soldado.py -- aleman
    blender --background --factory-startup --python herramientas/blender/modelar_soldado.py -- exportar aleman

Lo primero crea modelado/soldados/aleman.blend desde cero y lo exporta; sin nombre, los tres. Con
«exportar» solo exporta: es lo que hay que lanzar tras retocar el .blend a mano.

Ejes de Godot: Y arriba y el frente hacia -Z. Es una malla con huesos sueltos, sin jerarquía, porque
scripts/figura.gd coloca cada uno por su cuenta. Están modelados con los brazos en diagonal, y
huesos.json, común a todos, guarda ahí el sitio de cada hueso (REPOSO). Las manos son las del jugador, ya cerradas
sobre el fusil. La segunda UV dice de qué está hecho cada trozo (TIPOS), para soldado.gdshader.
"""
import json
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector, kdtree, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))
import volumen as vol  # noqa: E402
from volumen import suave  # noqa: E402

RAIZ = Path(__file__).resolve().parents[2]
BLENDS = RAIZ / "modelado" / "soldados"
SALIDA = RAIZ / "godot" / "modelos" / "soldados"

azar = random.Random(1918)

PANO = np.array((0.36, 0.435, 0.545))
PANTALON = np.array((0.335, 0.405, 0.51))
VENDA = np.array((0.315, 0.375, 0.465))
CASCO = np.array((0.245, 0.30, 0.375))
CUERO = np.array((0.375, 0.25, 0.16))
CUERO_OSCURO = np.array((0.265, 0.165, 0.11))
LONA = np.array((0.62, 0.57, 0.47))
BOTA = np.array((0.27, 0.205, 0.155))
SUELA = np.array((0.13, 0.105, 0.085))
METAL = np.array((0.36, 0.35, 0.33))
PIEL = np.array((0.585, 0.465, 0.395))
ROJIZA = np.array((0.575, 0.39, 0.33))
PELO = np.array((0.20, 0.135, 0.09))
BARRO = np.array((0.33, 0.28, 0.21))
CRAVATA = np.array((0.27, 0.42, 0.60))

# Lo que cambia en los alemanes: gris de campaña y cuero marrón.
GRIS = {
    "PANO": np.array((0.39, 0.39, 0.35)), "PANTALON": np.array((0.365, 0.365, 0.335)), "VENDA": np.array((0.35, 0.345, 0.305)),
    "CASCO": np.array((0.27, 0.275, 0.25)), "CUERO": np.array((0.295, 0.21, 0.15)), "CUERO_OSCURO": np.array((0.22, 0.155, 0.11)),
    "LONA": np.array((0.44, 0.415, 0.33)), "BOTA": np.array((0.205, 0.155, 0.12)), "PELO": np.array((0.27, 0.19, 0.12)),
    "PIEL": np.array((0.60, 0.475, 0.405)), "ANCHO_CARA": 1.05, "NARIZ": 0.94,
}
VIVO = np.array((0.42, 0.13, 0.11))
LATON = np.array((0.47, 0.42, 0.30))
ANCHO_CARA = NARIZ = 1.0

TIPOS = {"pano": 0.0, "cuero": 1.0, "piel": 2.0, "metal": 3.0, "lona": 4.0, "vidrio": 5.0}

CADERA = 0.94
MUSLO, PIERNA, BRAZO, ANTEBRAZO = 0.44, 0.42, 0.29, 0.265
HOMBRO = np.array((0.185, 0.42, 0.0))
CUELLO = 0.52
ABRE = math.radians(48)

HUESOS = ["torso", "cabeza", "musloi", "muslod", "piernai", "piernad", "botai", "botad", "brazoi", "brazod", "antebrazoi", "antebrazod", "manoi", "manod"]


def base_colgada(d):
    """Base de un hueso que va hacia «d», con la espalda en +Z."""
    y = -np.asarray(d, float)
    z = np.array((0.0, 0.0, 1.0))
    z = z - y * (y @ z)
    z /= np.linalg.norm(z)
    return np.stack((np.cross(y, z), y, z), 1)


def reposo():
    """Base y origen de cada hueso con el cuerpo tal como se modela."""
    r = {"torso": (np.eye(3), np.array((0, CADERA, 0.0))), "cabeza": (np.eye(3), np.array((0, CADERA + CUELLO, 0.0)))}
    for letra, s in (("i", -1.0), ("d", 1.0)):
        for nombre, alto in (("muslo", CADERA), ("pierna", CADERA - MUSLO), ("bota", CADERA - MUSLO - PIERNA)):
            r[nombre + letra] = (np.eye(3), np.array((s * 0.09, alto, 0.0)))
        d = np.array((s * math.sin(ABRE), -math.cos(ABRE), 0.0))
        hombro = HOMBRO * (s, 1, 1) + (0, CADERA, 0)
        r["brazo" + letra] = (base_colgada(d), hombro)
        r["antebrazo" + letra] = (base_colgada(d), hombro + d * BRAZO)
        # Mano: dedos hacia -Z, palma hacia -Y, mirando al cuerpo.
        palma = np.array((-s * math.cos(ABRE), -math.sin(ABRE), 0.0))
        r["mano" + letra] = (np.stack((np.cross(-palma, -d), -palma, -d), 1), hombro + d * (BRAZO + ANTEBRAZO))
    return r


REPOSO = reposo()
AZ = {"i": -1.0, "d": 1.0}


class Pieza:
    """Trozo de la malla: puntos, caras, color por vértice, peso de cada hueso y material."""

    def __init__(self, puntos, caras, color, tipo, pesos, suaves=True):
        self.puntos = np.asarray(puntos, float)
        self.caras = [list(c) for c in caras]
        n = len(self.puntos)
        color = np.asarray(color, float)
        self.color = np.tile(color, (n, 1)) if color.ndim == 1 else color
        self.tipo = TIPOS[tipo]
        if isinstance(pesos, str):
            nombre, pesos = pesos, np.zeros((n, len(HUESOS)))
            pesos[:, HUESOS.index(nombre)] = 1.0
        self.pesos = pesos
        self.suaves = suaves


piezas = []


def poner(*a, **k):
    piezas.append(Pieza(*a, **k))
    return piezas[-1]


# --- Formas ----------------------------------------------------------------------------------------

def elipsoide(p, c, r):
    q = p - np.asarray(c, float)
    r = np.asarray(r, float)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def malla(funcion, minimo, maximo, paso, triangulos=0, bulto=None, alisado=1):
    p = vol.rejilla(minimo, maximo, paso)
    puntos, caras = vol.malla(funcion(p), minimo, paso)
    puntos = vol.alisar(puntos, vol.vecinos(caras), alisado, 0.4)
    if bulto is not None:
        puntos = puntos + vol.normales(puntos, caras) * bulto(puntos)[:, None]
    return reducir(puntos, caras, triangulos) if triangulos else (puntos, caras)


def reducir(puntos, caras, triangulos):
    datos = bpy.data.meshes.new("temporal")
    datos.from_pydata(np.asarray(puntos).tolist(), [], caras)
    objeto = bpy.data.objects.new("temporal", datos)
    bpy.context.scene.collection.objects.link(objeto)
    cambio = objeto.modifiers.new("Reducir", "DECIMATE")
    cambio.ratio = min(1.0, triangulos / sum(len(c) - 2 for c in caras))
    lista = objeto.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    salida = np.array([v.co[:] for v in lista.vertices]), [list(f.vertices) for f in lista.polygons]
    bpy.data.objects.remove(objeto)
    return salida


def ruido(p, escala, salto=0.0):
    e = np.asarray(escala, float) * np.ones(3)
    return np.array([noise.noise(Vector(q * e + salto)) for q in p])


def tubo(anillos, cerrado=True):
    """Une anillos de igual número de puntos. Con «cerrado», también tapa los extremos."""
    n = len(anillos[0])
    caras = [[i * n + g, i * n + (g + 1) % n, (i + 1) * n + (g + 1) % n, (i + 1) * n + g] for i in range(len(anillos) - 1) for g in range(n)]
    if cerrado:
        caras += [list(range(n))[::-1], [(len(anillos) - 1) * n + g for g in range(n)]]
    return orientar(np.concatenate(anillos), caras)


def orientar(puntos, caras):
    c = puntos.mean(0)
    v = sum((puntos[f[0]] - c) @ np.cross(puntos[f[i]] - c, puntos[f[i + 1]] - c) for f in caras for i in range(1, len(f) - 1))
    return puntos, [f[::-1] for f in caras] if v < 0 else caras


def lamina(fuera, dentro):
    """Tela con grosor: dos rejillas [filas][columnas] de puntos, cosidas por el borde."""
    f, c = fuera.shape[:2]
    puntos = np.concatenate((fuera.reshape(-1, 3), dentro.reshape(-1, 3)))
    k = f * c
    caras = []
    for i in range(f - 1):
        for j in range(c - 1):
            q = [i * c + j, i * c + j + 1, (i + 1) * c + j + 1, (i + 1) * c + j]
            caras += [q, [x + k for x in q[::-1]]]
    borde = [j for j in range(c)] + [i * c + c - 1 for i in range(1, f)] + [(f - 1) * c + j for j in range(c - 2, -1, -1)] + [i * c for i in range(f - 2, 0, -1)]
    for a, b in zip(borde, borde[1:] + borde[:1]):
        caras.append([b, a, a + k, b + k])
    return orientar(puntos, caras)


def caja(centro, tamano, base=np.eye(3), canto=0.006, abombar=0.0):
    """Caja de aristas matadas. «abombar» hincha la cara -Z."""
    mitad = np.asarray(tamano, float) / 2
    anillos = []
    for z, k in ((-1.0, canto), (-1.0 + canto / mitad[2], 0.0), (1.0 - canto / mitad[2], 0.0), (1.0, canto)):
        x, y = mitad[0] - k, mitad[1] - k
        r = min(canto * 1.4, x * 0.5, y * 0.5)
        fila = [(x - r, -y), (x, -y + r), (x, y - r), (x - r, y), (-x + r, y), (-x, y - r), (-x, -y + r), (-x + r, -y)]
        anillos.append(np.array([(a, b, z * mitad[2]) for a, b in fila]))
    anillos[0][:, 2] -= abombar
    puntos, caras = tubo(anillos)
    return puntos @ np.asarray(base).T + centro, caras


def hacia(z, arriba=(0, 1, 0)):
    """Base cuyo -Z mira hacia «z»."""
    z = -np.asarray(z, float) / np.linalg.norm(z)
    x = np.cross(arriba, z)
    x /= np.linalg.norm(x)
    return np.stack((x, np.cross(z, x), z), 1)


def cilindro(a, b, radios, lados=10):
    a, b = np.asarray(a, float), np.asarray(b, float)
    base = hacia(b - a, (0, 1, 0) if abs((b - a)[1]) < 0.9 * np.linalg.norm(b - a) else (0, 0, 1))
    g = np.arange(lados) * 2 * math.pi / lados
    anillos = [a + (b - a) * t + np.outer(np.cos(g) * r, base[:, 0]) + np.outer(np.sin(g) * r, base[:, 1]) for t, r in radios]
    return tubo(anillos)


# --- Capote ----------------------------------------------------------------------------------------

_ALTURAS = np.linspace(-0.12, 0.56, 400)


def _perfil(tabla):
    v = np.interp(_ALTURAS, [t[0] for t in tabla], [t[1] for t in tabla])
    lleno = np.pad(v, 18, mode="edge")
    return np.convolve(lleno, np.ones(37) / 37, "valid")


ANCHO = _perfil([(-0.12, 0.170), (0.0, 0.168), (0.055, 0.150), (0.12, 0.166), (0.22, 0.176), (0.32, 0.178), (0.40, 0.150), (0.46, 0.098), (0.50, 0.070), (0.56, 0.060)])
FONDO = _perfil([(-0.12, 0.140), (0.0, 0.134), (0.055, 0.116), (0.12, 0.132), (0.22, 0.138), (0.32, 0.137), (0.40, 0.116), (0.46, 0.086), (0.50, 0.068), (0.56, 0.060)])


def brazo_en(p, s):
    """Avance por el brazo desde el hombro y distancia a su eje."""
    d = np.array((s * math.sin(ABRE), -math.cos(ABRE), 0.0))
    q = p - (HOMBRO * (s, 1, 1) + (0, CADERA, 0))
    avance = q @ d
    return avance, np.linalg.norm(q - avance[..., None] * d, axis=-1), d


def d_tronco(p):
    y = p[..., 1] - CADERA
    a, b = np.interp(y, _ALTURAS, ANCHO), np.interp(y, _ALTURAS, FONDO)
    # Sección algo cuadrada: espalda y pecho planos.
    r = (np.abs(p[..., 0] / a) ** 2.3 + np.abs((p[..., 2] - 0.004) / b) ** 2.3) ** (1 / 2.3)
    d = (r - 1.0) * np.minimum(a, b)
    return np.maximum(d, np.maximum(-0.03 - y, y - 0.5))


def d_brazo(p, s):
    hombro = HOMBRO * (s, 1, 1) + (0, CADERA, 0)
    d = np.array((s * math.sin(ABRE), -math.cos(ABRE), 0.0))
    codo, puno = hombro + d * BRAZO, hombro + d * (BRAZO + ANTEBRAZO)
    t = vol.cono(p, (s * 0.085, CADERA + 0.425, 0.0), hombro, 0.056, 0.060)
    t = vol.fundir(t, vol.cono(p, hombro, codo, 0.060, 0.056), 0.03)
    t = vol.fundir(t, vol.cono(p, codo, puno + d * 0.03, 0.057, 0.052), 0.02)
    # El puño, algo más ancho y cortado.
    t = vol.fundir(t, vol.cono(p, puno - d * 0.10, puno + d * 0.03, 0.052, 0.0575), 0.006)
    return np.maximum(t, (p - puno) @ d + 0.004)


def d_capote(p):
    return vol.fundir(vol.fundir(d_tronco(p), d_brazo(p, -1.0), 0.05), d_brazo(p, 1.0), 0.05)


def pliegues(p):
    y = p[:, 1] - CADERA
    fi = np.arctan2(p[:, 0], -p[:, 2])
    x = np.abs(p[:, 0])
    n = ruido(p, (9, 5, 9))
    # Frunces sobre el cinturón y arrugas que bajan de los hombros.
    fuera = np.sin(fi * 15 + n * 5) * np.exp(-((y - 0.105) / 0.045) ** 2) * 0.0045
    fuera += (0.5 - np.abs(ruido(p, (13, 3.2, 13), 7.0)) * 3.0) * 0.006 * suave(y, 0.06, 0.16) * suave(0.2 - x, 0.0, 0.03)
    for s in (-1.0, 1.0):
        avance, _, _ = brazo_en(p, s)
        q = p - (HOMBRO * (s, 1, 1) + (0, CADERA, 0))
        giro = np.arctan2(q[:, 2], q[:, 0] * s * math.cos(ABRE) + q[:, 1] * math.sin(ABRE))
        en = suave(p[:, 0] * s, 0.17, 0.23) * suave(BRAZO + ANTEBRAZO - 0.055 - avance, 0.0, 0.03)
        f1 = np.abs(np.sin(avance * 34 + 1.3 * np.sin(giro + 0.4) + n * 2.0))
        f2 = np.abs(np.sin(avance * 21 - 1.7 * np.sin(giro - 1.0) + 1.0 - n * 2.0))
        codo = np.exp(-((avance - BRAZO) / 0.09) ** 2)
        fuera += en * ((0.55 - f1) * 0.0060 * (0.3 + codo) + (0.5 - f2) * 0.0045)
    return fuera


def embarrar(p, color, desde, hasta, fuerza=0.8):
    """Barro que sube desde abajo, con el borde irregular."""
    m = suave(desde + (hasta - desde) * (0.5 + ruido(p, 14, 3.0) * 1.1) - p[:, 1], -0.05, 0.10) * fuerza
    salpica = suave(ruido(p, 26, 11.0), 0.28, 0.5) * suave(1.25 - p[:, 1], 0.0, 0.7) * 0.6
    m = np.maximum(m, salpica)[:, None]
    return color + (BARRO * (0.9 + 0.35 * ruido(p, 40)[:, None]) - color) * m


def pesos_capote(p):
    w = np.zeros((len(p), len(HUESOS)))
    resto = np.ones(len(p))
    d_t = d_tronco(p)
    for letra, s in AZ.items():
        avance, _, _ = brazo_en(p, s)
        cerca = suave(d_t - d_brazo(p, s), -0.035, 0.045)
        del_brazo = cerca * suave(avance, -0.075, 0.075) * (p[:, 0] * s > 0)
        codo = suave(avance, BRAZO - 0.055, BRAZO + 0.055)
        w[:, HUESOS.index("brazo" + letra)] = del_brazo * (1 - codo)
        w[:, HUESOS.index("antebrazo" + letra)] = del_brazo * codo
        resto -= del_brazo
    w[:, 0] = np.maximum(resto, 0)
    return w / w.sum(1, keepdims=True)


def capote():
    p, caras = malla(d_capote, (-0.68, 0.87, -0.21), (0.68, 1.47, 0.21), 0.0085, 6400, pliegues)
    hondo = -pliegues(p) * 16
    color = PANO * (1.0 - np.clip(hondo, -0.12, 0.32) + 0.05 * ruido(p, 22))[:, None]
    # Sisa y costura del puño, algo más oscuras.
    for s in (-1.0, 1.0):
        avance, _, _ = brazo_en(p, s)
        color *= (1 - 0.22 * np.exp(-((avance - BRAZO - ANTEBRAZO + 0.10) / 0.006) ** 2) * (p[:, 0] * s > 0.3))[:, None]
    color *= (1 - 0.3 * np.exp(-((p[:, 1] - CADERA - 0.085) / 0.012) ** 2) * (np.abs(p[:, 0]) < 0.2))[:, None]
    w = vol.alisar(pesos_capote(p), vol.vecinos(caras), 5)
    poner(p, caras, embarrar(p, color, 0.6, 0.95, 0.5), "pano", w / w.sum(1, keepdims=True))
    return p, w


def radio_faldon(fi, y):
    """Punto del faldón: «fi» desde el frente, «y» bajo la cadera."""
    baja = np.clip((0.05 - y) / 0.47, 0, 1)
    a = 0.157 + 0.088 * baja ** 0.75
    b = 0.121 + 0.098 * baja ** 0.8
    onda = (np.sin(fi * 7 + 0.7) * 0.6 + np.sin(fi * 11 + 2.0) * 0.4) * 0.017 * baja
    return a + onda, b + onda


def en_faldon(fi, y, fuera):
    a, b = radio_faldon(fi, y)
    return np.stack((np.sin(fi) * (a + fuera), CADERA + y, 0.004 - np.cos(fi) * (b + fuera)), -1)


def pesos_faldon(p):
    y = CADERA - p[:, 1]
    w = np.zeros((len(p), len(HUESOS)))
    atras = suave(p[:, 2], -0.05, 0.14)
    tira = suave(y, 0.0, 0.34) * (0.88 - 0.42 * atras)
    derecha = suave(p[:, 0], -0.075, 0.075)
    w[:, HUESOS.index("muslod")] = tira * derecha
    w[:, HUESOS.index("musloi")] = tira * (1 - derecha)
    w[:, 0] = 1 - tira
    return w


def faldon(bajo=None, abre=5):
    """La falda. La del capote lleva las puntas de delante vueltas; con «bajo» va recta y cerrada hasta ahí."""
    filas, columnas = 11, 61
    fi = np.radians(np.linspace(abre, 360 - abre, columnas))
    desde_frente = np.degrees(np.minimum(fi, 2 * math.pi - fi))
    largo = -0.045 - 0.365 * suave(desde_frente, -14, 72) ** 1.1
    if bajo is not None:
        largo = bajo + 0.02 * np.exp(-(desde_frente / 14) ** 2)
    v = np.linspace(0, 1, filas)[:, None]
    y = 0.05 + (largo[None, :] - 0.05) * v
    f = np.broadcast_to(fi, y.shape)
    p, caras = lamina(en_faldon(f, y, 0.003), en_faldon(f, y, -0.004))
    giro = np.arctan2(p[:, 0], -p[:, 2])
    tono = 0.97 + 0.10 * np.sin(giro * 7 + 0.7) * suave(CADERA - p[:, 1], 0.0, 0.3)
    poner(p, caras, embarrar(p, PANO * tono[:, None], 0.50, 0.80, 0.75), "pano", pesos_faldon(p))
    if bajo is not None:
        return
    # Las vueltas: un triángulo sobre la falda, de un azul algo más oscuro por el revés del paño.
    n = 9
    for s in (1.0, -1.0):
        a, b, c = np.array((6.0, -0.012)), np.array((71.0, -0.405)), np.array((112.0, -0.135))
        u, t = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n), indexing="ij")
        q = a + (b - a) * u[..., None] + (c - b) * (t * u)[..., None]
        ang = np.radians(q[..., 0]) * s
        p, caras = lamina(en_faldon(ang, q[..., 1], 0.014 - 0.004 * u), en_faldon(ang, q[..., 1], 0.005))
        color = PANO * (0.86 + 0.06 * ruido(p, 20))[:, None]
        poner(p, caras, embarrar(p, color, 0.48, 0.74, 0.7), "pano", pesos_faldon(p))


# --- Piernas ---------------------------------------------------------------------------------------

def pesos_pierna(p, letra):
    y = p[:, 1]
    w = np.zeros((len(p), len(HUESOS)))
    ingle = suave(y, CADERA + 0.05, CADERA - 0.08)
    rodilla = suave(y, CADERA - MUSLO + 0.055, CADERA - MUSLO - 0.055)
    w[:, 0] = 1 - ingle
    w[:, HUESOS.index("muslo" + letra)] = ingle * (1 - rodilla)
    w[:, HUESOS.index("pierna" + letra)] = ingle * rodilla
    return w


def piernas(botas_altas=False, vivo=True):
    rodilla = CADERA - MUSLO
    for letra, s in AZ.items():
        def pantalon(p, s=s):
            t = vol.cono(p, (s * 0.085, CADERA + 0.0, 0.0), (s * 0.09, rodilla + 0.12, -0.003), 0.095, 0.083)
            # Bombacho: cae sobre las vendas.
            t = vol.fundir(t, elipsoide(p, (s * 0.09, rodilla + 0.035, -0.002), (0.082, 0.085, 0.084)), 0.03)
            return np.maximum(t, rodilla - 0.045 - p[..., 1])

        def arrugas(p, s=s):
            y = p[:, 1] - rodilla
            g = np.arctan2(p[:, 0] - s * 0.09, -p[:, 2])
            n = ruido(p, 9, 4.0 + s)
            f = 0.5 - np.abs(np.sin(y * 30 + 1.2 * np.sin(g + s) + n * 3))
            return f * 0.007 * suave(0.36 - y, 0.0, 0.2) + np.sin(g * 9 + n * 4) * 0.004 * np.exp(-((y + 0.02) / 0.035) ** 2)
        p, caras = malla(pantalon, (s * 0.09 - 0.12, 0.44, -0.12), (s * 0.09 + 0.12, 1.04, 0.12), 0.0085, 1500, arrugas)
        color = PANTALON * (1 + np.clip(arrugas(p) * 18, -0.16, 0.08) + 0.05 * ruido(p, 20))[:, None]
        poner(p, caras, embarrar(p, color, 0.50, 0.74, 0.7), "pano", pesos_pierna(p, letra))

        if botas_altas:
            cana(letra, s)
            bota(letra, s, False)
            continue
        if not vivo:
            vendas(letra, s)
            bota(letra, s)
            continue
        # Vivo amarillo de la costura, por fuera.
        def pantalon_liso(q, f=pantalon):
            return f(q)
        franja = pegar([(s * 0.2, CADERA - 0.05 - t, 0.0) for t in np.linspace(0, 0.435, 26)], pantalon_liso, 0.0)
        franja = franja + np.array([(s, 0, 0)]) * arrugas(franja)[:, None]
        hilo = [q + np.array([(0, 0, -0.0042), (s * 0.0035, 0, -0.003), (s * 0.0035, 0, 0.003), (0, 0, 0.0042), (-s * 0.004, 0, 0.0)]) for q in franja]
        q, suyas = tubo(hilo)
        poner(q, suyas, embarrar(q, np.tile((0.66, 0.54, 0.24), (len(q), 1)), 0.50, 0.72, 0.7), "lona", pesos_pierna(q, letra))

        vendas(letra, s)
        bota(letra, s)


def vendas(letra, s):
    """Cada vuelta monta sobre la de abajo."""
    rodilla = CADERA - MUSLO
    lados, vueltas, pasos = 16, 8, 4
    g = np.arange(lados) * 2 * math.pi / lados
    alto, bajo = rodilla - 0.012, 0.115
    anillos, tonos = [], []
    for i in range(vueltas * pasos + 1):
        y = alto + (bajo - alto) * i / (vueltas * pasos)
        r = np.interp(y, [0.11, 0.2, 0.33, 0.42, 0.5], [0.047, 0.052, 0.0645, 0.063, 0.060])
        atras = np.interp(y, [0.11, 0.2, 0.33, 0.44], [0.004, 0.008, 0.014, 0.006])
        fase = (i / pasos + s * g / (2 * math.pi) + 0.03 * np.sin(g * 2 + i)) % 1.0
        salto = 0.0075 * fase
        anillos.append(np.stack((s * 0.09 + np.cos(g) * (r + salto), np.full(lados, y) + 0.006 * np.sin(g), atras + np.sin(g) * (r * 1.06 + salto)), 1))
        tonos.append(np.outer(0.80 + 0.22 * suave(fase, 0.0, 0.25), VENDA))
    p, caras = tubo(anillos)
    w = np.zeros((len(p), len(HUESOS)))
    w[:, HUESOS.index("pierna" + letra)] = 1
    poner(p, caras, embarrar(p, np.concatenate(tonos), 0.14, 0.46, 0.75), "pano", w)


def cana(letra, s):
    """Caña de la bota alta, con arrugas en el tobillo."""
    lados, filas = 18, 26
    g = np.arange(lados) * 2 * math.pi / lados
    anillos = []
    for i, y in enumerate(np.linspace(0.462, 0.095, filas)):
        r = np.interp(y, [0.09, 0.15, 0.22, 0.33, 0.42, 0.47], [0.052, 0.052, 0.057, 0.0675, 0.0665, 0.068])
        atras = np.interp(y, [0.11, 0.2, 0.33, 0.44], [0.006, 0.010, 0.014, 0.006])
        arruga = 0.0035 * np.sin(y * 170 + 1.6 * np.sin(g + s)) * np.exp(-((y - 0.165) / 0.055) ** 2)
        arruga = arruga + 0.0016 * np.sin(y * 60 + 2.0 * np.sin(g * 2 + s))
        anillos.append(np.stack((s * 0.09 + np.cos(g) * (r + arruga), np.full(lados, y) + (0.012 * np.sin(g) if i == 0 else 0), atras + np.sin(g) * (r * 1.06 + arruga)), 1))
    # El borde vuelve hacia dentro.
    anillos.insert(0, (anillos[0] - (s * 0.09, 0, 0.006)) * (0.93, 1, 0.93) + (s * 0.09, -0.004, 0.006))
    p, caras = tubo(anillos)
    color = BOTA * (1 + 0.16 * ruido(p, 26) - 0.12 * np.exp(-((p[:, 1] - 0.165) / 0.05) ** 2))[:, None]
    poner(p, caras, embarrar(p, color, 0.10, 0.36, 0.8), "cuero", "pierna" + letra)


def bota(letra, s, cordones=True):
    o = REPOSO["bota" + letra][1]
    abre = -s * 0.0

    def cuero(p):
        q = p - o
        t = vol.cono(q, (0, 0.075, 0.008), (0, -0.01, 0.014), 0.049, 0.045)
        t = vol.fundir(t, vol.cono(q, (0, -0.032, 0.045), (abre, -0.034, -0.055), 0.038, 0.041), 0.03)
        t = vol.fundir(t, vol.cono(q, (0, 0.0, -0.01), (0, -0.032, -0.08), 0.036, 0.032), 0.03)
        t = vol.fundir(t, elipsoide(q, (abre, -0.042, -0.115), (0.047, 0.034, 0.062)), 0.03)
        return np.maximum(np.maximum(t, -0.064 - q[..., 1]), q[..., 1] - 0.066)
    p, caras = malla(cuero, o + (-0.07, -0.09, -0.2), o + (0.07, 0.09, 0.11), 0.005, 620)
    q = p - o
    color = BOTA * (1 + 0.12 * ruido(p, 30) - 0.25 * np.exp(-((q[:, 1] + 0.058) / 0.008) ** 2))[:, None]
    # Costura de la puntera.
    color *= (1 - 0.3 * np.exp(-((q[:, 2] + 0.088) / 0.004) ** 2))[:, None]
    w = np.zeros((len(p), len(HUESOS)))
    sube = suave(q[:, 1], 0.0, 0.06)
    w[:, HUESOS.index("pierna" + letra)] = sube
    w[:, HUESOS.index("bota" + letra)] = 1 - sube
    poner(p, caras, embarrar(p, color, 0.03, 0.09, 0.8), "cuero", w)
    # Suela con tacón.
    filas = []
    for y, k in ((-0.080, 0.96), (-0.066, 1.0), (-0.060, 0.97)):
        g = np.arange(20) * 2 * math.pi / 20
        z = -0.043 - np.cos(g) * 0.137 * k
        ancho = np.interp(z, [-0.18, -0.12, -0.04, 0.03, 0.095], [0.030, 0.0505, 0.040, 0.0405, 0.026]) * k
        filas.append(np.stack((np.sin(g) * ancho * 1.05, np.full(20, y) + (0.008 * suave(-z, 0.135, 0.18)), z), 1) + o)
    p, caras = tubo(filas)
    poner(p, caras, SUELA, "cuero", "bota" + letra)
    for i in range(4 if cordones else 0):
        t = i / 3
        c = o + (0, 0.052 - 0.062 * t, -0.040 - 0.030 * t ** 1.5)
        for lado in (-1, 1):
            p, caras = cilindro(c + (-0.013 * lado, 0.005, 0.006), c + (0.013 * lado, -0.005, 0.002), ((0, 0.0022), (1, 0.0022)), 5)
            poner(p, caras, SUELA * 0.8, "cuero", "bota" + letra)


# --- Cabeza y casco --------------------------------------------------------------------------------

# Para que no asome demasiado cuello.
BAJA_CABEZA = -0.014


def d_cabeza(p):
    q = p - (REPOSO["cabeza"][1] + (0, BAJA_CABEZA, 0))
    a = np.stack((np.abs(q[..., 0]), q[..., 1], q[..., 2]), -1)
    t = elipsoide(q, (0, 0.188, 0.008), (0.0735, 0.092, 0.092))
    t = vol.fundir(t, elipsoide(q, (0, 0.112, -0.034), (0.055 * ANCHO_CARA, 0.050, 0.050)), 0.045)
    t = vol.fundir(t, elipsoide(q, (0, 0.076, -0.066), (0.021, 0.015, 0.016)), 0.022)
    t = vol.fundir(t, vol.cono(a, (0.026, 0.080, -0.055), (0.052, 0.110, -0.004), 0.014, 0.014), 0.025)
    t = vol.fundir(t, elipsoide(a, (0.043, 0.139, -0.058), (0.021, 0.015, 0.020)), 0.03)
    t = vol.fundir(t, vol.cono(a, (0.0, 0.181, -0.086), (0.040, 0.183, -0.069), 0.0085, 0.0085), 0.016)
    t = vol.restar(t, elipsoide(a, (0.0305, 0.166, -0.097), (0.017, 0.011, 0.016)), 0.014)
    t = vol.fundir(t, vol.cono(q, (0, 0.174, -0.088), (0, 0.1365, -0.1145 * NARIZ), 0.0068, 0.0100), 0.010)
    t = vol.fundir(t, elipsoide(a, (0.0120, 0.1325, -0.1005), (0.0085, 0.0070, 0.010)), 0.006)
    t = vol.fundir(t, vol.cono(a, (0.0, 0.110, -0.0895), (0.019, 0.106, -0.081), 0.0052, 0.003), 0.007)
    t = vol.fundir(t, vol.cono(a, (0.0, 0.0995, -0.0875), (0.016, 0.1015, -0.081), 0.0058, 0.003), 0.007)
    t = vol.restar(t, vol.cono(a, (0.0, 0.1048, -0.0955), (0.020, 0.1045, -0.086), 0.0012, 0.0012), 0.004)
    t = vol.fundir(t, elipsoide(a, (0.077, 0.150, 0.010), (0.0085, 0.028, 0.017)), 0.008)
    return vol.fundir(t, vol.cono(q, (0, -0.03, 0.014), (0, 0.10, 0.012), 0.057, 0.053), 0.035)


def cabeza():
    o = REPOSO["cabeza"][1] + (0, BAJA_CABEZA, 0)
    p, caras = malla(d_cabeza, o + (-0.095, -0.05, -0.13), o + (0.095, 0.24, 0.115), 0.0032, 4200)
    q = p - o
    x = np.abs(q[:, 0])
    color = np.tile(PIEL, (len(p), 1))

    def tintar(tono, cuanto):
        color[:] = color + (np.asarray(tono) - color) * np.clip(cuanto, 0, 1)[:, None]

    def cerca(c, r):
        return np.exp(-(((np.stack((x, q[:, 1], q[:, 2]), 1) - c) / r) ** 2).sum(1))
    tintar(ROJIZA, 0.7 * cerca((0.045, 0.135, -0.07), (0.022, 0.018, 0.04)) + 0.7 * cerca((0, 0.134, -0.11), (0.014, 0.012, 0.02)) + 0.6 * cerca((0.082, 0.15, 0.01), (0.012, 0.03, 0.03)))
    tintar((0.50, 0.28, 0.235), 0.85 * cerca((0.0, 0.105, -0.092), (0.017, 0.0065, 0.014)))
    tintar((0.28, 0.17, 0.13), 0.9 * cerca((0.0, 0.1048, -0.092), (0.018, 0.0014, 0.02)))
    # Cuencas cansadas, cejas, barba de días y pelo rapado.
    tintar((0.36, 0.24, 0.20), 0.65 * cerca((0.031, 0.163, -0.085), (0.017, 0.011, 0.02)))
    tintar(PELO, 0.9 * cerca((0.031, 0.1845, -0.082), (0.017, 0.0042, 0.02)))
    mandibula = suave(0.128 - q[:, 1], 0.0, 0.02) * suave(q[:, 1], 0.035, 0.065) * suave(-q[:, 2], -0.015, 0.02)
    tintar(PELO * 1.3, 0.34 * mandibula)
    nuca = suave(q[:, 1], 0.105, 0.125) * suave(q[:, 2], 0.012, 0.03)
    patilla = suave(q[:, 1], 0.13, 0.145) * suave(x, 0.062, 0.068) * suave(q[:, 2], -0.025, -0.012) * (x < 0.0765)
    tintar(PELO, 0.92 * np.maximum(nuca, patilla))
    tintar(BARRO * 0.7, 0.16 * suave(ruido(p, 38, 2.0), 0.0, 0.5))
    w = np.zeros((len(p), len(HUESOS)))
    sube = suave(q[:, 1], -0.01, 0.07)
    w[:, 1], w[:, 0] = sube, 1 - sube
    poner(p, caras, color, "piel", w)
    for s in (-1, 1):
        ojo(o + (s * 0.0305, 0.1655, -0.0765), s)
    return bigote(o)


def ojo(c, s):
    n = 10
    anillos, tonos = [], []
    for t in np.radians((2, 17, 20, 38, 41, 75, 110)):
        g = np.arange(n) * 2 * math.pi / n
        anillos.append(np.stack((np.sin(t) * np.cos(g), np.sin(t) * np.sin(g), np.full(n, -math.cos(t))), 1) * 0.0118 + c)
        tono = (0.03, 0.03, 0.03) if t < 0.31 else (0.24, 0.30, 0.34) if t < 0.68 else (0.52, 0.48, 0.44)
        tonos.append(np.tile(tono, (n, 1)))
    p, caras = tubo(anillos)
    poner(p, caras, np.concatenate(tonos), "piel", "cabeza")
    # Párpado.
    q = []
    for y, z, k in ((0.0110, -0.0062, 1.0), (0.0070, -0.0118, 1.05), (0.0018, -0.0136, 1.05), (0.0026, -0.0098, 1.0)):
        q.append(np.stack((np.linspace(-0.0125, 0.0125, 7) * k, y - 0.0035 * np.linspace(-1, 1, 7) ** 2, z + 0.0048 * np.linspace(-1, 1, 7) ** 2), 1) + c)
    p, caras = lamina(np.stack(q), np.stack(q) + (0, 0.001, 0.003))
    poner(p, caras, PIEL * 0.80, "piel", "cabeza")
    # El de abajo, con la ojera.
    abajo = np.stack(q) * (1, 1, 1)
    abajo[..., 1] = c[1] - (abajo[..., 1] - c[1]) * 0.9 - 0.0035
    p, caras = lamina(abajo, abajo + (0, -0.001, 0.003))
    poner(p, caras, PIEL * 0.74, "piel", "cabeza")


def bigote(o):
    def f(p):
        q = p - o
        a = np.stack((np.abs(q[..., 0]), q[..., 1], q[..., 2]), -1)
        t = vol.cono(a, (0.004, 0.1205, -0.0985), (0.021, 0.1165, -0.0925), 0.0068, 0.0066)
        return vol.fundir(t, vol.cono(a, (0.021, 0.1165, -0.0925), (0.037, 0.1105, -0.0765), 0.0062, 0.0022), 0.006)
    p, caras = malla(f, o + (-0.05, 0.095, -0.12), o + (0.05, 0.135, -0.06), 0.0022, 420, lambda q: np.sin(np.abs(q[:, 0]) * 1500 + q[:, 1] * 900) * 0.0005)
    return Pieza(p, caras, PELO * (1.45 + 0.7 * ruido(p, 220))[:, None], "piel", "cabeza")


def casco():
    """Adrian modelo 1915: casquete, visera y cubrenuca, cresta y la granada de infantería."""
    o = REPOSO["cabeza"][1] + (0, BAJA_CABEZA, 0.006)
    n = 36
    g = np.arange(n) * 2 * math.pi / n
    alero = 0.012 + 0.036 * np.abs(np.cos(g)) ** 2.2
    cae = 0.012 + 0.012 * np.abs(np.cos(g)) ** 2
    # La línea del borde sube un poco delante.
    base = 0.196 + 0.006 * np.cos(g)

    def aro(k, y, sale=0.0, baja=0.0):
        return np.stack((np.sin(g) * (0.0935 * k + alero * sale), base + y - cae * baja, -np.cos(g) * (0.1165 * k + alero * sale)), 1) + o
    domo = [aro(max(math.cos(t), 0.0) ** 0.72, 0.112 * math.sin(t)) for t in np.radians((86, 76, 64, 50, 36, 22, 10, 3))]
    fuera = domo + [aro(1.015, 0.0, 0.05, 0.02), aro(1.0, 0.0, 0.45, 0.35), aro(1.0, 0.0, 0.95, 0.92), aro(1.0, 0.0005, 1.05, 1.04), aro(1.0, -0.004, 1.03, 1.05)]
    dentro = [aro(0.985, -0.004, 0.85, 0.9), aro(0.97, -0.003, 0.05, 0.05), aro(0.95, 0.02), aro(0.70, 0.075), aro(0.10, 0.097)]
    p, caras = tubo(fuera + dentro)
    q = p - o
    color = CASCO * (1.0 + 0.07 * ruido(p, 28))[:, None]
    k = len(fuera) * n
    color[k:] *= 0.45
    color[len(domo) * n:(len(domo) + 1) * n] *= 0.72
    rayado = suave(ruido(p, (60, 25, 60), 9.0), 0.25, 0.45)[:, None]
    color = color + (np.array((0.32, 0.30, 0.28)) - color) * rayado * 0.5
    m = suave(ruido(p, 17, 5.0), 0.12, 0.42)[:, None] * 0.7
    poner(p, caras, color + (BARRO - color) * m, "metal", "cabeza")
    # Cresta: una costilla de delante atrás.
    anillos = []
    for t in np.linspace(-1, 1, 11):
        ang = t * math.radians(68)
        z, y = math.sin(ang) * 0.106, 0.196 + 0.112 * math.cos(ang) ** 0.72
        ancho, alto = 0.017 * (1 - abs(t) ** 3 * 0.75), 0.0135 * (1 - abs(t) ** 4)
        h = np.arange(8) * 2 * math.pi / 8
        anillos.append(np.stack((np.cos(h) * ancho, y + np.sin(h) * (alto + 0.001), np.full(8, z)), 1) + o)
    p, caras = tubo(anillos)
    poner(p, caras, CASCO * 1.07, "metal", "cabeza")
    # Granada: bomba y llama.
    frente = o + (0, 0.243, -0.1115)
    inclina = hacia((0, 0.34, -1))
    h = np.arange(12) * 2 * math.pi / 12
    disco = [np.stack((np.cos(h) * r, np.sin(h) * r, np.full(12, z)), 1) @ inclina.T + frente for r, z in ((0.0115, 0.006), (0.0115, 0.0), (0.0085, -0.0035), (0.003, -0.005))]
    p, caras = tubo(disco)
    poner(p, caras, CASCO * 1.22, "metal", "cabeza")
    for x, largo in ((-0.62, 0.017), (-0.32, 0.022), (0.0, 0.025), (0.32, 0.022), (0.62, 0.017)):
        a = np.array((math.sin(x) * 0.009, math.cos(x) * 0.009, 0.0025))
        b = np.array((math.sin(x) * (0.012 + largo), math.cos(x) * (0.012 + largo), 0.003))
        p, caras = cilindro(inclina @ a + frente, inclina @ b + frente, ((0, 0.0026), (0.6, 0.0042), (1, 0.0012)), 6)
        poner(p, caras, CASCO * 1.22, "metal", "cabeza")
    barboquejo(o)


def barboquejo(o):
    camino = []
    for t in np.linspace(-1, 1, 23):
        ang = t * math.radians(100)
        camino.append(o + (math.sin(ang) * 0.088, 0.200 - 0.138 * math.cos(ang * 0.9) ** 1.2, -0.012 - 0.052 * math.cos(ang)))
    correa(camino, 0.011, 0.0022, CUERO * 0.9, d_cabeza, "cabeza", ajustar=0.0025)


# --- Correaje --------------------------------------------------------------------------------------

def pegar(p, funcion, holgura):
    """Lleva los puntos a «holgura» de la superficie."""
    p = np.array(p, float)
    for _ in range(12):
        d = funcion(p)
        g = np.stack([funcion(p + np.eye(3)[k] * 0.002) - d for k in range(3)], 1) / 0.002
        p -= g * ((d - holgura) / np.maximum((g * g).sum(1), 0.25))[:, None]
    return p


def correa(camino, ancho, grueso, color, funcion, pesos=None, ajustar=0.006, cerrada=False):
    p = pegar(camino, funcion, ajustar)
    e = 0.002
    d = funcion(p)
    normal = np.stack([funcion(p + np.eye(3)[k] * e) - d for k in range(3)], 1)
    normal /= np.linalg.norm(normal, axis=1, keepdims=True)
    paso = np.gradient(p, axis=0)
    if cerrada:
        paso = np.roll(p, -1, 0) - np.roll(p, 1, 0)
    lado = np.cross(paso, normal)
    lado /= np.linalg.norm(lado, axis=1, keepdims=True)
    esquinas = [p + lado * ancho / 2 * a + normal * grueso * b for a, b in ((-1, -0.6), (-1, 0.35), (-0.82, 0.5), (0.82, 0.5), (1, 0.35), (1, -0.6))]
    anillos = [np.stack([q[i] for q in esquinas]) for i in range(len(p))]
    puntos, caras = tubo(anillos + [anillos[0]] if cerrada else anillos, not cerrada)
    tono = np.asarray(color) * (1 + 0.16 * ruido(puntos, 30, 6.0))[:, None]
    return poner(puntos, caras, tono, "cuero" if pesos != "lona" else "lona", pesos if pesos and pesos != "lona" else np.zeros((len(puntos), len(HUESOS))))


def al_bies(s, desde, hasta, x_hombro=0.10, n=30):
    """Camino de una correa cruzada: del hombro «s» a la cadera contraria, por delante y por detrás."""
    camino = []
    for t in np.linspace(0, 1, n):
        camino.append((s * (x_hombro + (-0.165 - x_hombro) * t), CADERA + 0.455 + (desde - 0.455) * t, -0.16 * math.sin(math.pi * min(1.0, 0.12 + t * 0.62)) - 0.0))
    for t in np.linspace(1, 0, n)[1:]:
        camino.append((s * (x_hombro + (-0.165 - x_hombro) * t), CADERA + 0.455 + (hasta - 0.455) * t, 0.16 * math.sin(math.pi * min(1.0, 0.12 + t * 0.62))))
    # Se cierra por encima del hombro.
    return camino + [(s * x_hombro, CADERA + 0.50, z) for z in (0.03, 0.0, -0.03)]


def correaje(p_capote, w_capote):
    primero = len(piezas)
    g = np.linspace(0, 2 * math.pi, 41)[:-1]
    cinto = [(math.sin(a) * 0.17, CADERA + 0.052, -math.cos(a) * 0.14) for a in g]
    correa(cinto, 0.042, 0.005, CUERO, d_tronco, "torso", 0.009, True)
    # Hebilla de dos puntas.
    p, caras = caja((0.0, CADERA + 0.052, -0.1335), (0.046, 0.048, 0.005), canto=0.0015)
    poner(p, caras, METAL * 0.9, "metal", "torso", False)
    p, caras = caja((0.004, CADERA + 0.052, -0.1365), (0.031, 0.031, 0.004), canto=0.001)
    poner(p, caras, CUERO * 0.7, "cuero", "torso", False)
    # Trinchas: de cada cartuchera, por el hombro, a la mitad de la espalda.
    for s in (-1, 1):
        camino = [(s * (0.098 + 0.012 * t), CADERA + 0.08 + 0.36 * t, -0.15) for t in np.linspace(0, 1, 14)]
        camino += [(s * 0.108, CADERA + 0.50, z) for z in (-0.075, -0.045, -0.015, 0.015, 0.045, 0.075)]
        camino += [(s * (0.105 - 0.085 * t), CADERA + 0.44 - 0.37 * t, 0.15) for t in np.linspace(0, 1, 14)]
        correa(camino, 0.027, 0.004, CUERO, d_capote, None, 0.007)
        for y in (0.15, 0.185, 0.22, 0.255):
            q = pegar([(s * 0.102, CADERA + y, -0.15)], d_capote, 0.0095)[0]
            p, caras = cilindro(q + (0, 0, 0.002), q + (0, 0, -0.0012), ((0, 0.003), (1, 0.0026)), 6)
            poner(p, caras, CUERO_OSCURO * 0.5, "cuero", np.zeros((len(p), len(HUESOS))))
    # Bolsa de costado y cantimplora, cruzadas.
    correa(al_bies(-1.0, -0.02, 0.02), 0.032, 0.003, LONA, d_capote, "lona", 0.0115, True)
    correa(al_bies(1.0, -0.02, 0.02), 0.024, 0.0035, CUERO_OSCURO, d_capote, None, 0.0155, True)
    for pieza in piezas[primero:]:
        if pieza.pesos.sum() == 0:
            copiar_pesos(pieza, p_capote, w_capote)

    # Cartucheras: dos delante y una detrás.
    for x, z, mira in ((-0.103, -0.142, (-0.34, 0, -1)), (0.103, -0.142, (0.34, 0, -1)), (0.0, 0.152, (0, 0, 1))):
        base = hacia(mira)
        c = np.array((x, CADERA + 0.047, z))
        p, caras = caja(c, (0.098, 0.082, 0.046), base, 0.008)
        poner(p, caras, CUERO * (0.95 + 0.12 * ruido(p, 35, 3.0))[:, None], "cuero", "torso", False)
        # Tapa y su tirilla con botón.
        p, caras = caja(c + base @ (0, 0.014, -0.0245), (0.103, 0.062, 0.006), base, 0.0025)
        poner(p, caras, CUERO * 1.12, "cuero", "torso", False)
        p, caras = caja(c + base @ (0, 0.040, -0.002), (0.104, 0.008, 0.052), base, 0.003)
        poner(p, caras, CUERO * 1.08, "cuero", "torso", False)
        p, caras = caja(c + base @ (0, -0.008, -0.0285), (0.016, 0.052, 0.004), base, 0.0012)
        poner(p, caras, CUERO * 0.72, "cuero", "torso", False)
        p, caras = cilindro(c + base @ (0, -0.024, -0.029), c + base @ (0, -0.024, -0.034), ((0, 0.0042), (1, 0.003)), 8)
        poner(p, caras, METAL * 1.2, "metal", "torso")

    bolsa()
    cantimplora(PANO * 0.85)
    vaina()
    # Careta antigás: bote de chapa estriado, a la espalda.
    bote((0.0, CADERA + 0.175, 0.185), (0.135, -0.03, 0), np.array((0.30, 0.335, 0.36)), "torso")


def bolsa():
    """De lona, a la derecha."""
    base = hacia((1, 0, 0.35))
    c = np.array((0.215, CADERA - 0.085, 0.075))
    w = "muslod"
    p, caras = caja(c, (0.20, 0.19, 0.055), base, 0.018, 0.012)
    m = pesos_cadera(p, w)
    poner(p, caras, embarrar(p, LONA * (0.9 + 0.2 * ruido(p, 18))[:, None], 0.72, 0.86, 0.7), "lona", m)
    p, caras = caja(c + base @ (0, 0.045, -0.036), (0.205, 0.105, 0.010), base, 0.004)
    poner(p, caras, LONA * (0.98 + 0.15 * ruido(p, 18, 2.0))[:, None], "lona", pesos_cadera(p, w))


def cantimplora(color):
    """Forrada de paño, a la izquierda, con sus dos bocas."""
    base = hacia((-1, 0, 0.42))
    c = np.array((-0.218, CADERA - 0.065, 0.085))

    def panza(q):
        return elipsoide((q - c) @ base, (0, 0, 0), (0.082, 0.088, 0.038))
    p, caras = malla(panza, c - 0.11, c + 0.11, 0.009, 260)
    poner(p, caras, embarrar(p, color * (1 + 0.17 * ruido(p, 24))[:, None], 0.74, 0.86, 0.6), "pano", pesos_cadera(p, "musloi"))
    for x, r in ((-0.032, 0.0075), (0.034, 0.011)):
        p, caras = cilindro(c + base @ (x, 0.070, 0), c + base @ (x * 1.15, 0.112, 0), ((0, r * 1.3), (0.55, r), (0.6, r * 1.25), (1, r * 1.15)), 8)
        poner(p, caras, np.array((0.42, 0.31, 0.20)), "cuero", pesos_cadera(p, "musloi"))


def vaina():
    """De la bayoneta, larga y fina. Va con el muslo para no clavarse al agacharse."""
    a = np.array((-0.205, CADERA + 0.03, 0.02))
    b = np.array((-0.235, CADERA - 0.43, 0.055))
    p, caras = cilindro(a, b, ((0, 0.0085), (0.1, 0.0085), (0.97, 0.006), (1, 0.008)), 8)
    poner(p, caras, np.array((0.12, 0.13, 0.15)), "metal", "musloi")
    p, caras = cilindro(a + (0.002, 0.10, -0.006), a, ((0, 0.010), (0.1, 0.0115), (0.75, 0.0095), (0.8, 0.017), (1, 0.017)), 8)
    poner(p, caras, METAL, "metal", "musloi")
    p, caras = caja(a + (0.004, 0.0, 0.0), (0.012, 0.075, 0.034), canto=0.003)
    poner(p, caras, CUERO, "cuero", "musloi", False)


def bote(centro, medio, color, pesos):
    """El de la careta antigás, de chapa estriada."""
    c, medio = np.array(centro), np.array(medio)
    franjas = [(t, 0.052 + (0.0022 if i % 2 else 0.0)) for i, t in enumerate(np.linspace(0.04, 0.78, 19))]
    p, caras = cilindro(c - medio, c + medio, [(0, 0.045), (0.02, 0.0515)] + franjas + [(0.785, 0.056), (0.98, 0.056), (1, 0.048)], 16)
    color = color * (1 + 0.1 * ruido(p, 30))[:, None]
    m = suave(ruido(p, 20, 8.0), 0.1, 0.4)[:, None] * 0.6
    poner(p, caras, color + (np.array((0.36, 0.25, 0.17)) - color) * m, "metal", pesos_cadera(p, pesos) if pesos != "torso" else pesos)


def pesos_cadera(p, muslo):
    """Lo que cuelga de la cadera sigue en parte al muslo."""
    w = np.zeros((len(p), len(HUESOS)))
    w[:, HUESOS.index(muslo)] = 0.45
    w[:, 0] = 0.55
    return w


def copiar_pesos(pieza, puntos, pesos):
    arbol = kdtree.KDTree(len(puntos))
    for i, q in enumerate(puntos):
        arbol.insert(Vector(q), i)
    arbol.balance()
    for i, q in enumerate(pieza.puntos):
        cerca = arbol.find_n(Vector(q), 4)
        k = np.array([1 / (d + 0.004) for _, _, d in cerca])
        pieza.pesos[i] = (pesos[[j for _, j, _ in cerca]] * k[:, None]).sum(0) / k.sum()


def cuello_vuelto(caida=0.062, abre=9, tono=1.0):
    """Con las puntas delante."""
    filas, columnas = 7, 41
    fi = np.radians(np.linspace(abre, 360 - abre, columnas))
    frente = np.degrees(np.minimum(fi, 2 * math.pi - fi))
    punta = np.exp(-(frente / 38) ** 2)
    v = np.linspace(0, 1, filas)[:, None]
    alto = 0.552 - 0.016 * punta
    y = alto + (0.482 - caida * punta - alto) * v
    r = 0.071 + 0.035 * v ** 0.8 + 0.010 * punta * v
    # El borde de arriba dobla hacia dentro.
    def cuello(fuera):
        a = np.stack((np.sin(fi) * (r * 1.06 + fuera), CADERA + y + fuera * 0.4, 0.010 - np.cos(fi) * (r + fuera)), -1)
        return a
    p, caras = lamina(cuello(0.004), cuello(-0.003))
    color = PANO * tono * (1.02 + 0.05 * ruido(p, 24))[:, None]
    poner(p, caras, color, "pano", "torso")
    anillos = []
    g = np.arange(24) * 2 * math.pi / 24
    for y, r in ((0.45, 0.064), (0.50, 0.064), (0.548, 0.066), (0.552, 0.070), (0.546, 0.0745)):
        anillos.append(np.stack((np.sin(g) * r * 1.05, np.full(24, CADERA + y), 0.010 - np.cos(g) * r), 1))
    p, caras = tubo(anillos)
    poner(p, caras, PANO * 0.8, "pano", "torso")


def panuelo(color, nudo=True):
    def cravata(q):
        # Vuelta al cuello, con el nudo metido bajo el capote.
        a = q - (0, CADERA + 0.553, 0.008)
        aro = np.hypot(np.hypot(a[..., 0], a[..., 2]) - 0.056, a[..., 1] * 0.8 + a[..., 2] * 0.10) - 0.0095
        if not nudo:
            return aro
        return vol.fundir(aro, elipsoide(q, (0, CADERA + 0.533, -0.060), (0.024, 0.021, 0.017)), 0.012)
    p, caras = malla(cravata, (-0.08, CADERA + 0.49, -0.09), (0.08, CADERA + 0.59, 0.09), 0.0045, 900, lambda q: np.sin(np.arctan2(q[:, 0], q[:, 2]) * 17 + q[:, 1] * 300) * 0.0011)
    poner(p, caras, color * (0.88 + 0.25 * ruido(p, 50))[:, None], "lona", "torso")


def detalles(p_capote, w_capote):
    """Cuello, pañuelo, botones, bolsillos y los rollos de los hombros."""
    cuello_vuelto()
    panuelo(CRAVATA)
    # Parches con el número del regimiento.
    for s in (-1, 1):
        ang, t = np.meshgrid(np.linspace(19, 43, 6), np.linspace(0.42, 0.86, 4))
        def parche(fuera, ang=ang, t=t, s=s):
            q = np.exp(-(ang / 38) ** 2)
            a = 0.552 - 0.016 * q
            y = a + (0.482 - 0.062 * q - a) * t
            r = 0.071 + 0.035 * t ** 0.8 + 0.010 * q * t
            g = np.radians(ang) * s
            return np.stack((np.sin(g) * (r * 1.06 + fuera), CADERA + y + fuera * 0.4, 0.010 - np.cos(g) * (r + fuera)), -1)
        p, caras = lamina(parche(0.0062), parche(0.003))
        poner(p, caras, PANO * 0.58, "pano", "torso")

    # Solapa abotonada: un canto a lo largo del pecho.
    primero = len(piezas)
    correa([(0.020 + 0.012 * t, CADERA + 0.09 + 0.345 * t, -0.15) for t in np.linspace(0, 1, 16)], 0.005, 0.004, PANO * 0.62, d_capote, None, 0.0045)
    for i in range(5):
        q = pegar([(0.0, CADERA + 0.115 + i * 0.075, -0.16)], d_capote, 0.004)[0]
        p, caras = cilindro(q + (0, 0, 0.004), q + (0, 0, -0.006), ((0, 0.0105), (0.5, 0.0105), (0.8, 0.008), (1, 0.003)), 10)
        poner(p, caras, METAL * 0.72, "metal", np.zeros((len(p), len(HUESOS))))
    # Rollos de los hombros, para que no resbale el correaje.
    for s in (-1, 1):
        c = np.array((s * 0.178, CADERA + 0.484, 0.0))
        for k, (dx, r) in enumerate(((0.0, 0.0140), (s * 0.022, 0.0125))):
            a = c + (dx, -abs(dx) * 0.55, 0)
            p, caras = cilindro(a + (0, -0.006, -0.050), a + (0, -0.006, 0.050), ((0, r * 0.6), (0.06, r), (0.5, r * 1.08), (0.94, r), (1, r * 0.6)), 10)
            poner(p, caras, PANO * (1.03 - 0.08 * k), "pano", np.zeros((len(p), len(HUESOS))))
    for pieza in piezas[primero:]:
        copiar_pesos(pieza, p_capote, w_capote)
    # Tapas de los bolsillos de la falda.
    for s in (-1, 1):
        ang, y = np.meshgrid(np.radians(np.linspace(47, 84, 7)) * s, np.linspace(-0.025, -0.092, 4))
        y = y + 0.006 * np.abs(np.degrees(ang) * s - 65) / 18
        p, caras = lamina(en_faldon(ang, y, 0.0205), en_faldon(ang, y, 0.012))
        poner(p, caras, PANO * 0.95, "pano", pesos_faldon(p))


# --- Alemanes --------------------------------------------------------------------------------------

def retal(x0, x1, y0, y1, holgura, color, pico=0.0, detras=False, tipo="pano"):
    """Trozo de tela pegado al pecho. «pico» baja el centro del borde inferior."""
    x, y = np.meshgrid(np.linspace(x0, x1, 7), np.linspace(y1, y0, 5))
    medio = 1 - np.abs(np.linspace(-1, 1, 7))
    y = y - pico * medio * np.linspace(0, 1, 5)[:, None]
    z = np.full(x.shape, 0.16 if detras else -0.16)
    p = np.stack((x, y + CADERA, z), -1).reshape(-1, 3)
    # Solo se mueve en profundidad: así no se deforma el contorno.
    for _ in range(14):
        p[:, 2] += (d_capote(p) - holgura) * (-0.8 if detras else 0.8)
    fuera = p.reshape(5, 7, 3)
    q, caras = lamina(fuera, fuera + (0, 0, -0.006 if detras else 0.006))
    return poner(q, caras, np.asarray(color) * (1 + 0.05 * ruido(q, 24))[:, None], tipo, np.zeros((len(q), len(HUESOS))))


def boton(x, y, color, radio=0.0095, holgura=0.004):
    q = pegar([(x, CADERA + y, -0.16)], d_capote, holgura)[0]
    p, caras = cilindro(q + (0, 0, 0.004), q + (0, 0, -0.005), ((0, radio), (0.5, radio), (0.8, radio * 0.75), (1, radio * 0.3)), 10)
    poner(p, caras, color, "metal", np.zeros((len(p), len(HUESOS))))


def prenda_alemana(p_capote, w_capote, abrigo):
    """Cuello, botonadura, hombreras y bolsillos."""
    cuello_vuelto(0.066 if abrigo else 0.052, 11, 0.90)
    panuelo(np.array((0.24, 0.25, 0.22)), False)
    primero = len(piezas)
    # Canto de la botonadura; el de la guerrera lleva un vivo rojo.
    correa([(0.024, CADERA + 0.09 + 0.355 * t, -0.15) for t in np.linspace(0, 1, 16)], 0.004, 0.004, PANO * 0.62 if abrigo else VIVO, d_capote, None, 0.0045)
    for i in range(5 if abrigo else 6):
        boton(0.0, 0.112 + i * (0.077 if abrigo else 0.063), LATON if not abrigo else METAL * 1.1)
    for s in (-1, 1):
        # Hombreras, con su vivo asomando por debajo.
        for ancho, alto, color in ((0.047, 0.0045, VIVO), (0.040, 0.0075, PANO * 0.92)):
            correa([(s * (0.088 + 0.072 * t), CADERA + 0.50, 0.0) for t in np.linspace(0, 1, 9)], ancho, 0.004, color, d_capote, None, alto)
            piezas[-1].tipo = TIPOS["lona" if color is VIVO else "pano"]
        q = pegar([(s * 0.100, CADERA + 0.52, 0.0)], d_capote, 0.009)[0]
        p, caras = cilindro(q, q + (0, 0.005, 0), ((0, 0.007), (0.6, 0.006), (1, 0.002)), 8)
        poner(p, caras, LATON, "metal", np.zeros((len(p), len(HUESOS))))
        if not abrigo:
            a, b = sorted((s * 0.046, s * 0.128))
            retal(a, b, 0.205, 0.315, 0.0040, PANO * 0.90)
            retal(a - 0.003, b + 0.003, 0.288, 0.322, 0.0085, PANO * 1.10, 0.014)
            retal(s * 0.087 - 0.009, s * 0.087 + 0.009, 0.21, 0.29, 0.0060, PANO * 1.02)
            boton(s * 0.087, 0.285, LATON, 0.0075, 0.009)
    for pieza in piezas[primero:]:
        copiar_pesos(pieza, p_capote, w_capote)
    # Tapas de los bolsillos de la falda, y la botonadura que sigue bajo el cinturón.
    for s in (-1, 1):
        ang, y = np.meshgrid(np.radians(np.linspace(38, 76, 7)) * s, np.linspace(-0.035, -0.083, 4))
        y = y - 0.012 * (1 - np.abs(np.degrees(ang) * s - 57) / 19) * np.linspace(0, 1, 4)[:, None]
        p, caras = lamina(en_faldon(ang, y, 0.009), en_faldon(ang, y, 0.002))
        poner(p, caras, PANO * 1.02, "pano", pesos_faldon(p))
    bajo = -0.43 if abrigo else -0.165
    t = np.linspace(0.02, bajo, 14)
    borde = [en_faldon(np.radians(6.5) + np.array([-0.011, 0.011, 0.011, -0.011]), np.full(4, y), np.array([0.0005, 0.0005, 0.0065, 0.0065])) for y in t]
    p, caras = tubo(borde)
    poner(p, caras, PANO * 0.7 if abrigo else VIVO, "pano" if abrigo else "lona", pesos_faldon(p))
    for y in ((-0.05, -0.15) if abrigo else (-0.03,)):
        q = en_faldon(np.array(0.0), np.array(y), 0.002)
        p, caras = cilindro(q, q + (0, 0, -0.006), ((0, 0.0095), (0.5, 0.0095), (1, 0.003)), 10)
        poner(p, caras, LATON if not abrigo else METAL * 1.1, "metal", pesos_faldon(p))


def cinto_aleman():
    g = np.linspace(0, 2 * math.pi, 41)[:-1]
    correa([(math.sin(a) * 0.17, CADERA + 0.052, -math.cos(a) * 0.14) for a in g], 0.044, 0.005, CUERO, d_tronco, "torso", 0.009, True)
    # Chapa con el escudo en relieve.
    p, caras = caja((0.0, CADERA + 0.052, -0.1345), (0.060, 0.046, 0.006), canto=0.002)
    poner(p, caras, LATON * 0.92, "metal", "torso", False)
    p, caras = cilindro((0.0, CADERA + 0.052, -0.136), (0.0, CADERA + 0.052, -0.1405), ((0, 0.0175), (0.6, 0.0165), (0.7, 0.012), (1, 0.010)), 14)
    poner(p, caras, LATON * 1.1, "metal", "torso")
    # Tres cartucheras a cada lado.
    for s in (-1, 1):
        for grados in (31, 50, 72):
            a = math.radians(grados) * s
            normal = np.array((math.sin(a) / 0.168, 0, -math.cos(a) / 0.13))
            normal /= np.linalg.norm(normal)
            c = pegar([(math.sin(a) * 0.17, CADERA + 0.046, -math.cos(a) * 0.14)], d_tronco, 0.033)[0]
            cartuchera(c, hacia(normal))


def cartuchera(c, base):
    tono = azar.uniform(0.92, 1.08)
    p, caras = caja(c, (0.054, 0.074, 0.040), base, 0.007, 0.004)
    poner(p, caras, CUERO * tono * (0.97 + 0.12 * ruido(p, 35, 3.0))[:, None], "cuero", "torso", False)
    p, caras = caja(c + base @ (0, 0.017, -0.0235), (0.057, 0.045, 0.005), base, 0.002)
    poner(p, caras, CUERO * 1.14 * tono, "cuero", "torso", False)
    p, caras = caja(c + base @ (0, 0.038, -0.002), (0.057, 0.007, 0.046), base, 0.0028)
    poner(p, caras, CUERO * 1.10 * tono, "cuero", "torso", False)
    p, caras = caja(c + base @ (0, -0.010, -0.0265), (0.012, 0.040, 0.0035), base, 0.001)
    poner(p, caras, CUERO * 0.7, "cuero", "torso", False)
    p, caras = cilindro(c + base @ (0, -0.022, -0.027), c + base @ (0, -0.022, -0.032), ((0, 0.0036), (1, 0.0026)), 8)
    poner(p, caras, LATON, "metal", "torso")


def equipo_ligero(p_capote, w_capote):
    """El de asalto: bolsa, cantimplora, bayoneta y el bote de la careta en bandolera."""
    cinto_aleman()
    primero = len(piezas)
    correa(al_bies(1.0, -0.02, 0.02), 0.026, 0.003, LONA * 0.85, d_capote, "lona", 0.0125, True)
    for pieza in piezas[primero:]:
        copiar_pesos(pieza, p_capote, w_capote)
    bolsa()
    vaina()
    bote((-0.13, CADERA - 0.055, 0.19), (0.062, 0.095, 0.012), CASCO * 1.15, "musloi")
    # La cantimplora cuelga de la bolsa.
    c = np.array((0.105, CADERA - 0.10, 0.20))
    p, caras = malla(lambda q: elipsoide(q, c, (0.058, 0.082, 0.036)), c - 0.1, c + 0.1, 0.009, 240)
    poner(p, caras, np.array((0.33, 0.27, 0.20)) * (1 + 0.17 * ruido(p, 24))[:, None], "lona", pesos_cadera(p, "muslod"))
    p, caras = cilindro(c + (0, 0.07, 0), c + (0, 0.108, 0), ((0, 0.016), (0.5, 0.012), (0.55, 0.0145), (1, 0.013)), 10)
    poner(p, caras, METAL * 0.8, "metal", pesos_cadera(p, "muslod"))


def equipo_completo(p_capote, w_capote):
    """Mochila de piel con la manta enrollada alrededor y la marmita atada encima."""
    cinto_aleman()
    primero = len(piezas)
    for s in (-1, 1):
        camino = [(s * (0.092 + 0.018 * t), CADERA + 0.08 + 0.36 * t, -0.15) for t in np.linspace(0, 1, 14)]
        camino += [(s * 0.110, CADERA + 0.50, z) for z in (-0.075, -0.045, -0.015, 0.015, 0.045, 0.075)]
        camino += [(s * 0.110, CADERA + 0.44 - 0.12 * t, 0.15) for t in np.linspace(0, 1, 6)]
        correa(camino, 0.030, 0.004, CUERO, d_capote, None, 0.010)
    for pieza in piezas[primero:]:
        copiar_pesos(pieza, p_capote, w_capote)
    c = np.array((0.0, CADERA + 0.265, 0.205))
    p, caras = caja(c, (0.29, 0.29, 0.115), canto=0.016)
    poner(p, caras, LONA * 0.8, "lona", "torso", False)
    # Tapa de piel de ternero, a manchas.
    p, caras = caja(c + (0, 0.004, 0.062), (0.296, 0.288, 0.016), hacia((0, 0, 1)), 0.005, 0.006)
    x, y = np.meshgrid(np.linspace(-0.148, 0.148, 22), np.linspace(0.148, -0.14, 22))
    pelo = np.stack((x, y, np.full(x.shape, 0.071)), -1) + c
    pelo[..., 2] += 0.004 * ruido(pelo.reshape(-1, 3), (45, 16, 45)).reshape(x.shape)
    p, caras = lamina(pelo, pelo - (0, 0, 0.014))
    mancha = suave(ruido(p, 9, 14.0), -0.05, 0.12)[:, None]
    tono = np.array((0.47, 0.42, 0.34)) * (1 - mancha) + np.array((0.33, 0.26, 0.20)) * mancha
    poner(p, caras, tono * (1 + 0.22 * ruido(p, (90, 26, 90)))[:, None], "lona", "torso")
    # Manta en herradura.
    n = 10
    g = np.arange(n) * 2 * math.pi / n
    eje = [(-0.170, -0.11), (-0.172, 0.0), (-0.170, 0.10), (-0.150, 0.150), (-0.105, 0.176), (0.0, 0.180), (0.105, 0.176), (0.150, 0.150), (0.170, 0.10), (0.172, 0.0), (0.170, -0.11)]
    eje = np.array(eje)
    eje = np.stack([np.interp(np.linspace(0, 10, 31), np.arange(11), eje[:, k]) for k in (0, 1)], 1)
    paso = np.gradient(eje, axis=0)
    paso /= np.linalg.norm(paso, axis=1, keepdims=True)
    anillos = []
    for i, (q, d) in enumerate(zip(eje, paso)):
        r = 0.041 * (1 + 0.05 * math.sin(i * 1.7)) * (0.86 if i in (5, 15, 25) else 1.0) * (0.75 if i in (0, 30) else 1.0)
        anillos.append(np.stack((q[0] - d[1] * np.cos(g) * r, q[1] + d[0] * np.cos(g) * r, np.sin(g) * r * 1.15), 1) + c)
    p, caras = tubo(anillos)
    poner(p, caras, np.array((0.36, 0.35, 0.31)) * (1 + 0.22 * ruido(p, (30, 30, 60)))[:, None], "lona", "torso")
    # Marmita, con sus dos correas.
    m = c + (0, 0.045, 0.108)
    p, caras = caja(m, (0.135, 0.125, 0.062), canto=0.017)
    poner(p, caras, np.array((0.16, 0.165, 0.15)) * (1 + 0.15 * ruido(p, 30))[:, None], "metal", "torso", False)
    p, caras = caja(m + (0, 0.042, 0), (0.140, 0.040, 0.067), canto=0.017)
    poner(p, caras, np.array((0.18, 0.185, 0.17)), "metal", "torso", False)
    for x in (-0.042, 0.042):
        p, caras = caja(m + (x, 0.0, 0.001), (0.014, 0.142, 0.070), canto=0.002)
        poner(p, caras, CUERO, "cuero", "torso", False)
    bolsa()
    cantimplora(np.array((0.34, 0.29, 0.22)))
    vaina()


def casco_acero():
    """Modelo 1916: visera, faldón que tapa orejas y nuca, y los dos pitones de ventilación."""
    o = REPOSO["cabeza"][1] + (0, BAJA_CABEZA, 0.004)
    n = 44
    g = np.arange(n) * 2 * math.pi / n
    grados = np.degrees(np.minimum(g, 2 * math.pi - g))
    baja = suave(grados, 42, 88)
    borde = 0.196 - 0.056 * baja - 0.010 * suave(grados, 100, 170)
    alero = 0.032 - 0.015 * baja + 0.022 * suave(grados, 95, 165)

    def aro(k, y, sale=0.0):
        return np.stack((np.sin(g) * (0.0985 * k + alero * sale), np.broadcast_to(y, g.shape), -np.cos(g) * (0.1215 * k + alero * sale)), 1) + o
    ecuador = 0.217
    domo = [aro(max(math.cos(t), 0.0) ** 0.66, ecuador + 0.093 * math.sin(t)) for t in np.radians((86, 76, 64, 50, 36, 22, 10, 0))]
    cae = lambda t: ecuador + (borde - ecuador) * t
    fuera = domo + [aro(1.012, cae(0.35), 0.02), aro(1.015, cae(0.62), 0.16), aro(1.01, cae(0.84), 0.52), aro(1.0, cae(0.98), 0.96), aro(1.0, cae(1.0), 1.04), aro(1.0, cae(1.0) - 0.003, 1.0)]
    dentro = [aro(0.985, cae(0.98) - 0.001, 0.86), aro(0.98, cae(0.70), 0.18), aro(0.965, cae(0.2)), aro(0.72, ecuador + 0.066), aro(0.10, ecuador + 0.085)]
    p, caras = tubo(fuera + dentro)
    q = p - o
    k = len(fuera) * n
    color = CASCO * (1.0 + 0.08 * ruido(p, 28))[:, None]
    color[k:] *= 0.42
    roce = suave(ruido(p, (60, 25, 60), 9.0), 0.25, 0.45)[:, None]
    color = color + (np.array((0.34, 0.32, 0.29)) - color) * roce * 0.45
    m = suave(ruido(p, 17, 5.0), 0.10, 0.42)[:, None] * 0.7
    poner(p, caras, color + (BARRO - color) * m, "metal", "cabeza")
    for s in (-1, 1):
        a = o + (s * 0.086, 0.247, -0.032)
        p, caras = cilindro(a, a + (s * 0.027, 0.002, -0.006), ((0, 0.0105), (0.55, 0.0098), (0.6, 0.0085), (1, 0.0080)), 10)
        poner(p, caras, CASCO * 0.95, "metal", "cabeza")
    barboquejo(o)


def careta():
    """Máscara antigás de cuero, con visores redondos y el filtro atornillado delante."""
    o = REPOSO["cabeza"][1] + (0, BAJA_CABEZA, 0)
    n = len(piezas)

    def f(p):
        q = p - o
        t = d_cabeza(p) - 0.0045
        t = vol.fundir(t, elipsoide(q, (0, 0.116, -0.082), (0.047, 0.046, 0.040)), 0.03)
        t = vol.fundir(t, elipsoide(q, (0, 0.166, -0.066), (0.062, 0.030, 0.034)), 0.02)
        return np.maximum(np.maximum(t, q[..., 2] + 0.004 - 0.25 * (q[..., 1] - 0.13)), 0.052 - q[..., 1])
    p, caras = malla(f, o + (-0.1, 0.03, -0.15), o + (0.1, 0.23, 0.05), 0.005, 1300, lambda q: ruido(q, (34, 60, 34)) * 0.0028)
    q = p - o
    color = np.array((0.225, 0.195, 0.155)) * (1 + 0.22 * ruido(p, 36))[:, None]
    # Costura del borde.
    color *= (1 - 0.35 * np.exp(-((q[:, 2] + 0.012 - 0.25 * (q[:, 1] - 0.13)) / 0.004) ** 2))[:, None]
    poner(p, caras, color, "cuero", "cabeza")
    for s in (-1, 1):
        mira = np.array((s * 0.30, 0.02, -1.0))
        mira /= np.linalg.norm(mira)
        a = o + (s * 0.0335, 0.163, -0.090)
        p, caras = cilindro(a, a + mira * 0.020, ((0, 0.0265), (0.6, 0.0262), (0.9, 0.0245), (1, 0.0215), (0.86, 0.0205)), 18)
        poner(p, caras, METAL * 0.9, "metal", "cabeza")
        p, caras = cilindro(a, a + mira * 0.0178, ((0, 0.0212), (0.96, 0.0212), (1, 0.012)), 16)
        poner(p, caras, np.array((0.075, 0.085, 0.08)), "vidrio", "cabeza")
    a, b = o + (0, 0.106, -0.112), o + (0, 0.090, -0.172)
    p, caras = cilindro(a, b, ((0, 0.028), (0.12, 0.030), (0.2, 0.0365), (0.4, 0.0372), (0.43, 0.0355), (0.47, 0.0355), (0.5, 0.0372), (0.94, 0.0372), (1, 0.033)), 18)
    tono = np.array((0.36, 0.37, 0.32)) * (1 + 0.12 * ruido(p, 40))[:, None]
    poner(p, caras, tono, "metal", "cabeza")
    p, caras = cilindro(b + (0, 0.0003, 0.001), b + (0, -0.0009, -0.0034), ((0, 0.022), (1, 0.020)), 14)
    poner(p, caras, np.array((0.10, 0.10, 0.09)), "metal", "cabeza")
    suyas = piezas[n:]
    del piezas[n:]
    return suyas


def manos():
    """Las del jugador, ya cerradas: la derecha en la empuñadura y la izquierda en la caña."""
    with bpy.data.libraries.load(str(RAIZ / "modelado/manos/manos.blend")) as (_, destino):
        destino.objects = ["mano"]
    objeto = destino.objects[0]
    datos = objeto.data
    caras = [list(f.vertices) for f in datos.polygons]
    color = np.empty(len(datos.vertices) * 4, np.float32)
    datos.color_attributes[0].data.foreach_get("color", color)
    color = np.clip(color.reshape(-1, 4)[:, :3], 0, 1) ** (1 / 2.2)
    for letra, forma in (("i", "cana"), ("d", "empunar")):
        co = np.empty(len(datos.vertices) * 3, np.float32)
        datos.shape_keys.key_blocks[forma].data.foreach_get("co", co)
        co = co.reshape(-1, 3).astype(float)
        # De los ejes de Blender a los de Godot.
        p = np.stack((co[:, 0], co[:, 2], -co[:, 1]), 1) * MANO
        suyas = caras
        if letra == "d":
            p, suyas = p * (-1, 1, 1), [c[::-1] for c in caras]
        arbol = kdtree.KDTree(len(p))
        for i, q in enumerate(p):
            arbol.insert(Vector(q), i)
        arbol.balance()
        q, menos = reducir(p, suyas, 1000)
        tono = np.array([color[arbol.find(Vector(x))[1]] for x in q]) * 1.12
        base, origen = REPOSO["mano" + letra]
        poner(q @ base.T + origen, menos, tono, "piel", "mano" + letra)


# Algo mayores que las del jugador, que se encogieron para la vista en primera persona.
MANO = 1.07


# --- Blender ---------------------------------------------------------------------------------------

def a_blender(p):
    return np.stack((p[:, 0], -p[:, 2], p[:, 1]), 1)


def crear(nombre, trozos, esqueleto):
    puntos = np.concatenate([t.puntos for t in trozos])
    caras, inicio = [], 0
    for t in trozos:
        caras += [[v + inicio for v in c] for c in t.caras]
        inicio += len(t.puntos)
    datos = bpy.data.meshes.new(nombre)
    datos.from_pydata(a_blender(puntos).tolist(), [], caras)
    color = np.concatenate([t.color for t in trozos])
    capa = datos.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    capa.data.foreach_set("color", np.concatenate((np.clip(color, 0.01, 1) ** 2.2, np.ones((len(color), 1))), 1).astype(np.float32).ravel())
    datos.polygons.foreach_set("use_smooth", [s for t in trozos for s in [t.suaves] * len(t.caras)])
    # UV en metros, proyectada por el eje que mira cada cara; la segunda dice el material.
    uv, tipo = datos.uv_layers.new(name="UVMap"), datos.uv_layers.new(name="Tipo")
    por_cara = [t.tipo for t in trozos for _ in t.caras]
    for cara in datos.polygons:
        n = [abs(x) for x in cara.normal]
        a, b = ((1, 2), (0, 2), (0, 1))[n.index(max(n))]
        for i in cara.loop_indices:
            co = datos.vertices[datos.loops[i].vertex_index].co
            uv.data[i].uv = (co[a], co[b])
            tipo.data[i].uv = (por_cara[cara.index], 0.0)
    objeto = bpy.data.objects.new(nombre, datos)
    bpy.context.scene.collection.objects.link(objeto)
    pesos = np.concatenate([t.pesos for t in trozos])
    # Cuatro huesos por vértice como mucho.
    pesos[pesos < np.sort(pesos, 1)[:, -4:-3]] = 0
    pesos[pesos < 0.01] = 0
    pesos /= pesos.sum(1, keepdims=True)
    for k, hueso in enumerate(HUESOS):
        grupo = objeto.vertex_groups.new(name=hueso)
        for i in np.nonzero(pesos[:, k])[0]:
            grupo.add([int(i)], float(pesos[i, k]), "REPLACE")
    objeto.parent = esqueleto
    objeto.modifiers.new("Esqueleto", "ARMATURE").object = esqueleto
    print(nombre, len(puntos), "vértices", sum(len(c) - 2 for c in caras), "triángulos")


def frances():
    p, w = capote()
    faldon()
    piernas()
    pelo = cabeza()
    casco()
    correaje(p, w)
    detalles(p, w)
    return {"bigote": [pelo]}


def aleman():
    globals().update(GRIS)
    p, w = capote()
    faldon(-0.185, 1.5)
    piernas(botas_altas=True)
    pelo = cabeza()
    casco_acero()
    prenda_alemana(p, w, False)
    equipo_ligero(p, w)
    return {"bigote": [pelo]}


def aleman_abrigo():
    globals().update(GRIS)
    # El paño del abrigo tira más a verde azulado.
    globals()["PANO"] = np.array((0.36, 0.385, 0.36))
    p, w = capote()
    faldon(-0.455, 2.5)
    piernas(vivo=False)
    pelo = cabeza()
    casco_acero()
    prenda_alemana(p, w, True)
    equipo_completo(p, w)
    return {"bigote": [pelo], "careta": careta()}


MODELOS = {"frances": frances, "aleman": aleman, "aleman_abrigo": aleman_abrigo}


def modelar(nombre):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sueltas = MODELOS[nombre]()
    manos()
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    armazon = bpy.data.armatures.new("esqueleto")
    esqueleto = bpy.data.objects.new("esqueleto", armazon)
    bpy.context.scene.collection.objects.link(esqueleto)
    bpy.context.view_layer.objects.active = esqueleto
    bpy.ops.object.mode_set(mode="EDIT")
    for hueso_nombre in HUESOS:
        base, origen = REPOSO[hueso_nombre]
        sentido = base[:, 1] if hueso_nombre in ("torso", "cabeza") else -base[:, 2] if hueso_nombre.startswith(("mano", "bota")) else -base[:, 1]
        hueso = armazon.edit_bones.new(hueso_nombre)
        hueso.head, hueso.tail = [a_blender(np.array([q]))[0].tolist() for q in (origen, origen + sentido * 0.15)]
    bpy.ops.object.mode_set(mode="OBJECT")
    crear("soldado", piezas, esqueleto)
    # Aparte, para que unos las lleven y otros no.
    for suelta, trozos in sueltas.items():
        crear(suelta, trozos, esqueleto)
    BLENDS.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BLENDS / f"{nombre}.blend"), compress=True)


def exportar(nombre):
    bpy.ops.wm.open_mainfile(filepath=str(BLENDS / f"{nombre}.blend"))
    SALIDA.mkdir(parents=True, exist_ok=True)
    huesos = {n: {"x": list(b[:, 0]), "y": list(b[:, 1]), "z": list(b[:, 2]), "origen": list(o)} for n, (b, o) in REPOSO.items()}
    datos = {"mano": MANO, "huesos": {n: {k: [round(float(x), 5) for x in v] for k, v in h.items()} for n, h in huesos.items()}}
    (SALIDA / "huesos.json").write_text(json.dumps(datos, indent="\t") + "\n", encoding="utf-8", newline="\n")
    bpy.ops.export_scene.gltf(
        filepath=str(SALIDA / f"{nombre}.glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False,
        export_morph=False, export_skins=True, export_texcoords=True, export_normals=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)


if __name__ == "__main__":
    pedido = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    # La paleta es global: cada modelo parte de la suya.
    paleta = dict(globals())
    for nombre in [n for n in pedido if n != "exportar"] or MODELOS:
        globals().update({k: v for k, v in paleta.items() if k.isupper()})
        piezas.clear()
        azar.seed(1918)
        if "exportar" not in pedido:
            modelar(nombre)
        exportar(nombre)
