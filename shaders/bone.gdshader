// The dragon's bones (bone_giant.gd, 2027-01-01). Colours in the corners (tools/blender/bone_giant.py); the picture
// (tools/blender/bone_skin.py) is laid on from three sides at two sizes: pores, grain, cracks and dents.
shader_type spatial;
uniform sampler2D skin : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float size = 0.19;        // pictures a metre
varying vec3 p;
varying vec3 n;
void vertex() {
	p = VERTEX;
	n = NORMAL;
}
// (surface tilt x, y, z; how clean in w; how high in h)
vec4 lay(vec3 q, vec3 w, out float h) {
	vec4 a = texture(skin, q.zy);
	vec4 b = texture(skin, q.xz);
	vec4 c = texture(skin, q.xy);
	vec2 ta = (a.rg - 0.5) * 2.0, tb = (b.rg - 0.5) * 2.0, tc = (c.rg - 0.5) * 2.0;
	h = a.b * w.x + b.b * w.y + c.b * w.z;
	return vec4(vec3(0.0, ta.y, ta.x) * w.x + vec3(tb.x, 0.0, tb.y) * w.y + vec3(tc.x, tc.y, 0.0) * w.z, a.a * w.x + b.a * w.y + c.a * w.z);
}
void fragment() {
	vec3 g = normalize(n);
	vec3 w = pow(abs(g), vec3(5.0));
	w /= w.x + w.y + w.z;
	float h1, h2;
	vec4 big = lay(p * size, w, h1);
	vec4 fine = lay(p.yzx * size * 3.7 + 0.37, w.yzx, h2);
	fine.xyz = fine.zxy;
	float near = smoothstep(26.0, 5.0, -VERTEX.z);
	vec3 c = COLOR.rgb;
	// moss: its soft painted edge is broken up by the bone under it, and it grows in the low places first
	float green = clamp((c.g - max(c.r, c.b * 1.05)) / max(c.g, 0.001) * 3.2, 0.0, 1.0);
	float moss = smoothstep(0.35, 0.62, green + (0.62 - h1) * 1.5 + (h2 - 0.6) * 0.8 * near);
	moss *= smoothstep(0.03, 0.16, green);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	float clean = big.w * mix(1.0, 0.45 + 0.66 * fine.w, 0.4 + 0.6 * near);
	vec3 bone = mix(vec3(l) * vec3(1.16, 1.0, 0.74), c, 0.55);
	bone = mix(bone * vec3(0.30, 0.24, 0.17), bone * 1.28, smoothstep(0.22, 0.95, clean));
	bone *= mix(vec3(0.80, 0.86, 0.90), vec3(1.10, 1.03, 0.94), smoothstep(0.45, 0.72, h1));
	float tuft = h2 * 0.7 + h1 * 0.5;
	vec3 grass = mix(vec3(0.012, 0.026, 0.006), vec3(0.085, 0.125, 0.030), smoothstep(0.5, 0.95, tuft)) * mix(0.75, 1.2, fine.w);
	c = mix(bone, grass, moss);
	vec3 tilt = big.xyz * 1.35 + fine.xyz * mix(0.25, 1.0, near) * mix(0.8, 1.6, moss);
	vec3 m = normalize(g + tilt - g * dot(tilt, g));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(m, 0.0)).xyz);
	ALBEDO = c;
	AO = mix(0.5, 1.0, clean);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(mix(0.9, 0.62, clean * h1), 0.97, moss);
	SPECULAR = mix(0.35, 0.15, moss);
}
