// The Watcher's eye (watcher.gd): a burning iris round a slit, in a dark ball with glowing veins. It looks along its own +Z.
// The little eyes on the stalks use it too, with the lids drawn on (lid < 1).
shader_type spatial;
uniform float pupil = 0.35;      // 0 a thread, 1 wide
uniform float power = 1.0;       // how bright it burns
uniform float mood = 0.0;        // 0 amber, 1 angry red
uniform float lid = 1.0;         // the small ones: 0 shut, 1 open
uniform vec3 skin : source_color = vec3(0.16, 0.09, 0.08);
varying vec3 at;

float hash(vec3 p) { uvec3 q = uvec3(ivec3(floor(p + 0.5)) + 32768); uint h = q.x * 1597334677u ^ q.y * 3812015801u ^ q.z * 2798796415u; h = (h ^ (h >> 15u)) * 2246822519u; h ^= h >> 13u; return float(h & 65535u) / 65535.0; }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { at = normalize(VERTEX); }
void fragment() {
	vec3 n = normalize(at);
	float r = acos(clamp(n.z, -1.0, 1.0)) / 0.80;
	vec2 d = normalize(n.xy + vec2(0.0001));
	// threads of fire running outwards, slowly turning
	float fire = noise(vec3(d * 7.0, r * 2.6 - TIME * 0.55));
	fire = fire * 0.62 + 0.38 * noise(vec3(d * 17.0, r * 5.0 - TIME * 1.1));
	float ring = smoothstep(1.03, 0.90, r + (fire - 0.5) * 0.16);
	vec3 hot = mix(vec3(1.0, 0.76, 0.26), vec3(1.0, 0.52, 0.28), mood);
	vec3 mid = mix(vec3(1.0, 0.40, 0.05), vec3(1.0, 0.10, 0.03), mood);
	vec3 deep = mix(vec3(0.50, 0.07, 0.01), vec3(0.34, 0.0, 0.02), mood);
	float heat = clamp(1.15 - r * 1.05 + (fire - 0.5) * 1.1, 0.0, 1.0);
	vec3 iris = mix(deep, mid, smoothstep(0.05, 0.50, heat));
	iris = mix(iris, hot, smoothstep(0.52, 0.95, heat));
	// the slit, its edge burning
	float tall = 0.66;
	float wide = mix(0.035, 0.30, pupil) * max(0.0, 1.0 - pow(abs(n.y) / tall, 1.7));
	float slit = abs(n.x) - wide - (fire - 0.5) * 0.03;
	float hole = smoothstep(0.03, -0.01, slit) * step(0.0, n.z) * step(abs(n.y), tall);
	iris += hot * 0.9 * smoothstep(0.13, 0.0, abs(slit)) * step(abs(n.y), tall) * (1.0 - r * 0.6);
	// the white of it is not white: dark flesh with glowing veins
	float v = abs(noise(n * 5.0 + vec3(0.0, 3.0, 1.0)) - 0.5) + 0.35 * abs(noise(n * 13.0) - 0.5);
	float vein = smoothstep(0.10, 0.015, v) * smoothstep(2.6, 1.0, r);
	vec3 white = mix(vec3(0.20, 0.075, 0.045), vec3(0.34, 0.13, 0.07), noise(n * 3.0));
	white *= smoothstep(1.0, 1.28, r) * 0.75 + 0.25;
	ALBEDO = mix(white, iris * 0.35, ring) * (1.0 - hole);
	EMISSION = (mix(mid * vein * 0.9 + white * 0.25, iris * iris * (0.55 + fire * 0.75) + iris * 0.22, ring) * (1.0 - hole)) * power;
	ROUGHNESS = 0.14;
	SPECULAR = 0.7;
	if (lid < 0.995) {
		float edge = lid * 0.78 * sqrt(max(0.0, 1.0 - n.x * n.x));
		float shut = max(smoothstep(edge - 0.02, edge + 0.03, abs(n.y)), step(n.z, -0.1));
		float rim = smoothstep(0.14, 0.03, abs(n.y) - edge) * shut;
		ALBEDO = mix(ALBEDO, mix(skin, skin * 2.0, rim), shut);
		EMISSION *= 1.0 - shut;
		ROUGHNESS = mix(ROUGHNESS, 0.7, shut);
	}
}
