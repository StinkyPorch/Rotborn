// The stalactites of a rockfall (ring_models.gd stalactite), 2026-12-28: layered, cracked stone, wet and pale toward
// the point, freshly broken at the root.
shader_type spatial;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;   // rot_crust.png: soft, soft, distance to a crack, light on the plates
varying vec3 o;
varying vec3 on;

void vertex() {
	o = VERTEX;
	on = NORMAL;
}

void fragment() {
	// one that stands between the camera and its hero thins out, so it never hides the fight (dithered, not see-through)
	if (!IN_SHADOW_PASS && -VERTEX.z < 7.0) {
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (smoothstep(3.0, 7.0, -VERTEX.z) * 0.94 + 0.03 < dither) { discard; }
	}
	float a = atan(o.z, o.x) / TAU;
	vec4 big = texture(noise, vec2(abs(a) * 0.62, o.y * 0.17));       // (mirrored: no seam)
	vec4 small = texture(noise, vec2(abs(a) * 1.7 + 0.3, o.y * 0.55));
	if (on.y > 0.55) { small = texture(noise, o.xz * 0.5 + 0.2); big = texture(noise, o.xz * 0.3); }   // (the snapped root, from above)
	float up = clamp(o.y / 4.5, 0.0, 1.0);
	float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	float layer = 0.5 + 0.5 * sin(o.y * 7.0 + small.r * 5.0);
	float crack = 1.0 - smoothstep(0.02, 0.14, big.b);
	vec3 col = mix(vec3(0.46, 0.42, 0.36), vec3(0.185, 0.160, 0.150), smoothstep(0.05, 0.75, up + (small.g - 0.5) * 0.4));
	col *= (0.55 + 0.9 * small.a) * (0.72 + 0.4 * layer) * (0.45 + 1.0 * lum) * (0.6 + 0.9 * big.a);
	col *= 1.0 - 0.75 * crack;
	col = mix(col, vec3(0.36, 0.24, 0.16) * (0.4 + small.a), smoothstep(0.86, 0.93, up + (small.r - 0.5) * 0.12) * 0.8);   // where it broke off
	float wet = 1.0 - smoothstep(0.15, 0.6, up);
	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.30, wet * (1.0 - crack));
	SPECULAR = 0.5;
	EMISSION = col * 0.06;
	RIM = 0.35;
	RIM_TINT = 0.4;
}
