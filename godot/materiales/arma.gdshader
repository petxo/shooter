shader_type spatial;
// Fusil en pantalla: texturas PBR y aristas gastadas. Las piezas son cajas alargadas hacia Z.

#include "res://materiales/triplanar.gdshaderinc"

uniform sampler2D colores : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normales : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arms : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tono : source_color = vec3(0.33, 0.2, 0.11);
/// Color medio de la textura, en luz lineal: se divide por él para quedarse solo con el detalle.
uniform vec3 media = vec3(1.0);
uniform float rugosidad_media = 1.0;
uniform float fuerza_color : hint_range(0.0, 1.0) = 0.8;
uniform float fuerza_relieve : hint_range(0.0, 3.0) = 1.0;
uniform float rugosidad : hint_range(0.0, 1.0) = 0.7;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform vec3 escala = vec3(3.0);
/// Con la veta de la textura en horizontal hay que girarla para que siga el arma.
uniform bool veta_horizontal = false;
uniform vec3 tono_gastado : source_color = vec3(0.5, 0.5, 0.5);
/// Ancho de la arista gastada, en metros.
uniform float ancho_gastado : hint_range(0.0, 0.02) = 0.002;

varying vec3 punto;
varying vec3 normal_pieza;
varying flat vec3 mitad;

void vertex() {
	punto = VERTEX;
	normal_pieza = NORMAL;
	mitad = abs(VERTEX);
	// Se dibuja delante de todo para no atravesar las paredes.
	Z_CLIP_SCALE = 0.2;
}

void fragment() {
	vec3 pesos = abs(normal_pieza);
	pesos /= pesos.x + pesos.y + pesos.z;
	// El eje largo del arma pasa a ser la Y del material.
	vec3 p = punto.xzy * escala;
	vec3 caras = pesos.xzy;
	vec3 detalle;
	vec3 bulto;
	vec3 arm;
	if (veta_horizontal) {
		// Se intercambian U y V en cada cara, y con ellas la inclinación.
		vec2 uv = caras.x > 0.5 ? p.yz : (caras.z > 0.5 ? p.yx : p.xz);
		vec2 m = texture(normales, uv).xy * 2.0 - 1.0;
		detalle = texture(colores, uv).rgb;
		arm = texture(arms, uv).rgb;
		bulto = caras.x > 0.5 ? vec3(0.0, m.x, -m.y) : (caras.z > 0.5 ? vec3(-m.y, m.x, 0.0) : vec3(m.x, 0.0, -m.y));
	} else {
		leer_material(colores, normales, arms, p, caras, detalle, bulto, arm);
	}
	bulto = bulto.xzy;

	vec3 color = tono * mix(vec3(1.0), detalle / media, fuerza_color);
	float brillo = rugosidad * mix(1.0, arm.g / rugosidad_media, 0.8);

	// Distancia a la arista más cercana de esta cara.
	vec3 falta = mitad - abs(punto) + step(0.5, pesos);
	float arista = min(falta.x, min(falta.y, falta.z));
	// A tramos: solo donde más se roza.
	float roce = 0.5 + 0.5 * sin(dot(punto, vec3(210.0, 170.0, 95.0)) + 2.0 * sin(punto.z * 41.0));
	float gastado = smoothstep(ancho_gastado * mix(0.3, 1.0, roce), 0.0, arista) * smoothstep(0.35, 0.9, roce) * 0.55;
	color = mix(color, tono_gastado, gastado);
	brillo = mix(brillo, rugosidad * 0.65, gastado);

	vec3 n = normalize(normal_pieza + bulto * fuerza_relieve);
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n, 0.0)).xyz);
	ALBEDO = color;
	ROUGHNESS = clamp(brillo, 0.25, 1.0);
	METALLIC = metal;
	AO = arm.r;
}
