"""Exporta los .blend de modelado/ al juego, a godot/modelos/granja/: un OBJ por objeto y un JSON con
las cajas de los objetos colision_*. Los arbol_* van a godot/modelos/arboles/, sin cajas. Las manos
(modelado/manos/) las exporta modelar_manos.py.

    blender --background --python herramientas/blender/exportar.py -- pared_lisa tejado

Sin nombres, los exporta todos. Lánzalo tras retocar un modelo en Blender. No cambia los .blend.
"""
import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix

RAIZ = Path(__file__).resolve().parents[2]
MODELOS = RAIZ / "godot" / "modelos"
# De los ejes de Blender (Z arriba) a los de Godot (Y arriba).
EJES = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))


def redondear(valores):
    return [round(v, 4) for v in valores]


def caja(objeto):
    sitio, giro, _ = objeto.matrix_world.decompose()
    x, y, z = objeto.dimensions
    q = (EJES @ giro.to_matrix() @ EJES.transposed()).to_quaternion()
    return {"centro": redondear(EJES @ sitio), "tamano": redondear((x, z, y)), "giro": redondear((q.x, q.y, q.z, q.w))}


def trozos_del_reves(objeto):
    """Trozos cerrados con las caras hacia dentro: en el juego se verían huecos."""
    bm = bmesh.new()
    bm.from_mesh(objeto.data)
    pendientes, malos = set(bm.faces), 0
    while pendientes:
        cola, volumen, cerrado = [pendientes.pop()], 0.0, True
        centro = cola[0].verts[0].co.copy()
        while cola:
            cara = cola.pop()
            v = [x.co - centro for x in cara.verts]
            volumen += sum(v[0].dot(v[i].cross(v[i + 1])) for i in range(1, len(v) - 1))
            for arista in cara.edges:
                cerrado = cerrado and len(arista.link_faces) == 2
                for vecina in arista.link_faces:
                    if vecina in pendientes:
                        pendientes.remove(vecina)
                        cola.append(vecina)
        malos += cerrado and volumen < 0.0
    bm.free()
    return malos


def main():
    pedidas = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for nombre in pedidas or sorted(f.stem for f in (RAIZ / "modelado").glob("*.blend")):
        bpy.ops.wm.open_mainfile(filepath=str(RAIZ / "modelado" / f"{nombre}.blend"))
        arbol = nombre.startswith("arbol_")
        salida = MODELOS / ("arboles" if arbol else "granja")
        salida.mkdir(parents=True, exist_ok=True)
        mallas = [o for o in bpy.data.objects if o.type == "MESH"]
        cajas = [caja(o) for o in mallas if o.name.startswith("colision")]
        if not arbol:
            (salida / f"{nombre}.json").write_text(json.dumps({"cajas": cajas}, indent="\t") + "\n", encoding="utf-8", newline="\n")
        for objeto in mallas:
            if objeto.name.startswith("colision"):
                continue
            malos = trozos_del_reves(objeto)
            if malos:
                print(f"AVISO: {nombre}/{objeto.name} tiene {malos} trozos con las caras del revés (en Blender: Mesh > Normals > Flip)")
            bpy.ops.object.select_all(action="DESELECT")
            objeto.select_set(True)
            bpy.ops.wm.obj_export(
                filepath=str(salida / f"{nombre}_{objeto.name}.obj"), export_selected_objects=True, apply_modifiers=True, export_colors=True,
                export_materials=False, export_uv=False, export_triangulated_mesh=True, forward_axis="NEGATIVE_Z", up_axis="Y")
        print("Exportada", nombre, len(cajas), "cajas")


main()
