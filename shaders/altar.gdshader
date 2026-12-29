// The altar tower's stone (2026-12-28): the ruins' worked stone (ruin.gdshader) with deeper
// joints, worn block edges, dark corners under the ledges, moss, and glowing mycelium grown into
// the walls: seven thin trunks climb it, fork into side threads and light the stone round them.
// Everything is worked out from the place on the tower, so it needs no UVs and no extra meshes.
shader_type spatial;

uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone : source_color = vec3(0.6, 0.56, 0.49);
uniform vec3 moss_color : source_color = vec3(0.22, 0.34, 0.11);
uniform vec3 glow : source_color = vec3(1.0, 0.4, 0.8);   // the map's spore colour
uniform vec3 centre = vec3(0.0, 0.0, -20.0);   // the tower's foot (its door looks along +Z)
uniform vec2 block = vec2(0.82, 0.46);   // block length and course height (m)

const float TRUNKS = 7.0;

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
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) { v += vnoise(p) * a; p *= 2.07; a *= 0.5; }
	return v;
}

// where trunk id runs at height y, in metres to the side of its own middle
float trunk(float y, float id) {
	return (vnoise(vec2(y * 0.42, id * 7.0)) - 0.5) * 1.1 + (vnoise(vec2(y * 1.5, id * 7.0 + 3.0)) - 0.5) * 0.42
		+ (vnoise(vec2(y * 5.0, id * 7.0 + 5.0)) - 0.5) * 0.1;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 l = wp - centre;
	float r = length(l.xz);
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	float lum = dot(texture(detail, wp.zy * 0.45).rgb * bw.x + texture(detail, wp.xz * 0.45).rgb * bw.y
		+ texture(detail, wp.xy * 0.45).rgb * bw.z, vec3(0.333));
	float side = 1.0 - bw.y;

	// how far this spot stands out from the flat faces of the eight-sided shaft (corner stones, bands, frames)
	float face = mod(atan(l.z, l.x) + PI / 8.0, PI / 4.0) - PI / 8.0;
	float proud = smoothstep(0.02, 0.07, r * cos(face) - 0.924 * (2.62 - 0.0385 * (l.y - 0.8)));
	float framed = step(1.27, l.y) * (1.0 - step(2.3, l.z) * step(abs(l.x), 1.35) * step(l.y, 4.0));

	// masonry, laid round the tower
	float turn = atan(l.z, l.x) / TAU;   // -0.5 .. 0.5
	float n_blocks = round(TAU * 2.6 / block.x);
	float v = l.y / block.y;
	float row = floor(v);
	float u = (turn + 0.5) * n_blocks + fract(row * 0.5);
	vec2 cell = vec2(mod(floor(u), n_blocks), row);
	vec2 f = vec2(fract(u), fract(v));
	float wob = (vnoise(vec2(wp.x + wp.z, wp.y) * 5.0) - 0.5) * 0.05;   // (edges knocked about)
	float gap = min(min(f.x, 1.0 - f.x) * block.x, min(f.y, 1.0 - f.y) * block.y) + wob;
	float laid = side * (1.0 - proud * framed);   // (the modelled corner stones are whole blocks)
	float joint = (1.0 - smoothstep(-0.01, 0.055, gap)) * laid;
	float lip = smoothstep(0.03, 0.06, gap) * (1.0 - smoothstep(0.06, 0.12, gap)) * laid;   // worn, paler edge
	float rnd = hash21(cell + 0.5);

	// the mycelium
	float span = TAU * 2.45 / TRUNKS;   // metres of wall each trunk has
	float t = (turn + 0.5) * TRUNKS;
	float id = floor(t);
	float x = (t - id - 0.5) * span;
	float y = l.y;
	float path = trunk(y, id);
	float slope = (trunk(y + 0.06, id) - path) / 0.06;
	float d = abs(x - path) / sqrt(1.0 + slope * slope);
	float thick = mix(0.021, 0.009, smoothstep(0.5, 12.0, y)) * (0.7 + 0.6 * vnoise(vec2(y * 2.2, id + 40.0)));
	float px = fwidth(l.y) + fwidth(x) * 0.5;
	px = min(px, 0.2);
	float core = 1.0 - smoothstep(thick * 0.5, thick + px, d);
	float near = d;
	const float STEP = 1.15;
	float b0 = floor(y / STEP);
	for (int i = 0; i < 2; i++) {   // side threads: each leaves the trunk, climbs outwards and thins away
		float bi = b0 - float(i);
		float h1 = hash21(vec2(bi, id * 3.0 + 1.0));
		float y0 = (bi + h1 * 0.6) * STEP;
		float up = (y - y0) / (STEP * (0.75 + 0.55 * h1));
		if (up > 0.0 && up < 1.0) {
			float way = hash21(vec2(bi, id * 3.0 + 2.0)) < 0.5 ? -1.0 : 1.0;
			float bx = trunk(y0, id) + way * (pow(up, 0.75) * (0.45 + 0.3 * h1)) + (vnoise(vec2(y * 4.0, bi + id * 9.0)) - 0.5) * 0.22 * up;
			float bd = abs(x - bx) * 0.75;
			float bt = 0.011 * (1.0 - up);
			core = max(core, (1.0 - smoothstep(bt * 0.4, bt + px * 0.8, bd)) * (1.0 - up * up));
			near = min(near, bd + up * 0.12);
		}
	}
	// hair-fine threads between, only close to the bigger ones
	vec2 q = vec2(x + id * 5.0, y) * 3.2;
	q += (vec2(vnoise(q * 0.9), vnoise(q * 0.9 + 17.0)) - 0.5) * 1.6;
	float web = abs(vnoise(q) - 0.5);
	web *= px / max(fwidth(web), 0.0001);   // (metres to the middle of the thread, so it keeps one thickness)
	float hair = (1.0 - smoothstep(0.002, 0.007 + px, web)) * (1.0 - smoothstep(0.06, 0.42, near)) * (1.0 - smoothstep(0.012, 0.05, px));
	float grown = side * smoothstep(0.75, 1.6, y) * (1.0 - smoothstep(12.8, 13.6, y));
	float door = smoothstep(1.1, 1.75, max(abs(l.x), (l.y - 2.4) * 0.8)) ;   // none across the doorway
	grown *= l.z > 0.0 ? door : 1.0;
	float rim = 1.0 - smoothstep(span * 0.36, span * 0.5, abs(x));   // (threads end before the next trunk's strip of wall)
	grown *= rim;
	core *= grown;
	hair *= grown;
	float halo = (exp(-near * 20.0) * 0.38 + exp(-near * 5.0) * 0.15) * grown;
	float beat = 0.78 + 0.22 * sin(TIME * 1.1 - y * 0.9 + id * 2.1);   // light creeping up the trunks

	// stone
	vec3 col = stone * mix(1.0, 0.74 + 0.42 * rnd, laid) * (0.68 + 1.4 * lum);
	col = mix(col, col * vec3(0.86, 0.95, 1.08), hash21(cell + 9.5) * laid);   // some blocks cooler
	col *= 1.0 + 0.28 * lip;
	col *= 1.0 - 0.62 * joint;
	col *= 1.0 - 0.3 * smoothstep(0.45, 0.8, vnoise(vec2(turn * 42.0, l.y * 0.16)));   // damp streaks
	// dark corners under the ledges and the roof, and where the shaft meets the plinth
	float inset = 1.0 - proud;
	float shade = 0.0;
	for (int i = 0; i < 4; i++) {
		float under = (i == 0 ? 3.8 : (i == 1 ? 8.3 : (i == 2 ? 12.4 : 13.5))) - l.y;
		shade = max(shade, step(0.0, under) * exp(-under * 3.2));
	}
	shade = max(shade, exp(-max(l.y - 1.25, 0.0) * 3.0));
	float ao = 1.0 - 0.55 * shade * inset * side;
	// a dark, damp seam the threads lie in
	float seam = (1.0 - smoothstep(0.02, 0.1, near)) * grown;
	col *= 1.0 - 0.6 * seam;

	// moss: ledges, the foot, joints and hanging patches below the ledges
	float n = fbm(wp.xz * 0.7 + wp.y * 0.4);
	float n2 = fbm(vec2(turn * 30.0, l.y * 0.8) + 11.0);
	float moss = smoothstep(0.55, 0.85, wn.y) * smoothstep(0.25, 0.45, n);
	moss = max(moss, (1.0 - smoothstep(0.1, 0.7 + n * 2.2, l.y)) * 0.9);
	moss = max(moss, smoothstep(0.45, 0.58, n2 + 0.2 * shade) * 0.9);
	moss = max(moss, joint * 0.45 * smoothstep(0.35, 0.55, n2));
	float tuft = vnoise(vec2(wp.x + wp.z * 0.7, wp.z - wp.x * 0.7 + wp.y) * 9.0) * 0.6 + vnoise(vec2(wp.x - wp.z * 0.6, wp.y * 1.3 + wp.z) * 24.0) * 0.4;
	moss = smoothstep(0.25, 0.6, moss * (1.0 - seam * 0.8) * (0.5 + tuft));   // (breaks up at its edges)
	col = mix(col, moss_color * vec3(1.5, 1.7, 1.2) * (0.25 + 0.9 * tuft + 0.9 * lum), moss);

	// relief: joints, threads and grain bend the light (from the height's change across the screen)
	float height = -0.045 * joint - 0.03 * seam + 0.035 * lum + 0.03 * moss * (0.4 + tuft);
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 bend = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	float close = 1.0 - smoothstep(9.0, 26.0, -VERTEX.z);
	NORMAL = normalize(mix(NORMAL, normalize(abs(det) * NORMAL - bend + NORMAL * 1e-7), 0.75 * close));

	ALBEDO = col * ao * COLOR.rgb;
	ROUGHNESS = mix(0.78, 1.0, moss);
	SPECULAR = 0.35 * ao;
	float bright = max(dot(glow, vec3(0.2126, 0.7152, 0.0722)), 0.05);
	vec3 lit = glow * clamp(pow(0.3 / bright, 0.6), 0.5, 1.2);   // (green and yellow look far brighter than violet)
	vec3 hot = mix(lit, vec3(1.0), 0.1);
	EMISSION = (hot * core * 1.35 + lit * hair * 0.4 + lit * halo * (0.45 + 0.8 * lum) * (1.0 - 0.5 * joint)) * beat;
}
