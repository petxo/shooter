@tool
class_name Tocon
extends Obstaculo
## Árbol tronchado por la artillería. El ancho del tamaño es el grosor del tronco.

## Los modelos (modelado/arbol_*.blend) con su altura y su grosor.
const MODELOS := [
	[preload("res://modelos/arboles/arbol_tocon_madera_v.obj"), 1.6, 0.44],
	[preload("res://modelos/arboles/arbol_partido_madera_v.obj"), 2.8, 0.42],
	[preload("res://modelos/arboles/arbol_horca_madera_v.obj"), 3.9, 0.42],
	[preload("res://modelos/arboles/arbol_alto_madera_v.obj"), 4.2, 0.42],
]

## Metros que baja el barro que salpica desde el suelo, para que se vean las raíces.
const MENOS_BARRO := 0.35


func _construir(destino: Node3D, azar: RandomNumberGenerator) -> void:
	Tocon.levantar(destino, azar, Vector3.ZERO, tamano.y, tamano.x)


## Pone el modelo que menos hay que estirar para llegar a «alto»; entre los altos, uno al azar.
static func levantar(destino: Node3D, azar: RandomNumberGenerator, base: Vector3, alto: float, grosor: float) -> void:
	var cual := 0 if alto < 2.1 else (1 if alto < 3.1 else azar.randi_range(2, 3))
	var modelo: Array = MODELOS[cual]
	var giro := Vector3(azar.randf_range(-0.08, 0.08), azar.randf() * TAU, azar.randf_range(-0.08, 0.08))
	var escala := Vector3(grosor / modelo[2], alto / modelo[1], grosor / modelo[2])
	# La veta de la madera sigue el lado más largo de la copia: se le pide que sea el alto.
	escala.y = maxf(escala.y, escala.x * 1.001)
	var sitios: Array[Transform3D] = [Formas.colocar(base, giro, escala)]
	var lote := Formas.lote(modelo[0], sitios, PackedColorArray([Formas.variar(Color.WHITE, azar, 0.15)]), Formas.Relieve.MADERA, base.y - MENOS_BARRO)
	lote.material_override = Formas.MATERIAL_SUCIO
	destino.add_child(lote)
