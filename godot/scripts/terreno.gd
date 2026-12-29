@tool
class_name Terreno
extends StaticBody3D
## Terreno de barro generado por código: relieve suave, cráteres colocados a mano (nodos Crater
## hijos) y otros aleatorios que respetan obstáculos y zonas llanas. La semilla es fija: el nivel
## es siempre el mismo. Debe ir antes que los obstáculos en el árbol, porque se apoyan en él.

const GRUPO := "terreno"
## Los nodos de este grupo se colocan sobre el suelo. Pueden tener una propiedad «altura_base».
const GRUPO_APOYADOS := "apoyados"
const PASO := 0.5
const BORDE := 4.0

@export var regenerar := false:
	set(_valor):
		if is_node_ready():
			generar()
@export var semilla := 1918
@export var material: Material
## Zona con detalle, en metros (x, z). Más allá hay una llanura de poco detalle.
@export var zona := Rect2(-30.0, -70.0, 60.0, 94.0)
## Donde se reparten los cráteres aleatorios y el decorado. Cambiarla los cambia todos de sitio.
@export var zona_azar := Rect2(-30.0, -70.0, 60.0, 80.0)
## Zona de juego: aquí los cráteres aleatorios son pequeños y no estorban.
@export var zona_juego := Rect2(-13.5, -60.0, 27.0, 73.0)
@export var altura_relieve := 0.45
@export var crateres_aleatorios := 70
## Círculos sin relieve: x y z son el centro; la componente y, el radio.
@export var llanos: Array[Vector3] = []

var _columnas := 0
var _filas := 0
var _alturas := PackedFloat32Array()
var _ruido := FastNoiseLite.new()
var _generado: Node3D
var _manchas: Image
var _grumos: Image


## Punto del suelo bajo «punto». Si la escena no tiene terreno, lo devuelve sin cambios.
static func suelo(nodo: Node, punto: Vector3) -> Vector3:
	var terreno := nodo.get_tree().get_first_node_in_group(GRUPO) as Terreno
	return punto if terreno == null else Vector3(punto.x, terreno.altura(punto.x, punto.z), punto.z)


func _enter_tree() -> void:
	add_to_group(GRUPO)


func _ready() -> void:
	generar()


func altura(x: float, z: float) -> float:
	var c := clampf((x - zona.position.x) / PASO, 0.0, _columnas - 1.001)
	var f := clampf((z - zona.position.y) / PASO, 0.0, _filas - 1.001)
	var i := int(f) * _columnas + int(c)
	var u := c - int(c)
	var v := f - int(f)
	# Misma división en triángulos que la malla, para que la altura sea exacta.
	if u + v <= 1.0:
		return _alturas[i] + u * (_alturas[i + 1] - _alturas[i]) + v * (_alturas[i + _columnas] - _alturas[i])
	var opuesto := _alturas[i + _columnas + 1]
	return opuesto + (1.0 - u) * (_alturas[i + _columnas] - opuesto) + (1.0 - v) * (_alturas[i + 1] - opuesto)


func normal(x: float, z: float) -> Vector3:
	return Vector3(altura(x - PASO, z) - altura(x + PASO, z), 2.0 * PASO, altura(x, z - PASO) - altura(x, z + PASO)).normalized()


func generar() -> void:
	if _generado != null:
		_generado.free()
	_generado = Node3D.new()
	add_child(_generado, false, Node.INTERNAL_MODE_FRONT)
	_columnas = int(zona.size.x / PASO) + 1
	_filas = int(zona.size.y / PASO) + 1
	_alturas.resize(_columnas * _filas)
	_ruido.seed = semilla
	_ruido.frequency = 0.07
	_ruido.fractal_octaves = 3

	_aplicar_relieve()
	for crater: Crater in find_children("*", "Crater", false):
		_excavar(Vector2(crater.position.x, crater.position.z), crater.radio, crater.profundidad)
	_excavar_aleatorios()
	for trinchera: Trinchera in _trincheras():
		for i in _alturas.size():
			var p := _vertice(i % _columnas, i / _columnas)
			_alturas[i] = trinchera.excavar(p.x, p.z, p.y)
	_suavizar_borde()
	_construir()
	for trinchera: Trinchera in _trincheras():
		trinchera.revestir(self)
	_apoyar_nodos()


func _trincheras() -> Array[Node]:
	return find_children("*", "Trinchera", false)


## Indica si un punto cae en una trinchera o a menos de «margen» de ella.
func cerca_de_trinchera(x: float, z: float, margen: float) -> bool:
	return _trincheras().any(func(t: Trinchera) -> bool: return t.distancia(x, z) < t.ancho * 0.5 + margen)


## Sitios bajos y llanos, donde barro.gdshader puede poner agua.
func encharcable(x: float, z: float) -> bool:
	var c := clampi(roundi((x - zona.position.x) / PASO), 0, _columnas - 1)
	var f := clampi(roundi((z - zona.position.y) / PASO), 0, _filas - 1)
	return _hundimiento(c, f) > 0.0 and normal(x, z).y > 0.96


## Altura del agua sobre un punto del suelo, o -INF si está seco.
func nivel_agua(punto: Vector3) -> float:
	for crater: Crater in find_children("*", "Crater", false):
		var nivel := _nivel_crater(crater)
		var lejos := Vector2(punto.x - crater.position.x, punto.z - crater.position.z).abs()
		if crater.con_agua and maxf(lejos.x, lejos.y) < crater.radio * 0.6 and punto.y < nivel:
			return nivel
	return punto.y if _agua_charco(punto.x, punto.z) > 0.5 else -INF


## La misma cuenta que hace barro.gdshader para dibujar los charcos.
func _agua_charco(x: float, z: float) -> float:
	var barro := material as ShaderMaterial
	var textura := barro.get_shader_parameter("manchas") as Texture2D
	if _manchas == null and textura != null:
		# El motor genera el ruido en segundo plano: al principio puede no estar.
		_manchas = textura.get_image()
	if _manchas == null:
		return 0.0
	var mancha := _leer(_manchas, x * 0.031, z * 0.031) * 0.65 + _leer(_manchas, z * 0.113 + 0.37, x * 0.113 + 0.37) * 0.35
	var bajo := _bajo(x, z)
	var hondo := smoothstep(0.1, -1.0, altura(x, z))
	var mojado := smoothstep(0.62, 0.42, mancha + (0.5 - _parametro(barro, "humedad")) * 0.5 - hondo * 0.3)
	var nivel := mancha + (0.5 - _parametro(barro, "charcos")) * 0.3 + (0.5 - bajo) * 0.3
	if _grumos == null:
		_grumos = (barro.get_shader_parameter("detalle_altura") as Texture2D).get_image()
		_grumos.decompress()
	nivel += (_leer(_grumos, x * 0.45, z * 0.45) - 0.645) * 0.12
	return smoothstep(0.43, 0.39, nivel) * smoothstep(0.3, 0.5, bajo) * smoothstep(0.95, 0.995, normal(x, z).y) * mojado


func _parametro(barro: ShaderMaterial, nombre: String) -> float:
	var valor: Variant = barro.get_shader_parameter(nombre)
	return 0.5 if valor == null else float(valor)


func _leer(imagen: Image, u: float, v: float) -> float:
	return imagen.get_pixel(int(fposmod(u, 1.0) * imagen.get_width()), int(fposmod(v, 1.0) * imagen.get_height())).r


## Verde del color de vértice, interpolado.
func _bajo(x: float, z: float) -> float:
	var c := clampf((x - zona.position.x) / PASO, 0.0, _columnas - 1.001)
	var f := clampf((z - zona.position.y) / PASO, 0.0, _filas - 1.001)
	var valor := func(dc: int, df: int) -> float: return smoothstep(-0.05, 0.12, _hundimiento(int(c) + dc, int(f) + df))
	return lerpf(lerpf(valor.call(0, 0), valor.call(1, 0), c - int(c)), lerpf(valor.call(0, 1), valor.call(1, 1), c - int(c)), f - int(f))


func _nivel_crater(crater: Crater) -> float:
	return altura(crater.position.x, crater.position.z) + crater.profundidad * 0.16


## Mallas del suelo y del agua de los cráteres.
func mallas() -> Array[Node]:
	return _generado.get_children()


## Triángulos dentro de «limites», para calcular la navegación.
func caras(limites: Rect2) -> PackedVector3Array:
	var salida := PackedVector3Array()
	for f in _filas - 1:
		for c in _columnas - 1:
			var p := _vertice(c, f)
			if limites.has_point(Vector2(p.x, p.z)):
				_agregar_celda(salida, c, f)
	return salida


func _vertice(c: int, f: int) -> Vector3:
	return Vector3(zona.position.x + c * PASO, _alturas[f * _columnas + c], zona.position.y + f * PASO)


func _agregar_celda(salida: PackedVector3Array, c: int, f: int) -> void:
	var a := _vertice(c, f)
	var b := _vertice(c + 1, f)
	var d := _vertice(c, f + 1)
	var e := _vertice(c + 1, f + 1)
	salida.append_array([a, b, d, b, e, d])


func _aplicar_relieve() -> void:
	for f in _filas:
		for c in _columnas:
			var x := zona.position.x + c * PASO
			var z := zona.position.y + f * PASO
			var fuerza := 1.0
			for llano in llanos:
				var distancia := Vector2(x - llano.x, z - llano.z).length()
				fuerza = minf(fuerza, smoothstep(llano.y, llano.y + 3.0, distancia))
			_alturas[f * _columnas + c] = _ruido.get_noise_2d(x, z) * altura_relieve * 2.0 * fuerza


func _excavar(centro: Vector2, radio: float, profundidad: float) -> void:
	var alcance := radio * 1.6
	var c0 := maxi(0, int((centro.x - alcance - zona.position.x) / PASO))
	var c1 := mini(_columnas - 1, int((centro.x + alcance - zona.position.x) / PASO) + 1)
	var f0 := maxi(0, int((centro.y - alcance - zona.position.y) / PASO))
	var f1 := mini(_filas - 1, int((centro.y + alcance - zona.position.y) / PASO) + 1)
	for f in range(f0, f1 + 1):
		for c in range(c0, c1 + 1):
			var t := Vector2(zona.position.x + c * PASO, zona.position.y + f * PASO).distance_to(centro) / radio
			var hueco := -pow(1.0 - t * t, 2.0) if t < 1.0 else 0.0
			# Tierra levantada alrededor: es lo que de verdad cubre a quien se agacha.
			var reborde := 0.3 * exp(-pow((t - 1.1) / 0.2, 2.0))
			_alturas[f * _columnas + c] += profundidad * (hueco + reborde)


func _excavar_aleatorios() -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	for i in crateres_aleatorios:
		var centro := Vector2(
			azar.randf_range(zona_azar.position.x, zona_azar.end.x), azar.randf_range(zona_azar.position.y, zona_azar.end.y))
		var en_juego := zona_juego.grow(3.0).has_point(centro)
		var radio := azar.randf_range(0.9, 2.0) if en_juego else azar.randf_range(1.5, 4.5)
		var profundidad := radio * azar.randf_range(0.2, 0.3)
		if cerca_de_trinchera(centro.x, centro.y, radio * 1.6):
			continue
		if not en_juego or _hay_sitio(centro, radio):
			_excavar(centro, radio, profundidad)


func _hay_sitio(centro: Vector2, radio: float) -> bool:
	for llano in llanos:
		if centro.distance_to(Vector2(llano.x, llano.z)) < llano.y + radio:
			return false
	for crater: Crater in find_children("*", "Crater", false):
		if centro.distance_to(Vector2(crater.position.x, crater.position.z)) < (crater.radio + radio) * 1.4:
			return false
	for nodo: Node3D in get_tree().get_nodes_in_group(GRUPO_APOYADOS):
		var medio: float = nodo.tamano.x * 0.5 if nodo is Obstaculo else 0.5
		if centro.distance_to(Vector2(nodo.global_position.x, nodo.global_position.z)) < medio + radio * 1.3 + 1.0:
			return false
	return true


## Lleva el borde a cero para que encaje con la llanura exterior.
func _suavizar_borde() -> void:
	for f in _filas:
		for c in _columnas:
			var distancia := minf(mini(c, _columnas - 1 - c), mini(f, _filas - 1 - f)) * PASO
			if distancia < BORDE:
				_alturas[f * _columnas + c] *= smoothstep(0.0, BORDE, distancia)


func _construir() -> void:
	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	var indices := PackedInt32Array()
	for f in _filas:
		for c in _columnas:
			var i := f * _columnas + c
			vertices.append(_vertice(c, f))
			var dx := _alturas[i + (1 if c < _columnas - 1 else 0)] - _alturas[i - (1 if c > 0 else 0)]
			var dz := _alturas[i + (_columnas if f < _filas - 1 else 0)] - _alturas[i - (_columnas if f > 0 else 0)]
			normales.append(Vector3(-dx, 2.0 * PASO, -dz).normalized())
			# Datos para barro.gdshader: rojo, cuánto se hunde; verde, si está más bajo que alrededor.
			var hondura := smoothstep(0.1, -1.0, _alturas[i])
			colores.append(Color(hondura, smoothstep(-0.05, 0.12, _hundimiento(c, f)), 0.0))
			if c < _columnas - 1 and f < _filas - 1:
				indices.append_array([i, i + 1, i + _columnas, i + 1, i + _columnas + 1, i + _columnas])
	_agregar_malla(vertices, normales, colores, indices)
	_construir_llanura()

	var forma := ConcavePolygonShape3D.new()
	forma.set_faces(caras(zona))
	var colision := CollisionShape3D.new()
	colision.shape = forma
	# Las formas de colisión tienen que ser hijas directas del cuerpo.
	var anterior := get_node_or_null("Colision")
	if anterior != null:
		anterior.free()
	colision.name = "Colision"
	add_child(colision)

	for crater: Crater in find_children("*", "Crater", false):
		if crater.con_agua:
			_agregar_charco(crater)


## Metros que un vértice queda por debajo de la media de su entorno.
func _hundimiento(c: int, f: int) -> float:
	const RADIO := 4
	var suma := 0.0
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var vecina_c := clampi(c + d.x * RADIO, 0, _columnas - 1)
		var vecina_f := clampi(f + d.y * RADIO, 0, _filas - 1)
		suma += _alturas[vecina_f * _columnas + vecina_c]
	return suma / 8.0 - _alturas[f * _columnas + c]


## Anillo exterior de poco detalle, que se pierde en la niebla.
func _construir_llanura() -> void:
	const CELDA := 10.0
	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	var indices := PackedInt32Array()
	var exterior := zona.grow(120.0)
	for f in int(exterior.size.y / CELDA):
		for c in int(exterior.size.x / CELDA):
			var esquina := exterior.position + Vector2(c, f) * CELDA
			if zona.has_point(esquina + Vector2.ONE * CELDA * 0.5):
				continue
			var n := vertices.size()
			for d: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				vertices.append(Vector3(esquina.x + d.x * CELDA, 0.0, esquina.y + d.y * CELDA))
				normales.append(Vector3.UP)
				colores.append(Color(0.0, 0.5, 0.0))
			indices.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2])
	_agregar_malla(vertices, normales, colores, indices)


func _agregar_malla(vertices: PackedVector3Array, normales: PackedVector3Array, colores: PackedColorArray, indices: PackedInt32Array) -> void:
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = vertices
	datos[Mesh.ARRAY_NORMAL] = normales
	datos[Mesh.ARRAY_COLOR] = colores
	datos[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	malla.surface_set_material(0, material)
	var instancia := MeshInstance3D.new()
	instancia.mesh = malla
	_generado.add_child(instancia)


func _agregar_charco(crater: Crater) -> void:
	var agua := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	# Más ancho que el agua: el propio terreno recorta la orilla.
	plano.size = Vector2.ONE * crater.radio * 1.2
	plano.material = Formas.material_agua()
	agua.mesh = plano
	_generado.add_child(agua)
	agua.position = Vector3(crater.position.x,
		_nivel_crater(crater), crater.position.z)


func _apoyar_nodos() -> void:
	for crater: Crater in find_children("*", "Crater", false):
		crater.position.y = altura(crater.position.x, crater.position.z)
	for nodo: Node3D in get_tree().get_nodes_in_group(GRUPO_APOYADOS):
		# En el editor los scripts que no son @tool no dan su altura_base; se dejan como están.
		if Engine.is_editor_hint() and not nodo is Obstaculo:
			continue
		var base: Variant = nodo.get("altura_base")
		var suelo_nodo := altura(nodo.global_position.x, nodo.global_position.z)
		nodo.global_position.y = suelo_nodo + (0.0 if base == null else float(base))
