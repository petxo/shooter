"""Genera los sonidos provisionales del juego en godot/sonidos/. Solo necesita Python.

Uso: python herramientas/generar_sonidos.py

Para usar una grabación real basta con sustituir el .wav correspondiente por otro del mismo nombre.
"""
import random
import wave
from array import array
from math import exp, pi, sin, tanh
from pathlib import Path

FRECUENCIA = 44100
DESTINO = Path(__file__).resolve().parent.parent / "godot" / "sonidos"
azar = random.Random(1918)


def crear(segundos, funcion):
    """Lista de muestras a partir de una función del tiempo en segundos."""
    return [funcion(i / FRECUENCIA) for i in range(int(segundos * FRECUENCIA))]


def ruido(segundos, grave, agudo):
    """Ruido entre dos frecuencias, con pico 1. Se filtra dando dos vueltas al mismo ruido y se
    conserva la segunda: así el final empalma con el principio y se puede repetir en bucle."""
    blanco = [azar.uniform(-1, 1) for _ in range(int(segundos * FRECUENCIA))]
    a = 1 - exp(-2 * pi * agudo / FRECUENCIA)
    g = 1 - exp(-2 * pi * grave / FRECUENCIA)
    b1 = b2 = g1 = g2 = 0.0
    for vuelta in range(2):
        salida = []
        for x in blanco:
            b1 += a * (x - b1)
            b2 += a * (b1 - b2)
            g1 += g * (b2 - g1)
            alto = b2 - g1
            g2 += g * (alto - g2)
            salida.append(alto - g2)
    pico = max(map(abs, salida))
    return [x / pico for x in salida]


def barrido(segundos, inicio, fin, rapidez):
    """Tono que baja de una frecuencia a otra: el golpe grave de disparos y explosiones."""
    fase = 0.0
    salida = []
    for i in range(int(segundos * FRECUENCIA)):
        fase += 2 * pi * (fin + (inicio - fin) * exp(-i / FRECUENCIA * rapidez)) / FRECUENCIA
        salida.append(sin(fase))
    return salida


def mezclar(*capas):
    """Suma capas (muestras, volumen, rapidez con que se apagan)."""
    total = [0.0] * len(capas[0][0])
    for muestras, volumen, caida in capas:
        for i, x in enumerate(muestras):
            total[i] += x * volumen * exp(-i / FRECUENCIA * caida)
    return total


def ecos(muestras, retardos):
    salida = list(muestras)
    for segundos, fuerza in retardos:
        n = int(segundos * FRECUENCIA)
        for i in range(n, len(salida)):
            salida[i] += muestras[i - n] * fuerza
    return salida


def guardar(nombre, muestras, pico=0.9, fundido=True):
    n = min(len(muestras) // 4, 2000) if fundido else 0
    for i in range(n):
        muestras[-1 - i] *= i / n
    muestras = [tanh(x * 1.4) for x in muestras]
    escala = pico * 32767 / max(map(abs, muestras))
    datos = array("h", (int(x * escala) for x in muestras))
    with wave.open(str(DESTINO / f"{nombre}.wav"), "wb") as archivo:
        archivo.setnchannels(1)
        archivo.setsampwidth(2)
        archivo.setframerate(FRECUENCIA)
        archivo.writeframes(datos.tobytes())
    print(f"{nombre}.wav  {len(muestras) / FRECUENCIA:.2f} s")


def disparo(s, cuerpo, cola):
    return ecos(mezclar(
        (ruido(s, 1500, 12000), 1.3, 90),  # Chasquido.
        (barrido(s, 190, 48, 28), 1.2, cuerpo),  # Golpe grave.
        (ruido(s, 200, 2500), 1.0, 22),
        (ruido(s, 80, 700), 0.4, cola),  # Resonancia al aire libre.
    ), [(0.11, 0.16), (0.23, 0.10), (0.41, 0.06)])


def explosion(s, agudo, cola):
    salida = mezclar(
        (barrido(s, 95, 26, 7), 1.5, 4.5),
        (ruido(s, 25, agudo), 1.0, cola),
        (ruido(s, 20, agudo / 4), 0.8, cola * 0.7),
    )
    for i in range(int(0.008 * FRECUENCIA)):
        salida[i] *= i / (0.008 * FRECUENCIA)
    return salida


def main():
    DESTINO.mkdir(exist_ok=True)
    guardar("disparo_fusil", disparo(1.4, 11, 3.5))
    guardar("disparo_ametralladora", disparo(0.55, 20, 9), 0.75)
    guardar("explosion_cercana", explosion(3.5, 1400, 1.7), 0.95)
    guardar("explosion_lejana", explosion(4.5, 160, 1.1), 0.8)

    guardar("impacto_tierra", mezclar((ruido(0.35, 120, 1400), 1, 24), (barrido(0.35, 140, 60, 40), 1, 24)), 0.7)
    guardar("impacto_cuerpo", mezclar((ruido(0.25, 60, 500), 1, 26), (barrido(0.25, 120, 55, 30), 1, 26)), 0.8)
    guardar("impacto_metal", mezclar((ruido(0.7, 1500, 9000), 1, 60), *(
        (crear(0.7, lambda t, f=f: sin(2 * pi * f * t)), 0.3, caida)
        for f, caida in [(1180, 9), (2140, 13), (3370, 18), (5210, 26)])), 0.7)

    aire = ruido(0.28, 1200, 6000)
    guardar("silbido_bala", [
        (x + 0.25 * sin(2 * pi * (2600 * t - 2100 * t * t))) * exp(-((t - 0.07) / 0.045) ** 2)
        for t, x in ((i / FRECUENCIA, x) for i, x in enumerate(aire))], 0.5)

    for nombre, tono in [("cerrojo_abrir", 1900), ("cerrojo_cerrar", 1250)]:
        toque = mezclar((ruido(0.16, 700, 7000), 1, 95), (crear(0.16, lambda t: sin(2 * pi * tono * t)), 0.4, 95))
        guardar(nombre, ecos(toque, [(0.055, 0.7)]), 0.45)

    # Bucle de fondo: viento y frente lejano, sumado en círculo para que no se note el empalme.
    s = 16
    fondo = ruido(s, 60, 300)
    n = len(fondo)
    for i in range(n):
        t = i / FRECUENCIA
        fondo[i] *= 0.5 * (0.65 + 0.2 * sin(2 * pi * t / 8) + 0.15 * sin(2 * pi * t * 3 / s + 1))
    trueno = explosion(4.0, 110, 1.3)
    for _ in range(9):
        inicio, volumen = azar.randrange(n), azar.uniform(0.12, 0.4)
        for i, x in enumerate(trueno):
            fondo[(inicio + i) % n] += x * volumen
    guardar("ambiente_frente", fondo, 0.6, fundido=False)

    # Los nuevos van al final para no cambiar el azar de los anteriores.
    # Silbato de oficial: dos tonos próximos que baten, con el gorjeo de la bolita.
    s = 1.7
    soplo = ruido(s, 1800, 7000)
    silbato = []
    fase = 0.0
    for i in range(int(s * FRECUENCIA)):
        t = i / FRECUENCIA
        fuerza = min(1, t / 0.04) * min(1, (s - t) / 0.12) * (0.72 + 0.28 * sin(2 * pi * 31 * t))
        fase += 2 * pi * (2350 + 45 * sin(2 * pi * 31 * t) - 120 * exp(-t * 18)) / FRECUENCIA
        silbato.append(fuerza * (sin(fase) + 0.55 * sin(fase * 1.115) + 0.15 * sin(fase * 2) + 0.18 * soplo[i]))
    guardar("silbato", silbato, 0.6)

    # Proyectil que cae: el tono baja y crece hasta el impacto.
    s = 1.3
    aire = ruido(s, 500, 3000)
    caida = []
    fase = 0.0
    for i in range(int(s * FRECUENCIA)):
        t = i / FRECUENCIA
        fase += 2 * pi * (1500 - 850 * (t / s) ** 1.4 + 12 * sin(2 * pi * 9 * t)) / FRECUENCIA
        caida.append((0.15 + 0.85 * (t / s) ** 2) * (0.5 * sin(fase) + 0.6 * aire[i]))
    guardar("caida_proyectil", caida, 0.6)

    # Bala en un charco: golpe seco, burbuja cuyo tono sube y gotas que caen después.
    s = 0.7
    agua = mezclar((ruido(s, 500, 4500), 1.0, 20), (barrido(s, 260, 820, 14), 0.7, 16), (ruido(s, 90, 500), 0.8, 26))
    for _ in range(12):
        inicio, tono = int(azar.uniform(0.15, 0.55) * FRECUENCIA), azar.uniform(900, 2200)
        for i in range(int(0.035 * FRECUENCIA)):
            agua[inicio + i] += 0.12 * sin(2 * pi * tono * (1 + i / FRECUENCIA * 9) * i / FRECUENCIA) * exp(-i / FRECUENCIA * 110)
    guardar("impacto_agua", agua, 0.7)

    # Teléfono de campaña: carraca de la manivela y los dos timbres que hace sonar.
    s = 1.9
    telefono = [0.0] * int(s * FRECUENCIA)
    diente = ruido(0.02, 900, 6000)
    for golpe in range(int(1.3 * 24)):
        inicio = int(golpe / 24 * FRECUENCIA)
        for i, x in enumerate(diente):
            telefono[inicio + i] += 0.3 * x * exp(-i / FRECUENCIA * 200)
        tono = 1850 if golpe % 2 else 2140
        for i in range(min(int(0.5 * FRECUENCIA), len(telefono) - inicio)):
            t = i / FRECUENCIA
            telefono[inicio + i] += 0.3 * exp(-t * 11) * (sin(2 * pi * tono * t) + 0.4 * sin(2 * pi * tono * 2.76 * t) * exp(-t * 20))
    guardar("telefono", telefono, 0.5)

    # Venda: un desgarro de tela y dos vueltas al apretarla.
    s = 1.0
    tela = ruido(s, 900, 7000)
    venda = []
    for i in range(int(s * FRECUENCIA)):
        t = i / FRECUENCIA
        desgarro = (0.6 + 0.4 * sin(2 * pi * 70 * t)) * max(0.0, 1 - abs(t - 0.14) / 0.14)
        vueltas = sum(0.35 * exp(-((t - centro) / 0.07) ** 2) for centro in (0.5, 0.8))
        venda.append(tela[i] * (desgarro + vueltas))
    guardar("venda", venda, 0.45)


if __name__ == "__main__":
    main()
