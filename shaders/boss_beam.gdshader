// A boss's beam (boss_beam.gd). kind 0: the beam itself (a tube, UV.y along it), 1: the line it burns into
// the ground (UV.x across), 2: the faint curtain of light under it, 3: the warning line before it comes.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 col : source_color = vec4(1.0, 0.3, 0.15, 1.0);
uniform int kind = 0;
uniform float power = 1.0;
uniform float fill = 0.0;
uniform float len = 20.0;

float rnd(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float wave(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rnd(i), rnd(i + vec2(1, 0)), f.x), mix(rnd(i + vec2(0, 1)), rnd(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float a = 0.0;
	vec3 c = col.rgb;
	if (kind == 0) {
		float face = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
		float n = wave(vec2(UV.x * 8.0, UV.y * len * 0.8 - TIME * 26.0));
		float core = smoothstep(0.8, 0.98, face + (n - 0.5) * 0.3);
		a = pow(face, 1.3) * (0.45 + 0.7 * n) + core * 0.7;
		c = mix(c, vec3(1.0), core * 0.6);
	} else if (kind == 1) {
		float x = abs(UV.x - 0.5) * 2.0;
		float n = wave(vec2(UV.x * 5.0, UV.y * len * 1.6 - TIME * 5.0));
		a = smoothstep(1.0, 0.1, x) * (0.35 + 0.75 * n) + smoothstep(0.28, 0.0, x) * 1.2;
		c = mix(c, vec3(1.0), smoothstep(0.25, 0.0, x) * 0.6);
	} else if (kind == 2) {
		a = 0.16 * (0.5 + 0.8 * wave(vec2(UV.x * len * 0.9 - TIME * 3.0, UV.y * 3.0 + TIME * 2.0)));
	} else {
		float x = abs(UV.x - 0.5) * 2.0;
		float edge = smoothstep(0.78, 0.9, x) * step(x, 0.98);
		a = edge * 0.9 + step(x, fill) * 0.3 * (0.8 + 0.2 * sin(TIME * 30.0));
		c = vec3(1.0, 0.2, 0.06);
	}
	ALBEDO = c * a * power;
}
