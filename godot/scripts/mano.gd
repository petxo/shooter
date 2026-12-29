class_name Mano
extends Node3D
## Mano y antebrazo en primera persona, generados por código. El origen es la muñeca, los dedos van
## hacia -Z y la palma mira a -Y. Cada postura es la misma malla con los dedos doblados de otro modo,
## así que se puede pasar de una a otra poco a poco.

## Dedos cerrados sobre algo grueso, cerrados en la empuñadura con el índice en el gatillo, y en pinza.
enum Postura { ABARCAR, EMPUNAR, PINZA, PUNO }

const PIEL := Color(0.48, 0.385, 0.32)
const NUDILLO := Color(0.45, 0.33, 0.27)
const SUCIA := Color(0.32, 0.26, 0.21)
const UNA := Color(0.45, 0.385, 0.33)
const PALMA := Vector3(0.0, -0.0155, -0.058)
## [arranque, largo, radio] del índice al meñique, con el pulgar hacia +X.
const DEDOS := [
	[Vector3(0.0295, 0.001, -0.09), 0.078, 0.0092], [Vector3(0.0098, 0.0025, -0.095), 0.086, 0.0094],
	[Vector3(-0.0102, 0.001, -0.092), 0.08, 0.009], [Vector3(-0.0285, -0.002, -0.084), 0.062, 0.0078]]
## Grados que se dobla cada articulación, por postura y dedo.
const DOBLECES := {
	Postura.ABARCAR: [[42, 48, 28], [44, 50, 30], [47, 52, 32], [50, 54, 34]],
	Postura.EMPUNAR: [[22, 38, 22], [62, 68, 38], [66, 70, 40], [68, 72, 42]],
	Postura.PINZA: [[52, 44, 22], [58, 52, 28], [64, 62, 36], [68, 68, 40]],
	Postura.PUNO: [[58, 64, 36], [62, 68, 38], [66, 70, 40], [68, 72, 42]],
}
## Dirección de los tres huesos del pulgar, por postura.
const PULGAR := {
	Postura.ABARCAR: [Vector3(0.8, -0.5, -0.35), Vector3(0.72, -0.5, -0.6), Vector3(0.7, -0.3, -0.7)],
	Postura.EMPUNAR: [Vector3(0.4, -0.4, -0.85), Vector3(0.12, -0.35, -0.95), Vector3(-0.05, -0.3, -1.0)],
	Postura.PINZA: [Vector3(0.45, -0.72, -0.55), Vector3(0.08, -0.62, -0.78), Vector3(0.0, -0.3, -0.95)],
	Postura.PUNO: [Vector3(0.75, -0.6, -0.3), Vector3(0.45, -0.8, -0.4), Vector3(0.1, -0.8, -0.6)],
}
const BASE_PULGAR := Vector3(0.024, -0.006, -0.03)
const HUESOS_PULGAR := [0.04, 0.032, 0.026]

static var _hechas := {}
static var _piel: StandardMaterial3D
static var _pano: StandardMaterial3D

var _malla := MeshInstance3D.new()
var _manga := MeshInstance3D.new()
var _lado := 1.0


func _init(derecha: bool, tela: Color) -> void:
	_lado = -1.0 if derecha else 1.0
	if _piel == null:
		_piel = _material(0.62, 0.16, 14.0)
		_pano = _material(0.95, 0.5, 5.0)
	_malla.mesh = _mano(_lado)
	_malla.material_override = _piel
	_manga.mesh = _antebrazo(tela)
	_manga.material_override = _pano
	for hijo: MeshInstance3D in [_malla, _manga]:
		hijo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hijo)


## Reparte la mano entre dos posturas.
func poner_postura(desde: Postura, hasta: Postura, avance: float) -> void:
	for p: Postura in [Postura.EMPUNAR, Postura.PINZA, Postura.PUNO]:
		_malla.set_blend_shape_value(p - 1, (1.0 - avance if p == desde else 0.0) + (avance if p == hasta else 0.0))


## Sitio de la muñeca para que «punto», de la mano, quede en «destino».
func sitio(dedos: Vector3, palma: Vector3, punto: Vector3, destino: Vector3) -> Transform3D:
	var z := -dedos.normalized()
	var y := -(palma - z * palma.dot(z)).normalized()
	var base := Basis(y.cross(z), y, z)
	return Transform3D(base, destino - base * Vector3(punto.x * _lado, punto.y, punto.z))


## Coloca la mano y orienta el antebrazo hacia el codo.
func colocar(muneca: Transform3D, codo: Vector3) -> void:
	transform = muneca
	var z := (codo - muneca.origin).normalized()
	var x := (muneca.basis.x - z * muneca.basis.x.dot(z)).normalized()
	_manga.transform = Transform3D(muneca.basis.inverse() * Basis(x, z.cross(x), z), Vector3.ZERO)


## Punto donde se juntan las yemas del pulgar y el índice.
static func punto_pinza() -> Vector3:
	return (_dedo(Postura.PINZA, 0)[-2] + _pulgar(Postura.PINZA)[-2]) / 2.0


static func _dedo(postura: Postura, cual: int) -> Array:
	var ficha: Array = DEDOS[cual]
	var p: Vector3 = ficha[0]
	var angulo := 0.0
	var puntos := [p + Vector3(0.0, -0.001, 0.02), p]
	for h in 3:
		angulo += deg_to_rad(DOBLECES[postura][cual][h])
		var paso: Vector3 = Vector3(0.0, -sin(angulo), -cos(angulo)) * ficha[1] * [0.44, 0.31, 0.25][h]
		puntos.append(p + paso * 0.5)
		if h == 2:
			puntos.append(p + paso * 0.85)
		p += paso
		puntos.append(p)
	return puntos


static func _pulgar(postura: Postura) -> Array:
	var p := BASE_PULGAR
	var puntos := [p - PULGAR[postura][0].normalized() * 0.014, p]
	for h in 3:
		var paso: Vector3 = PULGAR[postura][h].normalized() * HUESOS_PULGAR[h]
		puntos.append(p + paso * 0.5)
		if h == 2:
			puntos.append(p + paso * 0.85)
		p += paso
		puntos.append(p)
	return puntos


static func _mano(lado: float) -> ArrayMesh:
	if _hechas.has(lado):
		return _hechas[lado]
	var malla := ArrayMesh.new()
	malla.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	malla.add_blend_shape("empunar")
	malla.add_blend_shape("pinza")
	malla.add_blend_shape("puno")
	var formas := []
	for p: Postura in [Postura.EMPUNAR, Postura.PINZA, Postura.PUNO]:
		var datos := _postura(p, lado)
		var forma := []
		forma.resize(Mesh.ARRAY_MAX)
		forma[Mesh.ARRAY_VERTEX] = datos[Mesh.ARRAY_VERTEX]
		forma[Mesh.ARRAY_NORMAL] = datos[Mesh.ARRAY_NORMAL]
		formas.append(forma)
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _postura(Postura.ABARCAR, lado), formas)
	_hechas[lado] = malla
	return malla


static func _postura(postura: Postura, lado: float) -> Array:
	var t := Tubos.new()
	var espejo := Vector3(lado, 1.0, 1.0)
	# Dorso y palma: [z, centro y, semiancho, semialto].
	var secciones := []
	for a: Array in [[0.0275, 0.0, 0.0005, 0.0005, PIEL], [0.0265, 0.0, 0.008, 0.006, PIEL], [0.022, 0.0, 0.016, 0.012, PIEL], [0.012, 0.0, 0.0245, 0.0178, PIEL], [-0.006, 0.0, 0.0265, 0.0182, PIEL], [-0.026, -0.0005, 0.032, 0.0178, PIEL],
			[-0.05, -0.0005, 0.038, 0.0165, PIEL], [-0.074, 0.0, 0.0405, 0.0145, PIEL], [-0.09, 0.0005, 0.039, 0.0118, NUDILLO], [-0.099, 0.0, 0.035, 0.0075, NUDILLO]]:
		secciones.append([Vector3(0.0, a[1], a[0]), Vector3.RIGHT * a[2], Vector3.DOWN * a[3], 2.5, a[4]])
	t.unir(secciones, 20, false)
	# Bola del pulgar.
	var bola := []
	for i in 13:
		var a := PI * i / 12.0
		bola.append([Vector3(0.0185 * lado, -0.0075, -0.034 + cos(a) * 0.032), Vector3.RIGHT * maxf(sin(a) * 0.015, 0.0003), Vector3.DOWN * maxf(sin(a) * 0.0125, 0.0003), 2.0, PIEL])
	t.unir(bola, 12, false)
	for d in 4:
		_falange(t, _dedo(postura, d), DEDOS[d][2], Vector3.RIGHT, espejo)
	var pulgar := _pulgar(postura)
	_falange(t, pulgar, 0.0112, (pulgar[4] - pulgar[1]).cross(Vector3(0.0, 0.35, -1.0)).normalized(), espejo)
	return t.vertices()


## «bisagra» es el eje sobre el que se dobla el dedo.
static func _falange(t: Tubos, puntos: Array, radio: float, bisagra: Vector3, espejo: Vector3) -> void:
	var gruesos := [1.0, 1.1, 0.98, 1.03, 0.9, 0.93, 0.86, 0.72, 0.18]
	var tintes := [PIEL, NUDILLO, PIEL, NUDILLO, PIEL, NUDILLO, PIEL, PIEL.lerp(SUCIA, 0.5), SUCIA]
	var anillos := []
	for i in puntos.size():
		var paso: Vector3 = puntos[mini(i + 1, puntos.size() - 1)] - puntos[maxi(i - 1, 0)]
		var eje := (espejo * paso).normalized()
		var u := espejo * bisagra
		u = (u - eje * u.dot(eje)).normalized()
		var v := eje.cross(u)
		anillos.append([espejo * puntos[i], u * radio * gruesos[i], v * radio * gruesos[i] * 0.94, 2.2, tintes[i]])
	t.unir(anillos, 10, false)
	# Uña, en el lado contrario al que se dobla.
	var a: Vector3 = anillos[6][0]
	var b: Vector3 = anillos[8][0]
	var largo := (b - a).normalized()
	var ancho := (anillos[7][1] as Vector3).normalized()
	var fuera := largo.cross(ancho)
	var giro: Vector3 = (anillos[8][0] - anillos[6][0]).normalized() - (anillos[4][0] - anillos[2][0]).normalized()
	if fuera.dot(giro) > 0.0:
		fuera = -fuera
	var centro := a.lerp(b, 0.42) + fuera * radio * 0.66
	var una := []
	for k: Array in [[-0.62, 0.35], [-0.5, 0.6], [0.35, 0.62], [0.6, 0.35]]:
		una.append([centro + largo * radio * k[0], ancho * radio * k[1], largo.cross(ancho) * radio * 0.17, 2.4, UNA])
	t.unir(una, 8, false)


## Muñeca y manga con su puño. Va hacia +Z desde la muñeca.
static func _antebrazo(tela: Color) -> ArrayMesh:
	var clave := tela.to_html()
	if not _hechas.has(clave):
		var t := Tubos.new()
		t.largo([[-0.0255, 0.0, 0.0005, 0.0005, 2.2, PIEL], [-0.0245, 0.0, 0.008, 0.006, 2.2, PIEL], [-0.02, 0.0, 0.015, 0.0115, 2.2, PIEL], [-0.01, 0.0, 0.0235, 0.0172, 2.2, PIEL], [0.02, 0.0, 0.0255, 0.0185, 2.2, PIEL], [0.07, 0.0, 0.029, 0.023, 2.0, PIEL]], 18)
		var puno := tela.darkened(0.12)
		var borde := tela.darkened(0.4)
		t.largo([[0.052, 0.0, 0.031, 0.025, 2.0, borde], [0.036, 0.0, 0.0365, 0.03, 2.0, borde], [0.034, 0.0, 0.039, 0.0325, 2.0, puno], [0.038, 0.0, 0.0405, 0.034, 2.0, puno],
			[0.09, 0.0, 0.0425, 0.036, 2.0, puno], [0.094, 0.0, 0.041, 0.0345, 2.0, borde], [0.095, 0.0, 0.0385, 0.032, 2.0, borde]], 20)
		# Pliegues del paño.
		var tubo := []
		for i in 19:
			var z := 0.092 + i * 0.016
			var ancho := lerpf(0.0385, 0.056, i / 18.0) + sin(i * 2.1) * 0.0016 + sin(i * 0.9 + 1.0) * 0.0014
			tubo.append([z, sin(i * 1.3) * 0.0012, ancho, ancho * 0.88, 2.1, tela.darkened(0.06 + 0.06 * sin(i * 2.1 + PI))])
		t.largo(tubo, 20)
		_hechas[clave] = t.malla()
	return _hechas[clave]


static func _material(rugosidad: float, relieve: float, escala: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rugosidad
	m.normal_enabled = true
	m.normal_texture = preload("res://materiales/relieve.tres")
	m.normal_scale = relieve
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * escala
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.2
	return m
