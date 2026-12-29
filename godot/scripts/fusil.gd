class_name Fusil
extends Node3D
## Fusil del jugador: munición, cerrojo, recarga y animación por código. El origen del nodo está en
## la línea de mira, así que al apuntar basta con centrarlo delante de la cámara.

## En APARTADO se baja para dejar una mano libre, como al lanzar una granada.
enum Estado { LISTO, CERROJO, RECARGA, APARTADO }

const POSE_CADERA := Vector3(0.15, -0.13, -0.4)
const POSE_APUNTADO := Vector3(0.0, 0.0, -0.46)
const GIRO_PALANCA := deg_to_rad(90.0)
const RECORRIDO_CERROJO := 0.095
const SEGUNDOS_APARTADO := 0.9
## Recorrido del peine al recargar: desde fuera de la vista hasta encima de la abertura.
const PEINE_FUERA := Vector3(0.1655, -0.16, 0.135)
const PEINE_ENCIMA := Vector3(0.0055, 0.09, 0.007)
const PEINE_DENTRO := Vector3(0.0055, 0.0, -0.005)
## Cuánto bajan los cartuchos al entrar en el depósito.
const BAJADA_CARTUCHOS := 0.042

@export var arma: Arma

var estado := Estado.LISTO
var municion := 0
var reserva := 0
## 0 en la cadera, 1 con la mira alineada.
var apuntado := 0.0
## Fuera de la vista mientras las manos hacen otra cosa.
var ocupado := false

var _progreso := 0.0
var _retroceso := 0.0
var _fase_paso := 0.0
var _guardado := 0.0

@onready var boca: Marker3D = $Boca
@onready var _cerrojo: Node3D = $Cerrojo
@onready var _peine: Node3D = $Peine
@onready var _cartuchos: Node3D = $Peine/Cartuchos
@onready var _manos: Manos = $Manos
@onready var _giro_palanca_inicial: float = _cerrojo.rotation.z


func _ready() -> void:
	municion = arma.capacidad
	reserva = arma.reserva
	_animar(0.0)


## Gasta un cartucho si puede disparar. Sin munición, empieza a recargar.
func disparar() -> bool:
	if estado != Estado.LISTO or ocupado:
		return false
	if municion == 0:
		recargar()
		return false
	municion -= 1
	_retroceso = 1.0
	_empezar(Estado.CERROJO)
	return true


func recargar() -> bool:
	if estado != Estado.LISTO or ocupado or municion == arma.capacidad or reserva == 0:
		return false
	_empezar(Estado.RECARGA)
	return true


func apartar() -> bool:
	if estado != Estado.LISTO or ocupado:
		return false
	_empezar(Estado.APARTADO)
	return true


## Lo guarda hasta que se ponga «ocupado» a false. Devuelve si está guardado.
func ocupar() -> bool:
	ocupado = ocupado or estado == Estado.LISTO
	return ocupado


## Desvío actual de la bala, en grados.
func dispersion() -> float:
	return lerpf(arma.dispersion_cadera, arma.dispersion_apuntado, apuntado)


func actualizar(delta: float, quiere_apuntar: bool, velocidad: float) -> void:
	var objetivo := 1.0 if quiere_apuntar and not ocupado and estado != Estado.RECARGA and estado != Estado.APARTADO else 0.0
	apuntado = move_toward(apuntado, objetivo, delta / arma.segundos_apuntar)
	_retroceso = move_toward(_retroceso, 0.0, delta * 5.0)
	_fase_paso += velocidad * delta * 2.2
	_guardado = move_toward(_guardado, 1.0 if ocupado else 0.0, delta * 4.0)

	match estado:
		Estado.CERROJO:
			_avanzar(delta / arma.segundos_entre_disparos, 0.3, 0.72)
			if _progreso >= 1.0:
				estado = Estado.LISTO
				if municion == 0:
					recargar()
		Estado.RECARGA:
			var antes := _progreso
			_avanzar(delta / arma.segundos_recarga, 0.2, 0.75)
			if antes < 0.6 and _progreso >= 0.6:
				var cartuchos := mini(arma.capacidad - municion, reserva)
				municion += cartuchos
				reserva -= cartuchos
			if _progreso >= 1.0:
				estado = Estado.LISTO
		Estado.APARTADO:
			_progreso = minf(1.0, _progreso + delta / SEGUNDOS_APARTADO)
			if _progreso >= 1.0:
				estado = Estado.LISTO
	_animar(velocidad)


func _empezar(nuevo: Estado) -> void:
	estado = nuevo
	_progreso = 0.0


## Avanza la acción en curso y hace sonar el cerrojo al abrirse y al cerrarse.
func _avanzar(paso: float, abrir: float, cerrar: float) -> void:
	var antes := _progreso
	_progreso = minf(1.0, _progreso + paso)
	if antes < abrir and _progreso >= abrir:
		Sonidos.reproducir(self, Sonidos.CERROJO_ABRIR, global_position)
	if antes < cerrar and _progreso >= cerrar:
		Sonidos.reproducir(self, Sonidos.CERROJO_CERRAR, global_position)


func _animar(velocidad: float) -> void:
	var palanca := 0.0
	var corredera := 0.0
	var manejo := 0.0
	var bajado := 0.0
	var apartado := 0.0
	_peine.visible = false
	match estado:
		Estado.CERROJO:
			palanca = _tramo(0.22, 0.32) - _tramo(0.72, 0.82)
			corredera = _tramo(0.32, 0.5) - _tramo(0.54, 0.72)
			manejo = _tramo(0.12, 0.3) - _tramo(0.8, 1.0)
		Estado.RECARGA:
			palanca = _tramo(0.14, 0.2) - _tramo(0.8, 0.86)
			corredera = _tramo(0.2, 0.28) - _tramo(0.7, 0.8)
			bajado = _tramo(0.0, 0.15) - _tramo(0.85, 1.0)
			# La mano trae el peine y lo apoya en la guía; los cartuchos bajan y el cerrojo lo expulsa.
			_peine.visible = _progreso > 0.32 and _progreso < 0.78
			var salto := clampf((_progreso - 0.71) / 0.07, 0.0, 1.0)
			_peine.position = PEINE_FUERA.lerp(PEINE_ENCIMA, _tramo(0.32, 0.43)).lerp(PEINE_DENTRO, _tramo(0.43, 0.5)) + Vector3(0.12, 0.12, 0.05) * salto
			_peine.rotation.z = -salto * 3.0
			_cartuchos.visible = salto == 0.0
			_cartuchos.position.y = -BAJADA_CARTUCHOS * _tramo(0.53, 0.62)
		Estado.APARTADO:
			apartado = _tramo(0.0, 0.3) - _tramo(0.6, 1.0)

	_cerrojo.rotation.z = _giro_palanca_inicial + palanca * GIRO_PALANCA
	_cerrojo.position.z = corredera * RECORRIDO_CERROJO

	var mira := smoothstep(0.0, 1.0, apuntado)
	var pose := POSE_CADERA.lerp(POSE_APUNTADO, mira)
	var balanceo := clampf(velocidad / 4.0, 0.0, 1.0) * lerpf(0.008, 0.0015, mira)
	pose += Vector3(sin(_fase_paso) * balanceo, -absf(cos(_fase_paso)) * balanceo, 0.0)
	pose += Vector3(0.0, 0.01, 0.07) * _retroceso
	# Desde la cadera se adelanta para que se vea la mano en el cerrojo; apuntando apenas se mueve.
	pose += Vector3(-0.02, 0.02, -0.08).lerp(Vector3(0.0, -0.04, -0.03), mira) * manejo + Vector3(-0.03, -0.02, 0.0) * bajado
	pose += Vector3(0.05, -0.16, 0.08) * apartado + Vector3(0.1, -0.6, 0.1) * smoothstep(0.0, 1.0, _guardado)
	position = pose
	rotation_degrees = Vector3(
		_retroceso * 3.0 + manejo * 2.0 + bajado * 14.0 - apartado * 16.0,
		lerpf(1.5, 0.0, mira),
		manejo * 8.0 + bajado * 22.0)
	_manos.animar(self, _progreso, _cerrojo, _peine.position + _cartuchos.position * 0.4)


## Avance de 0 a 1 entre dos momentos de la acción en curso.
func _tramo(desde: float, hasta: float) -> float:
	return smoothstep(desde, hasta, _progreso)
