extends Control
## Interfaz dibujada por código: mira, cerrojo, salud, objetivo y controles.

const DURACION_DANO := 0.15
const DURACION_IMPACTO := 0.3
const CONTROLES := "WASD mover | Ratón mirar | Clic izquierdo disparar | Espacio saltar | R reiniciar | Esc soltar ratón"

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
		return "Has caído. Pulsa R para volver a intentarlo."
	if nivel.objetivo_cumplido:
		return "Objetivo cumplido: posición neutralizada."
	return "Objetivo: flanquea la cobertura y elimina la ametralladora (2 impactos)."


func _draw() -> void:
	var centro := size * 0.5
	if _aviso_dano > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.0, 0.0, 0.25))

	draw_line(centro - Vector2(7, 0), centro + Vector2(7, 0), Color.WHITE, 1.0)
	draw_line(centro - Vector2(0, 7), centro + Vector2(0, 7), Color.WHITE, 1.0)

	if _aviso_impacto > 0.0:
		for esquina: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_line(centro + esquina * 16.0, centro + esquina * 9.0, Color(1.0, 0.2, 0.1), 2.0)

	# Barra del cerrojo, solo mientras el fusil no puede disparar.
	var cerrojo := jugador.fraccion_cerrojo()
	if cerrojo < 1.0:
		var barra := Rect2(centro + Vector2(-30, 24), Vector2(60, 4))
		draw_rect(barra, Color(0, 0, 0, 0.5))
		barra.size.x *= cerrojo
		draw_rect(barra, Color.WHITE)

	_texto(Vector2(30, 40), texto_objetivo(), 20)
	_texto(Vector2(30, 65), CONTROLES, 15)
	_texto(Vector2(30, size.y - 35), "SALUD: %d" % jugador.salud.actual, 24)


func _texto(posicion: Vector2, texto: String, tamano: int) -> void:
	var fuente := get_theme_default_font()
	draw_string_outline(fuente, posicion, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, 5, Color(0, 0, 0, 0.7))
	draw_string(fuente, posicion, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano)
