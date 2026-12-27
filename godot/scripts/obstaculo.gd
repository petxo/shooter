@tool
class_name Obstaculo
extends StaticBody3D
## Pieza del escenario que se genera a partir de su tamaño, se apoya sola en el terreno y crea sus
## puntos de cobertura. Cada tipo concreta _construir(). La colisión y la navegación usan una caja.

const GRUPO := "obstaculos"
const SEPARACION := 0.8
## Por debajo de esta altura, la cobertura solo sirve agachado.
const ALTURA_DE_PIE := 1.6

@export var tamano := Vector3(2.0, 2.1, 0.8):
	set(valor):
		tamano = valor
		_rehacer()
@export var semilla := 1:
	set(valor):
		semilla = valor
		_rehacer()
@export var con_coberturas := true
## Se hunde un poco para que no asome por debajo en las cuestas.
@export var altura_base := -0.12

var _generado: Node3D


func _enter_tree() -> void:
	add_to_group(GRUPO)
	add_to_group(Terreno.GRUPO_APOYADOS)


func _ready() -> void:
	_rehacer()
	if con_coberturas and not Engine.is_editor_hint():
		_crear_coberturas()


## Caja que rodea la navegación, en coordenadas del mundo.
func caras_navegacion() -> PackedVector3Array:
	var caja := BoxMesh.new()
	caja.size = tamano
	return (global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * tamano.y * 0.5)) * caja.get_faces()


func _rehacer() -> void:
	if not is_node_ready() and not is_inside_tree():
		return
	if _generado != null:
		_generado.free()
	_generado = Node3D.new()
	add_child(_generado, false, Node.INTERNAL_MODE_FRONT)
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	_construir(_generado, azar)

	var anterior := get_node_or_null("Colision")
	if anterior != null:
		anterior.free()
	var forma := BoxShape3D.new()
	forma.size = tamano
	var colision := CollisionShape3D.new()
	colision.name = "Colision"
	colision.shape = forma
	colision.position.y = tamano.y * 0.5
	add_child(colision)


## Un punto por cara en los muros altos; varios a lo largo en los parapetos bajos.
func _crear_coberturas() -> void:
	var baja := tamano.y < ALTURA_DE_PIE
	var cantidad := maxi(1, int(tamano.x / 2.0)) if baja else 1
	for cara: float in [1.0, -1.0]:
		for i in cantidad:
			var punto := PuntoCobertura.new()
			punto.baja = baja
			# Se prueba antes el lado que da al centro del mapa.
			var lado := -1.0 if global_position.x > 0.0 else 1.0
			punto.asomarse = global_basis * Vector3(lado * (tamano.x * 0.5 + 0.75), 0.0, 0.0)
			add_child(punto)
			var x := (i + 0.5) * tamano.x / cantidad - tamano.x * 0.5
			var sitio := global_transform * Vector3(x, 0.0, cara * (tamano.z * 0.5 + SEPARACION))
			punto.global_position = Terreno.suelo(self, sitio)


func _construir(_destino: Node3D, _azar: RandomNumberGenerator) -> void:
	pass
