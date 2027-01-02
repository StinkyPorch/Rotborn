// The molten rot that rises (round_events.gd). 2026-12-28: cooled crust broken into plates, glowing in the cracks,
// that drift, shrink and melt away where the heat wells up; bubbles; and a soft, ragged, burning shore.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;
uniform vec4 hot : source_color = vec4(1.0, 0.42, 0.06, 1.0);
uniform vec4 deep : source_color = vec4(0.62, 0.05, 0.1, 1.0);
uniform vec4 crust : source_color = vec4(0.09, 0.025, 0.05, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;   // rot_crust.png: soft, soft, distance to a crack, light on the plates
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 dry = vec3(0.0);   // a round patch it keeps off: middle x, z and radius
uniform bool wall = false;      // the edge round that patch, seen from the side
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
vec2 hash2(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + 4096);
	q = q * 1664525u + 1013904223u;
	q.x += q.y * 1664525u; q.y += q.x * 1664525u;
	q ^= q >> 16u;
	return vec2(float(q.x & 0xFFFFu), float(q.y & 0xFFFFu)) / 65536.0;
}
void fragment() {
	vec2 p = w.xz;
	float t = TIME;
	vec2 from = w.xz - dry.xy;
	if (wall) { p = vec2(atan(from.y, from.x) * dry.z, w.y * 1.5 + t * 0.25); }
	else if (dry.z > 0.0 && dot(from, from) < dry.z * dry.z) { discard; }
	// how far in front of what lies behind it: the shore
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 back = v.xyz / v.w;
	vec3 bn = normalize(cross(dFdx(back), dFdy(back)));
	float steep = 1.0 - smoothstep(0.75, 0.95, abs(dot(bn, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz))));
	float gap = max(VERTEX.z - back.z, 0.0) * max(abs(dot(normalize(VIEW), NORMAL)), 0.12);
	// four reads: a slow drift, the big shapes, the plates, the grain
	vec2 q = texture(noise, p * 0.010 + t * 0.004).rg - 0.5;
	vec2 s = texture(noise, p * 0.023 + q * 0.5 + t * 0.003).rg;
	vec4 pl = texture(noise, p * 0.052 + q * 0.22 + s * 0.06 + t * 0.0016);
	vec4 gr = texture(noise, p * 0.19 + q * 0.7 + s * 0.16 - t * 0.008);
	float swell = sin(p.x * 0.22 + s.g * 7.0 - t * 0.55) * 0.5 + sin(p.y * 0.17 - s.r * 6.0 + t * 0.43) * 0.5;   // slow heave
	float shore = exp(-gap * mix(5.0, 4.2, steep)) * mix(0.35, 1.0, steep);
	float heat = s.r * 0.66 + pl.g * 0.34 + swell * 0.025 + shore * 0.13;   // 0.35 cold ... 0.65 hot
	// a plate shrinks from its cracks inward as the heat grows, and is gone in the middle of a well
	float gone = smoothstep(0.45, 0.66, heat);
	float cut = 0.05 + gone * 1.05 + (gr.r - 0.5) * 0.30;
	float plate = smoothstep(cut, cut + 0.10, pl.b);
	float lipg = (1.0 - smoothstep(cut + 0.05, cut + 0.34, pl.b)) * plate;   // its edge still glows
	float flow = 0.5 + 0.5 * sin((s.g - gr.g * 0.45 + pl.g * 0.5) * 30.0 - t * 0.8);     // slow folds in the melt
	float skin = smoothstep(0.42, 0.66, gr.r + 0.18 * flow);                     // thin dark skin drawn over it
	vec3 melt = mix(deep.rgb * 0.95, hot.rgb, 0.08 + 0.58 * gone * (0.55 + 0.45 * flow) + 0.25 * gr.g);
	melt = mix(melt, deep.rgb * vec3(0.62, 0.5, 0.35), skin * 0.55 * (1.0 - 0.5 * gone));
	melt += vec3(1.0, 0.50, 0.10) * pow(max(gone * (1.15 - gr.r) * (0.75 + 0.25 * swell), 0.0), 3.0) * 0.55;
	vec3 stone = mix(crust.rgb * 0.45, vec3(0.150, 0.062, 0.045), pl.a * pl.a * 1.5) * (0.55 + 0.9 * gr.a);
	stone += deep.rgb * 0.05 * (1.0 + swell);
	vec3 col = mix(melt, stone, plate);
	col += hot.rgb * lipg * lipg * (0.55 + 0.25 * swell);
	// bubbles: one now and then in every 2.6 m, a glossy blister that bursts
	vec2 g = p / 2.6;
	vec2 id = floor(g);
	vec2 r2 = hash2(id);
	float life = fract(t * (0.16 + 0.14 * r2.x) + r2.y);
	vec2 off = g - id - (0.3 + 0.4 * vec2(r2.y, r2.x));
	float rad = (0.03 + 0.11 * smoothstep(0.0, 0.75, life)) * (0.6 + 0.6 * r2.x);
	float d = length(off);
	float k = d / rad;
	float blister = step(life, 0.78) * (1.0 - smoothstep(0.88, 1.0, k)) * (1.0 - plate * 0.85);
	vec3 ball = mix(deep.rgb * 0.7, hot.rgb * 1.25, smoothstep(0.2, 1.0, k)) + vec3(1.0, 0.72, 0.35) * (1.0 - smoothstep(0.0, 0.32, length(off / rad + vec2(0.35, 0.3))));
	col = mix(col, ball, blister * 0.9);
	float out_r = d - rad - (life - 0.78) * 0.5 + (gr.r - 0.5) * 0.07;
	float burst = step(0.78, life) * (1.0 - smoothstep(0.0, 0.035, abs(out_r))) * (1.0 - smoothstep(0.78, 0.95, life));
	col += vec3(1.0, 0.48, 0.12) * burst * 0.75 * (1.0 - plate * 0.7);
	// the shore: heat in a wide soft band, and a thin bright line that licks up and down
	float lick = gap * 1.5 + (gr.g - 0.5) * 0.22 + 0.05 * sin(t * 1.7 + s.r * 40.0);
	col += vec3(1.0, 0.36, 0.06) * shore * 0.42;
	col += vec3(1.0, 0.56, 0.16) * (1.0 - smoothstep(0.0, 0.17, lick)) * mix(0.30, 0.75, steep);
	ALBEDO = col;
	ALPHA = smoothstep(0.0, 0.07, gap + (gr.r - 0.5) * 0.05);   // (it thins out over the last few centimetres: no hard cut)
}
