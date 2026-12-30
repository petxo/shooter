class_name Mano
extends Node3D
## Mano y antebrazo en primera persona. El modelo se hace en Blender (herramientas/blender/modelar_manos.py):
## es una mano izquierda con una forma por postura, y la derecha es la misma en espejo. El origen es la
## muñeca, los dedos van hacia -Z y la palma mira a -Y.

## En reposo, sobre la caña, en la empuñadura, puño sobre el cerrojo, en pinza y con la granada.
enum Postura { REPOSO, CANA, EMPUNAR, CERROJO, PINZA, GRANADA }

const FORMAS := { Postura.CANA: "cana", Postura.EMPUNAR: "empunar", Postura.CERROJO: "cerrojo", Postura.PINZA: "pinza", Postura.GRANADA: "granada" }
## Cómo se coloca la mano en cada agarre; lo escribe el mismo programa que la modela.
const AGARRES: JSON = preload("res://modelos/manos/manos.json")

static var _modelos := {}
static var _piel: StandardMaterial3D
static var _pano: StandardMaterial3D

var _malla := MeshInstance3D.new()
var _manga := MeshInstance3D.new()
var _lado := 1.0


func _init(derecha: bool) -> void:
	_lado = -1.0 if derecha else 1.0
	if _piel == null:
		_piel = _material(0.6, 0.22, 16.0)
		_pano = _material(0.95, 0.55, 7.0)
		var escena: Node = preload("res://modelos/manos/manos.glb").instantiate()
		for nombre: String in ["mano", "manga"]:
			_modelos[nombre] = (escena.find_child(nombre) as MeshInstance3D).mesh
		escena.free()
	_malla.mesh = _modelos["mano"]
	_malla.material_override = _piel
	_malla.scale.x = _lado
	_manga.mesh = _modelos["manga"]
	_manga.material_override = _pano
	for hijo: MeshInstance3D in [_malla, _manga]:
		hijo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hijo)


## Reparte la mano entre dos posturas.
func poner_postura(desde: Postura, hasta: Postura, avance: float) -> void:
	for p: Postura in FORMAS:
		var forma := _malla.find_blend_shape_by_name(FORMAS[p])
		_malla.set_blend_shape_value(forma, (1.0 - avance if p == desde else 0.0) + (avance if p == hasta else 0.0))


## Sitio de la muñeca con el que se modeló un agarre del fusil, en los ejes del fusil.
static func agarre(nombre: String) -> Transform3D:
	var a: Dictionary = AGARRES.data.sitios[nombre]
	return Transform3D(_vector(a.x), _vector(a.y), _vector(a.z), _vector(a.origen))


## Punto de la mano que toca lo que agarra (cerrojo, pinza o granada), en los ejes de esta mano.
func punto(nombre: String) -> Vector3:
	return _vector(AGARRES.data.puntos[nombre]) * Vector3(_lado, 1.0, 1.0)


## Sitio de la muñeca para que «tocado», de la mano, quede en «destino».
func sitio(dedos: Vector3, palma: Vector3, tocado: Vector3, destino: Vector3) -> Transform3D:
	var z := -dedos.normalized()
	var y := -(palma - z * palma.dot(z)).normalized()
	var base := Basis(y.cross(z), y, z)
	return Transform3D(base, destino - base * tocado)


## Coloca la mano y orienta el antebrazo hacia el codo.
func colocar(muneca: Transform3D, codo: Vector3) -> void:
	transform = muneca
	var z := (codo - muneca.origin).normalized()
	var x := (muneca.basis.x - z * muneca.basis.x.dot(z)).normalized()
	_manga.transform = Transform3D(muneca.basis.inverse() * Basis(x, z.cross(x), z), Vector3.ZERO)


static func _vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


static func _material(rugosidad: float, relieve: float, escala: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rugosidad
	m.normal_enabled = true
	m.normal_texture = preload("res://materiales/relieve.tres")
	m.normal_scale = relieve
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * escala
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.2
	return m
