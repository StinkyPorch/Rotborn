// Circles on the ground (2026-12-22), on a flat square 2 x 2 (its middle at 0).
// Danger (goal = 0): always a hot rim (red-orange as standard), whatever colour the attack is, with a front that
// reaches the rim just as it lands. A pool that stays keeps the rim and bubbles inside.
// Goal (goal = 1, the Rot Heart and the shrine: a place you want to stand in): a calm turning
// ring of dashes in its own colour, so the two are never mixed up.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.3, 0.1, 1.0);
global uniform vec4 warn_hot;   // (Settings > Comfort, "Warning color"; red-orange unless changed. Linear: Godot does not convert global colours)
uniform float radius = 3.0;     // metres, for lines of the same width at any size
uniform float grow = 1.0;       // 0..1 the front; 1 = a pool that stays
uniform float fade = 1.0;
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
		float rim = band(r, edge, 0.055 / m, aa);
		float beat = 0.8 + 0.2 * sin(TIME * 14.0);
		float inside = step(r, edge);
		float lit = 1.0 - smoothstep(grow - aa, grow + aa, r);
		float front = band(r, grow, 0.05 / m, aa) * step(grow, 0.995);
		// slanted stripes, faint, only where the front has passed
		float stripes = smoothstep(0.42, 0.5, abs(fract((p.x + p.y) * m * 0.75) - 0.5));
		// about to land: hot all over. A pool that stays: the attack's own colour, darker and bubbling
		float pool = step(0.995, grow);
		vec3 body = mix(warn_hot.rgb * 0.9, mix(color.rgb * 0.55, warn_hot.rgb, 0.12), pool);
		float bub = grow > 0.995 ? 0.10 * sin(r * m * 5.0 - TIME * 3.0 + sin(ang * 5.0 + TIME) * 1.5) : 0.0;
		float glow_in = smoothstep(0.55, 1.0, r) * 0.22;
		col = mix(body, warn_hot.rgb * 1.7, clamp(rim + front, 0.0, 1.0));
		// (one that has just come up is fainter: with thirty on the floor the next to land stands out)
		a = clamp(rim * beat * mix(0.5, 1.0, smoothstep(0.1, 0.7, grow)) + front * 0.8 + inside * (lit * (mix(0.13, 0.28, pool) + 0.10 * stripes * (1.0 - pool) + bub) + glow_in + 0.05), 0.0, 1.0);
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
