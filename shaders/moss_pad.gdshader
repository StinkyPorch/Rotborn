// The low moss cushions on the cavern floor (plants.gd, 2026-12-30): clumped tufts with light tips and dark gaps between,
// in the green of the moss that grows between the stones. Vertex colour = shade times the cushion's own green.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float big = texture(detail, wp.xz * 0.55).g;
	float fine = texture(detail, wp.xz * 2.1 + wp.y * 1.3).g;
	float tuft = clamp((big * 0.5 + fine * 0.8) * 1.25 - 0.12, 0.0, 1.0);
	float shade = dot(COLOR.rgb, vec3(0.3, 0.6, 0.1));
	vec3 green = mix(COLOR.rgb, vec3(0.42, 0.85, 0.16) * shade, 0.6);
	ALBEDO = green * mix(vec3(0.75, 0.95, 0.80), vec3(3.6, 3.3, 2.2), smoothstep(0.02, 0.42, tuft));
	vec3 n = NORMAL;   // (the tufts stand out)
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float d = dot(px, r1);
	vec3 g = sign(d) * (dFdx(tuft) * r1 + dFdy(tuft) * r2) * 0.07 * (1.0 - smoothstep(8.0, 20.0, -VERTEX.z));
	g *= min(1.0, 0.7 * abs(d) / max(length(g), 1e-12));
	NORMAL = normalize(max(abs(d), 1e-12) * n - g);
	ROUGHNESS = 0.95;
}
