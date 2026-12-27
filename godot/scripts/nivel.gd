class_name Nivel
extends Node3D
## Estado de la partida: objetivo y reinicio.

@export var jugador: Jugador
@export var ametralladora: Ametralladora
@export var escenario: NavigationRegion3D

var objetivo_cumplido := false


func _ready() -> void:
	for enemigo in get_tree().get_nodes_in_group("enemigos"):
		enemigo.salud.agotada.connect(_al_caer_enemigo)
	_calcular_navegacion()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("reiniciar"):
		get_tree().reload_current_scene()


func enemigos_en_pie() -> int:
	return get_tree().get_nodes_in_group("enemigos").filter(
		func(enemigo: Node) -> bool: return enemigo.salud.esta_vivo()).size()


func ametralladora_en_pie() -> bool:
	return is_instance_valid(ametralladora) and ametralladora.salud.esta_vivo()


func _al_caer_enemigo() -> void:
	objetivo_cumplido = enemigos_en_pie() == 0


## Se calcula al empezar para que mover cubos en el editor no obligue a regenerar la navegación.
## Usa las medidas de los cubos y no escenario.bake_navigation_mesh(): al abrir el juego, los nodos
## CSG aún no han construido su geometría y saldría vacía. Tampoco vale esperar unos fotogramas,
## porque el mapa de navegación ya habría arrancado sin ella.
func _calcular_navegacion() -> void:
	var geometria := NavigationMeshSourceGeometryData3D.new()
	for cubo: CSGBox3D in escenario.find_children("*", "CSGBox3D"):
		var malla_cubo := BoxMesh.new()
		malla_cubo.size = cubo.size
		geometria.add_faces(malla_cubo.get_faces(), escenario.global_transform.affine_inverse() * cubo.global_transform)
	var malla: NavigationMesh = escenario.navigation_mesh.duplicate()
	NavigationServer3D.bake_from_source_geometry_data(malla, geometria)
	escenario.navigation_mesh = malla
