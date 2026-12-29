class_name Flanqueo
extends Node
## Si el jugador se queda mucho rato en el mismo sitio, manda a un enemigo a atacarlo por el costado.
## Solo uno a la vez: el siguiente no sale hasta que cae el anterior o el jugador se mueve.

@export var nivel: Nivel
## Tiempo sin moverse del sitio que provoca el flanqueo.
@export var segundos_quieto := 14.0
## Asomarse y volver no cuenta como moverse; alejarse más que esto, sí.
@export var radio_quieto := 3.0
## Pausa tras caer el que flanqueaba.
@export var segundos_entre_flanqueos := 10.0
## Ángulo mínimo, visto desde el jugador, entre el sitio de donde sale el soldado y al que va.
@export var angulo_minimo := 45.0
@export var recorrido_maximo := 40.0

## Metros de más que se cuentan a un sitio que no protege del jugador.
const COSTE_AL_DESCUBIERTO := 20.0
const SEGUNDOS_ENTRE_BUSQUEDAS := 0.5

var enviado: SoldadoEnemigo

var _ancla := Vector3.INF
var _quieto := 0.0
var _espera := 0.0


func _physics_process(delta: float) -> void:
	var jugador := nivel.jugador
	_espera = maxf(0.0, _espera - delta)
	if not jugador.salud.esta_vivo() or nivel.en_trinchera() or not jugador.global_position.distance_to(_ancla) <= radio_quieto:
		_ancla = jugador.global_position
		_quieto = 0.0
		if is_instance_valid(enviado):
			enviado.dejar_flanqueo()
		enviado = null
		return
	_quieto += delta
	if enviado != null:
		if is_instance_valid(enviado) and enviado.salud.esta_vivo():
			# El jugador ha podido cambiar de lado mientras llegaba.
			if enviado.ha_perdido_de_vista() and _espera <= 0.0:
				_espera = SEGUNDOS_ENTRE_BUSQUEDAS
				_mandar([enviado], 0.0)
			return
		enviado = null
		_espera = segundos_entre_flanqueos
	if _quieto >= segundos_quieto and _espera <= 0.0:
		_espera = SEGUNDOS_ENTRE_BUSQUEDAS
		if _mandar(get_tree().get_nodes_in_group("enemigos"), angulo_minimo):
			nivel.ofensiva.decir("Compañero: ¡Cuidado, nos rodean por %s!" % _lado(enviado.destino_flanqueo()), 4.0)


## Elige al soldado y el sitio con mejor recorrido. Devuelve si ha salido alguno.
func _mandar(candidatos: Array, angulo: float) -> bool:
	var elegido: SoldadoEnemigo = null
	var destino: PuntoCobertura = null
	var menor := INF
	for soldado: Node3D in candidatos:
		if not soldado is SoldadoEnemigo or not soldado.puede_flanquear():
			continue
		for punto: PuntoCobertura in get_tree().get_nodes_in_group(PuntoCobertura.GRUPO):
			if _de_costado(soldado, punto, angulo) and soldado.sirve_para_flanquear(punto, nivel.jugador):
				var coste := _coste(soldado, punto)
				if not punto.protege_de(nivel.jugador.punto_apuntado()):
					coste += COSTE_AL_DESCUBIERTO
				if coste < menor:
					menor = coste
					elegido = soldado
					destino = punto
	if elegido == null:
		return false
	enviado = elegido
	enviado.flanquear(destino, nivel.jugador)
	return true


func _de_costado(soldado: Node3D, punto: Node3D, angulo: float) -> bool:
	var centro := nivel.jugador.global_position
	var antes := soldado.global_position - centro
	var despues := punto.global_position - centro
	return absf(Vector2(antes.x, antes.z).angle_to(Vector2(despues.x, despues.z))) >= deg_to_rad(angulo)


## Metros de recorrido, contando doble los que hace a la vista del jugador. INF si no hay camino, es
## demasiado largo o pasa pegado a él.
func _coste(soldado: Node3D, punto: Node3D) -> float:
	var mapa := nivel.escenario.get_navigation_map()
	var ruta := NavigationServer3D.map_get_path(mapa, soldado.global_position, punto.global_position, true)
	if ruta.is_empty() or ruta[-1].distance_to(punto.global_position) > 1.0:
		return INF
	var ojos := nivel.jugador.punto_apuntado()
	var metros := 0.0
	var coste := 0.0
	for i in range(1, ruta.size()):
		var tramo := ruta[i].distance_to(ruta[i - 1])
		metros += tramo
		var cerca := Geometry3D.get_closest_point_to_segment(nivel.jugador.global_position, ruta[i - 1], ruta[i])
		if metros > recorrido_maximo or cerca.distance_to(nivel.jugador.global_position) < SoldadoEnemigo.FLANQUEO_MINIMO:
			return INF
		var a_la_vista := Vision.libre(nivel, ojos, (ruta[i] + ruta[i - 1]) * 0.5 + Vector3.UP * Soldado.ALTURA_APUNTADO)
		coste += tramo * (2.0 if a_la_vista else 1.0)
	return coste


## Según hacia dónde mira el jugador.
func _lado(punto: Vector3) -> String:
	var hacia := nivel.jugador.global_basis.inverse() * (punto - nivel.jugador.global_position)
	if absf(hacia.x) < absf(hacia.z) * 0.5:
		return "detrás" if hacia.z > 0.0 else "delante"
	return "la derecha" if hacia.x > 0.0 else "la izquierda"
