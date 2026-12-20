// Shared material for merged scenery and enemies (Gfx.bake). Each part's color is stored
// in the vertex colors, so dozens of single-color materials collapse into one draw call.
// Matches StandardMaterial3D as Gfx.material() set it up (sRGB colors, emission x1.8).
shader_type spatial;

uniform float glow = 0.0;      // 1 = emissive like Gfx.material(..., glow = true)
uniform float rim_amount = 0.0;
uniform float rough = 0.85;
uniform float metal = 0.0;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 col = to_linear(COLOR.rgb);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = col * 1.8 * glow;
	RIM = rim_amount;
	RIM_TINT = 0.4;
}
