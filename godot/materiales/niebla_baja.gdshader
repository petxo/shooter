shader_type fog;
// Bancos de niebla pegados al suelo que el viento arrastra despacio. Se posan en la trinchera y los
// cráteres y se aclaran a la altura de los ojos, para no esconder a quien está de pie.

uniform sampler3D ruido : repeat_enable, filter_linear;
uniform float densidad : hint_range(0.0, 0.5) = 0.17;
/// Metros en los que la niebla se queda en un tercio.
uniform float altura : hint_range(0.1, 5.0) = 0.55;
/// 0, capa uniforme; 1, bancos sueltos con claros.
uniform float claros : hint_range(0.0, 1.0) = 0.8;
uniform vec3 viento = vec3(0.35, 0.0, 0.12);
uniform vec3 color : source_color = vec3(0.82, 0.82, 0.82);

void fog() {
	vec3 p = WORLD_POSITION - viento * TIME;
	float bancos = texture(ruido, p * vec3(0.045, 0.12, 0.045)).r * 0.7 + texture(ruido, p * vec3(0.13, 0.3, 0.13) + 0.4).r * 0.3;
	bancos = mix(0.5, smoothstep(0.42, 0.66, bancos), claros);
	// Se apaga hacia los bordes del volumen para que no se vea dónde acaba.
	vec3 borde = smoothstep(vec3(0.0), vec3(0.12, 0.05, 0.12), 0.5 - abs(UVW - 0.5));
	DENSITY = densidad * bancos * exp(-max(WORLD_POSITION.y, 0.0) / altura) * borde.x * borde.y * borde.z;
	ALBEDO = color;
}
