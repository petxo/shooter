class_name Companero
extends Soldado
## Compañero de escuadra. Sin enemigos, acompaña al jugador. Con ellos, avanza de cobertura en
## cobertura y atrae el fuego. No hiere (puntería 0) ni muere (Salud.minima = 1): su papel es dar
## tiempo al jugador para flanquear.

@export var jugador: Jugador

@export_group("Seguir")
@export var desplazamiento := Vector3(-2.5, 0.0, -3.0)
@export var margen := 1.0
## Cuánto puede adelantarse al jugador hacia -Z, en metros. Debe alcanzar la primera cobertura
## desde la salida, para que abra camino sin esperar a que el jugador se mueva.
@export var avance_maximo := 13.0
@export var distancia_maxima_jugador := 14.0
## Si el jugador se acerca más que esto a la cobertura, se la cede.
@export var distancia_ceder := 1.2


func _elegir_rival() -> Node3D:
	return super() if jugador.salud.esta_vivo() else null


func _punto_permitido(punto: PuntoCobertura) -> bool:
	var separacion := jugador.global_position.distance_to(punto.global_position)
	return separacion > distancia_ceder \
		and separacion < distancia_maxima_jugador \
		and jugador.global_position.z - punto.global_position.z < avance_maximo


func _actuar_sin_cobertura() -> void:
	if not jugador.salud.esta_vivo():
		_agente.target_position = global_position
		return
	var destino := NavigationServer3D.map_get_closest_point(
		_agente.get_navigation_map(), jugador.global_position + desplazamiento)
	if _agente.target_position.distance_to(destino) > margen:
		_agente.target_position = destino
