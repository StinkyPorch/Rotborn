// Stone and metal of the Blender kits (map_kit.gd, 2026-12-22): the colours and soft shadows are
// painted on the corners (already linear), the grain comes from the rock texture in world space.
shader_type spatial;

uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float grain = 0.75;
uniform float lift = 0.0;   // light of its own, for the dark of the tunnels

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a = abs(wn);
	vec2 uv = a.y > a.x && a.y > a.z ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	float lum = dot(texture(detail, uv * 0.4).rgb, vec3(0.333));
	ALBEDO = COLOR.rgb * mix(1.0, 0.5 + 1.5 * lum, grain);
	EMISSION = ALBEDO * lift;
	ROUGHNESS = clamp(rough + (lum - 0.35) * 0.4, 0.05, 1.0);
	METALLIC = metal;
}
