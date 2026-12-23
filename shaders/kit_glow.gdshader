// Embers, runes and flames of the Blender kits (map_kit.gd, 2026-12-22). Glowing parts breathe a
// little; a flame's corners carry how high up the tongue they are (alpha), for the flicker.
shader_type spatial;
render_mode unshaded;

uniform float sway = 0.0;

varying float up;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = COLOR.a * sway;
	float ph = floor(wp.x) * 1.7 + floor(wp.z) * 2.3;
	VERTEX.x += sin(TIME * 7.0 + ph + wp.y * 5.0) * 0.09 * up;
	VERTEX.z += sin(TIME * 5.3 + ph * 1.3 + wp.y * 4.0) * 0.08 * up;
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float beat = 0.88 + 0.12 * sin(TIME * mix(1.3, 9.0, sway) + wp.x * 0.7 + wp.z * 0.9);
	vec3 col = mix(COLOR.rgb, COLOR.rgb * vec3(1.0, 0.45, 0.2), clamp(up * 1.2, 0.0, 1.0));
	ALBEDO = col * 2.1 * beat;
}
