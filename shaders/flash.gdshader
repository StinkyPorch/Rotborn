shader_type spatial;
// The blink of a hit (Enemy.flash_mat, 2026-12-26; it was one flat white shape you couldn't make out):
// hot along the edges, thin over what faces you, so the body stays readable while it flashes.
render_mode unshaded, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.93, 0.82, 1.0);
uniform float middle = 0.06;   // how much covers what faces you...
uniform float edge = 0.65;      // ...and the edges

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = color.rgb;
	ALPHA = mix(middle, edge, pow(1.0 - ndv, 1.3));
}
