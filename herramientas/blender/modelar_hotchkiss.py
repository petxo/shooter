"""Modela la ametralladora Hotchkiss modelo 1914 con su trípode de 1916.

    blender --background --factory-startup --python herramientas/blender/modelar_hotchkiss.py
    blender --background --python herramientas/blender/modelar_hotchkiss.py -- exportar

Sin nada, la crea desde cero en modelado/hotchkiss/, borrando los retoques a mano, y la exporta a
godot/modelos/hotchkiss/. Tras retocar el .blend, lanzarlo con «exportar». Con «foto=CARPETA» guarda
además imágenes.

Tres objetos, para poder apuntarla: «tripode», con el origen en el suelo; «horquilla», que gira
sobre el eje vertical, y «arma», que sube y baja sobre sus muñones. Los dos últimos tienen el origen en
el centro de los muñones, a ALTO_MUNON del suelo. El cañón mira a +Y (-Z en Godot). Metros.
Aparte van el «peine», vacío, y un «cartucho»: el juego pone los 24 y los va gastando.

El perfil sale de una foto de lado, a 1 mm por píxel: u() y v() pasan de sus píxeles a metros.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

RAIZ = Path(__file__).resolve().parents[2]
BLEND = RAIZ / "modelado" / "hotchkiss" / "hotchkiss.blend"
SALIDA = RAIZ / "godot" / "modelos" / "hotchkiss"

ALTO_MUNON = 0.85
MUNON = (778, 130)
ACERO = (0.17, 0.165, 0.165)
NEGRO = (0.085, 0.082, 0.08)
PARDO = (0.215, 0.175, 0.15)
GASTADO = (0.36, 0.34, 0.32)
LATON = (0.4, 0.34, 0.21)
COBRE = (0.42, 0.25, 0.16)
VERDE = (0.185, 0.235, 0.165)
BARRO = (0.29, 0.235, 0.17)


def u(px):
    return (px - MUNON[0]) / 1000


def v(py):
    return (MUNON[1] - py) / 1000


class Malla:
    def __init__(self, nombre):
        self.nombre = nombre
        self.bm = bmesh.new()
        self.color = self.bm.loops.layers.float_color.new("Color")

    def caras(self, puntos, caras, color, bisel=0.0):
        vs = [self.bm.verts.new(p) for p in puntos]
        nuevas = [self.bm.faces.new([vs[i] for i in c]) for c in caras]
        bmesh.ops.recalc_face_normals(self.bm, faces=nuevas)
        for cara in nuevas:
            for esquina in cara.loops:
                esquina[self.color] = (*color, 1.0)
        if bisel:
            cantos = bmesh.ops.bevel(self.bm, geom=list({a for c in nuevas for a in c.edges}), offset=bisel, segments=1, affect="EDGES", clamp_overlap=True)["faces"]
            # Los cantos son lo primero que pierde el pavonado o la pintura.
            claro = Vector(color).lerp(Vector(GASTADO), 0.4)
            for cara in cantos:
                for esquina in cara.loops:
                    esquina[self.color] = (*claro, 1.0)

    def anillos(self, anillos, color, cerrado=False, bisel=0.0):
        """Une secciones con el mismo número de puntos. Tapa los extremos si no está cerrado."""
        n, m = len(anillos[0]), len(anillos)
        caras = [(i * n + g, i * n + (g + 1) % n, (i + 1) % m * n + (g + 1) % n, (i + 1) % m * n + g)
                 for i in range(m if cerrado else m - 1) for g in range(n)]
        if not cerrado:
            caras += [tuple(range(n)), tuple(range((m - 1) * n, m * n))]
        self.caras([p for a in anillos for p in a], caras, color, bisel)

    def torno(self, perfil, color, sitio=Matrix(), lados=20, cerrado=False):
        """Gira el perfil [(distancia, radio)] alrededor del eje Y de «sitio»."""
        self.anillos([[sitio @ Vector((r * math.cos(math.tau * (g + 0.5) / lados), d, r * math.sin(math.tau * (g + 0.5) / lados)))
                       for g in range(lados)] for d, r in perfil], color, cerrado)

    def placa(self, silueta, x0, x1, color, bisel=0.002):
        """Silueta en píxeles de la foto, con grueso de x0 a x1."""
        self.anillos([[Vector((x, u(px), v(py))) for px, py in silueta] for x in (x0, x1)], color, bisel=bisel)

    def caja(self, centro, tamano, color, giro=Matrix(), bisel=0.002):
        m = Matrix.Translation(centro) @ giro.to_4x4()
        a, b, c = (t / 2 for t in tamano)
        self.anillos([[m @ Vector(p) for p in ((-a, y, -c), (a, y, -c), (a, y, c), (-a, y, c))] for y in (-b, b)], color, bisel=bisel)

    def tubo(self, puntos, radios, color, lados=10, cerrado=False, aplastar=1.0):
        """Barra a lo largo de un camino. «aplastar» estrecha el lado que mira a X."""
        puntos = [Vector(p) for p in puntos]
        if not isinstance(radios, (list, tuple)):
            radios = [radios] * len(puntos)
        n = len(puntos)
        anillos, lado = [], None
        for i, p in enumerate(puntos):
            antes = puntos[i - 1] if i or cerrado else p
            eje = (puntos[(i + 1) % n] if i + 1 < n or cerrado else p) - antes
            eje.normalize()
            if lado is None:
                lado = Vector((1, 0, 0)) if abs(eje.x) < 0.9 else Vector((0, 1, 0))
            lado = (lado - eje * lado.dot(eje)).normalized()
            otro = eje.cross(lado)
            anillos.append([p + (lado * math.cos(a) * aplastar + otro * math.sin(a)) * radios[i]
                            for a in (math.tau * (g + 0.5) / lados for g in range(lados))])
        self.anillos(anillos, color, cerrado)

    def acabar(self, origen, tierra=False):
        """Desgaste de la pintura, barro abajo y objeto en la escena."""
        for cara in self.bm.faces:
            for esquina in cara.loops:
                p = esquina.vert.co
                base = Vector(esquina[self.color][:3])
                mancha = noise.noise(p * 28) + 0.5 * noise.noise(p * 75)
                if base.y > max(base.x, base.z) * 1.1:
                    base = base.lerp(Vector(PARDO), min(1, max(0, (mancha - 0.12) * 3.5)))
                else:
                    base = base.lerp(Vector(GASTADO), 0.35 * max(0, mancha))
                base *= 1 + 0.22 * noise.noise(p * 11)
                if tierra:
                    base = base.lerp(Vector(BARRO), 0.85 * min(1, max(0, 1 - (p.z + 0.05 * mancha) / 0.16)))
                # El atributo va en luz lineal.
                esquina[self.color] = [max(0.0, c) ** 2.2 for c in base] + [1.0]
        datos = bpy.data.meshes.new(self.nombre)
        self.bm.to_mesh(datos)
        datos.shade_smooth()
        datos.set_sharp_from_angle(angle=math.radians(38))
        datos.color_attributes.active_color_index = 0
        objeto = bpy.data.objects.new(self.nombre, datos)
        objeto.location = origen
        bpy.context.scene.collection.objects.link(objeto)
        print(self.nombre, sum(len(c.vertices) - 2 for c in datos.polygons), "triángulos")


def curva(puntos, pasos=5, cerrada=False):
    """Suaviza un camino pasando por todos sus puntos."""
    p = [Vector(q) for q in puntos]
    n = len(p)
    salida = []
    for i in range(n if cerrada else n - 1):
        a, b, c, d = (p[(i + k) % n] if cerrada else p[min(n - 1, max(0, i + k))] for k in (-1, 0, 1, 2))
        for k in range(pasos):
            t = k / pasos
            salida.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return salida if cerrada else salida + [p[-1]]


def de_lado(x, *pixeles):
    return [(x, u(a), v(b)) for a, b in pixeles]


def en(p, giro_z=0.0, giro_x=0.0):
    return Matrix.Translation(p) @ Matrix.Rotation(math.radians(giro_z), 4, "Z") @ Matrix.Rotation(math.radians(giro_x), 4, "X")


def arma():
    m = Malla("arma")
    eje = en((0, 0, v(117)))

    def giro(perfil, color=ACERO, sitio=eje, lados=20):
        m.torno([(u(px), r / 1000) for px, r in perfil], color, sitio, lados)

    # Cajón de mecanismos, con la tapa redondeada y la trasera en cuesta.
    def seccion(px, arriba, abajo, medio=0.029):
        z, w = v(arriba), v(abajo)
        return [Vector((x, u(px), h)) for x, h in ((-medio + 0.003, w), (medio - 0.003, w), (medio, w + 0.003), (medio, z - 0.012), (medio - 0.004, z - 0.004),
                (medio - 0.013, z), (-medio + 0.013, z), (-medio + 0.004, z - 0.004), (-medio, z - 0.012), (-medio, w + 0.003))]
    m.anillos([seccion(300, 146, 202), seccion(303, 143, 205), seccion(345, 105, 207), seccion(622, 103, 208), seccion(626, 105, 206)], ACERO)
    # Ventana de alimentación, abierta por los dos lados: hueco oscuro, marco, cierre y bandeja de latón.
    m.placa([(622, 100), (806, 100), (806, 206), (622, 206)], -0.017, 0.017, NEGRO, 0)
    m.placa([(622, 94), (806, 94), (806, 107), (640, 107), (622, 104)], -0.031, 0.031, ACERO)
    m.placa([(622, 160), (806, 160), (806, 210), (622, 210)], -0.031, 0.031, ACERO)
    m.placa([(730, 96), (808, 96), (808, 209), (730, 209)], -0.033, 0.033, ACERO, 0.003)
    m.torno([(u(648), 0.0065), (u(712), 0.0065), (u(713), 0.0045), (u(728), 0.0045)], GASTADO, en((0.02, 0, v(119))), 10)
    m.torno([(u(648), 0.0065), (u(728), 0.0065)], GASTADO, en((-0.02, 0, v(119))), 10)
    for s in (-1, 1):
        m.placa([(656, 139), (730, 139), (730, 150), (712, 150), (712, 155), (690, 155), (690, 150), (656, 150)], s * 0.014, s * 0.031, LATON, 0.001)
        # Chapa lateral, tornillos y tirantes.
        m.placa([(334, 199), (334, 142), (350, 128), (574, 128), (574, 199)], s * 0.028, s * 0.0305, ACERO, 0.001)
        m.placa([(404, 203), (404, 196), (430, 166), (458, 166), (458, 203)], s * 0.029, s * 0.0325, ACERO, 0.001)
        for px, py, r in ((515, 143, 12), (312, 164, 9), (416, 192, 4), (548, 188, 4), (745, 198, 5), (793, 108, 5), (640, 172, 4)):
            m.torno([(0.0, r / 1000), (0.0035, r / 1000), (0.005, r * 0.75 / 1000)], ACERO, en((s * 0.0295, u(px), v(py)), -90 * s), 12)
        # Muñones.
        m.torno([(0.0, 0.019), (0.026, 0.019), (0.029, 0.016)], ACERO, en((s * 0.026, 0, 0), -90 * s), 18)
    # Palanca de la alimentación, de latón, en el costado derecho.
    m.placa([(609, 124), (624, 124), (624, 176), (609, 176)], 0.029, 0.035, LATON, 0.0015)
    m.torno([(0.0, 0.009), (0.005, 0.009)], LATON, en((0.033, u(617), v(136)), -90), 12)
    m.placa([(594, 172), (636, 172), (636, 202), (594, 202)], 0.029, 0.0335, ACERO, 0.0015)

    # Radiador de cinco aletas y cañón.
    radiador = [(800, 22), (808, 22)]
    for k in range(5):
        c = 823 + k * 29
        radiador += [(c - 12, 21), (c - 6, 25), (c - 2, 34), (c, 35), (c + 2, 34)] + ([(c + 6, 25), (c + 12, 21)] if k < 4 else [(c + 8, 27), (c + 20, 17)])
    giro(radiador, NEGRO, lados=32)
    giro([(945, 15.5), (1086, 15), (1200, 14), (1338, 13.2), (1356, 13.2), (1357, 11.8), (1440, 11.8)])
    giro([(1083, 20), (1085, 22), (1125, 22), (1127, 20)])
    giro([(1332, 15.5), (1334, 17), (1356, 17), (1358, 15.5)])
    giro([(1438, 14.5), (1440, 16), (1461, 16), (1463, 14.5)], lados=6)
    giro([(1462, 13), (1476, 12), (1488, 8), (1502, 6), (1520, 7.2), (1583, 14.5), (1582, 12.5), (1530, 4), (1529, 0.5)])
    # Cilindro de gases, con el regulador en la punta.
    gas = en((0, 0, v(161)))
    giro([(800, 7), (902, 7)], GASTADO, gas, 12)
    giro([(900, 11.5), (903, 13), (1026, 13), (1040, 21), (1125, 21), (1128, 19), (1129, 12), (1139, 12), (1140, 10), (1174, 10), (1175, 13.5), (1178, 14.5),
          (1219, 14.5), (1222, 13), (1223, 8), (1236, 8), (1237, 5), (1249, 5)], ACERO, gas)
    giro([(1140, 13.5), (1155, 13.5)], GASTADO, gas, 6)
    m.placa([(1086, 124), (1126, 124), (1126, 156), (1086, 156)], -0.014, 0.014, ACERO)
    # Alza y punto de mira.
    m.placa([(733, 97), (742, 88), (798, 86), (800, 97)], -0.017, 0.017, ACERO, 0.0015)
    m.placa([(738, 87), (798, 82), (798, 86), (738, 91)], -0.011, 0.011, GASTADO, 0.0008)
    for s in (-1, 1):
        m.caja((s * 0.006, u(727), v(82)), (0.007, 0.004, 0.012), ACERO, bisel=0.001)
    m.caja((0, u(731), v(88)), (0.022, 0.012, 0.007), ACERO, bisel=0.001)
    m.placa([(1336, 104), (1339, 92), (1354, 92), (1357, 104)], -0.006, 0.006, ACERO, 0.001)
    m.placa([(1341, 93), (1343, 79), (1350, 79), (1353, 93)], -0.0022, 0.0022, ACERO, 0.0006)

    # Asa trasera: un aro en el plano del arma, con un quiebro en medio para los dedos.
    asa = curva(de_lado(0, (322, 121), (298, 109), (270, 113), (253, 134), (254, 160), (249, 186), (262, 210), (288, 217), (308, 204), (322, 188)), 5)
    m.tubo(asa, 0.0068, ACERO, 10, aplastar=1.25)
    m.placa([(300, 112), (326, 106), (336, 122), (330, 134), (300, 134)], -0.013, 0.013, ACERO)
    m.placa([(300, 178), (332, 178), (332, 202), (300, 202)], -0.013, 0.013, ACERO)
    # Empuñadura, guardamonte y gatillo.
    m.placa([(330, 203), (490, 203), (490, 211), (330, 212)], -0.021, 0.021, LATON, 0.0015)
    m.tubo(curva(de_lado(0, (412, 207), (410, 226), (402, 246), (393, 266), (391, 284), (393, 293)), 4),
           [0.018] * 2 + [0.0155] * 4 + [0.0135] * 4 + [0.0125] * 3 + [0.0135] * 5 + [0.013, 0.012, 0.007], LATON, 12, aplastar=0.85)
    m.tubo(curva(de_lado(0, (422, 224), (428, 238), (444, 247), (461, 243), (472, 228), (476, 209)), 4), 0.0032, LATON, 8, aplastar=2.2)
    m.tubo(curva(de_lado(0, (446, 210), (449, 221), (445, 233)), 4), 0.003, ACERO, 8, aplastar=1.6)
    # Orejeta donde engancha el husillo de elevación.
    for s in (-1, 1):
        m.placa([(556, 205), (590, 205), (584, 226), (562, 226)], s * 0.012, s * 0.019, ACERO, 0.0015)
    m.torno([(-0.026, 0.008), (0.026, 0.008)], ACERO, en((0, u(573), v(217)), 90), 12)
    m.acabar((0, 0, ALTO_MUNON))


def horquilla():
    m = Malla("horquilla")
    # Los dos brazos, en U, que abrazan los muñones.
    for s in (-1, 1):
        m.torno([(0.0, 0.026), (0.013, 0.026), (0.015, 0.024)], VERDE, en((s * 0.036, 0, 0), -90 * s), 20)
        m.torno([(0.0, 0.011), (0.006, 0.011), (0.008, 0.008)], ACERO, en((s * 0.05, 0, 0), -90 * s), 6)
    secciones = []
    camino = curva([(-0.0435, 0, -0.012), (-0.0435, 0, -0.05), (-0.038, 0, -0.088), (-0.018, 0, -0.11), (0.018, 0, -0.11), (0.038, 0, -0.088), (0.0435, 0, -0.05), (0.0435, 0, -0.012)], 5)
    for i, p in enumerate(camino):
        eje = (camino[min(i + 1, len(camino) - 1)] - camino[max(i - 1, 0)]).normalized()
        fuera = Vector((0, 1, 0)).cross(eje)
        secciones.append([p + Vector((0, 1, 0)) * a + fuera * b for a, b in ((-0.021, -0.0055), (-0.018, -0.0075), (0.018, -0.0075), (0.021, -0.0055), (0.021, 0.0055), (0.018, 0.0075), (-0.018, 0.0075), (-0.021, 0.0055))])
    m.anillos(secciones, VERDE)
    # Columna que gira dentro del trípode y brazo hacia atrás con el husillo.
    m.torno([(-0.2, 0.021), (-0.19, 0.0235), (-0.125, 0.0235), (-0.115, 0.027), (-0.105, 0.027), (-0.098, 0.022)], VERDE, en((0, 0, 0), 0, 90), 24)
    m.placa([(778, 252), (740, 254), (640, 268), (556, 312), (548, 330), (560, 342), (640, 330), (778, 326)], -0.009, 0.009, VERDE, 0.003)
    for s in (-1, 1):
        m.placa([(760, 256), (742, 256), (642, 270), (642, 276), (742, 264), (760, 264)], s * 0.007, s * 0.019, VERDE, 0.002)
        m.torno([(0.0, 0.017), (0.006, 0.017), (0.008, 0.015), (0.008, 0.009), (0.001, 0.009)], ACERO, en((s * 0.012, u(716), v(296)), -90 * s), 16)
    # Husillo: dos roscas que entran una en otra.
    m.torno([(0.0, 0.009), (0.05, 0.009)], ACERO, en((0, u(573), v(225)), 0, -90), 12)
    rosca = []
    for k in range(14):
        rosca += [(0.045 + k * 0.005, 0.0085), (0.0475 + k * 0.005, 0.0065)]
    m.torno(rosca, GASTADO, en((0, u(573), v(225)), 0, -90), 12)
    m.torno([(0.0, 0.019), (0.003, 0.021), (0.02, 0.021), (0.023, 0.017), (0.05, 0.017), (0.054, 0.013)], VERDE, en((0, u(573), v(318)), 0, -90), 18)
    # Volante de elevación, de latón, con dos bolas.
    m.torno([(0.0, 0.013), (0.034, 0.013), (0.036, 0.018), (0.048, 0.018), (0.05, 0.015), (0.05, 0.008), (0.03, 0.007)], LATON, en((0.012, u(573), v(346)), -90), 18)
    centro = Vector((0.054, u(573), v(346)))
    for d in (Vector((0, -0.8, -0.35)), Vector((0, 0.45, -0.85))):
        d.normalize()
        m.tubo([centro, centro + d * 0.03, centro + d * 0.045], [0.0055, 0.004, 0.0045], ACERO, 8)
        bola(m, centro + d * 0.052, 0.0095, LATON)
    # Palanca de freno del giro, en el costado.
    m.tubo(curva([(0.016, u(716), v(296)), (0.03, u(690), v(292)), (0.034, u(640), v(286)), (0.036, u(560), v(280)), (0.036, u(530), v(281))], 4),
           [0.011] * 5 + [0.0085] * 11 + [0.007], VERDE, 10, aplastar=0.6)
    m.acabar((0, 0, ALTO_MUNON))


def bola(m, centro, r, color):
    m.torno([(-r * math.cos(math.pi * k / 8), max(0.0008, r * math.sin(math.pi * k / 8))) for k in range(9)], color, Matrix.Translation(centro), 12)


def tripode():
    m = Malla("tripode")
    a = ALTO_MUNON
    # Cabeza: tubo donde gira la columna, con su cuerpo hacia atrás.
    m.torno([(0.0, 0.026), (0.004, 0.03), (0.026, 0.03), (0.03, 0.028), (0.13, 0.028), (0.133, 0.032), (0.152, 0.032), (0.156, 0.028)], VERDE, en((0, 0, a - 0.348), 0, 90), 24)
    m.torno([(0.0, 0.017), (0.012, 0.017), (0.014, 0.014)], ACERO, en((0, 0, a - 0.348), 0, -90), 16)
    cuerpo = [(-0.005, -0.205), (-0.06, -0.21), (-0.125, -0.262), (-0.135, -0.295), (-0.12, -0.325), (-0.06, -0.335), (-0.005, -0.335)]
    m.anillos([[Vector((x, y, a + z)) for y, z in cuerpo] for x in (-0.013, 0.013)], VERDE, bisel=0.004)
    for s in (-1, 1):
        nervio = [(-0.01, -0.214), (-0.058, -0.219), (-0.115, -0.265), (-0.105, -0.272), (-0.055, -0.231), (-0.01, -0.226)]
        m.anillos([[Vector((x, y, a + z)) for y, z in nervio] for x in (s * 0.011, s * 0.021)], VERDE, bisel=0.002)
        m.torno([(0.0, 0.012), (0.013, 0.012), (0.015, 0.01), (0.015, 0.005), (0.004, 0.005)], ACERO, en((s * 0.01, -0.035, a - 0.305), -90 * s), 14)
    # Patas: casquillo articulado, tubo con dos zunchos y zapata con uña.
    patas = [((0.0, -0.105, a - 0.29), (0.0, -0.74, 0.03)), ((0.038, 0.012, a - 0.325), (0.42, 0.43, 0.03)), ((-0.038, 0.012, a - 0.325), (-0.42, 0.43, 0.03))]
    for n, (desde, hasta) in enumerate(patas):
        desde, hasta = Vector(desde), Vector(hasta)
        eje = (hasta - desde).normalized()
        largo = (hasta - desde).length
        plano = Vector((eje.x, eje.y, 0)).normalized()
        base = Matrix.Translation(desde) @ eje.to_track_quat("Y", "Z").to_matrix().to_4x4()
        lado = Vector((0, 0, 1)).cross(plano)
        # Charnela: orejetas a los lados y pasador.
        orilla = Matrix.Translation(desde) @ Matrix((lado, plano, (0, 0, 1))).transposed().to_4x4()
        m.torno([(-0.034, 0.013), (-0.032, 0.015), (0.032, 0.015), (0.034, 0.013)], ACERO, orilla @ Matrix.Rotation(math.radians(-90), 4, "Z"), 14)
        if n:
            m.caja((desde + Vector((0, 0, 0)) - plano * 0.018), (0.034, 0.045, 0.036), VERDE, Matrix((lado, plano, (0, 0, 1))).transposed(), 0.004)
        r = 0.0195 if n == 0 else 0.0175
        m.torno([(-0.014, 0.016), (-0.008, r + 0.004), (0.095, r + 0.005), (0.1, r + 0.008), (0.112, r + 0.008), (0.116, r)], VERDE, base, 18)
        tramos = [0.11 + (largo - 0.17) * k / 14 for k in range(15)]
        m.torno([(d, r) for d in tramos], PARDO, base, 16)
        m.torno([(largo - 0.115, r), (largo - 0.112, r + 0.005), (largo - 0.1, r + 0.005), (largo - 0.095, r + 0.003), (largo - 0.02, r + 0.004), (largo, r - 0.004)], VERDE, base, 18)
        # Zapata: placa apoyada en el suelo, con la uña vuelta hacia arriba y una púa debajo.
        suelo = Matrix.Translation((hasta.x, hasta.y, 0)) @ Matrix((lado, plano, (0, 0, 1))).transposed().to_4x4()
        planta = [(-0.032, -0.05), (0.032, -0.05), (0.043, -0.02), (0.045, 0.045), (0.036, 0.062), (-0.036, 0.062), (-0.045, 0.045), (-0.043, -0.02)]
        m.anillos([[suelo @ Vector((x, y, z)) for x, y in planta] for z in (0.004, 0.014)], VERDE, bisel=0.003)
        una = [(-0.036, 0.0), (0.036, 0.0), (0.03, 0.045), (0.016, 0.062), (-0.016, 0.062), (-0.03, 0.045)]
        m.anillos([[suelo @ Vector((x, 0.052 + z * 0.35 + g, 0.008 + z)) for x, z in una] for g in (0.0, 0.007)], VERDE, bisel=0.002)
        for s in (-1, 1):
            nervio = [(-0.03, 0.01), (0.055, 0.01), (0.066, 0.045), (0.01, 0.036)]
            m.anillos([[suelo @ Vector((s * x, y, z)) for y, z in nervio] for x in (0.018, 0.024)], VERDE, bisel=0.0015)
        m.tubo([suelo @ Vector((0, 0.01, 0.006)), suelo @ Vector((0, 0.01, -0.045))], [0.011, 0.003], ACERO, 8)
        if n == 0:
            # Tetón del asiento y presillas de la pata trasera.
            m.torno([(0.0, 0.011), (0.04, 0.011), (0.041, 0.006), (0.052, 0.006), (0.053, 0.012), (0.06, 0.012)], ACERO, en(hasta + Vector((0, 0.03, 0.025)), 0, 90), 12)
            for t in (0.52, 0.66):
                m.caja(base @ Vector((0, largo * t, -r - 0.002)), (0.024, 0.026, 0.008), LATON, base.to_3x3(), 0.0015)
    # Palanca de apriete, hacia delante, y la cadenilla de su pasador.
    m.torno([(0.0, 0.012), (0.024, 0.012), (0.026, 0.009)], ACERO, en((0.0, 0.026, a - 0.255)), 12)
    m.tubo(curva([(0.0, 0.045, a - 0.255), (0.018, 0.058, a - 0.257), (0.05, 0.072, a - 0.285), (0.085, 0.09, a - 0.325), (0.092, 0.094, a - 0.333)], 4),
           [0.0085] * 13 + [0.0092] * 3 + [0.006], ACERO, 10)
    for k in range(11):
        centro = Vector((0.03 + 0.002 * math.sin(k * 0.9), 0.034, a - 0.275 - k * 0.0112))
        lado = Vector((1, 0, 0)) if k % 2 else Vector((0, 1, 0))
        m.tubo([centro + lado * 0.0042 * math.cos(t) + Vector((0, 0, 0.0078 * math.sin(t))) for t in (math.tau * i / 8 for i in range(8))], 0.0013, ACERO, 5, True)
    m.acabar((0, 0, 0), tierra=True)


def peine():
    """Vacío: los cartuchos van aparte, para poder gastarlos de uno en uno."""
    m = Malla("peine")
    largo = 24 * 0.0165
    m.caja((0, 0, -0.0085), (largo, 0.034, 0.0012), PARDO, bisel=0)
    for y in (-0.0155, 0.0155):
        m.caja((0, y, -0.0072), (largo, 0.0018, 0.004), PARDO, bisel=0)
    for k in range(24):
        for s in (-1, 1):
            m.caja(((k - 11.5) * 0.0165 + s * 0.0068, 0.004, -0.0055), (0.0011, 0.007, 0.006), GASTADO, bisel=0)
    m.acabar((0.8, 0, 0.5))


def cartucho():
    m = Malla("cartucho")
    m.torno([(-0.0375, 0.0072), (-0.0372, 0.008), (-0.036, 0.008), (-0.0357, 0.0068), (-0.012, 0.006), (0.001, 0.0057), (0.007, 0.0045), (0.0135, 0.0044)], LATON, lados=10)
    m.torno([(0.0133, 0.0041), (0.024, 0.0038), (0.032, 0.0024), (0.0375, 0.0008)], COBRE, lados=10)
    m.acabar((0.8, 0, 0.6))


def exportar():
    SALIDA.mkdir(parents=True, exist_ok=True)
    for objeto in [o for o in bpy.data.objects if o.type == "MESH"]:
        sitio = objeto.location.copy()
        objeto.location = (0, 0, 0)
        bpy.ops.object.select_all(action="DESELECT")
        objeto.select_set(True)
        bpy.ops.wm.obj_export(
            filepath=str(SALIDA / f"{objeto.name}.obj"), export_selected_objects=True, apply_modifiers=True, export_colors=True,
            export_materials=False, export_uv=False, export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y")
        objeto.location = sitio


def fotografiar(carpeta):
    escena = bpy.context.scene
    material = bpy.data.materials.new("vista")
    material.use_nodes = True
    nodos = material.node_tree
    color = nodos.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Color"
    fondo = nodos.nodes["Principled BSDF"]
    nodos.links.new(color.outputs[0], fondo.inputs["Base Color"])
    fondo.inputs["Roughness"].default_value = 0.45
    fondo.inputs["Metallic"].default_value = 0.35
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(material)
    mundo = bpy.data.worlds.new("m")
    mundo.use_nodes = True
    mundo.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.87, 0.9, 1)
    escena.world = mundo
    luz = bpy.data.objects.new("luz", bpy.data.lights.new("luz", "SUN"))
    luz.data.energy = 3.5
    luz.rotation_euler = (0.6, 0.5, 0.3)
    escena.collection.objects.link(luz)
    camara = bpy.data.objects.new("camara", bpy.data.cameras.new("camara"))
    escena.collection.objects.link(camara)
    escena.camera = camara
    escena.render.engine = "BLENDER_EEVEE"
    escena.view_settings.view_transform = "Standard"
    escena.render.resolution_x, escena.render.resolution_y = 1600, 1000
    for nombre, donde, mira, lente in (
            ("lado", (5, 0.13, 0.62), (0, 0.13, 0.52), 110), ("delante", (1.55, 1.35, 1.1), (0, 0.1, 0.55), 42),
            ("detras", (0.75, -1.15, 1.35), (0, 0.0, 0.7), 40), ("cerca", (0.55, 0.25, 0.95), (0, -0.05, 0.75), 38), ("izquierda", (-0.75, -0.55, 1.05), (0, -0.05, 0.72), 40)):
        camara.location = donde
        camara.data.lens = lente
        camara.rotation_euler = (Vector(mira) - Vector(donde)).to_track_quat("-Z", "Y").to_euler()
        escena.render.filepath = str(Path(carpeta) / f"hk_{nombre}.png")
        bpy.ops.render.render(write_still=True)


def main():
    pedido = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "exportar" in pedido:
        bpy.ops.wm.open_mainfile(filepath=str(BLEND))
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        arma()
        horquilla()
        tripode()
        peine()
        cartucho()
        bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    exportar()
    for p in pedido:
        if p.startswith("foto="):
            fotografiar(p[5:])


main()
