@tool
class_name Trinchera
extends Path3D
## Trinchera que sigue la línea dibujada en su curva, con tramos en ángulo recto. Es hija de
## Terreno, que la excava; aquí se genera el revestimiento de tablas, los sacos del parapeto y el
## entarimado. Para que las paredes caigan en la rejilla del terreno (0,5 m), los puntos van a
## múltiplos de 0,5 más 0,25. Tras mover un punto en el editor, marcar «Regenerar» en Terreno.

const TABLA := Color(0.36, 0.28, 0.2)
const SACO := Color(0.55, 0.47, 0.34)

@export var ancho := 2.5
## De pie no se asoma nadie; subido a un banco de tiro, sí.
@export var profundidad := 1.6
## Tierra acumulada a los lados.
@export var parapeto := 0.15
## Rampas de salida. x: centro; y: longitud, negativa si sube hacia +Z; z: pared de donde arrancan.
@export var rampas: Array[Vector3] = []
@export var ancho_rampa := 2.0
@export var semilla := 5
## Crea sitios donde cubrirse a cada lado de las esquinas.
@export var con_coberturas := false

var _generado: Node3D


## Distancia al eje, medida en cuadrado para que las esquinas salgan rectas.
func distancia(x: float, z: float) -> float:
	var menor := INF
	for i in curve.point_count - 1:
		var a := curve.get_point_position(i)
		var b := curve.get_point_position(i + 1)
		var dx := maxf(maxf(minf(a.x, b.x) - x, x - maxf(a.x, b.x)), 0.0)
		var dz := maxf(maxf(minf(a.z, b.z) - z, z - maxf(a.z, b.z)), 0.0)
		menor = minf(menor, maxf(dx, dz))
	return menor


## Altura del terreno ya excavado, a partir de la que tendría sin trinchera.
func excavar(x: float, z: float, altura: float) -> float:
	var d := distancia(x, z)
	if d > ancho * 0.5 + 6.0:
		return altura
	if d <= ancho * 0.5 + 0.01:
		return -profundidad
	# Alrededor el relieve se suaviza y sube el parapeto.
	var fuera := d - ancho * 0.5
	var superficie := altura * smoothstep(1.0, 5.0, fuera) + parapeto * smoothstep(2.6, 0.8, fuera)
	for rampa in rampas:
		var avance := (rampa.z - z) / rampa.y
		if absf(x - rampa.x) <= ancho_rampa * 0.5 + 0.01 and avance >= 0.0 and avance <= 1.0:
			return lerpf(-profundidad, altura * smoothstep(1.0, 5.0, fuera), avance)
	return superficie


## Fondo de la trinchera o rampa: por donde se anda.
func _es_hueco(x: float, z: float) -> bool:
	if distancia(x, z) < ancho * 0.5:
		return true
	return _es_rampa(x, z)


func _es_rampa(x: float, z: float) -> bool:
	return rampas.any(func(r: Vector3) -> bool:
		var avance := (r.z - z) / r.y
		return absf(x - r.x) < ancho_rampa * 0.5 and avance > 0.0 and avance < 1.0)


## Lo llama Terreno cuando ya ha calculado las alturas.
func revestir(terreno: Terreno) -> void:
	if _generado != null:
		_generado.free()
	_generado = Node3D.new()
	add_child(_generado, false, Node.INTERNAL_MODE_FRONT)
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var tablas: Array[Transform3D] = []
	var tonos := PackedColorArray()
	var sacos: Array[Transform3D] = []
	var tonos_sacos := PackedColorArray()

	const PASO := Terreno.PASO
	var limites := _limites()
	for f in int(limites.size.y / PASO):
		for c in int(limites.size.x / PASO):
			var x := limites.position.x + (c + 0.5) * PASO
			var z := limites.position.y + (f + 0.5) * PASO
			if not _es_hueco(x, z):
				continue
			for hacia: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				if not _es_hueco(x + hacia.x * PASO, z + hacia.z * PASO):
					var borde := Vector3(x, 0.0, z) + hacia * PASO * 0.5
					_forrar(terreno, borde, hacia, azar, tablas, tonos)
					if not _es_rampa(x, z):
						_ensacar(terreno, borde, hacia, azar, sacos, tonos_sacos)
	_entarimar(azar, tablas, tonos)
	_generado.add_child(Formas.lote(Formas.bloque(), tablas, tonos, Formas.Relieve.MADERA, -profundidad))
	_generado.add_child(Formas.lote(Formas.saco(), sacos, tonos_sacos, Formas.Relieve.TELA, -0.3))
	if con_coberturas and not Engine.is_editor_hint():
		_crear_coberturas(terreno)


## A cada lado de una esquina, justo antes de ella; al asomarse se ve el tramo siguiente entero.
func _crear_coberturas(terreno: Terreno) -> void:
	for i in range(1, curve.point_count - 1):
		var esquina := curve.get_point_position(i)
		for vecino: int in [i - 1, i + 1]:
			var hacia := esquina.direction_to(curve.get_point_position(vecino))
			var punto := PuntoCobertura.new()
			punto.asomarse = -hacia * (ancho * 0.5 + 0.4)
			_generado.add_child(punto)
			var sitio := esquina + hacia * (ancho * 0.5 + 0.7)
			punto.position = Vector3(sitio.x, terreno.altura(sitio.x, sitio.z), sitio.z)


func _limites() -> Rect2:
	var caja := Rect2(curve.get_point_position(0).x, curve.get_point_position(0).z, 0.0, 0.0)
	for i in curve.point_count:
		caja = caja.expand(Vector2(curve.get_point_position(i).x, curve.get_point_position(i).z))
	caja = caja.grow(ancho * 0.5)
	for rampa in rampas:
		caja = caja.expand(Vector2(rampa.x, rampa.z - rampa.y))
	# Encajada en la rejilla del terreno; si no, las paredes se medirían en medio de una celda.
	var esquina := (caja.position / Terreno.PASO).floor() * Terreno.PASO
	return Rect2(esquina, ((caja.end - esquina) / Terreno.PASO).ceil() * Terreno.PASO)


## Altura del terreno tras la pared. Se miran los dos extremos del tramo porque, en las esquinas,
## uno de ellos ya pertenece al hueco de al lado.
func _altura_detras(terreno: Terreno, borde: Vector3, hacia: Vector3) -> float:
	var lateral := Vector3(-hacia.z, 0.0, hacia.x) * Terreno.PASO * 0.5
	var a := borde + hacia * Terreno.PASO + lateral
	var b := borde + hacia * Terreno.PASO - lateral
	return maxf(terreno.altura(a.x, a.z), terreno.altura(b.x, b.z))


## Medio metro de pared: tablones verticales desiguales y dos travesaños.
func _forrar(terreno: Terreno, borde: Vector3, hacia: Vector3, azar: RandomNumberGenerator, tablas: Array[Transform3D], tonos: PackedColorArray) -> void:
	var lateral := Vector3(-hacia.z, 0.0, hacia.x)
	var arriba := _altura_detras(terreno, borde, hacia)
	var abajo := terreno.altura(borde.x - hacia.x * 0.02, borde.z - hacia.z * 0.02)
	if arriba - abajo < 0.3:
		return
	var giro := atan2(hacia.x, hacia.z)
	for i in 3:
		var sitio := borde + lateral * ((i - 1) * Terreno.PASO / 3.0) - hacia * azar.randf_range(0.02, 0.05)
		var alto := arriba - abajo + azar.randf_range(-0.06, 0.1) + 0.2
		sitio.y = abajo - 0.2 + alto * 0.5
		tablas.append(Formas.colocar(sitio, Vector3(0.0, giro, azar.randf_range(-0.02, 0.02)), Vector3(0.16, alto, 0.035)))
		tonos.append(Formas.variar(TABLA, azar, 0.25))
	for altura: float in [0.35, 0.85]:
		var sitio := borde - hacia * 0.07
		sitio.y = lerpf(abajo, arriba, altura)
		if arriba - abajo > profundidad * 0.8:
			tablas.append(Formas.colocar(sitio, Vector3(0.0, giro, 0.0), Vector3(Terreno.PASO + 0.01, 0.09, 0.05)))
			tonos.append(Formas.variar(TABLA.darkened(0.2), azar, 0.05))


## Dos capas de sacos sobre el borde.
func _ensacar(terreno: Terreno, borde: Vector3, hacia: Vector3, azar: RandomNumberGenerator, sacos: Array[Transform3D], tonos: PackedColorArray) -> void:
	var lateral := Vector3(-hacia.z, 0.0, hacia.x)
	var base := _altura_detras(terreno, borde, hacia)
	for capa in 2:
		if capa == 1 and azar.randf() < 0.3:
			continue
		var sitio := borde + hacia * (0.12 + capa * 0.05) + lateral * (capa * 0.25 + azar.randf_range(-0.03, 0.03))
		sitio.y = base - 0.03 + capa * 0.15
		var giro := Vector3(azar.randf_range(-0.08, 0.08), atan2(hacia.x, hacia.z) + azar.randf_range(-0.12, 0.12), azar.randf_range(-0.06, 0.06))
		sacos.append(Formas.colocar(sitio, giro, Vector3(0.54, 0.19, 0.34)))
		tonos.append(Formas.variar(SACO, azar))


## Listones cruzados para no pisar el agua del fondo.
func _entarimar(azar: RandomNumberGenerator, tablas: Array[Transform3D], tonos: PackedColorArray) -> void:
	for i in curve.point_count - 1:
		var a := curve.get_point_position(i)
		var b := curve.get_point_position(i + 1)
		var direccion := (b - a).normalized()
		var giro := atan2(direccion.x, direccion.z)
		for n in int(a.distance_to(b) / 0.21):
			# De vez en cuando falta un listón.
			if azar.randf() < 0.07:
				continue
			var sitio := a + direccion * (n * 0.21)
			sitio.y = -profundidad + 0.035 + azar.randf_range(0.0, 0.01)
			tablas.append(Formas.colocar(sitio, Vector3(0.0, giro + azar.randf_range(-0.05, 0.05), 0.0), Vector3(0.95, 0.03, 0.13)))
			tonos.append(Formas.variar(TABLA.lightened(0.05), azar, 0.25))
