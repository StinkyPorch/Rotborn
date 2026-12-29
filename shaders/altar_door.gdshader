// The altar tower's doorway and window slits (2026-12-28). The door is still one flat box: each
// pixel follows the eye's ray into a passage behind it, so the walls, floor and the glowing
// growth at the far end shift as you walk past. The windows are a lit, veined membrane.
shader_type spatial;
render_mode unshaded;

uniform vec3 glow : source_color = vec3(1.0, 0.4, 0.8);
uniform vec3 warm : source_color = vec3(1.0, 0.6, 0.22);
uniform vec3 centre = vec3(0.0, 0.0, -20.0);
uniform float window = 0.0;

const vec3 LO = vec3(-0.8, 0.95, 0.0);   // the passage: left, floor
const vec3 HI = vec3(0.8, 3.4, 0.0);     // right, ceiling
const float DEEP = 2.6;

varying vec3 wp;
varying vec3 wn;

// Whole-number hash: the usual fract(sin(x) * 43758.5) rounds differently from cell to cell on some
// graphics cards and leaves straight seams in the pattern (same fix as floor.gdshader).
uvec2 hash_u2(vec2 p) {
	uvec2 q = uvec2(ivec2(round(p * 10.0)) + 1000000);
	q = q * 1664525u + 1013904223u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	q ^= q >> 16u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	return q ^ (q >> 16u);
}
float hash21(vec2 p) { return float(hash_u2(p).x & 0xFFFFFFu) / 16777216.0; }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 passage(vec3 p, vec3 dir) {
	dir.z = min(dir.z, -0.001);
	dir.x += abs(dir.x) < 0.0001 ? 0.0002 : 0.0;
	dir.y += abs(dir.y) < 0.0001 ? 0.0002 : 0.0;
	float tx = ((dir.x > 0.0 ? HI.x : LO.x) - p.x) / dir.x;
	float ty = ((dir.y > 0.0 ? HI.y : LO.y) - p.y) / dir.y;
	float tz = -DEEP / dir.z;
	float t = max(min(min(tx, ty), tz), 0.0);
	vec3 h = p + dir * t;
	h.z = dir.z * t;   // 0 at the door, -DEEP at the back
	vec2 uv = t == tx ? vec2(h.z, h.y) : (t == ty ? vec2(h.x, h.z) : vec2(h.x, h.y));
	vec2 b = uv / vec2(0.62, 0.36);
	b.x += fract(floor(b.y) * 0.5);
	vec2 f = fract(b);
	float gap = min(min(f.x, 1.0 - f.x) * 0.62, min(f.y, 1.0 - f.y) * 0.36);
	float stone = (0.55 + 0.45 * hash21(floor(b) + 0.5)) * (0.7 + 0.6 * vnoise(uv * 7.0)) * mix(0.3, 1.0, smoothstep(0.0, 0.05, gap));
	float back = -h.z / DEEP;
	// lit by the torches at the mouth, by the growth at the far end
	vec3 heart = vec3(0.0, 1.75, -DEEP + 0.25);
	float far = length(h - heart);
	vec3 col = vec3(0.34, 0.3, 0.26) * stone * (warm * 0.42 * exp(-back * 4.5) + glow * 0.9 / (1.0 + far * far * 3.0));
	// the growth: a soft bulb with threads creeping out from it over the walls
	vec2 w = uv * 3.0 + (vec2(vnoise(uv * 3.0), vnoise(uv * 3.0 + 9.0)) - 0.5) * 1.4;
	float web = 1.0 - smoothstep(0.0, 0.06, abs(vnoise(w) - 0.5));
	col += glow * web * 0.34 * smoothstep(1.7, 0.2, far);
	vec3 oc = p - heart;
	oc.z = -heart.z;
	float along = -dot(oc, dir) / dot(dir, dir);
	float miss = length(oc + dir * along);
	float beat = 0.85 + 0.15 * sin(TIME * 1.1);
	col += (mix(glow, vec3(1.0), 0.3) * (1.0 - smoothstep(0.1, 0.3, miss)) * 0.6 + glow * exp(-miss * 3.2) * 0.28) * beat;
	return col;
}

void fragment() {
	vec3 l = wp - centre;
	if (window > 0.5) {
		vec2 side = normalize(vec2(-l.z, l.x) + 1e-5);
		float mid = 5.5 + 2.2 * clamp(round((l.y - 5.5) / 2.2), 0.0, 2.0);
		vec2 q = vec2(dot(wn.xz, vec2(l.x, l.z)) > 0.0 ? dot(vec2(-wn.z, wn.x), l.xz) : 0.0, l.y - mid);
		float edge = max(abs(q.x) / 0.16, abs(q.y) / 0.56);
		vec2 w = q * 9.0 + mid + (vnoise(q * 6.0 + mid) - 0.5) * 1.2;
		float rib = 1.0 - smoothstep(0.02, 0.12, abs(vnoise(w) - 0.5));
		vec3 col = mix(warm * vec3(1.0, 0.95, 0.8) * 1.75, warm * vec3(0.75, 0.4, 0.25), smoothstep(0.2, 1.05, edge));
		ALBEDO = col * (1.0 - 0.55 * rib) * (0.92 + 0.08 * sin(TIME * 1.7 + mid));
	} else if (wn.z > 0.5) {
		ALBEDO = passage(l, wp - CAMERA_POSITION_WORLD);
	} else {
		ALBEDO = vec3(0.01);
	}
}
