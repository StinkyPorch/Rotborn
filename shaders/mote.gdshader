// Sparks and glowing motes (Fx.mote_mat, 2026-12-28; they were hard little balls and diamonds that burned out
// to flat white, and hid the fight when one flew past the camera). A soft card that always faces you: a hot
// heart in a rim of its own colour. Its up axis is the way it flies, so a long card is a streak.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float hot = 0.7;       // how white the heart gets
uniform float shown = 1.0;
varying float near;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD - at;
	float far = max(length(eye), 0.001);
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 side = cross(up, eye / far);
	side = length(side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	vec3 w = at + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + up * VERTEX.y;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
	near = smoothstep(0.7, 2.2, far);   // gone right in front of the camera
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float k = clamp(1.0 - dot(p, p), 0.0, 1.0);
	float top = max(color.r, max(color.g, color.b));
	vec3 deep = pow(color.rgb / max(top, 0.001), vec3(1.9)) * top;   // its own colour, a shade richer
	float heart = smoothstep(0.55, 1.0, k);
	ALBEDO = mix(deep * 1.15, mix(color.rgb, vec3(1.0), 0.6) * 1.35, heart * hot);
	ALPHA = (k * k * 0.75 + heart * 0.25) * near * shown;
}
