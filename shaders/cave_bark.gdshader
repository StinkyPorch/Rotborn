// Roots and wood of the lookout caves (ring_caves.gd, ledge_marks.gd): colours in the corners, alpha says what it is
// (0 matte, .35 shiny, .7 moss or cloth, 1 glow). A fine grain keeps big pieces from looking like plastic.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;
uniform float glow = 1.5;
uniform vec3 rage = vec3(0.0);
varying vec3 r;
void vertex() {
	r = VERTEX;
}
void fragment() {
	float lit = smoothstep(0.85, 0.98, COLOR.a);
	float shiny = smoothstep(0.15, 0.3, COLOR.a) * (1.0 - smoothstep(0.45, 0.6, COLOR.a));
	float n = texture(noises, r.xy * 0.9 + r.z * 0.4).r * 0.5 + texture(noises, r.zy * 2.6 + r.x).g * 0.5;
	vec3 c = COLOR.rgb * (0.72 + 0.56 * n);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c * (1.0 - lit);
	ROUGHNESS = mix(0.9, 0.45, shiny);
	SPECULAR = mix(0.2, 0.45, shiny);
	EMISSION = COLOR.rgb * lit * glow + (c * 0.12 + c * f * (0.5 + 0.5 * dot(NORMAL, up)) * 0.9 + rage * f) * (1.0 - lit);
}
