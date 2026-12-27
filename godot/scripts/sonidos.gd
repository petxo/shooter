class_name Sonidos
## Sonidos provisionales generados por código, hasta tener grabaciones.

const FRECUENCIA_MUESTREO := 44100


## Ruido blanco que se desvanece muy rápido.
static func disparo() -> AudioStreamWAV:
	return _generar(0.18, func(_t: float, progreso: float) -> float:
		return randf_range(-1.0, 1.0) * exp(-progreso * 8.0) * 0.7)


## Tono agudo corto que confirma un impacto en el enemigo.
static func metal() -> AudioStreamWAV:
	return _generar(0.25, func(t: float, progreso: float) -> float:
		return sin(TAU * 1000.0 * t) * exp(-progreso * 6.0) * 0.5)


## Golpe metálico seco, para el cerrojo.
static func clic(tono: float) -> AudioStreamWAV:
	return _generar(0.06, func(t: float, progreso: float) -> float:
		return (sin(TAU * tono * t) * 0.5 + randf_range(-0.5, 0.5)) * exp(-progreso * 7.0) * 0.4)


static func reproducir(mundo: Node, sonido: AudioStream, punto: Vector3) -> void:
	var altavoz := AudioStreamPlayer3D.new()
	altavoz.stream = sonido
	altavoz.unit_size = 20.0
	altavoz.finished.connect(altavoz.queue_free)
	mundo.add_child(altavoz)
	altavoz.global_position = punto
	altavoz.play()


static func _generar(duracion: float, onda: Callable) -> AudioStreamWAV:
	var total := int(duracion * FRECUENCIA_MUESTREO)
	var datos := PackedByteArray()
	datos.resize(total * 2)
	for i in total:
		var valor: float = onda.call(float(i) / FRECUENCIA_MUESTREO, float(i) / total)
		datos.encode_s16(i * 2, int(clampf(valor, -1.0, 1.0) * 32767.0))
	var sonido := AudioStreamWAV.new()
	sonido.format = AudioStreamWAV.FORMAT_16_BITS
	sonido.mix_rate = FRECUENCIA_MUESTREO
	sonido.data = datos
	return sonido
