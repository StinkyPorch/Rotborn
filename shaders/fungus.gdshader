// The Fungal Caverns models (models/caverns, made by tools/blender/cavern_kit.py), 2026-12-22.
// Vertex color = the model's own color with baked occlusion (sRGB numbers). UV.x = how much a
// spot glows, UV.y = how much it takes the tint (caps yes, stems and bark no). So one material per
// tint draws every mushroom, tree and ledge in that color.
shader_type spatial;

uniform vec3 tint : source_color = vec3(1.0);
uniform float tint_amount = 0.0;   // 0 = the model's own colors
uniform float glow = 0.25;
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;   // rock texture, used for grain only

uniform bool packed = false;   // merged meshes: tint, amount and glow come from UV2 (Gfx.pack_info)

varying vec3 wp;
varying float steep;
varying flat vec3 v_tint;
varying flat vec2 v_amt;   // tint amount, glow

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
vec3 unpack_tint(float v) {   // Gfx.pack: 0xRRGGBB as a number
	uint q = uint(v);   // (exact: adding 0.5 rounds up at this size and turned blue black)
	return vec3(float((q >> 16u) & 255u), float((q >> 8u) & 255u), float(q & 255u)) / 255.0;
}
void vertex() {
	v_tint = packed ? to_linear(unpack_tint(UV2.x)) : tint;
	v_amt = packed ? vec2(fract(UV2.y) * 2.0, floor(UV2.y) * 0.01) : vec2(tint_amount, glow);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	steep = 1.0 - abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
}

void fragment() {
	vec3 own = to_linear(COLOR.rgb);
	float k = clamp(UV.y, 0.0, 1.0) * v_amt.x;
	float lum = dot(own, vec3(0.3, 0.55, 0.15));
	vec3 tinted = v_tint * (lum * 1.7 + 0.02) + vec3(lum * 0.25);   // keeps the light and dark of the model
	vec3 col = mix(own, tinted, k);
	// a little life up close: fibres running down steep parts, mottling on the rest (2026-12-23)
	vec2 gu = steep > 0.55 ? vec2((wp.x + wp.z * 0.7) * 0.8, wp.y * 0.07) : wp.xz * 0.4;
	float grain = texture(detail, gu).g * 1.25;
	col *= 0.78 + 0.44 * grain;
	ALBEDO = col;
	ROUGHNESS = 0.55 + 0.35 * grain;
	SPECULAR = 0.35;
	float g = clamp(UV.x, 0.0, 1.0);
	EMISSION = mix(own, v_tint * (0.25 + lum), k) * g * v_amt.y * (0.75 + 0.5 * grain);
	RIM = 0.25;
	RIM_TINT = 0.6;
}
