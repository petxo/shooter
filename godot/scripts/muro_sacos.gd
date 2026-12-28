@tool
class_name MuroSacos
extends Obstaculo
## Muro de sacos terreros apilados a matajunta.

const SACO := Vector3(0.52, 0.19, 0.32)
const COLOR := Color(0.55, 0.47, 0.34)


func _construir(destino: Node3D, azar: RandomNumberGenerator) -> void:
	var posiciones: Array[Transform3D] = []
	var colores := PackedColorArray()
	var filas := roundi(tamano.y / 0.16)
	var hileras := maxi(1, roundi(tamano.z / 0.28))
	var paso_y := tamano.y / filas
	for f in filas:
		var cantidad := roundi(tamano.x / 0.48) + (f % 2)
		var ancho := tamano.x / cantidad
		for h in hileras:
			for i in cantidad:
				var posicion := Vector3(
					(i + 0.5) * ancho - tamano.x * 0.5,
					(f + 0.5) * paso_y,
					(h + 0.5) * tamano.z / hileras - tamano.z * 0.5)
				posicion += Vector3(azar.randf_range(-0.03, 0.03), 0.0, azar.randf_range(-0.03, 0.03))
				var giro := Vector3(azar.randf_range(-0.05, 0.05), azar.randf_range(-0.1, 0.1), azar.randf_range(-0.05, 0.05))
				posiciones.append(Formas.colocar(posicion, giro, Vector3(ancho * 1.08, SACO.y, SACO.z)))
				colores.append(Formas.variar(COLOR, azar))
	destino.add_child(Formas.lote(Formas.saco(), posiciones, colores, Formas.Relieve.TELA))
