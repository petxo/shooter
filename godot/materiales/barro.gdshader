shader_type spatial;
// Suelo de barro: seco y agrietado en lo alto, mojado en lo bajo y con charcos en los llanos.
// Es solo aspecto: no cambia la forma del terreno. El color de vértice lo escribe
// terreno.gd: rojo, cuánto se hunde; verde, si está más bajo que alrededor.

#include "res://materiales/reflejo.gdshaderinc"

uniform sampler2D textura_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D manchas : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grietas : repeat_enable, filter_linear_mipmap_anisotropic;

/// Texturas PBR: grumos, piedrecitas y huellas. Del color se usa solo el detalle.
uniform sampler2D detalle_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detalle_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detalle_arm : repeat_enable, filter_linear_mipmap_anisotropic;
/// El agua llena antes los huecos que los grumos.
uniform sampler2D detalle_altura : repeat_enable, filter_linear_mipmap;
/// Cuánto se nota el dibujo de color de las texturas.
uniform float fuerza_color : hint_range(0.0, 1.0) = 0.65;
/// Más alto, más zonas mojadas.
uniform float humedad : hint_range(0.0, 1.0) = 0.5;
/// Más alto, más charcos dentro de lo mojado.
uniform float charcos : hint_range(0.0, 1.0) = 0.5;
/// Relieve de cerca: grumos y hondura de las grietas.
uniform float fuerza_relieve : hint_range(0.0, 2.0) = 1.0;
uniform sampler2D rugosidad : repeat_enable, filter_linear_mipmap_anisotropic;
/// Diferencia entre zonas mates y con brillo. Con 0, brillo uniforme.
uniform float contraste_brillo : hint_range(0.0, 1.0) = 1.0;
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
	// El agua solo se queda en los sitios bajos y llanos. Terreno._agua_charco repite esta cuenta
	// para las salpicaduras: si cambia una, cambiar la otra.
	float nivel = mancha + (0.5 - charcos) * 0.3 + (0.5 - COLOR.g) * 0.3;
	nivel += (texture(detalle_altura, uv * 0.45).r - 0.645) * 0.12;
	float agua = smoothstep(0.43, 0.39, nivel) * smoothstep(0.3, 0.5, COLOR.g) * llano * mojado;

	vec3 color = texture(textura_color, uv * 0.17).rgb;
	color *= mix(0.8, 1.2, texture(textura_color, uv.yx * 0.047).g * 3.0);
	// Se mezclan dos escalas giradas según las manchas, para que no se vea la repetición.
	vec2 uv_a = uv * 0.45;
	vec2 uv_b = vec2(uv.y, -uv.x) * 0.29 + 0.4;
	float cual = smoothstep(0.42, 0.58, medio);
	vec3 detalle = mix(texture(detalle_color, uv_a).rgb, texture(detalle_color, uv_b).rgb, cual) / vec3(0.077, 0.0594, 0.0377);
	vec3 arm = mix(texture(detalle_arm, uv_a).rgb, texture(detalle_arm, uv_b).rgb, cual);
	color *= mix(vec3(1.0), detalle, fuerza_color);
	float seco = (1.0 - mojado) * smoothstep(0.47, 0.58, mancha) * (1.0 - hondo);
	float grieta = smoothstep(0.16, 0.0, texture(grietas, uv * 0.3).r) * seco;
	color = mix(color, vec3(dot(color, vec3(0.33))) * tono_seco * 3.4, seco * 0.7);
	color *= 1.0 - grieta * 0.55;
	color *= mix(1.0, 0.58, mojado) * mix(1.0, 0.7, hondo);
	color = mix(color, tono_agua, agua * 0.85);

	vec3 mapa = texture(relieve, uv * 0.17).xyz * 2.0 - 1.0;
	vec2 pendiente = vec2(mapa.x, -mapa.y) * mix(1.0, 0.6, mojado);
	// Los grumos que se ven de cerca. La segunda escala está girada, y con ella su inclinación.
	vec2 na = texture(detalle_normal, uv_a).xy * 2.0 - 1.0;
	vec2 nb = texture(detalle_normal, uv_b).xy * 2.0 - 1.0;
	pendiente += mix(vec2(na.x, -na.y), vec2(nb.y, nb.x), cual) * mix(1.0, 0.75, mojado) * fuerza_relieve;
	// Los bordes de las grietas se inclinan hacia dentro.
	if (grieta > 0.0) {
		const float PASO = 0.012;
		float aqui = texture(grietas, uv * 0.3).r;
		vec2 borde = vec2(texture(grietas, (uv + vec2(PASO, 0.0)) * 0.3).r, texture(grietas, (uv + vec2(0.0, PASO)) * 0.3).r) - aqui;
		pendiente -= clamp(borde * 12.0, -0.8, 0.8) * seco * fuerza_relieve;
	}
	vec3 fina = normalize(n + vec3(pendiente.x, 0.0, pendiente.y));
	vec3 superficie = agua > 0.01 ? normal_agua(punto) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(fina, superficie, agua), 0.0)).xyz);

	ALBEDO = color;
	// Dos escalas: rodales con más o menos agua y grumos.
	float mapa_brillo = texture(rugosidad, uv * 0.23).r * 0.6 + texture(rugosidad, uv.yx * 0.83 + 0.21).r * 0.4;
	mapa_brillo += (arm.g - 0.951) * 1.5;
	mapa_brillo = mix(0.72, mapa_brillo, contraste_brillo);
	float barro_mojado = clamp(0.42 + (mapa_brillo - 0.72) * 1.3, 0.16, 0.8);
	float barro_seco = clamp(0.95 + (mapa_brillo - 0.72) * 0.5, 0.7, 1.0);
	ROUGHNESS = mix(mix(barro_seco, barro_mojado, mojado), 0.06, agua);
	SPECULAR = mix(mix(0.3, 0.5, mojado), 0.7, agua);
	AO = mix(mix(1.0, arm.r, 0.8), 1.0, agua);
	AO_LIGHT_AFFECT = 0.35;
	if (con_reflejo && agua > 0.01) {
		RADIANCE = vec4(leer_reflejo(punto, superficie, CAMERA_POSITION_WORLD, VIEW_MATRIX, PROJECTION_MATRIX), agua);
	}
}
