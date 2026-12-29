class_name Granada
extends RigidBody3D
## Granada de mano: rebota en el escenario y estalla al agotarse la mecha. Hiere a los dos bandos,
## también a quien la lanza, pero no a través de las paredes. Los soldados huyen de ella.

const GRUPO := "granadas"
## La metralla sale de algo más arriba, para que no la pare cualquier bache.
const ALTURA_METRALLA := 0.3

@export var segundos_mecha := 3.0
@export var dano := 130
## Hasta aquí hace todo el daño; luego baja hasta desaparecer en «radio».
@export var radio_letal := 2.2
@export var radio := 6.0
## Lo que tardan los soldados en darse cuenta. Con la mecha, decide si les da tiempo a escapar.
@export var segundos_aviso := 1.6
@export var escala_explosion := 0.4
## Lo que dice la interfaz cuando está cerca.
@export var aviso := "¡GRANADA!"

## La ha lanzado un enemigo: se avisa al jugador desde que sale de la mano.
var enemiga := false
## Recibe si la explosión ha herido a algún enemigo.
var al_estallar := Callable()

var _edad := 0.0
var _espera_rebote := 0.0


## Indica si alguien a cubierto en ese punto debería huir de una granada.
static func amenaza(nodo: Node3D, punto: Vector3) -> bool:
	for granada: Granada in nodo.get_tree().get_nodes_in_group(GRUPO):
		if granada._edad >= granada.segundos_aviso and granada._alcanza(punto + Vector3.UP * Soldado.ALTURA_AGACHADO) > 0.0:
			return true
	return false


## Velocidad con la que hay que lanzarla para que caiga en «hasta» con esa inclinación, en grados.
## Vector3.ZERO si no se puede.
static func impulso(desde: Vector3, hasta: Vector3, inclinacion: float) -> Vector3:
	var plano := Vector3(hasta.x - desde.x, 0.0, hasta.z - desde.z)
	var lejos := plano.length()
	var angulo := deg_to_rad(inclinacion)
	var caida := lejos * tan(angulo) - (hasta.y - desde.y)
	if caida <= 0.0 or lejos < 0.1:
		return Vector3.ZERO
	var gravedad: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var rapidez := lejos / cos(angulo) * sqrt(gravedad / (2.0 * caida))
	return (plano / lejos * cos(angulo) + Vector3.UP * sin(angulo)) * rapidez


## Indica si el arco llega a su destino sin chocar antes con nada.
static func arco_libre(nodo: Node3D, desde: Vector3, hasta: Vector3, velocidad: Vector3) -> bool:
	const TRAMOS := 12
	var gravedad: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var duracion := Vector2(hasta.x - desde.x, hasta.z - desde.z).length() / Vector2(velocidad.x, velocidad.z).length()
	var anterior := desde
	# El último tramo se salta: ahí es donde tiene que tocar el suelo.
	for i in range(1, TRAMOS):
		var t := duracion * i / TRAMOS
		var punto := desde + velocidad * t + Vector3.DOWN * gravedad * t * t * 0.5
		if not Vision.libre(nodo, anterior, punto):
			return false
		anterior = punto
	return true


## Indica si hay que avisar a quien está en ese punto.
func avisa_a(punto: Vector3) -> bool:
	var distancia := global_position.distance_to(punto)
	return distancia < radio * 2.5 if enemiga else _edad > 0.6 and distancia < radio


func segundos_restantes() -> float:
	return segundos_mecha - _edad


func _ready() -> void:
	add_to_group(GRUPO)
	body_entered.connect(_al_rebotar)


func _physics_process(delta: float) -> void:
	_edad += delta
	_espera_rebote -= delta
	if _edad >= segundos_mecha:
		_estallar()


func _al_rebotar(_cuerpo: Node) -> void:
	if _espera_rebote <= 0.0 and linear_velocity.length() > 1.0:
		_espera_rebote = 0.15
		Sonidos.reproducir(get_parent(), Sonidos.IMPACTO_TIERRA, global_position, -5.0 if enemiga else -12.0)


## Fracción del daño que llega a un punto: 0 si está lejos o lo tapa el escenario.
func _alcanza(punto: Vector3) -> float:
	var origen := global_position + Vector3.UP * ALTURA_METRALLA
	var fuerza := clampf(inverse_lerp(radio, radio_letal, origen.distance_to(punto)), 0.0, 1.0)
	return fuerza if fuerza > 0.0 and Vision.libre(self, origen, punto) else 0.0


func _estallar() -> void:
	remove_from_group(GRUPO)
	var hiere := false
	for bando: String in ["aliados", "enemigos"]:
		for quien: Node3D in get_tree().get_nodes_in_group(bando):
			if not quien.salud.esta_vivo():
				continue
			var fuerza := _alcanza(quien.punto_apuntado())
			if quien is Jugador:
				quien.temblar(clampf(5.0 / global_position.distance_to(quien.global_position), 0.15, 1.0))
			if fuerza > 0.0:
				hiere = hiere or bando == "enemigos"
				quien.salud.recibir_dano(ceili(dano * fuerza))
	var mundo := get_parent()
	Efectos.explosion(mundo, global_position, escala_explosion)
	var terreno := get_tree().get_first_node_in_group(Terreno.GRUPO) as Terreno
	if terreno != null and terreno.nivel_agua(Terreno.suelo(self, global_position)) > -INF:
		Reflejo.salpicar(mundo, global_position, 2.0)
	if al_estallar.is_valid():
		al_estallar.call(hiere)
	queue_free()
