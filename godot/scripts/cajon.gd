@tool
class_name Cajon
extends Obstaculo
## Caja de tablas: munición, víveres o, alargada, el banco de tiro de una trinchera.

const COLOR := Color(0.4, 0.31, 0.21)
const TABLA := 0.17
const FONDO_ESCALON := 0.32
## Del centro del banco al sitio donde se espera a cubierto.
const DISTANCIA_FONDO := 1.25

## Añade un escalón hacia +Z y una rampa invisible para subir andando, sin saltar.
@export var escalon := false:
	set(valor):
		escalon = valor
		_rehacer()


func _rehacer() -> void:
	super()
	var anterior := get_node_or_null("Rampa")
	if anterior != null:
		anterior.free()
	if not escalon or not is_inside_tree():
		return
	var x := tamano.x * 0.5
	var z := tamano.z * 0.5
	var forma := ConvexPolygonShape3D.new()
	forma.points = PackedVector3Array([
		Vector3(-x, tamano.y, z), Vector3(x, tamano.y, z), Vector3(-x, 0, z), Vector3(x, 0, z),
		Vector3(-x, 0, z + tamano.y * 1.25), Vector3(x, 0, z + tamano.y * 1.25)])
	var rampa := CollisionShape3D.new()
	rampa.name = "Rampa"
	rampa.shape = forma
	add_child(rampa)


## El banco de tiro se usa desde el fondo de la trinchera: se sube a disparar y se baja a cubrirse.
func _crear_coberturas() -> void:
	if not escalon:
		super()
		return
	var punto := PuntoCobertura.new()
	punto.asomarse = global_basis * Vector3(0.0, tamano.y + altura_base, -DISTANCIA_FONDO + 0.12)
	add_child(punto)
	punto.global_position = Terreno.suelo(self, global_transform * Vector3(0.0, 0.0, DISTANCIA_FONDO))


## Con escalón, los soldados también suben por la rampa.
func caras_navegacion() -> PackedVector3Array:
	var caras := super()
	var rampa := get_node_or_null("Rampa") as CollisionShape3D
	if rampa != null:
		var p: PackedVector3Array = rampa.shape.points
		caras.append_array(global_transform * PackedVector3Array([p[0], p[1], p[4], p[1], p[5], p[4]]))
	return caras


func _construir(destino: Node3D, azar: RandomNumberGenerator) -> void:
	var piezas: Array[Transform3D] = []
	var colores := PackedColorArray()
	var filas := maxi(1, roundi(tamano.y / TABLA))
	var alto := tamano.y / filas
	for f in filas:
		piezas.append(Formas.colocar(Vector3(0.0, (f + 0.5) * alto, 0.0), Vector3.ZERO,
			Vector3(tamano.x - 0.03, alto * 0.93, tamano.z - 0.03)))
		colores.append(Formas.variar(COLOR, azar, 0.18))
	var hondas := maxi(1, roundi(tamano.z / TABLA))
	for i in hondas:
		var z := (i + 0.5) * tamano.z / hondas - tamano.z * 0.5
		piezas.append(Formas.colocar(Vector3(0.0, tamano.y - 0.01, z), Vector3.ZERO, Vector3(tamano.x, 0.03, tamano.z / hondas * 0.93)))
		colores.append(Formas.variar(COLOR, azar, 0.18))
	for lado: float in [-1.0, 1.0]:
		for cara: float in [-1.0, 1.0]:
			piezas.append(Formas.colocar(Vector3(lado * (tamano.x * 0.5 - 0.08), tamano.y * 0.5, cara * tamano.z * 0.5), Vector3.ZERO, Vector3(0.08, tamano.y, 0.03)))
			colores.append(Formas.variar(COLOR.darkened(0.25), azar, 0.1))
	if escalon:
		var alto_escalon := (tamano.y - altura_base) * 0.5
		piezas.append(Formas.colocar(Vector3(0.0, alto_escalon * 0.5, (tamano.z + FONDO_ESCALON) * 0.5), Vector3.ZERO,
			Vector3(tamano.x - 0.1, alto_escalon, FONDO_ESCALON)))
		colores.append(Formas.variar(COLOR, azar, 0.18))
	destino.add_child(Formas.lote(Formas.bloque(), piezas, colores, Formas.Relieve.MADERA))
