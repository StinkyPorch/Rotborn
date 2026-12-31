// Grass (plants.gd, 2026-12-29): curved blades, dark at the foot and light at the tip, that lean and ripple in the cavern's
// draught. Vertex colour = the blade's shades times the tuft's own green.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

varying vec3 up;
varying vec3 blade;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y, 0.0);
	float gust = 0.55 + 0.45 * sin(TIME * 0.6 + o.x * 0.12 + o.z * 0.09);
	vec2 push = vec2(sin(TIME * 1.7 + o.x * 0.7 + o.z * 0.4), cos(TIME * 1.3 + o.z * 0.8)) * 0.30 * gust;
	push += vec2(sin(TIME * 3.1 + VERTEX.x * 21.0 + o.x), cos(TIME * 2.7 + VERTEX.z * 19.0 + o.z)) * 0.08;   // (each blade a little on its own)
	VERTEX.xz += push * h * h;
	VERTEX.y -= dot(push, push) * h * h * 0.8;
	up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	blade = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(blade);
	n *= sign(dot(n, VIEW) + 0.0001);
	NORMAL = normalize(mix(up, n, 0.35));   // lit like the ground it grows from, with a little shape of its own
	ALBEDO = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))), COLOR.rgb, 0.86) * 0.76;
	ROUGHNESS = 0.9;
	EMISSION = COLOR.rgb * COLOR.g * 0.05;   // the tips keep a trace of light in the dark corners
}
