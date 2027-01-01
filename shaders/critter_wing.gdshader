// Moth wings (2026-12-28, drawn anew 2027-01-01): a thin skin thick with powdery scales, light coming through it, raised
// veins, two dark wavy bands, an eyespot and a pale fringe. Everything is laid out by the wing itself (enemy_rigs.py moth):
// UV.x from its back edge to its front edge, UV.y from the root to the rim; COLOR.b 1 front wing, 0 hind wing.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex : filter_linear_mipmap, repeat_enable;   // textures/boss_detail.png: a pores
uniform vec4 tint = vec4(1.0);
uniform vec3 inner : source_color = vec3(0.24, 0.11, 0.33);
uniform vec3 outer : source_color = vec3(0.64, 0.31, 0.35);
uniform vec4 rims : source_color = vec4(0.90, 0.76, 0.58, 1.0);   // the fringe and the ring of the eyespot
uniform float own_light = 0.10;

void fragment() {
	float u = UV.x;
	float t = UV.y;
	float front = step(0.5, COLOR.b);
	vec2 at = vec2(COLOR.r * 1.1, COLOR.g * 1.8);             // metres on the wing
	float scale = texture(tex, at * vec2(1.7, 1.7)).a;
	float fine = texture(tex, at.yx * 5.5).a;
	float near = smoothstep(16.0, 6.0, length(VERTEX));       // (no thin lines where they would only shimmer)
	float n = mix(7.0, 8.0, front);
	float v = abs(fract(u * n) - 0.5) / n * max(t, 0.05) * 1.9;   // metres from a vein
	float vein = smoothstep(0.011, 0.003, v) * mix(0.3, 1.0, near);
	float cell = abs(fract(t * 3.3 + 0.22 * cos(u * n * 6.2832)) - 0.5) / 3.3 * 0.9;
	vein = max(vein, 0.55 * near * smoothstep(0.007, 0.002, cell) * smoothstep(0.3, 0.42, t) * smoothstep(0.86, 0.8, t));
	float wave = 0.022 * cos(u * n * 6.2832) + 0.05 * (scale - 0.5);
	vec3 c = mix(inner, outer, smoothstep(0.25, 0.85, t + wave * 1.5));
	c = mix(c, outer * 1.25 + 0.03, 0.55 * smoothstep(0.10, 0.03, abs(t + wave - 0.66)));
	c *= 1.0 - 0.62 * smoothstep(0.045, 0.015, abs(t + wave - 0.56)) - 0.55 * smoothstep(0.05, 0.02, abs(t + wave - 0.80));
	c = mix(c, inner * 0.55, smoothstep(0.84, 0.92, t + wave));
	c = mix(c, rims.rgb * 0.75, smoothstep(0.945, 0.975, t + 0.05 * (fine - 0.5)) * 0.85);
	// the eyespot: soft rings, none of them quite round
	vec2 e = vec2((u - mix(0.47, 0.60, front)) * mix(0.95, 1.05, front), (t - 0.66) * mix(0.62, 0.78, front));
	float d = length(e) * (1.0 + 0.25 * (scale - 0.5) + 0.12 * sin(atan(e.y, e.x) * 3.0));
	c = mix(c, inner * 0.35, smoothstep(0.125, 0.095, d));
	c = mix(c, rims.rgb, smoothstep(0.090, 0.074, d) * 0.9);
	c = mix(c, outer * 0.55, smoothstep(0.066, 0.050, d));
	c = mix(c, vec3(0.012, 0.010, 0.016), smoothstep(0.044, 0.030, d));
	c = mix(c, rims.rgb * 1.1, smoothstep(0.014, 0.006, length(e - vec2(0.012, 0.014))) * near);
	c *= (0.62 + 0.42 * scale + 0.34 * fine) * (1.0 - 0.72 * vein) * tint.rgb;
	float f = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = c;
	EMISSION = c * own_light * (1.0 + 1.5 * f * f);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
}

void light() {
	float l = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * (clamp(l * 0.7 + 0.3, 0.0, 1.0) + 0.45 * clamp(-l, 0.0, 1.0));   // some of it comes through
}
