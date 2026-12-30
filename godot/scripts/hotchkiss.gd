class_name Hotchkiss
extends ObjetoUsable
## Ametralladora francesa que maneja el jugador: se coge manteniendo F y se deja pulsándola otra vez.
## Mientras la maneja, Jugador.montura apunta aquí: él no anda y es ella quien le coloca la cámara y
## dispara. Los peines, de 24, se cambian solos. Gira alrededor de los muñones (nodo Horquilla).

## Topes del giro a cada lado, y de subir y bajar, en grados. Más abajo daría en los sacos.
const GIRO := 75.0
const SUBIR := 14.0
const BAJAR := 12.0
## Los ojos respecto a los muñones: por encima del arma y en la línea de mira.
const OJOS := Vector3(0.0, 0.15, 0.78)
const OJOS_MIRA := Vector3(0.0, 0.0515, 0.6)
const PASO_CARTUCHO := 0.0165

@export var arma: Arma

## Solo se ofrece durante la defensa.
var disponible := false
var montada := false
var municion := 0
var reserva := 0
## 0 a 1 mientras cambia el peine.
var recarga := 0.0
## 0 por encima del arma, 1 con la mira alineada.
var apuntado := 0.0
## Desde que se coge.
var segundos_montada := 0.0

var _giro := 0.0
var _alza := 0.0
var _espera := 0.0
var _retroceso := 0.0
## Hay que soltar la tecla entre cogerla y dejarla.
var _tecla_soltada := true
var _vista_inicial := Transform3D.IDENTITY
var _orientacion_inicial := Vector2.ZERO
var _cartuchos: MultiMesh

@onready var _horquilla: Node3D = $Horquilla
@onready var _arma: Node3D = $Horquilla/Arma
@onready var _peine: Node3D = $Horquilla/Arma/Peine
@onready var _boca: Marker3D = $Horquilla/Arma/Boca
@onready var _sitio_peine: Vector3 = _peine.position


func _ready() -> void:
	super()
	municion = arma.capacidad
	reserva = arma.reserva
	_cartuchos = MultiMesh.new()
	_cartuchos.transform_format = MultiMesh.TRANSFORM_3D
	_cartuchos.mesh = preload("res://modelos/hotchkiss/cartucho.obj")
	_cartuchos.instance_count = arma.capacidad
	for i in arma.capacidad:
		_cartuchos.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3((i - (arma.capacidad - 1) * 0.5) * PASO_CARTUCHO, 0.0, 0.0)))
	var fila := MultiMeshInstance3D.new()
	fila.multimesh = _cartuchos
	fila.material_override = $Tripode.get_surface_override_material(0)
	_peine.add_child(fila)
	_animar()


## Solo desde detrás.
func puede_usarse() -> bool:
	return disponible and not montada and _tecla_soltada and super() and to_local(jugador.global_position).z > 0.0


func accion() -> String:
	return "manejar la ametralladora"


func _physics_process(delta: float) -> void:
	if not Input.is_action_pressed("usar"):
		_tecla_soltada = true
	if not montada:
		super(delta)


func _usar() -> void:
	montada = true
	_tecla_soltada = false
	segundos_montada = 0.0
	apuntado = 0.0
	_vista_inicial = jugador.camara.global_transform
	_orientacion_inicial = Vector2(_giro, _alza)
	var mira := global_basis.inverse() * -jugador.camara.global_basis.z
	_giro = clampf(rad_to_deg(atan2(-mira.x, -mira.z)), -GIRO, GIRO)
	_alza = clampf(rad_to_deg(asin(clampf(mira.y, -1.0, 1.0))), -BAJAR, SUBIR)
	jugador.montar(self)


func dejar() -> void:
	montada = false
	_tecla_soltada = false
	jugador.desmontar()


## En grados. Positivo es izquierda y arriba.
func girar(horizontal: float, vertical: float) -> void:
	_giro = clampf(_giro + horizontal, -GIRO, GIRO)
	_alza = clampf(_alza + vertical, -BAJAR, SUBIR)


## Lo llama el jugador en cada paso mientras la maneja.
func manejar(delta: float) -> void:
	if _tecla_soltada and Input.is_action_pressed("usar"):
		dejar()
		return
	segundos_montada += delta
	apuntado = move_toward(apuntado, 1.0 if Input.is_action_pressed("apuntar") else 0.0, delta / arma.segundos_apuntar)
	_espera = maxf(0.0, _espera - delta)
	_retroceso = move_toward(_retroceso, 0.0, delta * 14.0)
	if municion == 0:
		_recargar(delta)
	elif Input.is_action_pressed("disparar") and _espera <= 0.0 and segundos_montada > 0.3:
		_disparar()
	_animar()
	_colocar_jugador()


func texto_municion() -> String:
	if municion == 0:
		return "Sin munición" if reserva == 0 else "Otro peine…"
	return "PEINE: %d / %d" % [municion, reserva]


func _recargar(delta: float) -> void:
	if reserva == 0:
		return
	var antes := recarga
	recarga += delta / arma.segundos_recarga
	if antes < 0.12 and recarga >= 0.12:
		Sonidos.reproducir(self, Sonidos.CERROJO_ABRIR, _peine.global_position)
	if antes < 0.85 and recarga >= 0.85:
		Sonidos.reproducir(self, Sonidos.CERROJO_CERRAR, _peine.global_position)
	if recarga >= 1.0:
		recarga = 0.0
		municion = mini(arma.capacidad, reserva)
		reserva -= municion


func _disparar() -> void:
	# Se suma para no perder cadencia con el redondeo de los pasos de física.
	_espera += arma.segundos_entre_disparos
	municion -= 1
	_retroceso = 1.0
	jugador.tirar(arma, _boca.global_position, lerpf(arma.dispersion_cadera, arma.dispersion_apuntado, apuntado))
	Sonidos.reproducir(get_parent(), Sonidos.DISPARO_AMETRALLADORA, _boca.global_position)
	jugador.temblar(0.22)
	girar(randf_range(-arma.retroceso_lateral, arma.retroceso_lateral), randf_range(-0.4, 1.0) * arma.retroceso_vertical)


func _entrada() -> float:
	return smoothstep(0.0, 0.3, segundos_montada)


func _animar() -> void:
	var entrada := _entrada()
	_horquilla.rotation_degrees.y = lerpf(_orientacion_inicial.x, _giro, entrada)
	_arma.rotation_degrees.x = lerpf(_orientacion_inicial.y, _alza, entrada)
	_arma.position = _arma.basis.z * 0.006 * _retroceso
	# El peine entra por la izquierda y avanza un hueco con cada disparo; vacío, cae por la derecha.
	var largo := arma.capacidad * PASO_CARTUCHO
	var x := 0.5 - float(municion) / arma.capacidad
	var y := 0.0
	var dentro := smoothstep(0.35, 0.8, recarga)
	_peine.visible = true
	if municion == 0 and recarga < 0.3:
		x += recarga * 2.5
		y = -recarga * recarga * 5.0
		_peine.visible = recarga < 0.28 and not (reserva == 0 and segundos_montada > 0.0)
	elif municion == 0:
		x = lerpf(-1.4, -0.5, dentro)
		y = lerpf(-0.12, 0.0, dentro)
	_peine.position = _sitio_peine + Vector3(x * largo, y, 0.0)
	_cartuchos.visible_instance_count = arma.capacidad if municion == 0 and recarga >= 0.3 else municion


## De pie detrás del arma: gira con ella alrededor de los muñones.
func _colocar_jugador() -> void:
	var sitio := _horquilla.global_position + _horquilla.global_basis.z * OJOS.z
	jugador.global_position = Vector3(sitio.x, jugador.global_position.y, sitio.z)
	jugador.global_rotation = Vector3(0.0, _horquilla.global_rotation.y, 0.0)
	var giro := global_basis.orthonormalized() * Basis(Vector3.UP, deg_to_rad(_giro)) * Basis(Vector3.RIGHT, deg_to_rad(_alza))
	var ojos := _horquilla.global_position + giro * OJOS.lerp(OJOS_MIRA, smoothstep(0.0, 1.0, apuntado))
	jugador.camara.global_transform = _vista_inicial.interpolate_with(Transform3D(giro, ojos), _entrada())
