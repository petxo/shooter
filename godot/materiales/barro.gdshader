shader_type spatial;
// Suelo de barro: seco y agrietado en lo alto, mojado en lo bajo y con charcos en los llanos.
// Es solo aspecto: no cambia la forma del terreno. El color de vértice lo escribe
// terreno.gd: rojo, cuánto se hunde; verde, si está más bajo que alrededor.

uniform sampler2D textura_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grietas : repeat_enable, filter_linear_mipmap_anisotropic;

/// Más alto, más zonas mojadas.
uniform float humedad : hint_range(0.0, 1.0) = 0.5;
/// Más alto, más charcos dentro de lo mojado.
uniform float charcos : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tono_seco : source_color = vec3(0.86, 0.8, 0.7);
uniform vec3 tono_agua : source_color = vec3(0.15, 0.13, 0.1);

varying vec3 punto;
varying vec3 normal_mundo;

void vertex() {
	punto = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = punto.xz;
	float hondo = COLOR.r;
	// Dos escalas que no encajan entre sí, para que no se vea la repetición.
	float grande = texture(manchas, uv * 0.031).r;
	float medio = texture(manchas, uv.yx * 0.113 + 0.37).r;
	float mancha = grande * 0.65 + medio * 0.35;

	vec3 n = normalize(normal_mundo);
	float llano = smoothstep(0.95, 0.995, n.y);
	float mojado = smoothstep(0.62, 0.42, mancha + (0.5 - humedad) * 0.5 - hondo * 0.3);
	// El agua solo se queda en los sitios bajos y llanos.
	float nivel = mancha + (0.5 - charcos) * 0.3 + (0.5 - COLOR.g) * 0.3;
	float agua = smoothstep(0.43, 0.39, nivel) * smoothstep(0.3, 0.5, COLOR.g) * llano * mojado;

	vec3 color = texture(textura_color, uv * 0.17).rgb;
	color *= mix(0.8, 1.2, texture(textura_color, uv.yx * 0.047).g * 3.0);
	float seco = (1.0 - mojado) * smoothstep(0.47, 0.58, mancha) * (1.0 - hondo);
	float grieta = smoothstep(0.16, 0.0, texture(grietas, uv * 0.3).r) * seco;
	color = mix(color, vec3(dot(color, vec3(0.33))) * tono_seco * 3.4, seco * 0.7);
	color *= 1.0 - grieta * 0.55;
	color *= mix(1.0, 0.58, mojado) * mix(1.0, 0.7, hondo);
	color = mix(color, tono_agua, agua * 0.85);

	vec3 mapa = texture(relieve, uv * 0.17).xyz * 2.0 - 1.0;
	vec3 fina = normalize(n + vec3(mapa.x, 0.0, -mapa.y) * mix(1.0, 0.6, mojado));
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(fina, vec3(0.0, 1.0, 0.0), agua), 0.0)).xyz);

	ALBEDO = color;
	ROUGHNESS = mix(mix(0.95, 0.42, mojado), 0.06, agua);
	SPECULAR = mix(0.3, 0.7, agua);
}
