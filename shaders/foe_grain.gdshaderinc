// The grain of a big foe's skin, 2027-01-01 (mini_boss, foe_grown): textures/boss_detail.png (rg slope, b long ridges, a pores)
// laid on from three sides by the spot p a corner had at rest, so nothing swims when it bends. Call from fragment().
vec4 grain(sampler2D pic, vec3 p, vec3 per, float turned, out vec3 slope) {
	vec3 rx = dFdx(p);
	vec3 ry = dFdy(p);
	vec3 w = abs(cross(rx, ry));
	w /= max(w.x + w.y + w.z, 1e-12);
	p *= per;
	rx *= per;
	ry *= per;
	vec4 a;   // the ridges run up and down, or (turned) along the back
	vec4 b = textureGrad(pic, p.xz, rx.xz, ry.xz);
	vec4 c = textureGrad(pic, p.xy, rx.xy, ry.xy);
	if (turned > 0.5) {
		a = textureGrad(pic, p.yz, rx.yz, ry.yz);
		slope = w.x * vec3(0.0, a.x - 0.5, a.y - 0.5);
	} else {
		a = textureGrad(pic, p.zy, rx.zy, ry.zy);
		slope = w.x * vec3(0.0, a.y - 0.5, a.x - 0.5);
	}
	slope += w.y * vec3(b.x - 0.5, 0.0, b.y - 0.5) + w.z * vec3(c.x - 0.5, c.y - 0.5, 0.0);
	return a * w.x + b * w.y + c * w.z;
}

vec3 tilted(vec3 n, vec3 at, vec3 p, vec3 slope, float how) {
	vec3 px = dFdx(at);
	vec3 py = dFdy(at);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 bend = sign(det) * (dot(slope, dFdx(p)) * r1 + dot(slope, dFdy(p)) * r2) / max(abs(det), 1e-7) * how;
	return normalize(n - bend * min(1.0, 0.9 / max(length(bend), 1e-4)));
}
