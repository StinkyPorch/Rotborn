// The spit moth's sac (2026-12-28; a plain green ball before): a thin wet skin with acid glowing inside it, darker
// towards the edges, with bubbles drifting up through it. Corner colours as in item.gdshader.
shader_type spatial;

uniform vec3 core : source_color = vec3(0.80, 1.0, 0.25);
uniform vec3 hull : source_color = vec3(0.05, 0.26, 0.10);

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

void fragment() {
	vec3 c = COLOR.rgb;
	float g = COLOR.a > 0.3 ? COLOR.a : 0.0;
	float ball = smoothstep(1.15, 1.5, c.g / max(max(c.r, c.b), 0.002)) * smoothstep(0.08, 0.2, c.g);   // the green skin, not the ribs
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 q = op * 7.0 - vec3(0.0, TIME * 0.9, 0.0);        // bubbles, one to a cell
	vec3 i = floor(q);
	float h = cell(i);
	vec3 mid = vec3(0.5) + 0.22 * vec3(sin(h * 40.0), cos(h * 57.0), sin(h * 91.0));
	float d = length(fract(q) - mid);
	float big = 0.10 + 0.24 * h;
	float bubble = smoothstep(big, big * 0.7, d) * step(0.3, h);
	float low = smoothstep(0.05, -0.65, op.y);             // the acid gathers at the bottom
	vec3 acid = mix(hull, core, ndv * ndv * ndv * (0.2 + 0.65 * low));
	acid = mix(acid, vec3(1.0, 1.0, 0.55), bubble * ndv * 0.75);
	ALBEDO = mix(c * (1.0 - 0.75 * g), acid * 0.55, ball);
	EMISSION = mix(c * g * 0.9 + c * 0.08, acid * (0.5 + 0.12 * sin(TIME * 3.0)) + core * pow(1.0 - ndv, 4.0) * 0.35, ball);
	ROUGHNESS = mix(0.8, 0.16, ball);
	SPECULAR = 0.6;
}
