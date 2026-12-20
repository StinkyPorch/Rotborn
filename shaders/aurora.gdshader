// Aurora curtains hanging under the cavern ceiling at night (weather.gd, 2026-12-18).
// The ribbon's UV.x runs along it, UV.y from its bottom edge (0) to the top (1).
// Additive and unlit: bright vertical rays, a crisp glowing lower hem fading upward,
// green at the hem shifting to violet higher up, the whole curtain rippling slowly.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float strength = 0.0;
uniform vec3 low_color : source_color = vec3(0.25, 1.0, 0.6);
uniform vec3 high_color : source_color = vec3(0.6, 0.3, 1.0);
uniform float seed = 0.0;

float hash(float x) { return fract(sin(x * 91.17 + seed) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

void vertex() {
	float t = TIME * 0.35 + seed;
	// ripple sideways (the ribbon's normal is horizontal) and sway the hem
	VERTEX += NORMAL * (sin(UV.x * 18.0 + t) * 1.4 + sin(UV.x * 7.0 - t * 0.6) * 2.0) * (0.4 + 0.6 * UV.y);
	VERTEX.y += sin(UV.x * 11.0 + t * 1.3) * 0.8 * (1.0 - UV.y);
}

void fragment() {
	float t = TIME * 0.25;
	float rays = noise1(UV.x * 90.0 + t * 3.0) * 0.6 + noise1(UV.x * 23.0 - t * 1.4) * 0.6;
	rays = smoothstep(0.25, 1.1, rays);
	float hem = smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.05, 0.9, UV.y));
	float glow_line = exp(-pow((UV.y - 0.06) * 22.0, 2.0)) * 0.8;
	float ends = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	float pulse = 0.75 + 0.25 * sin(UV.x * 5.0 + t * 2.0);
	vec3 col = mix(low_color, high_color, smoothstep(0.1, 0.8, UV.y + 0.15 * sin(UV.x * 9.0 + t)));
	ALBEDO = col * (hem * (0.35 + rays) + glow_line) * ends * pulse * strength * 1.6;
}
