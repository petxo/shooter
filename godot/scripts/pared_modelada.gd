@tool
class_name ParedModelada
extends Obstaculo
## Pared hecha en Blender (modelado/*.blend), con una ventana por la que se ve y se dispara. Las
## mallas las saca herramientas/blender/exportar.py: una por material, con el color en los vértices.

const CARPETA := "res://modelos/granja/"

@export var pieza := "pared_ventana"
## Hueco de la ventana, visto desde la cara +Z: esquina inferior izquierda y tamaño.
@export var ventana := Rect2(-0.5, 0.95, 1.0, 1.2)


func _rehacer() -> void:
	super()
	var entera := get_node_or_null("Colision")
	if entera == null or not ventana.has_area():
		return
	entera.free()
	var medio := tamano.x * 0.5
	for hueco: Rect2 in [
			Rect2(-medio, 0.0, ventana.position.x + medio, tamano.y),
			Rect2(ventana.end.x, 0.0, medio - ventana.end.x, tamano.y),
			Rect2(ventana.position.x, 0.0, ventana.size.x, ventana.position.y),
			Rect2(ventana.position.x, ventana.end.y, ventana.size.x, tamano.y - ventana.end.y)]:
		_agregar_caja(hueco)


func _agregar_caja(cara: Rect2) -> void:
	if not cara.has_area():
		return
	var nombre := "Colision%d_%d" % [roundi(cara.position.x * 100.0), roundi(cara.position.y * 100.0)]
	var anterior := get_node_or_null(nombre)
	if anterior != null:
		anterior.free()
	var forma := BoxShape3D.new()
	forma.size = Vector3(cara.size.x, cara.size.y, tamano.z)
	var colision := CollisionShape3D.new()
	colision.name = nombre
	colision.shape = forma
	colision.position = Vector3(cara.get_center().x, cara.get_center().y, 0.0)
	add_child(colision)


func _construir(destino: Node3D, _azar: RandomNumberGenerator) -> void:
	# La veta de la madera sigue el lado más largo: se estira una milésima el eje que toca.
	for parte: Array in [["piedra", Formas.Relieve.PIEDRA, Vector3.ONE],
			["madera_h", Formas.Relieve.MADERA, Vector3(1.001, 1.0, 1.0)], ["madera_v", Formas.Relieve.MADERA, Vector3(1.0, 1.001, 1.0)]]:
		var ruta := "%s%s_%s.obj" % [CARPETA, pieza, parte[0]]
		if not ResourceLoader.exists(ruta):
			continue
		var sitio: Array[Transform3D] = [Transform3D(Basis.from_scale(parte[2]), Vector3.ZERO)]
		var lote := Formas.lote(load(ruta), sitio, PackedColorArray([Color.WHITE]), parte[1])
		lote.material_override = Formas.MATERIAL_SUCIO
		destino.add_child(lote)
