extends SceneTree
## Muestrario de las piezas modeladas en Blender, sin enemigos y con los controles normales:
##   .\jugar.cmd --script res://pruebas/ver_piezas.gd
## Delante, las seis sueltas y la Hotchkiss, a la derecha; detrás, unidas entre sí para ver cómo casan. Con «-- --foto=CARPETA»
## guarda imágenes y termina.

const SUELTAS := ["esquina", "pared_lisa", "pared_ventana", "pared_puerta", "tejado", "vigas"]
## Pieza, sitio respecto al centro y giro en grados. No es la granja: solo comprueba las uniones.
const UNIDAS := [
	["esquina", Vector3(-6, 0, 0), 0.0], ["pared_puerta", Vector3(-2, 0, 0), 0.0], ["pared_ventana", Vector3(2, 0, 0), 0.0],
	["pared_lisa", Vector3(-6, 0, -4), 90.0], ["tejado", Vector3(-2, 0, 0), 0.0], ["vigas", Vector3(2.2, 0, -2.6), 25.0],
]


func _initialize() -> void:
	change_scene_to_file("res://escenas/nivel.tscn")
	await scene_changed
	var nivel: Nivel = current_scene
	nivel.ofensiva.omitir()
	for nodo: Node in [nivel.ametralladora, nivel.get_node("Soldados"), nivel.get_node("Companero"), nivel.get_node("Flanqueo"), nivel.get_node("Artilleria")]:
		nodo.process_mode = Node.PROCESS_MODE_DISABLED
	nivel.get_node("Companero").hide()
	nivel.bateria.set_physics_process(false)
	# Se quita lo que hay en medio, solo aquí.
	for nodo: Node in nivel.escenario.get_children():
		if nodo is Obstaculo and nodo.position.z < 2.0 and nodo.position.z > -28.0 and absf(nodo.position.x) < 13.0:
			nodo.free()
	nivel.ametralladora.hide()
	for i in SUELTAS.size():
		_poner(nivel, SUELTAS[i], Vector3(-11.0 + i * 4.6 - (1.0 if i == 0 else 0.0), 0.0, -5.0), 0.0)
	for union: Array in UNIDAS:
		_poner(nivel, union[0], Vector3(2.0, 0.0, -15.0) + union[1], union[2])
	var hotchkiss: Node3D = preload("res://escenas/hotchkiss.tscn").instantiate()
	nivel.escenario.add_child(hotchkiss)
	hotchkiss.global_position = Terreno.suelo(nivel, Vector3(2.6, 0.0, -0.6))
	hotchkiss.rotation_degrees.y = 35.0
	var jugador := nivel.jugador
	jugador.global_position = Terreno.suelo(nivel, Vector3(0.5, 0.0, 1.5)) + Vector3.UP * 0.05
	jugador.rotation = Vector3.ZERO
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--foto="):
			await _fotografiar(nivel, argumento.trim_prefix("--foto="))
			quit()


## Todas a la misma altura, como irán en un solar allanado.
func _poner(nivel: Nivel, nombre: String, sitio: Vector3, giro: float) -> void:
	var pieza := PiezaModelada.new()
	pieza.pieza = nombre
	nivel.escenario.add_child(pieza)
	pieza.global_position = Vector3(sitio.x, 0.0 if nombre != "tejado" or sitio.z < -10.0 else -2.6, sitio.z)
	pieza.rotation_degrees.y = giro


func _fotografiar(nivel: Nivel, carpeta: String) -> void:
	var camara := Camera3D.new()
	nivel.add_child(camara)
	camara.cull_mask = nivel.jugador.camara.cull_mask
	nivel.get_node("Interfaz").hide()
	nivel.jugador.fusil.hide()
	camara.make_current()
	var vistas := []
	for i in SUELTAS.size():
		vistas.append([Vector3(-10.0 + i * 4.6, 1.7, -0.2), Vector3(-11.0 + i * 4.6 + (0.3 if i == 0 else 0.0), 1.3, -5.0)])
	vistas.append([Vector3(-1.0, 2.2, -7.4), Vector3(0.5, 1.9, -15.0)])
	vistas.append([Vector3(-9.5, 2.0, -11.5), Vector3(-2.5, 2.0, -16.0)])
	vistas.append([Vector3(3.5, 1.6, -19.5), Vector3(-1.0, 2.0, -15.0)])
	var arma: Vector3 = nivel.escenario.get_node("Hotchkiss").global_position + Vector3.UP * 0.65
	for desde: Vector3 in [Vector3(1.0, 0.35, 0.35), Vector3(-0.55, 0.45, 0.75), Vector3(-0.75, 0.3, -0.6)]:
		vistas.append([arma + desde, arma])
	for i in vistas.size():
		camara.global_position = vistas[i][0]
		camara.look_at(vistas[i][1])
		for f in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/pieza%d.png" % [carpeta, i])
