@tool
class_name Figurante
extends StaticBody3D
## Soldado de ambiente: ocupa sitio, pero no combate ni forma parte de ningún bando. Reacciona a
## lo que le ordena Ofensiva: se encoge con las explosiones y, si está apuntando, cubre el ataque.

@export_range(0.0, 1.0) var postura := 0.0
@export_range(0.0, 1.0) var apuntado := 0.0
## Altura sobre el suelo, para subirlo a un banco de tiro.
@export var altura_base := 0.0

var _a_cubierto := 0.0
var _fuego := 0.0
var _espera_disparo := 0.0

@onready var _figura: Figura = $Figura


func _enter_tree() -> void:
	add_to_group(Terreno.GRUPO_APOYADOS)


func _ready() -> void:
	_figura.postura = postura
	_figura.apuntado = apuntado
	_figura.pisa_terreno = is_zero_approx(altura_base)
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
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


func _disparar() -> void:
	var boca := _figura.boca()
	# Algo alto, por encima de quien ya está en tierra de nadie.
	var direccion := (-global_basis.z + Vector3(randf_range(-0.05, 0.05), 0.05, 0.0)).normalized()
	_figura.disparar()
	Efectos.disparo(get_parent(), boca, direccion)
	Efectos.trazadora(get_parent(), boca, boca + direccion * 40.0, Color(1.0, 0.9, 0.6), 0.015)
	Sonidos.reproducir(get_parent(), Sonidos.DISPARO_FUSIL, boca)
