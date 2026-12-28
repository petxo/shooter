// Proyecta un material de texturas PBR sobre las tres caras de una pieza, sin necesidad de UV.
// La V de la textura (la veta de la madera) sigue el eje Y de «p».

/// Las caras que apenas se ven no se leen: en una caja solo cuenta una de las tres.
const float PESO_MINIMO = 0.02;

/// «detalle» es el color; «bulto», lo que se inclina la normal; «arm», oclusión, rugosidad y metal.
void leer_material(sampler2D colores, sampler2D normales, sampler2D arms, vec3 p, vec3 pesos,
		out vec3 detalle, out vec3 bulto, out vec3 arm) {
	detalle = vec3(0.0);
	bulto = vec3(0.0);
	arm = vec3(0.0);
	float total = 0.0;
	if (pesos.x > PESO_MINIMO) {
		vec2 m = texture(normales, p.zy).xy * 2.0 - 1.0;
		detalle += texture(colores, p.zy).rgb * pesos.x;
		arm += texture(arms, p.zy).rgb * pesos.x;
		bulto += vec3(0.0, -m.y, m.x) * pesos.x;
		total += pesos.x;
	}
	if (pesos.y > PESO_MINIMO) {
		vec2 m = texture(normales, p.xz).xy * 2.0 - 1.0;
		detalle += texture(colores, p.xz).rgb * pesos.y;
		arm += texture(arms, p.xz).rgb * pesos.y;
		bulto += vec3(m.x, 0.0, -m.y) * pesos.y;
		total += pesos.y;
	}
	if (pesos.z > PESO_MINIMO) {
		vec2 m = texture(normales, p.xy).xy * 2.0 - 1.0;
		detalle += texture(colores, p.xy).rgb * pesos.z;
		arm += texture(arms, p.xy).rgb * pesos.z;
		bulto += vec3(m.x, -m.y, 0.0) * pesos.z;
		total += pesos.z;
	}
	detalle /= total;
	arm /= total;
}
