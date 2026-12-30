shader_type spatial;
// Soldados modelados en Blender: el color va en los vértices y la segunda UV dice de qué es cada trozo
// (TIPOS en modelar_soldado.py). La primera UV va en metros. Las texturas solo ponen el tejido y el grano.

uniform sampler2D tela_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tela_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float fuerza_tejido : hint_range(0.0, 1.0) = 0.5;
uniform float fuerza_relieve : hint_range(0.0, 2.0) = 0.6;
/// Multiplica el color del paño, para distinguir a unos soldados de otros.
instance uniform vec3 tinte = vec3(1.0);

varying flat float tipo;

void vertex() {
	tipo = UV2.x;
}

void fragment() {
	vec3 color = COLOR.rgb;
	if (tipo < 0.5 || (tipo > 3.5 && tipo < 4.5)) {
		// Paño de lana, o lona, que no se tiñe: la arpillera, muy reducida, hace de trama. Se divide por su media.
		float trama = dot(texture(tela_color, UV * 9.0).rgb, vec3(0.33)) / 0.197;
		color *= (tipo < 0.5 ? tinte : vec3(1.0)) * mix(1.0, trama, fuerza_tejido);
		NORMAL_MAP = mix(texture(tela_normal, UV * 9.0).rgb, texture(relieve, UV * 4.0).rgb, 0.5);
		NORMAL_MAP_DEPTH = fuerza_relieve;
		ROUGHNESS = 0.97;
		SPECULAR = 0.2;
	} else if (tipo < 1.5) {
		NORMAL_MAP = texture(relieve, UV * 14.0).rgb;
		NORMAL_MAP_DEPTH = fuerza_relieve * 0.5;
		ROUGHNESS = 0.6;
		SPECULAR = 0.4;
	} else if (tipo < 2.5) {
		NORMAL_MAP = texture(relieve, UV * 20.0).rgb;
		NORMAL_MAP_DEPTH = fuerza_relieve * 0.25;
		ROUGHNESS = 0.62;
		SPECULAR = 0.35;
	} else if (tipo > 4.5) {
		// Visores de la careta.
		ROUGHNESS = 0.08;
		SPECULAR = 0.7;
	} else {
		NORMAL_MAP = texture(relieve, UV * 9.0).rgb;
		NORMAL_MAP_DEPTH = fuerza_relieve * 0.3;
		ROUGHNESS = 0.55;
		METALLIC = 0.15;
	}
	ALBEDO = color;
}
