shader_type spatial;
// Agua embarrada de los cráteres: superficie plana que refleja la escena.
#include "res://materiales/reflejo.gdshaderinc"

uniform vec3 tono : source_color = vec3(0.16, 0.14, 0.11);

varying vec3 punto;

void vertex() {
	punto = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 superficie = normal_agua(punto);
	NORMAL = normalize((VIEW_MATRIX * vec4(superficie, 0.0)).xyz);
	ALBEDO = tono;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	if (con_reflejo) {
		RADIANCE = vec4(leer_reflejo(punto, superficie, CAMERA_POSITION_WORLD, VIEW_MATRIX, PROJECTION_MATRIX), 1.0);
	}
}
