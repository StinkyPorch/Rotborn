shader_type spatial;
// See-through silhouette for the hero (2026-12-19 polish). The camera dodges walls and pillars,
// but not the decor (mushrooms, trees, ferns), which has no collision, so the hero could vanish
// behind a mushroom cap. This pass draws the hero again on top of everything, but only where
// something else is in front of it, as a faint flat silhouette. Chained after the outline
// (Player.apply_outline), so it shows whether outlines are on or off.
// Not where another part of the hero is in plain sight (marked by xray_seen.gdshader).
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, shadows_disabled, blend_mix;
stencil_mode read, compare_not_equal, 4;
#include "res://shaders/hero_sway.gdshaderinc"

uniform vec4 color : source_color = vec4(0.35, 0.95, 1.0, 1.0);
uniform float strength = 0.4;    // opacity of the silhouette
uniform float margin = 0.75;     // metres; ignores the hero's own arms, legs and bow crossing the body
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	VERTEX = swayed(VERTEX, UV2.x, MODEL_MATRIX);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_dist = -v.z / v.w;   // distance to whatever is drawn at this pixel
	float my_dist = -VERTEX.z;       // distance to this bit of the hero
	if (scene_dist > my_dist - margin) {
		discard;   // the hero is visible here: leave the normal model alone
	}
	// a little brighter at the silhouette edge so the shape reads
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = color.rgb;
	ALPHA = strength * (0.55 + 0.45 * rim);
}
