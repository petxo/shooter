extends SceneTree
## Para mirar de cerca la pared modelada en Blender, sin enemigos y con los controles normales:
##   .\jugar.cmd --script res://pruebas/ver_pared.gd
## Con «-- --foto=CARPETA» guarda imágenes y termina.


func _initialize() -> void:
	change_scene_to_file("res://escenas/nivel.tscn")
	await scene_changed
	var nivel: Nivel = current_scene
	nivel.ofensiva.omitir()
	for nodo: Node in [nivel.ametralladora, nivel.get_node("Soldados"), nivel.get_node("Companero"), nivel.get_node("Flanqueo"), nivel.get_node("Artilleria")]:
		nodo.process_mode = Node.PROCESS_MODE_DISABLED
	nivel.get_node("Companero").hide()
	nivel.bateria.set_physics_process(false)
	var pared := ParedModelada.new()
	pared.tamano = Vector3(4.0, 2.6, 0.45)
	pared.con_coberturas = false
	nivel.escenario.add_child(pared)
	pared.global_position = Terreno.suelo(nivel, Vector3(-3.0, 0.0, -3.0)) + Vector3.UP * pared.altura_base
	var jugador := nivel.jugador
	jugador.global_position = Terreno.suelo(nivel, Vector3(-3.0, 0.0, 1.6)) + Vector3.UP * 0.05
	jugador.rotation = Vector3.ZERO
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--foto="):
			await _fotografiar(nivel, pared, argumento.trim_prefix("--foto="))
			quit()


func _fotografiar(nivel: Nivel, pared: Node3D, carpeta: String) -> void:
	var camara := Camera3D.new()
	nivel.add_child(camara)
	camara.cull_mask = nivel.jugador.camara.cull_mask
	nivel.get_node("Interfaz").hide()
	nivel.jugador.fusil.hide()
	camara.make_current()
	var vistas := [[Vector3(0.6, 1.6, 4.6), Vector3(0, 1.4, 0)], [Vector3(-1.9, 1.6, 2.2), Vector3(-0.2, 1.5, 0)],
		[Vector3(3.6, 1.5, 2.6), Vector3(0.6, 1.0, 0)], [Vector3(-1.5, 1.6, -4.2), Vector3(0, 1.3, 0)]]
	for i in vistas.size():
		camara.global_position = pared.global_position + vistas[i][0]
		camara.look_at(pared.global_position + vistas[i][1])
		for f in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/pared%d.png" % [carpeta, i])
