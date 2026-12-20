// Pool surface: dark water with slow glowing ripples instead of one flat glowing disc.
shader_type spatial;

uniform vec3 water_color : source_color = vec3(0.05, 0.45, 0.5);
uniform float glow = 1.0;          // 0 = plain water (crypt), 1 = glowing lake / lava
uniform float edge_radius = 8.0;   // pool radius in metres (for the fade at the shore)

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

varying vec3 wpos;
varying vec3 lpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
}

void fragment() {
	vec3 col = to_linear(water_color);
	vec2 p = wpos.xz;
	float t = TIME * 0.35;
	// two layers of soft interference ripples (cheap caustic look)
	float r = sin(p.x * 0.9 + t * 1.3) * sin(p.y * 1.1 - t) + sin((p.x + p.y) * 0.55 + t * 0.7) * 0.6;
	r = 0.5 + 0.35 * r;
	float shore = smoothstep(edge_radius, edge_radius * 0.55, length(lpos.xz));
	ALBEDO = col * 0.25;
	ROUGHNESS = 0.35;
	SPECULAR = 0.25;
	METALLIC = 0.0;
	EMISSION = col * glow * (0.25 + 0.55 * r) * mix(0.55, 1.0, shore);
}
