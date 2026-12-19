shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Procedural dragon scales: overlapping scale rows, belly plates, rim light and glowing veins.

#include "res://shaders/sway.gdshaderinc"
#include "res://shaders/noise.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.6, 0.2, 0.1);
uniform vec3 back_color : source_color = vec3(0.3, 0.1, 0.05);
uniform vec3 belly_color : source_color = vec3(0.9, 0.7, 0.4);
uniform vec3 accent_color : source_color = vec3(1.0, 0.5, 0.1);
uniform float glow_veins = 0.0;
uniform float rim_strength = 0.35;
uniform float scales_around = 22.0;
uniform float scales_along = 7.0;
uniform float glossiness = 0.6;
uniform float hit_flash = 0.0;

varying vec3 obj_n;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	obj_n = NORMAL;
	VERTEX = dragon_sway(VERTEX, NORMAL);
}

void fragment() {
	// Fish-scale rows: each scale hangs from the top-center of its cell.
	vec2 suv = vec2(UV.x * scales_around, UV.y * scales_along);
	suv.x += mod(floor(suv.y), 2.0) * 0.5;
	vec2 cell = floor(suv);
	vec2 f = fract(suv);
	vec2 q = (f - vec2(0.5, 0.05)) * vec2(1.0, 0.85);
	float d = length(q);
	float scale_mask = smoothstep(0.78, 0.6, d);
	float rnd = hash(cell);
	float shade = mix(1.08, 0.72, smoothstep(0.1, 0.75, d));

	float belly = smoothstep(-0.05, -0.55, obj_n.y);
	float top = smoothstep(0.2, 0.9, obj_n.y);
	vec3 col = mix(base_color, back_color, top * 0.85);
	col *= 0.9 + rnd * 0.2;
	col *= shade * mix(0.7, 1.0, scale_mask);

	float band = smoothstep(0.0, 0.15, fract(UV.y * scales_along * 0.45));
	vec3 belly_col = belly_color * mix(0.6, 1.0, band);
	col = mix(col, belly_col, belly);

	// Lava/energy veins: thin noise cracks across the hide.
	float crack = smoothstep(0.035, 0.0, abs(n_fbm(vec2(UV.x * 7.0, UV.y * 2.2)) - 0.5));

	vec2 nrm = q * 1.4;
	nrm = mix(nrm, vec2(0.0, (1.0 - band) * 0.7), belly);
	NORMAL_MAP = normalize(vec3(nrm.x, -nrm.y, 1.0)) * 0.5 + 0.5;

	ALBEDO = mix(col * (1.0 - crack * glow_veins * 0.6), vec3(1.0, 0.15, 0.1), hit_flash * 0.7);
	ROUGHNESS = mix(0.8, 1.0 - glossiness, (1.0 - d) * (1.0 - belly));
	METALLIC = 0.2;
	SPECULAR = 0.6;
	AO = shade;

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 emit = accent_color * fres * rim_strength;
	emit += accent_color * crack * glow_veins * 2.0 * (0.7 + 0.3 * sin(TIME * 2.5 + UV.y * 3.0)) * (1.0 - belly);
	emit += vec3(1.0, 0.2, 0.1) * hit_flash * 0.9;
	EMISSION = emit;
}
