shader_type canvas_item;
// Big round lettering (round_intro.gd): one colour at the top fading into another at the foot
uniform vec4 top_col : source_color = vec4(0.92, 1.0, 1.0, 1.0);
uniform vec4 low_col : source_color = vec4(0.30, 0.95, 0.95, 1.0);
uniform vec2 span = vec2(0.2, 0.4);   // screen height (0..1) of the letters' top and foot
void fragment() {
	vec3 c = mix(top_col.rgb, low_col.rgb, smoothstep(0.0, 1.0, (SCREEN_UV.y - span.x) / (span.y - span.x)));
	COLOR = vec4(c * COLOR.rgb, COLOR.a);
}
