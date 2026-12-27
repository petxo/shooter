class_name Efectos
## Efectos visuales provisionales, hechos con cajas y luces que se borran solas.


static func trazadora(mundo: Node, desde: Vector3, hasta: Vector3, color: Color, grosor: float) -> void:
	var longitud := desde.distance_to(hasta)
	if longitud < 0.1:
		return
	var linea := _caja(Vector3(grosor, grosor, longitud), color)
	linea.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mundo.add_child(linea)
	linea.global_transform = Transform3D(_mirar_hacia(hasta - desde), (desde + hasta) * 0.5)
	_borrar_en(linea, 0.08)


## La marca es hija del objeto alcanzado, así desaparece con él.
static func marca_impacto(objeto: Node, punto: Vector3, normal: Vector3) -> void:
	var marca := _caja(Vector3(0.18, 0.18, 0.03), Color(0.35, 0.08, 0.05))
	objeto.add_child(marca)
	marca.global_transform = Transform3D(_mirar_hacia(normal), punto + normal * 0.015)
	_borrar_en(marca, 8.0)


static func fogonazo(mundo: Node, punto: Vector3) -> void:
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.7, 0.3)
	luz.light_energy = 6.0
	luz.omni_range = 6.0
	mundo.add_child(luz)
	luz.global_position = punto
	_borrar_en(luz, 0.08)


static func _caja(tamano: Vector3, color: Color) -> MeshInstance3D:
	var malla := BoxMesh.new()
	malla.size = tamano
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var caja := MeshInstance3D.new()
	caja.mesh = malla
	caja.material_override = material
	caja.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return caja


static func _mirar_hacia(direccion: Vector3) -> Basis:
	var d := direccion.normalized()
	# looking_at falla si la dirección es paralela al vector «arriba».
	return Basis.looking_at(d, Vector3.RIGHT if absf(d.y) > 0.99 else Vector3.UP)


static func _borrar_en(nodo: Node, segundos: float) -> void:
	# El tween pertenece al nodo: si se borra antes, no queda nada pendiente.
	nodo.create_tween().tween_callback(nodo.queue_free).set_delay(segundos)
