@tool
class_name PiezasSoldado
## Armas de los soldados. Lo generado por código se hace apilando anillos: [altura, semiancho x,
## semifondo z, desplazamiento z, color]. El frente es -Z. Las coloca figura.gd.

enum Modelo { GEWEHR, BERTHIER }

const NOGAL := Color(0.25, 0.175, 0.125)
const ACERO := Color(0.22, 0.22, 0.235)

static var _material: StandardMaterial3D
static var _hechas := {}


## Origen en la empuñadura; el cañón apunta a -Z.
static func fusil(modelo: Modelo) -> ArrayMesh:
	return _berthier() if modelo == Modelo.BERTHIER else _gewehr()


## Modelo ajeno, con sus texturas: ver modelos/gewehr/LICENCIA.md.
static func _gewehr() -> ArrayMesh:
	if not _hechas.has("gewehr"):
		var malla: ArrayMesh = preload("res://modelos/gewehr/gewehr.obj").duplicate()
		malla.surface_set_material(0, preload("res://modelos/gewehr/gewehr.tres"))
		_hechas["gewehr"] = malla
	return _hechas["gewehr"]


## Versión ligera del fusil del jugador. Las medidas son las de modelos/berthier, en las coordenadas
## del nodo Fusil (línea de mira en y = 0); «sitio» lleva el origen a la empuñadura.
static func _berthier() -> ArrayMesh:
	if not _hechas.has("berthier"):
		_hechas["berthier"] = _hacer(func(h: SurfaceTool) -> void:
			var sitio := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.055, -0.115))
			var largo := sitio * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
			# Culata, garganta y caña.
			_apilar(h, [[-0.39, 0.015, 0.049, -0.146, ACERO], [-0.38, 0.0165, 0.051, -0.144, NOGAL], [-0.27, 0.017, 0.041, -0.112, NOGAL],
				[-0.19, 0.017, 0.0257, -0.09, NOGAL], [-0.15, 0.017, 0.022, -0.0765, NOGAL], [-0.1, 0.017, 0.0225, -0.0595, NOGAL],
				[-0.03, 0.017, 0.0235, -0.0575, NOGAL], [0.01, 0.017, 0.0285, -0.05, NOGAL], [0.09, 0.0162, 0.0212, -0.039, NOGAL],
				[0.17, 0.0124, 0.0162, -0.0328, NOGAL], [0.29, 0.0101, 0.013, -0.0285, NOGAL], [0.49, 0.0099, 0.011, -0.0245, NOGAL]], 6, largo)
			# Cañón y cajón de mecanismos, con el remate del cerrojo.
			_apilar(h, [[-0.088, 0.0095, 0.0095, -0.0255, ACERO], [-0.05, 0.0095, 0.0095, -0.0235, ACERO], [-0.045, 0.012, 0.012, -0.023, ACERO],
				[0.08, 0.012, 0.012, -0.022, ACERO], [0.1, 0.0095, 0.0095, -0.021, ACERO], [0.49, 0.007, 0.007, -0.0195, ACERO], [0.555, 0.006, 0.006, -0.029, ACERO]], 6, largo)
			for zuncho: Array in [[0.284, 0.0135, 0.0155, -0.027], [0.491, 0.0125, 0.0135, -0.023]]:
				_apilar(h, [[zuncho[0], zuncho[1], zuncho[2], zuncho[3], ACERO], [zuncho[0] + 0.018, zuncho[1], zuncho[2], zuncho[3], ACERO]], 6, largo)
			# Alza y punto de mira.
			_apilar(h, [[0.134, 0.008, 0.007, -0.012, ACERO], [0.215, 0.008, 0.004, -0.015, ACERO]], 4, largo)
			_apilar(h, [[0.534, 0.002, 0.0115, -0.0115, ACERO], [0.546, 0.002, 0.0115, -0.0115, ACERO]], 4, largo)
			# Palanca caída, con su pomo, y guardamonte.
			_barra(h, sitio * Vector3(0.008, -0.02, 0.0), sitio * Vector3(0.024, -0.028, 0.0), 0.005, ACERO)
			_apilar(h, [[-0.092, 0.004, 0.004, 0.0, ACERO], [-0.082, 0.0085, 0.0085, 0.0, ACERO], [-0.072, 0.005, 0.005, 0.0, ACERO], [-0.022, 0.0045, 0.0045, 0.0, ACERO]], 5,
				sitio * Transform3D(Basis.IDENTITY, Vector3(0.025, 0.0, -0.002)))
			for tramo: Array in [[0.028, -0.078, 0.045, -0.104], [0.045, -0.104, 0.085, -0.104], [0.085, -0.104, 0.108, -0.08], [0.066, -0.075, 0.07, -0.1]]:
				_barra(h, sitio * Vector3(0.0, tramo[1], tramo[0]), sitio * Vector3(0.0, tramo[3], tramo[2]), 0.003, ACERO))
	return _hechas["berthier"]


## MG 08: modelo ajeno (modelos/mg08/LICENCIA.md), con patas altas, cinta y caja nuestras. Origen
## entre los puños, a 1,2 m del suelo.
static func ametralladora() -> ArrayMesh:
	if not _hechas.has("ametralladora"):
		var malla := _hacer(func(h: SurfaceTool) -> void:
			var verde := Color(0.29, 0.31, 0.25)
			for pie: Vector3 in [Vector3(-0.36, -1.22, -0.82), Vector3(0.36, -1.22, -0.82), Vector3(0.0, -1.22, -0.1)]:
				_barra(h, Vector3(0.0, -0.2, -0.66), pie, 0.022, verde)
			_apilar(h, [[-0.26, 0.045, 0.045, 0.0, verde], [-0.17, 0.05, 0.05, 0.0, verde], [-0.05, 0.03, 0.04, 0.0, verde]], 6, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.66)))
			# Cinta de munición y su caja.
			var lona := Color(0.62, 0.53, 0.33)
			_barra(h, Vector3(0.05, 0.02, -0.47), Vector3(0.17, -0.03, -0.47), 0.02, lona)
			_barra(h, Vector3(0.17, -0.03, -0.47), Vector3(0.2, -0.28, -0.47), 0.02, lona)
			_apilar(h, [[-0.44, 0.055, 0.14, 0.0, NOGAL], [-0.27, 0.055, 0.14, 0.0, NOGAL]], 4, Transform3D(Basis.IDENTITY, Vector3(0.2, 0.0, -0.47)))
			_barra(h, Vector3(0.02, -0.26, -0.62), Vector3(0.2, -0.4, -0.5), 0.012, verde))
		malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://modelos/mg08/mg08.obj").surface_get_arrays(0))
		malla.surface_set_material(1, _material)
		_hechas["ametralladora"] = malla
	return _hechas["ametralladora"]


static func _barra(h: SurfaceTool, desde: Vector3, hasta: Vector3, radio: float, color: Color) -> void:
	var eje := hasta - desde
	_apilar(h, [[0.0, radio, radio, 0.0, color], [eje.length(), radio, radio, 0.0, color]], 4,
		Transform3D(Basis(Quaternion(Vector3.UP, eje.normalized())), desde))


static func _apilar(h: SurfaceTool, anillos: Array, lados: int, sitio := Transform3D.IDENTITY) -> void:
	# El semiancho se mide hasta la cara, no hasta la esquina.
	var ajuste := 1.0 / cos(PI / lados)
	var punto := func(i: int, g: int) -> Vector3:
		var a: Array = anillos[i]
		var angulo := TAU * (g + 0.5) / lados
		return sitio * Vector3(cos(angulo) * a[1] * ajuste, a[0], sin(angulo) * a[2] * ajuste + a[3])
	var poner := func(i: int, p: Vector3) -> void:
		h.set_color(anillos[i][4])
		h.add_vertex(p)
	var ultimo := anillos.size() - 1
	for g in lados:
		for i in ultimo:
			for v: Array in [[i + 1, g], [i, g], [i + 1, g + 1], [i + 1, g + 1], [i, g], [i, g + 1]]:
				poner.call(v[0], punto.call(v[0], v[1]))
		poner.call(ultimo, sitio * Vector3(0.0, anillos[ultimo][0], anillos[ultimo][3]))
		poner.call(ultimo, punto.call(ultimo, g))
		poner.call(ultimo, punto.call(ultimo, g + 1))
		poner.call(0, sitio * Vector3(0.0, anillos[0][0], anillos[0][3]))
		poner.call(0, punto.call(0, g + 1))
		poner.call(0, punto.call(0, g))


static func _hacer(construir: Callable) -> ArrayMesh:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.95
		# Arrugas suaves del paño. Sin UV en las mallas, el dibujo se proyecta por los tres ejes.
		_material.normal_enabled = true
		_material.normal_texture = preload("res://materiales/relieve.tres")
		_material.normal_scale = 0.3
		_material.roughness_texture = preload("res://materiales/rugosidad.tres")
		_material.uv1_triplanar = true
		_material.uv1_scale = Vector3.ONE * 3.0
	var herramienta := SurfaceTool.new()
	herramienta.begin(Mesh.PRIMITIVE_TRIANGLES)
	herramienta.set_smooth_group(-1)
	construir.call(herramienta)
	herramienta.generate_normals()
	herramienta.set_material(_material)
	return herramienta.commit()
