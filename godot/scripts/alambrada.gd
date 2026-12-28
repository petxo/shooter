@tool
class_name Alambrada
extends Obstaculo
## Alambrada: corta el paso pero no tapa ni la vista ni las balas.

const CAPA_LIMITES := 16
const RADIO := 0.38


func _enter_tree() -> void:
	super()
	collision_layer = CAPA_LIMITES
	con_coberturas = false


func _construir(destino: Node3D, azar: RandomNumberGenerator) -> void:
	var estacas: Array[Transform3D] = []
	var colores := PackedColorArray()
	var cantidad := maxi(2, roundi(tamano.x / 1.8) + 1)
	for i in cantidad:
		var x := i * tamano.x / (cantidad - 1) - tamano.x * 0.5
		for giro: float in [0.5, -0.5]:
			estacas.append(Formas.colocar(Vector3(x, 0.45, 0.0), Vector3(giro + azar.randf_range(-0.1, 0.1), 0.0, 0.0), Vector3(0.07, 1.25, 0.07)))
			colores.append(Formas.variar(Color(0.3, 0.23, 0.16), azar))
	destino.add_child(Formas.lote(Formas.bloque(), estacas, colores, Formas.Relieve.MADERA))

	var linea := PackedVector3Array()
	var vueltas := tamano.x / 0.32
	for i in int(vueltas * 14.0) + 1:
		var fase := i / 14.0 * TAU
		var radio := RADIO * (1.0 + 0.12 * sin(fase * 0.37 + semilla))
		linea.append(Vector3(i / 14.0 / vueltas * tamano.x - tamano.x * 0.5 + 0.1 * sin(fase * 0.61), 0.5 + sin(fase) * radio, cos(fase) * radio))
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = linea
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP, datos)
	var alambre := StandardMaterial3D.new()
	alambre.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	alambre.albedo_color = Color(0.13, 0.11, 0.09)
	malla.surface_set_material(0, alambre)
	var instancia := MeshInstance3D.new()
	instancia.mesh = malla
	destino.add_child(instancia)
