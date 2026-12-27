// Skin of the big rigged bosses (tools/blender/boss_flesh.py, boss_rig.gd), 2026-12-26.
// Colour with occlusion in the vertices (sRGB). UV and UV2.x hold the spot it had at rest, so the relief sits on the skin
// and moves with it. UV2.y says what it is made of (whole number) and how much it glows (rest / 0.9):
//   0 skin, wood, horn, bone   relief textures/boss_detail.png, COLOR.a how rough (0 smooth and wet, 1 bark)
//   1 cracked crust            relief textures/boss_crust.png; fire in its cracks, they open with `wrath`
//   2 metal                    COLOR.a how worn (its edges shine)
//   3 cloth                    COLOR.a how torn
//   4 brood sac                COLOR.a the `wrath` at which this spot has burst away (1: never)
//   5 veil of gills            COLOR.a how torn; tears more with `wrath`
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D detail : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D crust : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 rim : source_color = vec3(1.0);
uniform vec3 fire : source_color = vec3(1.0);    // what the glow turns to when it is worked up
uniform vec3 lava_a = vec3(1.0, 0.1, 0.01);       // the light in the cracks: at their edge
uniform vec3 lava_b = vec3(1.0, 0.55, 0.12);     // ...and deep inside
uniform float tile = 0.3;
uniform float shade = 0.72;                      // (the light at the camera, char_light.gd, comes on top)
instance uniform float heat = 0.0;               // 0 calm .. 1 about to strike: the glow swells
instance uniform float hurt = 0.0;               // a hit just now
instance uniform float gone = 0.0;               // 0 whole .. 1 rotted away
instance uniform float wrath = 0.0;              // 0 fresh .. 1 near its end: cracks gape

varying vec3 rest;

void vertex() {
	rest = vec3((UV.x - 0.5) * 10.0, UV2.x * 10.0, (UV.y - 0.5) * 10.0);
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = VIEW;
	}
	float kind = floor(UV2.y + 0.05);
	float glow = clamp((UV2.y - kind) / 0.9, 0.0, 1.0);
	vec3 rx = dFdx(rest);
	vec3 ry = dFdy(rest);
	vec3 w = abs(cross(rx, ry));
	w = pow(w / max(w.x + w.y + w.z, 1e-9), vec3(3.0));
	w /= max(w.x + w.y + w.z, 1e-6);
	vec3 q = rest * tile;
	vec2 gx = dFdx(q.zy); vec2 hx = dFdy(q.zy);
	vec2 gy = dFdx(q.xz); vec2 hy = dFdy(q.xz);
	vec2 gz = dFdx(q.xy); vec2 hz = dFdy(q.xy);
	vec4 a;
	vec4 b;
	vec4 c;
	bool hot = kind > 0.5 && kind < 1.5;
	if (hot) {
		a = textureGrad(crust, q.zy, gx, hx);
		b = textureGrad(crust, q.xz, gy, hy);
		c = textureGrad(crust, q.xy, gz, hz);
	} else {
		a = textureGrad(detail, q.zy, gx, hx);
		b = textureGrad(detail, q.xz, gy, hy);
		c = textureGrad(detail, q.xy, gz, hz);
	}
	float bark = a.b * w.x + b.b * w.y + c.b * w.z;
	float pore = a.a * w.x + b.a * w.y + c.a * w.z;
	if (gone > 0.0) {
		float left = mix(bark, pore, 0.4) - gone * 1.15 + 0.08;
		if (left < 0.0) {
			discard;
		}
	}
	float rough = COLOR.a;
	float deep = smoothstep(0.2, 0.9, rough);
	bool sac = kind > 3.5 && kind < 4.5;
	if (sac) {
		rough = wrath - 0.02 - rough - 0.16 * bark;   // (above 0: burst)
		if (rough > 0.0) {
			discard;
		}
		deep = 0.12;
	} else if (kind > 2.5) {
		if (min(bark, pore + 0.15) < (rough - 0.35 + (kind > 4.5 ? wrath * 0.38 * rough : 0.0)) * 0.62) {   // moth and fire have been at it
			discard;
		}
		deep = 0.3;
	} else if (kind > 1.5) {
		deep = 0.16;
	} else if (hot) {
		deep = 1.0;
	}
	// the slope of the relief, as it lies on the screen (no tangents, no seams)
	vec3 g = vec3(0.0);
	a.xy -= 0.5; b.xy -= 0.5; c.xy -= 0.5;
	g += w.x * vec3(0.0, a.y, a.x);
	g += w.y * vec3(b.x, 0.0, b.y);
	g += w.z * vec3(c.x, c.y, 0.0);
	float dx = dot(g, rx);
	float dy = dot(g, ry);
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 bend = sign(det) * (dx * r1 + dy * r2) / max(abs(det), 1e-7);
	bend *= 2.6 * deep;
	float bl = length(bend);
	NORMAL = normalize(NORMAL - bend * min(1.0, 1.3 / max(bl, 1e-4)));

	float torn = 1.0;   // armour falls away in pieces as it nears its end (not the crown)
	if (kind > 1.5 && kind < 2.5 && wrath > 0.3 && rest.y < 5.2) {
		torn = mix(bark, pore, 0.35) - (wrath - 0.3) * 0.58;
		if (torn < 0.0) {
			discard;
		}
	}
	vec3 col = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2));
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	f *= 0.35 + 0.65 * clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0);
	vec3 burn = vec3(0.0);
	float edge = 1.0;
	if (sac) {   // a skin you can see through: the young turn in the light behind it
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		vec3 p = rest * 1.75 + vec3(0.13 * sin(TIME * 0.9 + rest.y * 2.0), 0.1 * sin(TIME * 0.7 + rest.x * 3.0), 0.13 * cos(TIME * 0.8 + rest.y * 2.0));
		vec3 id = floor(p);
		vec3 h = fract(sin(vec3(dot(id, vec3(12.7, 31.1, 7.4)), dot(id, vec3(26.9, 18.3, 24.6)), dot(id, vec3(11.3, 27.1, 12.4)))) * 437.58);
		vec3 to = fract(p) - 0.5 - 0.2 * sin(TIME * (0.5 + h.yzx) + h * 6.28);
		float d = length(to * vec3(1.0, 0.8, 1.0));
		float young = smoothstep(0.4, 0.27, d);
		float eye = smoothstep(0.13, 0.05, length(to - vec3(0.06, 0.08, 0.06)));
		float beat = 0.82 + 0.18 * sin(TIME * 2.2 + h.x * 0.5 + rest.z);
		vec3 deepc = mix(lava_a, lava_b, 0.25 + 0.75 * face * face);
		burn = deepc * 1.55 * mix(0.12, 1.0, face * face) * (0.55 + 0.45 * pore) * beat;
		burn = mix(burn, vec3(0.16, 0.01, 0.3), young * 0.95) + vec3(1.0, 0.5, 0.9) * eye * 2.2;
		burn *= (0.3 + 0.42 * glow + 0.5 * heat) * smoothstep(0.1, 0.42, bark + 0.12);
		burn = FRONT_FACING ? burn : lava_a * (0.25 + 0.5 * bark);
		burn += vec3(1.0, 0.45, 0.85) * smoothstep(-0.07, 0.0, rough) * step(0.02, wrath) * 1.4;   // the lips of the wound
		col *= 0.55;
		glow = 0.0;
		ROUGHNESS = 0.22;
	} else if (kind > 2.5) {
		col *= mix(0.72, 1.12, pore) * mix(0.8, 1.1, bark);
		ROUGHNESS = 0.95;
	} else if (kind > 1.5) {
		float worn = clamp(rough * 1.3 + smoothstep(0.62, 0.95, bark) * 0.25 - 0.1, 0.0, 1.0);
		col = mix(col * mix(0.55, 1.05, pore), col * 2.3 + 0.05, worn * worn);
		col = mix(col, col * vec3(0.62, 0.5, 0.42), (1.0 - bark) * (1.0 - bark) * 0.7);   // rust and soot in its dents
		vec3 r = reflect(-VIEW, NORMAL);
		float ry_ = dot(r, up);
		vec3 sky = mix(vec3(0.5, 0.2, 0.08), vec3(0.4, 0.85, 0.95), smoothstep(-0.25, 0.75, ry_)) * (0.25 + 1.7 * smoothstep(0.25, 0.5, ry_) * (1.0 - smoothstep(0.62, 0.95, ry_)));
		burn = sky * (col * 1.5 + 0.02) * (0.5 + 0.7 * worn);
		ROUGHNESS = mix(0.42, 0.25, worn);
		burn += vec3(1.0, 0.35, 0.06) * 1.6 * (1.0 - smoothstep(0.0, 0.035, torn));
		edge = 0.6;
	} else if (hot) {
		float width = glow * (0.19 + 0.36 * wrath + 0.1 * heat);
		float lava = 1.0 - smoothstep(width * 0.35, width, bark);
		float near = 1.0 - smoothstep(width, width * 1.8 + 0.14, bark);
		lava *= smoothstep(0.12, 0.35, glow + wrath * 0.35);
		col *= mix(0.55, 1.25, pore) * mix(1.0, 0.45, near);
		burn = mix(lava_a, lava_b, lava) * (lava * (1.5 + 1.3 * heat + 0.9 * wrath) + near * near * glow * (0.12 + 0.3 * wrath + 0.25 * heat));
		burn += mix(lava_a, lava_b, 0.4) * smoothstep(0.93, 1.0, glow) * (0.8 + heat);
		glow = 0.0;
		ROUGHNESS = 0.78;
	} else {
		col *= mix(1.0, mix(0.42, 1.25, bark), smoothstep(0.2, 0.8, rough) * (1.0 - glow));
		col *= mix(mix(0.82, 1.1, pore), 1.0, smoothstep(0.1, 0.5, rough));
		ROUGHNESS = mix(0.5, 0.9, smoothstep(0.0, 0.5, rough));
	}
	col = max(mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 1.18), 0.0) * shade;
	float l = dot(col, vec3(0.3, 0.55, 0.15));
	vec3 lit = mix(col, fire * max(max(col.r, col.g), col.b), clamp(heat, 0.0, 1.0) * 0.5);
	ALBEDO = col;
	SPECULAR = 0.45;
	EMISSION = burn + lit * glow * (1.25 + 0.9 * heat + 0.7 * wrath) + rim * f * edge * (0.1 + l * 0.8) + col * 0.07 + (col * 0.22 + rim * (0.015 + f * 0.45)) * hurt;
	if (gone > 0.0) {
		EMISSION += fire * 2.5 * (1.0 - smoothstep(0.0, 0.09, mix(bark, pore, 0.4) - gone * 1.15 + 0.08));
	}
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.72 + 0.28, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	float sp = pow(max(dot(NORMAL, normalize(LIGHT + VIEW + NORMAL * 0.001)), 0.0), mix(90.0, 10.0, ROUGHNESS));
	SPECULAR_LIGHT += LIGHT_COLOR * sp * (1.0 - ROUGHNESS) * 0.55 * ATTENUATION * SPECULAR_AMOUNT;
}
