"""Modela la pared en ruinas con ventana y la guarda en modelado/pared_ventana.blend.

    blender --background --factory-startup --python herramientas/blender/modelar_pared.py

Vuelve a crear el fichero desde cero: si se ha retocado a mano en Blender, no lances esto, solo
exportar.py. Medidas en metros. En Blender, Z es arriba y -Y es la cara de fuera (+Z en Godot).

Cada objeto lleva en su nombre el material que tendrá en el juego: piedra, madera_h o madera_v (con la
veta horizontal o vertical). El color va en los vértices.
"""
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

SALIDA = Path(__file__).resolve().parents[2] / "modelado" / "pared_ventana.blend"

ANCHO, GRUESO = 4.0, 0.4
LADRILLO = (0.25, 0.1)
# Hueco de la ventana: izquierda, derecha, abajo y arriba.
VENTANA = (-0.5, 0.5, 0.95, 2.15)
JAMBA = 0.2
# Borde superior derruido: x y altura.
PERFIL = [(-2.0, 3.0), (-1.55, 3.08), (-1.2, 2.86), (-0.7, 2.75), (0.0, 2.62), (0.75, 2.6), (1.05, 2.2), (1.3, 1.95), (1.55, 1.4), (1.8, 1.15), (2.0, 0.7)]

BARRO_COCIDO = (0.43, 0.3, 0.235)
MORTERO = (0.43, 0.39, 0.33)
REVOCO = (0.66, 0.61, 0.51)
CANTERIA = (0.58, 0.55, 0.48)
ROBLE = (0.3, 0.23, 0.16)
PINTURA = (0.31, 0.345, 0.325)

azar = random.Random(1918)


def alto(x):
    for (a, ya), (b, yb) in zip(PERFIL, PERFIL[1:]):
        if x <= b:
            return ya + (yb - ya) * max(0.0, x - a) / (b - a)
    return PERFIL[-1][1]


def variar(color, cantidad=0.15):
    f = azar.uniform(1 - cantidad, 1 + cantidad)
    return tuple(c * f for c in color)


class Pieza:
    """Una malla a la que se van añadiendo trozos de color."""

    def __init__(self, nombre):
        self.nombre = nombre
        self.bm = bmesh.new()
        self.color = self.bm.loops.layers.float_color.new("Color")

    def pintar(self, caras, color):
        # El atributo va en luz lineal.
        rgb = [c ** 2.2 for c in color] + [1.0]
        for cara in caras:
            for esquina in cara.loops:
                esquina[self.color] = rgb

    def bloque(self, centro, tamano, color, giro=None, bisel=0.012, deforme=0.0):
        nuevos = bmesh.ops.create_cube(self.bm, size=1.0)["verts"]
        matriz = Matrix.Translation(centro) @ (giro or Matrix()) @ Matrix.Diagonal((*tamano, 1.0))
        for v in nuevos:
            v.co = matriz @ v.co
            v.co += Vector(azar.uniform(-deforme, deforme) for _ in range(3))
        caras = {c for v in nuevos for c in v.link_faces}
        self.pintar(caras, color)
        if bisel:
            aristas = {a for v in nuevos for a in v.link_edges}
            bmesh.ops.bevel(self.bm, geom=list(aristas), offset=bisel, segments=1, affect="EDGES")

    def terminar(self):
        malla = bpy.data.meshes.new(self.nombre)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(malla)
        self.bm.free()
        malla.color_attributes.active_color_index = 0
        objeto = bpy.data.objects.new(self.nombre, malla)
        bpy.context.scene.collection.objects.link(objeto)
        return objeto


def en_ventana(x0, x1, z0, z1, margen=0.0):
    a, b, c, d = VENTANA
    return x1 > a - margen and x0 < b + margen and z1 > c - margen and z0 < d + margen


def tapado(x0, x1, z0, z1):
    """El revoco lo cubre entero por las dos caras: no hace falta dibujarlo."""
    if x0 < -ANCHO / 2 + 0.01 or x1 > ANCHO / 2 - 0.01 or en_ventana(x0, x1, z0, z1, JAMBA + 0.15):
        return False
    return all(queda_revoco(x, z, cara) > 0.12 for x in (x0, x1) for z in (z0, z1) for cara in (-1, 1))


def ladrillos(piedra):
    """Hiladas a matajunta de todo el grueso. El mortero es un bloque liso algo más hundido."""
    largo, fila = LADRILLO
    for f in range(math.ceil(3.2 / fila)):
        z0, z1 = f * fila, (f + 1) * fila
        x = -ANCHO / 2 - (largo / 2 if f % 2 else 0.0)
        while x < ANCHO / 2:
            a, b = max(x, -ANCHO / 2), min(x + largo, ANCHO / 2)
            x += largo
            if b - a < 0.05 or z1 > alto((a + b) / 2) + azar.uniform(-0.06, 0.06):
                continue
            # La ventana corta los ladrillos que la tocan.
            tramos = [(a, b)]
            if en_ventana(a, b, z0 + 0.01, z1 - 0.01, JAMBA * 0.5):
                tramos = [(a, min(b, VENTANA[0] - JAMBA * 0.5)), (max(a, VENTANA[1] + JAMBA * 0.5), b)]
            for a, b in tramos:
                if b - a < 0.05 or tapado(a, b, z0, z1):
                    continue
                arriba = z1 > alto((a + b) / 2) - 0.25
                giro = Matrix.Rotation(azar.uniform(-0.05, 0.05), 4, "Z") if arriba else None
                piedra.bloque(((a + b) / 2, azar.uniform(-0.008, 0.008), (z0 + z1) / 2),
                              (b - a - 0.014, GRUESO, fila - 0.014), variar(BARRO_COCIDO, 0.22), giro, 0.009)


def mortero(piedra):
    paso = 0.25
    for i in range(int(ANCHO / paso)):
        a = -ANCHO / 2 + i * paso
        cima = min(alto(a + 0.02), alto(a + paso - 0.02)) - 0.16
        tramos = [(0.0, cima)]
        if en_ventana(a, a + paso, 0.0, 3.0, 0.02):
            tramos = [(0.0, VENTANA[2] - 0.05), (VENTANA[3] + 0.1, cima)]
        for z0, z1 in tramos:
            if z1 - z0 > 0.05:
                piedra.bloque((a + paso / 2, 0.0, (z0 + z1) / 2), (paso, GRUESO - 0.03, z1 - z0), MORTERO, bisel=0)


def queda_revoco(x, z, cara):
    """Positivo donde aún hay revoco. Se ha caído arriba, junto a la rotura, y a grandes manchas."""
    p = Vector((x * 0.9, z * 0.9, 5.0 * cara))
    valor = noise.fractal(p, 1.0, 2.0, 4) + 0.12 + 0.05 * noise.noise(p * 9)
    valor = min(valor, (alto(x) - z - 0.22) * 1.6 + 0.35 * noise.noise(p * 3))
    # Abajo, la humedad se lo come.
    return min(valor, (z - 0.12) * 1.5 + 0.3 * noise.noise(p * 2.3))


def revoco(piedra, cara):
    """Capa de 3 cm con el borde recortado por el contorno de queda_revoco."""
    paso, y = 0.1, cara * (GRUESO / 2 + 0.004)
    bm = bmesh.new()
    a0, b0, c0, d0 = VENTANA[0] - JAMBA, VENTANA[1] + JAMBA, VENTANA[2] - 0.1, VENTANA[3] + 0.22
    for i in range(round(ANCHO / paso)):
        for k in range(32):
            x, z = -ANCHO / 2 + i * paso, k * paso
            if x + paso / 2 > a0 and x + paso / 2 < b0 and z + paso / 2 > c0 and z + paso / 2 < d0:
                continue
            esquinas = [(x, z), (x + paso, z), (x + paso, z + paso), (x, z + paso)]
            valores = [queda_revoco(*e, cara) for e in esquinas]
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
    base = list(bm.faces)
    nuevas = bmesh.ops.extrude_face_region(bm, geom=base)["geom"]
    for v in [g for g in nuevas if isinstance(g, bmesh.types.BMVert)]:
        # Hacia fuera, más fino en el borde, con algún abombamiento.
        v.co.y += cara * (0.028 + 0.008 * noise.noise(v.co * 2.0))
    malla = bpy.data.meshes.new("revoco")
    bm.to_mesh(malla)
    bm.free()
    antes = set(piedra.bm.faces)
    piedra.bm.from_mesh(malla)
    piedra.color = piedra.bm.loops.layers.float_color["Color"]
    piedra.pintar([c for c in piedra.bm.faces if c not in antes], REVOCO)


def ventana(piedra, horizontal, vertical):
    a, b, c, d = VENTANA
    fondo = GRUESO + 0.07
    # Jambas de sillares, uno largo y uno corto.
    for lado, borde in ((-1, a), (1, b)):
        z, n = c, 0
        while z < d - 0.05:
            h = min(d - z, 0.24)
            w = JAMBA + (0.1 if n % 2 else 0.0)
            piedra.bloque((borde + lado * w / 2, 0.0, z + h / 2), (w - 0.006, fondo, h - 0.01), variar(CANTERIA, 0.08), bisel=0.016, deforme=0.004)
            z, n = z + h, n + 1
    piedra.bloque((0.02, 0.0, c - 0.055), (b - a + 0.56, fondo + 0.12, 0.11), variar(CANTERIA, 0.05), bisel=0.02, deforme=0.006)
    # El dintel de roble ha cedido un poco.
    horizontal.bloque((0.0, 0.0, d + 0.1), (b - a + 0.62, fondo - 0.02, 0.2), ROBLE, Matrix.Rotation(0.022, 4, "Y"), 0.02, 0.008)

    # Marco, con el travesaño partido.
    y = 0.05
    for x in (a + 0.035, b - 0.035):
        vertical.bloque((x, y, (c + d) / 2), (0.07, 0.09, d - c), variar(PINTURA), bisel=0.008)
    for z in (c + 0.03, d - 0.035):
        horizontal.bloque((0.0, y, z), (b - a - 0.14, 0.085, 0.06), variar(PINTURA), bisel=0.008)
    vertical.bloque((0.0, y, c + 0.36), (0.05, 0.05, 0.62), variar(PINTURA), Matrix.Rotation(0.03, 4, "Y"), 0.006)
    horizontal.bloque((-0.24, y, c + 0.62), (0.42, 0.045, 0.045), variar(PINTURA), Matrix.Rotation(-0.05, 4, "Y"), 0.006)

    # Contraventana izquierda, abierta contra la pared y colgando de una bisagra.
    gozne = Matrix.Translation((a - 0.03, -fondo / 2 - 0.03, d - 0.12)) @ Matrix.Rotation(0.16, 4, "Y") @ Matrix.Rotation(0.1, 4, "Z")
    for i in range(4):
        if i == 2:
            continue  # Falta una tabla.
        corto = 0.22 if i == 3 else 0.0
        centro = gozne @ Vector((-0.065 - i * 0.125, 0.0, -0.5 + corto / 2))
        vertical.bloque(centro, (0.115, 0.028, 1.12 - corto), variar(PINTURA, 0.2), gozne.to_3x3().to_4x4(), 0.005)
    for z in (-0.12, -0.86):
        centro = gozne @ Vector((-0.25, -0.03, z))
        horizontal.bloque(centro, (0.48, 0.03, 0.09), variar(PINTURA, 0.2), gozne.to_3x3().to_4x4(), 0.005)


def escombros(piedra, horizontal):
    """Más cantidad bajo la esquina caída."""
    for i in range(110):
        x = azar.triangular(-1.9, 2.6, 1.7)
        lejos = abs(azar.gauss(0.0, 0.32))
        y = azar.choice((-1, 1)) * (GRUESO / 2 + lejos)
        if x > 1.95:
            y = azar.uniform(-0.5, 0.5)
        monton = max(0.0, 0.42 - lejos * 0.55) * max(0.15, min(1.0, (x + 0.6) / 2.2))
        giro = Matrix.Rotation(azar.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(azar.gauss(0, 0.45), 4, "X") @ Matrix.Rotation(azar.gauss(0, 0.45), 4, "Y")
        color, talla = (BARRO_COCIDO, (0.23, 0.11, 0.08)) if azar.random() < 0.7 else (REVOCO, (0.2, 0.16, 0.035))
        f = azar.uniform(0.55, 1.1)
        piedra.bloque((x, y, 0.13 + azar.uniform(0.0, monton)), [t * f for t in talla], variar(color, 0.22), giro, 0.01, 0.01)
    horizontal.bloque((1.5, -0.62, 0.34), (1.5, 0.13, 0.12), ROBLE, Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(0.17, 4, "Y"), 0.012, 0.008)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    piedra, horizontal, vertical = Pieza("piedra"), Pieza("madera_h"), Pieza("madera_v")
    mortero(piedra)
    ladrillos(piedra)
    for cara in (-1, 1):
        revoco(piedra, cara)
    ventana(piedra, horizontal, vertical)
    escombros(piedra, horizontal)
    for pieza in (piedra, horizontal, vertical):
        objeto = pieza.terminar()
        print(objeto.name, sum(len(c.vertices) - 2 for c in objeto.data.polygons), "triángulos")
    SALIDA.parent.mkdir(exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SALIDA))


main()
