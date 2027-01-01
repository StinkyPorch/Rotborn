// The spore ray (tools/blender/enemy_rigs.py ray, 2027-01-01). A toadstool's cap on top, dark and velvety with pale warts
// that thin out towards the rim, and its gills underneath; light comes through the thin outer wing.
// UV: metres from above (x / 4 + .5), UV2.x how far out on the wing. COLOR: r underside, g glow of the sting, b eyes.
shader_type spatial;

uniform sampler2D tex : filter_linear_mipmap, repeat_enable;   // textures/boss_detail.png: a pores
uniform vec4 tint = vec4(1.0);
uniform vec3 deep : source_color = vec3(0.115, 0.165, 0.225);
uniform vec3 skin : source_color = vec3(0.20, 0.30, 0.36);
uniform vec3 rim_col : source_color = vec3(0.56, 0.47, 0.36);
uniform vec3 wart : source_color = vec3(0.80, 0.72, 0.58);
uniform vec3 belly : source_color = vec3(0.62, 0.53, 0.43);
uniform vec3 sting : source_color = vec3(1.0, 0.55, 0.18);

#include "res://shaders/foe_light.gdshaderinc"

vec2 h2(vec2 p) { p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }

void fragment() {
	vec2 at = (UV - 0.5) * 4.0;
	float out_ = UV2.x;
	float grain = texture(tex, at * 1.6).a;
	float fine = texture(tex, at.yx * 5.0).a;
	// the cap
	vec3 c = mix(deep, skin, smoothstep(0.05, 0.75, out_ + 0.25 * (grain - 0.5)));
	c *= 0.82 + 0.36 * grain;
	float streak = 0.5 + 0.5 * sin(atan(at.x, at.y + 0.9) * 46.0 + grain * 2.5);   // fine lines running out to the rim
	c *= 1.0 - 0.20 * streak * smoothstep(0.15, 0.6, out_);
	c = mix(c, rim_col, smoothstep(0.72, 1.0, out_ + 0.10 * (fine - 0.5)) * 0.75);
	// warts: one to a cell, bigger near the middle
	vec2 g = vec2(abs(at.x), at.y) * 6.5;
	float d = 9.0; float size = 0.0;
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
		vec2 cell = floor(g) + vec2(float(i), float(j)); vec2 h = h2(cell);
		float r = mix(0.34, 0.10, smoothstep(0.8, 6.5, cell.x)) * step(0.42, h.y) * (0.6 + 0.6 * h.x);
		float q = length(g - cell - 0.25 - 0.5 * h) - r;
		if (q < d) { d = q; size = r; }
	}
	float spot = smoothstep(0.07, -0.05, d + 0.05 * (fine - 0.5)) * smoothstep(-0.50, -0.40, at.y) * step(0.06, size) * smoothstep(0.92, 0.7, out_) * (1.0 - smoothstep(0.50, 0.62, at.y));
	c *= 1.0 - 0.35 * smoothstep(0.16, 0.0, d) * (1.0 - spot) * step(0.06, size);
	c = mix(c, wart * (0.75 + 0.4 * fine), spot * 0.9);
	// its tail is the stem
	float stem = smoothstep(0.50, 0.66, at.y) * (1.0 - smoothstep(0.02, 0.10, out_));
	c = mix(c, mix(deep * 1.3, belly * 0.55, smoothstep(0.6, 1.5, at.y)) * (0.7 + 0.6 * grain) * (0.8 + 0.2 * sin(at.y * 60.0)), stem);
	// the gills
	vec2 from = vec2(at.x, at.y + 0.05);
	float ray_ = abs(fract(atan(from.x, from.y) * 14.0 / 6.2832 * 4.0) - 0.5) * 2.0;
	float gill = smoothstep(0.15, 0.85, ray_) * smoothstep(0.16, 0.34, length(from));
	vec3 b = belly * (0.55 + 0.45 * ray_) * (0.85 + 0.3 * grain);
	b = mix(b, belly * 1.05, 1.0 - smoothstep(0.16, 0.34, length(from)));
	float mouth = smoothstep(0.02, -0.01, abs(at.y + 0.50 + at.x * at.x * 1.2) - 0.014) * step(abs(at.x), 0.17);
	b *= 1.0 - 0.8 * mouth;
	c = mix(c, b, COLOR.r);
	c *= 1.0 - 0.25 * gill * COLOR.r * 0.5;
	// eyes: black, wet, a pale ring
	c = mix(c, vec3(0.010, 0.010, 0.014), COLOR.b);
	c *= tint.rgb;
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(c, sting * vec3(0.55, 0.40, 0.30) * (0.6 + 0.6 * grain), COLOR.g);
	EMISSION = bounce(c, l, NORMAL, VIEW, VIEW_MATRIX, vec3(0.55, 0.62, 0.62), 0.5) + c * smoothstep(0.35, 0.95, out_) * 0.16
		+ sting * COLOR.g * (0.30 + 0.55 * f) * (0.55 + 0.7 * fine);
	ROUGHNESS = mix(mix(0.72, 0.5, spot), 0.08, COLOR.b);
	SPECULAR = 0.45;
}
