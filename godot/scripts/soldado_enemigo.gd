class_name SoldadoEnemigo
extends Soldado
## Defiende los alrededores del sitio donde se coloca en el nivel. Si lo flanquean, cambia de
## cobertura; si no le queda ninguna, planta cara al descubierto. Quien defiende una trinchera no
## sale de ella, ni entra quien está fuera, salvo que Flanqueo lo mande a rodear al jugador: entonces
## pasa a defender el sitio al que llega. Con avanzar_contra() ataca en vez de defender: salta de
## cobertura en cobertura hacia alguien y, si no le quedan y no lo ve, va a buscarlo.

const GRANADA := preload("res://escenas/granada_palo.tscn")
const DESNIVEL_MAXIMO := 0.4

## Distancia máxima a su puesto inicial a la que acepta moverse.
@export var radio_defensa := 9.0
## Está a otra cosa: no combate hasta que lo atacan o alguien lo pone a false (véase Bateria).
@export var en_espera := false

@export_group("Avance")
## Lo que aguanta en cada cobertura antes de saltar a la siguiente; varía un 30 %.
@export var segundos_por_salto := 8.0
@export var salto_minimo := 2.0
## Cuántos de su bando pueden ir a la vez a buscar al jugador al descubierto.
@export var asaltantes_maximos := 2

@export_group("Granadas")
@export var granadas := 0
## Tiempo que el jugador tiene que pasar a su alcance antes de que le lance una.
@export var segundos_antes_de_lanzar := 4.0
## Pausa de todo el bando tras un lanzamiento.
@export var segundos_entre_granadas := 9.0
@export var lanzamiento_minimo := 7.0
@export var lanzamiento_maximo := 15.0
@export var error_lanzamiento := 1.2

## Más mecha y menos daño que las del jugador: tiene que dar tiempo a escapar.
const MECHA := 4.5
const DANO := 90
const ALTURA_MANO := 1.85
## No flanquea desde más cerca que esto, ni pasa tan cerca por el camino.
const FLANQUEO_MINIMO := 5.0
## Mientras avanza puede cambiar a otra cobertura que esté así de cerca de la elegida.
const RADIO_AVANCE := 6.0

var _lanzando := 0.0
var _impulso := Vector3.ZERO
## Mientras flanquea, el jugador: no se distrae con otros.
var _flanqueado: Node3D
## Contra quien avanza, o null si defiende su puesto.
var _objetivo: Node3D
var _asalta := false
var _espera_salto := 0.0

@onready var _espera_granada := segundos_antes_de_lanzar
@onready var _puesto := global_position


func _ready() -> void:
	super()
	salud.herido.connect(func() -> void: en_espera = false)


func llamar_atencion(quien: Node3D) -> void:
	en_espera = false
	super(quien)


func _physics_process(delta: float) -> void:
	if _lanzando > 0.0:
		_lanzando -= delta
		if _lanzando <= 0.0:
			_soltar_granada()
		_ajustar_postura(delta)
		_mover(delta)
		# Encarado, pero con el fusil bajo: lo sujeta con una sola mano.
		_figura.apuntado = maxf(0.0, _figura.apuntado - 8.0 * delta)
		return
	super(delta)
	if _objetivo != null:
		_avanzar(delta)
	if granadas > 0 and _tiene_blanco_para_granada():
		_espera_granada -= delta
		if _espera_granada <= 0.0 and not _empezar_lanzamiento():
			_espera_granada = 0.5


## Al jugador, a distancia, cuando no lo ve y no hay compañeros cerca de él.
func _tiene_blanco_para_granada() -> bool:
	if not _rival is Jugador or not _esta_en_pie(_rival) or (estado != Estado.CUBIERTO and estado != Estado.SIN_COBERTURA):
		return false
	var distancia := global_position.distance_to(_rival.global_position)
	return distancia > lanzamiento_minimo and distancia < lanzamiento_maximo and not ve_a(_rival)


func _empezar_lanzamiento() -> bool:
	if not get_tree().get_nodes_in_group(Granada.GRUPO).is_empty():
		return false
	var blanco := _rival.global_position
	for otro: Node3D in get_tree().get_nodes_in_group("enemigos"):
		if otro.salud.esta_vivo() and otro.global_position.distance_to(blanco) < 5.0:
			return false
	blanco = Terreno.suelo(self, blanco + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf() * error_lanzamiento)
	var mano := global_position + Vector3.UP * ALTURA_MANO
	for inclinacion: float in [55.0, 68.0, 42.0]:
		_impulso = Granada.impulso(mano, blanco, inclinacion)
		if _impulso != Vector3.ZERO and Granada.arco_libre(self, mano, blanco, _impulso):
			granadas -= 1
			_lanzando = Figura.SEGUNDOS_ARMAR_BRAZO
			_agente.target_position = global_position
			_figura.lanzar()
			Sonidos.reproducir(get_parent(), Sonidos.CERROJO_ABRIR, mano, 2.0)
			for otro: Node in get_tree().get_nodes_in_group("enemigos"):
				if otro is SoldadoEnemigo:
					otro.aplazar_granada(segundos_entre_granadas)
			return true
	return false


## No lanzará antes de ese tiempo.
func aplazar_granada(segundos: float) -> void:
	_espera_granada = maxf(_espera_granada, segundos)


func _soltar_granada() -> void:
	var granada: Granada = GRANADA.instantiate()
	granada.enemiga = true
	granada.segundos_mecha = MECHA
	granada.dano = DANO
	get_parent().add_child(granada)
	granada.global_position = global_position + Vector3.UP * ALTURA_MANO
	granada.linear_velocity = _impulso
	granada.angular_velocity = global_basis.x * -9.0


func avanzar_contra(quien: Node3D) -> void:
	en_espera = false
	_objetivo = quien
	_espera_salto = randf_range(0.0, 1.5)


func asalta() -> bool:
	return _asalta and salud.esta_vivo()


## Deja su cobertura por otra más cercana al objetivo.
func _avanzar(delta: float) -> void:
	_espera_salto -= delta
	if _asalta or _esta_en_pie(_flanqueado) or not _esta_en_pie(_objetivo) or not _esta_en_pie(_rival):
		return
	if estado == Estado.SIN_COBERTURA:
		_espera_salto = minf(_espera_salto, 1.0)
	elif estado != Estado.CUBIERTO:
		return
	if _espera_salto > 0.0:
		return
	_espera_salto = segundos_por_salto * randf_range(0.7, 1.3)
	var siguiente := _cobertura_mas_cerca()
	if siguiente != null:
		_puesto = siguiente.global_position
		_ocupar(siguiente)
	elif not _puede_ver_a(_objetivo):
		var asaltantes := get_tree().get_nodes_in_group("enemigos").filter(
			func(otro: Node) -> bool: return otro is SoldadoEnemigo and otro.asalta()).size()
		_asalta = asaltantes < asaltantes_maximos


## La primera que encuentra en dirección al objetivo; mejor si desde ella se le puede disparar.
func _cobertura_mas_cerca() -> PuntoCobertura:
	var blanco: Vector3 = _objetivo.punto_apuntado()
	var limite := global_position.distance_to(_objetivo.global_position) - salto_minimo
	var antes := _puesto
	var mejor: PuntoCobertura = null
	var menor := INF
	for punto: PuntoCobertura in get_tree().get_nodes_in_group(PuntoCobertura.GRUPO):
		if punto.global_position.distance_to(_objetivo.global_position) > limite:
			continue
		var coste := global_position.distance_to(punto.global_position)
		if coste >= menor:
			continue
		_puesto = punto.global_position
		if not punto.protege_de(blanco) or not _sirve(punto):
			continue
		if not punto.asomo_hacia(blanco, arma.alcance).is_finite():
			coste += 5.0
		if coste < menor:
			mejor = punto
			menor = coste
	_puesto = antes
	return mejor


## Desde donde está, o asomándose. Agachado tras una cobertura baja no se ve a nadie.
func _puede_ver_a(quien: Node3D) -> bool:
	return ve_a(quien) or (_cobertura != null and _cobertura.asomo_hacia(quien.punto_apuntado(), arma.alcance).is_finite())


func puede_flanquear() -> bool:
	return salud.esta_vivo() and estado == Estado.CUBIERTO and _lanzando <= 0.0


## Un sitio desde el que se ve a «quien» al asomarse. Puede que no proteja de él.
func sirve_para_flanquear(punto: PuntoCobertura, quien: Node3D) -> bool:
	var blanco: Vector3 = quien.punto_apuntado()
	return punto != _cobertura and punto.libre_para(self) \
		and punto.global_position.distance_to(quien.global_position) > FLANQUEO_MINIMO \
		and punto.asomo_hacia(blanco, arma.alcance).is_finite() \
		and not Granada.amenaza(self, punto.global_position)


func flanquear(punto: PuntoCobertura, quien: Node3D) -> void:
	_flanqueado = quien
	_rival = quien
	_puesto = punto.global_position
	_ocupar(punto)


func destino_flanqueo() -> Vector3:
	return _puesto


## Está en su sitio, pero lleva un rato sin poder asomarse a ver a nadie.
func ha_perdido_de_vista() -> bool:
	return estado == Estado.CUBIERTO and _sin_vista > 2.0


func dejar_flanqueo() -> void:
	_flanqueado = null


## Al sitio desde el que flanquea se arriesga a ir aunque no lo proteja del todo.
func _sirve(punto: PuntoCobertura) -> bool:
	return super(punto) or (_esta_en_pie(_flanqueado) and punto == _cobertura and punto.libre_para(self)
		and not Granada.amenaza(self, punto.global_position))


func _elegir_rival() -> Node3D:
	if en_espera:
		return null
	return _flanqueado if _esta_en_pie(_flanqueado) else super()


func _punto_permitido(punto: PuntoCobertura) -> bool:
	if _objetivo != null:
		return not _asalta and _puesto.distance_to(punto.global_position) <= RADIO_AVANCE
	return _puesto.distance_to(punto.global_position) <= radio_defensa \
		and absf(punto.global_position.y - _puesto.y) < DESNIVEL_MAXIMO


func _encara_al_rival() -> bool:
	return estado == Estado.ASOMADO or _lanzando > 0.0 or (estado == Estado.SIN_COBERTURA and ve_a(_rival))


func _actuar_sin_cobertura() -> void:
	_agente.target_position = global_position
	if _asalta and _esta_en_pie(_objetivo) and not ve_a(_objetivo):
		_agente.target_position = _objetivo.global_position
		# Al encontrarlo todavía tiene que apuntar.
		_espera = maxf(_espera, segundos_apuntar)
	if _rival != null and _espera <= 0.0 and ve_a(_rival):
		_disparar()
