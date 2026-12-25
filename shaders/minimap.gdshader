shader_type canvas_item;
// The minimap's ground (minimap.gd): the map from above, turned with the camera, cut to a circle.
uniform sampler2D map : filter_linear, repeat_disable;   // 1 = rocks, logs, walls
uniform vec2 me = vec2(0.0);      // metres
uniform vec2 fwd = vec2(0.0, -1.0);
uniform float range = 38.0;       // metres from the middle to the rim
uniform float half_floor = 58.0;
uniform float half_map = 72.0;
uniform vec3 low : source_color = vec3(0.09, 0.155, 0.115);
uniform vec3 stone : source_color = vec3(0.42, 0.56, 0.42);
uniform vec3 high : source_color = vec3(0.12, 0.10, 0.19);
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q);
	vec2 right = vec2(-fwd.y, fwd.x);
	vec2 w = me + (right * q.x - fwd * q.y) * range;
	float edge = max(abs(w.x), abs(w.y));
	float s = texture(map, w / (half_floor * 2.0) + 0.5).r;
	vec2 px = vec2(1.0) / vec2(textureSize(map, 0));
	float lit = s - texture(map, w / (half_floor * 2.0) + 0.5 + vec2(px.x, px.y)).r;   // a little light from one side
	vec3 c = mix(low, stone, smoothstep(0.25, 0.75, s));
	c += vec3(0.10, 0.13, 0.09) * lit;
	float up = smoothstep(half_floor - 0.8, half_floor + 0.8, edge);
	c = mix(c, high, up);
	c = mix(c, vec3(0.42, 0.34, 0.62), (1.0 - smoothstep(0.5, 1.6, abs(edge - half_floor))) * 0.7);
	c = mix(c, vec3(0.012, 0.012, 0.022), smoothstep(half_map - 0.8, half_map + 0.8, edge));
	float ring = abs(d * range - 19.0);   // half way out
	c += vec3(0.10, 0.15, 0.08) * (1.0 - smoothstep(0.0, 0.5, ring)) * 0.6;
	c *= 1.12 - 0.5 * d * d;
	COLOR = vec4(c, 0.88 * (1.0 - smoothstep(0.985, 1.0, d)));
}
