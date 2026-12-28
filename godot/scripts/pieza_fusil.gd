@tool
class_name PiezaFusil
extends MeshInstance3D
## Pieza del fusil en pantalla, generada por código. Cada una se hace uniendo secciones redondeadas a
## lo largo del arma: [z, centro y, semiancho, semialto, forma, tinte]. «forma» es 2 para una elipse y
## más alta cuanto más cuadrada. La boca apunta a -Z y las medidas son las del nodo Fusil, con la
## línea de mira en y = 0; las del cerrojo se miden desde su eje.
##
## La UV va en metros: U a lo largo de la pieza y V alrededor. El rojo del color de vértice es el
## desgaste que usa arma.gdshader; el verde, la luz que llega (0 en los huecos).

enum Pieza { MADERA, ACERO, CERROJO, PEINE, CARTUCHOS }

## Altura del eje del cañón y del cerrojo.
const EJE := -0.028
const LISO := Color(0.0, 1.0, 1.0)
const GASTADO := Color(0.6, 1.0, 1.0)
const HUECO := Color(0.0, 0.05, 1.0)
const SOMBRA := Color(0.0, 0.45, 1.0)
const LATON := Color(0.66, 0.54, 0.31)
const COBRE := Color(0.55, 0.37, 0.27)
## Cambio de pendiente a partir del cual se marca una arista entre dos tramos.
const ARISTA := deg_to_rad(28.0)

@export var pieza := Pieza.MADERA:
	set(valor):
		pieza = valor
		if is_inside_tree():
			_generar()
@export var material: Material:
	set(valor):
		material = valor
		material_override = valor

static var _hechas := {}

var _h: SurfaceTool
var _grupo := 0


func _ready() -> void:
	_generar()


## Al guardar la escena desde el editor, la malla no se escribe en ella.
func _validate_property(propiedad: Dictionary) -> void:
	if propiedad.name in ["mesh", "material_override"]:
		propiedad.usage &= ~PROPERTY_USAGE_STORAGE


func _generar() -> void:
	if not _hechas.has(pieza):
		_h = SurfaceTool.new()
		_h.begin(Mesh.PRIMITIVE_TRIANGLES)
		match pieza:
			Pieza.MADERA: _madera()
			Pieza.ACERO: _acero()
			Pieza.CERROJO: _cerrojo()
			Pieza.PEINE: _peine()
			Pieza.CARTUCHOS: _cartuchos()
		_h.generate_normals()
		_h.generate_tangents()
		_h.index()
		_hechas[pieza] = _h.commit()
		_h = null
	mesh = _hechas[pieza]


func _madera() -> void:
	# Caña, garganta y culata, de una sola pieza. Tras el cajón baja para dejar sitio al cerrojo.
	_largo(_suavizar([
		[-0.735, -0.0405, 0.0135, 0.0145, 2.3], [-0.7, -0.0415, 0.0162, 0.018, 2.4],
		[-0.45, -0.046, 0.0185, 0.022, 2.5], [-0.2, -0.051, 0.0212, 0.0268, 2.6],
		[-0.12, -0.0545, 0.0226, 0.027, 2.8], [-0.04, -0.0565, 0.0226, 0.0275, 2.8], [0.035, -0.0575, 0.0226, 0.028, 2.8],
		[0.066, -0.0625, 0.0218, 0.0228, 2.6], [0.1, -0.0645, 0.0196, 0.0222, 2.4],
		[0.15, -0.0705, 0.0176, 0.0225, 2.2], [0.19, -0.081, 0.0182, 0.0268, 2.2],
		[0.24, -0.0945, 0.0204, 0.0385, 2.3], [0.32, -0.112, 0.0218, 0.0545, 2.4]]), 28)
	# Guardamanos, sobre el cañón.
	_largo([[-0.5, EJE, 0.0105, 0.0105, 2.0], [-0.495, EJE, 0.0128, 0.0128, 2.0],
		[-0.225, EJE, 0.0142, 0.0142, 2.0], [-0.22, EJE, 0.0125, 0.0125, 2.0, SOMBRA]], 20)


func _acero() -> void:
	# Cañón: ánima, boca y caña, con el escalón de la recámara.
	_redondo([[-0.915, 0.0042, HUECO], [-0.94, 0.0042, HUECO], [-0.942, 0.0048, GASTADO], [-0.942, 0.0068, GASTADO],
		[-0.9395, 0.0082, GASTADO], [-0.93, 0.0083], [-0.5, 0.0092], [-0.21, 0.0105], [-0.19, 0.0128], [-0.115, 0.0138]], EJE)
	# Cajón de mecanismos: anillo delantero, fondo de la abertura, puente y rabera.
	_redondo([[-0.118, 0.0145, GASTADO], [-0.115, 0.0163, GASTADO], [-0.112, 0.0167], [-0.063, 0.0167], [-0.06, 0.0158, GASTADO]], EJE)
	_bloque(Vector3(0.0, -0.0285, -0.014), Vector3(0.0125, 0.0015, 0.049), HUECO, HUECO)
	for lado: float in [-1.0, 1.0]:
		_bloque(Vector3(lado * 0.0142, -0.027, -0.014), Vector3(0.0025, 0.006, 0.049))
	_redondo([[0.03, 0.0158, GASTADO], [0.0325, 0.0167, GASTADO], [0.036, 0.0167], [0.062, 0.0167], [0.065, 0.0158, GASTADO]], EJE)
	_largo([[0.06, -0.043, 0.0125, 0.0065, 3.0], [0.1, -0.0445, 0.0095, 0.005, 3.0], [0.125, -0.0485, 0.0055, 0.0035, 2.5, GASTADO]], 16)
	# Guía del peine.
	for lado: float in [-1.0, 1.0]:
		_bloque(Vector3(lado * 0.0098, -0.0118, 0.0355), Vector3(0.0022, 0.0038, 0.003))
	# Alza: zócalo, corredera inclinada y muesca.
	_largo([[-0.222, -0.0195, 0.008, 0.004, 5.0], [-0.215, -0.0175, 0.0095, 0.0055, 5.0, GASTADO],
		[-0.14, -0.0175, 0.0095, 0.0055, 5.0, GASTADO], [-0.134, -0.0185, 0.0085, 0.0045, 5.0]], 24)
	_largo([[-0.21, -0.0122, 0.0065, 0.0012, 6.0, GASTADO], [-0.153, -0.0088, 0.0065, 0.0012, 6.0, GASTADO]], 24)
	_largo([[-0.187, -0.0115, 0.0095, 0.0022, 5.0, GASTADO], [-0.177, -0.0109, 0.0095, 0.0022, 5.0, GASTADO]], 24)
	_bloque(Vector3(0.0, -0.0092, -0.15), Vector3(0.0095, 0.0036, 0.0022))
	for lado: float in [-1.0, 1.0]:
		_bloque(Vector3(lado * 0.0068, -0.0028, -0.15), Vector3(0.0027, 0.0034, 0.0022))
	# Punto de mira: anillo, rampa y hoja.
	_redondo([[-0.898, 0.0095, GASTADO], [-0.896, 0.0105, GASTADO], [-0.862, 0.0105, GASTADO], [-0.86, 0.0095, GASTADO]], EJE)
	_largo([[-0.895, -0.0175, 0.0035, 0.0045, 4.0], [-0.875, -0.0155, 0.0035, 0.0045, 4.0], [-0.862, -0.018, 0.0035, 0.004, 4.0]], 16)
	_bloque(Vector3(0.0, -0.0068, -0.88), Vector3(0.0019, 0.0066, 0.005))
	# Abrazaderas y remate de la caña.
	for zuncho: Array in [[-0.478, -0.0412, 0.0205, 0.0288], [-0.695, -0.0398, 0.0182, 0.0218]]:
		var z: float = zuncho[0]
		_largo([[z - 0.0075, zuncho[1], zuncho[2] - 0.0014, zuncho[3] - 0.0014, 2.4, GASTADO], [z - 0.006, zuncho[1], zuncho[2], zuncho[3], 2.4, GASTADO],
			[z + 0.006, zuncho[1], zuncho[2], zuncho[3], 2.4, GASTADO], [z + 0.0075, zuncho[1], zuncho[2] - 0.0014, zuncho[3] - 0.0014, 2.4, GASTADO]], 28)
	_largo([[-0.748, -0.0405, 0.0105, 0.0115, 2.3, GASTADO], [-0.744, -0.0405, 0.0142, 0.0152, 2.3, GASTADO], [-0.722, -0.0408, 0.0155, 0.0166, 2.3]], 24)
	# Anilla de la correa, guardamonte, gatillo y cantonera.
	_varilla([Vector3(-0.012, -0.068, -0.478), Vector3(-0.013, -0.084, -0.478), Vector3(0.0, -0.09, -0.478), Vector3(0.013, -0.084, -0.478), Vector3(0.012, -0.068, -0.478)], 0.0018)
	_largo([[-0.085, -0.084, 0.011, 0.002, 4.0], [0.03, -0.0865, 0.011, 0.002, 4.0]], 20)
	_varilla([Vector3(0.0, -0.086, 0.02), Vector3(0.0, -0.105, 0.032), Vector3(0.0, -0.112, 0.052), Vector3(0.0, -0.108, 0.075), Vector3(0.0, -0.09, 0.092), Vector3(0.0, -0.087, 0.12)], 0.003)
	_varilla([Vector3(0.0, -0.08, 0.052), Vector3(0.0, -0.093, 0.056), Vector3(0.0, -0.103, 0.05)], 0.0024)
	_largo([[0.319, -0.112, 0.0215, 0.0542, 2.4, GASTADO], [0.3235, -0.112, 0.0215, 0.0542, 2.4, GASTADO], [0.3255, -0.112, 0.0195, 0.0522, 2.4, GASTADO]], 28)


## Origen en el eje del cerrojo, para que gire sobre sí mismo.
func _cerrojo() -> void:
	_redondo([[-0.061, 0.0065, GASTADO], [-0.059, 0.0084, GASTADO], [0.084, 0.0084, GASTADO], [0.086, 0.0105, GASTADO], [0.088, 0.0112],
		[0.106, 0.0112], [0.112, 0.0088, GASTADO], [0.114, 0.0062], [0.126, 0.0062], [0.128, 0.0076, GASTADO], [0.137, 0.0076, GASTADO], [0.139, 0.0062, GASTADO]], 0.0)
	# Palanca acodada y pomo.
	_varilla([Vector3(0.004, 0.0, 0.075), Vector3(0.02, 0.0005, 0.075), Vector3(0.031, -0.001, 0.0765), Vector3(0.042, -0.006, 0.079), Vector3(0.049, -0.0105, 0.081)], 0.0042, GASTADO)
	var pomo := []
	for i in 9:
		var a := PI * i / 8.0
		pomo.append([0.081 - cos(a) * 0.0088, maxf(sin(a) * 0.0088, 0.0002), GASTADO])
	_redondo(pomo, -0.0135, 0.0535)


func _peine() -> void:
	_bloque(Vector3(0.0, 0.0, 0.0195), Vector3(0.0062, 0.031, 0.0012), GASTADO, GASTADO)
	for lado: float in [-1.0, 1.0]:
		_bloque(Vector3(lado * 0.0056, 0.0, 0.0172), Vector3(0.0009, 0.031, 0.0026), GASTADO, GASTADO)


## Aquí el color de vértice es el de la pieza: latón la vaina y cobre la bala.
func _cartuchos() -> void:
	for i in 5:
		var perfil := []
		for a: Array in [[-0.0585, 0.0003], [-0.0555, 0.0014], [-0.05, 0.0026], [-0.042, 0.0036], [-0.036, 0.0039]]:
			perfil.append([a[0], a[1], COBRE])
		for a: Array in [[-0.036, 0.0042], [-0.029, 0.0043], [-0.0245, 0.0053], [0.0128, 0.0056], [0.0135, 0.0048], [0.0148, 0.0048], [0.0155, 0.0057], [0.0172, 0.0057]]:
			perfil.append([a[0], a[1], LATON])
		_redondo(perfil, -0.0235 + i * 0.0117)


## Pieza torneada: [z, radio, tinte].
func _redondo(perfil: Array, y: float, x := 0.0) -> void:
	_largo(perfil.map(func(a: Array) -> Array: return [a[0], y, a[1], a[1], 2.0, a[2] if a.size() > 2 else LISO]), 20, x)


func _largo(secciones: Array, lados: int, x := 0.0) -> void:
	_unir(secciones.map(func(a: Array) -> Array:
		return [Vector3(x, a[1], a[0]), Vector3.RIGHT * a[2], Vector3.UP * a[3], a[4], a[5] if a.size() > 5 else LISO]), lados)


## Caja con las aristas matadas.
func _bloque(centro: Vector3, mitad: Vector3, tinte := LISO, canto := GASTADO) -> void:
	var c := minf(minf(mitad.x, mitad.y), mitad.z) * 0.3
	var secciones := []
	for a: Array in [[-mitad.z, c, canto], [-mitad.z + c, 0.0, tinte], [mitad.z - c, 0.0, tinte], [mitad.z, c, canto]]:
		secciones.append([centro.z + a[0], centro.y, mitad.x - a[1], mitad.y - a[1], 7.0, a[2]])
	_largo(secciones, 24, centro.x)


## Barra redonda que sigue una línea.
func _varilla(puntos: Array, radio: float, tinte := LISO) -> void:
	var anillos := []
	for i in puntos.size():
		var eje: Vector3 = (puntos[mini(i + 1, puntos.size() - 1)] - puntos[maxi(i - 1, 0)]).normalized()
		var v := Vector3.FORWARD if absf(eje.z) < 0.9 else Vector3.UP
		v = (v - eje * v.dot(eje)).normalized()
		anillos.append([puntos[i], v.cross(eje) * radio, v * radio, 2.0, tinte])
	_unir(anillos, 10, false)


## Intercala secciones siguiendo una curva que pasa por todas.
func _suavizar(secciones: Array) -> Array:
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
func _unir(anillos: Array, lados: int, con_aristas := true) -> void:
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
