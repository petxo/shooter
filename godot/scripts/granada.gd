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
		Sonidos.reproducir(get_parent(), Sonidos.IMPACTO_TIERRA, global_position, -12.0)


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
	Efectos.explosion(mundo, global_position, 0.4)
	var terreno := get_tree().get_first_node_in_group(Terreno.GRUPO) as Terreno
	if terreno != null and terreno.nivel_agua(Terreno.suelo(self, global_position)) > -INF:
		Reflejo.salpicar(mundo, global_position, 2.0)
	if al_estallar.is_valid():
		al_estallar.call(hiere)
	queue_free()
