shader_type spatial;
// Before the see-through silhouette (xray.gdshader), 2026-12-26: draws nothing, but marks in the stencil
// buffer where some part of the hero really is on screen, so the silhouette leaves those spots alone.
// Without it a big hero's own back, shield and hammer shone through their belly.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, blend_mix;
stencil_mode write, compare_always, 4;
#include "res://shaders/hero_sway.gdshaderinc"

// (2027-01-01: cloth swings here too. Without it the spots a skirt had swung to weren't marked, and legs and weapons
// behind it shone through in pale blue)
void vertex() {
	VERTEX = swayed(VERTEX, UV2.x, MODEL_MATRIX);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
