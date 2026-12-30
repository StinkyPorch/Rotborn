shader_type canvas_item;
// A menu's hero (model_preview.gd): clean see-through edges and a thin dark line round the outside.

uniform float width = 1.5;   // in the picture's own pixels
uniform vec4 line : source_color = vec4(0.015, 0.01, 0.03, 0.9);

varying vec4 tint;   // fades, and the grey of a fallen hero (writing COLOR below drops them)

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	// the edge pixels come mixed with black: take that out, or there is a dirty fringe
	vec3 c = min(t.rgb / pow(max(t.a, 0.004), 1.0 / 2.2), vec3(1.0));
	float o = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * TAU / 12.0;
		o = max(o, texture(TEXTURE, UV + vec2(cos(a), sin(a)) * width * TEXTURE_PIXEL_SIZE).a);
	}
	o *= line.a * (1.0 - t.a);
	float all = t.a + o;
	COLOR = vec4((c * t.a + line.rgb * o) / max(all, 0.004), all) * tint;
}
