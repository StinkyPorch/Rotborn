// The ground torn open in a line (fx.gd rip, 2027-01-01), on a flat square: UV.y along it, UV.x across.
// First a thin crack runs out between two hot edges; then it gapes, dark, with light far down in it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0, 0.4, 0.2, 1.0);
global uniform vec4 warn_hot;
uniform vec2 size = vec2(3.0, 16.0);
uniform float seed = 0.0;
uniform float grow = 0.0;
uniform float open = 0.0;
uniform float fade = 1.0;
uniform float seep = 0.0;       // 0..1 what wells up spreads to both sides and stays

varying vec2 p;

void vertex() {
	p = vec2(VERTEX.x * size.x, VERTEX.z * size.y);   // metres
}

void fragment() {
	float along = p.y / size.y;
	float half_ = size.x * 0.5;
	float taper = smoothstep(0.0, 0.06, along) * (1.0 - 0.55 * along) ;
	float mid = 0.30 * half_ * (sin(p.y * 1.3 + seed) * 0.55 + sin(p.y * 2.9 + seed * 1.7) * 0.30 + (abs(fract(p.y * 0.9 + seed) - 0.5) - 0.25) * 0.9);
	float off = abs(p.x - mid);
	float aa = max(fwidth(p.x), 0.01);
	float front = step(along, grow);
	// the edges of where it will hit
	float lane = half_ * 0.94;
	float edge = (1.0 - smoothstep(0.045, 0.045 + aa, abs(abs(p.x) - lane))) * front * (1.0 - open);
	float bed = step(abs(p.x), lane) * front * 0.06 * (1.0 - open);
	// the crack
	float gape = max(0.0, open * 1.25 - along) * 2.0;
	float w = (0.05 + 0.55 * half_ * clamp(gape, 0.0, 1.0)) * taper * (1.0 + 0.25 * sin(p.y * 6.0 + seed));
	float in_ = (1.0 - smoothstep(w, w + aa, off)) * front;
	float lip = (1.0 - smoothstep(0.05, 0.05 + aa, abs(off - w))) * front;
	vec3 hot = mix(warn_hot.rgb, color.rgb, 0.45);
	float deep = smoothstep(0.0, 1.0, off / max(w, 0.01));
	vec3 inner = mix(hot * 0.9, vec3(0.03, 0.015, 0.015), mix(0.0, smoothstep(0.1, 0.75, deep), step(0.02, open)));
	vec3 c = mix(warn_hot.rgb * 0.7, inner, in_);
	c = mix(c, hot * 0.7, lip);
	c = mix(c, warn_hot.rgb * 1.5, edge);
	// what wells up out of it: dark, in the attack's own colour, with an edge that creeps
	float far_ = lane * (0.80 + 0.13 * sin(p.y * 2.1 + seed + TIME * 0.7) + 0.07 * sin(p.y * 5.3 - TIME * 1.1)) * smoothstep(0.0, 0.05, along) * (1.0 - smoothstep(0.95, 1.0, along));
	float reach = far_ * clamp(seep * 1.6 - along * 0.6, 0.0, 1.0);
	float mire = (1.0 - smoothstep(reach - aa, reach + aa, abs(p.x))) * step(0.01, reach);
	float brim = (1.0 - smoothstep(0.05, 0.05 + aa, abs(abs(p.x) - reach))) * step(0.05, reach);
	float vein = smoothstep(0.80, 0.98, sin(p.y * 4.0 + p.x * 3.0 + sin(p.x * 5.0 + seed) * 1.6 - TIME * 1.5) * 0.5 + 0.5);
	float free_ = (1.0 - in_) * (1.0 - lip);
	c = mix(c, mix(color.rgb * 0.13, hot * 0.55, vein * 0.5), mire * free_);
	c = mix(c, warn_hot.rgb * 1.3, brim * free_);
	ALBEDO = c;
	ALPHA = clamp(max(max(in_ * 0.97, lip * 0.8), max(edge * 0.8, max(bed, max(mire * 0.66, brim * 0.9)))), 0.0, 1.0) * fade;
}
