class_name Defensa
extends Node
## Final de la misión: tras pedir ayuda por el teléfono de la casa, los alemanes contraatacan en
## oleadas desde el campo de atrás. Al caer la última llega el relevo, y la misión termina al
## reunirse con su oficial. Los soldados de cada oleada son los hijos de los nodos de «oleadas»; no
## existen para nadie hasta que les toca.

enum Fase { SIN_LLAMAR, CALMA, COMBATE, RELEVO }

@export var nivel: Nivel
@export var telefono: Telefono
## Se puede manejar desde la llamada.
@export var hotchkiss: Hotchkiss
## Se guarda al llamar.
@export var punto: PuntoControl
@export var oleadas: Array[Node3D]
## Por dónde viene cada una, para el aviso.
@export var avisos: Array[String]

@export_group("Ritmo")
## Desde la llamada, o desde que se reintenta, hasta la primera oleada.
@export var segundos_preparacion := 18.0
@export var segundos_entre_oleadas := 9.0
## Pasado este tiempo, si solo queda uno en pie, la siguiente no espera.
@export var segundos_maximos_oleada := 40.0
## No aparecen si el jugador está más cerca que esto: los vería salir de la nada.
@export var distancia_aparicion := 27.0
## El sargento venda al jugador tras cada oleada.
@export var salud_entre_oleadas := 35

@export_group("Relevo")
## Sus hijos son figurantes colocados donde acaban; el primero es el oficial.
@export var relevo: Node3D
@export var entrada_relevo: Marker3D
@export var distancia_encuentro := 6.0

var fase := Fase.SIN_LLAMAR
## Oleadas que ya han salido.
var lanzadas := 0

var _queda := 0.0
var _tiempo := 0.0


## Lo llama Nivel al empezar, después de preparar los puntos de control.
func preparar() -> void:
	telefono.usado.connect(_al_llamar)
	relevo.hide()
	for soldado: Figurante in relevo.get_children():
		soldado.process_mode = Node.PROCESS_MODE_DISABLED
	for i in oleadas.size():
		for soldado: SoldadoEnemigo in soldados(i):
			soldado.remove_from_group("enemigos")
			soldado.process_mode = Node.PROCESS_MODE_DISABLED
			soldado.hide()


## Ya se ha encontrado a los supervivientes.
func ofrecer_telefono() -> void:
	telefono.disponible = true


func empezar() -> void:
	telefono.disponible = false
	hotchkiss.disponible = true
	fase = Fase.CALMA
	_queda = segundos_preparacion
	# El fuego pedido por teléfono cae alrededor del campo de atrás.
	var artilleria := nivel.ofensiva.artilleria
	artilleria.fondo_minimo = -124.0
	artilleria.fondo_maximo = -92.0
	artilleria.segundos_cercano_minimo = 5.0
	artilleria.segundos_cercano_maximo = 11.0


func objetivo() -> String:
	match fase:
		Fase.SIN_LLAMAR:
			return "Objetivo: pide ayuda por el teléfono de la casa."
		Fase.CALMA:
			if _queda <= 0.0:
				return "Objetivo: vuelve a la granja. Te has alejado demasiado."
			if lanzadas == 0:
				return "Objetivo: prepárate. Vendrán por el campo de atrás en %d s. Tienes una ametralladora en el patio, junto al pozo." % ceili(_queda)
			return "Objetivo: aguanta en la granja. La siguiente oleada llega en %d s." % ceili(_queda)
		Fase.COMBATE:
			return "Objetivo: aguanta en la granja. Oleada %d de %d. Enemigos en pie: %d" % [lanzadas, oleadas.size(), en_pie()]
	return "Objetivo: sal al patio. ¡Ha llegado el relevo!"


## De una oleada, los que siguen en la escena. Al disparar, cuelgan del mismo nodo fogonazos y sonidos.
func soldados(oleada: int) -> Array:
	return oleadas[oleada].get_children().filter(func(nodo: Node) -> bool: return nodo is SoldadoEnemigo)


## De las oleadas que ya han salido.
func en_pie() -> int:
	var vivos := 0
	for i in lanzadas:
		for soldado: SoldadoEnemigo in soldados(i):
			vivos += int(soldado.salud.esta_vivo())
	return vivos


func _physics_process(delta: float) -> void:
	if nivel.objetivo_cumplido or not nivel.jugador.salud.esta_vivo():
		return
	match fase:
		Fase.CALMA:
			_queda = maxf(0.0, _queda - delta)
			if _queda <= 0.0 and _hay_distancia():
				_lanzar()
		Fase.COMBATE:
			_tiempo += delta
			var vivos := en_pie()
			var quedan := lanzadas < oleadas.size()
			if vivos == 0:
				nivel.jugador.salud.curar(salud_entre_oleadas)
				if quedan:
					fase = Fase.CALMA
					_queda = segundos_entre_oleadas
					nivel.ofensiva.decir("Sargento: ¡Los hemos parado! Ven que te vende… ¡Volverán!", 5.0)
				else:
					_llamar_al_relevo()
			elif quedan and vivos == 1 and _tiempo > segundos_maximos_oleada and _hay_distancia():
				_lanzar()
		Fase.RELEVO:
			if _con_el_oficial():
				nivel.ofensiva.decir("Oficial: Buen trabajo, soldado. La granja es nuestra.", 8.0)
				nivel.terminar()


func _al_llamar() -> void:
	nivel.jugador.salud.curar(nivel.jugador.salud.maxima)
	punto.guardar(get_tree().get_nodes_in_group("enemigos"))
	empezar()
	var dialogo := create_tween()
	for frase: String in ["Al teléfono: Recibido. El relevo va de camino. ¡Aguanten!",
			"Sargento: Ya vienen a por la granja. Las ventanas de atrás dan al campo; coge cartuchos de esa caja.",
			"Sargento: ¡Y en el patio, junto al pozo, está nuestra Hotchkiss! ¡Úsala!"]:
		dialogo.tween_interval(4.2)
		dialogo.tween_callback(nivel.ofensiva.decir.bind(frase, 6.0))


func _hay_distancia() -> bool:
	return soldados(lanzadas).all(func(soldado: Node3D) -> bool:
		return soldado.global_position.distance_to(nivel.jugador.global_position) > distancia_aparicion)


func _lanzar() -> void:
	var oleada := soldados(lanzadas)
	for soldado: SoldadoEnemigo in oleada:
		soldado.add_to_group("enemigos")
		soldado.process_mode = Node.PROCESS_MODE_INHERIT
		soldado.show()
		soldado.avanzar_contra(nivel.jugador)
	nivel.ofensiva.decir(avisos[lanzadas], 5.0)
	Sonidos.reproducir(nivel, Sonidos.SILBATO, oleada[0].global_position, 6.0)
	lanzadas += 1
	_tiempo = 0.0
	fase = Fase.COMBATE


func _llamar_al_relevo() -> void:
	fase = Fase.RELEVO
	relevo.show()
	nivel.ofensiva.decir("Voces desde el camino: ¡Alto el fuego! ¡Somos franceses! ¡Llega el relevo!", 6.0)
	Sonidos.reproducir(nivel, Sonidos.SILBATO, entrada_relevo.global_position, 4.0)
	var mapa := nivel.escenario.get_navigation_map()
	for i in relevo.get_child_count():
		var soldado: Figurante = relevo.get_child(i)
		soldado.process_mode = Node.PROCESS_MODE_INHERIT
		# En dos filas, con el oficial en cabeza.
		var salida := entrada_relevo.global_position + Vector3((i % 2) * 1.4 - 0.7, 0.0, i * 1.3)
		soldado.marchar(NavigationServer3D.map_get_path(mapa, salida, soldado.global_position, true))


func _con_el_oficial() -> bool:
	var oficial: Figurante = relevo.get_child(0)
	var ojos := nivel.jugador.camara.global_position
	var cara := oficial.global_position + Vector3.UP * 1.4
	return not oficial.en_marcha() and ojos.distance_to(cara) < distancia_encuentro and Vision.libre(nivel, ojos, cara)
