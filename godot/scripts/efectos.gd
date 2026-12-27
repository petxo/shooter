class_name Efectos
## Efectos visuales hechos con partículas y luces que se borran solas.

const COLOR_TIERRA := Color(0.3, 0.24, 0.17)
const COLOR_POLVO := Color(0.5, 0.45, 0.37)

static var _material_humo: StandardMaterial3D
static var _material_fuego: StandardMaterial3D
static var _malla_humo: QuadMesh
static var _malla_terron: BoxMesh


static func trazadora(mundo: Node, desde: Vector3, hasta: Vector3, color: Color, grosor: float) -> void:
	var longitud := desde.distance_to(hasta)
	if longitud < 0.1:
		return
	var linea := _caja(Vector3(grosor, grosor, longitud), color)
	linea.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mundo.add_child(linea)
	linea.global_transform = Transform3D(_mirar_hacia(hasta - desde), (desde + hasta) * 0.5)
	_borrar_en(linea, 0.06)


## Bala contra el escenario: agujero, terrones, polvo y sonido.
static func impacto_escenario(mundo: Node, impacto: Dictionary) -> void:
	var punto: Vector3 = impacto.position
	var normal: Vector3 = impacto.normal
	var agujero := _caja(Vector3(0.05, 0.05, 0.01), Color(0.08, 0.07, 0.06))
	impacto.collider.add_child(agujero)
	agujero.global_transform = Transform3D(_mirar_hacia(normal), punto + normal * 0.004)
	_borrar_en(agujero, 12.0)
	_terrones(mundo, punto, normal, 10, 3.0, 0.035)
	_polvo(mundo, punto, normal, 6, 0.9, 0.35, COLOR_POLVO)
	Sonidos.reproducir(mundo, Sonidos.IMPACTO_TIERRA, punto, -6.0)


## Bala contra un enemigo: solo polvo del uniforme.
static func impacto_cuerpo(mundo: Node, punto: Vector3, normal: Vector3) -> void:
	_polvo(mundo, punto, normal, 5, 0.5, 0.22, Color(0.42, 0.36, 0.3))


static func disparo(mundo: Node, punto: Vector3, direccion: Vector3) -> void:
	_luz(mundo, punto, Color(1.0, 0.7, 0.3), 6.0, 6.0, 0.06)
	_llama(mundo, punto + direccion * 0.12, 0.35, 0.05)
	_polvo(mundo, punto, direccion, 4, 0.8, 0.18, Color(0.62, 0.61, 0.58))


## Proyectil de artillería. Es solo ambiente: no hace daño.
static func explosion(mundo: Node, punto: Vector3, escala := 1.0) -> void:
	_luz(mundo, punto + Vector3.UP * 1.5 * escala, Color(1.0, 0.6, 0.25), 12.0 * escala, 30.0 * escala, 0.18)
	_llama(mundo, punto + Vector3.UP * 1.2 * escala, 5.0 * escala, 0.12)
	_terrones(mundo, punto, Vector3.UP, 60, 16.0 * sqrt(escala), 0.12 * escala)
	# Un surtidor alto y una nube baja que se queda más tiempo.
	_polvo(mundo, punto, Vector3.UP, 30, 2.6 * escala, 2.4 * escala, COLOR_TIERRA, 17.0 * escala)
	_polvo(mundo, punto + Vector3.UP, Vector3.UP, 16, 5.0 * escala, 4.0 * escala, COLOR_POLVO, 4.0 * escala)
	Sonidos.reproducir(mundo, Sonidos.EXPLOSION_CERCANA, punto, 6.0)


## Tierra que se desprende del parapeto y cae sobre la trinchera.
static func lluvia_tierra(mundo: Node, punto: Vector3) -> void:
	for lado: float in [-1.0, 1.0]:
		_terrones(mundo, punto + Vector3(randf_range(-0.8, 0.8), 0.0, lado * 1.1), Vector3.DOWN, 14, 1.2, 0.05)
	_polvo(mundo, punto, Vector3.DOWN, 6, 1.2, 1.6, COLOR_POLVO, 1.0)


static func _terrones(mundo: Node, punto: Vector3, direccion: Vector3, cantidad: int, velocidad: float, tamano: float) -> void:
	if _malla_terron == null:
		_malla_terron = BoxMesh.new()
		_malla_terron.size = Vector3.ONE
		_malla_terron.material = _material(COLOR_TIERRA)
	var terrones := _estallido(direccion, cantidad, 1.6, velocidad)
	terrones.mesh = _malla_terron
	terrones.spread = 35.0
	terrones.gravity = Vector3.DOWN * 9.8
	terrones.scale_amount_min = tamano * 0.4
	terrones.scale_amount_max = tamano
	_lanzar(mundo, terrones, punto)


static func _polvo(mundo: Node, punto: Vector3, direccion: Vector3, cantidad: int, vida: float, tamano: float, color: Color, velocidad := 1.6) -> void:
	var polvo := _estallido(direccion, cantidad, vida, velocidad)
	polvo.mesh = malla_humo()
	polvo.spread = 25.0
	polvo.gravity = Vector3(0.25, 0.1, 0.0)
	polvo.damping_min = velocidad * 0.9
	polvo.damping_max = velocidad * 1.4
	polvo.angle_max = 360.0
	polvo.scale_amount_min = tamano * 0.6
	polvo.scale_amount_max = tamano * 1.2
	var crecer := Curve.new()
	crecer.max_value = 2.0
	crecer.add_point(Vector2(0.0, 0.4))
	crecer.add_point(Vector2(1.0, 2.0))
	polvo.scale_amount_curve = crecer
	var desvanecer := Gradient.new()
	desvanecer.set_color(0, Color(color, 0.75))
	desvanecer.set_color(1, Color(color, 0.0))
	polvo.color_ramp = desvanecer
	_lanzar(mundo, polvo, punto)


static func _estallido(direccion: Vector3, cantidad: int, vida: float, velocidad: float) -> CPUParticles3D:
	var particulas := CPUParticles3D.new()
	particulas.emitting = false
	particulas.one_shot = true
	particulas.explosiveness = 0.95
	particulas.amount = cantidad
	particulas.lifetime = vida
	particulas.direction = direccion
	particulas.initial_velocity_min = velocidad * 0.3
	particulas.initial_velocity_max = velocidad
	particulas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particulas


static func _lanzar(mundo: Node, particulas: CPUParticles3D, punto: Vector3) -> void:
	mundo.add_child(particulas)
	particulas.global_position = punto
	particulas.emitting = true
	_borrar_en(particulas, particulas.lifetime * 1.2)


static func _llama(mundo: Node, punto: Vector3, tamano: float, segundos: float) -> void:
	if _material_fuego == null:
		_material_fuego = _material_difuso(BaseMaterial3D.BILLBOARD_ENABLED)
		_material_fuego.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_material_fuego.albedo_color = Color(1.0, 0.72, 0.35)
	var llama := MeshInstance3D.new()
	llama.mesh = QuadMesh.new()
	llama.mesh.size = Vector2.ONE * tamano
	llama.material_override = _material_fuego
	mundo.add_child(llama)
	llama.global_position = punto
	_borrar_en(llama, segundos)


static func _luz(mundo: Node, punto: Vector3, color: Color, energia: float, alcance: float, segundos: float) -> void:
	var luz := OmniLight3D.new()
	luz.light_color = color
	luz.light_energy = energia
	luz.omni_range = alcance
	mundo.add_child(luz)
	luz.global_position = punto
	luz.create_tween().tween_property(luz, "light_energy", 0.0, segundos)
	_borrar_en(luz, segundos)


## Plano con una mancha difusa que mira a la cámara; lo comparten el polvo y las columnas de humo.
static func malla_humo() -> QuadMesh:
	if _malla_humo == null:
		_material_humo = _material_difuso(BaseMaterial3D.BILLBOARD_PARTICLES)
		_material_humo.billboard_keep_scale = true
		_material_humo.vertex_color_use_as_albedo = true
		_material_humo.vertex_color_is_srgb = true
		# Se desvanece al tocar el suelo o las paredes en vez de cortarse en seco.
		_material_humo.proximity_fade_enabled = true
		_material_humo.proximity_fade_distance = 0.4
		_malla_humo = QuadMesh.new()
		_malla_humo.material = _material_humo
	return _malla_humo


static func _material_difuso(orientacion: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	var degradado := Gradient.new()
	degradado.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	degradado.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var textura := GradientTexture2D.new()
	textura.gradient = degradado
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = textura
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = orientacion
	return material


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material


static func _caja(tamano: Vector3, color: Color) -> MeshInstance3D:
	var malla := BoxMesh.new()
	malla.size = tamano
	var caja := MeshInstance3D.new()
	caja.mesh = malla
	caja.material_override = _material(color)
	caja.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return caja


static func _mirar_hacia(direccion: Vector3) -> Basis:
	var d := direccion.normalized()
	# looking_at falla si la dirección es paralela al vector «arriba».
	return Basis.looking_at(d, Vector3.RIGHT if absf(d.y) > 0.99 else Vector3.UP)


static func _borrar_en(nodo: Node, segundos: float) -> void:
	# El tween pertenece al nodo: si se borra antes, no queda nada pendiente.
	nodo.create_tween().tween_callback(nodo.queue_free).set_delay(segundos)
