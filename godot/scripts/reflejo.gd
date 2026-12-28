class_name Reflejo
extends SubViewport
## Reflejo plano de los charcos: una segunda cámara, simétrica a la del jugador respecto al agua,
## dibuja la escena vista desde abajo y los sombreadores del suelo muestran esa imagen.
## Los charcos están a alturas distintas; se usa la de los más cercanos y reflejo.gdshaderinc
## corrige la diferencia. Solo es visual.

## Capas de dibujo (no de física). Lo que solo ve el jugador: el suelo con charcos, que no puede
## salir en la misma imagen que está mostrando.
const CAPA_DIRECTA := 1 << 17
## Copia del suelo sin reflejos, solo para la cámara espejo.
const CAPA_ESPEJO := 1 << 18
## El fusil en pantalla: ni se refleja ni lo iluminan los fogonazos.
const CAPA_FUSIL := 1 << 19
## Lo que está dentro de la trinchera. Visto desde fuera, quedaría entre el espejo y el agua.
const CAPA_TRINCHERA := 1 << 16
const GRUPO := "reflejo"
## Impactos que se ven a la vez, los mismos que en reflejo.gdshaderinc.
const ONDAS := 8
const TODAS := (1 << 20) - 1

@export var jugador: Jugador
@export var terreno: Terreno
@export var ambiente: WorldEnvironment
## Nodos cuyas mallas están en la trinchera.
@export var en_trinchera: Array[Node3D] = []
## Tamaño de la imagen respecto a la ventana.
@export_range(0.1, 1.0) var resolucion := 0.5
@export var alcance := 60.0
## El espejo no calcula la niebla volumétrica, que es cara: usa solo la normal, más densa.
@export var densidad_niebla := 0.028

var altura := 0.0

var _camara := Camera3D.new()
var _espera := 0.0
var _objetivo := 0.0
var _dentro := false
var _reloj := 0.0
var _impactos := PackedVector4Array()
var _siguiente := 0


## Abre anillos en el agua a partir de «punto».
static func salpicar(mundo: Node, punto: Vector3, fuerza := 1.0) -> void:
	var reflejo := mundo.get_tree().get_first_node_in_group(GRUPO) as Reflejo
	if reflejo != null:
		reflejo._impactos[reflejo._siguiente] = Vector4(punto.x, punto.z, reflejo._reloj, fuerza)
		reflejo._siguiente = (reflejo._siguiente + 1) % ONDAS
		reflejo._pasar_impactos()


func _ready() -> void:
	add_to_group(GRUPO)
	_impactos.resize(ONDAS)
	# Después de que el jugador haya movido su cámara; si no, el reflejo iría un fotograma tarde.
	process_priority = 100
	use_hdr_2d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camara.far = alcance
	# La imagen se guarda en luz lineal: el tono se aplica una sola vez, en la imagen final.
	_camara.environment = ambiente.environment.duplicate()
	_camara.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_camara.environment.volumetric_fog_enabled = false
	_camara.environment.glow_enabled = false
	_camara.environment.fog_density = densidad_niebla
	add_child(_camara)
	_camara.make_current()

	jugador.camara.cull_mask = TODAS & ~CAPA_ESPEJO
	_poner_capa(jugador.fusil, CAPA_FUSIL)
	for nodo in en_trinchera:
		_poner_capa(nodo, CAPA_TRINCHERA)
	_preparar_suelo()
	get_tree().root.size_changed.connect(_ajustar_tamano)
	_ajustar_tamano()
	_medir()
	altura = _objetivo
	_colocar()


func _process(delta: float) -> void:
	_reloj += delta
	RenderingServer.global_shader_parameter_set("reloj_agua", _reloj)
	_espera -= delta
	if _espera <= 0.0:
		_espera = 0.2
		var antes := _dentro
		_medir()
		if antes != _dentro:
			altura = _objetivo
	altura = lerpf(altura, _objetivo, 1.0 - exp(-delta * 4.0))
	_colocar()


## Posición simétrica respecto al agua. Un espejo invierte la mano de los ejes, cosa que una cámara
## no admite: se da la vuelta también al eje X y el sombreador lee la imagen de derecha a izquierda.
static func simetrica(vista: Transform3D, nivel_agua: float) -> Transform3D:
	var espejo := Vector3(1.0, -1.0, 1.0)
	var base := vista.basis.orthonormalized()
	return Transform3D(Basis(-(base.x * espejo), base.y * espejo, base.z * espejo),
		Vector3(vista.origin.x, 2.0 * nivel_agua - vista.origin.y, vista.origin.z))


func _colocar() -> void:
	_camara.global_transform = simetrica(jugador.camara.get_camera_transform(), altura)
	_camara.fov = jugador.camara.fov
	_camara.cull_mask = TODAS & ~CAPA_DIRECTA & ~CAPA_FUSIL & ~(0 if _dentro else CAPA_TRINCHERA)
	RenderingServer.global_shader_parameter_set("altura_reflejo", altura)


## Altura del agua que hay delante del jugador.
func _medir() -> void:
	var ojos := jugador.camara.global_position
	var pies := jugador.global_position
	_dentro = pies.y < -1.2
	if _dentro:
		_objetivo = terreno.altura(pies.x, pies.z)
		return
	var frente := -jugador.global_basis.z
	var alturas: Array[float] = []
	for distancia: float in [1.5, 3.0, 4.5, 6.5, 9.0, 12.0]:
		for grados: float in [-40.0, -20.0, 0.0, 20.0, 40.0]:
			var p := ojos + frente.rotated(Vector3.UP, deg_to_rad(grados)) * distancia
			if terreno.encharcable(p.x, p.z):
				alturas.append(terreno.altura(p.x, p.z))
	if not alturas.is_empty():
		alturas.sort()
		_objetivo = alturas[alturas.size() / 2]


func _ajustar_tamano() -> void:
	size = Vector2i(Vector2(get_tree().root.size) * resolucion).max(Vector2i(16, 16))


func _preparar_suelo() -> void:
	var imagen := get_texture()
	var agua := Formas.material_agua()
	for malla: MeshInstance3D in terreno.mallas():
		var material: ShaderMaterial = malla.mesh.surface_get_material(0)
		malla.layers = CAPA_DIRECTA
		if material != agua:
			var copia := MeshInstance3D.new()
			copia.mesh = malla.mesh
			copia.material_override = material.duplicate()
			copia.material_override.set_shader_parameter("con_reflejo", false)
			copia.layers = CAPA_ESPEJO
			copia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			terreno.add_child(copia)
	for material in _materiales():
		material.set_shader_parameter("imagen_reflejo", imagen)
		material.set_shader_parameter("con_reflejo", true)
		material.set_shader_parameter("dibujo_ondas", preload("res://materiales/relieve.tres"))
	_pasar_impactos()


func _pasar_impactos() -> void:
	for material in _materiales():
		material.set_shader_parameter("impactos", _impactos)


func _materiales() -> Array[ShaderMaterial]:
	return [terreno.material as ShaderMaterial, Formas.material_agua()]


func _poner_capa(nodo: Node, capa: int) -> void:
	if nodo is VisualInstance3D and not nodo is Light3D:
		nodo.layers = capa
	for hijo in nodo.get_children(true):
		_poner_capa(hijo, capa)
