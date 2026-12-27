class_name Jugador
extends CharacterBody3D
## Jugador en primera persona. Medidas en metros; -Z es la dirección de avance hacia el enemigo.

signal enemigo_alcanzado

const CAPA_ESCENARIO := 1
const CAPA_ENEMIGOS := 4
const ALTURA_CAIDA := -10.0

@export var arma: Arma
@export var velocidad := 4.3
@export var aceleracion := 20.0
@export var aceleracion_aire := 2.0
@export var impulso_salto := 4.2
## Grados de giro por píxel de ratón.
@export var sensibilidad_raton := 0.12

var _espera_cerrojo := 0.0
var _gravedad: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _sonido_disparo := Sonidos.disparo()
var _sonido_metal := Sonidos.metal()

@onready var camara: Camera3D = $Camara
@onready var boca: Marker3D = $Camara/Boca
@onready var salud: Salud = $Salud


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
		girar(-evento.relative.x * sensibilidad_raton, -evento.relative.y * sensibilidad_raton)
	elif evento.is_action_pressed("disparar"):
		disparar()


func _physics_process(delta: float) -> void:
	_espera_cerrojo = maxf(0.0, _espera_cerrojo - delta)

	var entrada := Vector2.ZERO
	if salud.esta_vivo():
		entrada = Input.get_vector("izquierda", "derecha", "avanzar", "retroceder")
		if is_on_floor() and Input.is_action_just_pressed("saltar"):
			velocity.y = impulso_salto

	var deseada := basis * Vector3(entrada.x, 0.0, entrada.y) * velocidad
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


## Gira la vista, en grados. Positivo es izquierda y arriba.
func girar(horizontal: float, vertical: float) -> void:
	rotate_y(deg_to_rad(horizontal))
	camara.rotation_degrees.x = clampf(camara.rotation_degrees.x + vertical, -89.0, 89.0)


## 0 justo después de disparar, 1 cuando el cerrojo vuelve a estar listo.
func fraccion_cerrojo() -> float:
	return 1.0 - _espera_cerrojo / arma.segundos_entre_disparos


## Dispara si el arma está lista. Devuelve si ha habido disparo.
func disparar() -> bool:
	if not salud.esta_vivo() or _espera_cerrojo > 0.0:
		return false
	_espera_cerrojo = arma.segundos_entre_disparos

	var origen := camara.global_position
	var fin := origen - camara.global_basis.z * arma.alcance
	var consulta := PhysicsRayQueryParameters3D.create(origen, fin, CAPA_ESCENARIO | CAPA_ENEMIGOS)
	var impacto := get_world_3d().direct_space_state.intersect_ray(consulta)
	var mundo := get_parent()

	if impacto:
		fin = impacto.position
		Efectos.marca_impacto(impacto.collider, fin, impacto.normal)
		var salud_objetivo := Salud.de(impacto.collider)
		if salud_objetivo:
			enemigo_alcanzado.emit()
			Sonidos.reproducir(mundo, _sonido_metal, fin)
			salud_objetivo.recibir_dano(arma.dano)
		if impacto.collider is Ametralladora:
			impacto.collider.llamar_atencion(self)

	Efectos.trazadora(mundo, boca.global_position, fin, Color(1.0, 0.9, 0.6), 0.006)
	Efectos.fogonazo(mundo, boca.global_position)
	Sonidos.reproducir(mundo, _sonido_disparo, boca.global_position)
	girar(randf_range(-arma.retroceso_lateral, arma.retroceso_lateral), arma.retroceso_vertical)
	return true
