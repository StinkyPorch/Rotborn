// Worked stone for the ruins (walls, arches, columns, obelisks, the buried temple), 2026-12-18,
// redone 2026-12-28: courses with sunken joints, pale worn edges, pits, moss in clumps, and enough
// of the cavern's own light in the shade that a wall seen from behind is stone, not a black shape.
// World space, so merged pieces line up and nothing needs UVs. Much of the map is this, so all the
// noise is read from textures, in the one plane the face lies in (four reads).
shader_type spatial;

uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noises : filter_linear_mipmap, repeat_enable;   // soft noises (textures/caverns/noises.png)
uniform vec3 stone : source_color = vec3(0.6, 0.56, 0.49);
uniform vec3 moss_color : source_color = vec3(0.16, 0.25, 0.07);
uniform vec2 block = vec2(0.95, 0.48);   // block length and course height (m)
uniform float courses = 1.0;   // 0 = one whole piece (columns, obelisks)
uniform float all_moss = 0.0;  // 1 = a cushion of moss

varying vec3 wp;
varying vec3 wn;

// Whole-number hash: the usual fract(sin(x) * 43758.5) rounds differently from cell to cell on some
// graphics cards and leaves straight seams in the pattern (same fix as floor.gdshader).
float hash21(vec2 p) {
	uvec2 q = uvec2(ivec2(round(p * 10.0)) + 1000000);
	q = q * 1664525u + 1013904223u;
	q.x += q.y * 1664525u;
	q.y += q.x * 1664525u;
	q ^= q >> 16u;
	q.x += q.y * 1664525u;
	return float((q.x ^ (q.x >> 16u)) & 0xFFFFFFu) / 16777216.0;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// the plane the face lies nearest to
	vec3 dx = dFdx(wp);
	vec3 dy = dFdy(wp);
	bool flat_top = abs(wn.y) > 0.72;
	vec2 along = flat_top || abs(wn.z) >= abs(wn.x) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);   // (one of two: following the normal itself left strips on round pieces)
	vec2 q = vec2(dot(wp.xz, along), flat_top ? wp.z : wp.y);
	vec2 qx = vec2(dot(dx.xz, along), flat_top ? dx.z : dx.y);
	vec2 qy = vec2(dot(dy.xz, along), flat_top ? dy.z : dy.y);
	float lum = dot(textureGrad(detail, q * 0.42, qx * 0.42, qy * 0.42).rgb, vec3(0.333));
	vec4 big = textureGrad(noises, q / 11.0 + 0.3, qx / 11.0, qy / 11.0);
	vec4 mid = textureGrad(noises, q / 2.6, qx / 2.6, qy / 2.6);
	vec4 fine = textureGrad(noises, q.yx / 0.62, qx.yx / 0.62, qy.yx / 0.62);
	float side = flat_top ? 0.0 : 1.0;

	// courses, their joints knocked about and packed with dirt
	float row = floor(q.y / block.y);
	float u = q.x / block.x + fract(row * 0.5) + hash21(vec2(row, 3.0)) * 0.3;
	vec2 cell = vec2(floor(u), row);
	vec2 f = vec2(fract(u), fract(q.y / block.y));
	float gap = min(min(f.x, 1.0 - f.x) * block.x, min(f.y, 1.0 - f.y) * block.y) + (mid.g - 0.5) * 0.06;
	float bend = length(fwidth(wn)) / max(length(dx) + length(dy), 0.0001);   // how round the surface is here
	float laid = courses * (1.0 - smoothstep(0.3, 1.2, bend));
	float joint = (1.0 - smoothstep(-0.005, 0.05, gap)) * laid;
	float lip = smoothstep(0.03, 0.06, gap) * (1.0 - smoothstep(0.06, 0.13, gap)) * laid;
	float rnd = mix(0.55, hash21(cell + 0.5), laid);
	float pit = smoothstep(0.60, 0.72, fine.r) * smoothstep(0.42, 0.6, mid.b);

	vec3 col = stone * (0.76 + 0.4 * rnd) * (0.42 + 1.05 * lum) * (0.72 + 0.56 * big.g);
	col *= mix(vec3(1.0), vec3(0.88, 0.97, 1.08), smoothstep(0.4, 0.65, big.b));   // cooler stretches
	col *= 1.0 + 0.25 * lip + 0.3 * smoothstep(1.5, 6.0, bend) * courses;   // worn pale edges
	col *= (1.0 - 0.6 * joint) * (1.0 - 0.45 * pit);

	// moss: up from the ground, over the tops, in the joints and in patches, always in clumps
	float tuft = fine.g * 0.55 + fine.b * 0.45;
	float low = min(abs(wp.y), abs(wp.y + 6.0));   // from the nearest floor (the tunnels are 6 m down)
	float moss = smoothstep(0.55, 0.9, wn.y) * smoothstep(0.34, 0.52, mid.r * 0.5 + big.r * 0.5);
	moss = max(moss, 1.0 - smoothstep(0.0, 0.5 + 1.9 * mid.g * big.r * 2.0, low));
	moss = max(moss, smoothstep(0.55, 0.68, mid.r * 0.55 + big.b * 0.45));
	moss = max(moss, joint * 0.7 * smoothstep(0.4, 0.55, big.r));
	moss = smoothstep(0.32, 0.56, moss * (0.45 + tuft));
	moss = mix(moss, 1.0, all_moss);
	vec3 green = moss_color * mix(vec3(0.75, 0.85, 0.9), vec3(1.75, 1.5, 0.9), smoothstep(0.35, 0.65, mid.b));
	col = mix(col, green * (0.12 + 1.5 * tuft * tuft + 0.8 * lum), moss);

	// relief, up close only: the slope of all that, from its change across the screen
	float close = 1.0 - smoothstep(9.0, 20.0, -VERTEX.z);
	if (close > 0.0) {
		float height = (0.035 * lum - 0.04 * joint - 0.012 * pit) * (1.0 - moss) + moss * (0.02 + 0.05 * tuft);
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 r1 = cross(py, NORMAL);
		vec3 r2 = cross(NORMAL, px);
		float det = dot(px, r1);
		vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2) * close;
		slope *= min(1.0, 0.9 * abs(det) / max(length(slope), 1e-12));
		NORMAL = normalize(max(abs(det), 1e-12) * NORMAL - slope);
	}

	ALBEDO = col * COLOR.rgb;   // (vertex color: joints and flutes of the Blender ruins, white on plain shapes)
	ROUGHNESS = mix(0.8, 1.0, moss);
	SPECULAR = 0.3;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = ALBEDO * vec3(0.62, 0.86, 0.88) * (0.16 + 0.3 * edge * edge * edge);   // the cavern's light in the shade
}
