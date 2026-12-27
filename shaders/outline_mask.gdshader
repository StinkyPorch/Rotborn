shader_type spatial;
// First pass of the outline (2026-12-19): draws nothing you can see, but marks every pixel the
// model covers in the stencil buffer. The outline (outline.gdshader) then only draws where
// nothing is marked, so it can't leak across the model's own body as stray lines where an arm
// or the bow crosses the torso. Depth test is off so the mark covers the whole silhouette.
// The reference (1 here) is swapped per use in Enemy.outline_mat: enemies 1, hero 2, so the
// hero's and an enemy's outlines still show where they overlap.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, blend_mix;
stencil_mode write, compare_always, 1;
#include "res://shaders/hero_sway.gdshaderinc"

void vertex() {
	VERTEX = swayed(VERTEX, UV2.x, MODEL_MATRIX);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
