class_name Ametralladora
extends StaticBody3D
## Posición enemiga: dispara ráfagas imprecisas al aliado visible más cercano. Quien le dispara
## atrae su fuego unos segundos, aunque se esconda: ese es el momento de flanquearla.

const GRUPO := "enemigos"
const GRUPO_OBJETIVOS := "aliados"
const CAPA_ESCENARIO := 1

@export var alcance := 22.0
@export var espera_inicial := 1.5
@export var segundos_entre_disparos := 0.25
@export var dano := 3
@export_range(0.0, 1.0) var probabilidad_acierto := 0.4
## Desvío máximo de las balas que fallan, en metros.
@export var dispersion := 1.2
## Altura del cuerpo del objetivo a la que apunta, desde los pies.
@export var altura_apuntado := 1.43
## Tiempo que sigue pendiente de quien le ha disparado.
@export var segundos_atencion := 2.0

var _amenaza: Node3D
var _atencion := 0.0
var _ultimo_punto := Vector3.ZERO

@onready var salud: Salud = $Salud
@onready var _boca: Marker3D = $Boca
@onready var _espera := espera_inicial


func _ready() -> void:
	add_to_group(GRUPO)
	salud.agotada.connect(queue_free)


func _physics_process(delta: float) -> void:
	_atencion = maxf(0.0, _atencion - delta)
	_espera -= delta
	if _espera <= 0.0:
		_espera += segundos_entre_disparos
		_disparar()


func posicion_boca() -> Vector3:
	return _boca.global_position


func llamar_atencion(quien: Node3D) -> void:
	_amenaza = quien
	_atencion = segundos_atencion
	_ultimo_punto = _punto_apuntado(quien)


func ve_a(objetivo: Node3D) -> bool:
	var destino := _punto_apuntado(objetivo)
	if posicion_boca().distance_to(destino) > alcance:
		return false
	# Solo se consulta la capa del escenario: cualquier impacto es una cobertura.
	return _obstaculo_hasta(destino).is_empty()


func _obstaculo_hasta(destino: Vector3) -> Dictionary:
	var consulta := PhysicsRayQueryParameters3D.create(posicion_boca(), destino, CAPA_ESCENARIO)
	return get_world_3d().direct_space_state.intersect_ray(consulta)


func _punto_apuntado(objetivo: Node3D) -> Vector3:
	return objetivo.global_position + Vector3.UP * altura_apuntado


func _aliado_visible() -> Node3D:
	var elegido: Node3D = null
	var menor := INF
	for aliado: Node3D in get_tree().get_nodes_in_group(GRUPO_OBJETIVOS):
		var distancia := global_position.distance_to(aliado.global_position)
		if distancia < menor and Salud.de(aliado).esta_vivo() and ve_a(aliado):
			elegido = aliado
			menor = distancia
	return elegido


func _disparar() -> void:
	var objetivo: Node3D = null
	if _atencion > 0.0 and is_instance_valid(_amenaza) and Salud.de(_amenaza).esta_vivo():
		if ve_a(_amenaza):
			objetivo = _amenaza
	else:
		_atencion = 0.0
		objetivo = _aliado_visible()
		if objetivo == null:
			return
	if objetivo != null:
		_ultimo_punto = _punto_apuntado(objetivo)

	# Sin objetivo a la vista pero con atención, sigue batiendo el último punto donde lo vio.
	var fin := _ultimo_punto
	if objetivo != null and randf() < probabilidad_acierto:
		Salud.de(objetivo).recibir_dano(dano)
	else:
		var desvio := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		fin += desvio * dispersion
	var obstaculo := _obstaculo_hasta(fin)
	if obstaculo:
		fin = obstaculo.position
	Efectos.trazadora(get_parent(), posicion_boca(), fin, Color(1.0, 0.55, 0.15), 0.03)
