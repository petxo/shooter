class_name PuntoCobertura
extends Marker3D
## Sitio donde un soldado puede esconderse, a ras de suelo. Los crean solos los obstáculos y los
## cráteres. No pertenece a ningún bando: cada soldado comprueba si le protege de sus rivales.

const GRUPO := "coberturas"

## Desplazamiento hasta el sitio al que asomarse para disparar. También se prueba el lado contrario.
## La altura es la de lo que haya que pisar, como un banco de tiro.
@export var asomarse := Vector3(1.75, 0.0, 0.0)
## Cobertura que solo tapa agachado: para disparar basta con ponerse de pie.
@export var baja := false
## Lo que protege tiene que estar así de cerca. No vale un obstáculo lejano: dejaría de tapar en
## cuanto el rival diera un paso.
@export var distancia_maxima := 2.5

## Soldado que lo está usando, para que dos no elijan el mismo.
var ocupante: Node3D


func _ready() -> void:
	add_to_group(GRUPO)


func libre_para(soldado: Node3D) -> bool:
	return not is_instance_valid(ocupante) or ocupante == soldado


## Indica si la cobertura de este punto lo tapa visto desde «origen».
func protege_de(origen: Vector3) -> bool:
	var cuerpo := global_position + Vector3.UP * (Soldado.ALTURA_AGACHADO if baja else Soldado.ALTURA_APUNTADO)
	var impacto := Vision.obstaculo(self, cuerpo, origen)
	return not impacto.is_empty() and cuerpo.distance_to(impacto.position) <= distancia_maxima


## Sitio al que asomarse para ver «objetivo», o INF si no se ve desde ninguno.
func asomo_hacia(objetivo: Vector3, alcance: float) -> Vector3:
	var sitios := [global_position] if baja else [
		Terreno.suelo(self, global_position + asomarse) + Vector3.UP * asomarse.y, Terreno.suelo(self, global_position - asomarse)]
	for sitio: Vector3 in sitios:
		var ojos := sitio + Vector3.UP * Soldado.ALTURA_APUNTADO
		if ojos.distance_to(objetivo) <= alcance and Vision.libre(self, ojos, objetivo):
			return sitio
	return Vector3.INF
