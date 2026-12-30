"""Modela las piezas de la granja y guarda cada una en modelado/NOMBRE.blend.

    blender --background --factory-startup --python herramientas/blender/modelar_granja.py -- pared_lisa tejado

Sin nombres, las hace todas. Vuelve a crear los ficheros desde cero: no la lances sobre una pieza
retocada a mano en Blender; para esas, solo exportar.py.

Medidas en metros. En Blender, Z es arriba y -Y es la cara de fuera (+Z en Godot). Las paredes miden
4 m y casan por los lados: la rotura, la altura y el revoco son iguales en todos los bordes que se unen.
El origen está en el suelo, en el centro de la pared; el de la esquina, donde se cruzan sus dos lados.

Cada objeto lleva en su nombre el material que tendrá en el juego: piedra o madera_h, madera_v y
madera_p, según vaya la veta a lo ancho, a lo alto o en profundidad. El color va en los vértices. Los
objetos colision_* son las cajas con las que se choca: no se ven en el juego.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

CARPETA = Path(__file__).resolve().parents[2] / "modelado"

GRUESO = 0.4
LADRILLO = (0.25, 0.1)
JAMBA = 0.2
ALTO = 3.0

BARRO_COCIDO = (0.43, 0.3, 0.235)
MORTERO = (0.43, 0.39, 0.33)
REVOCO = (0.66, 0.61, 0.51)
CANTERIA = (0.58, 0.55, 0.48)
ROBLE = (0.3, 0.23, 0.16)
QUEMADO = (0.13, 0.11, 0.095)
PINTURA = (0.31, 0.345, 0.325)
TEJA = (0.355, 0.265, 0.22)
HIERRO = (0.2, 0.185, 0.17)

azar = random.Random()
piezas = {}
colisiones = []


def girar(grados, eje):
    return Matrix.Rotation(math.radians(grados), 4, eje)


def variar(color, cantidad=0.15):
    f = azar.uniform(1 - cantidad, 1 + cantidad)
    return tuple(c * f for c in color)


class Malla:
    """Una malla a la que se van añadiendo trozos de color. «sitio» coloca lo que se añade."""

    def __init__(self, nombre):
        self.nombre = nombre
        self.bm = bmesh.new()
        self.color = self.bm.loops.layers.float_color.new("Color")
        self.sitio = Matrix()

    def pintar(self, caras, color):
        # El atributo va en luz lineal.
        rgb = [c ** 2.2 for c in color] + [1.0]
        for cara in caras:
            for esquina in cara.loops:
                esquina[self.color] = rgb

    def bloque(self, centro, tamano, color, giro=None, bisel=0.012, deforme=0.0):
        nuevos = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        matriz = self.sitio @ Matrix.Translation(centro) @ (giro or Matrix()) @ Matrix.Diagonal((*tamano, 1.0))
        for v in nuevos:
            v.co = matriz @ v.co
            v.co += Vector(azar.uniform(-deforme, deforme) for _ in range(3))
        self.pintar({c for v in nuevos for c in v.link_faces}, color)
        if bisel:
            aristas = {a for v in nuevos for a in v.link_edges}
            bmesh.ops.bevel(self.bm, geom=list(aristas), offset=bisel, segments=1, affect="EDGES")

    def anillo(self, sitio, r_int, r_ext, alto, color, lados=32, desde=0.0, hasta=360.0, bisel=0.0, deforme=0.0):
        """Aro macizo alrededor del eje Z de «sitio», o solo un arco. Con r_int = 0 es un cilindro.
        «color» puede ser una función del ángulo."""
        cerrado = hasta - desde >= 360
        pasos = lados if cerrado else max(1, round(lados * (hasta - desde) / 360))
        matriz = self.sitio @ sitio
        perfil = [(r_int, 0), (r_ext, 0), (r_ext, 1), (r_int, 1)] if r_int else [(r_ext, 0), (r_ext, 1)]
        secciones = []
        for i in range(pasos if cerrado else pasos + 1):
            a = math.radians(desde + (hasta - desde) * i / pasos)
            secciones.append([self.bm.verts.new(matriz @ Vector((r * math.sin(a), r * math.cos(a), (h - 0.5) * alto))) for r, h in perfil])
        caras = []
        for i in range(pasos):
            p, q = secciones[i], secciones[(i + 1) % len(secciones)]
            nuevas = [self.bm.faces.new((p[k], q[k], q[(k + 1) % len(p)], p[(k + 1) % len(p)])) for k in range(len(p) if r_int else 1)]
            # Las caras curvas se suavizan; las planas y sus aristas, no.
            for k, cara in enumerate(nuevas):
                cara.smooth = k % 2 == 1 if r_int else True
            angulo = desde + (hasta - desde) * (i + 0.5) / pasos
            self.pintar(nuevas, color(angulo) if callable(color) else color)
            caras += nuevas
        if not cerrado:
            tapas = [self.bm.faces.new(secciones[0]), self.bm.faces.new(secciones[-1])]
        elif not r_int:
            tapas = [self.bm.faces.new([v[0] for v in secciones]), self.bm.faces.new([v[1] for v in secciones])]
        else:
            tapas = []
        for cara, vecina in zip(tapas, (caras[0], caras[-1])):
            self.pintar([cara], [x ** (1 / 2.2) for x in vecina.loops[0][self.color][:3]])
        caras += tapas
        aristas = {a for cara in caras for a in cara.edges if not all(v.smooth for v in a.link_faces)}
        for arista in aristas:
            arista.smooth = False
        for v in {v for cara in caras for v in cara.verts}:
            v.co += Vector(azar.uniform(-deforme, deforme) for _ in range(3))
        if bisel:
            for cara in caras:
                cara.smooth = False
            self.bm.normal_update()
            bordes = [a for a in {a for cara in caras for a in cara.edges} if len(a.link_faces) == 2 and a.link_faces[0].normal.dot(a.link_faces[1].normal) ** 2 < 0.5]
            bmesh.ops.bevel(self.bm, geom=bordes, offset=bisel, segments=1, affect="EDGES")

    def _hacia_fuera(self):
        """Orienta las caras de cada trozo hacia fuera. recalc_face_normals las deja coherentes entre
        sí, pero a veces todas hacia dentro, y en el juego el trozo se ve hueco: lo dice su volumen."""
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        pendientes = set(self.bm.faces)
        while pendientes:
            trozo, cola = [], [pendientes.pop()]
            while cola:
                cara = cola.pop()
                trozo.append(cara)
                for arista in cara.edges:
                    for vecina in arista.link_faces:
                        if vecina in pendientes:
                            pendientes.remove(vecina)
                            cola.append(vecina)
            centro = trozo[0].verts[0].co.copy()
            volumen = 0.0
            for cara in trozo:
                v = [x.co - centro for x in cara.verts]
                volumen += sum(v[0].dot(v[i].cross(v[i + 1])) for i in range(1, len(v) - 1))
            if volumen < 0.0:
                bmesh.ops.reverse_faces(self.bm, faces=trozo)

    def terminar(self):
        malla = bpy.data.meshes.new(self.nombre)
        self._hacia_fuera()
        self.bm.to_mesh(malla)
        self.bm.free()
        malla.color_attributes.active_color_index = 0
        objeto = bpy.data.objects.new(self.nombre, malla)
        bpy.context.scene.collection.objects.link(objeto)
        return sum(len(c.vertices) - 2 for c in malla.polygons)


def material(nombre):
    if nombre not in piezas:
        piezas[nombre] = Malla(nombre)
    return piezas[nombre]


def colision(centro, tamano, giro=None):
    colisiones.append((Matrix.Translation(centro) @ (giro or Matrix()), tamano))


def comun(z):
    """Revoco en los bordes que se unen: el mismo en todas las piezas y por las dos caras."""
    return min(1.92 - z, z - 0.72) * 0.9


class Muro:
    """Pared a lo largo de X, de x0 a x1. «perfil» es el borde roto; «hueco», (x0, x1, z0, z1)."""

    def __init__(self, x0, x1, perfil, hueco=None, uniones=(True, True), semilla=0.0, sitio=None):
        self.x0, self.x1, self.perfil, self.hueco = x0, x1, perfil, hueco
        self.uniones, self.semilla, self.sitio = uniones, semilla, sitio or Matrix()

    def alto(self, x):
        for (a, ya), (b, yb) in zip(self.perfil, self.perfil[1:]):
            if x <= b:
                return ya + (yb - ya) * max(0.0, x - a) / (b - a)
        return self.perfil[-1][1]

    def en_hueco(self, x0, x1, z0, z1, margen=0.0):
        if self.hueco is None:
            return False
        a, b, c, d = self.hueco
        return x1 > a - margen and x0 < b + margen and z1 > c - margen and z0 < d + margen

    def queda_revoco(self, x, z, cara):
        """Positivo donde aún hay revoco. Se ha caído junto a la rotura, abajo y a grandes manchas."""
        p = Vector((x * 0.9 + self.semilla, z * 0.9, 5.0 * cara))
        valor = noise.fractal(p, 1.0, 2.0, 4) + 0.12 + 0.05 * noise.noise(p * 9)
        valor = min(valor, (self.alto(x) - z - 0.22) * 1.6 + 0.35 * noise.noise(p * 3))
        valor = min(valor, (z - 0.12) * 1.5 + 0.3 * noise.noise(p * 2.3))
        for une, lejos in ((self.uniones[0], x - self.x0), (self.uniones[1], self.x1 - x)):
            if une:
                t = min(1.0, max(0.0, lejos / 0.55))
                valor = comun(z) + (valor - comun(z)) * t * t * (3 - 2 * t)
        return valor

    def tapado(self, x0, x1, z0, z1):
        """El revoco lo cubre entero por las dos caras: no hace falta dibujarlo."""
        if x0 < self.x0 + 0.01 or x1 > self.x1 - 0.01 or self.en_hueco(x0, x1, z0, z1, JAMBA + 0.15):
            return False
        return all(self.queda_revoco(x, z, cara) > 0.12 for x in (x0, x1) for z in (z0, z1) for cara in (-1, 1))

    def construir(self):
        piedra = material("piedra")
        piedra.sitio = self.sitio
        self._mortero(piedra)
        self._ladrillos(piedra)
        for cara in (-1, 1):
            self._revoco(piedra, cara)
        piedra.sitio = Matrix()

    def _ladrillos(self, piedra):
        """Hiladas a matajunta de todo el grueso. El mortero es un bloque liso algo más hundido."""
        largo, fila = LADRILLO
        for f in range(math.ceil((max(z for _, z in self.perfil) + 0.1) / fila)):
            z0, z1 = f * fila, (f + 1) * fila
            x = self.x0 - (largo / 2 if f % 2 else 0.0)
            while x < self.x1 - 0.001:
                a, b = max(x, self.x0), min(x + largo, self.x1)
                x += largo
                if b - a < 0.05 or z1 > self.alto((a + b) / 2) + azar.uniform(-0.06, 0.06):
                    continue
                # El hueco corta los ladrillos que lo tocan.
                tramos = [(a, b)]
                if self.en_hueco(a, b, z0 + 0.01, z1 - 0.01, JAMBA * 0.5):
                    tramos = [(a, min(b, self.hueco[0] - JAMBA * 0.5)), (max(a, self.hueco[1] + JAMBA * 0.5), b)]
                for a, b in tramos:
                    if b - a < 0.05 or self.tapado(a, b, z0, z1):
                        continue
                    suelto = z1 > self.alto((a + b) / 2) - 0.25
                    # Los del borde que se une no se mueven, para que no asomen en la pieza de al lado.
                    en_borde = a < self.x0 + 0.01 or b > self.x1 - 0.01
                    giro = girar(azar.uniform(-3, 3), "Z") if suelto and not en_borde else None
                    piedra.bloque(((a + b) / 2, 0.0 if en_borde else azar.uniform(-0.008, 0.008), (z0 + z1) / 2),
                                  (b - a - 0.014, GRUESO, fila - 0.014), variar(BARRO_COCIDO, 0.22), giro, 0.009)

    def _mortero(self, piedra):
        paso = 0.25
        for i in range(round((self.x1 - self.x0) / paso)):
            a = self.x0 + i * paso
            cima = min(self.alto(a + 0.02), self.alto(a + paso - 0.02)) - 0.16
            tramos = [(0.0, cima)]
            if self.en_hueco(a, a + paso, 0.0, 9.0, -0.02):
                tramos = [(0.0, self.hueco[2] - 0.05), (self.hueco[3] + 0.1, cima)]
            for z0, z1 in tramos:
                if z1 - z0 > 0.05:
                    piedra.bloque((a + paso / 2, 0.0, (z0 + z1) / 2), (paso, GRUESO - 0.03, z1 - z0), MORTERO, bisel=0)

    def _revoco(self, piedra, cara):
        """Capa de 3 cm con el borde recortado por el contorno de queda_revoco."""
        paso, y = 0.1, cara * (GRUESO / 2 + 0.004)
        bm = bmesh.new()
        for i in range(round((self.x1 - self.x0) / paso)):
            for k in range(34):
                x, z = self.x0 + i * paso, k * paso
                if self.hueco:
                    a, b, c, d = self.hueco
                    if a - JAMBA < x + paso / 2 < b + JAMBA and c - 0.1 < z + paso / 2 < d + 0.22:
                        continue
                esquinas = [(x, z), (x + paso, z), (x + paso, z + paso), (x, z + paso)]
                valores = [self.queda_revoco(*e, cara) for e in esquinas]
                contorno = []
                for n in range(4):
                    p, q, vp, vq = esquinas[n], esquinas[(n + 1) % 4], valores[n], valores[(n + 1) % 4]
                    if vp > 0:
                        contorno.append(p)
                    if (vp > 0) != (vq > 0):
                        t = min(0.95, max(0.05, vp / (vp - vq)))
                        contorno.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
                if len(contorno) >= 3:
                    bm.faces.new([bm.verts.new((px, y, pz)) for px, pz in contorno])
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # Quitar vértices sobrantes de las zonas llanas deja solo el contorno.
        bmesh.ops.dissolve_limit(bm, angle_limit=0.05, verts=bm.verts, edges=bm.edges)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        nuevas = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))["geom"]
        for v in [g for g in nuevas if isinstance(g, bmesh.types.BMVert)]:
            # Con algún abombamiento, menos en los bordes que se unen.
            borde = min(1.0, min(v.co.x - self.x0, self.x1 - v.co.x) / 0.3)
            v.co.y += cara * (0.028 + 0.008 * max(0.0, borde) * noise.noise(v.co * 2.0))
        bm.transform(piedra.sitio)
        malla = bpy.data.meshes.new("revoco")
        bm.to_mesh(malla)
        bm.free()
        antes = set(piedra.bm.faces)
        piedra.bm.from_mesh(malla)
        piedra.color = piedra.bm.loops.layers.float_color["Color"]
        piedra.pintar([c for c in piedra.bm.faces if c not in antes], REVOCO)


def jambas(hueco, fondo):
    """Sillares a los lados, uno largo y uno corto."""
    a, b, c, d = hueco
    for lado, borde in ((-1, a), (1, b)):
        z, n = c, 0
        while z < d - 0.05:
            h = min(d - z, 0.24)
            w = JAMBA + (0.1 if n % 2 else 0.0)
            material("piedra").bloque((borde + lado * w / 2, 0.0, z + h / 2), (w - 0.006, fondo, h - 0.01), variar(CANTERIA, 0.08), bisel=0.016, deforme=0.004)
            z, n = z + h, n + 1


def dintel(hueco, fondo, vencido):
    a, b, _, d = hueco
    material("madera_h").bloque(((a + b) / 2, 0.0, d + 0.1), (b - a + 0.62, fondo - 0.02, 0.2), ROBLE, girar(vencido, "Y"), 0.02, 0.008)


def ventana(hueco, contraventanas=False):
    a, b, c, d = hueco
    fondo = GRUESO + 0.07
    horizontal, vertical = material("madera_h"), material("madera_v")
    jambas(hueco, fondo)
    material("piedra").bloque((0.02, 0.0, c - 0.055), (b - a + 0.56, fondo + 0.12, 0.11), variar(CANTERIA, 0.05), bisel=0.02, deforme=0.006)
    dintel(hueco, fondo, 1.3)

    # Marco, con el travesaño partido.
    y = 0.05
    for x in (a + 0.035, b - 0.035):
        vertical.bloque((x, y, (c + d) / 2), (0.07, 0.09, d - c), variar(PINTURA), bisel=0.008)
    for z in (c + 0.03, d - 0.035):
        horizontal.bloque((0.0, y, z), (b - a - 0.14, 0.085, 0.06), variar(PINTURA), bisel=0.008)
    vertical.bloque((0.0, y, c + 0.36), (0.05, 0.05, 0.62), variar(PINTURA), girar(1.7, "Y"), 0.006)
    horizontal.bloque((-0.24, y, c + 0.62), (0.42, 0.045, 0.045), variar(PINTURA), girar(-2.9, "Y"), 0.006)

    if contraventanas:
        for lado in (-1, 1):
            gozne = Matrix.Translation((lado * (b + 0.05), -fondo / 2 - 0.03, d - 0.06)) @ girar(lado * -1.5, "Y")
            hoja(gozne, lado, 4, 0.13, 1.1, (-0.12, -0.86), falta=1 if lado > 0 else -1)
        return
    # Contraventana izquierda, abierta contra la pared y colgando de una bisagra.
    gozne = Matrix.Translation((a - 0.03, -fondo / 2 - 0.03, d - 0.12)) @ girar(9, "Y") @ girar(6, "Z")
    hoja(gozne, -1, 4, 0.125, 1.12, (-0.12, -0.86), falta=2, rota=3)


def hoja(gozne, hacia, tablas, ancho, largo, travesanos, falta=-1, rota=-1):
    """Tablas verticales que cuelgan de «gozne», con la primera pegada a él."""
    giro = gozne.to_3x3().to_4x4()
    for i in range(tablas):
        if i == falta:
            continue
        corto = largo * 0.2 if i == rota else 0.0
        centro = gozne @ Vector((hacia * ancho * (i + 0.52), 0.0, 0.06 - largo / 2 + corto / 2))
        material("madera_v").bloque(centro, (ancho - 0.01, 0.028, largo - corto), variar(PINTURA, 0.2), giro, 0.005)
    for z in travesanos:
        centro = gozne @ Vector((hacia * ancho * tablas / 2, -0.03, z))
        material("madera_h").bloque(centro, (ancho * tablas - 0.02, 0.03, 0.09), variar(PINTURA, 0.2), giro, 0.005)


def escombro(x, y, z, talla=None):
    color, medidas = (BARRO_COCIDO, (0.23, 0.11, 0.08)) if azar.random() < 0.7 else (REVOCO, (0.2, 0.16, 0.035))
    giro = girar(azar.uniform(0, 360), "Z") @ girar(azar.gauss(0, 26), "X") @ girar(azar.gauss(0, 26), "Y")
    f = talla or azar.uniform(0.55, 1.1)
    material("piedra").bloque((x, y, z), [t * f for t in medidas], variar(color, 0.22), giro, 0.01, 0.01)


def escombros(cantidad, menor, mayor, cima, hueco=None):
    """Al pie de la pared, sobre todo en «cima». No tapan el paso de las puertas."""
    for _ in range(cantidad):
        x = azar.triangular(menor, mayor, cima)
        lejos = abs(azar.gauss(0.0, 0.32))
        y = azar.choice((-1, 1)) * (GRUESO / 2 + lejos)
        if hueco and hueco[0] - 0.05 < x < hueco[1] + 0.05:
            continue
        monton = max(0.0, 0.42 - lejos * 0.55) * max(0.15, 1.0 - abs(x - cima) / 2.2)
        escombro(x, y, 0.13 + azar.uniform(0.0, monton))


# --- Piezas ---

def colision_muro(perfil, hueco=None, sitio=None):
    """Cajas de 1 m con la altura del borde, partidas por el hueco."""
    x0, x1 = perfil[0][0], perfil[-1][0]
    muro = Muro(x0, x1, perfil)
    cortes = sorted({x0, x1, *([hueco[0], hueco[1]] if hueco else []), *[x for x in (-1.25, 1.25) if x0 < x < x1]})
    for a, b in zip(cortes, cortes[1:]):
        # Una caja por altura parecida: la más baja del tramo, para no parar balas en el aire.
        cima = min(muro.alto(a + (b - a) * t / 8) for t in range(9)) if hueco is None or not hueco[0] <= (a + b) / 2 <= hueco[1] else min(muro.alto(a), muro.alto(b))
        tramos = [(0.0, cima)]
        if hueco and hueco[0] <= (a + b) / 2 <= hueco[1]:
            tramos = [(0.0, hueco[2]), (hueco[3], cima)]
        for z0, z1 in tramos:
            if z1 - z0 > 0.05:
                centro = (sitio or Matrix()) @ Matrix.Translation(((a + b) / 2, 0.0, (z0 + z1) / 2))
                colision(centro.translation, (b - a, GRUESO + 0.05, z1 - z0), centro.to_3x3().to_4x4())


def pared_ventana():
    """Acaba derruida por la derecha."""
    perfil = [(-2.0, 3.0), (-1.55, 3.08), (-1.2, 2.86), (-0.7, 2.75), (0.0, 2.62), (0.75, 2.6), (1.05, 2.2), (1.3, 1.95), (1.55, 1.4), (1.8, 1.15), (2.0, 0.7)]
    hueco = (-0.5, 0.5, 0.95, 2.15)
    Muro(-2.0, 2.0, perfil, hueco, (True, False)).construir()
    ventana(hueco)
    escombros(110, -1.9, 2.6, 1.7)
    material("madera_h").bloque((1.5, -0.62, 0.34), (1.5, 0.13, 0.12), ROBLE, girar(28, "Z") @ girar(10, "Y"), 0.012, 0.008)
    colision_muro(perfil, hueco)


def pared_lisa():
    perfil = [(-2.0, 3.0), (-1.4, 3.05), (-0.9, 2.8), (-0.35, 2.7), (0.1, 2.35), (0.5, 2.45), (0.9, 2.85), (1.4, 2.95), (2.0, 3.0)]
    Muro(-2.0, 2.0, perfil, semilla=11.3).construir()
    escombros(45, -1.7, 1.7, 0.2)
    colision_muro(perfil)


PERFIL_ENTERO = [(-2.0, 3.0), (-1.3, 3.0), (-0.6, 2.85), (0.2, 2.75), (0.8, 2.8), (1.3, 2.95), (2.0, 3.0)]
VENTANA = (-0.5, 0.5, 0.95, 2.15)
PUERTA = (-0.8, 0.8, 0.0, 2.2)


def pared_ventana_entera():
    """Como pared_ventana, pero casa por los dos lados."""
    Muro(-2.0, 2.0, PERFIL_ENTERO, VENTANA, semilla=21.4).construir()
    ventana(VENTANA, contraventanas=True)
    escombros(30, -1.8, 1.8, -1.0)
    colision_muro(PERFIL_ENTERO, VENTANA)


def pared_tapiada():
    """Con la ventana cegada con tablas: ni se ve ni se dispara por ella."""
    Muro(-2.0, 2.0, PERFIL_ENTERO, VENTANA, semilla=33.8).construir()
    fondo = GRUESO + 0.07
    a, b, c, d = VENTANA
    jambas(VENTANA, fondo)
    material("piedra").bloque((0.02, 0.0, c - 0.055), (b - a + 0.56, fondo + 0.12, 0.11), variar(CANTERIA, 0.05), bisel=0.02, deforme=0.006)
    dintel(VENTANA, fondo, 0.6)
    # Un fondo de tablas verticales cierra las rendijas de las clavadas por fuera.
    for i in range(6):
        material("madera_v").bloque((a + (i + 0.5) * (b - a) / 6, 0.02, (c + d) / 2), ((b - a) / 6 - 0.004, 0.03, d - c), variar(PINTURA, 0.25), bisel=0)
    for i, vuelta in enumerate((3, -4, 1.5, 6, -2)):
        material("madera_h").bloque((azar.uniform(-0.05, 0.05), -fondo / 2 - 0.02 - 0.01 * (i % 2), c + 0.14 + i * 0.235), (azar.uniform(1.3, 1.55), 0.03, 0.17), variar(ROBLE, 0.3), girar(vuelta, "Y"), 0.005, 0.004)
    escombros(30, -1.8, 1.8, 1.2)
    colision_muro(PERFIL_ENTERO)


def pared_lisa_b():
    """Otra pared lisa, para que no se note que se repite: casi entera y con una grieta arriba."""
    perfil = [(-2.0, 3.0), (-1.2, 2.95), (-0.95, 2.6), (-0.7, 2.5), (-0.45, 2.85), (0.4, 3.05), (1.2, 2.9), (2.0, 3.0)]
    Muro(-2.0, 2.0, perfil, semilla=52.6).construir()
    escombros(30, -1.8, 1.2, -0.7)
    colision_muro(perfil)


def vano_puerta():
    fondo = GRUESO + 0.07
    Muro(-2.0, 2.0, PERFIL_ENTERO, PUERTA, semilla=4.6).construir()
    jambas(PUERTA, fondo)
    dintel(PUERTA, fondo, -0.8)
    material("piedra").bloque((0.0, 0.0, 0.075), (1.62, fondo + 0.1, 0.15), variar(CANTERIA, 0.05), bisel=0.025, deforme=0.008)


def pared_paso():
    """El hueco de la puerta sin hojas: se cierra con dos piezas «hoja»."""
    vano_puerta()
    escombros(30, -1.9, 1.9, -1.4, PUERTA)
    colision_muro(PERFIL_ENTERO, PUERTA)


def hoja_puerta():
    """Media puerta de 0,8 m. El origen es el gozne, a la izquierda."""
    hoja(Matrix.Translation((0.0, 0.0, 2.12)), 1, 5, 0.158, 1.96, (-0.25, -1.0, -1.7))
    colision((0.4, 0.0, 1.15), (0.8, 0.08, 2.1))


def hastial():
    """Triángulo de 8 m que cierra el tejado por los extremos. Va con el mismo origen que la pared."""
    perfil = [(-4.0, 0.05), (-1.3, 1.5), (-0.8, 1.35), (-0.3, 1.8), (0.4, 1.62), (0.9, 1.7), (4.0, 0.05)]
    Muro(-4.0, 4.0, perfil, uniones=(False, False), semilla=61.0, sitio=Matrix.Translation((0.0, 0.0, ALTO))).construir()
    # Un tirante tapa el hueco que deja el borde roto de la pared de debajo.
    for x in (-1.98, 1.98):
        material("madera_h").bloque((x, 0.0, ALTO - 0.17), (3.94, GRUESO - 0.08, 0.42), variar(ROBLE), bisel=0.02, deforme=0.004)
    for lado in (-1, 1):
        colision((lado * 1.5, 0.0, ALTO + 0.5), (2.6, GRUESO, 1.0))


def pared_puerta():
    """Portón de dos hojas: queda una, abierta hacia dentro. La otra está en el suelo."""
    perfil, hueco = PERFIL_ENTERO, PUERTA
    vano_puerta()
    hoja(Matrix.Translation((-0.78, 0.16, 2.1)) @ girar(98, "Z") @ girar(2.5, "Y"), 1, 5, 0.155, 1.95, (-0.25, -1.55), rota=4)
    for i in range(4):
        material("madera_h").bloque((1.25 + azar.uniform(-0.05, 0.05), 0.85 + i * 0.16, 0.19 + i * 0.012), (1.7 - i * 0.12, 0.145, 0.03),
                                    variar(PINTURA, 0.2), girar(9 + azar.uniform(-2, 2), "Z") @ girar(2, "Y"), 0.005)
    escombros(40, -1.9, 1.9, 1.3, hueco)
    colision_muro(perfil, hueco)


def esquina():
    """Dos lados de 2 m, hacia +X y hacia +Y, con sillares donde se cruzan."""
    lado = [(0.25, 3.12), (0.7, 3.05), (1.3, 2.95), (2.0, 3.0)]
    otro = girar(90, "Z")
    Muro(0.25, 2.0, lado, uniones=(False, True), semilla=7.7).construir()
    Muro(0.25, 2.0, lado, uniones=(False, True), semilla=17.2, sitio=otro).construir()
    z, n, grueso = 0.0, 0, GRUESO + 0.07
    while z < 3.2:
        h = 0.3
        largo = 0.78 if n % 2 else 0.5
        corto = 0.5 if n % 2 else 0.78
        # Cada hilada es un sillar a lo largo de un lado y otro más corto en el contrario.
        material("piedra").bloque((largo / 2 - grueso / 2, 0.0, z + h / 2), (largo, grueso, h - 0.012), variar(CANTERIA, 0.09), bisel=0.02, deforme=0.005)
        if corto > 0.5:
            material("piedra").bloque((0.0, (corto + grueso) / 2 - grueso / 2 + 0.03, z + h / 2), (grueso - 0.004, corto - grueso + 0.05, h - 0.016), variar(CANTERIA, 0.09), bisel=0.02, deforme=0.005)
        z, n = z + h, n + 1
    for _ in range(26):
        # Solo por fuera: dentro estorbarían a otras piezas.
        lejos, a_lo_largo = 0.25 + abs(azar.gauss(0, 0.25)), azar.uniform(-0.4, 1.8)
        x, y = (a_lo_largo, -lejos) if azar.random() < 0.5 else (-lejos, a_lo_largo)
        escombro(x, y, 0.13 + azar.uniform(0.0, 0.1))
    colision((0.9, 0.0, 1.5), (2.2, GRUESO + 0.05, 3.0))
    colision((0.0, 1.1, 1.5), (GRUESO + 0.05, 1.8, 3.0))


def tejado(fondo=3.0, grados=40, hundido=True):
    """Una vertiente: se pone sobre una pared, con el mismo origen, y sube hacia dentro hasta la
    cumbrera, a 3 m. Medio hundida: quedan tejas abajo y a los lados."""
    pendiente = math.radians(grados)
    largo = fondo / math.cos(pendiente) + 0.45
    plano = Matrix.Translation((0.0, -0.45 * math.cos(pendiente), ALTO + 0.16 - 0.45 * math.sin(pendiente))) @ Matrix.Rotation(pendiente, 4, "X")
    giro = plano.to_3x3().to_4x4()

    def queda(x, s):
        """Positivo donde sigue habiendo tejas. «s» son los metros de pendiente desde el alero."""
        if not hundido:
            return 0.62 + 0.75 * noise.noise(Vector((x * 1.1, s * 1.1, 8.0)))
        lejos = math.hypot((x - 0.35) / 1.25, (s - 2.9) / 1.55)
        return lejos - 1.0 + 0.45 * noise.noise(Vector((x * 1.3, s * 1.3, 3.0)))

    material("madera_h").bloque((0.0, 0.0, ALTO + 0.06), (3.98, 0.18, 0.16), variar(ROBLE), bisel=0.012, deforme=0.004)
    material("madera_h").bloque((0.0, fondo, ALTO + 0.12 + fondo * math.tan(pendiente)), (3.98, 0.14, 0.2), variar(ROBLE), bisel=0.012, deforme=0.004)
    for i in range(6):
        x = -1.8 + i * 0.72
        partido = {3: 1.9, 4: 2.5}.get(i, largo) if hundido else largo
        material("madera_p").bloque(plano @ Vector((x, partido / 2, 0.0)), (0.09, partido, 0.14), variar(ROBLE), giro @ girar(azar.uniform(-0.6, 0.6), "Z"), 0.01, 0.004)
    # El trozo que falta de un par cuelga hacia dentro.
    if hundido:
        material("madera_v").bloque((0.38, 1.75, 3.75 - (0.25 if grados < 40 else 0.0)), (0.085, 0.13, 1.35), variar(ROBLE), girar(17, "X") @ girar(9, "Y"), 0.01, 0.006)
    s = 0.12
    while s < largo - 0.1:
        x = -1.99
        while x < 1.9:
            fin = min(1.99, x + azar.choice((0.72, 1.44)))
            if queda((x + fin) / 2, s) > -0.45 or azar.random() < 0.25:
                material("madera_h").bloque(plano @ Vector(((x + fin) / 2, s, 0.085)), (fin - x, 0.045, 0.028), variar(ROBLE, 0.25), giro @ girar(azar.uniform(-1, 1), "Z"), 0)
            x = fin
        s += 0.27
    # Tejas planas a matajunta, que montan sobre la fila de abajo.
    ancho, paso = 0.25, 0.27
    for f in range(int(largo / paso)):
        for c in range(17):
            x = -2.0 + ancho * (c + (0.0 if f % 2 else 0.5))
            a, b = max(-2.0, x - ancho / 2), min(2.0, x + ancho / 2)
            s = f * paso + 0.16
            if b - a < 0.05 or queda((a + b) / 2, s) < azar.uniform(-0.05, 0.08) or azar.random() < 0.025:
                continue
            suelta = queda((a + b) / 2, s) < 0.2 and azar.random() < 0.4
            torcida = girar(azar.uniform(-14, 14) if suelta else azar.uniform(-1.2, 1.2), "Z")
            baja = azar.uniform(0.02, 0.14) if suelta else 0.0
            material("piedra").bloque(plano @ Vector(((a + b) / 2, s - baja, 0.125 + azar.uniform(0.0, 0.006))), (b - a - 0.008, 0.36, 0.018),
                                      variar(TEJA, 0.25), giro @ girar(-3.2, "X") @ torcida, 0)
    if not hundido:
        colision(plano @ Vector((0.0, largo / 2, 0.06)), (4.0, largo, 0.24), giro)
        return
    # Una sola caja en la parte que aguanta; el agujero queda libre para las granadas.
    colision(plano @ Vector((0.0, 0.7, 0.06)), (4.0, 1.4, 0.24), giro)
    colision(plano @ Vector((-1.55, largo / 2 + 0.7, 0.06)), (0.9, largo - 1.4, 0.24), giro)


def tejado_hundido():
    """Vertiente para edificios de 8 m: llega a la cumbrera a 4 m."""
    tejado(4.0, 30)


def tejado_entero():
    tejado(4.0, 30, hundido=False)


def vigas():
    """Montón de vigas quemadas y tejas de un techo caído. Cubre a quien se agacha."""
    maderos = [((-0.1, 0.05, 0.3), 3.4, 4, 3), ((0.35, -0.4, 0.34), 2.9, -17, -5), ((-0.35, 0.42, 0.36), 2.6, 21, 7), ((0.1, 0.1, 0.62), 3.0, -9, 8), ((-0.5, -0.2, 0.68), 2.1, 33, -9)]
    for centro, largo, vuelta, sube in maderos:
        material("madera_h").bloque(centro, (largo, azar.uniform(0.15, 0.2), azar.uniform(0.16, 0.21)), variar(azar.choice((QUEMADO, QUEMADO, ROBLE)), 0.2),
                                    girar(vuelta, "Z") @ girar(sube, "Y") @ girar(azar.uniform(-14, 14), "X"), 0.016, 0.012)
    # Una apoyada en alto sobre el montón, y otra cruzada.
    material("madera_h").bloque((0.75, 0.0, 0.92), (2.6, 0.16, 0.17), QUEMADO, girar(8, "Z") @ girar(-27, "Y"), 0.016, 0.012)
    material("madera_p").bloque((-0.55, 0.0, 0.5), (0.17, 1.9, 0.18), variar(QUEMADO), girar(12, "Z") @ girar(6, "X"), 0.016, 0.012)
    for _ in range(10):
        material("madera_h").bloque((azar.uniform(-1.4, 1.4), azar.uniform(-0.7, 0.7), azar.uniform(0.2, 0.6)), (azar.uniform(0.6, 1.3), 0.045, 0.028),
                                    variar(ROBLE, 0.3), girar(azar.uniform(-60, 60), "Z") @ girar(azar.uniform(-20, 20), "Y"), 0)
    for i in range(150):
        x, y = azar.gauss(0, 0.75), azar.gauss(0, 0.42)
        z = 0.12 + max(0.0, 0.5 - math.hypot(x / 1.7, y / 0.9) * 0.45) * azar.random() ** 0.5
        if i % 3 == 0:
            escombro(x, y, z)
        else:
            giro = girar(azar.uniform(0, 360), "Z") @ girar(azar.gauss(0, 22), "X") @ girar(azar.gauss(0, 22), "Y")
            material("piedra").bloque((x, y, z), (0.24, 0.34 * azar.uniform(0.4, 1.0), 0.018), variar(TEJA, 0.25), giro, 0)
    colision((0.0, 0.0, 0.45), (2.6, 1.0, 0.9))


def rueda(sitio, radio=0.56, desde=0.0, hasta=360.0):
    """Rueda de carro con el eje en Z: cubo torneado, diez radios, pinas de madera y llanta de hierro."""
    madera = material("madera_h")
    tonos = [variar(ROBLE, 0.16) for _ in range(5)]
    def pina(angulo):
        return tonos[int(angulo / 72) % 5]
    madera.anillo(sitio, radio - 0.095, radio - 0.014, 0.075, pina, 40, desde, hasta)
    # La llanta sigue entera aunque falten pinas.
    madera.anillo(sitio, radio - 0.014, radio, 0.085, HIERRO, 40)
    for i in range(10):
        angulo = 18 + i * 36
        entero = desde <= angulo <= hasta
        largo = radio - 0.09 if entero else radio * azar.uniform(0.45, 0.7)
        # Más gruesos junto al cubo.
        for r0, r1, grueso in ((0.05, largo * 0.55, 0.05), (largo * 0.5, largo + (0.02 if entero else 0.0), 0.04)):
            giro = girar(-angulo, "Z")
            madera.bloque(sitio @ giro @ Vector((0.0, (r0 + r1) / 2, 0.0)), (grueso, r1 - r0, grueso * 0.85), variar(ROBLE, 0.12), sitio.to_3x3().to_4x4() @ giro, 0.007)
    madera.anillo(sitio, 0.0, 0.095, 0.2, variar(ROBLE, 0.1), 16)
    for z in (-0.085, 0.085):
        madera.anillo(sitio @ Matrix.Translation((0.0, 0.0, z)), 0.093, 0.104, 0.03, HIERRO, 16)
    madera.anillo(sitio, 0.0, 0.035, 0.27, HIERRO, 10)


def carro():
    """Volcado sobre un costado: el fondo de la caja hace de parapeto. Las ruedas miran a -Y."""
    horizontal, vertical = material("madera_h"), material("madera_v")
    # Fondo: tablas a tope, con las puntas desiguales.
    for i in range(6):
        horizontal.bloque((azar.uniform(-0.03, 0.03), 0.0, 0.1 + i * 0.182), (2.1 + azar.uniform(-0.08, 0.08), 0.045, 0.176), variar(ROBLE, 0.22), girar(azar.uniform(-0.5, 0.5), "Y"), 0.006)
    # Bastidor: dos largueros que siguen en las varas de tiro y tres travesaños.
    for z in (0.24, 0.86):
        horizontal.bloque((0.42, -0.075, z), (3.1, 0.09, 0.1), variar(ROBLE, 0.12), bisel=0.012, deforme=0.004)
    for x in (-0.9, -0.3, 0.9):
        vertical.bloque((x, -0.07, 0.55), (0.1, 0.08, 1.08), variar(ROBLE, 0.15), bisel=0.01)
    # Costados: el de abajo aguanta el peso y el de arriba ha perdido una tabla. Llevan estacas.
    for z, tablas in ((0.05, (0.11, 0.29, 0.47)), (1.1, (0.11, 0.29))):
        for y in tablas:
            horizontal.bloque((azar.uniform(-0.03, 0.03), y, z), (2.0 + azar.uniform(-0.1, 0.05), 0.165, 0.035), variar(ROBLE, 0.22), girar(azar.uniform(-0.8, 0.8), "Z"), 0.005)
        for x in (-0.8, 0.0, 0.8):
            material("madera_p").bloque((x, 0.28, z + (0.035 if z < 0.5 else -0.035)), (0.07, 0.6, 0.045), variar(ROBLE, 0.15), bisel=0.008)
    # Testero, a la izquierda.
    for y in (0.12, 0.31):
        vertical.bloque((-1.0, y, 0.57), (0.035, 0.17, 1.02), variar(ROBLE, 0.2), bisel=0.005)
    # El eje queda de pie: una rueda en el aire. La otra se ha soltado y se apoya en el fondo.
    vertical.bloque((0.28, -0.17, 0.62), (0.1, 0.1, 1.1), variar(ROBLE), bisel=0.012)
    for z in (0.24, 0.86):
        horizontal.bloque((0.28, -0.17, z), (0.16, 0.12, 0.05), HIERRO, bisel=0.006)
    rueda(Matrix.Translation((0.28, -0.17, 1.24)) @ girar(3, "X") @ girar(-2, "Y"))
    rueda(Matrix.Translation((-0.62, -0.46, 0.56)) @ girar(76, "X") @ girar(20, "Z"), desde=0.0, hasta=288.0)
    colision((0.0, 0.02, 0.56), (2.1, 0.6, 1.12))


def pozo():
    """Brocal de sillares curvos con torno, cuerda, cubo y unas tablas que lo tapan a medias."""
    piedra, vertical, horizontal = material("piedra"), material("madera_v"), material("madera_h")
    # Relleno macizo, algo hundido: por las juntas se ve mortero, no el otro lado.
    piedra.anillo(Matrix.Translation((0.0, 0.0, 0.42)), 0.535, 0.745, 0.84, MORTERO, 36)
    for f in range(4):
        remate = f == 3
        cantidad, alto = (9, 0.17) if remate else (11, 0.27)
        z = 0.915 if remate else 0.135 + f * 0.275
        dentro, fuera = (0.49, 0.83) if remate else (0.515, 0.775)
        angulo = 13.0 * f
        cortes = [360 / cantidad * (i + azar.uniform(-0.12, 0.12)) for i in range(cantidad)]
        for i, corte in enumerate(cortes):
            fin = cortes[(i + 1) % cantidad] + (360 if i == cantidad - 1 else 0)
            sitio = Matrix.Translation((0.0, 0.0, z)) @ girar(azar.uniform(-0.5, 0.5), "X")
            piedra.anillo(sitio, dentro + azar.uniform(-0.01, 0.01), fuera + azar.uniform(-0.015, 0.015), alto - 0.012, variar(CANTERIA, 0.12),
                          48, angulo + corte + 0.7, angulo + fin - 0.7, bisel=0.016, deforme=0.004)
    piedra.anillo(Matrix.Translation((0.0, 0.0, 0.2)), 0.0, 0.54, 0.1, (0.035, 0.035, 0.03), 24)
    # Tablas podridas sobre la mitad de la boca.
    for i, y in enumerate((0.2, 0.37, 0.54)):
        horizontal.bloque((azar.uniform(-0.05, 0.05), y, 1.018 + 0.004 * i), (1.42 - i * 0.12, 0.155, 0.032), variar(ROBLE, 0.25), girar(azar.uniform(-3, 3), "Z"), 0.006, 0.003)
    # Torno.
    for x in (-0.68, 0.68):
        vertical.bloque((x, 0.0, 1.5), (0.12, 0.12, 1.1), variar(ROBLE, 0.12), girar(x * 1.5, "Y"), 0.015, 0.004)
        for y in (-1, 1):
            vertical.bloque((x, y * 0.2, 1.2), (0.07, 0.07, 0.56), variar(ROBLE, 0.15), girar(y * 36, "X"), 0.01)
    horizontal.bloque((0.0, 0.0, 2.07), (1.8, 0.13, 0.11), variar(ROBLE, 0.12), girar(1.5, "Y"), 0.015, 0.004)
    eje = Matrix.Translation((0.0, 0.0, 1.62)) @ girar(90, "Y")
    horizontal.anillo(eje, 0.0, 0.08, 1.24, variar(ROBLE, 0.1), 16)
    horizontal.anillo(eje, 0.0, 0.022, 1.75, HIERRO, 8)
    horizontal.bloque((0.87, 0.0, 1.5), (0.03, 0.04, 0.27), HIERRO, bisel=0.006)
    horizontal.anillo(Matrix.Translation((0.97, 0.0, 1.38)) @ girar(90, "Y"), 0.0, 0.022, 0.2, variar(ROBLE), 8)
    cuerda = (0.45, 0.38, 0.27)
    for i in range(7):
        horizontal.anillo(eje @ Matrix.Translation((0.0, 0.0, -0.1 + i * 0.03)), 0.075, 0.098, 0.027, variar(cuerda, 0.12), 14)
    vertical.anillo(Matrix.Translation((-0.09, -0.088, 1.36)), 0.0, 0.012, 0.52, cuerda, 6)
    # Cubo colgado: duelas y dos aros.
    for i in range(12):
        giro = girar(i * 30, "Z")
        vertical.bloque(Vector((-0.09, -0.088, 0.98)) + giro @ Vector((0.0, 0.122, 0.0)), (0.066, 0.016, 0.25), variar(ROBLE, 0.2), giro @ girar(-5, "X"), 0)
    for z, r in ((0.91, 0.137), (1.05, 0.149)):
        horizontal.anillo(Matrix.Translation((-0.09, -0.088, z)), r - 0.012, r, 0.022, HIERRO, 18)
    horizontal.anillo(Matrix.Translation((-0.09, -0.088, 0.88)), 0.0, 0.118, 0.02, variar(ROBLE), 12)
    colision((0.0, 0.0, 0.5), (1.55, 1.55, 1.0))


def lena():
    """Leña apilada entre dos estacas."""
    radio = 0.115
    for f in range(5):
        for i in range(9 - f % 2):
            r = radio * azar.uniform(0.86, 1.02)
            sitio = Matrix.Translation(((i - (8 - f % 2) / 2) * radio * 2, azar.uniform(-0.05, 0.05), 0.2 + f * radio * 1.78)) @ girar(90, "X") @ girar(azar.uniform(0, 60), "Z")
            tronco = material("madera_p")
            nuevos = bmesh.ops.create_cone(tronco.bm, cap_ends=True, segments=7, radius1=r, radius2=r * 0.95, depth=0.85, matrix=sitio)["verts"]
            corteza = variar(ROBLE, 0.2)
            for cara in {c for v in nuevos for c in v.link_faces}:
                tronco.pintar([cara], variar((0.5, 0.4, 0.28), 0.12) if len(cara.verts) > 4 else corteza)
    for x in (-1.1, 1.1):
        material("madera_v").bloque((x, 0.0, 0.65), (0.09, 0.1, 1.3), variar(ROBLE), girar(x * 3, "Y"), 0.01, 0.004)
    colision((0.0, 0.0, 0.55), (2.2, 0.85, 1.1))


PIEZAS = {f.__name__: f for f in (
    pared_lisa, pared_lisa_b, pared_ventana, pared_ventana_entera, pared_tapiada, pared_puerta, pared_paso, hoja_puerta,
    esquina, hastial, tejado, tejado_hundido, tejado_entero, vigas, carro, pozo, lena)}


def main():
    pedidas = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for nombre in pedidas or PIEZAS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        piezas.clear()
        colisiones.clear()
        azar.seed(1918)
        PIEZAS[nombre]()
        print(nombre, {m.nombre: m.terminar() for m in piezas.values()}, "triángulos")
        for i, (sitio, tamano) in enumerate(colisiones):
            malla = bpy.data.meshes.new("colision")
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            bm.to_mesh(malla)
            bm.free()
            caja = bpy.data.objects.new(f"colision_{i}", malla)
            caja.matrix_world = sitio @ Matrix.Diagonal((*tamano, 1.0))
            caja.display_type = "WIRE"
            caja.hide_render = True
            bpy.context.scene.collection.objects.link(caja)
        CARPETA.mkdir(exist_ok=True)
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(CARPETA / f"{nombre}.blend"))


main()
