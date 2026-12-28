@tool
class_name Tocon
extends Obstaculo
## Árbol tronchado por la artillería. El ancho del tamaño es el grosor del tronco.

const COLOR := Color(0.2, 0.16, 0.12)


func _construir(destino: Node3D, azar: RandomNumberGenerator) -> void:
	Tocon.levantar(destino, azar, Vector3.ZERO, tamano.y, tamano.x)


static func levantar(destino: Node3D, azar: RandomNumberGenerator, base: Vector3, alto: float, grosor: float) -> void:
	var piezas: Array[Transform3D] = []
	var colores := PackedColorArray()
	var inclinacion := Vector3(azar.randf_range(-0.12, 0.12), azar.randf() * TAU, azar.randf_range(-0.12, 0.12))
	var tronco := Transform3D(Basis.from_euler(inclinacion), base)
	# Tramos cada vez más finos, algo girados, y astillas en la punta.
	var tramos := 4
	for i in tramos:
		var ancho := grosor * lerpf(1.0, 0.55, float(i) / tramos)
		var centro := Vector3(0.0, alto * (i + 0.5) / tramos, 0.0)
		piezas.append(tronco * Formas.colocar(centro, Vector3(0.0, i * 0.5, 0.0), Vector3(ancho, alto / tramos * 1.05, ancho)))
		colores.append(Formas.variar(COLOR, azar, 0.15))
	for i in 5:
		var giro := Vector3(azar.randf_range(-0.25, 0.25), azar.randf() * TAU, azar.randf_range(-0.25, 0.25))
		var punta := Vector3(azar.randf_range(-0.15, 0.15) * grosor, alto + 0.08, azar.randf_range(-0.15, 0.15) * grosor)
		piezas.append(tronco * Formas.colocar(punta, giro, Vector3(grosor * 0.18, azar.randf_range(0.2, 0.55), grosor * 0.14)))
		colores.append(Formas.variar(Color(0.42, 0.33, 0.22), azar, 0.2))
	for i in azar.randi_range(1, 3):
		var giro := Vector3(0.0, azar.randf() * TAU, azar.randf_range(0.7, 1.1))
		var largo := azar.randf_range(0.4, 1.0)
		var rama := Transform3D(Basis.from_euler(giro), Vector3(0.0, alto * azar.randf_range(0.5, 0.9), 0.0))
		piezas.append(tronco * rama * Formas.colocar(Vector3(0.0, largo * 0.5, 0.0), Vector3.ZERO, Vector3(grosor * 0.25, largo, grosor * 0.25)))
		colores.append(Formas.variar(COLOR, azar, 0.15))
	destino.add_child(Formas.lote(Formas.bloque(), piezas, colores, Formas.Relieve.MADERA, base.y))
