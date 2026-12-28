class_name Manos
extends Node3D
## Manos del jugador sobre el fusil. La derecha empuña, acciona el cerrojo y mete el peine; la
## izquierda sujeta la caña y lanza las granadas. Solo es visual: fusil.gd le pasa la acción en curso.

const TELA := Color(0.34, 0.41, 0.52)
## Centro del pomo, respecto al cerrojo.
const POMO := Vector3(0.0535, -0.0135, 0.081)
const CODO_DERECHO := Vector3(0.27, -0.25, 0.6)
## Con el cerrojo y el peine, el brazo derecho se abre y se levanta.
const CODO_ABIERTO := Vector3(0.42, -0.2, 0.42)
const CODO_IZQUIERDO := Vector3(-0.3, -0.42, 0.02)
## Momento en que jugador.gd suelta la granada, en fracción de Fusil.SEGUNDOS_APARTADO.
const SUELTA := Jugador.SEGUNDOS_LANZAR / Fusil.SEGUNDOS_APARTADO

var _derecha := Mano.new(true, TELA)
var _izquierda := Mano.new(false, TELA)
var _granada := Node3D.new()
var _pinza := Mano.punto_pinza()


func _ready() -> void:
	add_child(_derecha)
	add_child(_izquierda)
	_izquierda.add_child(_granada)
	var modelo: Node3D = preload("res://escenas/granada.tscn").instantiate()
	for nombre: String in ["Cuerpo", "Espoleta"]:
		var pieza: MeshInstance3D = modelo.get_node(nombre).duplicate()
		pieza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_granada.add_child(pieza)
	modelo.free()
	_granada.transform = Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0.0, -0.062, -0.07))


## Distancia de los dedos de la mano derecha al pomo del cerrojo.
func separacion_pomo(cerrojo: Node3D) -> float:
	return (_derecha.transform * (_pinza * Vector3(-1.0, 1.0, 1.0))).distance_to(cerrojo.transform * POMO)


## «peine» es el punto que empuja la mano al recargar.
func animar(fusil: Fusil, progreso: float, cerrojo: Node3D, peine: Vector3) -> void:
	var empunadura := _derecha.sitio(Vector3(-0.14, -0.22, -0.95), Vector3(-1.0, -0.1, 0.0), Mano.PALMA, Vector3(0.0185, -0.088, 0.155))
	var pomo := _derecha.sitio(Vector3(-0.72, -0.08, -0.65), Vector3(-0.3, -0.9, 0.2), _pinza, cerrojo.transform * POMO)
	var con_peine := _derecha.sitio(Vector3(-0.7, -0.15, -0.7), Vector3(-0.25, -0.95, 0.1), _pinza, peine + Vector3(0.004, 0.032, 0.02))
	var cana := _izquierda.sitio(Vector3(0.78, 0.08, -0.6), Vector3(0.0, 1.0, 0.0), Mano.PALMA, Vector3(-0.002, -0.0725, -0.34))

	var pasos := [[0.0, empunadura, Mano.Postura.EMPUNAR]]
	var pasos_izquierda := [[0.0, cana, Mano.Postura.ABARCAR]]
	_granada.visible = false
	match fusil.estado:
		Fusil.Estado.CERROJO:
			pasos = [[0.04, empunadura, Mano.Postura.EMPUNAR], [0.2, pomo, Mano.Postura.PINZA], [0.82, pomo, Mano.Postura.PINZA], [0.98, empunadura, Mano.Postura.EMPUNAR]]
		Fusil.Estado.RECARGA:
			pasos = [[0.0, empunadura, Mano.Postura.EMPUNAR], [0.12, pomo, Mano.Postura.PINZA], [0.28, pomo, Mano.Postura.PINZA],
				[0.33, con_peine, Mano.Postura.PINZA], [0.63, con_peine, Mano.Postura.PINZA],
				[0.7, pomo, Mano.Postura.PINZA], [0.87, pomo, Mano.Postura.PINZA], [0.98, empunadura, Mano.Postura.EMPUNAR]]
		Fusil.Estado.APARTADO:
			# El brazo se mueve respecto a la cámara, no con el fusil.
			var camara := fusil.transform.affine_inverse()
			var centro := _granada.position
			var abajo := camara * _izquierda.sitio(Vector3(0.1, 0.9, -0.3), Vector3(0.2, 0.0, -1.0), centro, Vector3(-0.32, -0.36, -0.32))
			var atras := camara * _izquierda.sitio(Vector3(0.05, 0.95, 0.3), Vector3(0.2, 0.2, -1.0), centro, Vector3(-0.27, 0.07, -0.36))
			var suelta := camara * _izquierda.sitio(Vector3(0.1, 0.75, -0.65), Vector3(0.1, -0.6, -0.8), centro, Vector3(-0.2, 0.05, -0.47))
			var sigue := camara * _izquierda.sitio(Vector3(0.3, -0.45, -0.85), Vector3(0.1, -0.9, 0.4), centro, Vector3(-0.12, -0.24, -0.6))
			pasos_izquierda = [[0.0, cana, Mano.Postura.ABARCAR], [SUELTA * 0.35, abajo, Mano.Postura.ABARCAR], [SUELTA * 0.72, atras, Mano.Postura.ABARCAR],
				[SUELTA, suelta, Mano.Postura.ABARCAR], [SUELTA + 0.16, sigue, Mano.Postura.ABARCAR], [0.95, cana, Mano.Postura.ABARCAR]]
			_granada.visible = progreso > SUELTA * 0.3 and progreso < SUELTA
	# Con la mano en la empuñadura el codo va abajo; se abre a medida que se aleja de ella.
	_seguir(_derecha, pasos, progreso, CODO_DERECHO)
	var lejos := smoothstep(0.0, 0.08, _derecha.position.distance_to(empunadura.origin))
	_derecha.colocar(_derecha.transform, CODO_DERECHO.lerp(CODO_ABIERTO, lejos))
	var codo := CODO_IZQUIERDO
	if fusil.estado == Fusil.Estado.APARTADO:
		var fuera := smoothstep(0.0, SUELTA * 0.35, progreso) - smoothstep(SUELTA + 0.16, 0.95, progreso)
		codo = codo.lerp(fusil.transform.affine_inverse() * Vector3(-0.36, -0.4, -0.12), fuera)
	_seguir(_izquierda, pasos_izquierda, progreso, codo)


## Cada paso es [momento, sitio, postura].
func _seguir(mano: Mano, pasos: Array, progreso: float, codo: Vector3) -> void:
	var i := 0
	while i < pasos.size() - 1 and progreso >= pasos[i + 1][0]:
		i += 1
	var a: Array = pasos[i]
	var b: Array = pasos[mini(i + 1, pasos.size() - 1)]
	var avance := 0.0 if a == b else smoothstep(a[0], b[0], progreso)
	mano.poner_postura(a[2], b[2], avance)
	mano.colocar((a[1] as Transform3D).interpolate_with(b[1], avance), codo)
