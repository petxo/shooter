class_name Salud
extends Node
## Componente de salud. Cualquier cuerpo con un nodo hijo llamado «Salud» puede recibir daño.

signal herido
signal agotada

@export var maxima := 100
## El daño nunca baja de aquí. Con 1 o más, el personaje no puede morir.
@export var minima := 0

@onready var actual := maxima


## Devuelve el componente de un cuerpo, o null si no puede recibir daño.
static func de(cuerpo: Node) -> Salud:
	return cuerpo.get_node_or_null("Salud") as Salud


func esta_vivo() -> bool:
	return actual > 0


func recibir_dano(cantidad: int) -> void:
	if not esta_vivo():
		return
	actual = maxi(minima, actual - cantidad)
	herido.emit()
	if actual == 0:
		agotada.emit()


func curar(cantidad: int) -> void:
	if esta_vivo():
		actual = mini(maxima, actual + cantidad)
