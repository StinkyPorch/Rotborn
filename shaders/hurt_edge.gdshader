// Just hit (hud.gd struck): a red edge, strongest on the side the blow came from. way: that side, up is ahead; zero: all round.
shader_type canvas_item;

uniform vec2 way = vec2(0.0);

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float rim = smoothstep(0.62, 1.2, length(q * vec2(0.92, 0.98)));
	float side = smoothstep(0.15, 0.95, dot(normalize(q + vec2(0.0001)), way));
	float k = mix(1.0, 0.3 + 0.9 * side, step(0.01, dot(way, way)));
	COLOR = vec4(0.78, 0.03, 0.02, clamp(rim * k, 0.0, 1.0) * COLOR.a);
}
