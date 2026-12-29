// Runes cut into the obelisks (2026-12-28): the strokes only, everything else is left out so the
// stone behind shows. A dark cut edge on the upper side, light welling up from the bottom of the groove.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 glow : source_color = vec3(0.3, 0.95, 0.9);

float stroke(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// distance to sign k, drawn in a box from -1 to 1
float glyph(vec2 p, int k) {
	float d;
	if (k == 0) {        // a cap on its stem
		d = abs(length(p - vec2(0.0, 0.05)) - 0.6);
		d = p.y > 0.05 ? d : 9.0;
		d = min(d, stroke(p, vec2(-0.6, 0.05), vec2(0.6, 0.05)));
		d = min(d, stroke(p, vec2(0.0, 0.05), vec2(0.0, -0.8)));
	} else if (k == 1) { // a branch
		d = stroke(p, vec2(0.0, -0.8), vec2(0.0, 0.8));
		d = min(d, stroke(p, vec2(0.0, 0.0), vec2(0.5, 0.55)));
		d = min(d, stroke(p, vec2(0.0, -0.45), vec2(-0.5, 0.1)));
	} else if (k == 2) { // an eye
		d = stroke(vec2(abs(p.x), abs(p.y)), vec2(0.0, 0.65), vec2(0.6, 0.0));
		d = min(d, max(length(p) - 0.1, 0.0));
	} else if (k == 3) { // roots
		d = stroke(p, vec2(0.0, 0.8), vec2(0.0, 0.0));
		d = min(d, stroke(vec2(abs(p.x), p.y), vec2(0.0, 0.1), vec2(0.5, -0.75)));
		d = min(d, stroke(p, vec2(-0.4, 0.5), vec2(0.4, 0.5)));
	} else {             // a spore over two hills
		d = abs(length(p - vec2(0.0, 0.42)) - 0.27);
		d = min(d, stroke(vec2(abs(p.x), p.y), vec2(0.0, -0.75), vec2(0.5, -0.1)));
	}
	return d;
}

void fragment() {
	int k = int(floor(UV.x + 0.001));
	vec2 p = vec2(fract(UV.x) * 2.0 - 1.0, 1.0 - UV.y * 2.0) * 1.12;
	float d = glyph(p, k);
	float px = min(fwidth(p.y), 0.3);
	if (d > 0.125 + px * 0.5) { discard; }
	float up = glyph(p + vec2(0.0, 0.07), k);   // (the groove's upper wall is in its own shade)
	float deep = 1.0 - smoothstep(0.02, 0.105, d);
	float lit = 1.0 - smoothstep(0.03, 0.14, up);
	float beat = 0.82 + 0.18 * sin(TIME * 1.3 + float(k) * 1.1);
	vec3 col = glow * 0.05 + glow * deep * (0.5 + 0.8 * lit) * beat + vec3(0.1) * deep * deep * lit * beat;
	ALBEDO = mix(col * 1.5, glow * 0.8 * beat, smoothstep(0.12, 0.4, px));   // (far off: one even glow)
}
