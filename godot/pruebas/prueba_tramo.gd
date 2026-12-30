extends SceneTree
## Prueba automática del tramo. Desde la carpeta godot/:
##   godot_console --headless --fixed-fps 120 --path . --script res://pruebas/prueba_tramo.gd
## Es más rápido «python herramientas/probar.py», que lanza sus partes (--parte=nombre) a la vez.
## Con ventana (sin --headless) y «-- --capturas» guarda además imágenes en capturas/.

var _fallos := 0
var _ficha_fusil: Arma = load("res://datos/fusil_cerrojo.tres")
var _nivel: Nivel
var _capturar := "--capturas" in OS.get_cmdline_user_args()
var _parte := ""


func _initialize() -> void:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--parte="):
			_parte = argumento.trim_prefix("--parte=")
	_ejecutar()


func _ejecutar() -> void:
	# Las pruebas necesitan disparos exactos; la dispersión se comprueba aparte.
	_ficha_fusil.dispersion_cadera = 0.0
	var partes := {
		"basico": _probar_basico, "companero": _probar_companero, "soldados": _probar_soldados,
		"fusil": _probar_fusil, "ambiente": _probar_ambiente, "terreno": _probar_terreno,
		"trinchera": _probar_trinchera, "asalto": _probar_asalto,
		"granadas": _probar_granadas, "defensa": _probar_defensa, "flanqueo": _probar_flanqueo, "control": _probar_control,
		"bateria": _probar_bateria, "piezas": _probar_piezas, "granja": _probar_granja,
		"contraataque": _probar_contraataque, "botiquines": _probar_botiquines, "hotchkiss": _probar_hotchkiss,
	}
	# El ratón solo se puede capturar con ventana.
	if _capturar:
		partes["raton"] = _probar_raton
	for parte: String in partes:
		if _parte.is_empty() or _parte == parte:
			await partes[parte].call()
	print("RESULTADO: %s" % ("todo correcto" if _fallos == 0 else "%d fallos" % _fallos))
	quit(mini(_fallos, 1))


func _probar_basico() -> void:
	_cargar_como_el_juego()
	var jugador := _nivel.jugador
	await _esperar(0.5)
	_comprobar(jugador.is_on_floor(), "el jugador empieza apoyado en el suelo")
	await _captura("1_inicio")
	_colocar(jugador, Vector3.ZERO)
	jugador.rotation = Vector3.ZERO
	await _esperar(0.2)
	_comprobar(_nivel.ametralladora.ve_a(jugador), "nada tapa a la ametralladora al salir de la trinchera")

	jugador.rotation = Vector3.ZERO
	jugador.camara.rotation = Vector3.ZERO

	var companero: Companero = _nivel.get_node("Companero")
	var delante := await _hasta(func() -> bool: return companero.position.z < -9.0, 8.0)
	_comprobar(delante, "el compañero abre camino aunque el jugador no se mueva")
	Input.action_press("avanzar")
	await _esperar(1.0)
	Input.action_release("avanzar")
	_comprobar(jugador.position.z < -3.5 and absf(jugador.position.x) < 0.05, "W avanza hacia -Z")
	# El resto comprueba al jugador solo; el compañero tiene su propia prueba.
	companero.queue_free()
	_quitar_soldados()
	await _esperar(0.5)
	Input.action_press("saltar")
	await _esperar(0.2)
	Input.action_release("saltar")
	_comprobar(jugador.position.y > Terreno.suelo(jugador, jugador.position).y + 0.4, "Espacio salta")
	await _esperar(1.0)

	_colocar(jugador, Vector3(5, 0, -10.3))
	_apuntar(_nivel.ametralladora.global_position)
	await _esperar(0.1)
	_comprobar(jugador.disparar(), "el fusil dispara")
	_comprobar(_nivel.ametralladora.salud.actual == 100, "la cobertura detiene las balas del jugador")
	await _esperar(1.3)

	_colocar(jugador, Vector3(5, 0, -14))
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
	_comprobar(not _nivel.ametralladora_en_pie(), "dos impactos acaban con la ametralladora")
	_comprobar(not is_instance_valid(_nivel.ametralladora) and _nivel.has_node("Figura"),
		"la posición queda fuera de combate y su arma sigue ahí")
	await _esperar(0.8)
	await _captura("4_objetivo")

	await _cargar()
	jugador = _nivel.jugador
	_nivel.get_node("Companero").queue_free()
	_quitar_soldados()
	_colocar(jugador, Vector3(5, 0, -14))
	await _hasta(func() -> bool: return not jugador.salud.esta_vivo(), 90.0)
	_comprobar(not jugador.salud.esta_vivo(), "el fuego continuado abate al jugador")
	var antes := jugador.position
	Input.action_press("avanzar")
	await _esperar(0.5)
	Input.action_release("avanzar")
	_comprobar(jugador.position.is_equal_approx(antes) and not jugador.disparar(), "abatido no se mueve ni dispara")
	await _captura("5_abatido")

	var reinicio := InputEventAction.new()
	reinicio.action = "reiniciar"
	reinicio.pressed = true
	Input.parse_input_event(reinicio)
	await _esperar(0.5)
	_nivel = current_scene as Nivel
	_comprobar(_nivel != null and _nivel.jugador.salud.actual == 100, "Intro reinicia la partida")


func _probar_companero() -> void:
	await _cargar()
	var companero: Companero = _nivel.get_node("Companero")
	var nido := _nivel.ametralladora
	_quitar_soldados()
	_colocar(_nivel.jugador, Vector3(0, 0, -5))
	_colocar(companero, Vector3(-2.5, 0, -3))
	# Quieto y a tiro casi un minuto: que no muera, o el compañero deja de combatir.
	_nivel.jugador.salud.actual = 100000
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
	_colocar(_nivel.jugador, anterior.global_position)
	# Los soldados deciden cada 0,25 s: hay que darles más de una ocasión.
	var cede := await _hasta(func() -> bool:
		return companero._cobertura != null and companero._cobertura != anterior, 0.6)
	_comprobar(cede, "cede la cobertura al jugador")

	nido.salud.recibir_dano(100)
	_colocar(_nivel.jugador, Vector3(5, 0, -24))
	await _esperar(9.0)
	_comprobar(companero.global_position.distance_to(_nivel.jugador.global_position) < 6.0,
		"sin enemigos, rodea los obstáculos y sigue al jugador")


## El pie que apoya no resbala, y al caer queda tumbada.
func _probar_figura() -> void:
	var figura := Figura.new()
	figura.pisa_terreno = false
	root.add_child(figura)
	await process_frame
	figura.set_process(false)
	var resbalones: Array[float] = []
	var antes := [Vector3.ZERO, Vector3.ZERO]
	for i in 180:
		figura.velocidad = Vector3(0.0, 0.0, -4.0)
		figura.global_position += figura.velocidad / 60.0
		figura._process(1.0 / 60.0)
		var pies := [figura._piezas.botai.global_position, figura._piezas.botad.global_position]
		var bajo := 0 if pies[0].y < pies[1].y else 1
		if i > 60 and pies[bajo].y < 0.13:
			# Solo en horizontal: el tobillo sube y baja al apoyar el talón y la punta.
			var salto: Vector3 = pies[bajo] - antes[bajo]
			resbalones.append(Vector2(salto.x, salto.z).length() * 60.0)
		antes = pies
	resbalones.sort()
	_comprobar(not resbalones.is_empty() and resbalones[resbalones.size() / 2] < 0.3, "los pies no resbalan al trotar")
	figura.caer()
	for i in 180:
		figura._process(1.0 / 60.0)
	_comprobar(figura._piezas.cabeza.position.y < 0.35, "al caer queda en el suelo")
	figura.free()

	# En los tres modelos, los huesos siguen a las piezas y las manos llegan al fusil o a los puños de la ametralladora.
	for caso: Array in [[ModeloSoldado.Uniforme.FRANCES, Figura.Arma3D.FUSIL], [ModeloSoldado.Uniforme.ALEMAN, Figura.Arma3D.FUSIL],
			[ModeloSoldado.Uniforme.ALEMAN_ABRIGO, Figura.Arma3D.FUSIL], [ModeloSoldado.Uniforme.ALEMAN, Figura.Arma3D.AMETRALLADORA]]:
		var soldado := Figura.new()
		soldado.pisa_terreno = false
		soldado.uniforme = caso[0]
		soldado.lleva = caso[1]
		root.add_child(soldado)
		await process_frame
		soldado.set_process(false)
		var lejos := 0.0
		for apuntado: float in [0.0, 1.0]:
			soldado.apuntado = apuntado
			for i in 60:
				soldado._process(1.0 / 60.0)
			for lado: float in [-1.0, 1.0]:
				var mano := soldado._modelo.get_bone_pose_position(soldado._modelo.find_bone("manod" if lado > 0.0 else "manoi"))
				lejos = maxf(lejos, mano.distance_to(soldado._arma.transform * soldado._agarre(lado).origin))
		_comprobar(lejos < 0.02, "uniforme %d, arma %d: la sujeta con las dos manos" % caso)
		soldado.free()


func _probar_soldados() -> void:
	await _probar_figura()
	await _cargar()
	var jugador := _nivel.jugador
	# Los de la batería no combaten todavía.
	var soldados := _nivel.get_node("Soldados").get_children().filter(func(s: SoldadoEnemigo) -> bool: return not s.en_espera)
	_nivel.get_node("Companero").queue_free()
	var cubiertos := await _hasta(func() -> bool:
		return soldados.all(func(s: Soldado) -> bool: return s.estado == Soldado.Estado.CUBIERTO and not s.ve_a(jugador)), 3.0)
	_comprobar(cubiertos,
		"los soldados empiezan a cubierto")
	var derecho: SoldadoEnemigo = soldados[1]

	# Se deja solo al soldado de la derecha, sin la ametralladora.
	for otro: Soldado in soldados:
		if otro != derecho:
			otro.queue_free()
	_nivel.ametralladora.salud.recibir_dano(100)
	_comprobar(not _nivel.objetivo_cumplido, "sin ametralladora aún queda despejar la posición")
	_colocar(jugador, Vector3(5, 0, -14))
	var asomado := await _hasta(func() -> bool: return derecho.estado == Soldado.Estado.ASOMADO, 8.0)
	_comprobar(asomado, "el soldado se asoma cuando tiene al jugador a tiro")
	var salud_antes := jugador.salud.actual
	await _esperar(0.7)
	_comprobar(jugador.salud.actual == salud_antes, "apunta antes de disparar")
	await _captura("8_soldado_asomado")
	var herido := await _hasta(func() -> bool: return jugador.salud.actual < 100, 30.0)
	_comprobar(herido, "el soldado hiere al jugador al descubierto")

	var anterior := derecho._cobertura
	_colocar(jugador, Vector3(11, 0, -24.5))
	var cambia := await _hasta(func() -> bool: return derecho._cobertura != anterior, 1.0)
	_comprobar(cambia, "si lo flanquean, deja su cobertura")

	jugador.salud.curar(100)
	derecho.set_physics_process(false)
	_colocar(derecho, Vector3(6.5, 0, -25))
	_colocar(jugador, Vector3(2.5, 0, -25.5))
	await _esperar(1.3)
	_apuntar(derecho.global_position + Vector3.UP * 0.9)
	await _esperar(0.1)
	jugador.disparar()
	_comprobar(derecho.salud.actual == 50, "un disparo al cuerpo deja al soldado a la mitad")
	await _esperar(1.3)
	_apuntar(derecho.global_position + Vector3.UP * 1.55)
	jugador.disparar()
	_comprobar(not derecho.salud.esta_vivo(), "un segundo disparo lo abate")
	await _esperar(0.6)
	await _esperar(0.4)
	var cabeza: Node3D = derecho.get_node("Figura")._piezas.cabeza
	_comprobar(cabeza.global_position.y - derecho.global_position.y < 0.6, "el soldado abatido queda tendido")
	await _captura("9_soldado_caido")

	await _cargar()
	var otro: SoldadoEnemigo = _nivel.get_node("Soldados/Derecho")
	otro.set_physics_process(false)
	_colocar(_nivel.jugador, otro.global_position + Vector3(0, 0, -4))
	_apuntar(otro.global_position + Vector3.UP * 1.55)
	await _esperar(0.1)
	_apuntar(otro.global_position + Vector3.UP * 1.55)
	_nivel.jugador.disparar()
	_comprobar(not otro.salud.esta_vivo(), "un disparo a la cabeza lo abate")


func _probar_fusil() -> void:
	await _cargar()
	_quitar_soldados()
	var jugador := _nivel.jugador
	var fusil := jugador.fusil
	fusil.arma.dispersion_cadera = 2.0
	await _esperar(0.3)
	await _captura("10_fusil_cadera")
	_comprobar(fusil.dispersion() > 1.9, "desde la cadera la bala se desvía")
	Input.action_press("apuntar")
	await _esperar(0.4)
	_comprobar(fusil.apuntado == 1.0 and fusil.dispersion() < 0.1 and jugador.camara.fov < 39.0,
		"apuntar alinea la mira, acerca la vista y da precisión")
	await _captura("11_fusil_apuntado")
	jugador.disparar()
	await _esperar(0.6)
	_comprobar(fusil.estado == Fusil.Estado.CERROJO and fusil._cerrojo.position.z > 0.05, "tras disparar acciona el cerrojo")
	_comprobar(fusil._manos.separacion_pomo(fusil._cerrojo) < 0.01, "la mano derecha mueve el cerrojo")
	await _captura("12_fusil_cerrojo")
	await _esperar(0.7)
	_comprobar(fusil.estado == Fusil.Estado.LISTO and fusil.municion == 4, "queda listo con un cartucho menos")

	fusil.recargar()
	await _esperar(0.3)
	_comprobar(fusil.apuntado < 1.0 and not jugador.disparar(), "recargando no apunta ni dispara")
	await _esperar(0.9)
	await _captura("13_fusil_recarga")
	await _esperar(1.6)
	Input.action_release("apuntar")
	_comprobar(fusil.municion == 5 and fusil.reserva == 59, "la recarga repone solo lo gastado")
	_comprobar(not fusil.recargar(), "lleno no recarga")

	for i in 5:
		jugador.disparar()
		await _esperar(1.3)
	_comprobar(fusil.estado == Fusil.Estado.RECARGA, "al vaciarse recarga solo")
	await _esperar(2.8)
	_comprobar(fusil.municion == 5 and fusil.reserva == 54, "vuelve a tener cinco cartuchos")
	fusil.municion = 0
	fusil.reserva = 0
	_comprobar(not jugador.disparar() and fusil.estado == Fusil.Estado.LISTO, "sin munición no dispara ni recarga")
	fusil.arma.dispersion_cadera = 0.0


func _probar_ambiente() -> void:
	await _cargar()
	var figuras := _nivel.find_children("Figura", "Figura", true, false)
	_comprobar(figuras.all(func(f: Figura) -> bool:
		return (f.uniforme == ModeloSoldado.Uniforme.FRANCES) == (f.fusil == PiezasSoldado.Modelo.BERTHIER)), "los franceses llevan el Berthier y los enemigos el Gewehr")
	_quitar_soldados()
	var jugador := _nivel.jugador
	var artilleria: Artilleria = _nivel.get_node("Artilleria")
	artilleria.activa = false
	await _esperar(0.5)
	var vista := jugador.camara.global_basis.z
	artilleria.proyectil_cercano()
	artilleria.disparo_lejano()
	# Enseguida: si cae lejos, el temblor dura menos de 0,2 s.
	await _esperar(0.1)
	_comprobar(jugador._temblor > 0.0 and jugador.camara.global_basis.z.is_equal_approx(vista),
		"la artillería sacude la cámara sin desviar la puntería")
	await _esperar(0.3)
	await _captura("14_artilleria")
	_comprobar(jugador.salud.actual == 100, "la artillería no hiere al jugador")
	_apuntar(Terreno.suelo(jugador, Vector3(0, 0, -5)))
	await _esperar(0.1)
	jugador.disparar()
	await _esperar(0.12)
	await _captura("15_impacto_tierra")
	await _esperar(9.0)
	# Los sonidos no cuentan: duran tiempo real y aquí la partida va acelerada.
	var restos := artilleria.get_children().filter(func(n: Node) -> bool: return n is not AudioStreamPlayer3D)
	_comprobar(restos.size() == 2, "los efectos visuales se borran al terminar")

	_colocar(jugador, Vector3(12, 0, 1))
	jugador.rotation = Vector3(0, -PI / 2, 0)
	Input.action_press("avanzar")
	await _esperar(1.5)
	Input.action_release("avanzar")
	_comprobar(jugador.position.x < 13.6 and jugador.position.y > -3.0, "los límites impiden salir del mapa")

	# Reflejo: la cámara espejo está a la misma distancia bajo el agua que la del jugador sobre ella.
	var reflejo: Reflejo = _nivel.get_node("Reflejo")
	_colocar(jugador, Vector3(-10.8, 0, 7.25))
	await _esperar(0.5)
	var ojos := jugador.camara.get_camera_transform().origin
	_comprobar(absf(reflejo.altura + 1.6) < 0.15 and absf((ojos.y + reflejo._camara.global_position.y) * 0.5 - reflejo.altura) < 0.05,
		"en la trinchera, el espejo está en el agua del fondo")
	_colocar(jugador, Vector3(-1, 0, -2))
	jugador.rotation = Vector3(0, 0.25, 0)
	await _esperar(1.5)
	_comprobar(absf(reflejo.altura) < 0.6 and reflejo._camara.cull_mask & Reflejo.CAPA_TRINCHERA == 0,
		"fuera, el espejo pasa a los charcos y no ve la trinchera")
	await _captura("22_reflejo")

	# Salpicadura: se busca un charco delante, en campo abierto, y se le dispara.
	var terreno: Terreno = _nivel.get_node("Escenario/Terreno")
	var charco := Vector3.INF
	var seco := Vector3.INF
	for i in 400:
		var p := Terreno.suelo(jugador, Vector3(-6.0 + (i % 20) * 0.4, 0, -4.0 - (i / 20) * 0.2))
		if not Vision.libre(jugador, jugador.camara.global_position, p + Vector3.UP * 0.1):
			continue
		if terreno.nivel_agua(p) > -INF:
			charco = p
		else:
			seco = p
	_comprobar(charco != Vector3.INF and seco != Vector3.INF, "el terreno distingue los charcos del barro")
	for sitio: Vector3 in [seco, charco]:
		var antes := reflejo._siguiente
		Efectos.impacto_escenario(_nivel, {"position": sitio, "normal": Vector3.UP, "collider": terreno})
		_comprobar((reflejo._siguiente != antes) == (sitio == charco),
			"la bala en el charco abre ondas" if sitio == charco else "la bala en el barro no salpica")
	await _esperar(0.25)
	await _captura("23_salpicadura")


func _probar_trinchera() -> void:
	_cargar_como_el_juego()
	var jugador := _nivel.jugador
	var companero: Companero = _nivel.get_node("Companero")
	await _esperar(6.0)
	_comprobar(jugador.salud.actual == 100 and companero.salud.actual == 100 and jugador.global_position.y < -1.2,
		"en la trinchera se está a salvo")
	_comprobar(companero.global_position.distance_to(_nivel.reunion.global_position) < 1.0,
		"el compañero va a la salida y espera al jugador")
	_comprobar(_nivel.ofensiva.fase == Ofensiva.Fase.BOMBARDEO and "espera la orden" in _objetivo(_nivel),
		"durante el bombardeo hay que esperar la orden")

	# De pie en el fondo no se ve nada; subido al banco de tiro, sí.
	var frente := Vector3(-1.6, 0.4, -6.0)
	_colocar(jugador, Vector3(-1.6, 0, 7.6))
	await _esperar(0.2)
	_comprobar(not Vision.libre(jugador, jugador.camara.global_position, frente), "el parapeto tapa a quien está en el fondo")
	jugador.rotation = Vector3.ZERO
	await _captura("18_trinchera_fondo")
	Input.action_press("avanzar")
	await _esperar(0.8)
	Input.action_release("avanzar")
	await _esperar(0.3)
	_comprobar(Vision.libre(jugador, jugador.camara.global_position, frente), "se sube andando al banco de tiro y se ve tierra de nadie")
	await _captura("19_banco_de_tiro")

	# La secuencia completa, con el jugador esperando junto al compañero.
	Ofensiva.ya_vista = false
	await _cargar(true)
	jugador = _nivel.jugador
	companero = _nivel.get_node("Companero")
	var ofensiva := _nivel.ofensiva
	_colocar(jugador, Vector3(-1.5, 0, 7.6))
	jugador.rotation = Vector3(0, -PI / 2, 0)
	await _esperar(14.0)
	await _captura("20_bombardeo")
	var calla := await _hasta(func() -> bool: return ofensiva.fase == Ofensiva.Fase.SILENCIO, 12.0)
	_comprobar(calla and companero._guiando and companero._postura > 0.9, "el compañero aguanta agachado hasta la orden")
	var suena := await _hasta(func() -> bool: return ofensiva.fase == Ofensiva.Fase.ATAQUE, 5.0)
	_comprobar(suena and "sal de la trinchera" in _objetivo(_nivel), "tras el silencio suena el silbato")
	await _esperar(0.7)
	await _captura("21_silbato")
	var sale := await _hasta(func() -> bool: return companero.global_position.z < 4.8, 6.0)
	_comprobar(sale and jugador.salud.actual == 100, "con la orden, el compañero sale y nadie ha resultado herido")

	await _cargar(true)
	_comprobar(_nivel.ofensiva._queda < 5.0, "al reintentar, la espera es corta")
	_colocar(_nivel.jugador, Vector3(0.5, 0, 4.0))
	await _esperar(0.1)
	_comprobar(_nivel.ofensiva.fase == Ofensiva.Fase.ATAQUE, "si el jugador sale antes, se adelanta la orden")

	# Recorrido completo andando, como el jugador: de la salida a tierra de nadie.
	await _cargar()
	jugador = _nivel.jugador
	companero = _nivel.get_node("Companero")
	await _esperar(0.5)
	Input.action_press("avanzar")
	var fuera := await _hasta(func() -> bool:
		_encarar_camino(jugador, Vector3(0.5, 0, 0))
		return jugador.global_position.z < 1.0, 14.0)
	Input.action_release("avanzar")
	_comprobar(fuera and jugador.salud.actual > 70, "se sale andando por la rampa")
	_comprobar(not "sal de la trinchera" in _objetivo(_nivel), "al salir cambia el objetivo")
	var ataca := await _hasta(func() -> bool: return companero.global_position.z < -5.0, 8.0)
	_comprobar(ataca, "el compañero sale detrás y toma posiciones")


## La trinchera enemiga.
func _probar_asalto() -> void:
	await _cargar()
	var jugador := _nivel.jugador
	jugador.salud.maxima = 100000
	jugador.salud.actual = 100000
	_nivel.get_node("Companero").queue_free()
	var defensores: Array[Soldado] = []
	for soldado: Soldado in _nivel.get_node("Soldados").get_children():
		if soldado.name.begins_with("Trinchera"):
			defensores.append(soldado)
		else:
			soldado.queue_free()
	_nivel.ametralladora.salud.recibir_dano(100)
	# Aquí se mira la defensa de la trinchera; las salidas se prueban aparte.
	_nivel.get_node("Flanqueo").set_physics_process(false)
	_colocar(jugador, Vector3(2.5, 0, -20))
	await _esperar(0.1)
	_comprobar("toma la trinchera" in _objetivo(_nivel), "sin ametralladora, el objetivo es la trinchera")
	await _esperar(0.1)
	_comprobar(defensores.all(func(s: Soldado) -> bool: return not s.ve_a(jugador)), "en el fondo de su trinchera no se los ve")
	var sube := await _hasta(func() -> bool:
		return defensores.any(func(s: Soldado) -> bool: return s.estado == Soldado.Estado.ASOMADO and s.ve_a(jugador)), 10.0)
	_comprobar(sube, "suben al banco de tiro para disparar")
	jugador.rotation = Vector3.ZERO
	await _captura("24_trinchera_enemiga")
	var salud_antes := jugador.salud.actual
	await _esperar(20.0)
	_comprobar(jugador.salud.actual < salud_antes, "disparan por encima del parapeto")
	_comprobar(defensores.all(func(s: Soldado) -> bool: return s.global_position.y < -0.9), "no salen de su trinchera")

	# Con el jugador dentro, el banco ya no protege: tienen que usar las esquinas.
	_colocar(jugador, Vector3(-9, 0, -31.4))
	jugador.rotation = Vector3(0, -PI / 2, 0)
	var esquina := await _hasta(func() -> bool:
		return defensores.any(func(s: Soldado) -> bool:
			return s.estado == Soldado.Estado.CUBIERTO and not s._cobertura.get_parent() is Cajon and not s.ve_a(jugador)), 12.0)
	_comprobar(esquina, "dentro se cubren tras las esquinas")
	await _captura("25_dentro")
	for soldado in defensores:
		soldado.salud.recibir_dano(100)
	_comprobar(not _nivel.objetivo_cumplido and "vuela el cañón" in _objetivo(_nivel) and "trinchera tomada" in _nivel.ofensiva.subtitulo,
		"al caer todos, la trinchera está tomada y toca el cañón")

	for lado: float in [-1.0, 1.0]:
		_colocar(jugador, Vector3(11.5 * lado, 0, -25.5))
		jugador.rotation = Vector3.ZERO
		await _esperar(0.2)
		Input.action_press("avanzar")
		await _esperar(1.5)
		Input.action_release("avanzar")
		_comprobar(jugador.global_position.y < -1.4 and jugador.global_position.z < -30.0,
			"se entra andando por la rampa %s" % ("izquierda" if lado < 0.0 else "derecha"))
	for x: float in [-6.0, 5.0]:
		_colocar(jugador, Vector3(x, 0, -35.2))
		jugador.rotation = Vector3.ZERO
		await _esperar(0.2)
		Input.action_press("avanzar")
		await _esperar(1.6)
		Input.action_release("avanzar")
		_comprobar(jugador.global_position.y > -0.6 and jugador.global_position.z < -39.5, "se sale andando por detrás (x = %d)" % x)


func _probar_granadas() -> void:
	await _cargar()
	var jugador := _nivel.jugador
	_nivel.get_node("Companero").queue_free()
	_nivel.ametralladora.set_physics_process(false)
	var blanco: SoldadoEnemigo = _nivel.get_node("Soldados/TrincheraCentro")
	for soldado in _nivel.get_node("Soldados").get_children():
		if soldado != blanco:
			soldado.queue_free()
	blanco.set_physics_process(false)

	# El soldado está al otro lado de la revuelta: solo se le alcanza por encima.
	_colocar(blanco, Vector3(-1.2, 0, -34.4))
	_colocar(jugador, Vector3(2.6, 0, -34.6))
	await _esperar(0.3)
	_comprobar(not blanco.ve_a(jugador), "hay una pared entre el jugador y el soldado")
	jugador.rotation = Vector3(0, PI / 2, 0)
	jugador.camara.rotation.x = deg_to_rad(76)
	_comprobar(jugador.lanzar_granada() and jugador.granadas == 3, "lanza una granada")
	_comprobar(not jugador.disparar() and not jugador.lanzar_granada(), "mientras lanza no dispara")
	var sale := await _hasta(func() -> bool: return not get_nodes_in_group(Granada.GRUPO).is_empty(), 0.6)
	var granada: Granada = get_first_node_in_group(Granada.GRUPO)
	_comprobar(sale and granada.linear_velocity.y > 8.0, "sale hacia donde se mira")
	await _esperar(0.7)
	_comprobar(jugador.fusil.estado == Fusil.Estado.LISTO, "recupera el fusil")
	await _esperar(2.1)
	_comprobar(granada.global_position.y > Terreno.suelo(granada, granada.global_position).y, "se queda sobre el suelo")
	await _esperar(0.4)
	_comprobar(not is_instance_valid(granada) and not blanco.salud.esta_vivo(), "abate al soldado tras la esquina")

	# Las paredes paran la metralla.
	await _cargar()
	jugador = _nivel.jugador
	_quitar_soldados()
	_nivel.get_node("Companero").queue_free()
	_nivel.ametralladora.set_physics_process(false)
	_colocar(jugador, Vector3(4.5, 0, -10.2))
	_detonar(Vector3(4.5, 0, -13.5))
	await _esperar(0.1)
	_comprobar(jugador.salud.actual == 100, "un muro protege de la explosión")
	_detonar(Vector3(4.5, 0, -6.0))
	await _esperar(0.1)
	_comprobar(jugador.salud.actual < 100 and jugador.salud.esta_vivo(), "de cerca, también hiere al jugador")
	jugador.granadas = 0
	_comprobar(not jugador.lanzar_granada(), "sin granadas no lanza")

	# Un soldado a cubierto huye de la que cae a su lado.
	await _cargar()
	var alerta: SoldadoEnemigo = _nivel.get_node("Soldados/Izquierdo")
	_nivel.get_node("Companero").queue_free()
	await _hasta(func() -> bool: return alerta.estado == Soldado.Estado.CUBIERTO, 3.0)
	var cobertura := alerta._cobertura
	_soltar(cobertura.global_position + Vector3(1.5, 0.3, -0.5))
	var huye := await _hasta(func() -> bool: return alerta._cobertura != cobertura, 2.4)
	_comprobar(huye, "el soldado huye de la granada")

	await _cargar()
	_nivel.ametralladora.set_physics_process(false)
	_colocar(_nivel.jugador, Vector3(3.2, 0, -21))
	_nivel.jugador.rotation = Vector3.ZERO
	_quitar_soldados()
	await _esperar(0.3)
	_nivel.jugador.lanzar_granada()
	await _esperar(0.45)
	await _captura("26_granada_lanzada")
	await _esperar(2.98)
	await _captura("27_granada_explota")


## Granadas que lanzan los defensores.
func _probar_defensa() -> void:
	var hay_granada := func() -> bool: return not get_nodes_in_group(Granada.GRUPO).is_empty()
	for escapa: bool in [false, true]:
		var defensor := await _preparar_defensa()
		var jugador := _nivel.jugador
		var hud := _nivel.get_node("Interfaz/HUD")
		var arma_brazo := await _hasta(func() -> bool: return defensor._lanzando > 0.0, 15.0)
		_comprobar(arma_brazo and not hay_granada.call(), "echa el brazo atrás antes de lanzar")
		await _esperar(0.6)
		await _captura("28_defensor_lanza")
		await _hasta(hay_granada, 1.0)
		var granada: Granada = get_first_node_in_group(Granada.GRUPO)
		_comprobar(granada != null and hud.granada_cercana() == granada, "se avisa al jugador en cuanto sale")
		await _esperar(2.0)
		_comprobar(is_instance_valid(granada) and granada.global_position.distance_to(jugador.global_position) < 4.0, "cae cerca del jugador")
		await _captura("29_aviso_granada")
		if escapa:
			# Reacciona cuando ya ha caído y dobla la esquina.
			Input.action_press("avanzar")
			await _hasta(func() -> bool:
				_encarar_camino(jugador, Vector3(-4.0, -1.6, -35.3))
				return not hay_granada.call(), 3.0)
			Input.action_release("avanzar")
		else:
			await _esperar(2.8)
		if escapa:
			_comprobar(jugador.salud.actual > 60, "da tiempo a escapar (%d)" % jugador.salud.actual)
		else:
			_comprobar(jugador.salud.actual < 100, "quien se queda resulta herido (%d)" % jugador.salud.actual)
			_comprobar(defensor.granadas == 0, "gasta la que llevaba")

	var abatido := await _preparar_defensa()
	await _hasta(func() -> bool: return abatido._lanzando > 0.0, 15.0)
	abatido.salud.recibir_dano(100)
	await _esperar(1.5)
	_comprobar(not hay_granada.call(), "si cae antes de lanzar, no hay granada")


## Un defensor en la trinchera y el jugador en el tramo izquierdo, donde no se ven.
func _preparar_defensa() -> SoldadoEnemigo:
	await _cargar()
	_nivel.get_node("Companero").queue_free()
	_nivel.ametralladora.set_physics_process(false)
	var defensor: SoldadoEnemigo = _nivel.get_node("Soldados/TrincheraCentro")
	for soldado in _nivel.get_node("Soldados").get_children():
		if soldado != defensor:
			soldado.queue_free()
	defensor.error_lanzamiento = 0.0
	_colocar(_nivel.jugador, Vector3(-9.0, 0, -31.4))
	_nivel.jugador.rotation = Vector3(0, -PI / 2, 0)
	return defensor


func _soltar(punto: Vector3) -> Granada:
	var granada: Granada = load("res://escenas/granada.tscn").instantiate()
	_nivel.add_child(granada)
	granada.global_position = punto
	return granada


func _detonar(punto: Vector3) -> void:
	_soltar(Terreno.suelo(_nivel, punto) + Vector3.UP * 0.1)._edad = 10.0


## Quien acampa en un sitio acaba rodeado.
func _probar_flanqueo() -> void:
	# Tras los sacos no llega ninguna bala de frente.
	var flanqueo := await _acampar(Vector3(4.5, 0, -10.3), false)
	var jugador := _nivel.jugador
	await _esperar(flanqueo.segundos_quieto - 2.0)
	_comprobar(flanqueo.enviado == null, "no flanquean enseguida")
	jugador.global_position.x += 1.5
	await _hasta(func() -> bool: return flanqueo.enviado != null, 4.0)
	var enviado := flanqueo.enviado
	_comprobar(enviado != null and "nos rodean" in _nivel.ofensiva.subtitulo, "asomarse no los detiene, y se avisa al jugador")
	if enviado == null:
		return
	_colocar(jugador, Vector3(4.5, 0, -10.3))
	var dispara := await _hasta(func() -> bool: return enviado._apuntando and enviado.ve_a(jugador), 25.0)
	_comprobar(dispara, "llega a un sitio desde el que lo ve")
	jugador.rotation.y = PI / 2
	await _captura("31_flanqueo")
	# Con su puntería normal puede pasar medio minuto fallando.
	enviado.punteria = 1.0
	_comprobar(await _hasta(func() -> bool: return jugador.salud.actual < jugador.salud.maxima, 40.0), "y lo hiere")
	enviado.salud.recibir_dano(100)
	await _esperar(flanqueo.segundos_entre_flanqueos - 1.0)
	_comprobar(flanqueo.enviado == null, "al caer, hay una pausa")

	# Moverse lo evita.
	flanqueo = await _acampar(Vector3(4.5, 0, -10.3), false)
	for i in 4:
		await _esperar(flanqueo.segundos_quieto * 0.5)
		_colocar(_nivel.jugador, Vector3(4.5 if i % 2 else -4.5, 0, -10.3))
	_comprobar(flanqueo.enviado == null, "a quien se mueve no lo flanquean")

	# También salen de la trinchera, pero solo uno.
	flanqueo = await _acampar(Vector3(7, 0, -20.5), true)
	var sale := await _hasta(func() -> bool:
		return flanqueo.enviado != null and flanqueo.enviado.estado == Soldado.Estado.ASOMADO, 40.0)
	_comprobar(sale and flanqueo.enviado.global_position.z > -28.0, "un defensor sale de la trinchera para rodearlo")
	var fuera := _nivel.get_node("Soldados").get_children().filter(func(s: Node3D) -> bool: return s is Soldado and s.global_position.z > -28.0)
	_comprobar(fuera.size() == 1, "los demás la siguen defendiendo")

	# En la propia trinchera, antes de salir, se puede esperar.
	flanqueo = await _acampar(Vector3(0.5, 0, 7.4), false)
	await _esperar(flanqueo.segundos_quieto + 2.0)
	_comprobar(flanqueo.enviado == null, "en la trinchera propia no lo buscan")


func _acampar(sitio: Vector3, primera_linea_tomada: bool) -> Flanqueo:
	await _cargar()
	_nivel.get_node("Companero").queue_free()
	_nivel.jugador.salud.maxima = 100000
	_nivel.jugador.salud.actual = 100000
	if primera_linea_tomada:
		_nivel.ametralladora.salud.recibir_dano(100)
		for nombre: String in ["Izquierdo", "Derecho"]:
			_nivel.get_node("Soldados/" + nombre).queue_free()
	_colocar(_nivel.jugador, sitio)
	return _nivel.get_node("Flanqueo")


func _probar_control() -> void:
	await _cargar()
	var jugador := _nivel.jugador
	_colocar(jugador, Vector3(8, 0, -14))
	_nivel.ametralladora.salud.recibir_dano(100)
	_nivel.get_node("Soldados/Izquierdo").salud.recibir_dano(100)
	_comprobar(not PuntoControl.hay_guardado() and "tiradores" in _objetivo(_nivel), "con un tirador en pie aún no se guarda")
	_nivel.get_node("Soldados/TrincheraFondo").salud.recibir_dano(100)
	jugador.fusil.municion = 2
	jugador.fusil.reserva = 0
	jugador.granadas = 3
	_nivel.get_node("Soldados/Derecho").salud.recibir_dano(100)
	_comprobar(PuntoControl.hay_guardado() and "Punto de control" in _nivel.ofensiva.subtitulo, "al caer la primera línea se guarda y se avisa")
	jugador.salud.recibir_dano(100)
	_comprobar("punto de control" in _objetivo(_nivel), "al morir se ofrece volver al punto de control")

	await _pulsar_reiniciar(false)
	jugador = _nivel.jugador
	var sitio := _nivel.punto_control.global_position
	await _captura("30_punto_control")
	_comprobar(jugador.salud.actual == 100 and Vector2(jugador.position.x - sitio.x, jugador.position.z - sitio.z).length() < 0.3,
		"Intro devuelve al punto de control, curado")
	_comprobar(jugador.fusil.municion == 2 and jugador.fusil.reserva == 30 and jugador.granadas == 3, "conserva la munición, con un mínimo")
	_comprobar(_nivel.enemigos_en_pie() == 8 and not _nivel.ametralladora_en_pie() and _nivel.has_node("Figura"),
		"los abatidos no vuelven y el tirador sigue tendido")
	_comprobar("toma la trinchera" in _objetivo(_nivel) and _nivel.ofensiva.fase == Ofensiva.Fase.ATAQUE, "no se repite el bombardeo")
	await _esperar(6.0)
	_comprobar(jugador.salud.actual == 100, "se aparece a cubierto")
	var companero: Companero = _nivel.get_node("Companero")
	_comprobar(companero.global_position.distance_to(jugador.global_position) < 14.0, "el compañero está al lado")

	for enemigo: Node3D in _nivel.punto_trinchera.exigidos:
		if is_instance_valid(enemigo):
			enemigo.salud.recibir_dano(100)
	_comprobar("trinchera tomada" in _nivel.ofensiva.subtitulo, "al caer la trinchera se vuelve a guardar")
	jugador.salud.recibir_dano(100)
	await _pulsar_reiniciar(false)
	jugador = _nivel.jugador
	await _captura("32_segundo_punto")
	_comprobar(jugador.global_position.y < -1.2 and jugador.global_position.z < -30.0 and _nivel.enemigos_en_pie() == 5,
		"se vuelve dentro de la trinchera tomada")
	await _esperar(8.0)
	_comprobar(jugador.salud.actual == 100, "y a cubierto de la batería")
	_nivel.terminar()
	await _pulsar_reiniciar(false)
	_comprobar(not PuntoControl.hay_guardado() and _nivel.enemigos_en_pie() == 12, "tras ganar, Intro empieza de cero")

	for nombre: String in ["Ametralladora", "Soldados/Izquierdo", "Soldados/Derecho"]:
		_nivel.get_node(nombre).salud.recibir_dano(100)
	await _pulsar_reiniciar(true)
	_comprobar(not PuntoControl.hay_guardado() and _nivel.en_trinchera(), "Mayús+Intro empieza de cero")


## El cañón del final: sus servidores, la carga y la explosión.
func _probar_bateria() -> void:
	await _cargar()
	var jugador := _nivel.jugador
	var bateria := _nivel.bateria
	var servidores := bateria.servidores.duplicate()
	_nivel.get_node("Companero").queue_free()
	_nivel.ametralladora.set_physics_process(false)
	for soldado: Node in _nivel.get_node("Soldados").get_children():
		if not soldado in servidores:
			soldado.set_physics_process(false)
	_colocar(jugador, Vector3(0, 0, -29))
	jugador.rotation = Vector3.ZERO
	bateria._espera = 0.1
	await _esperar(0.2)
	await _captura("33_canonazo")
	_comprobar(bateria._espera > 5.0 and jugador.salud.actual == 100, "el cañón dispara a lo lejos")
	await _esperar(6.0)
	_comprobar(servidores.all(func(s: SoldadoEnemigo) -> bool: return s.en_espera and s._rival == null), "sus servidores siguen a lo suyo")
	for exigido: Node3D in _nivel.punto_trinchera.exigidos:
		exigido.salud.recibir_dano(100)
	await _esperar(1.0)
	_comprobar(servidores.all(func(s: SoldadoEnemigo) -> bool: return not s.en_espera and s._rival == jugador), "al caer la trinchera, lo defienden")
	_colocar(jugador, Vector3(5, 0, -40))
	jugador.salud.maxima = 100000
	jugador.salud.actual = 100000
	jugador.rotation = Vector3(0, 0.15, 0)
	await _esperar(6.0)
	await _captura("34_bateria")
	await _esperar(14.0)
	_comprobar(jugador.salud.actual < 100000, "disparan a quien se acerca")
	_comprobar(servidores.all(func(s: SoldadoEnemigo) -> bool: return s.global_position.y > -1.0), "ninguno se mete en la trinchera")
	for servidor: Node3D in servidores:
		servidor.salud.recibir_dano(100)

	# Se llega andando desde la trinchera.
	_colocar(jugador, Vector3(5, 0, -35.2))
	Input.action_press("avanzar")
	var llega := await _hasta(func() -> bool:
		_encarar_camino(jugador, Vector3(4.8, 0, -51.4))
		return bateria.puede_colocar(), 20.0)
	Input.action_release("avanzar")
	_comprobar(llega, "se llega andando al cañón")
	await _esperar(0.3)
	_apuntar(bateria.canon.recamara())
	await _captura("35_canon")
	Input.action_press("usar")
	await _esperar(1.5)
	_comprobar(bateria.progreso > 0.4 and not jugador.disparar(), "con las manos ocupadas no se dispara")
	Input.action_release("usar")
	await _esperar(0.1)
	_comprobar(bateria.progreso == 0.0 and bateria.carga == null, "soltar la tecla cancela")
	Input.action_press("usar")
	await _esperar(bateria.segundos_colocar + 0.1)
	Input.action_release("usar")
	_comprobar(bateria.carga != null and "aléjate" in _objetivo(_nivel), "la carga queda puesta")
	await _esperar(0.6)
	await _captura("36_carga")
	jugador.salud.maxima = 100
	jugador.salud.actual = 100
	Input.action_press("avanzar")
	await _hasta(func() -> bool:
		_encarar_camino(jugador, Vector3(5, 0, -39.5))
		return jugador.global_position.z > -40.5 or bateria.carga == null, 8.0)
	Input.action_release("avanzar")
	_apuntar(bateria.canon.global_position + Vector3.UP)
	await _hasta(func() -> bool: return bateria.carga == null, 8.0)
	await _captura("37_explosion")
	_comprobar(jugador.salud.actual > 60, "da tiempo a alejarse (%d)" % jugador.salud.actual)
	_comprobar(not _nivel.objetivo_cumplido and bateria.canon.destrozado and _nivel.granja.abierta and "cañón inutilizado" in _nivel.ofensiva.subtitulo,
		"la explosión lo destroza y abre el camino a la granja")
	_nivel.terminar()
	var hud := _nivel.get_node("Interfaz/HUD")
	var autores := ["remidoes3d", "Janovich", "DU1701", "thomas", "LukasBobor"]
	_comprobar(hud.muestra_creditos() and range(autores.size()).all(func(i: int) -> bool: return autores[i] in hud.CREDITOS[i * 2]),
		"al terminar se cita a los autores de los modelos")
	await _esperar(4.0)
	await _captura("30_creditos")

	# Quedarse al lado es morir, y entonces no se cumple.
	await _cargar()
	_quitar_soldados()
	_nivel.ametralladora.set_physics_process(false)
	_colocar(_nivel.jugador, Vector3(4.8, 0, -51.4))
	Input.action_press("usar")
	await _esperar(_nivel.bateria.segundos_colocar + 0.2)
	Input.action_release("usar")
	await _hasta(func() -> bool: return _nivel.bateria.canon.destrozado, 10.0)
	_comprobar(not _nivel.jugador.salud.esta_vivo() and not _nivel.granja.abierta and not PuntoControl.hay_guardado(), "quien se queda al lado muere y no abre el camino")


## Las piezas de edificio modeladas en Blender.
func _probar_piezas() -> void:
	await _cargar()
	_quitar_soldados()
	_nivel.ametralladora.set_physics_process(false)
	var jugador := _nivel.jugador
	var piezas := {}
	var sitios := {"pared_puerta": Vector3(0, 0, -1), "pared_ventana": Vector3(4, 0, -1), "pared_lisa": Vector3(-4, 0, -1),
		"tejado": Vector3(0, 0, -1), "esquina": Vector3(-8, 0, -1), "vigas": Vector3(9, 0, -1)}
	for nombre: String in sitios:
		var pieza := PiezaModelada.new()
		pieza.pieza = nombre
		_nivel.escenario.add_child(pieza)
		pieza.global_position = sitios[nombre]
		piezas[nombre] = pieza
	_comprobar(piezas.values().all(func(p: PiezaModelada) -> bool: return not p._cajas.is_empty() and p.find_children("*", "MultiMeshInstance3D", true, false).size() > 0),
		"las seis tienen malla y colisión")
	_nivel._calcular_navegacion()
	await _esperar(0.5)
	var cruza := func(x: float, y: float) -> bool: return Vision.libre(jugador, Vector3(x, y, 1), Vector3(x, y, -3))
	_comprobar(cruza.call(4.0, 1.5) and not cruza.call(4.0, 0.5) and not cruza.call(2.5, 1.5), "se dispara por la ventana, pero no a través de la pared")
	_comprobar(cruza.call(0.0, 1.0) and not cruza.call(-3.0, 1.5) and not cruza.call(-7.5, 1.5), "las demás paredes paran las balas")
	_comprobar(cruza.call(9.0, 1.4) and not cruza.call(9.0, 0.7), "las vigas solo tapan agachado")
	var camino := NavigationServer3D.map_get_path(jugador.get_world_3d().navigation_map, Vector3(0, 0, 1.5), Vector3(0, 0, -3.5), true)
	var largo := 0.0
	for i in range(1, camino.size()):
		largo += camino[i].distance_to(camino[i - 1])
	_comprobar(camino.size() > 1 and camino[-1].distance_to(Vector3(0, 0, -3.5)) < 1.0 and largo < 6.0, "los soldados pueden cruzar la puerta (%.1f m)" % largo)
	_colocar(jugador, Vector3(0, 0, 1.5))
	jugador.rotation = Vector3.ZERO
	await _esperar(0.2)
	Input.action_press("avanzar")
	await _esperar(1.4)
	Input.action_release("avanzar")
	_comprobar(jugador.global_position.z < -2.5, "y el jugador también")
	jugador.rotation = Vector3(0.0, PI, 0.0)
	await _captura("38_piezas")


## Del cañón a encontrar a los supervivientes.
func _probar_granja() -> void:
	await _cargar()
	var jugador := _nivel.jugador
	var granja := _nivel.granja
	var defensores := granja.defensores.duplicate()
	_comprobar(defensores.size() == 6 and defensores.all(func(s: Node3D) -> bool: return not s.visible and not s.is_in_group("enemigos")),
		"hasta volar el cañón, la granja no cuenta")
	_quitar_soldados()
	_nivel.ametralladora.salud.recibir_dano(100)
	_nivel.get_node("Companero").queue_free()
	_colocar(jugador, Vector3(0, 0, -59))
	jugador.rotation = Vector3.ZERO
	Input.action_press("avanzar")
	await _esperar(1.5)
	Input.action_release("avanzar")
	_comprobar(jugador.global_position.z > -61.5, "la alambrada corta el paso")
	_colocar(jugador, Vector3(-1.5, 0, -42))
	jugador.fusil.reserva = 5
	_nivel.bateria._volar()
	await _esperar(1.0)
	_comprobar(granja.abierta and _nivel.enemigos_en_pie() == 6 and "cruza la alambrada" in _objetivo(_nivel), "al volarlo, se abre y aparecen sus defensores")
	_comprobar(PuntoControl.orden_guardado() == 3, "y se guarda la partida")

	jugador.salud.recibir_dano(100)
	await _pulsar_reiniciar(false)
	jugador = _nivel.jugador
	granja = _nivel.granja
	defensores = granja.defensores.duplicate()
	_nivel.get_node("Companero").queue_free()
	_comprobar(granja.abierta and _nivel.bateria.canon.destrozado and _nivel.enemigos_en_pie() == 6, "se reintenta desde el cañón volado")
	await _esperar(6.0)
	_comprobar(jugador.salud.actual == 100 and jugador.fusil.reserva == 30, "se aparece a cubierto")

	var caja: Municion = _nivel.get_node("Escenario/Granja/CartuchosBateria/Municion")
	_colocar(jugador, caja.global_position + Vector3(0, 0, 1.2))
	Input.action_press("usar")
	await _esperar(caja.segundos * 0.5)
	_comprobar("munición" in str(_nivel.get_node("Interfaz/HUD").accion_cercana()), "se ofrece coger munición")
	await _esperar(caja.segundos)
	Input.action_release("usar")
	_comprobar(jugador.fusil.reserva == 60 and jugador.granadas == 4 and caja.vacia and not jugador.fusil.ocupado, "la caja rellena una vez")

	var mapa := jugador.get_world_3d().navigation_map
	for tramo: Array in [[Vector3(0, 0, -55), Vector3(-2, 0, -76), "por el paso y el portón", 24.0], [Vector3(8, 0, -72), Vector3(2.5, 0, -82.5), "por el granero", 17.0],
			[Vector3(-2, 0, -78), Vector3(-6, 0, -78), "a la casa", 5.0], [Vector3(-2, 0, -86), Vector3(0, 0, -95), "al campo de atrás", 11.0]]:
		var ruta := NavigationServer3D.map_get_path(mapa, tramo[0], tramo[1], true)
		var largo := 0.0
		for i in range(1, ruta.size()):
			largo += ruta[i].distance_to(ruta[i - 1])
		_comprobar(ruta.size() > 1 and ruta[-1].distance_to(tramo[1]) < 1.0 and largo < tramo[3], "se llega %s (%.1f m)" % [tramo[2], largo])

	jugador.salud.maxima = 100000
	jugador.salud.actual = 100000
	_colocar(jugador, Vector3(0, 0, -58.5))
	jugador.rotation = Vector3.ZERO
	await _esperar(6.0)
	await _captura("39_granja")
	# Antes de que Flanqueo mande a un centinela hacia el jugador quieto, que da la alarma a todos.
	_comprobar(defensores.slice(2).all(func(s: SoldadoEnemigo) -> bool: return s.en_espera), "los de dentro aún no saben nada")
	# Aciertan por probabilidad: puede tardar.
	var hiere := await _hasta(func() -> bool: return jugador.salud.actual < 100000, 40.0)
	_comprobar(hiere, "la avanzada defiende el camino")
	var antes := jugador.salud.actual
	_colocar(jugador, Vector3(-2, 0, -73))
	await _esperar(14.0)
	await _captura("40_porton")
	_comprobar(defensores.all(func(s: SoldadoEnemigo) -> bool: return not s.en_espera) and jugador.salud.actual < antes, "desde el patio disparan a quien entra por el portón")
	for defensor: SoldadoEnemigo in defensores:
		print("   ", defensor.name, " ", defensor.global_position.snappedf(0.1), " ", Soldado.Estado.keys()[defensor.estado])
	antes = jugador.salud.actual
	_colocar(jugador, Vector3(8, 0, -75.5))
	hiere = await _hasta(func() -> bool: return jugador.salud.actual < antes, 40.0)
	await _captura("41_granero")
	_comprobar(hiere, "y en el granero también")

	_colocar(jugador, Vector3(-1.5, 0, -78))
	jugador.rotation = Vector3(0, PI / 2, 0)
	Input.action_press("avanzar")
	await _esperar(1.0)
	_comprobar(jugador.global_position.x > -4.1, "la casa sigue cerrada")
	for defensor: Variant in defensores:
		if is_instance_valid(defensor):
			defensor.salud.recibir_dano(100)
	await _esperar(0.1)
	Input.action_release("avanzar")
	_comprobar(granja.casa_abierta and "entra en la casa" in _objetivo(_nivel) and not _nivel.objetivo_cumplido, "al caer todos, llaman desde la casa")
	await _esperar(1.7)
	await _captura("42_casa")
	Input.action_press("avanzar")
	var dentro := await _hasta(func() -> bool: return granja.supervivientes_encontrados, 4.0)
	Input.action_release("avanzar")
	await _captura("43_supervivientes")
	_comprobar(dentro and jugador.global_position.x < -4.0 and "teléfono" in _objetivo(_nivel) and not _nivel.objetivo_cumplido, "los supervivientes piden que se use el teléfono")


func _probar_botiquines() -> void:
	await _cargar()
	_quitar_soldados()
	_nivel.get_node("Companero").queue_free()
	_nivel.ametralladora.set_physics_process(false)
	var jugador := _nivel.jugador
	await _esperar(0.3)
	# El de al lado de la munición, que ya está llena.
	var botiquin: Botiquin = _nivel.get_node("Escenario/Granja/BotiquinBateria")
	_colocar(jugador, botiquin.global_position + Vector3(0, 0, 1.2))
	await _esperar(0.1)
	_comprobar(_nivel.get_node("Interfaz/HUD").accion_cercana().is_empty(), "con la salud completa no se ofrece el botiquín")
	jugador.salud.recibir_dano(80)
	Input.action_press("usar")
	await _esperar(botiquin.segundos * 0.5)
	_comprobar("curarte" in str(_nivel.get_node("Interfaz/HUD").accion_cercana()), "herido, sí")
	await _esperar(botiquin.segundos)
	Input.action_release("usar")
	_comprobar(jugador.salud.actual == 20 + botiquin.salud and not botiquin.visible and not jugador.fusil.ocupado, "el botiquín cura una vez y desaparece (salud %d)" % jugador.salud.actual)
	for otro: Botiquin in get_nodes_in_group(ObjetoUsable.GRUPO).filter(func(o: Node) -> bool: return o is Botiquin and o.visible):
		_colocar(jugador, otro.global_position + (Vector3(0, 0, 1.4) if otro.global_position.z > -80.0 else Vector3(0, 0, 1.6)))
		jugador.rotation = Vector3.ZERO
		jugador.camara.rotation.x = -0.6
		await _esperar(0.3)
		_comprobar(otro.puede_usarse() and Vision.libre(jugador, jugador.camara.global_position, otro.global_position + Vector3.UP * 0.25), "se ve y se alcanza %s" % otro.get_path())
		await _captura("51_%s_%d" % [otro.name, -otro.global_position.z])
	jugador.camara.rotation.x = 0.0


func _probar_hotchkiss() -> void:
	await _cargar()
	_quitar_soldados()
	_nivel.get_node("Companero").queue_free()
	_nivel.ametralladora.set_physics_process(false)
	var jugador := _nivel.jugador
	var arma := _nivel.defensa.hotchkiss
	var hud := _nivel.get_node("Interfaz/HUD")
	_colocar(jugador, Vector3(-4.9, 0, -85.8))
	jugador.rotation = Vector3.ZERO
	jugador.camara.rotation.x = -0.35
	await _esperar(0.3)
	_comprobar(not arma.puede_usarse(), "antes de la llamada no se puede coger")
	_nivel.defensa.empezar()
	_comprobar("ametralladora" in str(hud.accion_cercana()), "durante la defensa se ofrece")
	await _captura("52_hotchkiss")
	Input.action_press("usar")
	await _esperar(arma.segundos + 0.8)
	_comprobar(arma.montada and jugador.montura == arma, "se coge manteniendo F, y no se deja sin soltarla")
	Input.action_release("usar")
	jugador.girar(0.0, 3.0)
	var antes := jugador.global_position
	Input.action_press("avanzar")
	await _esperar(0.4)
	Input.action_release("avanzar")
	_comprobar(jugador.global_position.distance_to(antes) < 0.05, "manejándola no se anda")
	await _captura("53_hotchkiss_manejada")
	Input.action_press("apuntar")
	await _esperar(0.5)
	await _captura("54_hotchkiss_mira")

	# Un blanco parado en el campo.
	var blanco: SoldadoEnemigo = _nivel.defensa.soldados(1)[1]
	blanco.process_mode = Node.PROCESS_MODE_INHERIT
	blanco.set_physics_process(false)
	blanco.show()
	blanco.global_position = Terreno.suelo(blanco, Vector3(2, 0, -108))
	await _esperar(0.1)
	var hacia := blanco.punto_apuntado() - jugador.camara.global_position
	jugador.girar(rad_to_deg(atan2(-hacia.x, -hacia.z)) - jugador.rotation_degrees.y, rad_to_deg(asin(hacia.normalized().y)) - jugador.camara.global_rotation_degrees.x)
	Input.action_press("disparar")
	await _esperar(1.0)
	await _captura("55_hotchkiss_fuego")
	_comprobar(arma.municion >= 15 and arma.municion <= 17, "dispara unas ocho balas por segundo (quedan %d)" % arma.municion)
	_comprobar(blanco.salud.actual < 100, "y hiere a lo lejos (%d de salud)" % blanco.salud.actual)
	jugador.girar(200.0, 90.0)
	_comprobar(await _hasta(func() -> bool: return arma.municion == 0, 4.0) and "peine" in hud.texto_municion(), "se acaba el peine")
	Input.action_release("disparar")
	_comprobar(absf(jugador.rotation_degrees.y) < Hotchkiss.GIRO + 0.5 and jugador.camara.rotation_degrees.x < Hotchkiss.SUBIR + 0.5, "el giro tiene topes")
	jugador.girar(-60.0, -14.0)
	await _esperar(arma.arma.segundos_recarga * 0.6)
	Input.action_release("apuntar")
	await _esperar(0.35)
	await _captura("56_hotchkiss_peine")
	await _esperar(arma.arma.segundos_recarga * 0.4)
	_comprobar(arma.municion == 24 and arma.reserva == arma.arma.reserva - 24, "y se cambia solo")
	Input.action_press("usar")
	await _esperar(0.8)
	Input.action_release("usar")
	_comprobar(not arma.montada and jugador.montura == null and not jugador.fusil.ocupado and jugador.global_position.z > -86.1 and absf(jugador.camara.position.y - 1.52) < 0.01,
		"otra pulsación la deja donde se cogió, y no se vuelve a coger sola")
	await _esperar(0.4)
	_comprobar(jugador.disparar(), "y el fusil vuelve a disparar")
	# El cerrojo ocupa las manos.
	await _esperar(1.3)
	Input.action_press("usar")
	await _esperar(arma.segundos + 0.2)
	Input.action_release("usar")
	_comprobar(arma.montada, "se puede volver a coger")
	jugador.salud.recibir_dano(1000)
	await _esperar(0.1)
	_comprobar(not arma.montada, "al caer se suelta")


## De la llamada de teléfono al relevo.
func _probar_contraataque() -> void:
	await _cargar()
	var jugador := _nivel.jugador
	var defensa := _nivel.defensa
	_comprobar(_soldados_de(defensa).size() == 10 and _soldados_de(defensa).all(func(s: Node3D) -> bool: return not s.visible and not s.is_in_group("enemigos")),
		"las oleadas no cuentan hasta que les toca")
	_nivel.bateria._volar()
	_quitar_soldados()
	_nivel.ametralladora.salud.recibir_dano(100)
	for defensor: SoldadoEnemigo in _nivel.granja.defensores.duplicate():
		defensor.salud.recibir_dano(100)
	_colocar(jugador, defensa.telefono.global_position + Vector3(1.2, 0, 0))
	jugador.rotation = Vector3(0, PI / 2, 0)
	Input.action_press("usar")
	await _esperar(0.3)
	_comprobar(_nivel.granja.supervivientes_encontrados and "teléfono" in str(_nivel.get_node("Interfaz/HUD").accion_cercana()), "se ofrece el teléfono")
	jugador.camara.rotation.x = -0.6
	await _captura("44_telefono")
	jugador.salud.recibir_dano(60)
	await _esperar(3.2)
	Input.action_release("usar")
	_comprobar(defensa.fase == Defensa.Fase.CALMA and PuntoControl.orden_guardado() == 4 and jugador.salud.actual == 100 and not jugador.fusil.ocupado,
		"al llamar se guarda la partida y empieza la defensa")

	jugador.salud.recibir_dano(100)
	await _pulsar_reiniciar(false)
	jugador = _nivel.jugador
	defensa = _nivel.defensa
	_nivel.get_node("Companero").queue_free()
	await _esperar(0.5)
	_comprobar(defensa.fase == Defensa.Fase.CALMA and _nivel.enemigos_en_pie() == 0 and "prepárate" in _objetivo(_nivel) and jugador.global_position.x < -4.0,
		"se reintenta desde la casa, antes de la primera oleada")
	await _captura("45_casa_defensa")
	jugador.salud.maxima = 100000
	jugador.salud.actual = 100000

	# Nadie sale de la nada delante del jugador.
	_colocar(jugador, Vector3(0, 0, -104))
	await _esperar(defensa.segundos_preparacion)
	_comprobar(defensa.lanzadas == 0 and "vuelve a la granja" in _objetivo(_nivel), "no aparecen mientras el jugador está en el campo")

	_colocar(jugador, Vector3(8, 0, -84.6))
	jugador.rotation = Vector3.ZERO
	jugador.camara.rotation.x = 0.0
	await _esperar(0.3)
	_comprobar(defensa.lanzadas == 1 and defensa.en_pie() == 3 and _nivel.enemigos_en_pie() == 3, "sale la primera oleada")
	await _captura("46_oleada")
	var primera := defensa.soldados(0)
	var avanza := await _hasta(func() -> bool: return primera.all(func(s: Node3D) -> bool: return s.global_position.z > -108.0), 20.0)
	_comprobar(avanza, "avanzan por el campo")
	await _captura("47_avance")
	var hiere := await _hasta(func() -> bool: return jugador.salud.actual < 100000, 60.0)
	_comprobar(hiere, "disparan a quien está en la ventana")
	# Escondido en un rincón, tienen que ir a buscarlo.
	_colocar(jugador, Vector3(5, 0, -75))
	var llega := await _hasta(func() -> bool: return primera.any(func(s: Node3D) -> bool: return s.global_position.z > -88.0 and s.ve_a(jugador)), 90.0)
	for s: SoldadoEnemigo in primera:
		print("   ", s.name, " ", s.global_position.snappedf(0.1), " ", Soldado.Estado.keys()[s.estado], " asalta ", s.asalta())
	_comprobar(llega, "a quien se esconde van a buscarlo")
	await _captura("48_asalto")

	jugador.salud.actual = 50
	jugador.salud.maxima = 100
	for s: SoldadoEnemigo in primera:
		s.salud.recibir_dano(100)
	await _esperar(0.1)
	_comprobar(defensa.fase == Defensa.Fase.CALMA and jugador.salud.actual == 85 and "siguiente oleada" in _objetivo(_nivel), "tras la oleada hay una pausa y curan al jugador")
	jugador.salud.maxima = 100000
	jugador.salud.actual = 100000
	await _esperar(defensa.segundos_entre_oleadas + 0.3)
	_comprobar(defensa.lanzadas == 2 and defensa.en_pie() == 3, "sale la segunda")
	for i in 2:
		defensa.soldados(1)[i].salud.recibir_dano(100)
	var tercera := await _hasta(func() -> bool: return defensa.lanzadas == 3, defensa.segundos_maximos_oleada + 1.0)
	_comprobar(tercera and defensa.en_pie() == 5, "si queda uno rezagado, la tercera no espera")
	for s: SoldadoEnemigo in _soldados_de(defensa):
		s.salud.recibir_dano(100)
	await _esperar(0.2)
	_comprobar(defensa.fase == Defensa.Fase.RELEVO and defensa.relevo.visible and "relevo" in _objetivo(_nivel) and not _nivel.objetivo_cumplido, "al caer la última llega el relevo")
	_colocar(jugador, Vector3(-1.6, 0, -79.6))
	jugador.rotation = Vector3.ZERO
	jugador.rotation.y = PI
	await _esperar(8.0)
	await _captura("49_relevo")
	var fin := await _hasta(func() -> bool: return _nivel.objetivo_cumplido, 14.0)
	var parados := await _hasta(func() -> bool: return defensa.relevo.get_children().all(func(s: Figurante) -> bool: return not s.en_marcha()), 10.0)
	await _esperar(0.7)
	await _captura("50_final")
	_comprobar(fin and "nuestra" in _objetivo(_nivel), "al reunirse con el oficial se cumple la misión")
	_comprobar(parados, "todo el relevo llega a su sitio")


func _soldados_de(defensa: Defensa) -> Array:
	var todos := []
	for i in defensa.oleadas.size():
		todos.append_array(defensa.soldados(i))
	return todos


func _pulsar_reiniciar(con_mayus: bool) -> void:
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_ENTER
	tecla.physical_keycode = KEY_ENTER
	tecla.shift_pressed = con_mayus
	tecla.pressed = true
	Input.parse_input_event(tecla)
	await scene_changed
	tecla = tecla.duplicate()
	tecla.pressed = false
	Input.parse_input_event(tecla)
	_nivel = current_scene as Nivel
	await _esperar(0.2)


func _objetivo(nivel: Nivel) -> String:
	return nivel.get_node("Interfaz/HUD").texto_objetivo()


func _probar_terreno() -> void:
	await _cargar()
	# Como tras volar el cañón, para alcanzar también las de la granja.
	_nivel.granja.paso.enabled = true
	_quitar_soldados()
	_nivel.get_node("Companero").queue_free()
	await _esperar(0.5)
	var jugador := _nivel.jugador
	var nido := _nivel.ametralladora
	var mapa := jugador.get_world_3d().navigation_map
	var salida := jugador.global_position
	var aislados := PackedStringArray()
	for punto: PuntoCobertura in get_nodes_in_group(PuntoCobertura.GRUPO):
		var camino := NavigationServer3D.map_get_path(mapa, salida, punto.global_position, true)
		var fin := camino[-1] if not camino.is_empty() else salida
		if Vector2(fin.x - punto.global_position.x, fin.z - punto.global_position.z).length() > 0.35:
			aislados.append("%s/%s" % [punto.get_parent().name, punto.global_position.snappedf(0.1)])
	_comprobar(aislados.is_empty(), "se puede llegar a todas las coberturas %s" % ", ".join(aislados))

	_colocar(jugador, _nivel.get_node("Escenario/Terreno/CraterDerecho").global_position)
	await _esperar(0.3)
	_comprobar(nido.ve_a(jugador), "de pie en un cráter, la ametralladora te ve")
	await _captura("16_crater_de_pie")
	await _pulsar_agacharse()
	_comprobar(jugador.postura == Jugador.Postura.AGACHADO, "Ctrl agacha sin mantenerlo pulsado")
	_comprobar(not nido.ve_a(jugador), "agachado en un cráter, no")
	await _captura("17_crater_agachado")
	await _pulsar_agacharse()
	_comprobar(jugador.camara.position.y < 0.4, "otra pulsación tumba")
	await _captura("17b_crater_tumbado")
	# Un techo a 1,3 m deja agacharse, no ponerse de pie.
	var techo := StaticBody3D.new()
	var losa := CollisionShape3D.new()
	losa.shape = BoxShape3D.new()
	losa.shape.size = Vector3(2.0, 0.1, 2.0)
	techo.add_child(losa)
	_nivel.add_child(techo)
	techo.global_position = jugador.global_position + Vector3.UP * 1.35
	await _esperar(0.1)
	await _pulsar_agacharse()
	_comprobar(jugador.postura == Jugador.Postura.AGACHADO, "bajo un techo bajo se queda agachado")
	await _pulsar_agacharse()
	techo.global_position.y -= 0.35
	await _esperar(0.1)
	await _pulsar_agacharse()
	_comprobar(jugador.postura == Jugador.Postura.TUMBADO, "y si tampoco cabe agachado, sigue tumbado")
	techo.free()
	await _esperar(0.1)
	await _pulsar_agacharse()
	_comprobar(jugador.postura == Jugador.Postura.DE_PIE and jugador.camara.position.y > 1.5, "la tercera pulsación levanta")
	# Fuera del cráter, tumbado en llano.
	var en_crater := jugador.global_position
	_colocar(jugador, Vector3(5, 0, -14))
	await _pulsar_agacharse()
	await _pulsar_agacharse()
	await _captura("17c_llano_tumbado")
	var tumbado_en := jugador.global_position
	Input.action_press("avanzar")
	await _esperar(1.0)
	Input.action_release("avanzar")
	var arrastrado := Vector2(jugador.global_position.x - tumbado_en.x, jugador.global_position.z - tumbado_en.z).length()
	_comprobar(arrastrado > 0.5 and arrastrado < 1.2, "tumbado se arrastra despacio (%.2f m/s)" % arrastrado)
	Input.action_press("saltar")
	await _esperar(0.7)
	Input.action_release("saltar")
	_comprobar(jugador.postura == Jugador.Postura.DE_PIE and jugador.is_on_floor(), "Espacio levanta sin saltar")
	_colocar(jugador, en_crater)
	jugador.salud.curar(100)
	await _esperar(0.3)

	# Salir andando demuestra que las paredes no atrapan a nadie.
	jugador.rotation = Vector3.ZERO
	var antes := jugador.global_position
	Input.action_press("retroceder")
	await _esperar(1.8)
	Input.action_release("retroceder")
	_comprobar(jugador.global_position.z > antes.z + 4.5, "se puede salir del cráter andando")


## Gira al jugador hacia el siguiente punto del camino, para llevarlo andando hasta «destino».
func _encarar_camino(jugador: Jugador, destino: Vector3) -> void:
	var camino := NavigationServer3D.map_get_path(
		jugador.get_world_3d().navigation_map, jugador.global_position, destino, true)
	for punto in camino:
		if Vector2(punto.x - jugador.position.x, punto.z - jugador.position.z).length() > 0.5:
			jugador.rotation.y = atan2(jugador.position.x - punto.x, jugador.position.z - punto.z)
			return


## Pone a alguien sobre el terreno en ese punto del mapa.
func _colocar(quien: Node3D, sitio: Vector3) -> void:
	quien.global_position = Terreno.suelo(quien, sitio) + Vector3.UP * 0.03


## Quita a los soldados enemigos en las pruebas que tratan solo de la ametralladora.
func _quitar_soldados() -> void:
	for soldado in _nivel.get_node("Soldados").get_children():
		soldado.queue_free()


func _hasta(condicion: Callable, segundos_maximos: float) -> bool:
	for i in ceili(segundos_maximos * Engine.physics_ticks_per_second):
		if condicion.call():
			return true
		await physics_frame
	return false


## El ratón solo se puede capturar con ventana, así que esto no se comprueba en --headless.
## Una pulsación corta y el tiempo que tarda el cuerpo en cambiar de postura.
func _pulsar_agacharse() -> void:
	Input.action_press("agacharse")
	await _esperar(0.1)
	Input.action_release("agacharse")
	await _esperar(0.6)


func _probar_raton() -> void:
	await _cargar()
	_nivel.jugador.set_process_unhandled_input(true)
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
	_comprobar(_nivel.jugador.fusil.municion == 4, "el clic izquierdo dispara")


## Salvo que se pida, se salta el bombardeo inicial.
func _cargar(con_bombardeo := false) -> void:
	PuntoControl.olvidar()
	change_scene_to_file("res://escenas/nivel.tscn")
	await scene_changed
	_nivel = current_scene as Nivel
	# Con ventana, un clic de quien usa el equipo dispararía en plena prueba.
	_nivel.jugador.set_process_unhandled_input(false)
	if not con_bombardeo:
		_nivel.ofensiva.atacar()


## Al abrir el juego, el nivel se carga antes del primer fotograma y no con change_scene_to_file.
## Con esa diferencia, la navegación llegó a salir vacía sin que las pruebas lo notaran.
func _cargar_como_el_juego() -> void:
	_nivel = load("res://escenas/nivel.tscn").instantiate()
	root.add_child(_nivel)
	current_scene = _nivel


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
	# Evita que Godot importe las capturas como recursos del juego.
	FileAccess.open("res://capturas/.gdignore", FileAccess.WRITE)
	root.get_texture().get_image().save_png("res://capturas/%s.png" % nombre)
