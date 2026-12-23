// The molten rot that rises (round_events.gd). 2026-12-23: slow plates of dark crust with a hot rim, bright
// melt welling up between them, bubbles that swell and burst, and a burning edge along everything it touches.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;
uniform vec4 hot : source_color = vec4(1.0, 0.42, 0.06, 1.0);
uniform vec4 deep : source_color = vec4(0.62, 0.05, 0.1, 1.0);
uniform vec4 crust : source_color = vec4(0.09, 0.025, 0.05, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float n(vec2 p) { return texture(noise, p).r; }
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
	vec2 q = vec2(n(p * 0.010 + t * 0.004), n(p * 0.010 - t * 0.0035 + 0.4)) - 0.5;
	float a = n(p * 0.021 + q * 0.55 + t * 0.003);           // where the crust lies
	float b = n(p * 0.075 - q * 0.8 - t * 0.006);            // its ragged edges
	float c = n(p * 0.21 + q * 1.3 + t * 0.01);              // grain
	float h = a * 0.62 + b * 0.38;
	float plate = smoothstep(0.455, 0.535, h);                 // 1 = crust
	float rim = smoothstep(0.40, 0.475, h) * (1.0 - smoothstep(0.475, 0.56, h));   // hot where a plate ends
	float crack = (1.0 - smoothstep(0.0, 0.035, abs(b - 0.5))) * plate * smoothstep(0.35, 0.6, c);
	float flow = 0.5 + 0.5 * sin((a - b) * 38.0 - t * 0.9);  // slow folds in the melt
	vec3 melt = mix(deep.rgb, hot.rgb, 0.18 + 0.45 * flow * c * 1.6);
	vec3 stone = mix(crust.rgb, deep.rgb * 0.55, 0.45 * c) * (0.75 + 0.5 * b);
	vec3 col = mix(melt, stone, plate);
	col += hot.rgb * (rim * 0.85 + crack * 0.7);
	// bubbles: one now and then in every 2.6 m
	vec2 g = p / 2.6;
	vec2 id = floor(g);
	vec2 r2 = hash2(id);
	float life = fract(t * (0.16 + 0.14 * r2.x) + r2.y);
	vec2 off = g - id - (0.3 + 0.4 * vec2(r2.y, r2.x));
	float rad = 0.06 + 0.14 * smoothstep(0.0, 0.75, life);
	float d = length(off);
	float swell = step(life, 0.78) * (1.0 - smoothstep(rad * 0.8, rad, d)) * (1.0 - plate * 0.8);
	float burst = step(0.78, life) * (1.0 - smoothstep(0.0, 0.03, abs(d - rad - (life - 0.78) * 0.9))) * (1.0 - smoothstep(0.78, 1.0, life));
	col = mix(col, mix(deep.rgb * 1.2, hot.rgb * 1.5, smoothstep(rad, 0.0, length(off + vec2(0.03)))), swell * 0.85);
	col += vec3(1.0, 0.75, 0.35) * burst * 0.9 * (1.0 - plate * 0.6);
	// a burning line where it meets walls, stems and stones (soft, about half a metre)
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 back = v.xyz / v.w;   // (only along things that stand up out of it: not over flat ground just under the surface)
	vec3 bn = normalize(cross(dFdx(back), dFdy(back)));
	float steep = 1.0 - smoothstep(0.75, 0.95, abs(dot(bn, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz))));
	float gap = max(VERTEX.z - v.z / v.w, 0.0) * max(abs(dot(normalize(VIEW), NORMAL)), 0.12);
	float edge = exp(-gap * 4.5) * mix(0.12, 1.0, steep);
	col += vec3(1.0, 0.62, 0.2) * edge * (0.75 + 0.35 * sin(t * 2.0 + c * 12.0));
	ALBEDO = col * (0.94 + 0.08 * sin(t * 1.3 + a * 9.0));
}
