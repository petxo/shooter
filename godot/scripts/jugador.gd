class_name Jugador
extends CharacterBody3D
## Jugador en primera persona. Medidas en metros; -Z es la dirección de avance hacia el enemigo.

signal enemigo_alcanzado

const CAPA_ESCENARIO := 1
const CAPA_ENEMIGOS := 4
const GRANADA := preload("res://escenas/granada.tscn")
## Desde que se pulsa la tecla hasta que la granada sale de la mano.
const SEGUNDOS_LANZAR := 0.35
const ALTURA_CAIDA := -10.0
enum Postura { DE_PIE, AGACHADO, TUMBADO }
## Alturas del cuerpo, de los ojos y del punto al que apuntan los enemigos, según la postura.
## Tumbado, el cuerpo es una esfera: no puede medir menos que el doble del radio de su cápsula.
const CUERPO: Array[float] = [1.76, 1.1, 0.84]
const OJOS: Array[float] = [1.52, 0.92, 0.36]
const BLANCO: Array[float] = [Soldado.ALTURA_APUNTADO, Soldado.ALTURA_AGACHADO, 0.3]
## Posturas por segundo: tumbarse cuesta más que agacharse.
const RAPIDEZ_AGACHARSE := 6.0
const RAPIDEZ_TUMBARSE := 2.5

@export var velocidad := 4.3
@export var aceleracion := 20.0
@export var aceleracion_aire := 2.0
@export var impulso_salto := 4.2
## Fracción de la velocidad normal al andar agachado.
@export var velocidad_agachado := 0.45
## Lo mismo, arrastrándose.
@export var velocidad_tumbado := 0.2
## Grados de giro por píxel de ratón.
@export var sensibilidad_raton := 0.12
@export var granadas := 4
@export var velocidad_granada := 12.0
## Impulso extra hacia arriba, para que mirando al frente describa un arco.
@export var elevacion_granada := 3.0

## La pedida con la tecla; el cuerpo tarda un poco en llegar a ella.
var postura := Postura.DE_PIE

var _gravedad: float = ProjectSettings.get_setting("physics/3d/default_gravity")
## La ametralladora que maneja, o null. Mientras tanto no anda ni usa el fusil.
var montura: Hotchkiss

## La postura en la que está el cuerpo, que va detrás de la pedida: 0 de pie, 1 agachado, 2 tumbado.
var _postura := 0.0
var _espera_granada := 0.0
## Dónde estaba al coger la ametralladora.
var _sitio_a_pie := Vector3.ZERO
var _temblor := 0.0
var _fase_temblor := 0.0

@onready var camara: Camera3D = $Camara
@onready var fusil: Fusil = $Camara/Fusil
@onready var salud: Salud = $Salud
@onready var _colision: CollisionShape3D = $Colision
@onready var _campo_vision: float = camara.fov


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	salud.agotada.connect(fusil.hide)
	salud.herido.connect(func() -> void:
		temblar(0.3)
		Sonidos.reproducir(self, Sonidos.IMPACTO_CUERPO, camara.global_position, -4.0))


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# El primer clic tras pulsar Escape solo recupera el ratón, no dispara.
		if evento is InputEventMouseButton and evento.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if not salud.esta_vivo():
		return
	if evento is InputEventMouseMotion:
		# Con aumento, el ratón gira menos para que apuntar resulte igual de controlable.
		var grados := sensibilidad_raton * camara.fov / _campo_vision
		girar(-evento.relative.x * grados, -evento.relative.y * grados)
	elif evento.is_action_pressed("disparar"):
		disparar()
	elif evento.is_action_pressed("recargar"):
		fusil.recargar()
	elif evento.is_action_pressed("granada"):
		lanzar_granada()


func _process(delta: float) -> void:
	# Mueve solo la imagen, no el nodo: el temblor no desvía los disparos.
	_temblor = move_toward(_temblor, 0.0, delta * 1.1)
	_fase_temblor += delta * 38.0
	var fuerza := _temblor * _temblor
	camara.h_offset = sin(_fase_temblor) * 0.05 * fuerza
	camara.v_offset = sin(_fase_temblor * 1.37 + 1.0) * 0.06 * fuerza
	camara.rotation.z = sin(_fase_temblor * 0.71) * 0.015 * fuerza


func _physics_process(delta: float) -> void:
	if montura != null and not salud.esta_vivo():
		montura.dejar()
	if montura != null:
		fusil.actualizar(delta, false, 0.0)
		_ajustar_postura(delta)
		# El campo de visión sigue al arma; al soltarla, la cámara vuelve a su sitio.
		var arma_fija := montura.arma
		montura.manejar(delta)
		camara.fov = lerpf(_campo_vision, arma_fija.campo_vision_apuntado, smoothstep(0.0, 1.0, montura.apuntado)) if montura != null else _campo_vision
		return
	var apunta := salud.esta_vivo() and Input.is_action_pressed("apuntar")
	fusil.actualizar(delta, apunta, Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0)
	camara.fov = lerpf(_campo_vision, fusil.arma.campo_vision_apuntado, smoothstep(0.0, 1.0, fusil.apuntado))

	if salud.esta_vivo() and Input.is_action_just_pressed("agacharse"):
		cambiar_postura()
	_ajustar_postura(delta)
	if _espera_granada > 0.0 and salud.esta_vivo():
		_espera_granada -= delta
		if _espera_granada <= 0.0:
			_soltar_granada()

	var entrada := Vector2.ZERO
	if salud.esta_vivo():
		entrada = Input.get_vector("izquierda", "derecha", "avanzar", "retroceder")
		if is_on_floor() and Input.is_action_just_pressed("saltar"):
			# Desde el suelo, la misma tecla levanta; para saltar hay que estar de pie.
			if postura == Postura.DE_PIE:
				velocity.y = impulso_salto
			else:
				_levantarse()

	var deseada := basis * Vector3(entrada.x, 0.0, entrada.y) * velocidad * lerpf(1.0, fusil.arma.velocidad_apuntando, fusil.apuntado) \
		* _segun_postura([1.0, velocidad_agachado, velocidad_tumbado], _postura)
	var paso := (aceleracion if is_on_floor() else aceleracion_aire) * delta
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(deseada, paso)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= _gravedad * delta
	move_and_slide()

	if global_position.y < ALTURA_CAIDA:
		salud.recibir_dano(salud.maxima)
		set_physics_process(false)


func punto_apuntado() -> Vector3:
	return global_position + Vector3.UP * _segun_postura(BLANCO, _postura)


func posicion_boca() -> Vector3:
	return fusil.boca.global_position


## Lo piden los soldados a cualquier rival al que disparan; al jugador ya le avisan las trazadoras.
func llamar_atencion(_quien: Node3D) -> void:
	pass


func _ajustar_postura(delta: float) -> void:
	var tumbandose := _postura > 1.0 or (_postura == 1.0 and postura == Postura.TUMBADO)
	_postura = move_toward(_postura, postura, delta * (RAPIDEZ_TUMBARSE if tumbandose else RAPIDEZ_AGACHARSE))
	var suave := floorf(_postura) + smoothstep(0.0, 1.0, fposmod(_postura, 1.0))
	camara.position.y = _segun_postura(OJOS, suave)
	var alto := _segun_postura(CUERPO, suave)
	_colision.shape.height = alto
	_colision.position.y = alto * 0.5


## De pie, agachado, tumbado y otra vez de pie.
func cambiar_postura() -> void:
	match postura:
		Postura.DE_PIE: postura = Postura.AGACHADO
		Postura.AGACHADO: postura = Postura.TUMBADO
		Postura.TUMBADO: _levantarse()


## Hasta donde deje el techo: bajo algo bajo se queda agachado o sigue tumbado.
func _levantarse() -> void:
	for nueva: Postura in [Postura.DE_PIE, Postura.AGACHADO]:
		if nueva < postura and _cabe(nueva):
			postura = nueva
			return


func _cabe(nueva: Postura) -> bool:
	var alto: float = _colision.shape.height
	var cabeza := SphereShape3D.new()
	# Algo más estrecha que el cuerpo, para que no cuente la pared a la que se arrima.
	cabeza.radius = _colision.shape.radius - 0.06
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = cabeza
	consulta.collision_mask = CAPA_ESCENARIO
	consulta.transform.origin = global_position + Vector3.UP * (alto - _colision.shape.radius)
	consulta.motion = Vector3.UP * maxf(0.0, CUERPO[nueva] - alto)
	return get_world_3d().direct_space_state.cast_motion(consulta)[0] >= 1.0


## Valor intermedio entre los de las tres posturas.
func _segun_postura(valores: Array[float], cual: float) -> float:
	var desde := mini(int(cual), Postura.AGACHADO)
	return lerpf(valores[desde], valores[desde + 1], cual - desde)


## Sacude la cámara. La fuerza va de 0 a 1.
func temblar(fuerza: float) -> void:
	_temblor = maxf(_temblor, fuerza)


## Gira la vista, en grados. Positivo es izquierda y arriba.
func girar(horizontal: float, vertical: float) -> void:
	if montura != null:
		montura.girar(horizontal, vertical)
		return
	rotate_y(deg_to_rad(horizontal))
	camara.rotation_degrees.x = clampf(camara.rotation_degrees.x + vertical, -89.0, 89.0)


## Dispara si el fusil está listo. Devuelve si ha habido disparo.
func disparar() -> bool:
	if not salud.esta_vivo() or not fusil.disparar():
		return false

	var arma := fusil.arma
	var boca := fusil.boca.global_position
	tirar(arma, boca, fusil.dispersion())
	Sonidos.reproducir(get_parent(), Sonidos.DISPARO_FUSIL, boca)
	girar(randf_range(-arma.retroceso_lateral, arma.retroceso_lateral), arma.retroceso_vertical)
	return true


## Una bala hacia donde mira la cámara, con ese desvío máximo en grados; lo que se ve sale de «boca».
func tirar(arma: Arma, boca: Vector3, dispersion: float) -> void:
	var origen := camara.global_position
	var fin := origen + _direccion_disparo(dispersion) * arma.alcance
	var consulta := PhysicsRayQueryParameters3D.create(origen, fin, CAPA_ESCENARIO | CAPA_ENEMIGOS)
	var impacto := get_world_3d().direct_space_state.intersect_ray(consulta)
	var mundo := get_parent()

	if impacto:
		fin = impacto.position
		var salud_objetivo := Salud.de(impacto.collider)
		if salud_objetivo == null:
			Efectos.impacto_escenario(mundo, impacto)
		else:
			Efectos.impacto_cuerpo(mundo, fin, impacto.normal)
			enemigo_alcanzado.emit()
			var es_soldado: bool = impacto.collider is Soldado
			Sonidos.reproducir(mundo, Sonidos.IMPACTO_CUERPO if es_soldado else Sonidos.IMPACTO_METAL, fin, 4.0)
			var dano := arma.dano
			if es_soldado and impacto.collider.es_cabeza(fin):
				dano = roundi(dano * arma.multiplicador_cabeza)
			salud_objetivo.recibir_dano(dano)
		if impacto.collider.has_method("llamar_atencion"):
			impacto.collider.llamar_atencion(self)

	# A quemarropa la boca puede quedar más allá del impacto: sin trazadora.
	if origen.distance_to(fin) > origen.distance_to(boca) + 0.5:
		Efectos.trazadora(mundo, boca, fin, Color(1.0, 0.9, 0.6), 0.006)
	Efectos.disparo(mundo, boca, origen.direction_to(fin))


## Pasa a manejar una ametralladora fija, de pie y con el fusil guardado.
func montar(cual: Hotchkiss) -> void:
	montura = cual
	postura = Postura.DE_PIE
	velocity = Vector3.ZERO
	_sitio_a_pie = global_position
	fusil.ocupado = true


## Vuelve a donde estaba, mirando hacia el mismo sitio.
func desmontar() -> void:
	var alza := camara.global_rotation.x
	montura = null
	global_position = _sitio_a_pie
	camara.position = Vector3(0.0, camara.position.y, 0.0)
	camara.rotation = Vector3(alza, 0.0, 0.0)
	fusil.ocupado = false


## Empieza el lanzamiento si quedan granadas y el fusil está listo. Devuelve si lo ha hecho.
func lanzar_granada() -> bool:
	if not salud.esta_vivo() or granadas == 0 or not fusil.apartar():
		return false
	granadas -= 1
	_espera_granada = SEGUNDOS_LANZAR
	# El chasquido del seguro.
	Sonidos.reproducir(self, Sonidos.CERROJO_ABRIR, camara.global_position, -4.0)
	return true


func _soltar_granada() -> void:
	var mano := camara.global_transform * Vector3(-0.2, 0.05, -0.45)
	# Pegado a una pared, la mano quedaría al otro lado.
	if not Vision.libre(self, camara.global_position, mano):
		mano = camara.global_position
	var granada: Granada = GRANADA.instantiate()
	granada.al_estallar = func(hiere: bool) -> void:
		if hiere:
			enemigo_alcanzado.emit()
	get_parent().add_child(granada)
	granada.global_position = mano
	granada.linear_velocity = velocidad_lanzamiento()
	granada.angular_velocity = camara.global_basis.x * -9.0


func velocidad_lanzamiento() -> Vector3:
	return -camara.global_basis.z * velocidad_granada + Vector3.UP * elevacion_granada + Vector3(velocity.x, 0.0, velocity.z) * 0.5


## Dirección de la vista, desviada al azar hasta esos grados.
func _direccion_disparo(dispersion: float) -> Vector3:
	var frente := -camara.global_basis.z
	var desvio := deg_to_rad(dispersion) * sqrt(randf())
	return frente.rotated(camara.global_basis.x, desvio).rotated(frente, randf() * TAU)
