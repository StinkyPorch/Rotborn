// A ball of gathering light (Fx.charge, 2026-12-22): bright at the edge, clear in the middle, so
// you still see who is about to fire. Streaks run inward.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
varying vec3 q;

void vertex() {
	q = VERTEX;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 1.6);
	float core = pow(ndv, 9.0);
	float run = 0.75 + 0.25 * sin(atan(q.z, q.x) * 6.0 + q.y * 5.0 + TIME * 22.0);
	ALBEDO = color.rgb * (rim * 1.5 * run + 0.10) + mix(color.rgb, vec3(1.0), 0.5) * core * 1.1;
	ALPHA = 1.0;
}
