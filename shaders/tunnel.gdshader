// The rock of the underground tunnels (2026-12-29): the cavern's own rock (sediment.gdshader, same colours)
// with glowing mycelium grown over walls and roof, in the tunnel's colour, and light running along it.
// The mesh (tunnel_rock.gd) says where on the wall a spot is: UV = metres along the wall, metres up it;
// COLOR = the tunnel's colour, alpha = how much may grow there.
shader_type spatial;

#include "res://shaders/cavern_regions.gdshaderinc"

uniform sampler2D chisel : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;   // broken rock modelled in Blender (cavern_ground.py): slopes, occlusion, height
uniform float chisel_amount = 0.0;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 0.22;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;   // soft noises (textures/caverns/noises.png)
uniform float brightness = 1.05;
uniform vec3 moss_color : source_color = vec3(0.09, 0.15, 0.05);

varying vec3 wp;
varying vec3 wn;

const float BAND = 2.75;    // metres of wall each trunk has: one at hip height, one overhead, one on the roof
const float STEP = 1.3;     // a side thread about every so often

// (whole-number hash and trunk as in altar.gdshader)
uvec2 hash_u2(vec2 p) {
	uvec2 q = uvec2(ivec2(round(p * 10.0)) + 1000000);
	q = q * 1664525u + 1013904223u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	q ^= q >> 16u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	return q ^ (q >> 16u);
}
float hash21(vec2 p) { return float(hash_u2(p).x & 0xFFFFFFu) / 16777216.0; }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
// how far up or down its band trunk id runs, u metres along the wall
float trunk(float u, float id) {
	return (vnoise(vec2(u * 0.4, id * 7.0)) - 0.5) * 1.75 + (vnoise(vec2(u * 1.15, id * 7.0 + 3.0)) - 0.5) * 0.42;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// grain from the rock texture, projected from the three axes
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw = max(bw / (bw.x + bw.y + bw.z) - 0.02, 0.0);
	bw /= bw.x + bw.y + bw.z;
	// only the sides that show here are read (240 fps: most rock faces one way, so a third of the reads);
	// with the slopes worked out beforehand, because they aren't known inside an if
	vec3 dx = dFdx(wp);
	vec3 dy = dFdy(wp);
	vec4 na = vec4(0.0);
	vec4 nb = vec4(0.0);
	vec3 td = vec3(0.0);
	vec4 ch = vec4(0.0);
	vec3 add = vec3(0.0);
	const float SOFT = 2.2974 / 13.0;   // the chisel's texture, a little blurred (was a bias of 1.2)
	if (bw.x > 0.0) {
		na += textureGrad(noises, wp.zy / 43.0, dx.zy / 43.0, dy.zy / 43.0) * bw.x;
		nb += textureGrad(noises, wp.yz / 13.0 + 0.3, dx.yz / 13.0, dy.yz / 13.0) * bw.x;
		td += textureGrad(detail, wp.zy * detail_scale, dx.zy * detail_scale, dy.zy * detail_scale).rgb * bw.x;
		if (chisel_amount > 0.0) {
			vec4 c = textureGrad(chisel, vec2(wp.z, -wp.y) / 13.0, vec2(dx.z, -dx.y) * SOFT, vec2(dy.z, -dy.y) * SOFT);
			vec2 s = c.xy * 2.0 - 1.0;
			add += vec3(0.0, -s.y, s.x) * bw.x;
			ch += c * bw.x;
		}
	}
	if (bw.y > 0.0) {
		na += textureGrad(noises, wp.xz / 43.0, dx.xz / 43.0, dy.xz / 43.0) * bw.y;
		nb += textureGrad(noises, wp.xz / 13.0 + 0.3, dx.xz / 13.0, dy.xz / 13.0) * bw.y;
		td += textureGrad(detail, wp.xz * detail_scale, dx.xz * detail_scale, dy.xz * detail_scale).rgb * bw.y;
		if (chisel_amount > 0.0) {
			vec4 c = textureGrad(chisel, wp.xz / 13.0, dx.xz * SOFT, dy.xz * SOFT);
			vec2 s = c.xy * 2.0 - 1.0;
			add += vec3(s.x, 0.0, s.y) * bw.y;
			ch += c * bw.y;
		}
	}
	if (bw.z > 0.0) {
		na += textureGrad(noises, wp.xy / 43.0, dx.xy / 43.0, dy.xy / 43.0) * bw.z;
		nb += textureGrad(noises, wp.yx / 13.0 + 0.3, dx.yx / 13.0, dy.yx / 13.0) * bw.z;
		td += textureGrad(detail, wp.xy * detail_scale, dx.xy * detail_scale, dy.xy * detail_scale).rgb * bw.z;
		if (chisel_amount > 0.0) {
			vec4 c = textureGrad(chisel, vec2(wp.x, -wp.y) / 13.0, vec2(dx.x, -dx.y) * SOFT, vec2(dy.x, -dy.y) * SOFT);
			vec2 s = c.xy * 2.0 - 1.0;
			add += vec3(s.x, -s.y, 0.0) * bw.z;
			ch += c * bw.z;
		}
	}
	// wide, soft clouds of colour; no lines, no layers
	vec3 col = mix(vec3(0.31, 0.235, 0.165), vec3(0.47, 0.37, 0.25), smoothstep(0.25, 0.75, na.r * 0.6 + nb.g * 0.4));
	col = mix(col, vec3(0.45, 0.29, 0.18), 0.5 * smoothstep(0.35, 0.8, na.g));   // rust
	col *= 0.88 + 0.24 * nb.b;
	col = mix(col, vec3(0.33, 0.33, 0.31), 0.45 * smoothstep(0.4, 0.75, na.g));
	col *= 0.88 + 0.24 * nb.b;
	float lum = dot(td, vec3(0.333));
	col *= 0.45 + 1.15 * lum;
	vec4 reg = region_at(wp.xz);
	col *= mix(vec3(1.0), region_stone(reg), 0.8);
	if (chisel_amount > 0.0) {   // (2026-12-22)
		vec3 nn = normalize(wn + add * chisel_amount);
		NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
		col *= mix(1.0, (0.5 + 0.5 * ch.z) * (0.75 + 0.5 * ch.w), 0.6);
	}

	// moss: on faces that point up, and creeping up the foot of every wall
	float up = smoothstep(0.5, 0.9, wn.y);
	// from the nearest floor (the tunnels are 8.5 m down), fading out softly
	float hi = min(abs(wp.y), abs(wp.y + 8.5));
	float patchy = na.b * 0.5 + nb.r * 0.5;
	float foot = smoothstep(0.0, 0.42, patchy + 0.3 - hi * 0.28) * (1.0 - smoothstep(1.8, 3.6, hi)) * step(wn.y, 0.62);
	float moss = clamp(max(up * smoothstep(0.3, 0.6, patchy + 0.1), foot * 0.5), 0.0, 1.0);
	col = mix(col * brightness, moss_color * region_moss(reg) * (0.7 + 0.6 * lum), moss);




	// ---- the mycelium ----
	float u = UV.x;
	float t = UV.y / BAND;
	float id = floor(t);
	float x = (t - id - 0.5) * BAND;
	float path = trunk(u, id);
	float bend = (trunk(u + 0.06, id) - path) / 0.06;
	float d = abs(x - path) / sqrt(1.0 + bend * bend);
	float px = min(fwidth(UV.y) + min(fwidth(u), 0.1) * 0.5, 0.2);
	float thick = 0.03 * (0.5 + 1.0 * vnoise(vec2(u * 1.7, id + 40.0)));
	float lush = 0.12 + 0.88 * smoothstep(0.32, 0.6, vnoise(vec2(u * 0.17, id * 3.0 + 70.0)));   // thick growth here, hardly any there
	float core = 1.0 - smoothstep(thick * 0.5, thick + px, d);
	float near = d;
	float b0 = floor(u / STEP);
	for (int i = 0; i < 2; i++) {   // side threads: each leaves the trunk, climbs away and thins out
		float bi = b0 - float(i);
		float h1 = hash21(vec2(bi, id * 3.0 + 1.0));
		float u0 = (bi + h1 * 0.6) * STEP;
		float on = (u - u0) / (STEP * (0.8 + 0.6 * h1));
		if (on > 0.0 && on < 1.0) {
			float way = hash21(vec2(bi, id * 3.0 + 2.0)) < 0.5 ? -1.0 : 1.0;
			float bx = trunk(u0, id) + way * pow(on, 0.7) * (0.6 + 0.5 * h1) + (vnoise(vec2(u * 3.6, bi + id * 9.0)) - 0.5) * 0.28 * on;
			float bd = abs(x - bx) * 0.72;
			float bt = 0.017 * (1.0 - on);
			core = max(core, (1.0 - smoothstep(bt * 0.4, bt + px * 0.8, bd)) * (1.0 - on * on));
			near = min(near, bd + on * 0.12);
		}
	}
	// beads: young caps budding on the trunk
	float bu = floor(u / 0.8);
	float h2 = hash21(vec2(bu, id * 5.0 + 9.0));
	float cu = (bu + 0.2 + 0.6 * h2) * 0.8;
	float br = 0.05 + 0.06 * fract(h2 * 7.3);
	float bead = length(vec2(u - cu, x - trunk(cu, id) - (fract(h2 * 3.7) - 0.5) * 0.22));
	float bud = (1.0 - smoothstep(br - px, br + px * 0.5, bead)) * step(0.35, h2) * (0.55 + 0.45 * smoothstep(0.0, br, bead));
	near = min(near, max(bead - br, 0.0) + step(h2, 0.35) * 9.0);
	// hair-fine threads close to the bigger ones
	vec2 q = vec2(u, x + id * 5.0) * 2.7;
	q += (vec2(vnoise(q * 0.9), vnoise(q * 0.9 + 17.0)) - 0.5) * 1.6;
	float web = abs(vnoise(q) - 0.5);
	web *= px / max(fwidth(web), 0.0001);   // (metres to the middle of the thread)
	float hair = (1.0 - smoothstep(0.003, 0.009 + px, web)) * (1.0 - smoothstep(0.08, 0.6, near)) * (1.0 - smoothstep(0.015, 0.06, px));
	float grown = COLOR.a * (1.0 - smoothstep(BAND * 0.4, BAND * 0.5, abs(x))) * smoothstep(0.1, 0.7, UV.y) * lush;
	core *= grown;
	bud *= grown;
	hair *= grown;
	float halo = (exp(-near * 15.0) * 0.42 + exp(-near * 3.6) * 0.17) * grown;
	// light running along the threads, one soft pulse after another
	float run = fract(u * 0.075 - TIME * 0.17 + id * 0.37 + 0.06 * vnoise(vec2(u * 0.7, id)));
	float pulse = exp(-pow((run - 0.5) * 6.5, 2.0));
	float beat = 0.55 + 0.75 * pulse;
	float seam = (1.0 - smoothstep(0.02, 0.11, near)) * grown;   // the damp groove they lie in
	col *= 1.0 - 0.5 * seam;

	// dark where the wall meets the floor; hollows a little darker than what stands out
	float foot_shade = 1.0 - 0.45 * exp(-max(wp.y + 8.5, 0.0) * 3.2);
	vec3 rg = region_glow(reg);
	vec3 own = pow(clamp(COLOR.rgb, 0.0, 1.0), vec3(2.2))   /* (2027-01-01: at the edge of a face it slips under 0: one broken pixel, and the glow made a white ball of it) */;
	float bright = max(dot(own, vec3(0.2126, 0.7152, 0.0722)), 0.05);
	vec3 lit = own * clamp(pow(0.3 / bright, 0.6), 0.5, 1.2);   // (green and yellow look far brighter than violet)
	vec3 breath = mix(rg, own, 0.6) * 0.6 + 0.4;
	float alive = smoothstep(0.62, 0.78, vnoise(vec2(u * 0.11 + 31.0, id * 5.0)));
	EMISSION = breath * col * foot_shade * (0.17 + 0.10 * smoothstep(0.1, 0.9, -wn.y))   // (undersides a little more, or they turn black)
		+ (lit * core * 0.10 + lit * bud * 0.30 + lit * halo * 0.10) * beat * alive;
	// (2027-01-01) the threads are roots now, dull bark with a little of the tunnel's colour in it; only here and there one is alive
	vec3 bark = mix(vec3(0.10, 0.065, 0.045), own, 0.10) * (0.7 + 0.6 * lum);
	col = mix(col, bark, clamp(core * 0.85 + hair * 0.35, 0.0, 1.0));
	col = mix(col, mix(vec3(0.42, 0.33, 0.24), own, 0.25) * 0.8, bud * 0.8);

	EMISSION = clamp(EMISSION, 0.0, 4.0);
	ALBEDO = clamp(col * foot_shade, 0.0, 1.0);
	ROUGHNESS = mix(mix(0.6, 0.9, smoothstep(0.0, 3.0, wp.y + 8.5)), 1.0, moss);
}
