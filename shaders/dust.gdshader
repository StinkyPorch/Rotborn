// Dust, ash and spore smoke (Fx.burst with a dull colour, 2026-12-28; they were little six-sided balls):
// a soft lumpy cloud that always faces you, lit from above, spreading and thinning out as it goes.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec4 color : source_color = vec4(0.6, 0.55, 0.5, 1.0);
varying float near;
varying flat float seed;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float r = length(MODEL_MATRIX[0].xyz);
	seed = float(INSTANCE_ID % 17) * 1.7;
	near = smoothstep(0.8, 2.6, length(CAMERA_POSITION_WORLD - at));   // gone right in front of the camera
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(VERTEX.xy * r, 0.0, 0.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float lump = 0.12 * sin(a * 3.0 + seed) + 0.08 * sin(a * 5.0 - seed * 2.3);
	float k = clamp(1.0 - length(p) / (0.82 + lump), 0.0, 1.0);
	float wisp = 0.5 + 0.25 * sin(p.x * 5.0 + seed * 3.0) + 0.25 * sin(p.y * 6.0 - seed + p.x * 3.0);
	ALBEDO = color.rgb * (0.85 - 0.35 * p.y + 0.2 * wisp);
	ALPHA = smoothstep(0.0, 0.75, k) * mix(0.45, 0.8, wisp) * COLOR.a * near;
}
