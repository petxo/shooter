class_name ObjetoUsable
extends Node3D
## Algo que se usa manteniendo F al lado. Cada tipo concreta accion(), _usar() y, si hace falta,
## puede_usarse(). La interfaz los busca por grupo.

const GRUPO := "usables"

@export var jugador: Jugador
@export var segundos := 1.0
@export var distancia := 2.2

## 0 a 1 mientras se mantiene la tecla.
var progreso := 0.0


func _ready() -> void:
	add_to_group(GRUPO)


## El que se usa al pulsar F: si hay varios al alcance, solo el más cercano. Null si no hay ninguno.
static func elegido(arbol: SceneTree) -> ObjetoUsable:
	var mejor: ObjetoUsable = null
	var menor := INF
	for objeto: ObjetoUsable in arbol.get_nodes_in_group(GRUPO):
		if objeto.puede_usarse():
			var lejos := objeto.jugador.global_position.distance_to(objeto.global_position)
			if lejos < menor:
				menor = lejos
				mejor = objeto
	return mejor


func puede_usarse() -> bool:
	return jugador.salud.esta_vivo() and jugador.montura == null and jugador.global_position.distance_to(global_position) < distancia


## Lo que se lee tras «Mantén F para».
func accion() -> String:
	return "usarlo"


func _usar() -> void:
	pass


## Soltar la tecla o alejarse empieza de cero.
func _physics_process(delta: float) -> void:
	if not (Input.is_action_pressed("usar") and elegido(get_tree()) == self and jugador.fusil.ocupar()):
		if progreso > 0.0:
			progreso = 0.0
			jugador.fusil.ocupado = false
		return
	progreso += delta / segundos
	if progreso < 1.0:
		return
	progreso = 0.0
	jugador.fusil.ocupado = false
	_usar()
