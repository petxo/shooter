@tool
class_name FiguraAnimada
extends Figura
## Soldado con movimientos capturados (Movimientos): marcha, trote, golpes, caídas y lanzamiento.
## El fusil y los brazos que lo sujetan siguen por código, como en Figura, y también el apoyo de los
## pies: parado, quedan clavados en el suelo y da un paso si se gira o se aparta demasiado.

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
	super()
	var mallas := PiezasSoldado.cuerpo(tela, casco)
	for letra: String in ["i", "d"]:
		_piezas["pierna" + letra].mesh = mallas.cana
		_piezas["bota" + letra] = _agregar(mallas.bota)
	_posar()


func _process(delta: float) -> void:
	_delta = delta
	_golpe = maxf(0.0, _golpe - delta)
	var local := velocidad * global_basis
	local.y = 0.0
	# El tirón de arrancar, frenar o girar inclina el cuerpo.
	_tiron = _tiron.lerp((velocidad - _antes) / maxf(delta, 0.001) * global_basis, 1.0 - exp(-7.0 * delta))
	_antes = velocidad
	var real := local.length()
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
	super(delta)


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
	super()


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
	if not _piezas.has("botad"):
		return
	# Con la cadera ya en marcha, _colocar_arma acompaña el paso con el mismo compás.
	_paso = _fase
	var caido := smoothstep(0.0, 0.12, _caida) if _caida >= 0.0 else 0.0
	if _caida < 0.0 or _viva == null:
		_viva = _en_pie()
	_actual = _viva
	if _caida >= 0.0:
		_actual = _viva.mezclar(_muerto(), caido)

	var p := _actual.puntos
	var vivo := 1.0 - caido
	var piernas := Basis(Vector3.UP, _rumbo * vivo)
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
		tronco = Basis(Quaternion.IDENTITY.slerp(golpeada.giros[0] * final.giros[0].inverse(), 1.0)) * tronco
		mirada = Basis(golpeada.giros[1] * final.giros[1].inverse()) * mirada
		cadera += (golpeada.puntos[0] - final.puntos[0]) * 1.5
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


func _muerto() -> Movimientos.Postura:
	var postura_final := Movimientos.clip(_clip_muerte).postura(lerpf(_inicio_muerte, 1.0, _caida))
	if not _espejo:
		return postura_final
	var salida := Movimientos.Postura.new()
	for i: int in [0, 2, 1, 4, 3, 6, 5, 8, 7]:
		salida.puntos.append(postura_final.puntos[i] * Vector3(-1.0, 1.0, 1.0))
	for i: int in [0, 1, 3, 2]:
		var q := postura_final.giros[i]
		salida.giros.append(Quaternion(q.x, -q.y, -q.z, q.w))
	return salida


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
		var rodilla := _articular(ingle, pie, PiezasSoldado.MUSLO, PiezasSoldado.PIERNA, hacia)
		rodilla.y = maxf(rodilla.y, _suelo(rodilla) + 0.07)
		var frente := giro * Vector3.FORWARD
		# El pie no puede quedar más lejos de lo que da la pierna.
		pie = rodilla + (pie - rodilla).normalized() * PiezasSoldado.PIERNA
		_tender("muslo" + letra, ingle, rodilla, frente if caido < 0.5 else hacia)
		_tender("pierna" + letra, rodilla, pie, frente if caido < 0.5 else hacia)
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


func _mano_lanzando(mano: Vector3, _cuello: Vector3, hombro: Vector3) -> Vector3:
	return mano.lerp(hombro + _lanzando().puntos[Movimientos.MANO_D], _peso_lanzamiento())


func _mano_caida(lado: float, _cadera: Vector3, _tronco: Basis, hombro: Vector3) -> Vector3:
	return hombro + _actual.puntos[Movimientos.MANO_I if lado < 0.0 else Movimientos.MANO_D]
