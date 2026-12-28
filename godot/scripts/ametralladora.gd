class_name Ametralladora
extends StaticBody3D
## Posición enemiga: dispara ráfagas imprecisas al aliado visible más cercano. Quien le dispara
## atrae su fuego unos segundos, aunque se esconda: ese es el momento de flanquearla.

const GRUPO_RIVAL := "aliados"

@export var alcance := 22.0
## El origen está en el centro del cuerpo, no en la base.
@export var altura_base := 0.85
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
@onready var _figura: Figura = $Figura
@onready var _espera := espera_inicial


func _ready() -> void:
	_figura.apuntado = 0.3
	_figura.postura = 0.08
	salud.agotada.connect(_caer)


func _physics_process(delta: float) -> void:
	_atencion = maxf(0.0, _atencion - delta)
	_girar(delta)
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


func _girar(delta: float) -> void:
	if _ultimo_punto == Vector3.ZERO:
		return
	var hacia := _ultimo_punto - global_position
	_figura.global_rotation.y = lerp_angle(_figura.global_rotation.y, atan2(-hacia.x, -hacia.z), minf(1.0, 8.0 * delta))


## El tirador cae y el arma se queda; la posición deja de existir para el juego.
func _caer() -> void:
	_figura.reparent(get_parent())
	_figura.caer()
	queue_free()


## Lo mismo, pero ya ocurrido: se vuelve a un punto de control posterior.
func retirar() -> void:
	_figura.reparent(get_parent())
	_figura.yacer()
	queue_free()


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
	var origen := posicion_boca()
	var fin := _ultimo_punto
	if objetivo != null and randf() < probabilidad_acierto:
		objetivo.salud.recibir_dano(dano)
	else:
		# La bala perdida sigue su camino hasta dar con algo.
		var desvio := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		fin = origen + origen.direction_to(fin + desvio * dispersion) * alcance * 1.5
		var impacto := Vision.obstaculo(self, origen, fin)
		if impacto:
			fin = impacto.position
			Efectos.impacto_escenario(get_parent(), impacto)
		if objetivo is Jugador:
			Sonidos.silbido(get_parent(), origen, fin, objetivo.camara.global_position)
	# La línea de tiro sale del centro; lo que se ve, de la boca del arma.
	origen = _figura.boca()
	_figura.disparar()
	Efectos.trazadora(get_parent(), origen, fin, Color(1.0, 0.55, 0.15), 0.03)
	Efectos.disparo(get_parent(), origen, origen.direction_to(fin))
	Sonidos.reproducir(get_parent(), Sonidos.DISPARO_AMETRALLADORA, origen)
