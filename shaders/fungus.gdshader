// The Fungal Caverns models (models/caverns, made by tools/blender/cavern_kit.py), 2026-12-22.
// Vertex color = the model's own color with baked occlusion (sRGB numbers). UV.x = how much a
// spot glows, UV.y = how much it takes the tint (caps yes, stems and bark no). So one material per
// tint draws every mushroom, tree and ledge in that color.
shader_type spatial;

uniform vec3 tint : source_color = vec3(1.0);
uniform float tint_amount = 0.0;   // 0 = the model's own colors
uniform float glow = 0.25;
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;   // rock texture, used for grain only

uniform bool packed = false;   // merged meshes: tint, amount and glow come from UV2 (Gfx.pack_info)

varying vec3 wp;
varying vec3 wn;
varying float steep;
varying flat vec3 v_tint;
varying flat vec2 v_amt;   // tint amount, glow

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
vec3 unpack_tint(float v) {   // Gfx.pack: 0xRRGGBB as a number
	uint q = uint(v);   // (exact: adding 0.5 rounds up at this size and turned blue black)
	return vec3(float((q >> 16u) & 255u), float((q >> 8u) & 255u), float(q & 255u)) / 255.0;
}
void vertex() {
	if (COLOR.a < 0.995) {   // leaves and ferns nod in the draught (plants.glb: alpha = 1 minus how much)
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX += vec3(sin(TIME * 1.6 + at.x * 1.3 + at.z * 0.7), 0.35 * sin(TIME * 2.1 + at.x * 2.0), cos(TIME * 1.3 + at.z * 1.5)) * (1.0 - COLOR.a) * 0.06;
	}
	v_tint = packed ? to_linear(unpack_tint(UV2.x)) : tint;
	v_amt = packed ? vec2(fract(UV2.y) * 2.0, floor(UV2.y) * 0.01) : vec2(tint_amount, glow);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	steep = 1.0 - abs(wn.y);
}

void fragment() {
	// right in front of the camera it thins out instead of filling the screen (2027-01-01)
	if (-VERTEX.z < 2.6 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) > smoothstep(0.8, 2.6, -VERTEX.z)) { discard; }
	vec3 own = to_linear(COLOR.rgb);
	float k = clamp(UV.y, 0.0, 1.0) * v_amt.x;
	float lum = dot(own, vec3(0.3, 0.55, 0.15));
	vec3 tinted = v_tint * (lum * 1.7 + 0.02) + vec3(lum * 0.25);   // keeps the light and dark of the model
	vec3 col = mix(own, tinted, k);
	// a little life up close: fibres running down steep parts, mottling on the rest (2026-12-23)
	float bark = (1.0 - smoothstep(0.02, 0.12, k + UV.x)) * smoothstep(1.12, 1.45, own.r / max(own.b, 0.0001)) * step(own.g, own.r) * (1.0 - smoothstep(0.16, 0.34, lum));
	vec2 gu = steep > 0.55 ? vec2((wp.x + wp.z * 0.7) * 0.8, wp.y * 0.07) : wp.xz * 0.4;
	if (bark > 0.0) { gu = (abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy) * vec2(0.50, 0.20); }
	float grain = texture(detail, gu).g * 1.25;
	col *= 0.78 + 0.44 * grain;
	// bark (brown, no tint, no glow): cracked plates with real relief, moss creeping up from the ground, and the
	// cavern's light in the shade, so trunks and hollow logs are never flat black (2026-12-28)
	vec3 fill = vec3(0.0);
	if (bark > 0.01) {
		float plate = smoothstep(0.22, 0.72, grain);
		float moss = smoothstep(0.45, 0.85, grain * 0.6 + 0.55 * smoothstep(2.2, 0.0, wp.y) + 0.25 * wn.y) * smoothstep(-0.4, 0.2, wn.y + 0.2);
		float hole = 1.0 - smoothstep(0.001, 0.012, lum);   // (inside a hollow log, deep folds)
		vec3 wood = (own * 1.5 + vec3(0.030, 0.021, 0.014) * (1.0 + hole)) * mix(vec3(0.45, 0.42, 0.42), vec3(1.55, 1.50, 1.42), plate);
		wood = mix(wood, vec3(0.055, 0.095, 0.030) * (0.5 + plate), moss * (0.7 - 0.45 * hole));
		col = mix(col, wood, bark);
		// the plates stand out: the slope of their height, from its change across the screen
		vec3 vn = NORMAL;
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 r1 = cross(py, vn);
		vec3 r2 = cross(vn, px);
		float det = dot(px, r1);
		vec3 g3 = sign(det) * (dFdx(grain) * r1 + dFdy(grain) * r2) * 0.10 * bark * (1.0 - smoothstep(14.0, 30.0, -VERTEX.z));   // (far off: smooth, no shimmer)
		g3 *= min(1.0, 0.55 * abs(det) / max(length(g3), 1e-12));
		NORMAL = normalize(max(abs(det), 1e-12) * vn - g3);
		float edge = 1.0 - clamp(dot(vn, VIEW), 0.0, 1.0);
		edge *= edge * edge;
		fill = wood * vec3(0.55, 0.80, 0.78) * (0.42 + 0.9 * edge + 0.75 * hole) * bark;
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.55 + 0.35 * grain, 0.92, bark);
	SPECULAR = mix(0.35, 0.15, bark);
	float g = clamp(UV.x, 0.0, 1.0);
	// moss cushions (green, no tint, marked by their glow): clumps with light tips and dark gaps between
	float cushion = step(k, 0.001) * step(0.55, g) * step(own.r * 1.12, own.g) * step(own.b * 1.8, own.g);
	if (cushion > 0.0) {
		vec3 mw = pow(abs(wn), vec3(4.0));
		mw /= mw.x + mw.y + mw.z;
		vec2 mu = vec2(wn.x > 0.0 ? 0.0 : 0.37, 0.0);
		float big = texture(detail, wp.zy * 0.45 + mu).g * mw.x + texture(detail, wp.xz * 0.45).g * mw.y + texture(detail, wp.xy * 0.45).g * mw.z;
		float fine = texture(detail, wp.zy * 1.9).g * mw.x + texture(detail, wp.xz * 1.9).g * mw.y + texture(detail, wp.xy * 1.9).g * mw.z;
		float tuft = clamp((big * 0.55 + fine * 0.75) * 1.25 - 0.12, 0.0, 1.0);
		col = own * mix(vec3(0.22, 0.30, 0.34), vec3(2.1, 1.75, 1.2), smoothstep(0.30, 0.85, tuft));
		vec3 cn = NORMAL;   // (tufts stand out, as the bark's plates do)
		vec3 cx = dFdx(VERTEX);
		vec3 cy = dFdy(VERTEX);
		vec3 c1 = cross(cy, cn);
		vec3 c2 = cross(cn, cx);
		float cd = dot(cx, c1);
		vec3 cg = sign(cd) * (dFdx(tuft) * c1 + dFdy(tuft) * c2) * 0.16 * (1.0 - smoothstep(14.0, 34.0, -VERTEX.z));
		cg *= min(1.0, 0.7 * abs(cd) / max(length(cg), 1e-12));
		NORMAL = normalize(max(abs(cd), 1e-12) * cn - cg);
		ALBEDO = col;
		ROUGHNESS = 0.95;
	}
	// strongly glowing caps and puffs: lit flesh, deep colour in the middle, light through the thin edge, freckles.
	// (they were one flat white blob up close, 2026-12-28)
	float lit = k * smoothstep(1.2, 1.6, v_amt.y);
	if (lit > 0.0) {
		float thin = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		g *= mix(1.0, (0.20 + 0.42 * thin * thin) * (0.55 + 0.9 * lum), lit);
		ALBEDO = mix(col, v_tint * (0.10 + 0.55 * lum * lum) * (0.75 + 0.5 * grain) + vec3(0.05 * lum), lit);
	}
	EMISSION = mix(own, v_tint * (0.25 + lum), k) * g * v_amt.y * (0.75 + 0.5 * grain) + col * 0.035 + fill;   // (a trace of its own light: dead trees were black holes up close)
	RIM = 0.25;
	RIM_TINT = 0.6;
}
