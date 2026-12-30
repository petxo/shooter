@tool
class_name Decorado
extends Node3D
## Relleno sin colisión: piedras, tablones y tocones lejanos. Debe ir después de Terreno en el árbol.

@export var semilla := 11
@export var piedras := 260
@export var tablones := 34
@export var tocones := 22
## Donde se reparte. Vacía, la zona_azar del terreno.
@export var zona := Rect2()


func _ready() -> void:
	var terreno := get_tree().get_first_node_in_group(Terreno.GRUPO) as Terreno
	if terreno == null:
		return
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var destino := Node3D.new()
	add_child(destino, false, Node.INTERNAL_MODE_FRONT)

	var sitios: Array[Transform3D] = []
	var colores := PackedColorArray()
	for i in piedras:
		var tamano := azar.randf_range(0.06, 0.24)
		var giro := Vector3(azar.randf(), azar.randf(), azar.randf()) * TAU
		sitios.append(Formas.colocar(_sitio(terreno, azar) + Vector3.UP * tamano * 0.15, giro, Vector3.ONE * tamano))
		colores.append(Formas.variar(Color(0.34, 0.31, 0.27), azar, 0.25))
	destino.add_child(Formas.lote(Formas.roca(), sitios, colores, Formas.Relieve.PIEDRA, 0.0, true))

	sitios = []
	colores = PackedColorArray()
	for i in tablones:
		var giro := Vector3(azar.randf_range(-0.04, 0.04), azar.randf() * TAU, azar.randf_range(-0.12, 0.12))
		var tamano := Vector3(0.17, 0.04, azar.randf_range(0.6, 1.8))
		sitios.append(Formas.tumbar(terreno, _sitio(terreno, azar) + Vector3.UP * 0.02, giro, tamano))
		colores.append(Formas.variar(Color(0.3, 0.24, 0.18), azar, 0.25))
	destino.add_child(Formas.lote(Formas.bloque(), sitios, colores, Formas.Relieve.MADERA, 0.0, true))

	# Los tocones no chocan, así que solo van donde no se puede llegar.
	for i in tocones:
		var sitio := _sitio(terreno, azar)
		if not terreno.zona_juego.grow(1.0).has_point(Vector2(sitio.x, sitio.z)):
			Tocon.levantar(destino, azar, sitio + Vector3.DOWN * 0.15, azar.randf_range(1.2, 4.5), azar.randf_range(0.25, 0.5))


func _sitio(terreno: Terreno, azar: RandomNumberGenerator) -> Vector3:
	var sitio := (zona if zona.has_area() else terreno.zona_azar).grow(-Terreno.BORDE)
	var x := azar.randf_range(sitio.position.x, sitio.end.x)
	var z := azar.randf_range(sitio.position.y, sitio.end.y)
	if terreno.cerca_de_trinchera(x, z, 1.5):
		return _sitio(terreno, azar)
	return Vector3(x, terreno.altura(x, z), z)
