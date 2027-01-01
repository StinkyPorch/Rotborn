// The eye's tower (2027-01-01): petrified roots that swallowed the old watchtower, and the threads of
// light that climb them from the ring on the floor to the eye. One shader for all six meshes of
// models/altar/EyeTower.glb; the model carries what it needs (tools/blender/eye_tower.py):
//   COLOR r shade, g veins (1 = the thread, below .6 = its light on the bark), b way from the ring (0) to the eye (1),
//   a old stone (1), soil (.35) or root (0);  UV: round and along the root; on stone a number per piece, and 1 = floor slab.
shader_type spatial;

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // models/nature/Bark_TwistedTree.png
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // models/nature/Rocks_Diffuse.png
uniform vec3 glow : source_color = vec3(1.0, 0.5, 0.14);
uniform float power : hint_range(0.0, 3.0) = 1.0;
uniform float pulse = -1.0;   // where a bright band runs on its way up (0 the ring .. 1 the eye; below 0 none)
uniform float pulse_power = 2.0;
uniform float mood : hint_range(0.0, 1.0) = 0.0;   // 0 calm, 1 angry red
uniform vec3 root_dark : source_color = vec3(0.13, 0.10, 0.09);
uniform vec3 root_light : source_color = vec3(0.40, 0.325, 0.27);
uniform vec3 brick : source_color = vec3(0.56, 0.47, 0.38);
uniform vec3 slab : source_color = vec3(0.74, 0.67, 0.54);
uniform vec3 moss_color : source_color = vec3(0.17, 0.27, 0.08);

const vec3 EYE = vec3(0.0, 16.2, 0.0);

varying vec3 mp;   // place and way on the model
varying vec3 mn;

void vertex() {
	mp = VERTEX;
	mn = NORMAL;
}

void fragment() {
	vec3 n = normalize(mn);
	float stone = COLOR.a;
	float ao = COLOR.r;
	// one read along the root, one in the plane the face lies nearest to
	vec3 an = abs(n);
	vec2 q = an.y > 0.7 ? mp.xz : (an.x > an.z ? mp.zy : mp.xy);
	vec2 dx = an.y > 0.7 ? dFdx(mp.xz) : (an.x > an.z ? dFdx(mp.zy) : dFdx(mp.xy));
	vec2 dy = an.y > 0.7 ? dFdy(mp.xz) : (an.x > an.z ? dFdy(mp.zy) : dFdy(mp.xy));
	float lum = dot(textureGrad(detail, q * 0.55, dx * 0.55, dy * 0.55).rgb, vec3(1.8));   // (both pictures are dark: brought to about 0.4)
	bool laid = stone > 0.2;   // on stone and soil the bark's picture only serves as a wide, soft noise for the moss
	float fib = dot(textureGrad(bark, laid ? q.yx * 0.13 : UV, laid ? dx.yx * 0.13 : dFdx(UV), laid ? dy.yx * 0.13 : dFdy(UV)).rgb, vec3(1.65));

	// petrified root: dark in the creases, worn pale on the ridges, colder and greyer higher up
	float ridge = smoothstep(0.35, 0.95, ao);
	vec3 wood = mix(root_dark, root_light, clamp(ridge * 0.55 + (fib - 0.38) * 1.9, 0.0, 1.0)) * (0.55 + 0.9 * lum);
	wood *= mix(vec3(1.0), vec3(0.84, 0.92, 1.0), smoothstep(5.0, 13.0, mp.y));
	// old stone, every piece a little different
	vec3 rock = mix(brick, slab, step(0.5, UV.y)) * (0.74 + 0.45 * fract(UV.x * 7.31)) * (0.40 + 1.15 * lum);
	rock *= mix(vec3(1.0), vec3(0.85, 0.95, 1.08), step(0.6, fract(UV.x * 3.7)));
	vec3 soil = vec3(0.10, 0.075, 0.05) * (0.5 + 1.6 * lum);
	vec3 col = mix(wood, soil, smoothstep(0.1, 0.3, stone));
	col = mix(col, rock, smoothstep(0.5, 0.9, stone));

	// moss on what looks up, thick at the foot, gone above 7 m
	float low = 1.0 - smoothstep(0.8, 7.5, mp.y);
	float moss = smoothstep(0.50, 0.95, n.y + (lum - 0.42) * 0.9 + (laid ? (fib - 0.44) * 3.0 : 0.0)) * low;
	moss = max(moss, (1.0 - smoothstep(0.0, 0.9, mp.y + (0.5 - lum) * 1.3)) * 0.55 * smoothstep(0.0, 0.5, n.y + 0.3) * (laid ? smoothstep(0.34, 0.5, fib) : 1.0));
	moss *= smoothstep(0.25, 0.6, ao + 0.15);
	col = mix(col, moss_color * (0.20 + 2.2 * lum * lum + 0.4 * fib), moss * 0.9);
	col *= mix(mix(0.30, 0.45, stone), 1.0, ao);

	// the grain bends the light, near only
	float near = 1.0 - smoothstep(10.0, 26.0, -VERTEX.z);
	if (near > 0.0) {
		float h = (mix(fib * 0.018, lum * 0.010, stone)) * near;
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 r1 = cross(py, NORMAL);
		vec3 r2 = cross(NORMAL, px);
		float det = dot(px, r1);
		vec3 slope = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		slope *= min(1.0, 0.8 * abs(det) / max(length(slope), 1e-12));
		NORMAL = normalize(max(abs(det), 1e-12) * NORMAL - slope);
	}

	// the veins: light creeping up, and a band sent up by the game
	vec3 hue = mix(glow, vec3(1.0, 0.07, 0.03), mood);
	float band = pulse < 0.0 ? 0.0 : exp(-pow((COLOR.b - pulse) / 0.055, 2.0)) * pulse_power;
	float beat = 0.72 + 0.28 * sin(TIME * (1.3 + 2.5 * mood) - COLOR.b * 22.0 + mp.x * 0.3);
	float core = smoothstep(0.72, 0.95, COLOR.g);
	float halo = (1.0 - core) * COLOR.g * COLOR.g * 3.3;
	float lit = power * beat + band * 1.6;
	vec3 vein = mix(hue, vec3(1.0, 0.92, 0.75), 0.08 * (1.0 - mood) + 0.12 * min(band, 2.0)) * core * 1.35 * lit;
	vein += hue * halo * (0.10 + 0.5 * lum) * lit;

	// what the eye throws on its horns and the neck below; the cavern's teal in the shade
	vec3 to = EYE - mp;
	float d = length(to);
	float warm = clamp(dot(n, to / d) * 0.65 + 0.35, 0.0, 1.0) * 1.0 / (1.0 + pow(d / 3.4, 3.0)) * ao;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 teal = vec3(0.20, 0.62, 0.66) * (0.30 + 0.9 * rim * rim * rim) * (0.55 + 0.45 * n.y) * (0.4 + 0.6 * ao);

	ALBEDO = mix(col, hue * 0.3, core);
	ROUGHNESS = mix(mix(0.72, 0.85, stone), 1.0, moss);
	SPECULAR = 0.4 * ao;
	EMISSION = vein + (col + 0.03) * (hue * warm * 1.9 * (0.6 + 0.4 * power) + teal * 1.25);
}
