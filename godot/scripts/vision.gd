class_name Vision
## Líneas de tiro. Solo cuenta la capa del escenario: los cuerpos no tapan a nadie.

const CAPA_ESCENARIO := 1


## Primer impacto con el escenario entre dos puntos; vacío si no hay ninguno.
static func obstaculo(nodo: Node3D, desde: Vector3, hasta: Vector3) -> Dictionary:
	var consulta := PhysicsRayQueryParameters3D.create(desde, hasta, CAPA_ESCENARIO)
	return nodo.get_world_3d().direct_space_state.intersect_ray(consulta)


static func libre(nodo: Node3D, desde: Vector3, hasta: Vector3) -> bool:
	return obstaculo(nodo, desde, hasta).is_empty()
