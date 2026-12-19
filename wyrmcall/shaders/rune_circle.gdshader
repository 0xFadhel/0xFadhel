shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Animated summoning circle: rotating rune ring and hexagram.

uniform vec3 color : source_color = vec3(0.3, 0.6, 1.0);
uniform float intensity = 1.0;
uniform float spin = 0.25;

float hash(float n) { return fract(sin(n * 91.3) * 43758.5453); }

float tri_line(float r, float a, float apothem) {
	float k = mod(a, 2.0944) - 1.0472;
	return smoothstep(0.018, 0.0, abs(r * cos(k) - apothem));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x);
	float t = TIME * spin;
	float rings = smoothstep(0.025, 0.0, abs(r - 0.95)) + smoothstep(0.015, 0.0, abs(r - 0.8)) + smoothstep(0.012, 0.0, abs(r - 0.5)) * 0.7;
	float seg = (a + t) * 28.0 / 6.28318;
	float id = floor(seg);
	float fs = fract(seg);
	float band = step(0.83, r) * step(r, 0.92);
	float rune = band * step(0.2, fs) * step(fs, 0.8) * step(0.3, hash(id)) * (0.5 + 0.5 * step(0.5, hash(id + 7.0)) * step(0.875, r));
	float a2 = a - t * 1.6;
	float star = max(tri_line(r, a2, 0.4), tri_line(r, a2 + 1.0472, 0.4)) * step(r, 0.81);
	float fill = smoothstep(1.0, 0.0, r) * 0.12;
	float pulse = 0.85 + 0.15 * sin(TIME * 2.0);
	ALBEDO = color * (rings + rune * 0.9 + star * 0.8 + fill) * intensity * pulse * 1.6;
}
