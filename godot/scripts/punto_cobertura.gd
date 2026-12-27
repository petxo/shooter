class_name PuntoCobertura
extends Marker3D
## Sitio donde un soldado puede esconderse. Se coloca a mano detrás de cada cobertura, a ras de suelo.

const GRUPO := "coberturas"
const CAPA_ESCENARIO := 1
const ALTURA_CUERPO := 1.43

## Desplazamiento desde el punto hasta el sitio al que asomarse para disparar.
@export var asomarse := Vector3(1.75, 0.0, 0.0)


func _ready() -> void:
	add_to_group(GRUPO)


func posicion_asomado() -> Vector3:
	return global_position + asomarse


## Indica si el escenario tapa este punto visto desde «origen».
func protege_de(origen: Vector3) -> bool:
	var destino := global_position + Vector3.UP * ALTURA_CUERPO
	var consulta := PhysicsRayQueryParameters3D.create(origen, destino, CAPA_ESCENARIO)
	return not get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()
