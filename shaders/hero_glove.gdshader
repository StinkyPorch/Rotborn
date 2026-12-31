// The gloves of first person (view_arms.gd, tools/blender/hero_gloves.py). The corner's alpha says what a part is made of:
// 0 leather, 0.35 metal or horn, 0.7 cloth. The grain comes from where a point was at rest (UV, UV2), so it bends with the hand.
shader_type spatial;

uniform vec3 hero : source_color = vec3(1.0);
varying vec3 rest;
varying float metalness;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = vec3(UV, UV2.x) * 0.1;
}

void fragment() {
	float metal = smoothstep(0.15, 0.3, COLOR.a) * (1.0 - smoothstep(0.42, 0.6, COLOR.a));
	metalness = metal;
	float cloth = smoothstep(0.42, 0.6, COLOR.a);
	float fine = grain(rest * 900.0) * 0.6 + grain(rest * 430.0) * 0.4;
	float weave = 0.5 + 0.25 * (sin(rest.x * 3600.0) + sin((rest.y + rest.z) * 3600.0));
	float wear = grain(rest * 70.0) * 0.6 + grain(rest * 190.0) * 0.4;
	float high = mix(mix(fine, weave, cloth), 0.5, metal);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(high) * r1 + dFdy(high) * r2);
	n = normalize(abs(det) * n - slope * 0.00035);
	NORMAL = n;
	vec3 c = COLOR.rgb * mix(0.80 + 0.34 * wear, 0.92 + 0.12 * wear, metal) * mix(0.9 + 0.2 * fine, 1.0, metal);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float ry = dot(reflect(-VIEW, n), up);
	vec3 room = mix(vec3(0.08, 0.09, 0.11), vec3(0.75, 0.8, 0.85), smoothstep(-0.1, 0.45, ry));
	float f = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0) * (0.3 + 0.7 * clamp(dot(n, up) * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = c;
	METALLIC = metal * 0.35;
	ROUGHNESS = mix(mix(0.74 + 0.16 * fine, 0.92, cloth), 0.34 + 0.2 * wear, metal);
	SPECULAR = mix(0.14, 0.5, metal);
	EMISSION = c * 0.06 + c * room * metal * 0.3 + mix(hero, vec3(1.0), 0.4) * f * 0.07;
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	float g = mix(120.0, 8.0, ROUGHNESS);
	SPECULAR_LIGHT += LIGHT_COLOR * pow(max(dot(NORMAL, normalize(LIGHT + VIEW + NORMAL * 0.001)), 0.0), g) * mix(0.22 * (1.0 - ROUGHNESS), 0.5, metalness) * ATTENUATION * SPECULAR_AMOUNT;
}
