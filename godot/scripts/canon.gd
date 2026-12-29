@tool
class_name Canon
extends Obstaculo
## Pieza de artillería, con la boca hacia +Z. Su caja es la de las ruedas; la cola lleva otra. Al
## destrozarse pierde la rueda derecha y vuelca hacia ese lado. Quién lo dispara y lo vuela: bateria.gd.

enum Modelo { CAMPANA, LARGO }

## Medio ancho entre ruedas, altura del eje, y la boca y la recámara de cada modelo.
const MEDIDAS := {
	Modelo.CAMPANA: {"nombre": "campana", "rueda": 0.8, "eje": 0.65, "boca": Vector3(0, 1.66, 1.65), "recamara": Vector3(0, 1.3, -0.35)},
	Modelo.LARGO: {"nombre": "largo", "rueda": 1.0, "eje": 0.765, "boca": Vector3(0, 1.7, 2.65), "recamara": Vector3(0, 1.4, -0.8)},
}
const VUELCO := deg_to_rad(20.0)
const COLA := Vector3(0.9, 0.5, 2.8)
const RETROCESO := 0.55

@export var modelo := Modelo.CAMPANA:
	set(valor):
		modelo = valor
		_rehacer()
@export var destrozado := false:
	set(valor):
		destrozado = valor
		_rehacer()

var _tubo: MeshInstance3D


func boca() -> Vector3:
	return global_transform * (MEDIDAS[modelo].boca as Vector3)


## Donde se coloca la carga, sobre la recámara.
func recamara() -> Vector3:
	return global_transform * (MEDIDAS[modelo].recamara as Vector3)


## Solo es visual y sonoro: el proyectil cae lejos.
func disparar() -> void:
	var direccion := _eje_tubo()
	Efectos.canonazo(get_parent(), boca(), global_basis * direccion)
	if _tubo != null:
		var vuelta := _tubo.create_tween()
		vuelta.tween_property(_tubo, "position", -direccion * RETROCESO, 0.06)
		vuelta.tween_property(_tubo, "position", Vector3.ZERO, 0.7).set_trans(Tween.TRANS_SINE)


func caras_navegacion() -> PackedVector3Array:
	var caja := BoxMesh.new()
	caja.size = COLA
	var caras := super()
	caras.append_array((global_transform * Transform3D(Basis.IDENTITY, _centro_cola())) * caja.get_faces())
	return caras


func _eje_tubo() -> Vector3:
	return Vector3(0.0, sin(deg_to_rad(15.0)), cos(deg_to_rad(15.0)))


func _centro_cola() -> Vector3:
	return Vector3(0.0, COLA.y * 0.5, -(tamano.z + COLA.z) * 0.5)


func _rehacer() -> void:
	super()
	if not is_inside_tree():
		return
	var anterior := get_node_or_null("Cola")
	if anterior != null:
		anterior.free()
	var forma := BoxShape3D.new()
	forma.size = COLA
	var cola := CollisionShape3D.new()
	cola.name = "Cola"
	cola.shape = forma
	cola.position = _centro_cola()
	add_child(cola)


func _construir(destino: Node3D, _azar: RandomNumberGenerator) -> void:
	var medidas: Dictionary = MEDIDAS[modelo]
	var material: StandardMaterial3D = load("res://modelos/artilleria/%s.tres" % medidas.nombre)
	if destrozado:
		material = material.duplicate()
		material.albedo_color = Color(0.55, 0.5, 0.46)
	var armazon := Node3D.new()
	destino.add_child(armazon)
	_poner(armazon, "cuerpo", material)
	var rueda := _poner(destino if destrozado else armazon, "rueda", material)
	_tubo = _poner(armazon, "tubo", material) if modelo == Modelo.CAMPANA else null
	if not destrozado:
		return
	# Gira sobre la rueda que le queda, hasta apoyar el eje en el suelo.
	var apoyo := Vector3(-medidas.rueda, 0.0, 0.0)
	armazon.transform = Transform3D(Basis(Vector3.BACK, -VUELCO), apoyo) * Transform3D(Basis.IDENTITY, -apoyo)
	rueda.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.5, 1.45)), Vector3(medidas.rueda + 1.1, 0.16, 0.9)) \
		* Transform3D(Basis.IDENTITY, Vector3(-medidas.rueda, -medidas.eje, 0.0))
	if _tubo != null:
		# Sin freno, el tubo se queda atrás.
		_tubo.position = -_eje_tubo() * RETROCESO
		_tubo = null


func _poner(padre: Node3D, parte: String, material: Material) -> MeshInstance3D:
	var pieza := MeshInstance3D.new()
	pieza.mesh = load("res://modelos/artilleria/%s_%s.obj" % [MEDIDAS[modelo].nombre, parte])
	pieza.material_override = material
	padre.add_child(pieza)
	return pieza
