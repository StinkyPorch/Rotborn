// Cloth, hair and fur that swings after the hero (2026-12-27). UV2.x: how many metres a spot may swing (baked by
// tools/blender/hero_forge.py, 0 for everything stiff and for every other model). wind: which way the air pushes,
// in the world (hero_life.gd). The outline and the silhouette behind walls move with it.
instance uniform vec3 wind : instance_index(10) = vec3(0.0);

vec3 swayed(vec3 v, float k, mat4 model) {
	if (k < 0.0005) {
		return v;
	}
	vec3 p = (model * vec4(v, 1.0)).xyz;
	vec3 mid = model[3].xyz;
	float l = length(wind);
	vec3 w = wind + (0.10 + 0.32 * l) * vec3(sin(TIME * 2.3 + p.y * 5.0 + p.x * 3.0), 0.0, cos(TIME * 1.9 + p.y * 4.0 + p.z * 3.0)) + normalize(wind + vec3(0.0001)) * sin(TIME * 13.0 + p.y * 11.0) * 0.16 * l;
	vec2 out_ = p.xz - mid.xz;
	out_ /= max(length(out_), 0.05);
	float inward = min(dot(w.xz, out_), 0.0);
	w.xz -= out_ * inward * 0.9;   // (not into the body)
	w.y += length(w.xz) * 0.35;
	return v + inverse(mat3(model)) * (w * k);
}
