// Fungus in the ring's caves: red is the cap's shade, green its gills (they glow a little), blue the stem (ring_caves.py)
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(0.5, 0.8, 0.25);
void fragment() {
	vec3 cap = mix(vec3(dot(tint, vec3(0.3, 0.6, 0.1))), tint, 0.8) * COLOR.r * 0.40;
	vec3 gill = mix(tint, vec3(1.0, 0.92, 0.75), 0.45) * COLOR.g;
	ALBEDO = cap + gill * 0.35 + vec3(0.58, 0.52, 0.40) * COLOR.b * 0.6;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = gill * (0.12 + 0.75 * smoothstep(0.85, 0.98, COLOR.a)) + tint * (0.02 + 0.14 * f) * COLOR.r;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
}
