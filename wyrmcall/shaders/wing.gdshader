shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Wing membrane: radial veins from the wrist, translucent backlight, darker edges.

uniform vec3 membrane_color : source_color = vec3(0.5, 0.15, 0.1);
uniform vec3 vein_color : source_color = vec3(0.2, 0.05, 0.03);
uniform vec3 accent_color : source_color = vec3(1.0, 0.5, 0.1);
uniform float glow = 0.0;
uniform float hit_flash = 0.0;
uniform vec2 wrist = vec2(1.75, -0.15);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 p = lp.xz - wrist;
	float ang = atan(p.y, p.x);
	float r = length(p);
	float veins = smoothstep(0.88, 1.0, abs(sin(ang * 9.0 + r * 0.9)));
	float edge = smoothstep(1.6, 0.3, r);
	vec3 col = mix(membrane_color, vein_color, veins * 0.7);
	col *= 0.6 + 0.4 * edge;
	ALBEDO = mix(col, vec3(1.0, 0.15, 0.1), hit_flash * 0.7);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = membrane_color * 1.2 + accent_color * 0.2;
	EMISSION = accent_color * veins * glow + vec3(1.0, 0.2, 0.1) * hit_flash * 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
