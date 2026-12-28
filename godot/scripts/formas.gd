@tool
class_name Formas
## Mallas y materiales sencillos que comparten los obstáculos y el decorado.

## Toma el color de cada copia y le añade manchas y barro con ruido.
const MATERIAL_SUCIO: ShaderMaterial = preload("res://materiales/sucio.tres")

## Dibujo del relieve en sucio.gdshader.
enum Relieve { PIEDRA, MADERA, TELA }

static var _saco: ArrayMesh
static var _roca: ArrayMesh
static var _bloque: BoxMesh
static var _agua: ShaderMaterial


## Saco terrero de 1×1×1 centrado en el origen: una esfera «cuadrada» de pocos polígonos.
static func saco() -> ArrayMesh:
	if _saco == null:
		_saco = _deformar_esfera(10, 6, func(v: Vector3) -> Vector3:
			return Vector3(_cuadrar(v.x, 0.45), _cuadrar(v.y, 0.7), _cuadrar(v.z, 0.55)) * 0.5)
	return _saco


static func roca() -> ArrayMesh:
	if _roca == null:
		var ruido := FastNoiseLite.new()
		ruido.seed = 7
		ruido.frequency = 0.9
		_roca = _deformar_esfera(7, 4, func(v: Vector3) -> Vector3:
			return v * (0.5 + 0.25 * ruido.get_noise_3dv(v)))
	return _roca


static func bloque() -> BoxMesh:
	if _bloque == null:
		_bloque = BoxMesh.new()
		_bloque.material = MATERIAL_SUCIO
	return _bloque


static func material_agua() -> ShaderMaterial:
	if _agua == null:
		_agua = ShaderMaterial.new()
		_agua.shader = preload("res://materiales/agua.gdshader")
	return _agua


## Muchas copias de una malla dibujadas de una vez. «suelo» es la altura del terreno en las
## coordenadas de «posiciones»; el barro sube desde ahí. Con «a_ras», cada copia está ya en el suelo.
static func lote(malla: Mesh, posiciones: Array[Transform3D], colores: PackedColorArray, relieve: Relieve, suelo := 0.0, a_ras := false) -> MultiMeshInstance3D:
	var copias := MultiMesh.new()
	copias.transform_format = MultiMesh.TRANSFORM_3D
	copias.use_colors = true
	copias.use_custom_data = true
	copias.mesh = malla
	copias.instance_count = posiciones.size()
	for i in posiciones.size():
		copias.set_instance_transform(i, posiciones[i])
		copias.set_instance_color(i, colores[i])
		copias.set_instance_custom_data(i, Color(0.25 if a_ras else posiciones[i].origin.y - suelo, float(relieve), 0.0))
	var instancia := MultiMeshInstance3D.new()
	instancia.multimesh = copias
	return instancia


static func colocar(posicion: Vector3, giro: Vector3, tamano: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(giro).scaled_local(tamano), posicion)


## Coloca algo tumbado siguiendo la pendiente del terreno.
static func tumbar(terreno: Terreno, posicion: Vector3, giro: Vector3, tamano: Vector3) -> Transform3D:
	var pendiente := Basis(Quaternion(Vector3.UP, terreno.normal(posicion.x, posicion.z)))
	return Transform3D((pendiente * Basis.from_euler(giro)).scaled_local(tamano), posicion)


static func variar(color: Color, azar: RandomNumberGenerator, cantidad := 0.12) -> Color:
	var factor := azar.randf_range(1.0 - cantidad, 1.0 + cantidad)
	return Color(color.r * factor, color.g * factor, color.b * factor)


static func _cuadrar(valor: float, exponente: float) -> float:
	return signf(valor) * pow(absf(valor), exponente)


static func _deformar_esfera(gajos: int, anillos: int, deformar: Callable) -> ArrayMesh:
	var herramienta := SurfaceTool.new()
	herramienta.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sin suavizado: cada cara con su normal, para un aspecto low-poly.
	herramienta.set_smooth_group(-1)
	var punto := func(g: int, a: int) -> Vector3:
		var latitud := PI * a / anillos
		var longitud := TAU * g / gajos
		return deformar.call(Vector3(sin(latitud) * cos(longitud), cos(latitud), sin(latitud) * sin(longitud)))
	for a in anillos:
		for g in gajos:
			var p: Array[Vector3] = [punto.call(g, a), punto.call(g + 1, a), punto.call(g, a + 1), punto.call(g + 1, a + 1)]
			if a > 0:
				for i: int in [0, 2, 1]:
					herramienta.add_vertex(p[i])
			if a < anillos - 1:
				for i: int in [1, 2, 3]:
					herramienta.add_vertex(p[i])
	herramienta.generate_normals()
	herramienta.set_material(MATERIAL_SUCIO)
	return herramienta.commit()
