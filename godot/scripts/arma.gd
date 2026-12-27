class_name Arma
extends Resource
## Ficha de datos de un arma. Para añadir otra se crea un .tres nuevo en datos/, sin tocar código.

@export var nombre := "Arma"
@export var dano := 50
@export var segundos_entre_disparos := 1.2
## En metros.
@export var alcance := 50.0
## En grados.
@export var retroceso_vertical := 1.8
@export var retroceso_lateral := 0.4
