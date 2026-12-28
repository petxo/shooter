shader_type spatial;
// Muros, sacos, madera y piedras: color propio de cada copia, manchas de humedad y barro en la base.
// INSTANCE_CUSTOM lo escribe Formas.lote: x, altura de la copia sobre el suelo; y, tipo de relieve
// (Formas.Relieve), que elige las texturas PBR. De ellas se toma solo el detalle: el color medio lo
// pone cada copia.

#include "res://materiales/triplanar.gdshaderinc"

uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform sampler2D piedra_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D piedra_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D piedra_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D madera_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D madera_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D madera_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tela_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tela_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tela_arm : repeat_enable, filter_linear_mipmap_anisotropic;
/// Cuánto se nota el dibujo de color de las texturas. Con 0, colores lisos.
uniform float fuerza_color : hint_range(0.0, 1.0) = 0.85;
/// Diferencia entre zonas mates y con brillo. Con 0, brillo uniforme.
uniform float contraste_brillo : hint_range(0.0, 1.0) = 1.0;
/// Cuánto se marcan la veta, la tela y los poros. Con 0, superficies lisas.
uniform float fuerza_relieve : hint_range(0.0, 2.0) = 1.0;
uniform vec3 tono_barro : source_color = vec3(0.38, 0.335, 0.26);
/// Altura media, en metros, hasta la que llega el barro.
uniform float altura_barro : hint_range(0.0, 2.0) = 0.45;
uniform float suciedad : hint_range(0.0, 1.0) = 0.6;

varying vec3 punto;
varying vec3 normal_mundo;
varying float altura;
// Posición y normal en metros sobre los ejes de la propia pieza, para que la veta gire con ella.
varying vec3 punto_pieza;
varying vec3 normal_pieza;
varying flat vec3 eje_x;
varying flat vec3 eje_y;
varying flat vec3 eje_z;
varying flat vec3 veta;
varying flat float tipo;

void vertex() {
	punto = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	altura = INSTANCE_CUSTOM.x + punto.y - MODEL_MATRIX[3].y;

	vec3 tamano = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	eje_x = MODEL_MATRIX[0].xyz / tamano.x;
	eje_y = MODEL_MATRIX[1].xyz / tamano.y;
	eje_z = MODEL_MATRIX[2].xyz / tamano.z;
	// Cada copia empieza en otro punto del dibujo, para que no se repita.
	punto_pieza = VERTEX * tamano + fract(MODEL_MATRIX[3].xyz * vec3(7.13, 5.71, 6.37)) * 9.0;
	normal_pieza = normalize(NORMAL / tamano);
	normal_mundo = eje_x * normal_pieza.x + eje_y * normal_pieza.y + eje_z * normal_pieza.z;
	// La veta sigue el lado más largo.
	float largo = max(tamano.x, max(tamano.y, tamano.z));
	veta = tamano.x == largo ? vec3(1.0, 0.0, 0.0) : (tamano.y == largo ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
	tipo = INSTANCE_CUSTOM.y;
}

float leer(vec3 p, vec3 pesos) {
	return texture(manchas, p.zy).r * pesos.x + texture(manchas, p.xz).r * pesos.y + texture(manchas, p.xy).r * pesos.z;
}

void fragment() {
	vec3 n = normalize(normal_pieza);
	vec3 caras = pow(abs(n), vec3(4.0));
	caras /= caras.x + caras.y + caras.z;
	vec3 detalle;
	vec3 bulto;
	vec3 arm;
	// Rugosidad media y brillo propio de cada material.
	float base;
	float reflejo;
	// Límite de brillo: la tela nunca destella, aunque esté mojada.
	float minimo;
	// Los números que dividen son la media de cada textura, en luz lineal: queda solo el detalle.
	if (tipo < 0.5) {
		// Piedra y ladrillo.
		leer_material(piedra_color, piedra_normal, piedra_arm, punto_pieza * 1.1, caras, detalle, bulto, arm);
		detalle /= vec3(0.162, 0.119, 0.082);
		arm.g /= 0.841;
		bulto *= 1.3;
		base = 0.86;
		reflejo = 0.35;
		minimo = 0.5;
	} else if (tipo < 1.5) {
		// Madera: el eje de la veta pasa a ser la Y, que es como está dibujada.
		vec3 p = veta.x > 0.5 ? punto_pieza.yxz : (veta.z > 0.5 ? punto_pieza.xzy : punto_pieza);
		vec3 c = veta.x > 0.5 ? caras.yxz : (veta.z > 0.5 ? caras.xzy : caras);
		leer_material(madera_color, madera_normal, madera_arm, p * 1.6, c, detalle, bulto, arm);
		bulto = veta.x > 0.5 ? bulto.yxz : (veta.z > 0.5 ? bulto.xzy : bulto);
		detalle /= vec3(0.154, 0.128, 0.1);
		arm.g /= 0.51;
		base = 0.74;
		reflejo = 0.5;
		minimo = 0.35;
	} else {
		// Arpillera.
		leer_material(tela_color, tela_normal, tela_arm, punto_pieza * 3.7, caras, detalle, bulto, arm);
		detalle /= vec3(0.284, 0.201, 0.106);
		arm.g /= 0.584;
		base = 1.0;
		reflejo = 0.25;
		minimo = 0.8;
	}

	vec3 pesos = pow(abs(normalize(normal_mundo)), vec3(4.0));
	pesos /= pesos.x + pesos.y + pesos.z;
	float grande = leer(punto * 0.23, pesos);
	float fino = leer(punto * 1.3, pesos);
	// Estirada en vertical: chorretones de lluvia.
	float chorro = leer(punto * vec3(1.1, 0.12, 1.1), pesos) * (1.0 - pesos.y) + 0.5 * pesos.y;

	vec3 color = pow(COLOR.rgb, vec3(2.2));
	color *= mix(vec3(1.0), detalle, fuerza_color);
	color *= mix(1.0, mix(0.7, 1.25, fino), 0.7);
	float mancha = smoothstep(0.5, 0.72, grande * 0.5 + chorro * 0.5 + (fino - 0.5) * 0.3);
	color *= 1.0 - mancha * suciedad;

	float limite = altura_barro * (0.4 + grande * 1.2) + (fino - 0.5) * 0.35;
	float barro = smoothstep(limite + 0.12, limite - 0.12, altura);
	color = mix(color, tono_barro * mix(0.45, 0.85, fino), barro * 0.9);

	// El barro pegado rellena el relieve.
	n = normalize(n + bulto * fuerza_relieve * mix(1.0, 0.5, barro));
	NORMAL = normalize((VIEW_MATRIX * vec4(eje_x * n.x + eje_y * n.y + eje_z * n.z, 0.0)).xyz);

	ALBEDO = color;
	// Lo húmedo y el barro pegado brillan más.
	ROUGHNESS = clamp(mix(base * mix(1.0, 0.65, mancha), 0.6, barro) * mix(1.0, arm.g, contraste_brillo), minimo, 1.0);
	SPECULAR = mix(reflejo, max(reflejo, 0.4), max(mancha, barro));
	AO = mix(1.0, arm.r, 0.8);
	AO_LIGHT_AFFECT = 0.35;
}
