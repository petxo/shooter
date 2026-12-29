"""Exporta los .blend de modelado/ al juego, a godot/modelos/granja/: un OBJ por objeto y un JSON con
las cajas de los objetos colision_*.

    blender --background --python herramientas/blender/exportar.py -- pared_lisa tejado

Sin nombres, los exporta todos. Lánzalo tras retocar un modelo en Blender. No cambia los .blend.
"""
import json
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

RAIZ = Path(__file__).resolve().parents[2]
SALIDA = RAIZ / "godot" / "modelos" / "granja"
# De los ejes de Blender (Z arriba) a los de Godot (Y arriba).
EJES = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))


def redondear(valores):
    return [round(v, 4) for v in valores]


def caja(objeto):
    sitio, giro, _ = objeto.matrix_world.decompose()
    x, y, z = objeto.dimensions
    q = (EJES @ giro.to_matrix() @ EJES.transposed()).to_quaternion()
    return {"centro": redondear(EJES @ sitio), "tamano": redondear((x, z, y)), "giro": redondear((q.x, q.y, q.z, q.w))}


def main():
    SALIDA.mkdir(parents=True, exist_ok=True)
    pedidas = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for nombre in pedidas or sorted(f.stem for f in (RAIZ / "modelado").glob("*.blend")):
        bpy.ops.wm.open_mainfile(filepath=str(RAIZ / "modelado" / f"{nombre}.blend"))
        mallas = [o for o in bpy.data.objects if o.type == "MESH"]
        cajas = [caja(o) for o in mallas if o.name.startswith("colision")]
        (SALIDA / f"{nombre}.json").write_text(json.dumps({"cajas": cajas}, indent="\t") + "\n", encoding="utf-8", newline="\n")
        for objeto in mallas:
            if objeto.name.startswith("colision"):
                continue
            bpy.ops.object.select_all(action="DESELECT")
            objeto.select_set(True)
            bpy.ops.wm.obj_export(
                filepath=str(SALIDA / f"{nombre}_{objeto.name}.obj"), export_selected_objects=True, apply_modifiers=True, export_colors=True,
                export_materials=False, export_uv=False, export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y")
        print("Exportada", nombre, len(cajas), "cajas")


main()
