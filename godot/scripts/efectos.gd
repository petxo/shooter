class_name Efectos
## Efectos visuales hechos con partículas y luces que se borran solas.

## Lo que quema emite por encima del umbral de resplandor del entorno (glow_hdr_threshold en
## nivel.tscn); el resto de la escena queda por debajo y no resplandece.
const BRILLO_FUEGO := 36.0
const BRILLO_TRAZADORA := 8.0
const BRILLO_CHISPA := 4.0

const COLOR_TIERRA := Color(0.3, 0.24, 0.17)
const COLOR_POLVO := Color(0.5, 0.45, 0.37)
const COLOR_AGUA := Color(0.5, 0.5, 0.48)

static var _material_humo: StandardMaterial3D
static var _material_fuego: StandardMaterial3D
static var _malla_humo: QuadMesh
static var _malla_terron: BoxMesh
static var _malla_gota: BoxMesh
static var _malla_chispa: BoxMesh


static func trazadora(mundo: Node, desde: Vector3, hasta: Vector3, color: Color, grosor: float) -> void:
	var longitud := desde.distance_to(hasta)
	if longitud < 0.1:
		return
	var linea := _caja(Vector3(grosor, grosor, longitud), _emisivo(color, BRILLO_TRAZADORA))
	linea.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mundo.add_child(linea)
	linea.global_transform = Transform3D(_mirar_hacia(hasta - desde), (desde + hasta) * 0.5)
	_borrar_en(linea, 0.06)


## Bala contra el escenario: agujero, terrones, polvo y sonido. En el agua, salpicadura.
static func impacto_escenario(mundo: Node, impacto: Dictionary) -> void:
	var punto: Vector3 = impacto.position
	var normal: Vector3 = impacto.normal
	if impacto.collider is Terreno:
		var nivel: float = impacto.collider.nivel_agua(punto)
		if nivel > -INF:
			impacto_agua(mundo, Vector3(punto.x, nivel, punto.z))
			return
	var agujero := _caja(Vector3(0.05, 0.05, 0.01), Color(0.08, 0.07, 0.06))
	impacto.collider.add_child(agujero)
	agujero.global_transform = Transform3D(_mirar_hacia(normal), punto + normal * 0.004)
	_borrar_en(agujero, 12.0)
	_terrones(mundo, punto, normal, 10, 3.0, 0.035)
	_polvo(mundo, punto, normal, 6, 0.9, 0.35, COLOR_POLVO)
	Sonidos.reproducir(mundo, Sonidos.IMPACTO_TIERRA, punto, -6.0)


## Bala en un charco: columna de gotas, corona baja, neblina y anillos en la superficie.
static func impacto_agua(mundo: Node, punto: Vector3) -> void:
	if _malla_gota == null:
		_malla_gota = BoxMesh.new()
		_malla_gota.size = Vector3(0.6, 1.8, 0.6)
		var agua := _material(COLOR_AGUA.darkened(0.45))
		agua.roughness = 0.15
		_malla_gota.material = agua
	for forma: Vector3 in [Vector3(26, 5.2, 8), Vector3(24, 2.6, 52)]:
		var gotas := _estallido(Vector3.UP, int(forma.x), 0.8, forma.y)
		gotas.mesh = _malla_gota
		gotas.spread = forma.z
		gotas.gravity = Vector3.DOWN * 9.8
		gotas.scale_amount_min = 0.012
		gotas.scale_amount_max = 0.032
		_lanzar(mundo, gotas, punto)
	_polvo(mundo, punto + Vector3.UP * 0.1, Vector3.UP, 5, 0.5, 0.3, COLOR_AGUA, 2.2)
	Reflejo.salpicar(mundo, punto)
	Sonidos.reproducir(mundo, Sonidos.IMPACTO_AGUA, punto, -4.0)


## Bala contra un enemigo: solo polvo del uniforme.
static func impacto_cuerpo(mundo: Node, punto: Vector3, normal: Vector3) -> void:
	_polvo(mundo, punto, normal, 5, 0.5, 0.22, Color(0.42, 0.36, 0.3))


static func disparo(mundo: Node, punto: Vector3, direccion: Vector3) -> void:
	var luz := _luz(mundo, punto, Color(1.0, 0.7, 0.3), 6.0, 6.0, 0.06)
	# Pegada al cañón, volvería dorado todo el fusil del jugador.
	luz.light_cull_mask = Reflejo.TODAS & ~Reflejo.CAPA_FUSIL
	_llama(mundo, punto + direccion * 0.12, 0.42, 0.05)
	_llama(mundo, punto + direccion * 0.3, 0.26, 0.05)
	_chispas(mundo, punto, direccion, 5, 9.0, 0.006, 0.12)
	_polvo(mundo, punto, direccion, 4, 0.8, 0.18, Color(0.62, 0.61, 0.58))


## Disparo de un cañón: fogonazo grande y nube de humo hacia delante.
static func canonazo(mundo: Node, punto: Vector3, direccion: Vector3) -> void:
	_luz(mundo, punto + direccion, Color(1.0, 0.65, 0.3), 14.0, 24.0, 0.14)
	_llama(mundo, punto + direccion * 0.5, 2.6, 0.12)
	_llama(mundo, punto + direccion * 1.5, 1.7, 0.1)
	_chispas(mundo, punto, direccion, 16, 16.0, 0.02, 0.4)
	_polvo(mundo, punto + direccion * 0.5, direccion, 18, 2.8, 1.5, COLOR_POLVO, 7.0)
	Sonidos.reproducir(mundo, Sonidos.EXPLOSION_CERCANA, punto, 1.0)


## Proyectil de artillería. Es solo ambiente: no hace daño.
static func explosion(mundo: Node, punto: Vector3, escala := 1.0) -> void:
	_luz(mundo, punto + Vector3.UP * 1.5 * escala, Color(1.0, 0.6, 0.25), 12.0 * escala, 30.0 * escala, 0.18)
	_llama(mundo, punto + Vector3.UP * 1.2 * escala, 6.0 * escala, 0.16)
	# Otras más pequeñas alrededor, para que no sea una bola perfecta.
	for i in 5:
		var lado := Vector3(randf_range(-1.6, 1.6), randf_range(0.2, 2.8), randf_range(-1.6, 1.6))
		_llama(mundo, punto + lado * escala, randf_range(2.0, 3.8) * escala, randf_range(0.1, 0.17))
	_chispas(mundo, punto + Vector3.UP * 0.5 * escala, Vector3.UP, 36, 15.0 * sqrt(escala), 0.035 * escala, 1.1)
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


## Partículas incandescentes que se enfrían de amarillo a rojo mientras caen.
static func _chispas(mundo: Node, punto: Vector3, direccion: Vector3, cantidad: int, velocidad: float, tamano: float, vida: float) -> void:
	if _malla_chispa == null:
		var material := _material(_emisivo(Color.WHITE, BRILLO_CHISPA))
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		# La niebla las volvería blancas.
		material.disable_fog = true
		_malla_chispa = BoxMesh.new()
		_malla_chispa.size = Vector3(1.0, 3.0, 1.0)
		_malla_chispa.material = material
	var chispas := _estallido(direccion, cantidad, vida, velocidad)
	chispas.mesh = _malla_chispa
	chispas.spread = 40.0
	chispas.gravity = Vector3.DOWN * 9.8
	# Alargadas en el sentido en que vuelan.
	chispas.particle_flag_align_y = true
	chispas.scale_amount_min = tamano * 0.4
	chispas.scale_amount_max = tamano
	var enfriar := Gradient.new()
	enfriar.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	enfriar.colors = PackedColorArray([Color(1.0, 0.24, 0.03), Color(0.6, 0.1, 0.01), Color(0.03, 0.005, 0.0)])
	chispas.color_ramp = enfriar
	_lanzar(mundo, chispas, punto)


## Color que emite «brillo» veces el blanco. Los materiales esperan sRGB: si se multiplicara sin
## convertir, el brillo crecería mucho más de lo pedido.
static func _emisivo(color: Color, brillo: float) -> Color:
	var lineal := color.srgb_to_linear()
	return Color(lineal.r * brillo, lineal.g * brillo, lineal.b * brillo, color.a).linear_to_srgb()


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
		_material_fuego = _material_difuso(BaseMaterial3D.BILLBOARD_ENABLED, PackedFloat32Array([1.0, 0.63, 0.36, 0.18, 0.075, 0.02, 0.003, 0.0]))
		_material_fuego.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_material_fuego.albedo_color = _emisivo(Color(1.0, 0.42, 0.12), BRILLO_FUEGO)
	var llama := MeshInstance3D.new()
	llama.mesh = QuadMesh.new()
	llama.mesh.size = Vector2.ONE * tamano
	llama.material_override = _material_fuego
	mundo.add_child(llama)
	llama.global_position = punto
	# Se encoge al apagarse; si no, el resplandor desaparece de golpe.
	llama.create_tween().tween_property(llama, "scale", Vector3.ONE * 0.15, segundos)
	_borrar_en(llama, segundos)


static func _luz(mundo: Node, punto: Vector3, color: Color, energia: float, alcance: float, segundos: float) -> OmniLight3D:
	var luz := OmniLight3D.new()
	luz.light_color = color
	luz.light_energy = energia
	luz.omni_range = alcance
	# Con todo el reflejo, el barro mojado resplandecería más que el propio fuego.
	luz.light_specular = 0.5
	mundo.add_child(luz)
	luz.global_position = punto
	luz.create_tween().tween_property(luz, "light_energy", 0.0, segundos)
	_borrar_en(luz, segundos)
	return luz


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


static func _material_difuso(orientacion: BaseMaterial3D.BillboardMode, opacidad := PackedFloat32Array([1.0, 0.45, 0.0])) -> StandardMaterial3D:
	var degradado := Gradient.new()
	# Del centro al borde. El fuego se apaga antes: al emitir tanto, un borde tenue ya parece un disco.
	var pasos := PackedFloat32Array()
	var colores := PackedColorArray()
	for i in opacidad.size():
		pasos.append(float(i) / (opacidad.size() - 1))
		colores.append(Color(1, 1, 1, opacidad[i]))
	degradado.offsets = pasos
	degradado.colors = colores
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
