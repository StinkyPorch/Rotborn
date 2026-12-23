// Which part of the Fungal Caverns a spot is in (2026-12-22). The same sums are in cavern_regions.gd.
// x = Old Ruins (-Z), y = Ember Grove (+X), z = Crystal Garden (+Z), w = Glow Marsh (-X)
vec4 region_at(vec2 p) {
	vec2 q = p + vec2(sin(p.y * 0.11) + sin(p.y * 0.27 + 1.3) * 0.5, sin(p.x * 0.13 + 2.0) + sin(p.x * 0.31) * 0.5) * 5.0;
	vec4 s = vec4(-q.y, q.x, q.y, -q.x);
	float m = max(max(s.x, s.y), max(s.z, s.w));
	vec4 w = clamp((s - m) / 9.0 + 1.0, 0.0, 1.0);
	return w / (w.x + w.y + w.z + w.w);
}
vec3 region_moss(vec4 r) {   // multiplies the moss (1 = as painted)
	return r.x * vec3(0.95, 1.0, 0.8) + r.y * vec3(1.55, 0.85, 0.45) + r.z * vec3(1.05, 0.68, 1.75) + r.w * vec3(0.5, 1.0, 1.35);
}
vec3 region_stone(vec4 r) {
	return r.x * vec3(1.05, 1.03, 0.94) + r.y * vec3(1.14, 0.95, 0.8) + r.z * vec3(0.95, 0.9, 1.12) + r.w * vec3(0.84, 0.98, 1.06);
}
vec3 region_glow(vec4 r) {
	return r.x * vec3(0.35, 1.0, 0.3) + r.y * vec3(1.0, 0.42, 0.08) + r.z * vec3(0.8, 0.25, 1.0) + r.w * vec3(0.08, 0.75, 1.0);
}
