// Agua de charcos y cráteres: ondas e imagen de la cámara espejo. Los datos los pone
// scripts/reflejo.gd.

const int ONDAS = 8;

uniform sampler2D imagen_reflejo : repeat_disable, filter_linear;
uniform sampler2D dibujo_ondas : hint_normal, repeat_enable, filter_linear_mipmap;
uniform bool con_reflejo = false;
/// Movimiento continuo del agua. Con 0, un espejo quieto.
uniform float ondulacion : hint_range(0.0, 1.0) = 0.35;
/// Últimos impactos: x y z del punto, momento y fuerza.
uniform vec4 impactos[ONDAS];
global uniform float altura_reflejo;
/// Segundos de partida; se para con ella.
global uniform float reloj_agua;

/// Normal del agua en «p», en el mundo.
vec3 normal_agua(vec3 p) {
	// Dos dibujos que se cruzan despacio. El desvío de nivel quita el detalle fino del ruido.
	vec2 a = texture(dibujo_ondas, p.xz * 0.45 + reloj_agua * vec2(0.035, 0.02), 2.0).xy * 2.0 - 1.0;
	vec2 b = texture(dibujo_ondas, p.zx * 0.6 - reloj_agua * vec2(0.025, 0.04), 2.0).xy * 2.0 - 1.0;
	vec2 pendiente = (a + b.yx) * 0.1 * ondulacion;
	// Anillos que se abren desde cada impacto.
	for (int i = 0; i < ONDAS; i++) {
		float edad = reloj_agua - impactos[i].z;
		if (impactos[i].w <= 0.0 || edad < 0.0 || edad > 2.5) {
			continue;
		}
		vec2 desde = p.xz - impactos[i].xy;
		float distancia = max(length(desde), 0.01);
		float frente = distancia - edad * 0.8;
		float ancho = 0.08 + edad * 0.07;
		float fuerza = impactos[i].w * exp(-edad * 1.3) * exp(-frente * frente / (ancho * ancho));
		pendiente += desde / distancia * sin(frente * 42.0) * fuerza * 0.5;
	}
	return normalize(vec3(-pendiente.x, 1.0, -pendiente.y));
}

/// Color reflejado en «p», un punto del agua en el mundo con normal «n».
vec3 leer_reflejo(vec3 p, vec3 n, vec3 ojo, mat4 vista, mat4 proyeccion) {
	// Si el charco no está a la altura del espejo, la imagen se desplaza. Se corrige suponiendo
	// que lo reflejado está a unos metros; cuanto más lejos esté, menos importa.
	const float DISTANCIA = 8.0;
	vec3 rayo = reflect(normalize(p - ojo), n);
	vec3 q = p + vec3(rayo.x, -max(rayo.y, 0.02), rayo.z) * DISTANCIA;
	q.y += 2.0 * (altura_reflejo - p.y);
	vec4 pantalla = proyeccion * (vista * vec4(q, 1.0));
	vec2 uv = pantalla.xy / pantalla.w * 0.5 + 0.5;
	return texture(imagen_reflejo, vec2(1.0 - uv.x, uv.y)).rgb;
}
