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
## Se guarda al caer la trinchera enemiga.
@export var punto_trinchera: PuntoControl
## Se guarda al volar el cañón.
@export var punto_granja: PuntoControl
@export var bateria: Bateria
@export var granja: Granja
## Se guarda al pedir ayuda por teléfono.
@export var punto_defensa: PuntoControl
@export var defensa: Defensa

var objetivo_cumplido := false


func _ready() -> void:
	bateria.inutilizada.connect(_al_volar_el_canon)
	_calcular_navegacion()
	punto_control.preparar()
	punto_trinchera.preparar()
	punto_granja.preparar()
	punto_defensa.preparar()
	granja.preparar()
	defensa.preparar()
	if PuntoControl.orden_guardado() >= punto_granja.orden:
		bateria.dar_por_volado()
		granja.abrir(false)
	if PuntoControl.orden_guardado() >= punto_defensa.orden:
		granja.dar_por_tomada()
		defensa.empezar()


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


## Si la explosión también alcanza al jugador, no se guarda ni se abre el camino.
func _al_volar_el_canon() -> void:
	if not jugador.salud.esta_vivo():
		return
	# Los que queden de las posiciones anteriores siguen luchando, pero no vuelven al reintentar.
	punto_granja.guardar(get_tree().get_nodes_in_group("enemigos"))
	granja.abrir(true)


## Final de la misión.
func terminar() -> void:
	objetivo_cumplido = true
	# Quien quede deja de luchar: ya no se puede perder.
	for enemigo: Node in get_tree().get_nodes_in_group("enemigos"):
		enemigo.set_physics_process(false)


## Se calcula al empezar, a partir de las caras del terreno y de las cajas de los obstáculos, para
## que mover piezas en el editor no obligue a regenerarla. Tiene que hacerse aquí, en _ready: si la
## malla llega cuando el mapa de navegación ya ha arrancado, no se incorpora y nadie se mueve.
func _calcular_navegacion() -> void:
	var geometria := NavigationMeshSourceGeometryData3D.new()
	var al_escenario := escenario.global_transform.affine_inverse()
	for nodo in escenario.find_children("*", "StaticBody3D", true, false):
		if nodo is Terreno:
			geometria.add_faces(nodo.caras(nodo.zona_juego.grow(1.0)), al_escenario * nodo.global_transform)
		elif nodo is Obstaculo:
			var caras: PackedVector3Array = nodo.caras_navegacion()
			if not caras.is_empty():
				geometria.add_faces(caras, al_escenario)
	var malla: NavigationMesh = escenario.navigation_mesh.duplicate()
	NavigationServer3D.bake_from_source_geometry_data(malla, geometria)
	escenario.navigation_mesh = malla
