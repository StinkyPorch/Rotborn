// Pool surface (2026-12-28): clear shallows at the shore, dark water in the middle, a net of light moving
// over it, slow rings and a lapping line of foam. It used to be one flat glowing disc.
shader_type spatial;
render_mode shadows_disabled, depth_draw_never;

uniform vec3 water_color : source_color = vec3(0.05, 0.45, 0.5);
uniform float glow = 1.0;          // 0 = plain water, 1 = glowing lake
uniform float edge_radius = 8.0;   // pool radius in metres (for the shore)

varying vec3 wpos;
varying vec3 lpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
}

float net(vec2 p, float t) {   // light through ripples: thin bright lines between dark cells
	vec2 i = p;
	float c = 0.0;
	for (int n = 1; n < 4; n++) {
		float s = t * (1.0 - 0.3 * float(n));
		i = p + vec2(cos(s - i.x) + sin(s + i.y), sin(s - i.y) + cos(s + i.x));
		c += abs(sin(i.x + s) + cos(i.y + s)) / 3.0;
	}
	return pow(clamp(1.0 - abs(c - 0.75) * 1.5, 0.0, 1.0), 5.0);
}

void fragment() {
	vec2 p = wpos.xz;
	float m = length(lpos.xz);
	float a = atan(lpos.z, lpos.x);
	float lap = sin(a * 5.0 + TIME * 0.7) * 0.5 + sin(a * 11.0 - TIME * 0.9) * 0.3 + sin(a * 19.0 + TIME * 0.5) * 0.2;
	vec2 mid = wpos.xz - lpos.xz;                        // (every pool its own outline)
	float bay = sin(a * 3.0 + mid.x) * 0.45 + sin(a * 5.0 + mid.y) * 0.3 + sin(a * 9.0 + mid.x * 2.0) * 0.15;
	float shore = edge_radius * (0.95 + 0.05 * bay) - m; // metres to the edge
	float deep = smoothstep(0.0, edge_radius * 0.62, shore + lap * 0.12);
	float lines = net(p * 1.25, TIME * 0.55);
	float fine = net(p * 2.6 + 7.0, TIME * 0.8);
	float rings = pow(0.5 + 0.5 * sin(m * 3.2 - TIME * 1.4 + lap * 0.8), 10.0) * 0.25;
	float foam = smoothstep(0.07, 0.02, abs(shore - 0.2 - lap * 0.09)) * 0.6 + smoothstep(0.07, 0.02, shore) * 0.7;
	vec3 shallow = mix(water_color, vec3(0.75, 1.0, 0.95), 0.10);
	vec3 col = mix(shallow * 0.32, water_color * vec3(0.05, 0.14, 0.22), deep);
	float light = lines * mix(0.75, 0.42, deep) + fine * 0.18 + rings * deep;
	ALBEDO = mix(col, vec3(0.8, 1.0, 0.95), foam * 0.6);
	EMISSION = (col * 0.35 + shallow * light * 0.42) * (0.35 + 0.4 * glow) + vec3(0.5, 0.9, 0.85) * foam * 0.16 * (0.4 + glow * 0.4);
	vec2 tilt = vec2(sin(p.x * 2.3 + TIME) + sin(p.y * 3.1 - TIME * 1.3), cos(p.y * 2.1 - TIME * 0.9) + cos(p.x * 2.9 + TIME * 1.1)) * 0.025;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
	ROUGHNESS = 0.12 + foam * 0.5;
	SPECULAR = 0.5;
	METALLIC = 0.0;
	ALPHA = smoothstep(0.0, 0.03, shore) * max(mix(0.45, 0.94, smoothstep(0.0, edge_radius * 0.4, shore)), foam);   // (the stones show through the shallows)
}
