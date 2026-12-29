// Moth wings (2026-12-28): a thin skin with light coming through, dark veins fanning out from the root, eyespots.
// They were flat black. The corner colours of models/monsters/RotMoth.glb say where on the wing a spot is:
// r out from the body, g front to back, b 1 front wing, 0 hind wing.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint = vec4(1.0);
uniform vec3 inner : source_color = vec3(0.30, 0.10, 0.55);
uniform vec3 outer : source_color = vec3(1.0, 0.36, 0.42);
uniform vec4 rims = vec4(1.0, 1.0, 1.0, 0.0);   // alpha: how much the painted rims and spots take this colour
uniform float light = 0.45;

void fragment() {
	vec3 band = texture(tex, UV).rgb;                      // the painted rims and spots
	band = mix(band, max(band.r, max(band.g, band.b)) * rims.rgb, rims.a);
	float painted = smoothstep(0.12, 0.3, max(band.r, max(band.g, band.b)));
	vec2 p = vec2(COLOR.r * 1.1, COLOR.g * 1.8 - 0.9) - vec2(0.08, mix(-0.14, 0.08, COLOR.b));
	float r = length(p);
	float a = atan(p.y, p.x) + 0.05 * sin(r * 14.0);
	float far = smoothstep(26.0, 9.0, length(VERTEX));     // (no thin lines where they would only shimmer)
	float fan = abs(fract(a * 3.4) - 0.5) * r / 3.4;       // metres from the nearest vein
	float cross_ = abs(fract(r * 5.5 + 0.35 * sin(a * 10.7)) - 0.5) / 5.5;
	float line = max(smoothstep(0.013, 0.006, fan), 0.7 * smoothstep(0.008, 0.003, cross_) * smoothstep(0.2, 0.4, r));
	line *= mix(0.35, 1.0, far);
	float out_ = smoothstep(0.12, 0.85, r);
	vec3 skin = mix(inner, outer, out_ * out_) * (0.75 + 0.25 * smoothstep(0.0, 0.05, fan));
	skin = mix(skin, skin * 0.08, line);
	vec3 c = mix(skin, band, painted) * tint.rgb;
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = c * 0.7;
	EMISSION = c * light * (1.0 + 0.8 * f * f) * mix(1.0, 1.25, painted);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
}
