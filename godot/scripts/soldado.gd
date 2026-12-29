class_name Soldado
extends CharacterBody3D
## Comportamiento común de los soldados: elegir rival, ir a una cobertura que proteja de él,
## asomarse a disparar y volver a esconderse. Cada bando concreta los métodos «virtuales» del final.
##
## Todo combatiente (soldados, ametralladora y jugador) está en el grupo de su bando, tiene un nodo
## Salud y ofrece punto_apuntado(), posicion_boca() y llamar_atencion().

enum Estado { SIN_COBERTURA, IR_A_COBERTURA, CUBIERTO, ASOMADO }

## Alturas desde los pies del punto al que se apunta, de pie y agachado.
const ALTURA_APUNTADO := 1.43
const ALTURA_AGACHADO := 0.75
const ALTURA_CABEZA := 1.4
const ALTURA_CUERPO := 1.7
## Fracción de la altura que conserva al agacharse.
const ESCALA_AGACHADO := 0.6
const SEGUNDOS_CAIDO := 10.0
const SEGUNDOS_ENTRE_DECISIONES := 0.25

@export var arma: Arma
@export var grupo_rival := "enemigos"
@export var velocidad := 4.0
@export var aceleracion := 25.0

@export_group("Coberturas")
@export var segundos_cubierto_minimo := 1.5
@export var segundos_cubierto_maximo := 3.0
## No elige coberturas más cerca que esto de su rival.
@export var distancia_minima_rival := 4.0
## Tiempo sin ver a nadie desde su cobertura antes de buscar otra con mejor vista.
@export var paciencia := 5.0

@export_group("Combate")
@export var disparos_por_asomo := 2
## Tiempo que tarda en apuntar al asomarse: el aviso para el jugador.
@export var segundos_apuntar := 0.8
## Probabilidad de acertar a bocajarro. Baja con la distancia y si el rival se mueve.
@export_range(0.0, 1.0) var punteria := 0.6
## Salud perdida en un mismo asomo que le hace volver a cubrirse.
@export var dano_tolerado := 12
@export var recuperacion_por_segundo := 0.0
## Tiempo que sigue pendiente de quien le ha disparado.
@export var segundos_atencion := 3.0

var estado := Estado.SIN_COBERTURA

var _rival: Node3D
var _amenaza: Node3D
var _atencion := 0.0
var _cobertura: PuntoCobertura
var _asomo := Vector3.ZERO
## 0 de pie, 1 agachado.
var _postura := 0.0
var _espera := 0.0
var _espera_decision := 0.0
var _sin_vista := 0.0
var _apuntando := false
var _disparos_pendientes := 0
var _salud_al_asomarse := 0
var _recuperacion := 0.0
var _gravedad: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var salud: Salud = $Salud
@onready var _agente: NavigationAgent3D = $Agente
@onready var _boca: Marker3D = $Boca
@onready var _figura: Figura = $Figura
@onready var _colision: CollisionShape3D = $Colision
@onready var _altura_boca: float = _boca.position.y


func _ready() -> void:
	salud.agotada.connect(_caer)
	salud.herido.connect(_figura.encajar_golpe)


func _physics_process(delta: float) -> void:
	# El mapa de navegación tarda unos instantes en estar listo al cargar el nivel.
	if NavigationServer3D.map_get_iteration_id(_agente.get_navigation_map()) == 0:
		return
	_espera = maxf(0.0, _espera - delta)
	_atencion = maxf(0.0, _atencion - delta)
	_espera_decision -= delta
	if _espera_decision <= 0.0 or not _esta_en_pie(_rival):
		_espera_decision = SEGUNDOS_ENTRE_DECISIONES
		_decidir()

	match estado:
		Estado.SIN_COBERTURA:
			_actuar_sin_cobertura()
		Estado.IR_A_COBERTURA:
			if _ha_llegado(_cobertura.global_position):
				estado = Estado.CUBIERTO
				_espera = randf_range(segundos_cubierto_minimo, segundos_cubierto_maximo)
		Estado.CUBIERTO:
			_recuperarse(delta)
			_intentar_asomarse(delta)
		Estado.ASOMADO:
			_combatir()
	_ajustar_postura(delta)
	_mover(delta)


func punto_apuntado() -> Vector3:
	return global_position + Vector3.UP * lerpf(ALTURA_APUNTADO, ALTURA_AGACHADO, _postura)


func posicion_boca() -> Vector3:
	return _boca.global_position


func es_cabeza(punto: Vector3) -> bool:
	return punto.y - global_position.y >= ALTURA_CABEZA * _escala()


func llamar_atencion(quien: Node3D) -> void:
	_amenaza = quien
	_atencion = segundos_atencion


func ve_a(objetivo: Node3D) -> bool:
	var ojos := punto_apuntado()
	var destino: Vector3 = objetivo.punto_apuntado()
	return ojos.distance_to(destino) <= arma.alcance and Vision.libre(self, ojos, destino)


# --- Decisiones ---

func _decidir() -> void:
	_rival = _elegir_rival()
	if _rival == null:
		_soltar_cobertura()
		estado = Estado.SIN_COBERTURA
		return
	if _cobertura != null and _sirve(_cobertura):
		return
	_ocupar(_mejor_cobertura(false))


func _elegir_rival() -> Node3D:
	if _atencion > 0.0 and _esta_en_pie(_amenaza):
		return _amenaza
	var elegido: Node3D = null
	var menor := INF
	for candidato: Node3D in get_tree().get_nodes_in_group(grupo_rival):
		if not _esta_en_pie(candidato):
			continue
		# A quien no ve lo trata como si estuviera más lejos.
		var distancia := global_position.distance_to(candidato.global_position)
		if not ve_a(candidato):
			distancia += 10.0
		if distancia < menor:
			elegido = candidato
			menor = distancia
	return elegido


## Recibe Variant porque un rival eliminado puede ser una instancia ya liberada.
func _esta_en_pie(quien: Variant) -> bool:
	return is_instance_valid(quien) and quien.salud.esta_vivo()


func _sirve(punto: PuntoCobertura) -> bool:
	return punto.libre_para(self) \
		and punto.global_position.distance_to(_rival.global_position) > distancia_minima_rival \
		and punto.protege_de(_rival.punto_apuntado()) \
		and not Granada.amenaza(self, punto.global_position) \
		and _punto_permitido(punto)


## La más cercana, penalizando las que otros rivales ven y las que no permiten disparar.
func _mejor_cobertura(exigir_vista: bool) -> PuntoCobertura:
	var mejor: PuntoCobertura = null
	var menor := INF
	for punto: PuntoCobertura in get_tree().get_nodes_in_group(PuntoCobertura.GRUPO):
		if not _sirve(punto):
			continue
		var coste := global_position.distance_to(punto.global_position)
		if not punto.asomo_hacia(_rival.punto_apuntado(), arma.alcance).is_finite():
			if exigir_vista:
				continue
			coste += 5.0
		for otro: Node3D in get_tree().get_nodes_in_group(grupo_rival):
			if otro != _rival and _esta_en_pie(otro) and not punto.protege_de(otro.punto_apuntado()):
				coste += 4.0
		if coste < menor:
			mejor = punto
			menor = coste
	return mejor


func _ocupar(punto: PuntoCobertura) -> void:
	_soltar_cobertura()
	_sin_vista = 0.0
	if punto == null:
		if estado != Estado.SIN_COBERTURA:
			estado = Estado.SIN_COBERTURA
			_espera = maxf(_espera, segundos_apuntar)
		return
	_cobertura = punto
	_cobertura.ocupante = self
	_volver_a_cobertura()


func _soltar_cobertura() -> void:
	if _cobertura != null and _cobertura.ocupante == self:
		_cobertura.ocupante = null
	_cobertura = null


# --- Combate ---

func _recuperarse(delta: float) -> void:
	_recuperacion += recuperacion_por_segundo * delta
	var puntos := int(_recuperacion)
	_recuperacion -= puntos
	salud.curar(puntos)


func _intentar_asomarse(delta: float) -> void:
	if _espera > 0.0:
		return
	_asomo = _cobertura.asomo_hacia(_rival.punto_apuntado(), arma.alcance)
	if _asomo.is_finite():
		estado = Estado.ASOMADO
		_sin_vista = 0.0
		_apuntando = false
		_disparos_pendientes = disparos_por_asomo
		_salud_al_asomarse = salud.actual
		_agente.target_position = _asomo
		return
	_sin_vista += delta
	if _sin_vista > paciencia:
		_sin_vista = 0.0
		var otra := _mejor_cobertura(true)
		if otra != null:
			_ocupar(otra)


func _combatir() -> void:
	if _salud_al_asomarse - salud.actual >= dano_tolerado:
		_volver_a_cobertura()
	elif not _apuntando:
		if _ha_llegado(_asomo):
			_apuntando = true
			_espera = segundos_apuntar
	elif _espera <= 0.0:
		if _disparos_pendientes == 0 or not ve_a(_rival):
			_volver_a_cobertura()
			return
		_disparar()
		_disparos_pendientes -= 1


func _volver_a_cobertura() -> void:
	estado = Estado.IR_A_COBERTURA
	_agente.target_position = _cobertura.global_position


func _disparar() -> void:
	_espera = arma.segundos_entre_disparos
	var origen := posicion_boca()
	var destino: Vector3 = _rival.punto_apuntado()
	var fin := destino
	if randf() < _probabilidad_acierto():
		_rival.salud.recibir_dano(arma.dano)
	else:
		# La bala pasa rozando por un lado y sigue hasta dar con algo.
		var lado := 1.0 if randf() < 0.5 else -1.0
		var desvio := origen.direction_to(destino).cross(Vector3.UP).normalized() * lado * randf_range(0.6, 1.1)
		fin = origen + origen.direction_to(destino + desvio) * arma.alcance
		var impacto := Vision.obstaculo(self, origen, fin)
		if impacto:
			fin = impacto.position
			Efectos.impacto_escenario(get_parent(), impacto)
		if _rival is Jugador:
			Sonidos.silbido(get_parent(), origen, fin, _rival.camara.global_position)
	Efectos.trazadora(get_parent(), origen, fin, Color(1.0, 0.9, 0.6), 0.015)
	_figura.disparar()
	Efectos.disparo(get_parent(), origen, origen.direction_to(fin))
	Sonidos.reproducir(get_parent(), Sonidos.DISPARO_FUSIL, origen)
	_rival.llamar_atencion(self)


func _probabilidad_acierto() -> float:
	var distancia := global_position.distance_to(_rival.global_position)
	var probabilidad := punteria * (1.0 - 0.6 * minf(1.0, distancia / arma.alcance))
	if _rival is CharacterBody3D and _rival.velocity.length() > 2.0:
		probabilidad *= 0.5
	return probabilidad


func _caer() -> void:
	_soltar_cobertura()
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	_figura.velocidad = Vector3.ZERO
	_figura.caer()
	get_tree().create_timer(SEGUNDOS_CAIDO, false, true).timeout.connect(queue_free)


# --- Movimiento ---

## Se agacha en las coberturas bajas y se pone de pie para disparar o desplazarse.
func _ajustar_postura(delta: float) -> void:
	_postura = move_toward(_postura, 1.0 if _quiere_agacharse() else 0.0, delta * 5.0)

	var escala := _escala()
	_boca.position.y = _altura_boca * escala
	_colision.shape.height = ALTURA_CUERPO * escala
	_colision.position.y = ALTURA_CUERPO * escala * 0.5


func _escala() -> float:
	return lerpf(1.0, ESCALA_AGACHADO, _postura)


func _ha_llegado(destino: Vector3) -> bool:
	return Vector2(destino.x - global_position.x, destino.z - global_position.z).length() < 0.4


func _mover(delta: float) -> void:
	var deseada := Vector3.ZERO
	if not _agente.is_navigation_finished():
		var hacia := _agente.get_next_path_position() - global_position
		hacia.y = 0.0
		deseada = hacia.normalized() * velocidad
	elif estado == Estado.ASOMADO or estado == Estado.IR_A_COBERTURA:
		# La navegación acaba a medio metro de las paredes, y a veces algo antes de su destino: lo que
		# falta, como subir al banco de tiro, se hace a pasos cortos.
		var destino := _asomo if estado == Estado.ASOMADO else _cobertura.global_position
		var falta := Vector3(destino.x - global_position.x, 0.0, destino.z - global_position.z)
		if falta.length() > 0.08 and falta.length() < 1.0:
			deseada = falta.limit_length(0.4) / 0.4 * velocidad * 0.5
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(deseada, aceleracion * delta)
	velocity = Vector3(horizontal.x, velocity.y, horizontal.z)
	if not is_on_floor():
		velocity.y -= _gravedad * delta
	move_and_slide()

	var encarado := _rival != null and _encara_al_rival()
	var mirada: Vector3 = _rival.global_position - global_position if encarado else deseada
	if mirada.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-mirada.x, -mirada.z), minf(1.0, 12.0 * delta))
	# El fusil bajo o en alto avisa de si va a disparar.
	_figura.apuntado = move_toward(_figura.apuntado, 1.0 if encarado else 0.0, 4.0 * delta)
	_figura.postura = _postura
	# Subido a un banco de tiro, los pies no siguen el terreno.
	_figura.pisa_terreno = global_position.y - Terreno.suelo(self, global_position).y < 0.25
	_figura.velocidad = velocity


# --- A concretar por cada bando ---

func _quiere_agacharse() -> bool:
	if _cobertura == null or not _cobertura.baja:
		return false
	return estado == Estado.CUBIERTO or (estado == Estado.IR_A_COBERTURA
		and global_position.distance_to(_cobertura.global_position) < 1.5)


func _encara_al_rival() -> bool:
	return estado == Estado.ASOMADO


func _punto_permitido(_punto: PuntoCobertura) -> bool:
	return true


func _actuar_sin_cobertura() -> void:
	pass
