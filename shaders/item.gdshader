// Drops, shots, blades and enemy gear made in Blender (item_kit.gd, 2026-12-22). One material for
// all of them: the colours are painted on the corners (already linear) and the corner's alpha says
// what it is: 0 matte, about 0.12 shiny, 0.5 soft glow, 1 full glow.
// The glow stays below pure white, so a shot or a coin keeps its colour.
shader_type spatial;

uniform vec4 tint : source_color = vec4(1.0);   // colour of the glowing parts painted white
uniform float energy = 1.0;
uniform float fill = 0.0;      // a little light of its own, so dark parts read in the caves
uniform float beat = 0.12;     // how much the glow breathes

varying float ph;

void vertex() {
	ph = MODEL_MATRIX[3].x * 1.3 + MODEL_MATRIX[3].z * 0.9;
}

void fragment() {
	float g = COLOR.a > 0.3 ? COLOR.a : 0.0;
	float shiny = COLOR.a > 0.05 && COLOR.a < 0.3 ? 1.0 : 0.0;
	vec3 c = COLOR.rgb * mix(vec3(1.0), tint.rgb, g > 0.0 ? 1.0 : 0.0);
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float pulse = 1.0 + beat * sin(TIME * 3.0 + ph);
	// glowing parts are brighter where they face you: they look round instead of flat
	ALBEDO = c * (1.0 - 0.75 * g);
	EMISSION = c * g * energy * (0.55 + 0.85 * ndv) * pulse + c * fill + c * shiny * 0.22;
	ROUGHNESS = mix(0.85, 0.28, shiny);
	SPECULAR = mix(0.3, 0.8, shiny);
	RIM = 0.35 * (1.0 - g);
	RIM_TINT = 0.6;
}
