class_name Nivel
extends Node3D
## Estado de la partida: objetivo y reinicio.

@export var jugador: Jugador
@export var ametralladora: Ametralladora
@export var escenario: NavigationRegion3D
## Pie de la rampa por la que se sale de la trinchera.
@export var reunion: Marker3D
@export var ofensiva: Ofensiva
@export var punto_control: PuntoControl

var objetivo_cumplido := false


func _ready() -> void:
	for enemigo in get_tree().get_nodes_in_group("enemigos"):
		enemigo.salud.agotada.connect(_al_caer_enemigo)
	_calcular_navegacion()
	punto_control.preparar()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("reiniciar"):
		# Intro vuelve al punto de control, si lo hay. Con Mayús, o tras ganar, empieza de cero.
		if objetivo_cumplido or (evento is InputEventWithModifiers and evento.shift_pressed):
			PuntoControl.olvidar()
		get_tree().reload_current_scene()


func en_trinchera() -> bool:
	return jugador.global_position.z > reunion.global_position.z - 4.0


func enemigos_en_pie() -> int:
	return get_tree().get_nodes_in_group("enemigos").filter(
		func(enemigo: Node) -> bool: return enemigo.salud.esta_vivo()).size()


func ametralladora_en_pie() -> bool:
	return is_instance_valid(ametralladora) and ametralladora.salud.esta_vivo()


func _al_caer_enemigo() -> void:
	objetivo_cumplido = enemigos_en_pie() == 0


## Se calcula al empezar, a partir de las caras del terreno y de las cajas de los obstáculos, para
## que mover piezas en el editor no obligue a regenerarla. Tiene que hacerse aquí, en _ready: si la
## malla llega cuando el mapa de navegación ya ha arrancado, no se incorpora y nadie se mueve.
func _calcular_navegacion() -> void:
	var geometria := NavigationMeshSourceGeometryData3D.new()
	var al_escenario := escenario.global_transform.affine_inverse()
	for nodo in escenario.get_children():
		if nodo is Terreno:
			geometria.add_faces(nodo.caras(nodo.zona_juego.grow(1.0)), al_escenario * nodo.global_transform)
		elif nodo is Obstaculo:
			geometria.add_faces(nodo.caras_navegacion(), al_escenario)
	var malla: NavigationMesh = escenario.navigation_mesh.duplicate()
	NavigationServer3D.bake_from_source_geometry_data(malla, geometria)
	escenario.navigation_mesh = malla
