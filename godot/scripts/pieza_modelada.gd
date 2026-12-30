@tool
class_name PiezaModelada
extends Obstaculo
## Pieza de edificio hecha en Blender (modelado/*.blend). herramientas/blender/exportar.py saca una
## malla por material, con el color en los vértices, y un JSON con las cajas con las que se choca:
## por los huecos de puertas y ventanas se ve, se dispara y se pasa.

const CARPETA := "res://modelos/granja/"
## La veta de la madera sigue el lado más largo de la copia: se estira una milésima el eje que toca.
const PARTES := {
	"piedra": [Formas.Relieve.PIEDRA, Vector3.ONE],
	"madera_h": [Formas.Relieve.MADERA, Vector3(1.001, 1.0, 1.0)],
	"madera_v": [Formas.Relieve.MADERA, Vector3(1.0, 1.001, 1.0)],
	"madera_p": [Formas.Relieve.MADERA, Vector3(1.0, 1.0, 1.001)],
}

@export_enum("pared_lisa", "pared_lisa_b", "pared_ventana", "pared_ventana_entera", "pared_tapiada", "pared_puerta", "pared_paso",
		"hoja_puerta", "esquina", "hastial", "tejado", "tejado_hundido", "tejado_entero", "vigas", "carro", "pozo", "lena") var pieza := "pared_lisa":
	set(valor):
		pieza = valor
		_rehacer()

## Crea puntos de cobertura como los de un muro de «tamano». Para lo que está suelto: carro, pozo…
@export var cubre := false
## Metros que baja el barro que salpica desde el suelo.
@export var menos_barro := 0.0:
	set(valor):
		menos_barro = valor
		_rehacer()

var _cajas: Array[CollisionShape3D] = []


func _init() -> void:
	# Los de las paredes dependen del edificio: se ponen a mano al montarlo.
	con_coberturas = false


func _ready() -> void:
	super()
	if cubre and not Engine.is_editor_hint():
		_crear_coberturas()


## Las cajas de verdad, para que los soldados crucen las puertas. Las hojas se abren y por los
## tejados no se anda.
func caras_navegacion() -> PackedVector3Array:
	var caras := PackedVector3Array()
	if pieza.begins_with("tejado") or pieza in ["hastial", "hoja_puerta"]:
		return caras
	for colision in _cajas:
		var caja := BoxMesh.new()
		caja.size = colision.shape.size
		caras.append_array((global_transform * colision.transform) * caja.get_faces())
	return caras


func _rehacer() -> void:
	super()
	var entera := get_node_or_null("Colision")
	if entera == null:
		return
	entera.free()
	for colision in _cajas:
		colision.free()
	_cajas.clear()
	var datos: JSON = load(CARPETA + pieza + ".json")
	for caja: Dictionary in datos.data.cajas:
		var forma := BoxShape3D.new()
		forma.size = Vector3(caja.tamano[0], caja.tamano[1], caja.tamano[2])
		var colision := CollisionShape3D.new()
		colision.shape = forma
		colision.quaternion = Quaternion(caja.giro[0], caja.giro[1], caja.giro[2], caja.giro[3]).normalized()
		colision.position = Vector3(caja.centro[0], caja.centro[1], caja.centro[2])
		add_child(colision)
		_cajas.append(colision)


func _construir(destino: Node3D, _azar: RandomNumberGenerator) -> void:
	for parte: String in PARTES:
		var ruta := "%s%s_%s.obj" % [CARPETA, pieza, parte]
		if not ResourceLoader.exists(ruta):
			continue
		var sitio: Array[Transform3D] = [Transform3D(Basis.from_scale(PARTES[parte][1]), Vector3.ZERO)]
		var lote := Formas.lote(load(ruta), sitio, PackedColorArray([Color.WHITE]), PARTES[parte][0], -menos_barro)
		lote.material_override = Formas.MATERIAL_SUCIO
		# Las versiones lejanas que genera Godot redondean los sillares: se retrasan.
		lote.lod_bias = 5.0
		destino.add_child(lote)
