// The Crystal Warden and the Lantern Keeper (boss_motion.gd), 2026-12-26. Three baked pictures: colour, normals,
// and a mask (red: glows, green: rough, blue: crystal). Crystals show light from inside that slides as you walk round them.
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_mask : filter_linear_mipmap, repeat_disable;
uniform vec3 rim : source_color = vec3(0.55, 0.85, 1.0);
uniform vec3 soul : source_color = vec3(0.35, 1.0, 0.7);
uniform float lift = 1.12;
instance uniform float heat = 1.0;    // how bright its light burns
instance uniform float hit = 0.0;     // just hit
instance uniform float veil = 0.0;    // hiding in its lanterns: a ghost
instance uniform float gone = 0.0;    // dead and coming apart

float rnd(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float wave(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rnd(i), rnd(i + vec2(1, 0)), f.x), mix(rnd(i + vec2(0, 1)), rnd(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 n0 = dot(NORMAL, NORMAL) > 0.25 ? NORMAL : VIEW;
	vec3 mask = texture(tex_mask, UV).rgb;
	vec3 c = texture(tex_color, UV).rgb;
	float edge = 0.0;
	if (gone > 0.0 || veil > 0.0) {
		float n = wave(UV * 70.0) * 0.65 + wave(UV * 230.0) * 0.35;
		float cut = max(gone * 1.08, 0.0);
		if (n < cut) { discard; }
		edge = gone > 0.0 ? smoothstep(0.12, 0.0, n - cut) : 0.0;
		if (veil > 0.0) {   // every other point, drifting: see-through without sorting
			float s = rnd(floor(FRAGCOORD.xy) + 3.0);
			float keep = 1.0 - veil * (0.80 - 0.35 * mask.r - 0.45 * pow(1.0 - clamp(dot(n0, VIEW), 0.0, 1.0), 2.0));
			if (s > keep) { discard; }
		}
	}
	vec3 nm = texture(tex_normal, UV).rgb;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.0;
	vec2 nn = nm.xy * 2.0 - 1.0;
	vec3 N = normalize(n0 + (TANGENT * nn.x + BINORMAL * nn.y) * 0.9 + vec3(0.00001));
	float face = clamp(dot(N, VIEW), 0.0, 1.0);
	float cr = mask.b;
	vec3 e = c * mask.r * (1.0 - 0.45 * mask.b);
	if (cr > 0.02) {   // looks into the crystal
		vec2 slide = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL)) * 0.018;
		vec3 deep = texture(tex_color, UV - slide).rgb;
		vec3 deeper = texture(tex_color, UV - slide * 2.3).rgb;
		c = mix(c, (c * 0.55 + deep * 0.45) * 0.8, cr);
		e += cr * (deeper * deeper * 0.38 + rim * pow(1.0 - face, 3.5) * 0.5);
		vec3 r = reflect(-VIEW, N);   // glints from a sky it can't really see
		float sky = smoothstep(0.25, 0.9, (INV_VIEW_MATRIX * vec4(r, 0.0)).y);
		e += cr * sky * vec3(0.18, 0.32, 0.42) * (0.4 + 0.6 * pow(1.0 - face, 2.0));
	}
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float f = pow(1.0 - face, 3.0) * (0.35 + 0.65 * clamp(dot(N, up) * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = c * lift;
	ROUGHNESS = mask.g;
	SPECULAR = mix(0.35, 0.7, cr);
	METALLIC = 0.0;
	vec3 glow = e * (0.85 * heat) + rim * f * (0.06 + l * 0.6) * (1.0 - cr * 0.5);
	glow += (c * 0.55 + rim * 0.07) * hit * (0.35 + 0.65 * (1.0 - face));
	glow = mix(glow, (soul * (0.10 + 1.1 * pow(1.0 - face, 2.0)) + e), veil * 0.85);
	EMISSION = max(glow + mix(rim, soul, 0.3) * edge * 2.5, vec3(0.0));
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	float sp = pow(max(dot(NORMAL, normalize(LIGHT + VIEW + NORMAL * 0.001)), 0.0), mix(160.0, 9.0, ROUGHNESS));
	SPECULAR_LIGHT += LIGHT_COLOR * sp * mix(0.9, 0.12, ROUGHNESS) * ATTENUATION * SPECULAR_AMOUNT;
}
