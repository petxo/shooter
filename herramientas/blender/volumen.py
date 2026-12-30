"""Formas orgánicas para las manos y los árboles: conos redondeados que se funden entre sí en una rejilla
de distancias, de la que se saca una malla lisa y cerrada. Los puntos son matrices de numpy de N×3."""
import numpy as np
import openvdb


def cono(p, a, b, ra, rb):
    """Distancia a un cono de puntas redondas, de «a» (radio ra) a «b» (radio rb)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ba = b - a
    l2 = ba @ ba
    rr = ra - rb
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = p - a
    y = pa @ ba
    z = y - l2
    x2 = ((pa * l2 - y[..., None] * ba) ** 2).sum(-1)
    y2, z2 = y * y * l2, z * z * l2
    k = np.sign(rr) * rr * rr * x2
    d = (np.sqrt(x2 * a2 * il2) + y * rr) * il2 - ra
    d = np.where(np.sign(z) * a2 * z2 > k, np.sqrt(x2 + z2) * il2 - rb, d)
    return np.where(np.sign(y) * a2 * y2 < k, np.sqrt(x2 + y2) * il2 - ra, d)


def fundir(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def restar(a, b, k):
    return -fundir(-a, b, k)


def suave(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def rejilla(minimo, maximo, paso):
    minimo = np.asarray(minimo, float)
    n = np.ceil((np.asarray(maximo) - minimo) / paso).astype(int) + 1
    ejes = [minimo[i] + np.arange(n[i]) * paso for i in range(3)]
    return np.stack(np.meshgrid(*ejes, indexing="ij"), -1)


def malla(distancias, minimo, paso, adaptar=0.0):
    """Vértices y caras (triángulos y cuadriláteros) de la superficie, orientados hacia fuera."""
    vdb = openvdb.FloatGrid(paso * 4)
    vdb.copyFromArray(np.clip(distancias, -paso * 4, paso * 4).astype(np.float32))
    puntos, triangulos, cuadros = vdb.convertToPolygons(isovalue=0.0, adaptivity=adaptar)
    puntos = puntos.astype(float) * paso + np.asarray(minimo, float)
    caras = [list(map(int, c)) for c in triangulos] + [list(map(int, c)) for c in cuadros]
    # Solo el trozo mayor: fuera migas sueltas y burbujas interiores.
    grupo = np.arange(len(puntos))
    aristas = vecinos(caras)
    while True:
        nuevo = grupo.copy()
        np.minimum.at(nuevo, aristas[:, 0], grupo[aristas[:, 1]])
        nuevo = nuevo[nuevo]
        if (nuevo == grupo).all():
            break
        grupo = nuevo
    dentro = grupo == np.bincount(grupo).argmax()
    orden = np.cumsum(dentro) - 1
    caras = [[int(orden[v]) for v in c] for c in caras if dentro[c[0]]]
    puntos = puntos[dentro]
    volumen = 0.0
    for c in caras:
        for i in range(1, len(c) - 1):
            volumen += puntos[c[0]] @ np.cross(puntos[c[i]], puntos[c[i + 1]])
    return puntos, [c[::-1] for c in caras] if volumen < 0 else caras


def vecinos(caras):
    aristas = np.array([(c[i], c[(i + 1) % len(c)]) for c in caras for i in range(len(c))])
    return np.concatenate([aristas, aristas[:, ::-1]])


def alisar(valores, aristas, veces, fuerza=0.5):
    """Reparte valores por vértice (posiciones, pesos) entre los vecinos."""
    cuenta = np.bincount(aristas[:, 0], minlength=len(valores)).astype(float)
    valores = valores.copy()
    for _ in range(veces):
        suma = np.zeros_like(valores)
        np.add.at(suma, aristas[:, 0], valores[aristas[:, 1]])
        media = suma / (cuenta if valores.ndim == 1 else cuenta[:, None])
        valores += (media - valores) * fuerza
    return valores


def normales(puntos, caras):
    n = np.zeros_like(puntos)
    for largo in (3, 4):
        c = np.array([x for x in caras if len(x) == largo])
        if len(c):
            v = np.cross(puntos[c[:, 1]] - puntos[c[:, 0]], puntos[c[:, 2]] - puntos[c[:, 0]])
            if largo == 4:
                v += np.cross(puntos[c[:, 2]] - puntos[c[:, 0]], puntos[c[:, 3]] - puntos[c[:, 0]])
            for i in range(largo):
                np.add.at(n, c[:, i], v)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
