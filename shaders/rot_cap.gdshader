// The caps you stand on while the rot is up (ring_models.gd pad and puff), 2026-12-28: the flat model shaded as a
// living dome. Glowing spots, faint gills showing through the skin, a wet lip, and the rot's heat from below.
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec3 mid : source_color = vec3(0.02, 0.30, 0.34);     // the crown
uniform vec3 skin : source_color = vec3(0.05, 0.62, 0.62);    // toward the lip
uniform vec3 lip : source_color = vec3(0.62, 1.0, 0.92);
uniform vec3 spot : source_color = vec3(0.45, 1.0, 0.85);
uniform float reach = 1.0;      // the model's radius
uniform float spot_y = 0.002;   // the skin lies below this, the spots stand above it
uniform float power = 1.0;      // how much light it gives off
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;   // rot_crust.png: soft, soft, distance to a crack, light
varying vec3 o;
varying vec3 on;

void vertex() {
	o = VERTEX / reach;
	on = NORMAL;
}

void fragment() {
	float r = length(o.xz);
	vec2 dir = o.xz / max(r, 0.001);
	float a = atan(dir.y, dir.x);
	vec4 tx = texture(noise, o.xz * 0.21 + 0.3);
	float top = smoothstep(0.15, 0.6, on.y);
	float under = smoothstep(0.1, -0.5, on.y);
	float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	float wart = smoothstep(spot_y, spot_y + 0.0025, o.y * reach);       // whatever stands up out of the skin
	// gills, seen through the skin: long ones, and short ones between them near the lip
	float gill = 0.5 + 0.5 * cos(a * 26.0 + (tx.r - 0.5) * 3.0);
	float half_g = 0.5 + 0.5 * cos(a * 52.0 + (tx.r - 0.5) * 6.0);
	float vein = mix(gill * gill, half_g, smoothstep(0.62, 0.85, r)) * smoothstep(0.18, 0.75, r);
	float wob = r + (tx.g - 0.5) * 0.10 + 0.012 * cos(a * 9.0);
	float edge = smoothstep(0.80, 0.97, wob);
	vec3 col = mix(mid, skin, smoothstep(0.05, 0.85, wob));
	col *= (0.72 + 0.5 * tx.r) * (0.80 + 0.34 * vein) * (0.55 + 0.6 * lum);
	col *= 1.0 - 0.35 * smoothstep(0.66, 0.80, wob) * (1.0 - smoothstep(0.80, 0.90, wob));   // a crease inside the lip
	col = mix(col, lip * (0.42 + 0.35 * lum), edge * 0.75);
	col = mix(col, spot * (0.35 + 0.5 * tx.r), wart * 0.9);
	// it bulges: the light runs over it as over a dome
	vec3 bent = normalize(on + vec3(dir.x, 0.0, dir.y) * (r * r * 0.75) * top + vec3(tx.a - 0.42, 0.0, tx.b - 0.5) * 0.10 * top);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(FRONT_FACING ? bent : -bent, 0.0)).xyz);
	float beat = 0.88 + 0.12 * sin(TIME * 1.6 + NODE_POSITION_WORLD.x + r * 4.0);
	ALBEDO = col;
	ROUGHNESS = mix(0.42 - 0.2 * edge, 0.35, wart);
	SPECULAR = 0.6;
	vec3 heat = vec3(1.0, 0.22, 0.03) * max(under, (1.0 - top) * 0.35) * (0.55 + 0.45 * half_g) * 0.8;
	EMISSION = (spot * wart * (0.15 + 0.6 * tx.r) + lip * edge * top * 0.26 + skin * (0.10 + 0.22 * vein * r)) * power * beat + heat;
	RIM = 0.3;
	RIM_TINT = 0.5;
}
