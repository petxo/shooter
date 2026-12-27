@tool
class_name Figurante
extends StaticBody3D
## Soldado de ambiente: ocupa sitio, pero no combate ni forma parte de ningún bando.

@export_range(0.0, 1.0) var postura := 0.0
@export_range(0.0, 1.0) var apuntado := 0.0
## Altura sobre el suelo, para subirlo a un banco de tiro.
@export var altura_base := 0.0


func _enter_tree() -> void:
	add_to_group(Terreno.GRUPO_APOYADOS)


func _ready() -> void:
	var figura: Figura = $Figura
	figura.postura = postura
	figura.apuntado = apuntado
	figura.pisa_terreno = is_zero_approx(altura_base)
