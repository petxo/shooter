@tool
class_name PiezaFusil
extends MeshInstance3D
## Piezas del fusil en pantalla que no trae el modelo: alza, peine y cartuchos. Se generan con Tubos.
## La boca apunta a -Z; el alza usa las medidas del nodo Fusil, con la línea de mira en y = 0.
##
## La UV va en metros: U a lo largo de la pieza y V alrededor. El rojo del color de vértice es el
## desgaste que usa arma.gdshader; el verde, la luz que llega (0 en los huecos).

enum Pieza { PEINE, CARTUCHOS, ALZA }

const GASTADO := Tubos.GASTADO
const LATON := Color(0.66, 0.54, 0.31)
const COBRE := Color(0.55, 0.37, 0.27)

@export var pieza := Pieza.PEINE:
	set(valor):
		pieza = valor
		if is_inside_tree():
			_generar()
@export var material: Material:
	set(valor):
		material = valor
		material_override = valor

static var _hechas := {}

var _t: Tubos


func _ready() -> void:
	_generar()


## Al guardar la escena desde el editor, la malla no se escribe en ella.
func _validate_property(propiedad: Dictionary) -> void:
	if propiedad.name in ["mesh", "material_override"]:
		propiedad.usage &= ~PROPERTY_USAGE_STORAGE


func _generar() -> void:
	if not _hechas.has(pieza):
		_t = Tubos.new()
		match pieza:
			Pieza.PEINE: _peine()
			Pieza.CARTUCHOS: _cartuchos()
			Pieza.ALZA: _alza()
		_hechas[pieza] = _t.malla()
		_t = null
	mesh = _hechas[pieza]


func _alza() -> void:
	# Zócalo, corredera inclinada y muesca.
	_t.largo([[-0.222, -0.0195, 0.008, 0.004, 5.0], [-0.215, -0.0175, 0.0095, 0.0055, 5.0, GASTADO],
		[-0.14, -0.0175, 0.0095, 0.0055, 5.0, GASTADO], [-0.134, -0.0185, 0.0085, 0.0045, 5.0]], 24)
	_t.largo([[-0.21, -0.0122, 0.0065, 0.0012, 6.0, GASTADO], [-0.153, -0.0088, 0.0065, 0.0012, 6.0, GASTADO]], 24)
	_t.largo([[-0.187, -0.0115, 0.0095, 0.0022, 5.0, GASTADO], [-0.177, -0.0109, 0.0095, 0.0022, 5.0, GASTADO]], 24)
	_t.bloque(Vector3(0.0, -0.0092, -0.15), Vector3(0.0095, 0.0036, 0.0022))
	for lado: float in [-1.0, 1.0]:
		_t.bloque(Vector3(lado * 0.0068, -0.0028, -0.15), Vector3(0.0027, 0.0034, 0.0022))


func _peine() -> void:
	_t.bloque(Vector3(0.0, 0.0, 0.0195), Vector3(0.0062, 0.031, 0.0012), GASTADO, GASTADO)
	for lado: float in [-1.0, 1.0]:
		_t.bloque(Vector3(lado * 0.0056, 0.0, 0.0172), Vector3(0.0009, 0.031, 0.0026), GASTADO, GASTADO)


## Aquí el color de vértice es el de la pieza: latón la vaina y cobre la bala.
func _cartuchos() -> void:
	for i in 5:
		var perfil := []
		for a: Array in [[-0.0585, 0.0003], [-0.0555, 0.0014], [-0.05, 0.0026], [-0.042, 0.0036], [-0.036, 0.0039]]:
			perfil.append([a[0], a[1], COBRE])
		for a: Array in [[-0.036, 0.0042], [-0.029, 0.0043], [-0.0245, 0.0053], [0.0128, 0.0056], [0.0135, 0.0048], [0.0148, 0.0048], [0.0155, 0.0057], [0.0172, 0.0057]]:
			perfil.append([a[0], a[1], LATON])
		_t.redondo(perfil, -0.0235 + i * 0.0117)
