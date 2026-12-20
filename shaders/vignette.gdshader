// Darkens the edges of the screen, like torchlight falling off.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float strength = 0.65;
uniform float radius = 0.75;

void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= 1.3;
	float d = length(uv);
	float v = smoothstep(radius * 0.45, radius, d) * strength;
	COLOR = vec4(tint.rgb, v * tint.a);
}
