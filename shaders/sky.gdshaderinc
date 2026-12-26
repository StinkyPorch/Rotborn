// The sky over the Fungal Caverns: spore sky and sunset by day, a galaxy by night (2026-12-23; shared 2026-12-26).
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float daylight = 1.0;      // 1 day, 0 night
uniform float overcast = 0.0;      // rain and mist
uniform float dim = 0.0;           // the Darkness omen (rounds_extra.gd)
uniform vec3 sun_dir = vec3(0.3, 0.88, 0.3);
uniform float sunset = 0.0;        // 0 the teal and violet of morning, 1 the pink and gold before dark

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n1(vec2 p) { return textureLod(noise_tex, p, 0.0).r; }
float fbm(vec2 p) { return n1(p) * 0.6 + n1(p * 2.7 + 0.31) * 0.28 + n1(p * 6.9 + 0.67) * 0.12; }

// One layer of stars on a grid: position and size by chance, some twinkle
vec3 stars(vec2 p, float grid, float share) {
	vec2 g = p * grid;
	vec2 c = floor(g);
	float h = hash(c);
	if (h > share) return vec3(0.0);
	vec2 at = vec2(hash(c + 7.1), hash(c + 3.7)) * 0.6 + 0.2;
	float d = length(fract(g) - at);
	float w = fwidth(g.x) + fwidth(g.y);
	float size = mix(0.02, 0.06, pow(hash(c + 1.9), 3.0));
	float tw = 0.7 + 0.3 * sin(TIME * (1.0 + 3.0 * hash(c + 5.0)) + h * 90.0);
	vec3 col = mix(vec3(1.0, 0.82, 0.62), vec3(0.6, 0.8, 1.0), hash(c + 9.0));
	return col * smoothstep(size + w * 0.5, size * 0.3, d) * tw * min(1.0, 0.12 / max(w, 0.02));
}

// Clouds: how thick at p, and how much sun gets to them
vec2 clouds(vec2 p, vec2 sun, float cover, float soft) {
	vec2 q = p + TIME * vec2(0.0022, 0.0009);
	float warp = n1(q * 0.5) * 0.12;
	float d = fbm(q + warp);
	float toward = fbm(q + warp + sun * 0.035);
	return vec2(smoothstep(cover, cover + soft, d), clamp(0.55 + (d - toward) * 5.0, 0.0, 1.0));
}

// Day: teal fading to violet with a pale ringed planet, turning pink and gold towards evening
vec3 day(vec3 dir, vec2 p) {
	float up = clamp(dir.y, 0.0, 1.0);
	float s = max(dot(dir, sun_dir), 0.0);
	vec2 sunp = normalize(sun_dir.xz + 0.0001);
	// the warmth starts low down and climbs
	float warm = smoothstep(0.0, 1.0, clamp(sunset * 1.4 - up * 0.4, 0.0, 1.0));
	vec3 col = mix(vec3(0.5, 0.86, 0.74), vec3(0.16, 0.5, 0.6), smoothstep(0.1, 0.6, up));
	col = mix(col, vec3(0.3, 0.24, 0.58), smoothstep(0.5, 1.0, up));
	vec3 eve = mix(vec3(1.0, 0.62, 0.36), vec3(0.76, 0.46, 0.5), smoothstep(0.1, 0.45, up));
	eve = mix(eve, vec3(0.36, 0.36, 0.56), smoothstep(0.4, 0.95, up));
	col = mix(col, eve, warm);
	float planet = 0.0;
	vec3 md = normalize(vec3(-0.42, 0.5, -0.76));   // the planet
	float ahead = dot(dir, md);
	if (ahead > 0.85) {
		vec3 mx = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
		vec2 m = vec2(dot(dir, mx), dot(dir, cross(mx, md))) / 0.17;
		float r = length(m);
		planet = smoothstep(2.3, 1.2, r);
		vec3 pale = mix(vec3(0.9, 0.95, 0.88), vec3(1.0, 0.8, 0.66), warm);
		if (r < 1.0) {
			float lit = smoothstep(-0.5, 0.9, dot(vec3(m, sqrt(1.0 - r * r)), normalize(vec3(0.6, 0.5, 0.5))));
			col = mix(col, pale * (0.75 + 0.35 * n1(m * 0.35)), lit * 0.7 * smoothstep(1.0, 0.96, r));
		}
		vec2 q = m * mat2(vec2(0.9, 0.436), vec2(-0.436, 0.9));
		float ring = length(q * vec2(1.0, 4.0));
		if (r > 1.0 || q.y < 0.0)   // (behind the planet on one side, in front of it on the other)
			col += mix(vec3(0.8, 0.75, 1.0), pale, warm) * 0.3 * smoothstep(1.25, 1.42, ring) * smoothstep(2.0, 1.75, ring) * (0.6 + 0.4 * sin(ring * 16.0));
	}
	vec2 c = clouds(p * 0.18, sunp, 0.52, 0.2);
	vec3 shade = mix(vec3(0.5, 0.5, 0.75), vec3(0.48, 0.2, 0.32), warm);
	vec3 bright = mix(vec3(0.95, 1.0, 0.92), vec3(1.0, 0.68, 0.38), warm);
	col = mix(col, mix(shade, bright, c.y), c.x * mix(0.8, 0.18, planet));   // (only wisps in front of the planet: a cloud used to cut its ring off)
	col += mix(vec3(0.7, 1.0, 0.8) * pow(s, 24.0) * 0.4, vec3(1.0, 0.6, 0.25) * pow(s, 6.0) * 0.25, warm);
	// (the colours above are as you see them on a screen; the light wants them squared)
	col = pow(col, vec3(2.2)) * 0.62;
	return mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.62, 0.68, 0.72), overcast * 0.75);
}

// Night: a galaxy across the sky, behind the aurora
vec3 night(vec3 dir, vec2 p) {
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.03, 0.09, 0.14), vec3(0.008, 0.016, 0.05), smoothstep(0.05, 0.7, up));
	float clear = 1.0 - overcast * 0.8;
	float across = dot(p, normalize(vec2(0.8, 0.6))) - 0.25;
	float cloud = fbm(p * 0.22);
	float band = exp(-pow(across * 1.15 + (cloud - 0.5) * 1.6, 2.0));
	float dust = smoothstep(0.42, 0.62, fbm(p * 0.4 + 0.4)) * exp(-across * across * 4.0);
	vec3 milk = mix(vec3(0.16, 0.12, 0.42), vec3(0.75, 0.42, 0.55), pow(band, 3.0));
	col += milk * band * (0.25 + cloud * 0.75) * (1.0 - dust * 0.75) * 0.32 * clear;
	col += vec3(0.05, 0.3, 0.4) * smoothstep(0.5, 0.75, fbm(p * 0.17 + 0.7)) * 0.2 * clear;
	col += (stars(p, 9.0, 0.35) * 1.3 + stars(p + 3.3, 22.0, 0.25 + band * 0.4) * 0.7) * clear;
	return col;
}

// The sky as seen in a direction. The roof draws it (sky.gdshader), and so does the haze over the tops of
// the walls (sky_veil.gdshader): the same colour on both, so there is no line where they meet.
vec3 sky_at(vec3 dir) {
	dir.y = abs(dir.y);
	vec2 p = dir.xz / (dir.y + 0.22);
	vec3 sky = vec3(0.0);
	if (daylight > 0.001) sky += day(dir, p) * daylight;
	if (daylight < 0.999) sky += night(dir, p) * (1.0 - daylight);
	return sky * (1.0 - dim);
}
