shader_type spatial;
// Muros, sacos, madera y piedras: color propio de cada copia, manchas de humedad y barro en la base.
// INSTANCE_CUSTOM.x es la altura de la copia sobre el suelo (la escribe Formas.lote).

uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform vec3 tono_barro : source_color = vec3(0.38, 0.335, 0.26);
/// Altura media, en metros, hasta la que llega el barro.
uniform float altura_barro : hint_range(0.0, 2.0) = 0.45;
uniform float suciedad : hint_range(0.0, 1.0) = 0.6;

varying vec3 punto;
varying vec3 normal_mundo;
varying float altura;

void vertex() {
	punto = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	altura = INSTANCE_CUSTOM.x + punto.y - MODEL_MATRIX[3].y;
}

float leer(vec3 p, vec3 pesos) {
	return texture(manchas, p.zy).r * pesos.x + texture(manchas, p.xz).r * pesos.y + texture(manchas, p.xy).r * pesos.z;
}

void fragment() {
	vec3 pesos = pow(abs(normalize(normal_mundo)), vec3(4.0));
	pesos /= pesos.x + pesos.y + pesos.z;
	float grande = leer(punto * 0.23, pesos);
	float fino = leer(punto * 1.3, pesos);
	// Estirada en vertical: chorretones de lluvia.
	float chorro = leer(punto * vec3(1.1, 0.12, 1.1), pesos) * (1.0 - pesos.y) + 0.5 * pesos.y;

	vec3 color = pow(COLOR.rgb, vec3(2.2));
	color *= mix(1.0, mix(0.6, 1.3, fino), 0.7);
	float mancha = smoothstep(0.5, 0.72, grande * 0.5 + chorro * 0.5 + (fino - 0.5) * 0.3);
	color *= 1.0 - mancha * suciedad;

	float limite = altura_barro * (0.4 + grande * 1.2) + (fino - 0.5) * 0.35;
	float barro = smoothstep(limite + 0.12, limite - 0.12, altura);
	color = mix(color, tono_barro * mix(0.45, 0.85, fino), barro * 0.9);

	ALBEDO = color;
	ROUGHNESS = mix(mix(0.95, 0.7, mancha), 0.6, barro);
	SPECULAR = 0.3;
}
