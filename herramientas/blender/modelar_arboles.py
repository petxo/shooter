"""Modela los árboles quemados y guarda cada uno en modelado/NOMBRE.blend.

    blender --background --factory-startup --python herramientas/blender/modelar_arboles.py -- arbol_horca

Sin nombres, los hace todos, y borra lo retocado a mano en Blender. Después hay que exportarlos con
exportar.py. Son troncos carbonizados y tronchados por la artillería: raíces, corteza agrietada, ramas
partidas y astillas claras en las roturas. El origen está en el suelo; las raíces bajan más.
Los usa scripts/tocon.gd, que apunta la altura y el grosor de cada uno.
"""
import math
import random
import sys
import zlib
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))
import volumen as vol  # noqa: E402

CARPETA = Path(__file__).resolve().parents[2] / "modelado"
PASO = 0.018
TRIANGULOS = 7000

CARBON = np.array((0.10, 0.092, 0.086))
CORTEZA = np.array((0.215, 0.175, 0.135))
CENIZA = np.array((0.30, 0.285, 0.265))
ASTILLA = np.array((0.47, 0.37, 0.25))

azar = random.Random()


class Arbol:
    """Rejilla en la que se van fundiendo ramas. Las roturas se apuntan para pintarlas de madera viva."""

    def __init__(self, ancho, alto):
        self.minimo = np.array((-ancho, -ancho, -0.45))
        self.p = vol.rejilla(self.minimo, (ancho, ancho, alto), PASO)
        self.d = np.full(self.p.shape[:3], 1.0)
        self.roturas = []

    def _zona(self, puntos, margen):
        a = np.floor((np.min(puntos, 0) - margen - self.minimo) / PASO).astype(int)
        b = np.ceil((np.max(puntos, 0) + margen - self.minimo) / PASO).astype(int)
        a, b = np.maximum(a, 0), np.minimum(np.maximum(b, 1), self.d.shape)
        return tuple(slice(i, j) for i, j in zip(a, b))

    def cono(self, a, b, ra, rb, k=0.05):
        zona = self._zona([a, b], max(ra, rb) + k + PASO * 5)
        self.d[zona] = vol.fundir(self.d[zona], vol.cono(self.p[zona], a, b, ra, rb), k)

    def vaciar(self, a, b, ra, rb, k=0.02):
        zona = self._zona([a, b], max(ra, rb) + k + PASO * 5)
        self.d[zona] = vol.restar(self.d[zona], vol.cono(self.p[zona], a, b, ra, rb), k)

    def rama(self, puntos, radios, k=0.05):
        for i in range(len(puntos) - 1):
            self.cono(puntos[i], puntos[i + 1], radios[i], radios[i + 1], k)

    def astillar(self, punta, eje, radio, largo, cantidad):
        """Rotura: la madera se abre en cuñas, más largas por un lado, y por dentro queda hueca."""
        eje = eje / np.linalg.norm(eje)
        u = np.cross(eje, (0.3, 1.0, 0.2))
        u /= np.linalg.norm(u)
        v = np.cross(eje, u)
        if radio > 0.07:
            self.vaciar(punta - eje * radio * 0.5, punta + eje * radio * 1.6, radio * 0.12, radio * 0.95)
        lado = azar.uniform(0, 2 * math.pi)
        for i in range(cantidad):
            a = 2 * math.pi * (i + azar.uniform(-0.3, 0.3)) / cantidad
            fuera = u * math.cos(a) + v * math.sin(a)
            alto = largo * (0.3 + 0.7 * (0.5 + 0.5 * math.cos(a - lado)) ** 1.5) * azar.uniform(0.6, 1.15)
            grueso = max(radio * azar.uniform(0.2, 0.32), 0.016)
            pie = punta - eje * radio * 0.8 + fuera * radio * 0.72
            fin = punta + eje * alto + fuera * radio * azar.uniform(0.5, 0.95)
            self.cono(pie, fin, grueso, 0.007, 0.012)
        self.roturas.append((punta, eje, radio, largo))


def linea(inicio, direccion, largo, tramos, temblor, subir=0.0):
    """Una línea quebrada, como crecen las ramas."""
    puntos, d = [np.array(inicio, float)], np.array(direccion, float)
    d /= np.linalg.norm(d)
    for _ in range(tramos):
        d = d + np.array([azar.uniform(-temblor, temblor) for _ in range(3)]) + (0, 0, subir)
        d /= np.linalg.norm(d)
        puntos.append(puntos[-1] + d * largo / tramos)
    return puntos


def tronco(arbol, alto, radio, inclinar=(0.0, 0.0), punta=0.62):
    puntos = linea((0, 0, 0.1), (*inclinar, 1.0), alto - 0.1, 7, 0.07, 0.05)
    radios = [radio * (1.0 + (punta - 1.0) * i / 7) for i in range(8)]
    arbol.rama([np.array((0, 0, -0.4))] + puntos, [radio * 1.12] + radios, 0.06)
    # Raíces que se hunden en el suelo.
    cantidad = azar.randint(5, 6)
    for i in range(cantidad):
        a = 2 * math.pi * (i + azar.uniform(-0.25, 0.25)) / cantidad
        r = np.array((math.cos(a), math.sin(a), 0.0))
        lejos = radio * azar.uniform(2.0, 3.0)
        arbol.rama([r * radio * 0.55 + (0, 0, radio * azar.uniform(1.6, 2.4)), r * radio * 1.15 + (0, 0, radio * 0.45), r * lejos * 0.75 + (0, 0, -0.03), r * lejos + (0, 0, -0.22)],
                   [radio * 0.34, radio * 0.42, radio * 0.26, radio * 0.12], 0.08)
    # Nudos.
    for _ in range(5):
        i = azar.randint(1, 5)
        a = azar.uniform(0, 2 * math.pi)
        c = puntos[i] + np.array((math.cos(a), math.sin(a), 0)) * radios[i] * 0.8
        arbol.cono(c, c + (0, 0, 0.05), radio * 0.3, radio * 0.25, 0.08)
    return puntos, radios


def en(puntos, radios, t):
    x = t * (len(puntos) - 1)
    i = min(int(x), len(puntos) - 2)
    return puntos[i] + (puntos[i + 1] - puntos[i]) * (x - i), radios[i] + (radios[i + 1] - radios[i]) * (x - i)


def rama_rota(arbol, base, radio, angulo, largo, caida=0.5, hijas=0):
    d = np.array((math.cos(angulo), math.sin(angulo), caida))
    puntos = linea(base, d, largo, 4, 0.2, 0.1)
    radios = [radio * (1 - 0.6 * i / 4) for i in range(5)]
    arbol.rama(puntos, radios, 0.05)
    arbol.astillar(puntos[-1], puntos[-1] - puntos[-2], radios[-1], azar.uniform(0.08, 0.2), 4)
    for _ in range(hijas):
        sitio, r = en(puntos, radios, azar.uniform(0.4, 0.8))
        rama_rota(arbol, sitio, max(r * 0.6, 0.016), angulo + azar.choice((-1, 1)) * azar.uniform(0.6, 1.1), largo * azar.uniform(0.35, 0.55), azar.uniform(0.2, 0.9))


def arbol_tocon():
    arbol = Arbol(0.85, 2.0)
    puntos, radios = tronco(arbol, 1.05, 0.22, (0.05, 0.02), 0.9)
    arbol.astillar(puntos[-1], puntos[-1] - puntos[-2], radios[-1], 0.6, 11)
    rama_rota(arbol, en(puntos, radios, 0.6)[0], 0.055, 2.4, 0.42, 0.5)
    return arbol


def arbol_partido():
    arbol = Arbol(1.15, 3.2)
    puntos, radios = tronco(arbol, 2.2, 0.21, (-0.06, 0.03), 0.74)
    arbol.astillar(puntos[-1], puntos[-1] - puntos[-2], radios[-1], 0.75, 10)
    rama_rota(arbol, en(puntos, radios, 0.62)[0], 0.075, 0.5, 0.95, 0.55, 1)
    rama_rota(arbol, en(puntos, radios, 0.8)[0], 0.05, 3.4, 0.6, 0.9)
    return arbol


def arbol_horca():
    arbol = Arbol(1.6, 4.4)
    puntos, radios = tronco(arbol, 2.3, 0.21, (0.04, -0.05), 0.8)
    for angulo, largo, r in ((0.3, 1.6, 0.125), (3.6, 1.1, 0.105)):
        d = (math.cos(angulo) * 0.42, math.sin(angulo) * 0.42, 1.0)
        brazo = linea(puntos[-1] - (0, 0, 0.12), d, largo, 5, 0.12, 0.06)
        gruesos = [r * (1 - 0.45 * i / 5) for i in range(6)]
        arbol.rama(brazo, gruesos, 0.08)
        arbol.astillar(brazo[-1], brazo[-1] - brazo[-2], gruesos[-1], 0.32, 6)
        rama_rota(arbol, en(brazo, gruesos, 0.55)[0], 0.05, angulo + 0.9, 0.7, 0.6, 1)
    rama_rota(arbol, en(puntos, radios, 0.68)[0], 0.06, 5.0, 0.75, 0.35)
    return arbol


def arbol_alto():
    arbol = Arbol(1.5, 4.9)
    puntos, radios = tronco(arbol, 3.7, 0.21, (0.07, 0.06), 0.46)
    arbol.astillar(puntos[-1], puntos[-1] - puntos[-2], radios[-1], 0.6, 8)
    for t, angulo, largo, r, hijas in ((0.45, 4.2, 0.45, 0.06, 0), (0.58, 1.1, 1.15, 0.07, 2), (0.7, 3.3, 0.95, 0.06, 1), (0.82, 5.4, 0.7, 0.05, 1), (0.9, 2.1, 0.45, 0.04, 0)):
        rama_rota(arbol, en(puntos, radios, t)[0], r, angulo, largo, azar.uniform(0.35, 0.8), hijas)
    return arbol


ARBOLES = [arbol_tocon, arbol_partido, arbol_horca, arbol_alto]


def guardar(nombre, arbol):
    puntos, caras = vol.malla(arbol.d, arbol.minimo, PASO)
    aristas = vol.vecinos(caras)
    puntos = vol.alisar(puntos, aristas, 1, 0.4)
    n = vol.normales(puntos, caras)
    # Qué parte es rotura: madera viva, sin corteza.
    viva = np.zeros(len(puntos))
    for punta, eje, radio, largo in arbol.roturas:
        q = puntos - punta
        lejos = q @ eje
        lado = np.linalg.norm(q - lejos[:, None] * eje, axis=1)
        viva = np.maximum(viva, vol.suave(lejos, -radio * 0.35, radio * 0.25) * (lado < radio * 1.5 + 0.03) * (lejos < largo * 1.3))

    def ruido(fx, fz, salto=0.0):
        return np.array([noise.noise(Vector((p[0] * fx + salto, p[1] * fx, p[2] * fz))) for p in puntos])
    # Corteza: surcos a lo largo y grietas a lo ancho, como el carbón de verdad.
    surcos = 1 - np.abs(ruido(13, 2.2)) * 2.6
    grietas = np.maximum(0, 1 - np.abs(ruido(7, 13, 5.0)) * 9)
    pelado = vol.suave(ruido(2.2, 1.1, 9.0), 0.08, 0.3)
    bulto = (surcos * -0.020 - grietas * 0.012) * (1 - pelado * 0.75) * (1 - viva) + pelado * -0.008
    grueso = vol.suave(vol.alisar(np.linalg.norm(puntos - vol.alisar(puntos, aristas, 6), axis=1), aristas, 3), 0.004, 0.001)
    puntos = puntos + n * (bulto * (0.35 + 0.65 * grueso))[:, None]

    fino = ruido(30, 8, 3.0)[:, None]
    color = CARBON + (CORTEZA - CARBON) * (vol.suave(ruido(1.6, 0.8, 20.0), -0.05, 0.35) * 0.8)[:, None]
    color = color + (CENIZA - color) * (pelado * 0.55)[:, None]
    hondo = np.clip(surcos * 0.6 + grietas * 0.5, 0, 1)[:, None] * (1 - viva)[:, None]
    color = color * (1.12 - 0.7 * hondo)
    # Las astillas quedan claras por dentro y tiznadas a ratos.
    astilla = ASTILLA * (0.85 + 0.5 * fino)
    astilla = astilla + (CARBON - astilla) * (vol.suave(ruido(5, 2.5, 40.0), 0.0, 0.35) * 0.85)[:, None]
    color = color + (astilla - color) * viva[:, None]
    color = np.clip(color * (1 + 0.35 * fino), 0.02, 1)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    malla = bpy.data.meshes.new("madera_v")
    malla.from_pydata(puntos.tolist(), [], caras)
    capa = malla.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    capa.data.foreach_set("color", np.concatenate((color ** 2.2, np.ones((len(color), 1))), 1).astype(np.float32).ravel())
    malla.polygons.foreach_set("use_smooth", [True] * len(caras))
    objeto = bpy.data.objects.new("madera_v", malla)
    bpy.context.scene.collection.objects.link(objeto)
    bpy.context.view_layer.objects.active = objeto
    objeto.select_set(True)
    total = sum(len(c) - 2 for c in caras)
    reducir = objeto.modifiers.new("Reducir", "DECIMATE")
    reducir.ratio = min(1.0, TRIANGULOS / total)
    bpy.ops.object.modifier_apply(modifier="Reducir")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(CARPETA / f"{nombre}.blend"), compress=True)
    print(nombre, len(objeto.data.polygons), "caras, alto", round(float(puntos[:, 2].max()), 2))


pedidos = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for hacer in ARBOLES:
    if not pedidos or hacer.__name__ in pedidos:
        azar.seed(zlib.crc32(hacer.__name__.encode()))
        guardar(hacer.__name__, hacer())
