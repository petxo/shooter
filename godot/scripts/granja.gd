class_name Granja
extends Node
## Tramo de la granja. Hasta que se vuela el cañón está cerrada y sus defensores no existen para nadie:
## ni se ven ni combaten. Al caer todos se abre la casa; al encontrar dentro a los supervivientes, sigue
## Defensa.

@export var nivel: Nivel
## Alambrada que corta el camino y paso de navegación que la sustituye al volar.
@export var alambrada: Obstaculo
@export var paso: NavigationLink3D
@export var defensores: Array[SoldadoEnemigo]
## Hojas de la puerta de la casa: la primera gira hacia un lado y la segunda hacia el otro.
@export var hojas: Array[Node3D]
@export var supervivientes: Node3D
@export var sargento: Figurante

## El jugador más cerca que esto pone en guardia a los que siguen «en_espera».
@export var distancia_alerta := 13.0
@export var distancia_contacto := 4.5

var abierta := false
var casa_abierta := false
var supervivientes_encontrados := false

var _en_guardia := false


## Lo llama Nivel al empezar, después de preparar los puntos de control.
func preparar() -> void:
	supervivientes.hide()
	for soldado in defensores:
		soldado.remove_from_group("enemigos")
		soldado.process_mode = Node.PROCESS_MODE_DISABLED
		soldado.hide()


func abrir(con_explosion: bool) -> void:
	if abierta:
		return
	abierta = true
	if con_explosion:
		# La munición de la batería revienta también junto a la alambrada.
		Efectos.explosion(nivel, alambrada.global_position)
	alambrada.queue_free()
	paso.enabled = true
	supervivientes.show()
	for soldado in defensores:
		soldado.add_to_group("enemigos")
		soldado.process_mode = Node.PROCESS_MODE_INHERIT
		soldado.show()


## Se vuelve al punto de control de la llamada: casa abierta y sin defensores.
func dar_por_tomada() -> void:
	_en_guardia = true
	casa_abierta = true
	supervivientes_encontrados = true
	for i in hojas.size():
		hojas[i].rotation.y += _giro_hoja(i)


func en_pie() -> int:
	return _vivos().size()


func objetivo() -> String:
	if supervivientes_encontrados:
		return nivel.defensa.objetivo()
	if casa_abierta:
		return "Objetivo: entra en la casa. Alguien pide ayuda."
	if nivel.jugador.global_position.z > alambrada_z():
		return "Objetivo: cruza la alambrada y toma la granja de Saint-Martin."
	return "Objetivo: toma la granja, por el portón o por el granero. Enemigos en pie: %d" % en_pie()


func alambrada_z() -> float:
	return paso.global_position.z


func _physics_process(_delta: float) -> void:
	if not abierta or nivel.objetivo_cumplido or not nivel.jugador.salud.esta_vivo():
		return
	if not _en_guardia and _los_atacan():
		_en_guardia = true
		for soldado: SoldadoEnemigo in _vivos():
			soldado.en_espera = false
	if not casa_abierta and en_pie() == 0:
		_abrir_casa()
	if casa_abierta and not supervivientes_encontrados and _ha_encontrado_a_los_supervivientes():
		supervivientes_encontrados = true
		nivel.ofensiva.decir("Sargento: ¡Por fin! Tengo dos heridos y casi no hay balas. El teléfono funciona: ¡pide ayuda!", 9.0)
		nivel.defensa.ofrecer_telefono()


## Recibe Variant porque un abatido puede ser una instancia ya liberada.
func _vivos() -> Array:
	return defensores.filter(func(s: Variant) -> bool: return is_instance_valid(s) and s.salud.esta_vivo())


func _los_atacan() -> bool:
	return _vivos().size() < defensores.size() or _vivos().any(func(s: SoldadoEnemigo) -> bool:
		return s.global_position.distance_to(nivel.jugador.global_position) < distancia_alerta)


func _abrir_casa() -> void:
	casa_abierta = true
	nivel.ofensiva.decir("Voz desde la casa: ¡No disparéis! ¡Somos franceses! ¡Aquí dentro!", 7.0)
	Sonidos.reproducir(nivel, Sonidos.CERROJO_ABRIR, hojas[0].global_position, 6.0)
	var giro := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i in hojas.size():
		giro.tween_property(hojas[i], "rotation:y", _giro_hoja(i), 1.6).as_relative()


func _giro_hoja(i: int) -> float:
	return 1.45 if i == 0 else -1.45


func _ha_encontrado_a_los_supervivientes() -> bool:
	var ojos := nivel.jugador.camara.global_position
	var cara := sargento.global_position + Vector3.UP * 1.4
	return ojos.distance_to(cara) < distancia_contacto and Vision.libre(nivel, ojos, cara)
