@tool
class_name Movimientos
## Movimientos capturados de una biblioteca (animaciones/soldado.json, que genera
## herramientas/extraer_movimientos.py). No mueven un esqueleto: dan la postura de las articulaciones
## y figura_animada.gd coloca con ella las piezas del soldado.

class Postura:
	## Cadera, pies, rodillas, manos y codos (izquierda y derecha). El origen es el del soldado y el
	## frente, -Z; los pies, respecto al suelo; manos y codos, respecto a su hombro.
	var puntos := PackedVector3Array()
	## Tronco, cabeza y pies.
	var giros: Array[Quaternion] = []

	func mezclar(otra: Postura, peso: float) -> Postura:
		if peso <= 0.001:
			return self
		if peso >= 0.999:
			return otra
		var salida := Postura.new()
		salida.puntos.resize(puntos.size())
		for i in puntos.size():
			salida.puntos[i] = puntos[i].lerp(otra.puntos[i], peso)
		for i in giros.size():
			salida.giros.append(giros[i].slerp(otra.giros[i], peso))
		return salida


class Clip:
	var duracion := 0.0
	var bucle := false
	## Metros que avanza en un ciclo sin que resbalen los pies.
	var avance := 0.0
	var cuadros: Array[Postura] = []

	## «fase» va de 0 a 1.
	func postura(fase: float) -> Postura:
		fase = fposmod(fase, 1.0) if bucle else clampf(fase, 0.0, 1.0)
		var sitio := fase * (cuadros.size() - 1)
		var i := mini(int(sitio), cuadros.size() - 2)
		return cuadros[i].mezclar(cuadros[i + 1], sitio - i)


enum { CADERA, PIE_I, PIE_D, RODILLA_I, RODILLA_D, MANO_I, MANO_D, CODO_I, CODO_D }
enum { TRONCO, CABEZA, GIRO_PIE_I, GIRO_PIE_D }

const DATOS := preload("res://animaciones/soldado.json")

static var _clips := {}


static func clip(nombre: String) -> Clip:
	if not _clips.has(nombre):
		var ficha: Dictionary = DATOS.data[nombre]
		var nuevo := Clip.new()
		nuevo.duracion = ficha.duracion
		nuevo.bucle = ficha.bucle
		nuevo.avance = ficha.avance
		for c: Array in ficha.cuadros:
			var p := Postura.new()
			for i in 9:
				p.puntos.append(Vector3(c[i * 3], c[i * 3 + 1], c[i * 3 + 2]))
			for i in 4:
				p.giros.append(Quaternion(c[27 + i * 4], c[28 + i * 4], c[29 + i * 4], c[30 + i * 4]).normalized())
			nuevo.cuadros.append(p)
		_clips[nombre] = nuevo
	return _clips[nombre]
