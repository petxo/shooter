class_name SoldadoEnemigo
extends Soldado
## Defiende los alrededores del sitio donde se coloca en el nivel. Si lo flanquean, cambia de
## cobertura; si no le queda ninguna, planta cara al descubierto. Quien defiende una trinchera no
## sale de ella, ni entra quien está fuera.

const DESNIVEL_MAXIMO := 0.4

## Distancia máxima a su puesto inicial a la que acepta moverse.
@export var radio_defensa := 9.0

@onready var _puesto := global_position


func _punto_permitido(punto: PuntoCobertura) -> bool:
	return _puesto.distance_to(punto.global_position) <= radio_defensa \
		and absf(punto.global_position.y - _puesto.y) < DESNIVEL_MAXIMO


func _encara_al_rival() -> bool:
	return estado == Estado.ASOMADO or (estado == Estado.SIN_COBERTURA and ve_a(_rival))


func _actuar_sin_cobertura() -> void:
	_agente.target_position = global_position
	if _rival != null and _espera <= 0.0 and ve_a(_rival):
		_disparar()
