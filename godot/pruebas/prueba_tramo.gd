extends SceneTree
## Prueba automática del tramo. Desde la carpeta godot/:
##   godot_console --headless --fixed-fps 120 --path . --script res://pruebas/prueba_tramo.gd
## Con ventana (sin --headless) y «-- --capturas» guarda además imágenes en capturas/.

var _fallos := 0
var _nivel: Nivel
var _capturar := "--capturas" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_ejecutar()


func _ejecutar() -> void:
	await _cargar()
	var jugador := _nivel.jugador
	await _esperar(0.5)
	_comprobar(jugador.is_on_floor(), "el jugador empieza apoyado en el suelo")
	await _captura("1_inicio")
	await _esperar(3.0)
	_comprobar(jugador.salud.actual == 100, "la cobertura intermedia protege en la salida")

	_apuntar(_nivel.ametralladora.global_position + Vector3.UP * 0.7)
	await _esperar(0.1)
	jugador.disparar()
	_comprobar(_nivel.ametralladora.salud.actual == 100, "desde la salida no se alcanza a la ametralladora")
	jugador.rotation = Vector3.ZERO
	jugador.camara.rotation = Vector3.ZERO

	var companero: Companero = _nivel.get_node("Companero")
	_comprobar(companero.position.z < -9.0, "el compañero abre camino aunque el jugador no se mueva")
	Input.action_press("avanzar")
	await _esperar(1.0)
	Input.action_release("avanzar")
	_comprobar(jugador.position.z < -3.5 and absf(jugador.position.x) < 0.01, "W avanza hacia -Z")
	# El resto comprueba al jugador solo; el compañero tiene su propia prueba.
	companero.queue_free()
	await _esperar(0.5)
	Input.action_press("saltar")
	await _esperar(0.2)
	Input.action_release("saltar")
	_comprobar(jugador.position.y > 0.4, "Espacio salta")
	await _esperar(1.0)

	jugador.position = Vector3(0, 0, -13)
	_apuntar(_nivel.ametralladora.global_position)
	await _esperar(0.1)
	_comprobar(jugador.disparar(), "el fusil dispara")
	_comprobar(_nivel.ametralladora.salud.actual == 100, "la cobertura detiene las balas del jugador")
	await _esperar(1.3)

	jugador.position = Vector3(5, 0, -14)
	await _esperar(3.0)
	_comprobar(jugador.salud.actual < 100, "la ametralladora hiere a quien está al descubierto")
	_apuntar(_nivel.ametralladora.global_position + Vector3.UP * 0.5)
	await _esperar(0.1)
	await _captura("2_flanco")
	_comprobar(jugador.disparar(), "primer disparo a la ametralladora")
	_comprobar(_nivel.ametralladora.salud.actual == 50, "un impacto quita 50 de salud")
	await _captura("3_impacto")
	await _esperar(1.0)
	_comprobar(not jugador.disparar(), "el cerrojo impide disparar antes de 1,2 s")
	await _esperar(0.3)
	_apuntar(_nivel.ametralladora.global_position + Vector3.UP * 0.5)
	jugador.disparar()
	await _esperar(0.1)
	_comprobar(_nivel.objetivo_cumplido, "dos impactos cumplen el objetivo")
	_comprobar(not is_instance_valid(_nivel.ametralladora), "la ametralladora desaparece")
	await _captura("4_objetivo")

	await _cargar()
	jugador = _nivel.jugador
	_nivel.get_node("Companero").queue_free()
	jugador.position = Vector3(5, 0, -14)
	await _esperar(60.0 if not _capturar else 30.0)
	_comprobar(not jugador.salud.esta_vivo(), "el fuego continuado abate al jugador")
	var antes := jugador.position
	Input.action_press("avanzar")
	await _esperar(0.5)
	Input.action_release("avanzar")
	_comprobar(jugador.position.is_equal_approx(antes) and not jugador.disparar(), "abatido no se mueve ni dispara")
	await _captura("5_abatido")

	await _probar_companero()
	if _capturar:
		await _probar_raton()

	var reinicio := InputEventAction.new()
	reinicio.action = "reiniciar"
	reinicio.pressed = true
	Input.parse_input_event(reinicio)
	await _esperar(0.5)
	_nivel = current_scene as Nivel
	_comprobar(_nivel != null and _nivel.jugador.salud.actual == 100, "R reinicia la partida")

	print("RESULTADO: %s" % ("todo correcto" if _fallos == 0 else "%d fallos" % _fallos))
	quit(mini(_fallos, 1))


func _probar_companero() -> void:
	await _cargar()
	var companero: Companero = _nivel.get_node("Companero")
	var nido := _nivel.ametralladora
	_nivel.jugador.position = Vector3(0, 0, -5)
	var cubierto := await _hasta(func() -> bool: return companero.estado == Companero.Estado.CUBIERTO, 6.0)
	_comprobar(cubierto and not nido.ve_a(companero), "el compañero llega a una cobertura que lo oculta")
	await _captura("6_companero_cubierto")
	var atraido := await _hasta(func() -> bool: return nido._amenaza == companero, 6.0)
	_comprobar(atraido and nido.ve_a(companero), "se asoma, dispara y atrae a la ametralladora")
	await _captura("7_companero_dispara")
	var herido := await _hasta(func() -> bool: return companero.salud.actual < 100, 15.0)
	_comprobar(herido, "la ametralladora le responde")
	var vuelve := await _hasta(func() -> bool: return companero.estado == Companero.Estado.CUBIERTO, 8.0)
	_comprobar(vuelve and not nido.ve_a(companero), "vuelve a cubrirse")
	await _esperar(40.0)
	_comprobar(nido.salud.actual == 100, "no elimina a la ametralladora por su cuenta")
	_comprobar(companero.salud.esta_vivo(), "sobrevive a un combate largo")

	# El jugador ocupa su cobertura: tiene que irse a otra.
	var anterior := companero._cobertura
	_nivel.jugador.position = anterior.global_position
	await _esperar(0.2)
	_comprobar(companero._cobertura != null and companero._cobertura != anterior, "cede la cobertura al jugador")

	nido.salud.recibir_dano(100)
	_nivel.jugador.position = Vector3(5, 0, -24)
	await _esperar(9.0)
	_comprobar(companero.global_position.distance_to(_nivel.jugador.global_position) < 6.0,
		"sin enemigos, rodea los obstáculos y sigue al jugador")


func _hasta(condicion: Callable, segundos_maximos: float) -> bool:
	for i in ceili(segundos_maximos * Engine.physics_ticks_per_second):
		if condicion.call():
			return true
		await physics_frame
	return false


## El ratón solo se puede capturar con ventana, así que esto no se comprueba en --headless.
func _probar_raton() -> void:
	await _cargar()
	await _esperar(0.3)
	var movimiento := InputEventMouseMotion.new()
	movimiento.relative = Vector2(100, 0)
	Input.parse_input_event(movimiento)
	await _esperar(0.1)
	_comprobar(_nivel.jugador.rotation.y < -0.1, "mover el ratón a la derecha gira a la derecha")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	Input.parse_input_event(clic)
	await _esperar(0.1)
	_comprobar(_nivel.jugador.fraccion_cerrojo() < 1.0, "el clic izquierdo dispara")


func _cargar() -> void:
	change_scene_to_file("res://escenas/nivel.tscn")
	await scene_changed
	_nivel = current_scene as Nivel


func _esperar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await physics_frame


func _apuntar(punto: Vector3) -> void:
	var jugador := _nivel.jugador
	var direccion := punto - (jugador.position + Vector3.UP * jugador.camara.position.y)
	jugador.rotation.y = atan2(-direccion.x, -direccion.z)
	jugador.camara.rotation.x = atan2(direccion.y, Vector2(direccion.x, direccion.z).length())


func _comprobar(condicion: bool, texto: String) -> void:
	print("%s %s" % ["  OK  " if condicion else "FALLO ", texto])
	if not condicion:
		_fallos += 1


func _captura(nombre: String) -> void:
	if not _capturar:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_absolute("res://capturas")
	root.get_texture().get_image().save_png("res://capturas/%s.png" % nombre)
