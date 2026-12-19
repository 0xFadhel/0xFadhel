// Shared vertex animation for dragon bodies: tail sway and breathing.
uniform float sway = 1.0;
uniform float time_offset = 0.0;

vec3 dragon_sway(vec3 v, vec3 n) {
	float tail = smoothstep(0.5, 3.5, v.z);
	float t = TIME * 1.7 + time_offset;
	v.x += sin(t - v.z * 1.4) * tail * tail * 0.45 * sway;
	v.y += cos(t * 0.7 - v.z) * tail * tail * 0.08 * sway;
	float chest = 1.0 - smoothstep(0.0, 1.2, abs(v.z + 0.1));
	v += n * sin(TIME * 2.4 + time_offset) * 0.02 * chest * sway;
	return v;
}
