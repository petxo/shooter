extends Control
## Interfaz dibujada por código: mira, munición, salud, objetivo y controles.

const DURACION_DANO := 0.15
const DURACION_IMPACTO := 0.3
const CONTROLES := "WASD mover | Clic izq. disparar | Clic der. apuntar | R recargar | G granada | Ctrl agacharse | Espacio saltar | Intro reiniciar | Esc soltar ratón"

@export var nivel: Nivel
@export var jugador: Jugador

var _aviso_dano := 0.0
var _aviso_impacto := 0.0


func _ready() -> void:
	jugador.salud.herido.connect(func() -> void: _aviso_dano = DURACION_DANO)
	jugador.enemigo_alcanzado.connect(func() -> void: _aviso_impacto = DURACION_IMPACTO)


func _process(delta: float) -> void:
	_aviso_dano -= delta
	_aviso_impacto -= delta
	queue_redraw()


func texto_objetivo() -> String:
	if not jugador.salud.esta_vivo():
		return "Has caído. Pulsa Intro para volver a intentarlo."
	if nivel.objetivo_cumplido:
		return "Objetivo cumplido: trinchera tomada."
	if nivel.en_trinchera():
		return nivel.ofensiva.objetivo()
	if nivel.ametralladora_en_pie():
		return "Objetivo: flanquea y elimina la ametralladora. Enemigos en pie: %d" % nivel.enemigos_en_pie()
	return "Objetivo: toma la trinchera enemiga. Enemigos en pie: %d" % nivel.enemigos_en_pie()


func texto_municion() -> String:
	var fusil := jugador.fusil
	if fusil.estado == Fusil.Estado.RECARGA:
		return "Recargando…"
	if fusil.municion == 0 and fusil.reserva == 0:
		return "Sin munición"
	return "BALAS: %d / %d" % [fusil.municion, fusil.reserva]


func _draw() -> void:
	var centro := size * 0.5
	if _aviso_dano > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.0, 0.0, 0.25))

	# Al apuntar, la mira es la del propio fusil.
	if jugador.fusil.apuntado < 0.5:
		draw_line(centro - Vector2(7, 0), centro + Vector2(7, 0), Color.WHITE, 1.0)
		draw_line(centro - Vector2(0, 7), centro + Vector2(0, 7), Color.WHITE, 1.0)

	if _aviso_impacto > 0.0:
		for esquina: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_line(centro + esquina * 16.0, centro + esquina * 9.0, Color(1.0, 0.2, 0.1), 2.0)

	_texto(Vector2(30, 40), texto_objetivo(), 20)
	_texto(Vector2(30, 65), CONTROLES, 15)
	_subtitulo(nivel.ofensiva.subtitulo)
	_texto(Vector2(30, size.y - 35), "SALUD: %d" % jugador.salud.actual, 24)
	_texto(Vector2(size.x - 210, size.y - 35), texto_municion(), 24)
	_texto(Vector2(size.x - 210, size.y - 65), "GRANADAS: %d" % jugador.granadas, 18)


func _subtitulo(texto: String) -> void:
	if texto.is_empty():
		return
	var ancho := get_theme_default_font().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	_texto(Vector2((size.x - ancho) * 0.5, size.y - 90), texto, 22)


func _texto(posicion: Vector2, texto: String, tamano: int) -> void:
	var fuente := get_theme_default_font()
	draw_string_outline(fuente, posicion, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, 5, Color(0, 0, 0, 0.7))
	draw_string(fuente, posicion, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano)
