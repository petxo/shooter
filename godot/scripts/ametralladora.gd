class_name Ametralladora
extends StaticBody3D
## Posición enemiga: dispara ráfagas imprecisas al aliado visible más cercano. Quien le dispara
## atrae su fuego unos segundos, aunque se esconda: ese es el momento de flanquearla.

const GRUPO_RIVAL := "aliados"

@export var alcance := 22.0
@export var espera_inicial := 1.5
@export var segundos_entre_disparos := 0.25
@export var dano := 3
@export_range(0.0, 1.0) var probabilidad_acierto := 0.4
## Desvío máximo de las balas que fallan, en metros.
@export var dispersion := 1.2
## Tiempo que sigue pendiente de quien le ha disparado.
@export var segundos_atencion := 2.0

var _amenaza: Node3D
var _atencion := 0.0
var _ultimo_punto := Vector3.ZERO

@onready var salud: Salud = $Salud
@onready var _boca: Marker3D = $Boca
@onready var _espera := espera_inicial


func _ready() -> void:
	salud.agotada.connect(queue_free)


func _physics_process(delta: float) -> void:
	_atencion = maxf(0.0, _atencion - delta)
	_espera -= delta
	if _espera <= 0.0:
		_espera += segundos_entre_disparos
		_disparar()


func punto_apuntado() -> Vector3:
	return posicion_boca()


func posicion_boca() -> Vector3:
	return _boca.global_position


func llamar_atencion(quien: Node3D) -> void:
	_amenaza = quien
	_atencion = segundos_atencion
	_ultimo_punto = quien.punto_apuntado()


func ve_a(objetivo: Node3D) -> bool:
	var destino: Vector3 = objetivo.punto_apuntado()
	return posicion_boca().distance_to(destino) <= alcance and Vision.libre(self, posicion_boca(), destino)


func _aliado_visible() -> Node3D:
	var elegido: Node3D = null
	var menor := INF
	for aliado: Node3D in get_tree().get_nodes_in_group(GRUPO_RIVAL):
		var distancia := global_position.distance_to(aliado.global_position)
		if distancia < menor and aliado.salud.esta_vivo() and ve_a(aliado):
			elegido = aliado
			menor = distancia
	return elegido


func _disparar() -> void:
	var objetivo: Node3D = null
	if _atencion > 0.0 and is_instance_valid(_amenaza) and _amenaza.salud.esta_vivo():
		if ve_a(_amenaza):
			objetivo = _amenaza
	else:
		_atencion = 0.0
		objetivo = _aliado_visible()
		if objetivo == null:
			return
	if objetivo != null:
		_ultimo_punto = objetivo.punto_apuntado()

	# Sin objetivo a la vista pero con atención, sigue batiendo el último punto donde lo vio.
	var fin := _ultimo_punto
	if objetivo != null and randf() < probabilidad_acierto:
		objetivo.salud.recibir_dano(dano)
	else:
		var desvio := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		fin += desvio * dispersion
	var obstaculo := Vision.obstaculo(self, posicion_boca(), fin)
	if obstaculo:
		fin = obstaculo.position
	Efectos.trazadora(get_parent(), posicion_boca(), fin, Color(1.0, 0.55, 0.15), 0.03)
