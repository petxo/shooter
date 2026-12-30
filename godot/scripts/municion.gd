class_name Municion
extends Node3D
## Cartuchos y granadas para el jugador. Se pone como hijo de un Cajon y se vacía al usarlo.

const GRUPO := "municion"

@export var jugador: Jugador
## Se llena hasta aquí; si el jugador lleva más, no pierde nada.
@export var reserva := 60
@export var granadas := 4
@export var segundos := 1.0
@export var distancia := 2.2

## 0 a 1 mientras se coge.
var progreso := 0.0
var vacia := false


func _ready() -> void:
	add_to_group(GRUPO)


func puede_usarse() -> bool:
	return not vacia and jugador.salud.esta_vivo() \
		and jugador.global_position.distance_to(global_position) < distancia \
		and (jugador.fusil.reserva < reserva or jugador.granadas < granadas)


func _physics_process(delta: float) -> void:
	if not (puede_usarse() and Input.is_action_pressed("usar") and jugador.fusil.ocupar()):
		if progreso > 0.0:
			progreso = 0.0
			jugador.fusil.ocupado = false
		return
	progreso += delta / segundos
	if progreso < 1.0:
		return
	progreso = 0.0
	vacia = true
	jugador.fusil.ocupado = false
	jugador.fusil.reserva = maxi(jugador.fusil.reserva, reserva)
	jugador.granadas = maxi(jugador.granadas, granadas)
	Sonidos.reproducir(get_parent(), Sonidos.CERROJO_CERRAR, global_position, 2.0)
