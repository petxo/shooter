shader_type spatial;
// Fusil en pantalla: texturas PBR y zonas gastadas por el uso. Las mallas las genera pieza_fusil.gd:
// UV en metros, con U a lo largo del arma; COLOR.r, desgaste; COLOR.g, luz que llega.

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
/// Repeticiones por metro, a lo largo del arma y alrededor.
uniform vec2 escala = vec2(3.0);
uniform vec3 tono_gastado : source_color = vec3(0.5, 0.5, 0.5);
uniform float desgaste : hint_range(0.0, 1.0) = 0.8;

varying vec3 punto;

void vertex() {
	punto = VERTEX;
	// Se dibuja delante de todo para no atravesar las paredes.
	Z_CLIP_SCALE = 0.2;
}

void fragment() {
	vec2 uv = UV * escala;
	vec3 arm = texture(arms, uv).rgb;
	vec3 color = tono * mix(vec3(1.0), texture(colores, uv).rgb / media, fuerza_color);
	float brillo = rugosidad * mix(1.0, arm.g / rugosidad_media, 0.8);

	// A tramos: solo donde más se roza.
	float roce = 0.5 + 0.5 * sin(dot(punto, vec3(210.0, 170.0, 95.0)) + 2.0 * sin(punto.z * 41.0));
	float gastado = smoothstep(0.3, 0.9, COLOR.r * mix(0.7, 1.3, roce)) * desgaste;
	color = mix(color, tono_gastado, gastado);
	brillo = mix(brillo, rugosidad * 0.7, gastado);

	ALBEDO = color * COLOR.g;
	ROUGHNESS = clamp(brillo, 0.25, 1.0);
	METALLIC = metal * COLOR.g;
	SPECULAR = 0.5 * COLOR.g;
	NORMAL_MAP = texture(normales, uv).xyz;
	NORMAL_MAP_DEPTH = fuerza_relieve;
	AO = arm.r * COLOR.g;
}
