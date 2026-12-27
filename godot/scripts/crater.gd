@tool
class_name Crater
extends Marker3D
## Cráter colocado a mano como hijo de Terreno. Sirve de cobertura a quien se agache dentro.

@export_range(1.0, 8.0) var radio := 3.0
## Por encima de 0,4 veces el radio, la pendiente deja de poder subirse.
## Con más de 1 m no se ve fuera ni de pie, y ya no sirve para disparar.
@export_range(0.2, 3.0) var profundidad := 0.9
@export var con_agua := true


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var punto := PuntoCobertura.new()
	punto.baja = true
	punto.distancia_maxima = radio * 1.4
	add_child(punto)
