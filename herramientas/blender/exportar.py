"""Exporta un .blend de modelado/ al juego: un OBJ por objeto, en godot/modelos/granja/.

    blender --background modelado/pared_ventana.blend --python herramientas/blender/exportar.py

Lánzalo tras retocar el modelo en Blender. No cambia el .blend.
"""
from pathlib import Path

import bpy

SALIDA = Path(__file__).resolve().parents[2] / "godot" / "modelos" / "granja"
SALIDA.mkdir(parents=True, exist_ok=True)
pieza = Path(bpy.data.filepath).stem
for objeto in [o for o in bpy.data.objects if o.type == "MESH"]:
    bpy.ops.object.select_all(action="DESELECT")
    objeto.select_set(True)
    ruta = SALIDA / f"{pieza}_{objeto.name}.obj"
    bpy.ops.wm.obj_export(
        filepath=str(ruta), export_selected_objects=True, apply_modifiers=True, export_colors=True,
        export_materials=False, export_uv=False, export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y")
    print("Exportado", ruta.name)
