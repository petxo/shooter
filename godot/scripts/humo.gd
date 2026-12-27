class_name Humo
extends CPUParticles3D
## Humo continuo. Con los valores por defecto es una columna; también sirve de bruma a ras de suelo.
## Es solo visual: los enemigos ven a través de él, así que no conviene tapar con él la zona de combate.

@export var color_humo := Color(0.16, 0.15, 0.14, 0.75)


func _ready() -> void:
	mesh = Efectos.malla_humo()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Empieza ya formado, no desde cero al cargar el nivel.
	preprocess = lifetime
	var transparente := Color(color_humo, 0.0)
	var aparecer := Gradient.new()
	aparecer.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	aparecer.colors = PackedColorArray([transparente, color_humo, transparente])
	color_ramp = aparecer
	var crecer := Curve.new()
	crecer.add_point(Vector2(0.0, 0.3))
	crecer.add_point(Vector2(1.0, 1.0))
	scale_amount_curve = crecer
	restart()
