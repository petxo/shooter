shader_type spatial;
// Muros, sacos, madera y piedras: color propio de cada copia, manchas de humedad y barro en la base.
// INSTANCE_CUSTOM lo escribe Formas.lote: x, altura de la copia sobre el suelo; y, tipo de relieve
// (Formas.Relieve). El relieve es un mapa de normales: solo cambia cómo le da la luz.

uniform sampler2D manchas : repeat_enable, filter_linear_mipmap;
uniform sampler2D relieve : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
/// Mismo dibujo que el relieve: 1 en los huecos, mates; menos en lo que sobresale, gastado.
uniform sampler2D rugosidad : repeat_enable, filter_linear_mipmap_anisotropic;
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

/// Inclinación que da el mapa de normales en las tres caras. «escala» estira el dibujo por ejes.
vec3 inclinar(vec3 p, vec3 escala, vec3 pesos) {
	p *= escala;
	vec2 x = texture(relieve, p.zy).xy * 2.0 - 1.0;
	vec2 y = texture(relieve, p.xz).xy * 2.0 - 1.0;
	vec2 z = texture(relieve, p.xy).xy * 2.0 - 1.0;
	// Donde el dibujo está estirado, la pendiente es menor.
	vec3 suave = escala / max(escala.x, max(escala.y, escala.z));
	return (vec3(0.0, -x.y, x.x) * pesos.x + vec3(y.x, 0.0, -y.y) * pesos.y + vec3(z.x, -z.y, 0.0) * pesos.z) * suave;
}

float leer_rugosidad(vec3 p, vec3 pesos) {
	return texture(rugosidad, p.zy).r * pesos.x + texture(rugosidad, p.xz).r * pesos.y + texture(rugosidad, p.xy).r * pesos.z;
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

	vec3 n = normalize(normal_pieza);
	vec3 caras = pow(abs(n), vec3(4.0));
	caras /= caras.x + caras.y + caras.z;
	vec3 bulto;
	// Rugosidad sin mapa y brillo propio de cada material.
	float base;
	float reflejo;
	// Límite de brillo: la tela nunca destella, aunque esté mojada.
	float minimo;
	vec3 escala;
	if (tipo < 0.5) {
		// Piedra y ladrillo: poros y desconchones.
		escala = vec3(2.5);
		bulto = inclinar(punto_pieza, escala, caras) * 0.9;
		base = 1.0;
		reflejo = 0.35;
		minimo = 0.5;
	} else if (tipo < 1.5) {
		// Madera: vetas largas.
		escala = mix(vec3(5.0), vec3(0.35), veta);
		bulto = inclinar(punto_pieza, escala, caras) * 1.1;
		base = 0.85;
		reflejo = 0.5;
		minimo = 0.35;
	} else {
		// Arpillera: hilos cruzados y arrugas.
		escala = vec3(0.8);
		base = 1.15;
		reflejo = 0.25;
		minimo = 0.8;
		bulto = inclinar(punto_pieza, vec3(18.0, 1.5, 18.0), caras) * 0.6
			+ inclinar(punto_pieza, vec3(1.5, 18.0, 1.5), caras) * 0.6
			+ inclinar(punto_pieza, escala, caras) * 0.35;
	}
	// El barro pegado rellena el relieve.
	n = normalize(n + bulto * fuerza_relieve * mix(1.0, 0.5, barro));
	NORMAL = normalize((VIEW_MATRIX * vec4(eje_x * n.x + eje_y * n.y + eje_z * n.z, 0.0)).xyz);

	ALBEDO = color;
	float mapa = mix(0.72, leer_rugosidad(punto_pieza * escala, caras), contraste_brillo);
	// Lo húmedo y el barro pegado brillan más.
	ROUGHNESS = clamp(mix(base * mix(1.0, 0.65, mancha), 0.7, barro) * mapa * 1.2, minimo, 1.0);
	SPECULAR = mix(reflejo, max(reflejo, 0.4), max(mancha, barro));
}
