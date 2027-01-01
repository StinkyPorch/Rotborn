// Circles on the ground (2026-12-22), on a flat square 2 x 2 (its middle at 0).
// Danger (goal = 0): always a hot rim of thorns (red-orange as standard), whatever colour the attack is, with cracks that
// reach it just as the blow lands (fx.gd warn: then the ground bursts). A pool that stays keeps the rim and blisters inside.
// Goal (goal = 1, the Rot Heart and the shrine: a place you want to stand in): a calm turning
// ring of dashes in its own colour, so the two are never mixed up.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.3, 0.1, 1.0);
global uniform vec4 warn_hot;   // (Settings > Comfort, "Warning color"; red-orange unless changed. Linear: Godot does not convert global colours)
uniform float radius = 3.0;     // metres, for lines of the same width at any size
uniform float grow = 1.0;       // 0..1 the front; 1 = a pool that stays
uniform float fade = 1.0;
uniform float scar = 0.0;       // after it has landed: 0..1 the cracks cool and close
uniform float goal = 0.0;
uniform float wide = 4.0;        // radians either side of +z: less than PI = only a slice (beast_rig.gd)

varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

float band(float x, float at, float w, float aa) {
	return 1.0 - smoothstep(w, w + aa, abs(x - at));
}

void fragment() {
	float r = length(p);
	float m = radius;
	float aa = max(fwidth(r), 0.0005);
	float ang = atan(p.y, p.x);
	float edge = 1.0 - 0.055 / m;
	vec3 col;
	float a;
	if (goal > 0.5) {
		float n = floor(m * 5.0);
		float dash = smoothstep(0.32, 0.38, abs(fract((ang / 6.28318 + TIME * 0.02) * n) - 0.5) + 0.18);
		float rim = band(r, edge, 0.045 / m, aa) * dash + band(r, 1.0 - 0.28 / m, 0.018 / m, aa);
		float soft = smoothstep(0.72, 1.0, r) * step(r, edge) * 0.22;
		col = color.rgb * (0.9 + 0.7 * rim);
		a = clamp(rim * 0.9 + soft, 0.0, 1.0);
	} else {
		// (2026-12-22 to 2027-01-01 a red ring filling up.) The ground gives way: cracks run out from the middle and
		// reach the rim just as the blow lands; the rim is a wreath of thorns pointing in. Afterwards they cool and close.
		float pool = step(0.995, grow) * step(scar, 0.0);
		float turn = fract(radius * 7.31 + color.r * 3.7) * 6.28318;
		float w = ang + turn;
		float inside = step(r, edge);
		float rim = band(r, edge, 0.045 / m, aa);
		// thorns, whole ones all the way round
		float n = max(5.0, floor(m * 4.5));
		float f = abs(fract((ang / 6.28318 + 0.5) * n) - 0.5) * 2.0;
		float long_ = (0.16 + 0.10 * step(0.5, fract(floor((ang / 6.28318 + 0.5) * n) * 0.5))) / m;
		float thorn = smoothstep(-aa, aa, r - (edge - long_ * (1.0 - f) * (1.0 - f) * 1.6)) * inside;
		// cracks: the main ones, and side ones that open further out
		float k = clamp(floor(m * 1.7) + 3.0, 5.0, 13.0);
		float jag = 0.16 * sin(r * m * 3.1 + 1.7) + 0.09 * sin(r * m * 7.3 + w * 2.0) + 0.05 * sin(r * m * 15.0 + 0.6);
		float q = (w / 6.28318 + 0.5) * k + jag;
		float id = mod(floor(q), k);
		float reach = grow * (0.80 + 0.20 * sin(id * 12.9)) + 0.02;
		float off1 = abs(fract(q) - 0.5) * 6.28318 * r / k * m;             // metres from it
		float w1 = 0.062 * clamp((reach - r) / 0.35, 0.0, 1.0) + 0.012;
		float c1 = (1.0 - smoothstep(w1, w1 + 0.03 + aa * m, off1)) * step(r, reach);
		float q2 = (w / 6.28318 + 0.5) * k * 2.0 - jag * 1.6 + 0.5;
		float reach2 = grow * (0.72 + 0.25 * sin(floor(q2) * 7.7));
		float off2 = abs(fract(q2) - 0.5) * 6.28318 * r / (k * 2.0) * m;
		float w2 = 0.032 * clamp((reach2 - r) / 0.3, 0.0, 1.0) + 0.006;
		float c2 = (1.0 - smoothstep(w2, w2 + 0.03 + aa * m, off2)) * step(r, reach2) * smoothstep(0.30, 0.42, r);
		float crack = max(c1, c2) * (1.0 - pool);
		float soot = (1.0 - smoothstep(grow - 0.10, grow + 0.02, r)) * inside * (0.34 + 0.10 * sin(r * m * 9.0 + jag * 20.0));
		float beat = 0.85 + 0.15 * sin(TIME * 14.0);
		vec3 hot = mix(warn_hot.rgb, color.rgb, 0.22);
		vec3 heart = mix(hot * 0.62, mix(hot, vec3(1.0, 0.85, 0.6), 0.45), smoothstep(0.8, 0.0, r / max(grow, 0.05)));
		float late = smoothstep(0.1, 0.7, grow);                              // (one that has just come up is fainter)
		float marks = max(rim, thorn * 0.9) * (1.0 - scar * 4.0 * step(0.001, scar));
		marks = clamp(marks, 0.0, 1.0);
		if (pool > 0.5) {   // what stays: a dark mire in the attack's own colour, blisters coming up in it
			float ring = sin(r * m * 4.0 - TIME * 2.2 + sin(ang * 5.0 + TIME) * 1.3);
			vec2 bp = p * m * 1.3;
			vec2 cell = floor(bp);
			vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
			float age = fract(TIME * (0.35 + 0.3 * h.x) + h.y);
			float bd = length(fract(bp) - 0.3 - 0.4 * h);
			float blister = (1.0 - smoothstep(0.02, 0.07, abs(bd - 0.24 * age))) * (1.0 - age) * inside;
			col = mix(color.rgb * 0.10, color.rgb * 0.42, 0.35 + 0.25 * ring * smoothstep(0.2, 1.0, r));
			col = mix(col, color.rgb * 1.3 + 0.1, blister * 0.45);
			col = mix(col, warn_hot.rgb * 1.4, marks);
			a = clamp(inside * (0.52 + 0.18 * smoothstep(0.55, 1.0, r)) + marks * 0.75 + blister * 0.4, 0.0, 1.0);
		} else {
			float cool = clamp(1.0 - scar * 1.3, 0.0, 1.0);
			col = mix(vec3(0.030, 0.018, 0.016), heart * mix(0.25, 1.0, cool), crack);
			col = mix(col, warn_hot.rgb * 1.6, marks);
			a = clamp(max(crack * (0.55 + 0.45 * late), soot), 0.0, 1.0);
			a = max(a, marks * beat * mix(0.55, 1.0, late)) * (1.0 - smoothstep(0.45, 1.0, scar));
		}
		if (wide < 3.1) {   // a slice, with a hot line down both its sides
			float off = wide - abs(atan(p.x, p.y));
			float line = (1.0 - smoothstep(0.05 / m, 0.05 / m + aa, r * sin(clamp(off, 0.0, 1.57)))) * inside;
			col = mix(col, warn_hot.rgb * 1.7, line);
			a = max(a, line * beat) * step(0.0, off);
		}
	}
	ALBEDO = col;
	ALPHA = a * fade * step(r, 1.0);
}
