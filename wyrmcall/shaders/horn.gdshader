shader_type spatial;
render_mode cull_back;
// Horns, claws and back spikes: ivory/crystal gradient toward the tip, sways with the body.

#include "res://shaders/sway.gdshaderinc"

uniform vec3 root_color : source_color = vec3(0.35, 0.3, 0.25);
uniform vec3 tip_color : source_color = vec3(0.95, 0.9, 0.8);
uniform vec3 glow_color : source_color = vec3(0.5, 0.9, 1.0);
uniform float glow = 0.0;
uniform float tip_length = 0.5;
uniform float hit_flash = 0.0;

void vertex() {
	VERTEX = dragon_sway(VERTEX, NORMAL);
}

void fragment() {
	float t = clamp(UV.y / tip_length, 0.0, 1.0);
	float rings = 0.9 + 0.1 * sin(UV.y * 60.0);
	ALBEDO = mix(mix(root_color, tip_color, t) * rings, vec3(1.0, 0.15, 0.1), hit_flash * 0.7);
	ROUGHNESS = mix(0.6, 0.2, t);
	SPECULAR = 0.7;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = glow_color * glow * (0.4 + t + fres) + vec3(1.0, 0.2, 0.1) * hit_flash * 0.8;
}
