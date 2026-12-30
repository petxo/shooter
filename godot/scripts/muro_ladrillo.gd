@tool
class_name MuroLadrillo
extends Obstaculo
## Resto de pared derruida, con el borde superior roto y escombros al pie.

const LADRILLO := Vector3(0.34, 0.15, 0.0)
const COLOR := Color(0.47, 0.31, 0.24)
const COLOR_REVOCO := Color(0.6, 0.56, 0.48)

## Hiladas sueltas por encima de la caja de colisión. Son solo adorno: las balas las atraviesan, así
## que donde haya que disparar por encima conviene dejar pocas.
@export_range(0, 6) var salientes := 3:
	set(valor):
		salientes = valor
		_rehacer()


func _construir(destino: Node3D, azar: RandomNumberGenerator) -> void:
	var posiciones: Array[Transform3D] = []
	var colores := PackedColorArray()
	var filas := ceili(tamano.y / LADRILLO.y)
	var columnas := roundi(tamano.x / LADRILLO.x)
	var ancho := tamano.x / columnas
	for i in columnas + 1:
		var extra := azar.randi_range(0, salientes)
		for f in filas + extra:
			var x := (i + (0.0 if f % 2 == 0 else 0.5)) * ancho - tamano.x * 0.5
			var medio := ancho
			if x > tamano.x * 0.5 - 0.01:
				continue
			if f % 2 == 0 and i == 0:
				medio = ancho * 0.5
				x += ancho * 0.25
			var posicion := Vector3(x, (f + 0.5) * LADRILLO.y, azar.randf_range(-0.012, 0.012))
			posiciones.append(Formas.colocar(posicion, Vector3.ZERO, Vector3(medio * 0.97, LADRILLO.y * 0.94, tamano.z)))
			colores.append(Formas.variar(COLOR_REVOCO if azar.randf() < 0.18 else COLOR, azar, 0.2))
	destino.add_child(Formas.lote(Formas.bloque(), posiciones, colores, Formas.Relieve.PIEDRA))

	var escombros: Array[Transform3D] = []
	var tonos := PackedColorArray()
	for i in int(tamano.x * 14.0):
		var lado := 1.0 if azar.randf() < 0.5 else -1.0
		var posicion := Vector3(
			azar.randf_range(-0.6, 0.6) * tamano.x, 0.14 + azar.randf() * 0.06,
			lado * (tamano.z * 0.5 + absf(azar.randfn(0.0, 0.3))))
		var giro := Vector3(azar.randf(), azar.randf(), azar.randf()) * TAU
		escombros.append(Formas.colocar(posicion, giro, Vector3(0.24, 0.12, 0.14) * azar.randf_range(0.5, 1.2)))
		tonos.append(Formas.variar(COLOR, azar, 0.3))
	destino.add_child(Formas.lote(Formas.bloque(), escombros, tonos, Formas.Relieve.PIEDRA))
