// How light falls on the enemies (critter, foe_gear, critter_wing), 2027-01-01. The heroes have the same soft light (hero.gdshaderinc).

// What a body gets besides the lamps: cool teal from the floor on its underside, and a faint line of its own colour
// along the edges that look up, so it stands out from the dark without a drawn outline
vec3 bounce(vec3 c, float l, vec3 n, vec3 v, mat4 view, vec3 rim, float power) {
	float up = dot(n, (view * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float f = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	f = f * f * f;
	return c * vec3(0.055, 0.085, 0.095) * (1.3 - 0.5 * up) + vec3(0.10, 0.34, 0.36) * (c + 0.012) * f * (0.5 - 0.5 * up) * 0.6
		+ rim * f * (0.55 + 0.45 * up) * power * (0.06 + 0.9 * l);
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.72 + 0.28, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * ATTENUATION / PI;
	float sp = pow(max(dot(NORMAL, normalize(LIGHT + VIEW + NORMAL * 0.001)), 0.0), mix(90.0, 8.0, ROUGHNESS));
	SPECULAR_LIGHT += LIGHT_COLOR * sp * (1.0 - ROUGHNESS) * (1.0 - ROUGHNESS) * 0.8 * ATTENUATION * SPECULAR_AMOUNT;
}
