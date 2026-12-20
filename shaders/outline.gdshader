shader_type spatial;
// Inverted-hull outline: draws the back faces of the mesh pushed out along the
// normals, so a thin colored rim shows around the silhouette. Used as
// material_overlay on enemies and the hero so they stand out in the dark.
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;

uniform vec4 color : source_color = vec4(1.0, 0.5, 0.25, 1.0);
uniform float width = 0.035;   // in world units, whatever the model's scale
uniform float brightness = 1.0;   // Settings > Outline strength dims it as well as thinning it

void vertex() {
	float s = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	VERTEX += normalize(NORMAL) * (width / s);
}

void fragment() {
	ALBEDO = color.rgb * brightness;
	EMISSION = color.rgb * 0.6 * brightness;
}
