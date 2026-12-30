@tool
class_name Telefono
extends ObjetoUsable
## Teléfono de campaña de los supervivientes. Se pone como hijo de un Cajon, que hace de mesa.

signal usado

const MADERA := Color(0.33, 0.21, 0.12)
const NEGRO := Color(0.07, 0.07, 0.07)
const LATON := Color(0.5, 0.4, 0.2)

## Solo tiene línea cuando la misión lo pide.
var disponible := false


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	super()


func puede_usarse() -> bool:
	return disponible and super()


func accion() -> String:
	return "pedir ayuda por teléfono"


func _usar() -> void:
	disponible = false
	Sonidos.reproducir(get_parent(), Sonidos.TELEFONO, global_position, 2.0)
	usado.emit()


## Caja con la tapa abierta, dos timbres, manivela y el auricular cruzado encima.
func _construir() -> void:
	var cajas: Array[Transform3D] = [
		Formas.colocar(Vector3(0.0, 0.09, 0.0), Vector3.ZERO, Vector3(0.3, 0.18, 0.2)),
		Formas.colocar(Vector3(0.0, 0.27, -0.13), Vector3(-0.25, 0.0, 0.0), Vector3(0.3, 0.2, 0.02)),
	]
	add_child(Formas.lote(Formas.bloque(), cajas, PackedColorArray([MADERA, MADERA.darkened(0.2)]), Formas.Relieve.MADERA, -1.0), false, Node.INTERNAL_MODE_FRONT)
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = 0.5
	cilindro.bottom_radius = 0.5
	cilindro.height = 1.0
	cilindro.radial_segments = 14
	cilindro.rings = 1
	cilindro.material = Formas.MATERIAL_SUCIO
	var tumbado := Vector3(0.0, 0.0, PI / 2)
	var redondos: Array[Transform3D] = [
		# Auricular: mango y sus dos extremos.
		Formas.colocar(Vector3(0.0, 0.235, 0.02), tumbado, Vector3(0.03, 0.2, 0.03)),
		Formas.colocar(Vector3(-0.1, 0.215, 0.02), Vector3.ZERO, Vector3(0.065, 0.05, 0.065)),
		Formas.colocar(Vector3(0.1, 0.215, 0.02), Vector3.ZERO, Vector3(0.065, 0.05, 0.065)),
		# Manivela, en el costado.
		Formas.colocar(Vector3(0.18, 0.1, 0.0), tumbado, Vector3(0.018, 0.06, 0.018)),
		Formas.colocar(Vector3(0.21, 0.135, 0.0), Vector3.ZERO, Vector3(0.016, 0.085, 0.016)),
		Formas.colocar(Vector3(0.235, 0.17, 0.0), tumbado, Vector3(0.028, 0.06, 0.028)),
		# Timbres, en el frente.
		Formas.colocar(Vector3(-0.06, 0.1, 0.105), Vector3(PI / 2, 0.0, 0.0), Vector3(0.07, 0.025, 0.07)),
		Formas.colocar(Vector3(0.06, 0.1, 0.105), Vector3(PI / 2, 0.0, 0.0), Vector3(0.07, 0.025, 0.07)),
	]
	add_child(Formas.lote(cilindro, redondos, PackedColorArray([NEGRO, NEGRO, NEGRO, LATON, LATON, MADERA, LATON, LATON]), Formas.Relieve.PIEDRA, -1.0), false, Node.INTERNAL_MODE_FRONT)
