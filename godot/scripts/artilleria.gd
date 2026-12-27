class_name Artilleria
extends Node3D
## Bombardeo de fondo: fogonazos en el horizonte cuyo trueno llega más tarde y, de vez en cuando,
## un proyectil que cae fuera de la zona de juego y sacude la cámara. No hace daño.

const VELOCIDAD_SONIDO := 340.0
## Desde que se oye venir un proyectil hasta que cae.
const SEGUNDOS_CAIDA := 1.3

@export var jugador: Jugador
@export var activa := true

@export_group("Horizonte")
@export var segundos_lejano_minimo := 2.5
@export var segundos_lejano_maximo := 7.0
@export var distancia_horizonte := 110.0

@export_group("Proyectiles cercanos")
@export var segundos_cercano_minimo := 11.0
@export var segundos_cercano_maximo := 22.0
## Franja a los lados del mapa donde caen, en metros desde el centro.
@export var lateral_minimo := 20.0
@export var lateral_maximo := 34.0
@export var fondo_minimo := -45.0
@export var fondo_maximo := -8.0

var _espera_lejano := 1.5
var _espera_cercano := 7.0

@onready var _sonido_fondo: AudioStreamPlayer = $Fondo
@onready var _resplandor: MeshInstance3D = $Resplandor


func _ready() -> void:
	_resplandor.hide()
	_sonido_fondo.finished.connect(_sonido_fondo.play)
	_sonido_fondo.play()


func _physics_process(delta: float) -> void:
	if not activa:
		return
	_espera_lejano -= delta
	_espera_cercano -= delta
	if _espera_lejano <= 0.0:
		_espera_lejano = randf_range(segundos_lejano_minimo, segundos_lejano_maximo)
		disparo_lejano()
	if _espera_cercano <= 0.0:
		_espera_cercano = randf_range(segundos_cercano_minimo, segundos_cercano_maximo)
		proyectil_cercano()


func disparo_lejano() -> void:
	var angulo := randf_range(-0.7, 0.7)
	var punto := Vector3(sin(angulo) * distancia_horizonte, randf_range(1.0, 5.0), -cos(angulo) * distancia_horizonte)
	_resplandor.global_position = punto
	var material: StandardMaterial3D = _resplandor.material_override
	_resplandor.show()
	material.albedo_color.a = 0.9
	var destello := _resplandor.create_tween()
	destello.tween_property(material, "albedo_color:a", 0.25, 0.08)
	destello.tween_property(material, "albedo_color:a", 0.7, 0.05)
	destello.tween_property(material, "albedo_color:a", 0.0, 0.4)
	destello.tween_callback(_resplandor.hide)

	# Se acerca el sonido para que se oiga, pero conserva la dirección y el retraso reales.
	var origen_sonido := punto.normalized() * 30.0
	var trueno := create_tween()
	trueno.tween_interval(distancia_horizonte / VELOCIDAD_SONIDO)
	trueno.tween_callback(func() -> void:
		Sonidos.reproducir(self, Sonidos.EXPLOSION_LEJANA, origen_sonido, randf_range(-4.0, 3.0)))


func proyectil_cercano() -> void:
	var lado := 1.0 if randf() < 0.5 else -1.0
	var punto := Vector3(lado * randf_range(lateral_minimo, lateral_maximo), 0.0, randf_range(fondo_minimo, fondo_maximo))
	punto = Terreno.suelo(self, punto)
	Efectos.explosion(self, punto)
	jugador.temblar(clampf(22.0 / jugador.global_position.distance_to(punto), 0.2, 1.0))


## Proyectil dirigido: se oye venir y luego estalla. «fuerza» es cuánto sacude la cámara.
func lanzar(punto: Vector3, fuerza: float, escala: float, al_caer := Callable()) -> void:
	punto = Terreno.suelo(self, punto)
	Sonidos.reproducir(self, Sonidos.CAIDA_PROYECTIL, punto + Vector3.UP * 12.0, -4.0)
	var caida := create_tween()
	caida.tween_interval(SEGUNDOS_CAIDA)
	caida.tween_callback(func() -> void:
		# No hace daño, así que tampoco debe estallar encima de alguien.
		if jugador.global_position.distance_to(punto) < 7.0:
			return
		Efectos.explosion(self, punto, escala)
		jugador.temblar(fuerza)
		if al_caer.is_valid():
			al_caer.call())
