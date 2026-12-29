class_name Ofensiva
extends Node
## Comienzo de la misión: bombardeo sobre las líneas enemigas, silencio y silbato que ordena el
## ataque. No hace daño a nadie. Si el jugador sale antes de tiempo, la orden se adelanta; y al
## reintentar la misión, la espera es corta.

enum Fase { BOMBARDEO, SILENCIO, ATAQUE }

@export var jugador: Jugador
@export var companero: Companero
@export var artilleria: Artilleria
@export var reunion: Marker3D
@export var oficial: Figurante
## Nodo cuyos hijos son los soldados de ambiente.
@export var tropa: Node3D

@export_group("Duraciones")
@export var segundos_bombardeo := 22.0
@export var segundos_bombardeo_repetido := 4.0
@export var segundos_silencio := 3.5
@export var segundos_fuego_apoyo := 14.0

@export_group("Proyectiles")
@export var espera_minima := 0.5
@export var espera_maxima := 1.3
## Uno de cada tantos cae cerca de la trinchera: la respuesta enemiga.
@export var uno_cercano_de_cada := 5

## Se conserva al reiniciar la escena.
static var ya_vista := false

var fase := Fase.BOMBARDEO
var subtitulo := ""

var _queda := 0.0
var _espera := 1.0
var _caidos := 0
var _queda_subtitulo := 0.0


func _ready() -> void:
	companero.orden_recibida = false
	_queda = segundos_bombardeo_repetido if ya_vista else segundos_bombardeo
	decir("Oficial: ¡A cubierto! Nadie sale hasta que suene el silbato.", 5.0)


func _physics_process(delta: float) -> void:
	_queda_subtitulo -= delta
	if _queda_subtitulo <= 0.0:
		subtitulo = ""
	if fase == Fase.ATAQUE:
		return
	# Ya está en la rampa: no se le hace esperar.
	if jugador.global_position.z < reunion.global_position.z - 2.4:
		atacar()
		return
	_queda -= delta
	if fase == Fase.BOMBARDEO:
		_bombardear(delta)
		if _queda <= 0.0:
			_callar()
	elif _queda <= 0.0:
		atacar()


func objetivo() -> String:
	if fase == Fase.ATAQUE:
		return "Objetivo: sigue a tu compañero y sal de la trinchera."
	return "Objetivo: ve con tu compañero y espera la orden de ataque."


func atacar() -> void:
	if fase == Fase.ATAQUE:
		return
	fase = Fase.ATAQUE
	ya_vista = true
	artilleria.activa = true
	companero.orden_recibida = true
	decir("Oficial: ¡Adelante! ¡A la granja!", 4.0)
	oficial.silbar()
	var origen := oficial.global_position + Vector3.UP * 1.5
	Sonidos.reproducir(self, Sonidos.SILBATO, origen, 4.0)
	# Otros oficiales repiten la orden a lo largo de la línea.
	var eco := create_tween()
	for lejos: float in [-24.0, 26.0]:
		eco.tween_interval(0.45)
		eco.tween_callback(func() -> void:
			Sonidos.reproducir(self, Sonidos.SILBATO, origen + Vector3(lejos, 0.0, 0.0), -5.0))
	for soldado: Figurante in tropa.get_children():
		soldado.abrir_fuego(segundos_fuego_apoyo)


## Pasa directamente al ataque, sin silbato ni fuego de apoyo: se vuelve a un punto de control.
func omitir() -> void:
	fase = Fase.ATAQUE
	artilleria.activa = true
	companero.orden_recibida = true
	subtitulo = ""


func _callar() -> void:
	fase = Fase.SILENCIO
	_queda = segundos_silencio
	artilleria.activa = false
	decir("Oficial: Han callado los cañones… ¡Preparados!", segundos_silencio)


func _bombardear(delta: float) -> void:
	_espera -= delta
	# Los últimos se dejan caer antes del silencio.
	if _espera > 0.0 or _queda < Artilleria.SEGUNDOS_CAIDA:
		return
	_espera = randf_range(espera_minima, espera_maxima)
	_caidos += 1
	var lado := 1.0 if randf() < 0.5 else -1.0
	if _caidos % uno_cercano_de_cada != 0:
		# A los lados y detrás de las posiciones enemigas, lo bastante cerca para verse en la niebla.
		var lateral := randf_range(12.0, 24.0) if randf() < 0.7 else randf_range(0.0, 12.0)
		var fondo := randf_range(-36.0, -14.0) if lateral >= 12.0 else randf_range(-43.0, -38.0)
		artilleria.lanzar(Vector3(lado * lateral, 0.0, fondo), 0.3, 1.7)
		return
	# Delante, a los lados del camino de salida, o detrás de la trinchera.
	var z := randf_range(-9.0, -3.0) if randf() < 0.65 else randf_range(17.0, 21.0)
	artilleria.lanzar(Vector3(lado * randf_range(6.0, 17.0), 0.0, z), 0.8, 1.0, _al_caer_cerca)


func _al_caer_cerca() -> void:
	for soldado: Figurante in tropa.get_children():
		soldado.cubrirse(randf_range(1.2, 2.2))
	if jugador.global_position.y < -1.0:
		Efectos.lluvia_tierra(self, jugador.camara.global_position + Vector3(0.0, 1.6, 0.0))


func decir(texto: String, segundos: float) -> void:
	subtitulo = texto
	_queda_subtitulo = segundos
