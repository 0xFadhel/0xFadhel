shader_type spatial;
// Flowing lava sea far below the arena.

#include "res://shaders/noise.gdshaderinc"

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wp.x * 0.3 + TIME) * 0.15 + cos(wp.z * 0.25 + TIME * 0.8) * 0.15;
}

void fragment() {
	vec2 p = wp.xz * 0.12;
	float n = n_fbm(p + vec2(TIME * 0.025, TIME * 0.015));
	float n2 = n_fbm(p * 2.2 - vec2(TIME * 0.04) + n * 1.5);
	float heat = smoothstep(0.35, 0.85, n2);
	vec3 col = mix(vec3(0.06, 0.015, 0.01), vec3(1.0, 0.28, 0.02), heat);
	col = mix(col, vec3(1.0, 0.75, 0.3), smoothstep(0.78, 0.95, n2));
	ALBEDO = col * 0.3;
	ROUGHNESS = mix(0.9, 0.3, heat);
	EMISSION = col * (0.15 + heat * 1.1);
}
