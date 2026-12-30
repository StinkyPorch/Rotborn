shader_type spatial;
// Bulwark's shields of light (2026-12-30): one curved plate each, a bright rim, a honeycomb inside and a sheen that
// climbs. It was a flat see-through disc. Unshaded and added on top: no light of its own.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.35, 0.55, 1.0, 1.0);
instance uniform float power = 1.0;

float hex(vec2 p) {
	p = abs(p);
	return max(dot(p, vec2(0.5, 0.8660254)), p.x);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	q.x *= mix(1.0, 1.35, smoothstep(0.1, 1.0, UV.y) * smoothstep(0.1, 1.0, UV.y));   // narrower at the foot
	float edge = max(abs(q.x), abs(q.y));
	edge = max(edge, (abs(q.x) + abs(q.y)) * 0.62);   // cut corners
	float inside = 1.0 - smoothstep(0.95, 0.98, edge);
	float rim = smoothstep(0.80, 0.94, edge) * inside;
	vec2 g = vec2(1.0, 1.7320508);
	vec2 p = UV * vec2(5.0, 7.0);
	vec2 a = mod(p, g) - g * 0.5;
	vec2 b = mod(p - g * 0.5, g) - g * 0.5;
	float h = hex(dot(a, a) < dot(b, b) ? a : b);
	float net = smoothstep(0.42, 0.49, h);
	float sheen = pow(0.5 + 0.5 * sin((UV.y + TIME * 0.7) * 6.2831), 6.0);
	float k = (0.05 + 0.14 * net + 0.12 * sheen * (0.3 + net)) * inside + rim * 0.6;
	ALBEDO = mix(color.rgb, vec3(1.0), rim * 0.35);
	ALPHA = clamp(k * power, 0.0, 1.0);
}
