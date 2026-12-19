shader_type spatial;
// Craggy rock for the floating island underside, lit from below by lava.

#include "res://shaders/noise.gdshaderinc"

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = n_fbm(vec2(atan(VERTEX.x, VERTEX.z) * 3.0, VERTEX.y * 0.8));
	VERTEX += NORMAL * (n - 0.5) * 1.6;
}

void fragment() {
	float n = n_fbm(wp.xz * 0.7 + wp.y * 0.5);
	ALBEDO = mix(vec3(0.08, 0.06, 0.06), vec3(0.22, 0.17, 0.15), n);
	ROUGHNESS = 0.95;
	float glow = smoothstep(-2.0, -6.0, wp.y);
	EMISSION = vec3(1.0, 0.3, 0.05) * glow * 0.6 * n;
}
