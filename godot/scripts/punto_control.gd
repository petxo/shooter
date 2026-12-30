class_name PuntoControl
extends Marker3D
## Guarda la partida cuando caen los enemigos de «exigidos», o cuando alguien llama a guardar(). Puede haber varios: vale el de mayor
## «orden» de los alcanzados. Al reiniciar, Nivel lo repone: el
## jugador aparece aquí, curado y con su munición, y los enemigos abatidos hasta entonces no vuelven.
## El sitio y su orientación son los de este nodo; debe quedar fuera de la vista de los demás enemigos.

@export var jugador: Jugador
@export var companero: Companero
@export var ofensiva: Ofensiva
@export var exigidos: Array[Node3D]
@export var orden := 1
@export var mensaje := "primera línea tomada."
## Dónde aparece el compañero, respecto al jugador.
@export var sitio_companero := Vector3(-1.2, 0.0, 0.9)

## Al volver, tiempo sin granadas enemigas, para situarse.
@export var segundos_de_tregua := 12.0

@export_group("Mínimos al volver")
## Para que un punto guardado casi sin munición no deje la misión sin salida.
@export var reserva_minima := 30
@export var granadas_minimas := 2

## Se conserva al reiniciar la escena. Vacío si no hay nada guardado.
static var _guardado := {}

## Ruta y nodo de cada enemigo: los abatidos se borran de la escena, pero hay que recordarlos.
var _enemigos := {}


static func hay_guardado() -> bool:
	return not _guardado.is_empty()


static func orden_guardado() -> int:
	return _guardado.get("orden", 0)


static func olvidar() -> void:
	_guardado = {}


## Lo llama Nivel al empezar, con toda la escena lista.
func preparar() -> void:
	for enemigo: Node3D in get_tree().get_nodes_in_group("enemigos"):
		_enemigos[owner.get_path_to(enemigo)] = enemigo
	if orden_guardado() == orden:
		_reponer()
	if orden_guardado() >= orden:
		return
	for enemigo in exigidos:
		enemigo.salud.agotada.connect(_comprobar)


func en_pie() -> int:
	return exigidos.filter(_en_pie).size()


## Queda en pie alguno de los que hay que abatir para guardar.
func pendiente() -> bool:
	return exigidos.any(_en_pie)


func _comprobar() -> void:
	if not pendiente():
		guardar()


## Los «retirados» tampoco vuelven al reintentar, aunque sigan en pie.
func guardar(retirados: Array = []) -> void:
	if orden_guardado() >= orden or not jugador.salud.esta_vivo():
		return
	_guardado = {
		"orden": orden,
		"caidos": _enemigos.keys().filter(func(ruta: NodePath) -> bool: return not _en_pie(_enemigos[ruta]) or _enemigos[ruta] in retirados),
		"municion": jugador.fusil.municion,
		"reserva": maxi(jugador.fusil.reserva, reserva_minima),
		"granadas": maxi(jugador.granadas, granadas_minimas),
	}
	ofensiva.decir("Punto de control: " + mensaje, 4.0)


## Recibe Variant porque un enemigo abatido puede ser una instancia ya liberada.
func _en_pie(enemigo: Variant) -> bool:
	return is_instance_valid(enemigo) and enemigo.salud.esta_vivo()


func _reponer() -> void:
	ofensiva.omitir()
	for ruta: NodePath in _guardado.caidos:
		var enemigo: Node3D = _enemigos[ruta]
		enemigo.salud.actual = 0
		if enemigo is Ametralladora:
			# El arma y su tirador siguen donde quedaron.
			enemigo.retirar()
		else:
			enemigo.queue_free()
	for enemigo: Node3D in _enemigos.values():
		if enemigo is SoldadoEnemigo:
			enemigo.aplazar_granada(segundos_de_tregua)
	jugador.global_position = Terreno.suelo(self, global_position) + Vector3.UP * 0.03
	jugador.global_rotation = Vector3(0.0, global_rotation.y, 0.0)
	jugador.fusil.municion = _guardado.municion
	jugador.fusil.reserva = _guardado.reserva
	jugador.granadas = _guardado.granadas
	companero.global_position = Terreno.suelo(self, global_position + sitio_companero) + Vector3.UP * 0.03
