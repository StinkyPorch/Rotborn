// Haze over the upper cavern walls (rock_skin.gd, 2026-12-26): the rock melts into the very sky behind it,
// whatever the hour and the weather. Lies on the wall's own faces, a hair closer to the camera.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled, ambient_light_disabled;

#include "res://shaders/sky.gdshaderinc"

uniform float from_y = 18.0;
uniform float to_y = 37.2;   // all sky from here up
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.9985, 1.0);
}

void fragment() {
	float up = (wp.y - from_y) / (to_y - from_y);
	// drifts and tongues, not a level line
	float n = textureLod(noise_tex, vec2(wp.x + wp.z, wp.y * 1.6) / 90.0 + TIME * 0.0012, 1.0).r - 0.5;
	up = clamp(up + n * 0.5 * smoothstep(0.0, 0.2, up) * smoothstep(1.0, 0.7, up), 0.0, 1.0);
	float k = up * up * (3.0 - 2.0 * up);
	if (k < 0.004) discard;
	ALBEDO = sky_at(normalize(wp - CAMERA_POSITION_WORLD));
	ALPHA = k;
}
