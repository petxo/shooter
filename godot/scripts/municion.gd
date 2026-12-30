class_name Municion
extends ObjetoUsable
## Cartuchos y granadas para el jugador. Se pone como hijo de un Cajon y se vacía al usarlo.

## Se llena hasta aquí; si el jugador lleva más, no pierde nada.
@export var reserva := 60
@export var granadas := 4

var vacia := false


func puede_usarse() -> bool:
	return super() and not vacia and (jugador.fusil.reserva < reserva or jugador.granadas < granadas)


func accion() -> String:
	return "coger munición"


func _usar() -> void:
	vacia = true
	jugador.fusil.reserva = maxi(jugador.fusil.reserva, reserva)
	jugador.granadas = maxi(jugador.granadas, granadas)
	Sonidos.reproducir(get_parent(), Sonidos.CERROJO_CERRAR, global_position, 2.0)
