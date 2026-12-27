class_name Companero
extends CharacterBody3D
## Compañero de escuadra. Sin enemigos, acompaña al jugador. Con ellos, avanza hasta una cobertura,
## se asoma a disparar para atraer el fuego y vuelve a esconderse. No hiere al enemigo ni muere:
## su papel es dar tiempo al jugador para flanquear.

enum Estado { SEGUIR, IR_A_COBERTURA, CUBIERTO, ASOMADO }

const CAPA_ESCENARIO := 1

@export var jugador: Jugador
## Algo más rápido que el jugador, para poder ir por delante.
@export var velocidad := 4.8
@export var aceleracion := 25.0

@export_group("Seguir")
@export var desplazamiento := Vector3(-2.5, 0.0, -3.0)
@export var margen := 1.0

@export_group("Coberturas")
## Cuánto puede adelantarse al jugador hacia -Z, en metros. Debe alcanzar la primera cobertura
## desde la salida, para que abra camino sin esperar a que el jugador se mueva.
@export var avance_maximo := 13.0
@export var distancia_maxima_jugador := 14.0
## Si el jugador se acerca más que esto a la cobertura, se la cede.
@export var distancia_ceder := 1.2

@export_group("Combate")
@export var disparos_por_asomo := 2
@export var segundos_entre_disparos := 1.2
@export var segundos_cubierto_minimo := 1.5
@export var segundos_cubierto_maximo := 3.0
## Salud perdida en un mismo asomo que le hace volver a cubrirse.
@export var dano_tolerado := 12
@export var recuperacion_por_segundo := 10.0

var estado := Estado.SEGUIR

var _cobertura: PuntoCobertura
var _espera := 0.0
var _disparos_pendientes := 0
var _salud_al_asomarse := 0
var _recuperacion := 0.0
var _gravedad: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _sonido_disparo := Sonidos.disparo()

@onready var salud: Salud = $Salud
@onready var _agente: NavigationAgent3D = $Agente
@onready var _boca: Marker3D = $Boca


func _physics_process(delta: float) -> void:
	# El mapa de navegación tarda unos instantes en estar listo al cargar el nivel.
	if NavigationServer3D.map_get_iteration_id(_agente.get_navigation_map()) == 0:
		return
	_espera = maxf(0.0, _espera - delta)

	var enemigo := _enemigo_cercano()
	_revisar_cobertura(enemigo)
	match estado:
		Estado.SEGUIR:
			_seguir()
		Estado.IR_A_COBERTURA:
			if _ha_llegado(_cobertura.global_position):
				_cubrirse()
		Estado.CUBIERTO:
			_recuperarse(delta)
			if _espera <= 0.0:
				_asomarse()
		Estado.ASOMADO:
			_combatir(enemigo)
	_mover(delta, enemigo)


func _enemigo_cercano() -> Ametralladora:
	var cercano: Ametralladora = null
	for enemigo: Ametralladora in get_tree().get_nodes_in_group(Ametralladora.GRUPO):
		if enemigo.salud.esta_vivo() and (cercano == null or _distancia(enemigo) < _distancia(cercano)):
			cercano = enemigo
	return cercano


func _distancia(nodo: Node3D) -> float:
	return global_position.distance_to(nodo.global_position)


## Conserva la cobertura actual mientras sirva; si no, busca otra o vuelve con el jugador.
func _revisar_cobertura(enemigo: Ametralladora) -> void:
	if enemigo == null or not jugador.salud.esta_vivo():
		_cobertura = null
		estado = Estado.SEGUIR
		return
	if _cobertura != null and _sirve(_cobertura, enemigo):
		return

	_cobertura = null
	for punto: PuntoCobertura in get_tree().get_nodes_in_group(PuntoCobertura.GRUPO):
		if _sirve(punto, enemigo) and (_cobertura == null or _distancia(punto) < _distancia(_cobertura)):
			_cobertura = punto
	if _cobertura == null:
		estado = Estado.SEGUIR
	else:
		estado = Estado.IR_A_COBERTURA
		_agente.target_position = _cobertura.global_position


func _sirve(punto: PuntoCobertura, enemigo: Ametralladora) -> bool:
	var separacion := jugador.global_position.distance_to(punto.global_position)
	return separacion > distancia_ceder \
		and separacion < distancia_maxima_jugador \
		and jugador.global_position.z - punto.global_position.z < avance_maximo \
		and punto.protege_de(enemigo.posicion_boca())


func _seguir() -> void:
	if not jugador.salud.esta_vivo():
		_agente.target_position = global_position
		return
	var destino := NavigationServer3D.map_get_closest_point(
		_agente.get_navigation_map(), jugador.global_position + desplazamiento)
	if _agente.target_position.distance_to(destino) > margen:
		_agente.target_position = destino


func _cubrirse() -> void:
	estado = Estado.CUBIERTO
	_espera = randf_range(segundos_cubierto_minimo, segundos_cubierto_maximo)
	_agente.target_position = _cobertura.global_position


func _recuperarse(delta: float) -> void:
	_recuperacion += recuperacion_por_segundo * delta
	var puntos := int(_recuperacion)
	_recuperacion -= puntos
	salud.curar(puntos)


func _asomarse() -> void:
	estado = Estado.ASOMADO
	_disparos_pendientes = disparos_por_asomo
	_salud_al_asomarse = salud.actual
	_agente.target_position = _cobertura.posicion_asomado()


func _combatir(enemigo: Ametralladora) -> void:
	if _salud_al_asomarse - salud.actual >= dano_tolerado:
		_volver_a_cobertura()
	elif _ha_llegado(_cobertura.posicion_asomado()) and _espera <= 0.0:
		if _disparos_pendientes == 0:
			_volver_a_cobertura()
			return
		_disparar(enemigo)
		_disparos_pendientes -= 1
		_espera = segundos_entre_disparos


func _volver_a_cobertura() -> void:
	estado = Estado.IR_A_COBERTURA
	_agente.target_position = _cobertura.global_position


## Fuego de supresión: pasa rozando al enemigo y atrae su atención, sin herirlo.
func _disparar(enemigo: Ametralladora) -> void:
	var origen := _boca.global_position
	var lado := 1.0 if randf() < 0.5 else -1.0
	var hacia := origen.direction_to(enemigo.posicion_boca())
	var desvio := hacia.cross(Vector3.UP).normalized() * lado * randf_range(0.6, 1.1)
	var fin := origen + origen.direction_to(enemigo.posicion_boca() + desvio) * 40.0
	var consulta := PhysicsRayQueryParameters3D.create(origen, fin, CAPA_ESCENARIO)
	var impacto := get_world_3d().direct_space_state.intersect_ray(consulta)
	if impacto:
		fin = impacto.position
		Efectos.marca_impacto(impacto.collider, fin, impacto.normal)
	Efectos.trazadora(get_parent(), origen, fin, Color(1.0, 0.9, 0.6), 0.015)
	Efectos.fogonazo(get_parent(), origen)
	Sonidos.reproducir(get_parent(), _sonido_disparo, origen)
	enemigo.llamar_atencion(self)


func _ha_llegado(destino: Vector3) -> bool:
	return Vector2(destino.x - global_position.x, destino.z - global_position.z).length() < 0.4


func _mover(delta: float, enemigo: Ametralladora) -> void:
	var deseada := Vector3.ZERO
	if not _agente.is_navigation_finished():
		var hacia := _agente.get_next_path_position() - global_position
		hacia.y = 0.0
		deseada = hacia.normalized() * velocidad
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(deseada, aceleracion * delta)
	velocity = Vector3(horizontal.x, velocity.y, horizontal.z)
	if not is_on_floor():
		velocity.y -= _gravedad * delta
	move_and_slide()

	var mirada := deseada
	if estado == Estado.ASOMADO and enemigo != null:
		mirada = enemigo.global_position - global_position
	if mirada.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-mirada.x, -mirada.z), minf(1.0, 12.0 * delta))
