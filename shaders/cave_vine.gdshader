// What hangs from the caves and ledges: green, lit through from behind; the ends sway (alpha: how far down)
shader_type spatial;
render_mode cull_disabled;
uniform float sway = 1.0;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a * sway;
	vec3 by = vec3(sin(TIME * 0.9 + w.x * 0.7 + w.z * 0.3 - k * 3.0), 0.0, cos(TIME * 0.75 + w.z * 0.6 - k * 3.0)) * 0.22 * k;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * by);
}
void fragment() {
	ALBEDO = COLOR.rgb * 0.85;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = COLOR.rgb * 0.5;
	EMISSION = COLOR.rgb * 0.10;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
