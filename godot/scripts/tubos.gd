@tool
class_name Tubos
extends RefCounted
## Mallas de formas redondeadas, hechas uniendo secciones a lo largo de una línea. La usan el fusil en
## pantalla y las manos. Las secciones de «largo» son [z, centro y, semiancho, semialto, forma, tinte]:
## «forma» es 2 para una elipse y más alta cuanto más cuadrada; «tinte», el color de vértice.
## La UV va en metros: U a lo largo de la pieza y V alrededor.

const LISO := Color(0.0, 1.0, 1.0)
const GASTADO := Color(0.6, 1.0, 1.0)
## Cambio de pendiente a partir del cual se marca una arista entre dos tramos.
const ARISTA := deg_to_rad(28.0)

var _h := SurfaceTool.new()
var _grupo := 0


func _init() -> void:
	_h.begin(Mesh.PRIMITIVE_TRIANGLES)


func malla() -> ArrayMesh:
	_h.generate_normals()
	_h.generate_tangents()
	_h.index()
	return _h.commit()


## Vértices sin compartir, siempre en el mismo orden: sirven para mezclar posturas de una misma forma.
func vertices() -> Array:
	_h.generate_normals()
	return _h.commit_to_arrays()


## Pieza torneada: [z, radio, tinte].
func redondo(perfil: Array, y: float, x := 0.0) -> void:
	largo(perfil.map(func(a: Array) -> Array: return [a[0], y, a[1], a[1], 2.0, a[2] if a.size() > 2 else LISO]), 20, x)


func largo(secciones: Array, lados: int, x := 0.0) -> void:
	unir(secciones.map(func(a: Array) -> Array:
		return [Vector3(x, a[1], a[0]), Vector3.RIGHT * a[2], Vector3.UP * a[3], a[4], a[5] if a.size() > 5 else LISO]), lados)


## Caja con las aristas matadas.
func bloque(centro: Vector3, mitad: Vector3, tinte := LISO, canto := GASTADO) -> void:
	var c := minf(minf(mitad.x, mitad.y), mitad.z) * 0.3
	var secciones := []
	for a: Array in [[-mitad.z, c, canto], [-mitad.z + c, 0.0, tinte], [mitad.z - c, 0.0, tinte], [mitad.z, c, canto]]:
		secciones.append([centro.z + a[0], centro.y, mitad.x - a[1], mitad.y - a[1], 7.0, a[2]])
	largo(secciones, 24, centro.x)


## Barra redonda que sigue una línea.
func varilla(puntos: Array, radio: float, tinte := LISO) -> void:
	var anillos := []
	for i in puntos.size():
		var eje: Vector3 = (puntos[mini(i + 1, puntos.size() - 1)] - puntos[maxi(i - 1, 0)]).normalized()
		var v := Vector3.FORWARD if absf(eje.z) < 0.9 else Vector3.UP
		v = (v - eje * v.dot(eje)).normalized()
		anillos.append([puntos[i], v.cross(eje) * radio, v * radio, 2.0, tinte])
	unir(anillos, 10, false)


## Intercala secciones siguiendo una curva que pasa por todas.
static func suavizar(secciones: Array) -> Array:
	var salida := []
	for i in secciones.size() - 1:
		var antes: Array = secciones[maxi(i - 1, 0)]
		var a: Array = secciones[i]
		var b: Array = secciones[i + 1]
		var luego: Array = secciones[mini(i + 2, secciones.size() - 1)]
		for k in 5:
			var t := k / 5.0
			var nueva := [lerpf(a[0], b[0], t)]
			for c in range(1, 5):
				nueva.append(cubic_interpolate_in_time(a[c], b[c], antes[c], luego[c], t, b[0] - a[0],
					minf(antes[0] - a[0], -0.0001), maxf(luego[0] - a[0], b[0] - a[0] + 0.0001)))
			salida.append(nueva)
	salida.append(secciones[-1])
	return salida


## Une anillos [centro, semieje u, semieje v, forma, tinte] y cierra los extremos. u x v debe seguir el
## sentido de avance.
func unir(anillos: Array, lados: int, con_aristas := true) -> void:
	var puntos := []
	var uvs := []
	var u := 0.0
	for i in anillos.size():
		var a: Array = anillos[i]
		if i > 0:
			u += a[0].distance_to(anillos[i - 1][0])
		var fila := PackedVector3Array()
		var fila_uv := PackedVector2Array()
		var v := 0.0
		for g in lados + 1:
			# Empieza por abajo, donde no se ve la costura de la textura.
			var angulo := TAU * (g % lados) / lados - PI / 2.0
			var c := cos(angulo)
			var s := sin(angulo)
			fila.append(a[0] + a[1] * signf(c) * pow(absf(c), 2.0 / a[3]) + a[2] * signf(s) * pow(absf(s), 2.0 / a[3]))
			if g > 0:
				v += fila[g].distance_to(fila[g - 1])
			fila_uv.append(Vector2(anillos[0][0].z + u, v))
		puntos.append(fila)
		uvs.append(fila_uv)

	var previa := INF
	for i in anillos.size() - 1:
		var a: Array = anillos[i]
		var b: Array = anillos[i + 1]
		var pendiente := atan2((b[1].length() + b[2].length() - a[1].length() - a[2].length()) / 2.0, (b[0] - a[0]).dot(a[1].cross(a[2]).normalized()))
		if i == 0 or (con_aristas and absf(angle_difference(previa, pendiente)) > ARISTA):
			_grupo += 1
		previa = pendiente
		_h.set_smooth_group(_grupo)
		for g in lados:
			for k: Array in [[i + 1, g], [i + 1, g + 1], [i, g], [i, g], [i + 1, g + 1], [i, g + 1]]:
				_vertice(puntos[k[0]][k[1]], uvs[k[0]][k[1]], anillos[k[0]][4])
	for extremo: int in [0, anillos.size() - 1]:
		_grupo += 1
		_h.set_smooth_group(_grupo)
		var a: Array = anillos[extremo]
		for g in lados:
			var orden := [g, g + 1] if extremo == 0 else [g + 1, g]
			_vertice(a[0], Vector2.ZERO, a[4])
			for k: int in orden:
				var p: Vector3 = puntos[extremo][k]
				_vertice(p, Vector2((p - a[0]).dot(a[1].normalized()), (p - a[0]).dot(a[2].normalized())), a[4])


func _vertice(punto: Vector3, uv: Vector2, tinte: Color) -> void:
	_h.set_color(tinte)
	_h.set_uv(uv)
	_h.add_vertex(punto)
