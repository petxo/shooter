class_name Arma
extends Resource
## Ficha de datos de un arma. Para añadir otra se crea un .tres nuevo en datos/, sin tocar código.

@export var nombre := "Arma"
@export var dano := 50
## Multiplica el daño de los impactos en la cabeza.
@export var multiplicador_cabeza := 2.0
@export var segundos_entre_disparos := 1.2
## En metros.
@export var alcance := 50.0

@export_group("Manejo del jugador")
## En grados.
@export var retroceso_vertical := 1.8
@export var retroceso_lateral := 0.4
## Desvío máximo de la bala, en grados, sin apuntar y apuntando.
@export var dispersion_cadera := 2.0
@export var dispersion_apuntado := 0.05
@export var segundos_apuntar := 0.22
## Campo de visión vertical al apuntar, en grados. Cuanto menor, más aumento.
@export var campo_vision_apuntado := 38.0
## Fracción de la velocidad normal al andar apuntando.
@export var velocidad_apuntando := 0.5

@export_group("Munición")
@export var capacidad := 5
@export var reserva := 40
@export var segundos_recarga := 2.6
