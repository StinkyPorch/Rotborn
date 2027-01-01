// Living roots (mycelium.gd, 2027-01-01): dark, wet cords with moss on their backs. A heartbeat runs out along them from the
// bulb they grow from: the cord swells and the light inside comes through.
//   UV: round the cord (0..1, 0.5 = its back) and along it in metres;  UV2: metres from the bulb, thickness;  COLOR: the light, a = 1 on a bulb
shader_type spatial;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;   // textures/caverns/noises.png
uniform float power = 0.42;
varying float beat;
varying float thick;

float lub(float t) {   // two knocks and a rest
	t = fract(t);
	return exp(-pow((t - 0.16) * 11.0, 2.0)) + 0.55 * exp(-pow((t - 0.40) * 10.0, 2.0));
}
void vertex() {
	beat = lub(TIME * 0.42 - UV2.x * 0.075);
	thick = UV2.y;
	VERTEX += NORMAL * (thick * 0.16 * beat + 0.004);
}
void fragment() {
	vec2 q = vec2(UV.x, UV.y * 0.35);
	vec4 a = texture(noises, q * vec2(1.0, 0.45) + COLOR.rg * 0.37);
	vec4 b = texture(noises, q * vec2(3.0, 2.6) + 0.41);
	float bulb = COLOR.a;
	float back = smoothstep(0.50, 0.10, abs(UV.x - 0.5)) * (1.0 - bulb);
	// a few strands wound round each other, light in the seams between them
	float turn = UV.x * 2.0 + UV.y * 0.16 + (a.g - 0.5) * 0.9;
	float cord = abs(fract(turn) - 0.5) * 2.0;
	float seam = smoothstep(0.10, 0.0, cord) * (1.0 - bulb);
	float shade = smoothstep(0.0, 0.7, cord);
	float moss = smoothstep(0.56, 0.68, a.r * 0.55 + b.g * 0.35 + back * 0.20) * (1.0 - bulb);
	vec3 skin = mix(vec3(0.050, 0.032, 0.036), vec3(0.215, 0.140, 0.120), shade * 0.65 + b.r * 0.45);
	skin = mix(skin, COLOR.rgb * 0.16, 0.10);
	skin = mix(skin, vec3(0.055, 0.105, 0.030) * (0.5 + b.b * 1.2), moss);
	// a bulb: dark leathery top, light gathering low down in its flesh, pale freckles
	float low = smoothstep(0.55, -0.35, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + (a.b - 0.5) * 0.9);
	vec3 flesh = mix(vec3(0.085, 0.045, 0.060), COLOR.rgb * 0.42, low * 0.8) * (0.65 + b.r * 0.7);
	float spot = smoothstep(0.66, 0.74, b.b) * bulb;
	skin = mix(skin, flesh, bulb);
	vec3 hot = COLOR.rgb * COLOR.rgb;   // (deeper than the plain colour: bright ones went white)
	vec3 light = hot * (seam * (0.45 + 2.1 * beat) + beat * 0.10 * shade) * (1.0 - moss * 0.75);
	light += bulb * (hot * low * (0.55 + 1.5 * beat) + COLOR.rgb * spot * (0.25 + 0.7 * beat));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = skin;
	EMISSION = (light + hot * rim * (0.05 + 0.22 * beat)) * power + skin * vec3(0.10, 0.16, 0.18);
	ROUGHNESS = mix(0.72, 0.95, moss);
	SPECULAR = 0.25;
}
