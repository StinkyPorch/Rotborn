// Emily's robe (hero_model.gd _add_robe): purple at the top fading to night blue at the
// hem, scattered twinkling stars (more of them toward the hem), and gold trim at the
// neckline, waist and hem. UV.x goes once around the robe, UV.y from the top (0) to the hem (1).
shader_type spatial;
render_mode cull_disabled;

uniform vec3 top_col : source_color = vec3(0.4, 0.2, 0.62);
uniform vec3 bottom_col : source_color = vec3(0.07, 0.06, 0.2);
uniform vec3 trim_col : source_color = vec3(1.0, 0.78, 0.35);
uniform vec3 star_col : source_color = vec3(1.0, 0.86, 0.62);
uniform float waist_v = 0.24;
uniform float open_v = 0.3;   // the front opening starts here (its edges get trim too)
uniform float cells_around = 26.0;   // a whole number, so the stars line up at the seam
uniform float cells_down = 15.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 1 inside a band from a to b along v, with soft (anti-aliased) edges
float band(float v, float a, float b) {
	float e = fwidth(v) * 1.5;
	return smoothstep(a - e, a, v) * (1.0 - smoothstep(b, b + e, v));
}

void fragment() {
	float v = UV.y;
	vec3 col = mix(top_col, bottom_col, smoothstep(0.05, 1.0, v));

	// one star per cell at a random spot; a bright core with four thin rays
	vec2 g = vec2(UV.x * cells_around, v * cells_down);
	vec2 cell = floor(g);
	cell.x = mod(cell.x, cells_around);
	float h = hash(cell);
	vec2 d = fract(g) - 0.5 - (vec2(hash(cell + 7.3), hash(cell + 3.1)) - 0.5) * 0.5;
	float size = mix(0.18, 0.4, hash(cell + 1.7));
	float core = smoothstep(size * 0.3, 0.0, length(d));
	float rays = smoothstep(size * 0.1, 0.0, abs(d.x)) * smoothstep(size, 0.0, abs(d.y))
		+ smoothstep(size * 0.1, 0.0, abs(d.y)) * smoothstep(size, 0.0, abs(d.x));
	float star = clamp(core + rays * 0.6, 0.0, 1.0) * step(mix(0.8, 0.45, v), h);
	star *= 0.5 + 0.5 * sin(TIME * (1.2 + h * 2.5) + h * 40.0);   // twinkle

	float trim = band(v, -1.0, 0.03) + band(v, waist_v - 0.016, waist_v + 0.016)
		+ band(v, 0.915, 0.925) + band(v, 0.955, 2.0)
		+ step(open_v, v) * (band(UV.x, -1.0, 0.012) + band(UV.x, 0.988, 2.0));
	trim = clamp(trim, 0.0, 1.0);
	star *= 1.0 - trim;

	if (FRONT_FACING) {
		ALBEDO = mix(col, trim_col, trim);
		METALLIC = trim * 0.7;
		ROUGHNESS = mix(0.7, 0.3, trim);
		EMISSION = star_col * star * 2.2 + trim_col * trim * 0.15;
		RIM = 0.35;
		RIM_TINT = 0.6;
	} else {   // the inside: plain dark lining
		ALBEDO = bottom_col * 0.6;
		ROUGHNESS = 0.9;
		NORMAL = -NORMAL;
	}
}
