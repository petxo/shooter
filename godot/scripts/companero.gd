class_name Companero
extends Soldado
## Compañero de escuadra. Sin enemigos, acompaña al jugador. Con ellos, avanza de cobertura en
## cobertura y atrae el fuego. No hiere (puntería 0) ni muere (Salud.minima = 1): su papel es dar
## tiempo al jugador para flanquear. Al empezar, lo guía hasta la salida de la trinchera.

@export var jugador: Jugador
## Sitio donde espera al jugador antes de salir al ataque.
@export var reunion: Marker3D

@export_group("Seguir")
@export var desplazamiento := Vector3(-2.5, 0.0, -3.0)
@export var margen := 1.0
## Cuánto puede adelantarse al jugador hacia -Z, en metros. Debe alcanzar la primera cobertura
## desde la salida, para que abra camino sin esperar a que el jugador se mueva.
@export var avance_maximo := 13.0
@export var distancia_maxima_jugador := 14.0
## Si el jugador se acerca más que esto a la cobertura, se la cede.
@export var distancia_ceder := 1.2
## El jugador ha llegado al punto de reunión si está así de cerca.
@export var distancia_reunion := 4.5

## Hasta que Ofensiva da la orden, no sale aunque el jugador esté a su lado.
var orden_recibida := true

var _guiando := true


func _elegir_rival() -> Node3D:
	return super() if jugador.salud.esta_vivo() and not _guiando else null


func _punto_permitido(punto: PuntoCobertura) -> bool:
	var separacion := jugador.global_position.distance_to(punto.global_position)
	return separacion > distancia_ceder \
		and separacion < distancia_maxima_jugador \
		and jugador.global_position.z - punto.global_position.z < avance_maximo


func _actuar_sin_cobertura() -> void:
	if not jugador.salud.esta_vivo():
		_agente.target_position = global_position
		return
	if _guiando:
		_agente.target_position = reunion.global_position
		var falta := jugador.global_position - reunion.global_position
		_guiando = not orden_recibida or (falta.length() > distancia_reunion and falta.z > -distancia_reunion)
		return
	var destino := NavigationServer3D.map_get_closest_point(
		_agente.get_navigation_map(), jugador.global_position + desplazamiento)
	if _agente.target_position.distance_to(destino) > margen:
		_agente.target_position = destino


## Aguanta el bombardeo rodilla en tierra.
func _quiere_agacharse() -> bool:
	return super() or (not orden_recibida and _agente.is_navigation_finished())
