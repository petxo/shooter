@tool
class_name ModeloSoldado
extends Skeleton3D
## Cuerpo de un soldado hecho en Blender (herramientas/blender/modelar_soldado.py): una malla que se dobla. Los huesos no tienen jerarquía: Figura calcula el sitio de cada pieza y aquí se copia.

enum Uniforme { FRANCES, ALEMAN, ALEMAN_ABRIGO }

const ESCENAS: Array[PackedScene] = [preload("res://modelos/soldados/frances.glb"),
	preload("res://modelos/soldados/aleman.glb"), preload("res://modelos/soldados/aleman_abrigo.glb")]
## Color de paño para el que está pintado cada uno.
const TELAS: Array[Color] = [Color(0.4, 0.49, 0.62), Color(0.43, 0.46, 0.37), Color(0.43, 0.46, 0.37)]
const DATOS: JSON = preload("res://modelos/soldados/huesos.json")
const MATERIAL := preload("res://materiales/soldado.tres")
## Sitio de cada mano en el fusil: las dos salen del mismo modelo que las del jugador.
const AGARRES: JSON = preload("res://modelos/manos/manos.json")
## De las coordenadas del nodo Fusil a las del fusil de los soldados (véase PiezasSoldado._berthier).
const A_EMPUNADURA := Vector3(0.0, 0.055, -0.115)
const PALMA := Vector3(0.0, -0.014, -0.05)
## Centro del puño cerrado, desde la muñeca.
const PUNO := Vector3(0.0, -0.036, -0.075)

const MUSLO := 0.44
const PIERNA := 0.42
const BRAZO := 0.29
const HOMBRO := Vector3(0.185, 0.42, 0.0)
## Del codo a la muñeca.
const ANTEBRAZO := 0.265

## Por uniforme, y dentro por nombre: malla y piel.
static var _mallas := {}
static var _reposo := {}

var _uniforme: Uniforme
var _partes := {}


func _init(uniforme := Uniforme.FRANCES) -> void:
	_uniforme = uniforme
	_preparar(uniforme)
	for nombre: String in _reposo:
		var hueso := add_bone(nombre)
		set_bone_rest(hueso, _reposo[nombre])
		set_bone_pose(hueso, _reposo[nombre])
	for nombre: String in _mallas[uniforme]:
		var parte := MeshInstance3D.new()
		parte.mesh = _mallas[uniforme][nombre][0]
		parte.skin = _mallas[uniforme][nombre][1]
		parte.material_override = MATERIAL
		# Tendido se sale de la caja con la que se modeló, y dejaría de dibujarse.
		parte.custom_aabb = AABB(Vector3(-1.6, -0.8, -1.6), Vector3(3.2, 3.0, 3.2))
		add_child(parte)
		parte.skeleton = NodePath("..")
		_partes[nombre] = parte


## Un poco de variedad entre soldados que comparten modelo. «tela» es el color del uniforme.
func variar(azar: float, tela: Color) -> void:
	# Con abrigo, casi todos llevan puesta la careta antigás.
	var careta: bool = _partes.has("careta") and azar < 0.75
	if _partes.has("careta"):
		_partes.careta.visible = careta
	_partes.bigote.visible = not careta and (azar < 0.6 or azar > 0.85)
	var base := TELAS[_uniforme]
	var gasto := lerpf(0.88, 1.1, fposmod(azar * 7.0, 1.0))
	var tinte := Vector3(tela.r / base.r, tela.g / base.g, tela.b / base.b)
	# El sombreador trabaja en luz lineal.
	tinte = Vector3(pow(tinte.x, 2.2), pow(tinte.y, 2.2), pow(tinte.z, 2.2)) * gasto
	for parte: MeshInstance3D in get_children():
		parte.set_instance_shader_parameter("tinte", tinte)


## «piezas» es el diccionario de nodos de Figura, con los mismos nombres que los huesos.
func copiar(piezas: Dictionary) -> void:
	for i in get_bone_count():
		set_bone_pose(i, piezas[get_bone_name(i)].transform)


static func reposo(hueso: String) -> Transform3D:
	_leer_huesos()
	return _reposo[hueso]


## Muñeca sobre el fusil de los soldados, en sus coordenadas.
static func agarre(derecha: bool) -> Transform3D:
	var sitio := _leer(AGARRES.data.sitios["empunar" if derecha else "cana"])
	# La mano es algo mayor que la del jugador: se aparta para que la palma siga en su sitio.
	sitio.origin += A_EMPUNADURA - sitio.basis * PALMA * (DATOS.data.mano - 1.0)
	return sitio


## Muñeca que cierra el puño en «sitio», con el pulgar hacia «pulgar» y los dedos hacia «dedos».
static func puno(derecha: bool, sitio: Vector3, pulgar: Vector3, dedos: Vector3) -> Transform3D:
	var x := -pulgar if derecha else pulgar
	var base := Basis(x, (-dedos).cross(x), -dedos).orthonormalized()
	return Transform3D(base, sitio - base * PUNO)


static func _leer_huesos() -> void:
	if _reposo.is_empty():
		for nombre: String in DATOS.data.huesos:
			_reposo[nombre] = _leer(DATOS.data.huesos[nombre])


static func _preparar(uniforme: Uniforme) -> void:
	_leer_huesos()
	if _mallas.has(uniforme):
		return
	_mallas[uniforme] = {}
	var escena: Node = ESCENAS[uniforme].instantiate()
	for parte: MeshInstance3D in escena.find_children("*", "MeshInstance3D"):
		# La piel se rehace con nuestros sitios de reposo: los huesos de Blender llevan otros ejes.
		var piel := Skin.new()
		for i in parte.skin.get_bind_count():
			var hueso := parte.skin.get_bind_name(i)
			if hueso.is_empty():
				hueso = (parte.get_parent() as Skeleton3D).get_bone_name(parte.skin.get_bind_bone(i))
			piel.add_named_bind(hueso, _reposo[hueso].affine_inverse())
		_mallas[uniforme][String(parte.name)] = [parte.mesh, piel]
	escena.free()


static func _leer(d: Dictionary) -> Transform3D:
	return Transform3D(Vector3(d.x[0], d.x[1], d.x[2]), Vector3(d.y[0], d.y[1], d.y[2]), Vector3(d.z[0], d.z[1], d.z[2]), Vector3(d.origen[0], d.origen[1], d.origen[2]))
