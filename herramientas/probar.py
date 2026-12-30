"""Lanza a la vez las partes de la prueba automática y resume el resultado.

    python herramientas/probar.py              sin ventana
    python herramientas/probar.py --capturas   con ventana; guarda imágenes en godot/capturas/
    python herramientas/probar.py terreno      solo esas partes

Con --capturas prueba también el ratón, que necesita la ventana en primer plano.
"""
import glob
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot")
PARTES = ["basico", "companero", "soldados", "fusil", "ambiente", "terreno", "trinchera", "asalto", "granadas", "defensa", "flanqueo", "control", "bateria", "piezas", "granja", "contraataque", "botiquines", "hotchkiss"]
A_LA_VEZ = 4
PLAZO = 120
# Godot los da al cerrar mientras aún suena algo; no son fallos.
INOFENSIVOS = ("leaked at exit", "still in use at exit")


def buscar_godot() -> str:
    patron = r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot_v*_win64_console.exe"
    rutas = glob.glob(os.path.expandvars(patron))
    if not rutas:
        sys.exit("No se encuentra Godot. Instálalo con: winget install GodotEngine.GodotEngine")
    return rutas[-1]


def ejecutar(argumentos: list[str]) -> tuple[int, str]:
    try:
        r = subprocess.run([GODOT, "--path", RAIZ, *argumentos], capture_output=True, timeout=PLAZO)
        return r.returncode, (r.stdout + r.stderr).decode("utf-8", "replace")
    except subprocess.TimeoutExpired:
        return 1, f"FALLO  no terminó en {PLAZO} s"


def probar(parte: str) -> bool:
    modo = ["--fixed-fps", "60", "--disable-vsync"] if CAPTURAS else ["--headless", "--fixed-fps", "120"]
    extra = ["--capturas"] if CAPTURAS else []
    codigo, salida = ejecutar([*modo, "--script", "res://pruebas/prueba_tramo.gd", "--", f"--parte={parte}", *extra])
    lineas = salida.splitlines()
    malas = [l for l in lineas if l.startswith(("FALLO", "SCRIPT ERROR", "SHADER ERROR", "ERROR", "WARNING"))
             and not any(aviso in l for aviso in INOFENSIVOS)]
    bien = codigo == 0 and "RESULTADO: todo correcto" in salida and not malas
    print(f"{'  OK  ' if bien else 'FALLO '} {parte} ({sum('  OK  ' in l for l in lineas)} comprobaciones)", flush=True)
    for linea in dict.fromkeys(malas):
        print("        " + linea, flush=True)
    if not bien and not malas:
        print("        " + "\n        ".join(lineas[-15:]), flush=True)
    return bien


sys.stdout.reconfigure(encoding="utf-8")
GODOT = buscar_godot()
CAPTURAS = "--capturas" in sys.argv
pedidas = [a for a in sys.argv[1:] if not a.startswith("--")] or PARTES + (["raton"] if CAPTURAS else [])
_, importacion = ejecutar(["--headless", "--import"])
for linea in importacion.splitlines():
    if "ERROR" in linea or "WARNING" in linea:
        print(linea)
with ThreadPoolExecutor(A_LA_VEZ) as grupo:
    resultados = list(grupo.map(probar, [p for p in pedidas if p != "raton"]))
if "raton" in pedidas:
    resultados.append(probar("raton"))
sys.exit(0 if all(resultados) else 1)
