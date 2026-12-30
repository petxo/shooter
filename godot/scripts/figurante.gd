@tool
class_name Figurante
extends StaticBody3D
## Soldado de ambiente: ocupa sitio, pero no combate ni forma parte de ningún bando. Reacciona a
## lo que le ordena Ofensiva: se encoge con las explosiones y, si está apuntando, cubre el ataque.

const VELOCIDAD_MARCHA := 3.4

@export_range(0.0, 1.0) var postura := 0.0
@export_range(0.0, 1.0) var apuntado := 0.0
## Altura sobre el suelo, para subirlo a un banco de tiro.
@export var altura_base := 0.0

var _a_cubierto := 0.0
var _fuego := 0.0
var _espera_disparo := 0.0
## Lo que le queda por andar.
var _camino := PackedVector3Array()
var _giro_final := 0.0

@onready var _figura: Figura = $Figura


func _enter_tree() -> void:
	add_to_group(Terreno.GRUPO_APOYADOS)


func _ready() -> void:
	_figura.postura = postura
	_figura.apuntado = apuntado
	_figura.pisa_terreno = is_zero_approx(altura_base)
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	if en_marcha():
		_andar(delta)
	_a_cubierto -= delta
	_fuego -= delta
	var encogido := _a_cubierto > 0.0
	_figura.postura = move_toward(_figura.postura, maxf(postura, 0.8) if encogido else postura, delta * 3.5)
	_figura.apuntado = move_toward(_figura.apuntado, 0.0 if encogido else apuntado, delta * 3.0)
	if _fuego > 0.0 and not encogido and _figura.apuntado >= 1.0:
		_espera_disparo -= delta
		if _espera_disparo <= 0.0:
			_espera_disparo = randf_range(1.8, 3.6)
			_disparar()


func cubrirse(segundos: float) -> void:
	_a_cubierto = segundos


## Fuego de apoyo hacia las líneas enemigas. Solo es visual.
func abrir_fuego(segundos: float) -> void:
	_fuego = segundos
	_espera_disparo = randf_range(0.4, 1.6)


func silbar() -> void:
	_a_cubierto = 0.0
	_figura.silbar()


func en_marcha() -> bool:
	return not _camino.is_empty()


## Recorre el camino desde su primer punto y acaba mirando hacia donde se colocó en el editor.
## Mientras anda no choca: podría dejar encajado al jugador.
func marchar(camino: PackedVector3Array) -> void:
	if camino.size() < 2:
		return
	_giro_final = rotation.y
	global_position = Terreno.suelo(self, camino[0])
	_camino = camino.slice(1)
	$Colision.disabled = true


func _andar(delta: float) -> void:
	var falta := _camino[0] - global_position
	falta.y = 0.0
	if falta.length() < 0.3:
		_camino.remove_at(0)
		if not en_marcha():
			_figura.velocidad = Vector3.ZERO
			$Colision.disabled = false
			create_tween().tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, _giro_final), 0.5)
		return
	var direccion := falta.normalized()
	_figura.velocidad = direccion * VELOCIDAD_MARCHA
	global_position = Terreno.suelo(self, global_position + _figura.velocidad * delta)
	rotation.y = lerp_angle(rotation.y, atan2(-direccion.x, -direccion.z), minf(1.0, 8.0 * delta))


func _disparar() -> void:
	var boca := _figura.boca()
	# Algo alto, por encima de quien ya está en tierra de nadie.
	var direccion := (-global_basis.z + Vector3(randf_range(-0.05, 0.05), 0.05, 0.0)).normalized()
	_figura.disparar()
	Efectos.disparo(get_parent(), boca, direccion)
	Efectos.trazadora(get_parent(), boca, boca + direccion * 40.0, Color(1.0, 0.9, 0.6), 0.015)
	Sonidos.reproducir(get_parent(), Sonidos.DISPARO_FUSIL, boca)
