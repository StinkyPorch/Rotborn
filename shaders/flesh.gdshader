// The Rot Heart (item_kit.gd rot_heart, 2026-12-28): its painted colours with living flesh over them. Muscle fibres,
// lumps and wet patches, and veins lighting up as each beat runs through. It used to be shiny red plastic.
// Corner alpha as in item.gdshader: 0 matte, about 0.12 flesh, 0.5 soft glow, 1 full glow.
shader_type spatial;

uniform float energy = 1.1;
uniform float roots = 0.0;    // 1 = the roots: the beat runs outward along the floor

varying vec3 op;

void vertex() {
	op = VERTEX;
}

float cell(vec3 p) {   // (whole numbers: no seams on any card, see floor.gdshader)
	uvec3 q = uvec3(ivec3(floor(p)) + 100000);
	uint h = q.x * 374761393u + q.y * 668265263u + q.z * 2147483647u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 0xFFFFu) / 65535.0;
}
float soft(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(cell(i), cell(i + vec3(1, 0, 0)), f.x), mix(cell(i + vec3(0, 1, 0)), cell(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(cell(i + vec3(0, 0, 1)), cell(i + vec3(1, 0, 1)), f.x), mix(cell(i + vec3(0, 1, 1)), cell(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float g = COLOR.a > 0.3 ? COLOR.a : 0.0;
	vec3 c = COLOR.rgb;
	float meat = (1.0 - step(0.3, COLOR.a)) * smoothstep(1.6, 2.6, c.r / max(c.g, 0.002));   // (not the shelf fungus)
	vec3 warp = op + 0.35 * vec3(soft(op * 2.3), soft(op * 2.3 + 7.0), soft(op * 2.3 + 13.0));
	float lump = soft(warp * 5.5) * 0.65 + soft(op * 13.0) * 0.35;
	float fibre = soft(vec3(warp.x * 26.0 + warp.y * 6.0, warp.y * 5.0, warp.z * 26.0 - warp.y * 6.0));
	float web = abs(soft(warp * 5.2 + 21.0) - 0.5);                      // thin lines where two lumps meet
	float vein = smoothstep(0.035, 0.006, web) * smoothstep(0.45, 0.62, soft(op * 2.4 + 4.0));
	float way = mix(op.y * 1.3 + 1.0, length(op.xz) * 1.6, roots);
	float beat = pow(max(0.0, sin(TIME * 5.0 - way * 1.6)), 5.0);
	float high = lump * 0.6 + fibre * 0.4;

	vec3 flesh = mix(vec3(0.075, 0.012, 0.022), vec3(0.34, 0.075, 0.075), smoothstep(0.25, 0.75, high));
	flesh = mix(flesh, vec3(0.50, 0.25, 0.19), smoothstep(0.62, 0.92, fibre) * 0.55);   // pale sinew
	c = mix(c, flesh * mix(1.0, 0.6, roots), meat * 0.9);

	vec3 n = normalize(NORMAL);   // relief from the height itself
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	float hh = (high - vein * 0.35) * 0.05;
	vec3 grad = sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2);
	float near = smoothstep(26.0, 10.0, length(VERTEX));
	NORMAL = normalize(mix(n, normalize(abs(det) * n - grad), meat * near));

	float ndv = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float wet = smoothstep(0.62, 0.85, soft(op * 6.0 + 31.0));
	ALBEDO = c * (1.0 - 0.75 * g);
	EMISSION = c * g * energy * (0.3 + 0.5 * ndv) * (0.65 + 0.7 * beat) + c * 0.10
		+ vec3(1.0, 0.13, 0.05) * vein * meat * (0.05 + 0.8 * beat);
	ROUGHNESS = mix(0.85, mix(0.78, 0.38, wet), meat);
	SPECULAR = mix(0.3, 0.35, meat);
	RIM = 0.3 * (1.0 - g);
	RIM_TINT = 0.8;
}
