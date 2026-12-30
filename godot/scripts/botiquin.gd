@tool
class_name Botiquin
extends ObjetoUsable
## Botiquín de campaña: cura una vez y desaparece. Va suelto en el suelo, donde se apoya solo, o
## encima de un Cajon, como hijo suyo. Vuelve a estar al reintentar.

const LONA := Color(0.72, 0.68, 0.56)
## Verde y no roja: la cruz roja es un emblema protegido que los juegos no pueden usar.
const CRUZ := Color(0.06, 0.3, 0.12)
const CUERO := Color(0.23, 0.13, 0.07)
const TAMANO := Vector3(0.38, 0.2, 0.26)

@export var salud := 60

var gastado := false


func _ready() -> void:
	_construir()
	if not get_parent() is Obstaculo:
		global_position = Terreno.suelo(self, global_position)
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	super()


## Con la salud completa no se ofrece, para no gastarlo en balde.
func puede_usarse() -> bool:
	return not gastado and super() and jugador.salud.actual < jugador.salud.maxima


func accion() -> String:
	return "curarte"


func _usar() -> void:
	gastado = true
	hide()
	jugador.salud.curar(salud)
	Sonidos.reproducir(get_parent(), Sonidos.VENDA, global_position, 2.0)


## Maletín de lona con dos correas y la cruz en la tapa y en los dos lados largos.
func _construir() -> void:
	var piezas: Array[Transform3D] = [
		Formas.colocar(Vector3(0.0, TAMANO.y * 0.36, 0.0), Vector3.ZERO, Vector3(TAMANO.x, TAMANO.y * 0.72, TAMANO.z)),
		Formas.colocar(Vector3(0.0, TAMANO.y * 0.87, 0.0), Vector3.ZERO, Vector3(TAMANO.x + 0.014, TAMANO.y * 0.26, TAMANO.z + 0.014)),
	]
	var colores := PackedColorArray([LONA.darkened(0.12), LONA])
	for lado: float in [-1.0, 1.0]:
		piezas.append(Formas.colocar(Vector3(lado * 0.135, TAMANO.y * 0.5, 0.0), Vector3.ZERO, Vector3(0.03, TAMANO.y + 0.012, TAMANO.z + 0.026)))
		colores.append(CUERO)
	for barra: Vector2 in [Vector2(0.15, 0.05), Vector2(0.05, 0.15)]:
		piezas.append(Formas.colocar(Vector3(0.0, TAMANO.y, 0.0), Vector3.ZERO, Vector3(barra.x, 0.008, barra.y)))
		colores.append(CRUZ)
		piezas.append(Formas.colocar(Vector3(0.0, TAMANO.y * 0.5, 0.0), Vector3.ZERO, Vector3(barra.x * 0.8, barra.y * 0.8, TAMANO.z + 0.022)))
		colores.append(CRUZ)
	add_child(Formas.lote(Formas.bloque(), piezas, colores, Formas.Relieve.TELA, -1.0), false, Node.INTERNAL_MODE_FRONT)
