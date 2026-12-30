class_name Sonidos
## Catálogo de sonidos y su reproducción en un punto del mundo. Los .wav son provisionales: los
## genera herramientas/generar_sonidos.py y se pueden sustituir por grabaciones del mismo nombre.

const DISPARO_FUSIL := preload("res://sonidos/disparo_fusil.wav")
const DISPARO_AMETRALLADORA := preload("res://sonidos/disparo_ametralladora.wav")
const EXPLOSION_CERCANA := preload("res://sonidos/explosion_cercana.wav")
const EXPLOSION_LEJANA := preload("res://sonidos/explosion_lejana.wav")
const IMPACTO_TIERRA := preload("res://sonidos/impacto_tierra.wav")
const IMPACTO_AGUA := preload("res://sonidos/impacto_agua.wav")
const IMPACTO_CUERPO := preload("res://sonidos/impacto_cuerpo.wav")
const IMPACTO_METAL := preload("res://sonidos/impacto_metal.wav")
const SILBIDO_BALA := preload("res://sonidos/silbido_bala.wav")
const SILBATO := preload("res://sonidos/silbato.wav")
const CAIDA_PROYECTIL := preload("res://sonidos/caida_proyectil.wav")
const TELEFONO := preload("res://sonidos/telefono.wav")
const VENDA := preload("res://sonidos/venda.wav")
const CERROJO_ABRIR := preload("res://sonidos/cerrojo_abrir.wav")
const CERROJO_CERRAR := preload("res://sonidos/cerrojo_cerrar.wav")


## Varía un poco el tono en cada reproducción para que los sonidos repetidos no suenen idénticos.
static func reproducir(mundo: Node, sonido: AudioStream, punto: Vector3, volumen_db := 0.0) -> void:
	var altavoz := AudioStreamPlayer3D.new()
	altavoz.stream = sonido
	altavoz.unit_size = 14.0
	altavoz.volume_db = volumen_db
	altavoz.pitch_scale = randf_range(0.94, 1.06)
	altavoz.finished.connect(altavoz.queue_free)
	mundo.add_child(altavoz)
	altavoz.global_position = punto
	altavoz.play()


## Bala que pasa cerca del jugador: suena en el punto de la trayectoria más próximo a su cabeza.
static func silbido(mundo: Node, desde: Vector3, hasta: Vector3, oyente: Vector3) -> void:
	var punto := Geometry3D.get_closest_point_to_segment(oyente, desde, hasta)
	if punto.distance_to(oyente) < 3.0:
		reproducir(mundo, SILBIDO_BALA, punto)
