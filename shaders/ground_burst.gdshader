// Thorns of root and stone that burst out of the ground where a blow lands, and sink again (fx.gd _thorns and rip, 2027-01-01).
// UV.x when each comes up (0..1), UV.y from its foot to its tip, UV2.x how tall it is.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

instance uniform float age = 0.0;      // 0..1 over the whole of it
instance uniform vec4 tone : source_color = vec4(1.0, 0.4, 0.2, 1.0);
instance uniform float run = 0.0;      // 1: one after another along a line, else nearly at once
global uniform vec4 warn_hot;

varying float tip;
varying vec3 at;

void vertex() {
	float start = UV.x * mix(0.16, 0.385, run);
	float t = age - start;
	float up = smoothstep(0.0, mix(0.11, 0.07, run), t);
	up *= 1.0 + 0.18 * sin(clamp(t * 16.0, 0.0, 3.14159));          // shoots past and settles
	up *= 1.0 - smoothstep(mix(0.42, 0.30, run), mix(0.72, 0.55, run), t);
	VERTEX.y += (up - 1.0) * UV2.x * 1.15;
	tip = UV.y;
	at = VERTEX;
}

void fragment() {
	if (at.y < -0.05) { discard; }
	float grain = 0.5 + 0.5 * sin(at.y * 34.0 + at.x * 21.0 + sin(at.z * 27.0) * 2.0);
	vec3 bark = mix(vec3(0.070, 0.045, 0.040), vec3(0.20, 0.145, 0.11), grain * 0.6 + 0.3 * tip);
	vec3 hot = mix(tone.rgb, warn_hot.rgb, 0.35);
	float k = smoothstep(0.45, 1.0, tip);
	ALBEDO = mix(bark, hot, k * 0.8);
	EMISSION = hot * k * 0.75 * (1.0 - smoothstep(0.35, 0.8, age)) + bark * 0.10;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
