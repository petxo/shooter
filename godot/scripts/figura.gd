@tool
class_name Figura
extends Node3D
## Cuerpo visible de un soldado. No interviene en el juego: ni colisiones, ni puntería, ni visión.
## Quien la lleva escribe velocidad, postura y apuntado.
## La marcha, el agachado, los golpes, las caídas y el lanzamiento son movimientos capturados
## (Movimientos). El fusil y los brazos que lo sujetan van por código, y también el apoyo de los
## pies: parado, quedan clavados en el suelo y da un paso si se gira o se aparta demasiado.

enum Arma3D { FUSIL, AMETRALLADORA, NINGUNA }

## De cada fusil, en sus coordenadas: la boca y cuánto se aparta la mano derecha de la
## empuñadura para llegar al cerrojo.
const FUSILES := {
	PiezasSoldado.Modelo.GEWEHR: { boca = Vector3(0.0, 0.046, -0.98), cerrojo = Vector3(0.09, 0.1, -0.07) },
	PiezasSoldado.Modelo.BERTHIER: { boca = Vector3(0.0, 0.026, -0.7), cerrojo = Vector3(0.09, 0.09, -0.1) },
}

const TOBILLO := 0.08
const SEGUNDOS_CERROJO := 0.7
const SEGUNDOS_SILBATO := 2.2
const SEGUNDOS_ARMAR_BRAZO := 0.8
const SEGUNDOS_RECOGER_BRAZO := 0.4
const SEGUNDOS_GOLPE := 0.5
const SEGUNDOS_PASO := 0.26
## Separación, en metros y radianes, a partir de la cual recoloca un pie.
const HOLGURA_PASO := 0.15
const HOLGURA_GIRO := 0.45
## Momento del lanzamiento capturado en que la mano suelta la granada.
const SUELTA := 0.27
## Agachado, la postura capturada queda algo más alta que el cuerpo con el que choca la bala.
const BAJAR_AGACHADO := 0.13
const ZANCADA_AGACHADO := 1.5
## Por debajo de esta altura, un pie que va hacia atrás respecto al cuerpo está apoyado.
const ALTURA_APOYO := 0.1
const DESVIO_MAXIMO := 0.3

@export var tela := Color(0.4, 0.43, 0.36)
@export var uniforme := ModeloSoldado.Uniforme.ALEMAN
## De los alemanes, qué parte lleva abrigo, careta y mochila.
@export_range(0.0, 1.0) var abrigos := 0.0
@export var lleva := Arma3D.FUSIL
@export var fusil := PiezasSoldado.Modelo.GEWEHR
## Desactivar si está subido a algo: los pies quedan a la altura del nodo.
@export var pisa_terreno := true

## En coordenadas del mundo.
var velocidad := Vector3.ZERO
## 0 de pie, 1 agachado.
var postura := 0.0
## 0 arma baja, 1 encarada.
var apuntado := 0.0

## Sitio de cada hueso del modelo. No se dibujan.
var _piezas := {}
var _modelo: ModeloSoldado
var _arma: MeshInstance3D
## La de palo, en la mano mientras arma el brazo.
var _granada: MeshInstance3D
var _marcha := 0.0
var _tiempo := randf() * 10.0
var _retroceso := 0.0
var _cerrojo := 0.0
var _silbato := 0.0
var _lanzamiento := 0.0
var _caida := -1.0
var _arma_al_caer := Transform3D.IDENTITY
var _segundos_caida := 1.0
## Cuánto se gira al caer, para quedar donde cabe.
var _giro_caida := 0.0
var _rapidez := 0.0
var _antes := Vector3.ZERO
var _tiron := Vector3.ZERO
## Hacia dónde van las piernas, respecto al frente.
var _rumbo := 0.0
var _marcha_atras := false
var _fase := randf()
var _golpe := 0.0
var _clip_golpe := "golpe_pecho"
var _clip_muerte := "muerte"
## Punto del clip en que empieza a caer: agachado se salta el principio.
var _inicio_muerte := 0.0
var _espejo := false
var _viva: Movimientos.Postura
var _actual: Movimientos.Postura
var _delta := 0.0
## Pies en coordenadas del mundo: dónde están, de dónde salen y cuánto llevan de paso.
var _huella: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _salida: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _en_paso: Array[float] = [-1.0, -1.0]
var _con_huella := false
## En marcha: cuánto se aparta el pie de la captura para no resbalar, y su avance en ella.
var _desvio: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _avance_pie: Array[float] = [0.0, 0.0]
var _parado: Array[bool] = [true, true]



func _ready() -> void:
	# Al reintentar, cada uno conserva su aspecto.
	var azar := RandomNumberGenerator.new()
	azar.seed = hash(str(get_path()))
	var suyo := uniforme
	if uniforme == ModeloSoldado.Uniforme.ALEMAN and azar.randf() < abrigos:
		suyo = ModeloSoldado.Uniforme.ALEMAN_ABRIGO
	_modelo = ModeloSoldado.new(suyo)
	_modelo.variar(azar.randf(), tela)
	add_child(_modelo, false, Node.INTERNAL_MODE_FRONT)
	for i in _modelo.get_bone_count():
		var pieza := Node3D.new()
		add_child(pieza, false, Node.INTERNAL_MODE_FRONT)
		_piezas[_modelo.get_bone_name(i)] = pieza
	_arma = _agregar(PiezasSoldado.ametralladora() if lleva == Arma3D.AMETRALLADORA else PiezasSoldado.fusil(fusil))
	_arma.visible = lleva != Arma3D.NINGUNA
	_granada = _agregar(preload("res://modelos/granadas/palo.obj"))
	_granada.material_override = preload("res://modelos/granadas/palo.tres")
	_granada.visible = false
	_posar()
	set_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	_delta = delta
	_tiempo += delta
	_retroceso = move_toward(_retroceso, 0.0, delta * 6.0)
	_cerrojo = maxf(0.0, _cerrojo - delta)
	_silbato = maxf(0.0, _silbato - delta)
	_lanzamiento = maxf(0.0, _lanzamiento - delta)
	_golpe = maxf(0.0, _golpe - delta)
	_marchar(delta)
	if _caida >= 0.0:
		_caida = minf(1.0, _caida + delta / _segundos_caida)
	_posar()
	# Una vez en el suelo, no hay nada más que mover.
	if _caida >= 1.0:
		set_process(false)


## Ritmo y dirección de las piernas, e impulso del cuerpo, según la velocidad.
func _marchar(delta: float) -> void:
	var local := velocidad * global_basis
	local.y = 0.0
	# El tirón de arrancar, frenar o girar inclina el cuerpo.
	_tiron = _tiron.lerp((velocidad - _antes) / maxf(delta, 0.001) * global_basis, 1.0 - exp(-7.0 * delta))
	_antes = velocidad
	var real := local.length()
	_marcha = move_toward(_marcha, clampf(real / 4.0, 0.0, 1.0), delta * 6.0)
	_rapidez = move_toward(_rapidez, real, delta * 14.0)
	if real > 0.3:
		var angulo := atan2(-local.x, -local.z)
		# De lado vale andar hacia delante o hacia atrás: lo que menos obligue a girar las piernas.
		var reverso := wrapf(angulo + PI, -PI, PI)
		_marcha_atras = absf(angulo) > deg_to_rad(110.0) \
			or (absf(angulo) > deg_to_rad(70.0) and absf(reverso - _rumbo) < absf(angulo - _rumbo))
		if _marcha_atras:
			angulo = reverso
		_rumbo = lerp_angle(_rumbo, clampf(angulo, -1.3, 1.3), 1.0 - exp(-10.0 * delta))
	else:
		_rumbo = lerp_angle(_rumbo, 0.0, 1.0 - exp(-6.0 * delta))
	_fase = fposmod(_fase + (-1.0 if _marcha_atras else 1.0) * real * delta / _ciclo(), 1.0)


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
	_golpe = SEGUNDOS_GOLPE
	_clip_golpe = "golpe_cabeza" if randf() < 0.35 else "golpe_pecho"


func caer() -> void:
	if _caida >= 0.0:
		return
	_clip_muerte = "derribo" if randf() < 0.3 else "muerte"
	_espejo = randf() < 0.5
	# Tambalearse mucho rato parecería que sigue vivo: se empieza ya cediendo.
	_inicio_muerte = lerpf(0.08, 0.32, smoothstep(0.2, 0.9, postura)) if _clip_muerte == "muerte" else 0.0
	_segundos_caida = Movimientos.clip(_clip_muerte).duracion * (1.0 - _inicio_muerte) / (1.6 if _clip_muerte == "muerte" else 0.9)
	_caida = 0.0
	_arma_al_caer = _arma.transform
	_giro_caida = _hueco_para_caer()


## Aparece ya tendida, sin la caída.
func yacer() -> void:
	caer()
	_caida = 1.0
	_posar()
	set_process(false)


## Punta del cañón, para que el fogonazo salga del arma que se ve.
func boca() -> Vector3:
	var punta: Vector3 = FUSILES[fusil].boca if lleva == Arma3D.FUSIL else Vector3(0.0, 0.018, -1.19)
	return _arma.global_transform * punta


func _agregar(malla: Mesh) -> MeshInstance3D:
	var pieza := MeshInstance3D.new()
	pieza.mesh = malla
	add_child(pieza, false, Node.INTERNAL_MODE_FRONT)
	return pieza


## Metros por ciclo a la velocidad actual.
func _ciclo() -> float:
	var andar := Movimientos.clip("andar").avance
	var ritmo := _ritmo()
	return lerpf(lerpf(andar, Movimientos.clip("trotar").avance, ritmo) * clampf(_rapidez, 0.4, 1.0),
		Movimientos.clip("andar_agachado").avance * ZANCADA_AGACHADO, postura)


## 0 al paso, 1 al trote.
func _ritmo() -> float:
	var andar := Movimientos.clip("andar")
	var trotar := Movimientos.clip("trotar")
	return clampf(inverse_lerp(andar.avance / andar.duracion, trotar.avance / trotar.duracion, _rapidez), 0.0, 1.0)


func _posar() -> void:
	var caido := smoothstep(0.0, 0.12, _caida) if _caida >= 0.0 else 0.0
	if _caida < 0.0 or _viva == null:
		_viva = _en_pie()
	_actual = _viva
	if _caida >= 0.0:
		_actual = _viva.mezclar(_muerto(_caida), caido)

	var p := _actual.puntos
	var vivo := 1.0 - caido
	var vuelta := Basis(Vector3.UP, _giro_caida * smoothstep(0.0, 0.5, _caida))
	var piernas := vuelta * Basis(Vector3.UP, _rumbo * vivo)
	var cadera := piernas * p[Movimientos.CADERA]
	cadera.y -= BAJAR_AGACHADO * postura * vivo
	var tronco := Basis(Vector3.UP, _rumbo * 0.3 * vivo) * Basis(_actual.giros[Movimientos.TRONCO])
	var mirada := Basis(_actual.giros[Movimientos.CABEZA])

	if vivo > 0.0:
		# Encarado, el tronco se perfila y se echa un poco sobre el arma.
		var perfil := Basis(Vector3.UP, -0.4) * Basis(Vector3.RIGHT, -lerpf(0.14, 0.5, postura))
		tronco = tronco.slerp(perfil, apuntado * 0.8 * vivo)
		var tiron := _tiron.limit_length(12.0) * vivo * (1.0 - 0.5 * apuntado)
		tronco = Basis(Vector3.RIGHT, tiron.z * 0.014 + 0.05 * _retroceso) * Basis(Vector3.BACK, -tiron.x * 0.014) * tronco
		cadera += Vector3(-tiron.x, 0.0, -tiron.z) * 0.004
		# La cabeza busca el horizonte y, al apuntar, la culata.
		mirada = mirada.slerp(Basis(Vector3.RIGHT, -0.05), 0.65 * vivo)
	if _golpe > 0.0 and vivo > 0.0:
		var clip := Movimientos.clip(_clip_golpe)
		var golpeada := clip.postura(1.0 - _golpe / SEGUNDOS_GOLPE)
		var final := clip.cuadros[-1]
		tronco = Basis(golpeada.giros[0] * final.giros[0].inverse()) * tronco
		mirada = Basis(golpeada.giros[1] * final.giros[1].inverse()) * mirada
		cadera += (golpeada.puntos[0] - final.puntos[0]) * 1.5
	tronco = vuelta * tronco
	mirada = vuelta * mirada
	if caido > 0.0:
		# Tumbado, sigue la cuesta y no se hunde en ella.
		var lejos := cadera + tronco * Vector3(0.0, 0.55, 0.0)
		var plano := Vector3(lejos.x - cadera.x, 0.0, lejos.z - cadera.z)
		if plano.length() > 0.1:
			var cuesta := atan2(_suelo(lejos) - _suelo(cadera), 0.55) * caido * clampf(plano.length() / 0.5, 0.0, 1.0)
			var eje := Vector3.UP.cross(plano).normalized()
			tronco = Basis(eje, -cuesta) * tronco
			mirada = Basis(eje, -cuesta) * mirada
		cadera.y = maxf(cadera.y, 0.13) + _suelo(cadera) * caido
	tronco = tronco.orthonormalized()
	mirada = mirada.orthonormalized()
	_piezas.torso.transform = Transform3D(tronco, cadera)
	var cuello := cadera + tronco * Vector3(0.0, 0.52, 0.0)
	var mejilla := apuntado * vivo if lleva == Arma3D.FUSIL else 0.0
	_piezas.cabeza.transform = Transform3D(mirada * Basis(Vector3.FORWARD, 0.22 * mejilla), cuello + Vector3(0.03, -0.045, -0.03) * mejilla)

	_posar_piernas(cadera, tronco, piernas, caido)
	_posar_brazos(cadera, tronco, cuello, mirada, caido)
	_modelo.copiar(_piezas)


## Marcha, reposo y agachado, según la velocidad.
func _en_pie() -> Movimientos.Postura:
	var quieto := _tiempo / Movimientos.clip("quieto").duracion
	var salida: Movimientos.Postura
	if postura < 0.999:
		salida = Movimientos.clip("quieto").postura(quieto)
		if _rapidez > 0.01:
			var ritmo := _ritmo()
			var marcha := Movimientos.clip("andar").postura(_fase)
			if ritmo > 0.0:
				marcha = marcha.mezclar(Movimientos.clip("trotar").postura(_fase), ritmo)
			salida = salida.mezclar(marcha, clampf(_rapidez, 0.0, 1.0))
	if postura > 0.001:
		var bajo := Movimientos.clip("agachado").postura(_tiempo / Movimientos.clip("agachado").duracion)
		if _rapidez > 0.01:
			var paso := Movimientos.clip("andar_agachado").postura(_fase)
			bajo = bajo.mezclar(paso, clampf(_rapidez, 0.0, 1.0))
		salida = bajo if salida == null else salida.mezclar(bajo, smoothstep(0.0, 1.0, postura))
	if _lanzamiento > 0.0:
		var peso := _peso_lanzamiento()
		salida = salida.mezclar(_lanzando(), peso * (1.0 - _marcha) * (1.0 - postura) * 0.8)
	return salida


func _peso_lanzamiento() -> float:
	var hecho := SEGUNDOS_ARMAR_BRAZO + SEGUNDOS_RECOGER_BRAZO - _lanzamiento
	return smoothstep(0.0, 0.2, hecho) * smoothstep(0.0, 0.25, _lanzamiento)


func _lanzando() -> Movimientos.Postura:
	var armar := 1.0 - (_lanzamiento - SEGUNDOS_RECOGER_BRAZO) / SEGUNDOS_ARMAR_BRAZO
	var fase := SUELTA * armar if armar < 1.0 else SUELTA + 0.25 * (1.0 - _lanzamiento / SEGUNDOS_RECOGER_BRAZO)
	return Movimientos.clip("lanzar").postura(fase)


## «avance» va de 0, al recibir el tiro, a 1, en el suelo.
func _muerto(avance: float) -> Movimientos.Postura:
	var postura_final := Movimientos.clip(_clip_muerte).postura(lerpf(_inicio_muerte, 1.0, avance))
	if not _espejo:
		return postura_final
	var salida := Movimientos.Postura.new()
	for i: int in [0, 2, 1, 4, 3, 6, 5, 8, 7]:
		salida.puntos.append(postura_final.puntos[i] * Vector3(-1.0, 1.0, 1.0))
	for i: int in [0, 1, 3, 2]:
		var q := postura_final.giros[i]
		salida.giros.append(Quaternion(q.x, -q.y, -q.z, q.w))
	return salida


## Giro con el que el cuerpo tendido no se mete en una pared ni queda en el aire. Prefiere el menor.
func _hueco_para_caer() -> float:
	if not is_inside_tree():
		return 0.0
	var fin := _muerto(1.0)
	var cadera := fin.puntos[Movimientos.CADERA]
	var cabeza := cadera + Basis(fin.giros[Movimientos.TRONCO]) * Vector3(0.0, 0.95, 0.0)
	var pies := (fin.puntos[Movimientos.PIE_I] + fin.puntos[Movimientos.PIE_D]) * 0.5
	var mejor := 0.0
	var menor := INF
	for i in 13:
		var giro := ceilf(i / 2.0) * PI / 6.0 * (1.0 if i % 2 else -1.0)
		var coste := absf(giro) * 0.03
		for punto: Vector3 in [cabeza, cabeza.lerp(cadera, 0.5), cadera, pies]:
			var sitio := punto.rotated(Vector3.UP, giro)
			sitio.y = _suelo(sitio) + 0.2
			var mundo := global_transform * sitio
			if not Vision.libre(self, global_position + Vector3.UP * 0.2, mundo):
				coste += 0.5
			# Lo que haya debajo, sea terreno o un banco, debe quedar a su altura.
			var alto := mundo + Vector3.UP * 0.8
			var apoyo := Vision.obstaculo(self, alto, mundo + Vector3.DOWN * 1.2)
			coste += 0.5 if apoyo.is_empty() else absf(apoyo.position.y - mundo.y + 0.2)
		if coste < menor:
			menor = coste
			mejor = giro
	return mejor


func _posar_piernas(cadera: Vector3, tronco: Basis, piernas: Basis, caido: float) -> void:
	var p := _actual.puntos
	var andando := _marcha > 0.12 or caido > 0.0 or not _con_huella or Engine.is_editor_hint() or not is_inside_tree()
	var ancho := lerpf(1.0, ZANCADA_AGACHADO, postura * clampf(_rapidez, 0.0, 1.0) * (1.0 - caido))
	for k in 2:
		var lado := -1.0 if k == 0 else 1.0
		var letra := "i" if k == 0 else "d"
		var pie := piernas * (p[Movimientos.PIE_I + k] * Vector3(1.0, 1.0, ancho))
		pie.y += TOBILLO + _suelo(pie)
		var giro := piernas * Basis(_actual.giros[Movimientos.GIRO_PIE_I + k])
		if is_inside_tree():
			var captura := p[Movimientos.PIE_I + k]
			var atras := (captura.z - _avance_pie[k]) * (-1.0 if _marcha_atras else 1.0) >= 0.0
			_avance_pie[k] = captura.z
			var apoyado := caido == 0.0 and _con_huella and atras and captura.y < ALTURA_APOYO
			var sitio := _pisar(k, global_transform * Transform3D(giro, pie), andando, apoyado)
			sitio = global_transform.affine_inverse() * sitio
			pie = sitio.origin
			giro = sitio.basis.orthonormalized()
		if caido > 0.0:
			pie.y = maxf(pie.y, _suelo(pie) + 0.07)
		var ingle := cadera + piernas.slerp(tronco, 0.35 + 0.65 * caido).orthonormalized() * Vector3(lado * 0.09, 0.0, 0.0)
		# La rodilla capturada solo dice hacia dónde se dobla la pierna.
		var guia := piernas * p[Movimientos.RODILLA_I + k] - (ingle + pie) / 2.0
		var hacia := (guia + piernas * Vector3(lado * 0.02, 0.0, -0.12 * (1.0 - caido))).normalized()
		var rodilla := _articular(ingle, pie, ModeloSoldado.MUSLO, ModeloSoldado.PIERNA, hacia)
		rodilla.y = maxf(rodilla.y, _suelo(rodilla) + 0.07)
		# El pie no puede quedar más lejos de lo que da la pierna.
		pie = rodilla + (pie - rodilla).normalized() * ModeloSoldado.PIERNA
		# Una malla que se dobla necesita el mismo frente a los dos lados de la rodilla.
		_tender("muslo" + letra, ingle, rodilla, hacia)
		_tender("pierna" + letra, rodilla, pie, hacia)
		_piezas["bota" + letra].transform = Transform3D(giro, pie)
	_con_huella = is_inside_tree()


## Sitio del pie en el mundo. Apoyado, se queda donde pisó; en el aire, vuelve poco a poco a la captura.
func _pisar(k: int, deseado: Transform3D, andando: bool, apoyado: bool) -> Transform3D:
	if andando:
		var falta := _huella[k].origin - deseado.origin
		if _parado[k]:
			# Al echar a andar sale de donde estaba clavado.
			_desvio[k] = falta if _con_huella else Vector3.ZERO
			_parado[k] = false
		elif apoyado and falta.length() < DESVIO_MAXIMO:
			_desvio[k] = Vector3(falta.x, _desvio[k].y * exp(-12.0 * _delta), falta.z)
		else:
			_desvio[k] *= exp(-12.0 * _delta)
		deseado.origin += _desvio[k]
		_huella[k] = deseado
		_en_paso[k] = -1.0
		return deseado
	_parado[k] = true
	if _en_paso[k] >= 0.0:
		_en_paso[k] += _delta / SEGUNDOS_PASO
		if _en_paso[k] < 1.0:
			var avance := smoothstep(0.0, 1.0, _en_paso[k])
			var medio := _salida[k].interpolate_with(deseado, avance)
			medio.origin.y += sin(avance * PI) * 0.09
			_huella[k] = medio
			return medio
		_huella[k] = deseado
		_en_paso[k] = -1.0
	elif _en_paso[1 - k] < 0.0:
		var giro := _huella[k].basis.get_rotation_quaternion().angle_to(deseado.basis.get_rotation_quaternion())
		var levantado := _huella[k].origin.y - deseado.origin.y > 0.03
		if levantado or giro > HOLGURA_GIRO or _huella[k].origin.distance_to(deseado.origin) > HOLGURA_PASO:
			_salida[k] = _huella[k]
			_en_paso[k] = 0.0
	return _huella[k]


func _posar_brazos(cadera: Vector3, tronco: Basis, cuello: Vector3, mirada: Basis, caido: float) -> void:
	_arma.transform = _colocar_arma(cadera, tronco, caido)
	for lado: float in [-1.0, 1.0]:
		var letra := "i" if lado < 0.0 else "d"
		var hombro := cadera + tronco * (ModeloSoldado.HOMBRO * Vector3(lado, 1.0, 1.0))
		# Lo que se lleva a su sitio es la muñeca, y la mano sigue el giro del arma.
		var muneca := _arma.transform * _agarre(lado)
		var agarrada := 0.0 if lleva == Arma3D.NINGUNA else 1.0
		var mano := muneca.origin
		if lleva == Arma3D.NINGUNA:
			mano = cadera + tronco * Vector3(lado * 0.27, -0.08, -0.08)
		if lado > 0.0 and _silbato > 0.0:
			var boca_cara := cuello + mirada * Vector3(0.095, -0.035, -0.195)
			var arriba := smoothstep(0.0, 0.3, minf(_silbato, SEGUNDOS_SILBATO - _silbato + 0.1))
			mano = mano.lerp(boca_cara, arriba)
			agarrada *= 1.0 - arriba
		if lado > 0.0 and _lanzamiento > 0.0:
			mano = mano.lerp(hombro + _lanzando().puntos[Movimientos.MANO_D], _peso_lanzamiento())
			agarrada *= 1.0 - _peso_lanzamiento()
		if caido > 0.0:
			var suelta := hombro + _actual.puntos[Movimientos.MANO_I if lado < 0.0 else Movimientos.MANO_D].rotated(Vector3.UP, _giro_caida)
			suelta.y = _suelo(suelta) + 0.06
			mano = mano.lerp(suelta, minf(1.0, caido * 1.6))
			agarrada *= 1.0 - minf(1.0, caido * 1.6)
		var codo := _articular(hombro, mano, ModeloSoldado.BRAZO, ModeloSoldado.ANTEBRAZO, Vector3(lado * 0.6, lerpf(-1.0, 0.5, caido), 0.15).normalized())
		if caido > 0.0:
			codo.y = maxf(codo.y, _suelo(codo) + 0.06)
		_doblar_brazo(letra, tronco, hombro, codo, mano, muneca.basis, agarrada)
		if lado > 0.0:
			_granada.visible = _lanzamiento > SEGUNDOS_RECOGER_BRAZO and caido == 0.0
			# Coge el mango por abajo, con la cabeza hacia arriba y atrás.
			var antebrazo := (mano - codo).normalized()
			var mango := (Vector3(0.0, 1.0, 0.7).slide(antebrazo).normalized() + antebrazo * 0.4).normalized()
			if _granada.visible:
				var suelta := Transform3D(_piezas.manod.basis, _piezas.manod.position)
				var puno := ModeloSoldado.puno(true, Vector3.ZERO, mango.slide(antebrazo).normalized(), antebrazo)
				_piezas.manod.basis = suelta.basis.orthonormalized().slerp(puno.basis, _peso_lanzamiento())
				mango = -_piezas.manod.basis.x
				_granada.transform = Transform3D(Basis(Quaternion(Vector3.UP, mango)), _piezas.manod.transform * ModeloSoldado.PUNO + mango * 0.09)


func _colocar_arma(cadera: Vector3, tronco: Basis, caido: float) -> Transform3D:
	if lleva == Arma3D.AMETRALLADORA:
		# Está sobre su trípode: solo tiembla al disparar y se queda en pie si cae el tirador.
		return Transform3D(Basis(Vector3.RIGHT, _retroceso * 0.008), Vector3(0.0, 1.2, -0.42 + _retroceso * 0.012))
	var hombro := cadera.y + (tronco * Vector3(0.0, 0.43, 0.0)).y
	var baja := Transform3D(Basis.looking_at(Vector3(-0.6, 0.55, -0.35), Vector3.UP),
		cadera + tronco * Vector3(0.13, 0.12, -0.2))
	baja.origin.y += sin(_fase * TAU * 2.0) * 0.015 * _marcha
	var alta := Transform3D(Basis(Vector3.RIGHT, _retroceso * 0.06), Vector3(0.15, hombro + 0.01, -0.28 + _retroceso * 0.05))
	var pose := baja.interpolate_with(alta, smoothstep(0.0, 1.0, apuntado))
	if caido > 0.0:
		var suelo := Vector3(0.62, 0.0, -0.1)
		suelo.y = _suelo(suelo) + 0.04
		pose = _arma_al_caer.interpolate_with(
			Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.FORWARD, PI / 2), suelo), minf(1.0, caido * 1.3))
	return pose


## Muñeca de cada mano, en coordenadas del arma.
func _agarre(lado: float) -> Transform3D:
	if lleva == Arma3D.AMETRALLADORA:
		return ModeloSoldado.puno(lado > 0.0, Vector3(lado * 0.055, 0.0, 0.0), Vector3.UP, Vector3.FORWARD)
	var sitio := ModeloSoldado.agarre(lado > 0.0)
	if lado > 0.0:
		sitio.origin += _al_cerrojo()
	return sitio


## Tras disparar, la mano derecha va al cerrojo, tira y vuelve.
func _al_cerrojo() -> Vector3:
	var t := clampf(1.0 - _cerrojo / SEGUNDOS_CERROJO, 0.0, 1.0) if _cerrojo > 0.0 else 1.0
	return (FUSILES[fusil].cerrojo + Vector3(0.0, 0.0, -0.06 * sin(t * TAU))) * sin(t * PI)


## Cada tramo del brazo gira lo justo desde el anterior: así la manga no se retuerce.
func _doblar_brazo(letra: String, tronco: Basis, hombro: Vector3, codo: Vector3, mano: Vector3, girada: Basis, agarrada: float) -> void:
	var brazo := _girar_hacia(tronco * ModeloSoldado.reposo("brazo" + letra).basis, codo - hombro)
	var antebrazo := _girar_hacia(brazo, mano - codo)
	var suelta := antebrazo * ModeloSoldado.reposo("antebrazo" + letra).basis.inverse() * ModeloSoldado.reposo("mano" + letra).basis
	_piezas["brazo" + letra].transform = Transform3D(brazo, hombro)
	_piezas["antebrazo" + letra].transform = Transform3D(antebrazo, codo)
	_piezas["mano" + letra].transform = Transform3D(suelta.orthonormalized().slerp(girada.orthonormalized(), agarrada) if agarrada > 0.0 else suelta,
		codo - antebrazo.y * ModeloSoldado.ANTEBRAZO)


## Gira lo mínimo una base que cuelga hacia -Y para que apunte hacia «direccion».
func _girar_hacia(base: Basis, direccion: Vector3) -> Basis:
	return (Basis(Quaternion(-base.y.normalized(), direccion.normalized())) * base).orthonormalized()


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


## Altura del suelo bajo un punto, respecto al origen de la figura.
func _suelo(punto: Vector3) -> float:
	if not is_inside_tree() or Engine.is_editor_hint():
		return 0.0
	var mundo := global_transform * punto
	mundo.y = global_position.y
	if pisa_terreno:
		return clampf(Terreno.suelo(self, mundo).y - global_position.y, -0.5, 0.5)
	if _caida < 0.0:
		return 0.0
	# Muere subido a algo: parte del cuerpo puede quedar fuera, y descansa en lo que haya debajo.
	var apoyo := Vision.obstaculo(self, mundo + Vector3.UP * 0.4, mundo + Vector3.DOWN * 1.2)
	return 0.0 if apoyo.is_empty() else apoyo.position.y - global_position.y
