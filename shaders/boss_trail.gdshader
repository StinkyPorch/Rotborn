// The light a boss's blade leaves behind (boss_motion_king.gd): UV.x 1 fresh .. 0 gone, UV.y 0 at the grip .. 1 at the tip
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.36, 0.14);

void fragment() {
	float k = UV.x * UV.x * smoothstep(0.0, 0.7, UV.y) * (1.0 - smoothstep(0.93, 1.0, UV.y));
	ALBEDO = mix(col, vec3(1.0, 0.85, 0.55), smoothstep(0.6, 1.0, k)) * 1.6;
	ALPHA = k * 0.85;
}
