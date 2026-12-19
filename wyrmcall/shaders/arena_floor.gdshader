shader_type spatial;
// Stone tiles with glowing lava cracks.

#include "res://shaders/noise.gdshaderinc"

uniform vec3 stone_a : source_color = vec3(0.12, 0.105, 0.1);
uniform vec3 stone_b : source_color = vec3(0.3, 0.26, 0.23);
uniform vec3 lava : source_color = vec3(1.0, 0.32, 0.04);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	vec2 tile = p / 1.9;
	tile.x += mod(floor(tile.y), 2.0) * 0.5;
	vec2 f = fract(tile);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float grout = smoothstep(0.0, 0.04, edge);
	float n = n_fbm(p * 1.3);
	float rnd = n_hash(floor(tile));
	vec3 col = mix(stone_a, stone_b, n * 0.9 + rnd * 0.25);
	col *= mix(0.25, 1.0, grout);
	float crack = smoothstep(0.012, 0.0, abs(n_fbm(p * 0.32 + 3.1) - 0.5)) * smoothstep(0.35, 0.6, n_fbm(p * 0.15 + 7.0));
	float pulse = 0.6 + 0.4 * sin(TIME * 1.3 + p.x * 0.4 + p.y * 0.3);
	ALBEDO = col * (1.0 - crack * 0.9);
	ROUGHNESS = 0.8 - n * 0.25;
	NORMAL_MAP = normalize(vec3((n_noise(p * 4.0) - 0.5) * 0.8, (n_noise(p * 4.0 + 9.0) - 0.5) * 0.8, 1.0)) * 0.5 + 0.5;
	EMISSION = lava * crack * 2.2 * pulse;
}
