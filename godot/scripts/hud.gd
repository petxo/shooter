extends Control
## Interfaz dibujada por código: mira, munición, salud, objetivo y controles.

const DURACION_DANO := 0.15
const DURACION_IMPACTO := 0.3
const SEGUNDOS_AVISO_MONTURA := 3.5
const CONTROLES := "WASD mover | Clic izq. disparar, der. apuntar | R recargar | G granada | F usar | Ctrl agacharse/tumbarse | Espacio saltar | Intro reintentar (Mayús: de cero) | Esc ratón"

## Las licencias de los modelos (modelos/*/LICENCIA.md) obligan a citarlos dentro del juego.
const CREDITOS := [
	"Fusil: \"FREE French Berthier Rifle WW1-WW2 Weapon\", de remidoes3d (sketchfab.com/remidoes3d), modificado. Licencia CC BY 4.0",
	"sketchfab.com/3d-models/free-french-berthier-rifle-ww1-ww2-weapon-0c9c743d81f647b6999571aec2e4c3d3 | creativecommons.org/licenses/by/4.0",
	"Fusil enemigo: \"Gewehr 98 (ww1)\", de Janovich (sketchfab.com/janovich3D), modificado. Licencia CC BY 4.0",
	"sketchfab.com/3d-models/gewehr-98-ww1-387295724d4d40c3867098e096a63318 | creativecommons.org/licenses/by/4.0",
	"Ametralladora: \"low-poly MG-08\", de D_U (sketchfab.com/DU1701), modificada. Licencia CC BY 4.0",
	"sketchfab.com/3d-models/low-poly-mg-08-9663a9148db14ed29155b69aaa16db10 | creativecommons.org/licenses/by/4.0",
	"Granadas: \"WW1 Grenades\", de thomasvansteelandt (sketchfab.com/thomasvansteelandt), modificadas. Licencia CC BY 4.0",
	"sketchfab.com/3d-models/ww1-grenades-88f06fc7905b4be0a980a417919cb631 | creativecommons.org/licenses/by/4.0",
	"Cañones: \"WW1 Artillery\", de Lukas Bobor (sketchfab.com/LukasBobor), modificados. Licencia CC BY 4.0",
	"sketchfab.com/3d-models/ww1-artillery-4ee955fda8db4a2ea9e6a5fe7beded21 | creativecommons.org/licenses/by/4.0",
]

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
	if nivel.objetivo_cumplido:
		return "Objetivo cumplido: la granja de Saint-Martin es nuestra. Pulsa Intro para volver a jugar."
	if not jugador.salud.esta_vivo():
		if PuntoControl.hay_guardado():
			return "Has caído. Pulsa Intro para volver al punto de control."
		return "Has caído. Pulsa Intro para volver a intentarlo."
	if nivel.en_trinchera():
		return nivel.ofensiva.objetivo()
	if nivel.bateria.carga != null:
		return "Objetivo: ¡aléjate! La carga estalla en %d s." % ceili(nivel.bateria.carga.segundos_restantes())
	if nivel.granja.abierta:
		return nivel.granja.objetivo()
	if nivel.ametralladora_en_pie():
		return "Objetivo: flanquea y elimina la ametralladora. Enemigos en pie: %d" % nivel.punto_control.en_pie()
	if nivel.punto_control.pendiente():
		return "Objetivo: acaba con los tiradores de los muros. Enemigos en pie: %d" % nivel.punto_control.en_pie()
	if nivel.punto_trinchera.pendiente():
		return "Objetivo: toma la trinchera enemiga. Enemigos en pie: %d" % nivel.punto_trinchera.en_pie()
	return "Objetivo: sal por detrás de la trinchera y vuela el cañón. Está a %d m." % roundi(nivel.bateria.distancia())


func texto_municion() -> String:
	if jugador.montura != null:
		return jugador.montura.texto_municion()
	var fusil := jugador.fusil
	if fusil.estado == Fusil.Estado.RECARGA:
		return "Recargando…"
	if fusil.municion == 0 and fusil.reserva == 0:
		return "Sin munición"
	return "BALAS: %d / %d" % [fusil.municion, fusil.reserva]


## Los créditos salen al terminar y al soltar el ratón con Escape.
func muestra_creditos() -> bool:
	return nivel.objetivo_cumplido or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE


## La granada peligrosa más cercana al jugador, o null.
func granada_cercana() -> Granada:
	var cercana: Granada = null
	var menor := INF
	for granada: Granada in get_tree().get_nodes_in_group(Granada.GRUPO):
		var distancia := granada.global_position.distance_to(jugador.global_position)
		if distancia < menor and granada.avisa_a(jugador.global_position):
			cercana = granada
			menor = distancia
	return cercana


## Una flecha alrededor de la mira indica dónde está; parpadea más deprisa al final.
func _avisar_granadas(centro: Vector2) -> void:
	var granada := granada_cercana() if jugador.salud.esta_vivo() else null
	if granada == null:
		return
	var hacia := granada.global_position - jugador.global_position
	var frente := -jugador.global_basis.z
	var angulo := Vector2(frente.x, frente.z).angle_to(Vector2(hacia.x, hacia.z))
	var direccion := Vector2.UP.rotated(angulo)
	var lado := direccion.orthogonal()
	var restante := granada.segundos_restantes()
	var color := Color(1.0, 0.25, 0.1, 1.0 if fposmod(restante * (3.0 if restante > 1.5 else 7.0), 1.0) < 0.6 else 0.35)
	var base := centro + direccion * 95.0
	draw_colored_polygon(PackedVector2Array([base + direccion * 26.0, base + lado * 15.0, base - lado * 15.0]), color)
	var texto := "%s  %d m" % [granada.aviso, roundi(hacia.length())]
	var ancho := get_theme_default_font().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_texto(centro + Vector2(-ancho * 0.5, 150.0), texto, 24, Color(1.0, 0.5, 0.3))


## Lo que se puede hacer con F donde está el jugador y cuánto falta: [texto, progreso], o vacío.
func accion_cercana() -> Array:
	if jugador.montura != null:
		return ["Pulsa F para dejarla", 0.0] if jugador.montura.segundos_montada < SEGUNDOS_AVISO_MONTURA else []
	if nivel.bateria.puede_colocar():
		return ["Mantén F para colocar la carga", nivel.bateria.progreso]
	var objeto := ObjetoUsable.elegido(get_tree())
	return [] if objeto == null else ["Mantén F para " + objeto.accion(), objeto.progreso]


func _avisar_accion(centro: Vector2) -> void:
	var accion := accion_cercana()
	if accion.is_empty():
		return
	var texto: String = accion[0]
	var ancho := get_theme_default_font().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	_texto(centro + Vector2(-ancho * 0.5, 60.0), texto, 22)
	if accion[1] > 0.0:
		var barra := Rect2(centro + Vector2(-110.0, 74.0), Vector2(220.0, 10.0))
		draw_rect(barra, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(barra.position, Vector2(barra.size.x * accion[1], barra.size.y)), Color(1.0, 0.75, 0.3))


func _draw() -> void:
	var centro := size * 0.5
	if _aviso_dano > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.0, 0.0, 0.25))

	# Al apuntar, la mira es la de la propia arma.
	if (jugador.fusil.apuntado if jugador.montura == null else jugador.montura.apuntado) < 0.5:
		draw_line(centro - Vector2(7, 0), centro + Vector2(7, 0), Color.WHITE, 1.0)
		draw_line(centro - Vector2(0, 7), centro + Vector2(0, 7), Color.WHITE, 1.0)

	if _aviso_impacto > 0.0:
		for esquina: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_line(centro + esquina * 16.0, centro + esquina * 9.0, Color(1.0, 0.2, 0.1), 2.0)

	_avisar_granadas(centro)
	_avisar_accion(centro)
	_texto(Vector2(30, 40), texto_objetivo(), 20)
	_texto(Vector2(30, 65), CONTROLES, 15)
	if muestra_creditos():
		for i in CREDITOS.size():
			_texto(Vector2(30, 95 + i * 20), CREDITOS[i], 14)
	_subtitulo(nivel.ofensiva.subtitulo)
	_texto(Vector2(30, size.y - 35), "SALUD: %d" % jugador.salud.actual, 24)
	_texto(Vector2(size.x - 210, size.y - 35), texto_municion(), 24)
	_texto(Vector2(size.x - 210, size.y - 65), "GRANADAS: %d" % jugador.granadas, 18)


func _subtitulo(texto: String) -> void:
	if texto.is_empty():
		return
	var ancho := get_theme_default_font().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	_texto(Vector2((size.x - ancho) * 0.5, size.y - 90), texto, 22)


func _texto(posicion: Vector2, texto: String, tamano: int, color := Color.WHITE) -> void:
	var fuente := get_theme_default_font()
	draw_string_outline(fuente, posicion, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, 5, Color(0, 0, 0, 0.7))
	draw_string(fuente, posicion, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, color)
