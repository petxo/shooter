@tool
class_name Figura
extends Node3D
## Cuerpo visible de un soldado, animado por código. No interviene en el juego: ni colisiones, ni
## puntería, ni visión. Quien la lleva escribe velocidad, postura y apuntado; los pies buscan el
## terreno y las manos, el arma.

enum Arma3D { FUSIL, AMETRALLADORA, NINGUNA }

const CADERA_DE_PIE := 0.9
const CADERA_AGACHADO := 0.3
const TOBILLO := 0.08
const ZANCADA := 0.42
const SEGUNDOS_CAIDA := 0.75
const SEGUNDOS_CERROJO := 0.7
const SEGUNDOS_SILBATO := 2.2
const SEGUNDOS_ARMAR_BRAZO := 0.8
const SEGUNDOS_RECOGER_BRAZO := 0.4

@export var tela := Color(0.4, 0.43, 0.36)
@export var casco := PiezasSoldado.Casco.ACERO
@export var lleva := Arma3D.FUSIL
## Desactivar si está subido a algo: los pies quedan a la altura del nodo.
@export var pisa_terreno := true

## En coordenadas del mundo.
var velocidad := Vector3.ZERO
## 0 de pie, 1 agachado.
var postura := 0.0
## 0 arma baja, 1 encarada.
var apuntado := 0.0

var _piezas := {}
var _arma: MeshInstance3D
var _marcha := 0.0
var _paso := 0.0
var _tiempo := randf() * 10.0
var _retroceso := 0.0
var _cerrojo := 0.0
var _dolor := 0.0
var _silbato := 0.0
var _lanzamiento := 0.0
var _caida := -1.0
## 1 cae de espaldas, -1 de bruces.
var _lado_caida := 1.0
var _arma_al_caer := Transform3D.IDENTITY
var _segundos_caida := SEGUNDOS_CAIDA


func _ready() -> void:
	var mallas := PiezasSoldado.cuerpo(tela, casco)
	for nombre: String in ["torso", "cabeza"]:
		_piezas[nombre] = _agregar(mallas[nombre])
	for nombre: String in ["muslo", "pierna", "brazo", "antebrazo"]:
		for lado: String in ["i", "d"]:
			_piezas[nombre + lado] = _agregar(mallas[nombre])
	_arma = _agregar(PiezasSoldado.ametralladora() if lleva == Arma3D.AMETRALLADORA else PiezasSoldado.fusil())
	_arma.visible = lleva != Arma3D.NINGUNA
	_posar()
	set_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	_tiempo += delta
	_retroceso = move_toward(_retroceso, 0.0, delta * 6.0)
	_cerrojo = maxf(0.0, _cerrojo - delta)
	_silbato = maxf(0.0, _silbato - delta)
	_lanzamiento = maxf(0.0, _lanzamiento - delta)
	_dolor = move_toward(_dolor, 0.0, delta * 3.5)
	var rapidez := Vector2(velocidad.x, velocidad.z).length()
	_marcha = move_toward(_marcha, clampf(rapidez / 4.0, 0.0, 1.0), delta * 6.0)
	# Pasos por segundo con los que el pie apoyado no resbala.
	_paso = fposmod(_paso + delta * maxf(rapidez, 1.0) / (4.0 * ZANCADA * maxf(_marcha, 0.25)), 1.0)
	if _caida >= 0.0:
		_caida = minf(1.0, _caida + delta / _segundos_caida)
	_posar()
	# Una vez en el suelo, no hay nada más que mover.
	if _caida >= 1.0:
		set_process(false)


func disparar() -> void:
	_retroceso = 1.0
	if lleva == Arma3D.FUSIL:
		_cerrojo = SEGUNDOS_CERROJO + 0.25


## Se lleva el silbato a la boca.
func silbar() -> void:
	_silbato = SEGUNDOS_SILBATO


## Echa el brazo atrás y lanza cuando han pasado SEGUNDOS_ARMAR_BRAZO.
func lanzar() -> void:
	_lanzamiento = SEGUNDOS_ARMAR_BRAZO + SEGUNDOS_RECOGER_BRAZO


func encajar_golpe() -> void:
	_dolor = 1.0


func caer() -> void:
	if _caida >= 0.0:
		return
	_caida = 0.0
	_lado_caida = 1.0 if randf() < 0.65 else -1.0
	_arma_al_caer = _arma.transform


## Punta del cañón, para que el fogonazo salga del arma que se ve.
func boca() -> Vector3:
	return _arma.global_transform * Vector3(0.0, 0.02, -0.75 if lleva == Arma3D.FUSIL else -1.1)


func _agregar(malla: Mesh) -> MeshInstance3D:
	var pieza := MeshInstance3D.new()
	pieza.mesh = malla
	add_child(pieza, false, Node.INTERNAL_MODE_FRONT)
	return pieza


func _posar() -> void:
	var caido := 0.0 if _caida < 0.0 else _caida * _caida * (3.0 - 2.0 * _caida)
	var vivo := 1.0 - caido
	var rumbo := (velocidad * global_basis).normalized() if is_inside_tree() else Vector3.ZERO
	var respiracion := sin(_tiempo * 1.8) * 0.006

	# Cadera y tronco.
	var cadera := Vector3(0.0, lerpf(CADERA_DE_PIE, CADERA_AGACHADO, postura), 0.0)
	cadera.y += (absf(sin(_paso * TAU)) - 0.7) * 0.05 * _marcha + respiracion * 0.5
	var inclinacion := lerpf(0.04, 0.55, postura) + 0.2 * _marcha + 0.12 * apuntado * (1.0 - postura) \
		- 0.05 * _retroceso - 0.3 * _dolor * vivo
	var giro := -0.4 * apuntado + sin(_paso * TAU) * 0.1 * _marcha
	if caido > 0.0:
		var tumbada := Vector3(0.0, 0.13, 0.12 * _lado_caida)
		tumbada.y += _suelo(tumbada)
		var pecho := tumbada + Vector3(0.0, 0.0, 0.6 * _lado_caida)
		var cuesta := atan2(_suelo(pecho) + 0.13 - tumbada.y, 0.6)
		cadera = cadera.lerp(tumbada, caido)
		inclinacion = lerpf(inclinacion, -(PI / 2 - cuesta) * _lado_caida, caido)
		giro = lerpf(giro, 0.15, caido)
	var tronco := Basis(Vector3.UP, giro) * Basis(Vector3.RIGHT, -inclinacion)
	_piezas.torso.transform = Transform3D(tronco, cadera)

	# Cabeza: mira al frente aunque el tronco se incline; al apuntar se pega a la culata.
	var cuello := cadera + tronco * Vector3(0.0, 0.52, 0.0)
	var mejilla := apuntado * vivo if lleva == Arma3D.FUSIL else 0.0
	var mirada := Basis(Vector3.UP, giro * 0.3 * caido) * Basis(Vector3.RIGHT, -lerpf(0.05 + inclinacion * 0.15, inclinacion, caido)) \
		* Basis(Vector3.FORWARD, 0.22 * mejilla)
	_piezas.cabeza.transform = Transform3D(mirada, cuello + Vector3(0.03, -0.045, -0.03) * mejilla)

	# Piernas.
	for lado: float in [-1.0, 1.0]:
		var letra := "i" if lado < 0.0 else "d"
		var pie := Vector3(lado * lerpf(0.11, 0.15, postura), 0.0, 0.0)
		# Agachado, un pie delante y la otra rodilla en tierra. Apuntando, piernas abiertas.
		pie.z += lado * lerpf(0.13 * apuntado + 0.03, 0.24, postura) * (1.0 - _marcha)
		var fase := fposmod(_paso + (0.5 if lado > 0.0 else 0.0), 1.0)
		var avance := 1.0 - fase * 4.0 if fase < 0.5 else -cos((fase - 0.5) * TAU)
		pie += rumbo * avance * ZANCADA * _marcha
		pie.y = TOBILLO + _suelo(pie) + (sin((fase - 0.5) * TAU) * 0.2 * _marcha if fase >= 0.5 else 0.0)
		if caido > 0.0:
			var estirado := Vector3(lado * 0.17, TOBILLO, (-0.66 + 0.08 * lado) * _lado_caida)
			estirado.y += _suelo(estirado)
			pie = pie.lerp(estirado, caido)
		var ingle := cadera + Basis(Vector3.UP, giro * 0.4) * Vector3(lado * 0.09, 0.0, 0.0)
		var hacia := Vector3(lado * 0.12, 0.35 * caido * _lado_caida, -1.0 + 0.6 * caido).normalized()
		var rodilla := _articular(ingle, pie, PiezasSoldado.MUSLO, PiezasSoldado.PIERNA, hacia)
		rodilla.y = maxf(rodilla.y, _suelo(rodilla) + 0.07)
		_tender("muslo" + letra, ingle, rodilla, Vector3.FORWARD)
		_tender("pierna" + letra, rodilla, pie, Vector3.FORWARD if caido < 0.5 else Vector3.UP * _lado_caida)

	_posar_brazos(cadera, tronco, cuello, mirada, caido)


func _posar_brazos(cadera: Vector3, tronco: Basis, cuello: Vector3, mirada: Basis, caido: float) -> void:
	_arma.transform = _colocar_arma(cadera, tronco, caido)
	for lado: float in [-1.0, 1.0]:
		var letra := "i" if lado < 0.0 else "d"
		var hombro := cadera + tronco * Vector3(lado * 0.215, 0.43, 0.0)
		var mano := _arma.transform * _agarre(lado)
		if lleva == Arma3D.NINGUNA:
			mano = cadera + tronco * Vector3(lado * 0.27, -0.08, -0.08)
		if lado > 0.0 and _silbato > 0.0:
			var boca_cara := cuello + mirada * Vector3(0.02, 0.1, -0.15)
			mano = mano.lerp(boca_cara, smoothstep(0.0, 0.3, minf(_silbato, SEGUNDOS_SILBATO - _silbato + 0.1)))
		if lado > 0.0 and _lanzamiento > 0.0:
			mano = _mano_lanzando(mano, cuello, hombro)
		if caido > 0.0:
			var suelta := _mano_caida(lado, cadera, tronco, hombro)
			suelta.y = _suelo(suelta) + 0.06
			mano = mano.lerp(suelta, minf(1.0, caido * 1.6))
		var codo := _articular(hombro, mano, PiezasSoldado.BRAZO, PiezasSoldado.ANTEBRAZO, Vector3(lado * 0.6, lerpf(-1.0, 0.5, caido), 0.15).normalized())
		if caido > 0.0:
			codo.y = maxf(codo.y, _suelo(codo) + 0.06)
		_tender("brazo" + letra, hombro, codo, Vector3.FORWARD)
		_tender("antebrazo" + letra, codo, mano, Vector3.FORWARD)


func _mano_lanzando(mano: Vector3, cuello: Vector3, _hombro: Vector3) -> Vector3:
	var atras := cuello + Vector3(0.34, 0.28, 0.3)
	var delante := cuello + Vector3(0.2, 0.12, -0.5)
	if _lanzamiento > SEGUNDOS_RECOGER_BRAZO:
		var t := 1.0 - (_lanzamiento - SEGUNDOS_RECOGER_BRAZO) / SEGUNDOS_ARMAR_BRAZO
		return mano.lerp(atras, smoothstep(0.0, 0.5, t)).lerp(delante, smoothstep(0.82, 1.0, t))
	return delante.lerp(mano, smoothstep(1.0, 0.0, _lanzamiento / SEGUNDOS_RECOGER_BRAZO))


func _mano_caida(lado: float, cadera: Vector3, tronco: Basis, _hombro: Vector3) -> Vector3:
	return cadera + tronco * Vector3(lado * 0.55, 0.3 + 0.2 * lado, 0.0)


func _colocar_arma(cadera: Vector3, tronco: Basis, caido: float) -> Transform3D:
	if lleva == Arma3D.AMETRALLADORA:
		# Está sobre su trípode: solo tiembla al disparar y se queda en pie si cae el tirador.
		return Transform3D(Basis(Vector3.RIGHT, _retroceso * 0.008), Vector3(0.0, 1.2, -0.42 + _retroceso * 0.012))
	var hombro := cadera.y + (tronco * Vector3(0.0, 0.43, 0.0)).y
	var baja := Transform3D(Basis.looking_at(Vector3(-0.6, 0.55, -0.35), Vector3.UP),
		cadera + tronco * Vector3(0.13, 0.12, -0.2))
	baja.origin.y += sin(_paso * TAU * 2.0) * 0.015 * _marcha
	var alta := Transform3D(Basis(Vector3.RIGHT, _retroceso * 0.06), Vector3(0.15, hombro + 0.01, -0.28 + _retroceso * 0.05))
	var pose := baja.interpolate_with(alta, smoothstep(0.0, 1.0, apuntado))
	if caido > 0.0:
		var suelo := Vector3(0.62, 0.0, -0.1)
		suelo.y = _suelo(suelo) + 0.04
		pose = _arma_al_caer.interpolate_with(
			Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.FORWARD, PI / 2), suelo), minf(1.0, caido * 1.3))
	return pose


## Dónde coge el arma cada mano, en coordenadas del arma.
func _agarre(lado: float) -> Vector3:
	if lleva == Arma3D.AMETRALLADORA:
		return Vector3(lado * 0.07, 0.0, 0.02)
	if lado < 0.0:
		return Vector3(0.0, -0.035, -0.3)
	# Tras disparar, la mano derecha va al cerrojo, tira y vuelve.
	var t := clampf(1.0 - _cerrojo / SEGUNDOS_CERROJO, 0.0, 1.0) if _cerrojo > 0.0 else 1.0
	var ida := sin(t * PI)
	return Vector3(0.0, -0.04, 0.04) + Vector3(0.09, 0.09, 0.06 * sin(t * TAU)) * ida


## Rodilla o codo: el vértice del triángulo que forman dos huesos, doblado hacia «hacia».
func _articular(desde: Vector3, hasta: Vector3, largo_a: float, largo_b: float, hacia: Vector3) -> Vector3:
	var eje := hasta - desde
	var distancia := clampf(eje.length(), absf(largo_a - largo_b) + 0.01, largo_a + largo_b - 0.001)
	eje = eje.normalized()
	var a_lo_largo := (largo_a * largo_a - largo_b * largo_b + distancia * distancia) / (2.0 * distancia)
	var altura := sqrt(maxf(0.0, largo_a * largo_a - a_lo_largo * a_lo_largo))
	var lateral := (hacia - eje * hacia.dot(eje)).normalized()
	return desde + eje * a_lo_largo + lateral * altura


## Orienta una pieza, que cuelga hacia -Y desde su articulación.
func _tender(nombre: String, desde: Vector3, hasta: Vector3, frente: Vector3) -> void:
	var y := (desde - hasta).normalized()
	var z := -(frente - y * frente.dot(y))
	z = z.normalized() if z.length_squared() > 0.0001 else y.cross(Vector3.RIGHT).normalized()
	_piezas[nombre].transform = Transform3D(Basis(y.cross(z), y, z), desde)


## Altura del terreno bajo un punto, respecto al origen de la figura.
func _suelo(punto: Vector3) -> float:
	if not pisa_terreno or not is_inside_tree() or Engine.is_editor_hint():
		return 0.0
	var mundo := global_transform * punto
	return clampf(Terreno.suelo(self, Vector3(mundo.x, global_position.y, mundo.z)).y - global_position.y, -0.5, 0.5)
