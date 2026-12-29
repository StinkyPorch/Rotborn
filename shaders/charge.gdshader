// A ball of gathering light (Fx.charge, 2026-12-22; swirls 2026-12-28): bright at the edge, clear between, so
// you still see who is about to fire. Threads of light wind round it into a hot heart.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
varying vec3 q;
varying float near;

void vertex() {
	q = VERTEX;
	near = smoothstep(0.6, 2.2, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float soft = smoothstep(0.0, 0.3, ndv);   // the outline melts away
	float rim = pow(1.0 - ndv, 2.2) * soft;
	float core = pow(ndv, 22.0);
	// two winds of threads crossing, bent by a slow wobble so no two look alike
	vec3 b = q + 0.22 * sin(q.yzx * 5.0 + vec3(TIME * 3.0, TIME * 2.3, -TIME * 2.7));
	float a = atan(b.z, b.x);
	float t1 = 0.5 + 0.5 * sin(a * 3.0 + b.y * 7.0 + TIME * 11.0);
	float t2 = 0.5 + 0.5 * sin(a * 2.0 - b.y * 9.0 - TIME * 7.0);
	float threads = pow(t1, 5.0) + 0.6 * pow(t2, 6.0);
	vec3 deep = color.rgb * color.rgb;
	ALBEDO = (mix(deep, color.rgb, 0.4) * (rim * 1.5 + threads * soft * 0.6 + pow(ndv, 5.0) * 0.35) + deep * 0.1 * soft + mix(color.rgb, vec3(1.0), 0.45) * core) * near;
	ALPHA = 1.0;
}
