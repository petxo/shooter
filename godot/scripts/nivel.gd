class_name Nivel
extends Node3D
## Estado de la partida: objetivo y reinicio.

@export var jugador: Jugador
@export var ametralladora: Ametralladora
@export var escenario: NavigationRegion3D

var objetivo_cumplido := false


func _ready() -> void:
	ametralladora.salud.agotada.connect(func() -> void: objetivo_cumplido = true)
	# Se calcula al empezar para que mover cubos en el editor no obligue a regenerar la navegación.
	escenario.bake_navigation_mesh(false)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("reiniciar"):
		get_tree().reload_current_scene()
