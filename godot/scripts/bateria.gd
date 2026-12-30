class_name Bateria
extends Node
## El cañón que hay que volar para abrir el camino a la granja, y los que lo sirven. Mientras no los atacan,
## disparan por encima de las trincheras y no combaten; se ponen a la defensiva cuando cae la
## trinchera, cuando el jugador se acerca o cuando hieren a alguno.

signal inutilizada

const CARGA := preload("res://escenas/carga.tscn")

@export var nivel: Nivel
@export var canon: Canon
@export var servidores: Array[SoldadoEnemigo]

@export_group("Carga")
@export var segundos_colocar := 3.0
@export var distancia_colocar := 3.0

@export_group("Cañonazos")
@export var segundos_entre_disparos_minimo := 7.0
@export var segundos_entre_disparos_maximo := 13.0
## El jugador más cerca que esto los pone en guardia.
@export var distancia_alerta := 14.0

## La carga ya puesta, hasta que estalla.
var carga: Granada
## 0 a 1 mientras se coloca.
var progreso := 0.0

var _en_guardia := false
var _espera := 5.0


func _physics_process(delta: float) -> void:
	if not _en_guardia and _los_atacan():
		_en_guardia = true
		for servidor: SoldadoEnemigo in _en_pie():
			servidor.en_espera = false
	_espera -= delta
	if _espera <= 0.0:
		_espera = randf_range(segundos_entre_disparos_minimo, segundos_entre_disparos_maximo)
		if not _en_guardia and not _en_pie().is_empty() and nivel.ofensiva.fase != Ofensiva.Fase.SILENCIO:
			canon.disparar()
			nivel.jugador.temblar(clampf(8.0 / distancia(), 0.0, 0.5))
	_colocar(delta)


## Metros del jugador al cañón.
func distancia() -> float:
	return nivel.jugador.global_position.distance_to(canon.global_position)


func puede_colocar() -> bool:
	return carga == null and not canon.destrozado and nivel.jugador.salud.esta_vivo() and distancia() < distancia_colocar


func _en_pie() -> Array:
	return servidores.filter(func(s: Variant) -> bool: return is_instance_valid(s) and s.salud.esta_vivo())


func _los_atacan() -> bool:
	if not nivel.punto_trinchera.pendiente() or _en_pie().size() < servidores.size():
		return true
	return _en_pie().any(func(s: SoldadoEnemigo) -> bool:
		return not s.en_espera or s.global_position.distance_to(nivel.jugador.global_position) < distancia_alerta)


## Hay que mantener la tecla: soltarla o alejarse empieza de cero.
func _colocar(delta: float) -> void:
	var fusil := nivel.jugador.fusil
	var coloca := puede_colocar() and Input.is_action_pressed("usar") and fusil.ocupar()
	if not coloca:
		if progreso > 0.0:
			progreso = 0.0
			fusil.ocupado = false
		return
	progreso += delta / segundos_colocar
	if progreso < 1.0:
		return
	progreso = 0.0
	fusil.ocupado = false
	carga = CARGA.instantiate()
	carga.al_estallar = func(_hiere: bool) -> void: _volar()
	nivel.add_child(carga)
	carga.global_position = canon.recamara()
	Sonidos.reproducir(nivel, Sonidos.CERROJO_CERRAR, canon.recamara(), 4.0)
	nivel.ofensiva.decir("¡Carga colocada! ¡Aléjate!", 4.0)


func _volar() -> void:
	dar_por_volado()
	inutilizada.emit()


## Lo deja como tras la explosión, sin avisar: se vuelve a un punto de control posterior.
func dar_por_volado() -> void:
	carga = null
	canon.destrozado = true
	var humo: Node3D = preload("res://escenas/humo.tscn").instantiate()
	nivel.add_child(humo)
	humo.global_position = canon.global_position
