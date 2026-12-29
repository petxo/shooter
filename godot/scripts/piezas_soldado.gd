@tool
class_name PiezasSoldado
## Mallas low-poly del cuerpo, los cascos y las armas de los soldados. Cada pieza se hace apilando
## anillos: [altura, semiancho x, semifondo z, desplazamiento z, color]. Las articulaciones están en
## el origen de cada pieza y el frente es -Z. Las coloca figura.gd.

enum Casco { ADRIAN, ACERO }
enum Modelo { GEWEHR, BERTHIER }

const PIEL := Color(0.72, 0.55, 0.44)
const CUERO := Color(0.27, 0.18, 0.11)
const BOTA := Color(0.17, 0.13, 0.1)
const MADERA := Color(0.36, 0.22, 0.12)
const METAL := Color(0.2, 0.2, 0.21)
const NOGAL := Color(0.25, 0.175, 0.125)
const ACERO := Color(0.22, 0.22, 0.235)
const BARRO := Color(0.33, 0.28, 0.21)

const MUSLO := 0.44
const PIERNA := 0.42
const BRAZO := 0.29
## Del codo a la palma.
const ANTEBRAZO := 0.35

static var _material: StandardMaterial3D
static var _hechas := {}


## Devuelve las piezas de un uniforme: torso, cabeza, muslo, pierna, bota, brazo y antebrazo.
static func cuerpo(tela: Color, casco: Casco) -> Dictionary:
	var clave := "%s/%d" % [tela.to_html(), casco]
	if not _hechas.has(clave):
		_hechas[clave] = {
			"torso": _torso(tela),
			"cabeza": _cabeza(tela, casco),
			"muslo": _hacer(func(h: SurfaceTool) -> void:
				_apilar(h, [[-MUSLO - 0.02, 0.066, 0.07, 0.0, tela.darkened(0.15)], [-0.2, 0.082, 0.09, 0.0, tela.darkened(0.08)], [0.05, 0.088, 0.1, 0.0, tela]], 6)),
			"pierna": _hacer(func(h: SurfaceTool) -> void: _polaina(h, tela)),
			"bota": _hacer(_bota),
			"brazo": _hacer(func(h: SurfaceTool) -> void:
				_apilar(h, [[-BRAZO - 0.02, 0.048, 0.052, 0.0, tela.darkened(0.06)], [-0.1, 0.06, 0.065, 0.0, tela], [0.03, 0.062, 0.07, 0.0, tela], [0.07, 0.035, 0.045, 0.0, tela]], 6)),
			"antebrazo": _hacer(func(h: SurfaceTool) -> void:
				_apilar(h, [[-ANTEBRAZO - 0.03, 0.028, 0.034, 0.0, PIEL], [-ANTEBRAZO + 0.07, 0.036, 0.042, 0.0, PIEL]], 5)
				_apilar(h, [[-ANTEBRAZO + 0.07, 0.044, 0.048, 0.0, tela.darkened(0.18)], [-0.05, 0.05, 0.054, 0.0, tela.darkened(0.06)], [0.03, 0.046, 0.05, 0.0, tela.darkened(0.06)]], 6)),
		}
	return _hechas[clave]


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


static func _torso(tela: Color) -> ArrayMesh:
	return _hacer(func(h: SurfaceTool) -> void:
		var faldon := tela.darkened(0.12)
		_apilar(h, [[-0.24, 0.2, 0.17, 0.0, faldon], [0.02, 0.155, 0.115, 0.0, faldon]], 8)
		_apilar(h, [[0.0, 0.16, 0.12, 0.0, tela], [0.1, 0.155, 0.118, 0.0, tela], [0.32, 0.19, 0.135, 0.0, tela],
			[0.43, 0.185, 0.12, 0.0, tela], [0.5, 0.1, 0.08, 0.0, tela.darkened(0.1)], [0.55, 0.06, 0.06, 0.0, tela.darkened(0.2)]], 8)
		# Cinturón, cartucheras, tirantes y macuto.
		_apilar(h, [[0.03, 0.168, 0.13, 0.0, CUERO], [0.085, 0.166, 0.129, 0.0, CUERO]], 8)
		for lado: float in [-1.0, 1.0]:
			_apilar(h, [[0.0, 0.05, 0.03, 0.0, CUERO.lightened(0.08)], [0.1, 0.045, 0.025, 0.0, CUERO.lightened(0.08)]], 4, Transform3D(Basis.IDENTITY, Vector3(lado * 0.09, 0.0, -0.135)))
			_barra(h, Vector3(lado * 0.09, 0.08, -0.125), Vector3(lado * 0.1, 0.44, -0.125), 0.014, CUERO)
		_apilar(h, [[0.14, 0.13, 0.055, 0.0, CUERO.lightened(0.15)], [0.42, 0.13, 0.055, 0.0, CUERO.lightened(0.15)]], 4, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.18)))
		# Manta enrollada encima del macuto.
		_apilar(h, [[-0.17, 0.05, 0.05, 0.0, tela.darkened(0.3)], [0.17, 0.05, 0.05, 0.0, tela.darkened(0.3)]], 6, Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0.0, 0.46, 0.17))))


## Origen en la base del cuello.
static func _cabeza(tela: Color, casco: Casco) -> ArrayMesh:
	return _hacer(func(h: SurfaceTool) -> void:
		_apilar(h, [[-0.03, 0.05, 0.05, 0.0, PIEL], [0.07, 0.048, 0.05, 0.0, PIEL]], 6)
		_apilar(h, [[0.045, 0.045, 0.05, -0.03, PIEL], [0.09, 0.066, 0.082, -0.012, PIEL], [0.17, 0.074, 0.09, 0.0, PIEL], [0.25, 0.07, 0.085, 0.0, PIEL]], 8)
		_apilar(h, [[0.115, 0.014, 0.018, 0.0, PIEL.darkened(0.06)], [0.165, 0.007, 0.006, 0.006, PIEL]], 4, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.095)))
		for lado: float in [-1.0, 1.0]:
			_apilar(h, [[0.158, 0.012, 0.004, 0.0, Color(0.12, 0.09, 0.08)], [0.17, 0.012, 0.004, 0.0, Color(0.12, 0.09, 0.08)]], 4, Transform3D(Basis.IDENTITY, Vector3(lado * 0.032, 0.0, -0.088)))
			_barra(h, Vector3(lado * 0.078, 0.2, 0.0), Vector3(lado * 0.03, 0.045, -0.06), 0.006, CUERO)
		if casco == Casco.ADRIAN:
			var acero := tela.darkened(0.18)
			_apilar(h, [[0.107, 0.035, 0.009, 0.0, Color(0.2, 0.13, 0.09)], [0.125, 0.026, 0.009, 0.0, Color(0.2, 0.13, 0.09)]], 4, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.097)))
			_apilar(h, [[0.19, 0.125, 0.158, 0.0, acero], [0.205, 0.096, 0.122, 0.0, acero], [0.265, 0.09, 0.115, 0.0, acero], [0.315, 0.062, 0.082, 0.0, acero], [0.335, 0.02, 0.03, 0.0, acero]], 10)
			# Cresta y emblema.
			_apilar(h, [[0.3, 0.01, 0.1, 0.01, acero.lightened(0.08)], [0.345, 0.008, 0.06, 0.01, acero.lightened(0.08)]], 4)
			_apilar(h, [[0.225, 0.018, 0.006, 0.0, acero.lightened(0.2)], [0.27, 0.014, 0.006, 0.01, acero.lightened(0.2)]], 4, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.118)))
		else:
			var acero := Color(0.27, 0.29, 0.25)
			# Baja por la nuca y las orejas y sale en visera por delante.
			_apilar(h, [[0.13, 0.122, 0.09, 0.055, acero], [0.195, 0.1, 0.1, 0.02, acero]], 10)
			_apilar(h, [[0.18, 0.115, 0.148, -0.008, acero], [0.21, 0.1, 0.122, 0.0, acero], [0.28, 0.096, 0.115, 0.0, acero], [0.325, 0.068, 0.084, 0.0, acero], [0.343, 0.025, 0.03, 0.0, acero]], 10))


static func _polaina(h: SurfaceTool, tela: Color) -> void:
	var venda := tela.darkened(0.3)
	_apilar(h, [[-PIERNA, 0.043, 0.05, 0.005, BARRO], [-0.3, 0.052, 0.06, 0.012, venda.lerp(BARRO, 0.5)], [-0.12, 0.064, 0.072, 0.015, venda], [-0.02, 0.062, 0.068, 0.0, venda], [0.04, 0.056, 0.06, 0.0, tela.darkened(0.15)]], 6)


## Origen en el tobillo, para poder doblarlo.
static func _bota(h: SurfaceTool) -> void:
	_apilar(h, [[-0.08, 0.05, 0.14, -0.05, BOTA.lerp(BARRO, 0.5)], [-0.035, 0.048, 0.13, -0.045, BOTA], [0.05, 0.046, 0.058, 0.005, BOTA]], 6)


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
