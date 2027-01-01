// The enemies that are made piece by piece (tools/blender/foe_gear.py): thorn marksman, dervish, the mortar's horn, the
// burrower's mound. 2027-01-01; before, item.gdshader gave them flat fills. Colours in the corners (linear), alpha 0
// matte, .12 shiny, .5 soft glow, 1 glow. UV and UV2.x: the spot at rest, so the grain stays put when it bends.
// UV2.y what it is made of: 0 bark, 1 cloth, 2 horn and bone, 3 leather, 4 mushroom skin, 5 dull metal, 6 wet skin, 7 soil
shader_type spatial;

uniform sampler2D detail : hint_default_white, repeat_enable, filter_linear_mipmap;   // textures/boss_detail.png: b ridges, a pores
uniform vec4 tint : source_color = vec4(1.0);   // colour of the glowing parts painted white
uniform float energy = 1.0;
uniform float beat = 0.12;     // how much the glow breathes

varying float ph;

#include "res://shaders/foe_light.gdshaderinc"

void vertex() {
	ph = MODEL_MATRIX[3].x * 1.3 + MODEL_MATRIX[3].z * 0.9;
}

void fragment() {
	vec3 p = vec3(UV.x, UV.y, UV2.x);
	float kind = floor(UV2.y + 0.5);
	float g = COLOR.a > 0.3 ? COLOR.a : 0.0;
	float shiny = COLOR.a > 0.05 && COLOR.a < 0.3 ? 1.0 : 0.0;
	vec3 rx = dFdx(p);
	vec3 ry = dFdy(p);
	vec3 w = abs(cross(rx, ry));
	w /= max(w.x + w.y + w.z, 1e-12);
	float tile = kind < 0.5 ? 1.1 : kind < 1.5 ? 0.9 : kind < 2.5 ? 2.2 : kind < 3.5 ? 1.8 : kind < 4.5 ? 1.0 : 1.5;
	vec3 pt = p * tile;
	vec4 a = textureGrad(detail, pt.zy, rx.zy * tile, ry.zy * tile);
	vec4 b = textureGrad(detail, pt.xz, rx.xz * tile, ry.xz * tile);
	vec4 d = textureGrad(detail, pt.xy, rx.xy * tile, ry.xy * tile);
	vec4 s = a * w.x + b * w.y + d * w.z;
	float top = w.y;
	float ridge = s.b;
	float pore = s.a;
	float near = smoothstep(9.0, 3.5, length(VERTEX));
	vec3 c = COLOR.rgb;
	float l0 = dot(c, vec3(0.3, 0.55, 0.15));
	float rough = 0.85;
	float deep = 1.0;
	if (kind < 0.5) {                                         // bark: dark furrows, worn ridges
		c *= mix(0.38, 1.45, ridge) * (0.85 + 0.3 * pore);
		c = mix(c, c * vec3(0.70, 1.02, 0.66), 0.5 * smoothstep(0.55, 0.8, pore));
	} else if (kind < 1.5) {                                  // cloth: a weave up close, faded and dusty folds
		float fine = smoothstep(0.9, 0.3, length(vec2(length(rx), length(ry))) * 420.0);
		float weave = fine > 0.0 ? sin((p.x + p.z) * 420.0) * sin(p.y * 420.0) : 0.0;
		c *= (0.66 + 0.62 * pore) * (1.0 + 0.2 * fine * weave) * mix(0.72, 1.2, ridge);
		c = mix(c, vec3(l0) * 1.2, 0.14 + 0.16 * pore);
		deep = 0.35;
		rough = 0.93;
	} else if (kind < 2.5) {                                  // horn, thorn, bone: grained, stained in the grooves
		c *= mix(0.55, 1.15, ridge) * (0.88 + 0.24 * pore);
		c = mix(c * vec3(0.72, 0.56, 0.42), c, smoothstep(0.15, 0.6, ridge));
		deep = 0.5;
		rough = 0.62;
	} else if (kind < 3.5) {                                  // leather: creased, rubbed light
		c *= mix(0.62, 1.30, pore) * mix(0.85, 1.1, ridge);
		deep = 0.6;
		rough = 0.66;
	} else if (kind < 4.5) {                                  // the skin of a cap
		c *= (0.50 + 0.85 * pore) * mix(0.76, 1.16, ridge);
		c *= mix(vec3(0.92, 1.0, 1.06), vec3(1.10, 0.98, 0.88), ridge);
		deep = 0.4;
		rough = 0.68;
	} else if (kind < 5.5) {                                  // old brass: tarnish in the dents
		c = mix(c * vec3(0.42, 0.46, 0.42), c * 1.25, smoothstep(0.25, 0.75, pore));
		rough = 0.45;
		deep = 0.3;
	} else if (kind < 6.5) {
		c *= 0.8 + 0.4 * pore;
		rough = 0.5;
		deep = 0.3;
	} else {                                                  // earth: crumbs, damp and dry
		c *= mix(0.45, 1.55, pore) * mix(0.75, 1.2, ridge);
		c = mix(c, c * vec3(0.72, 0.98, 0.60), 0.6 * smoothstep(0.5, 0.75, ridge) * top);
		deep = 1.5;
		rough = 0.97;
	}
	// the slope of the grain, as it lies on the screen (no tangents)
	a.xy -= 0.5; b.xy -= 0.5; d.xy -= 0.5;
	vec3 gr = (w.x * vec3(0.0, a.y, a.x) + w.y * vec3(b.x, 0.0, b.y) + w.z * vec3(d.x, d.y, 0.0)) * (1.0 - g) * near * deep;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 bend = sign(det) * (dot(gr, rx) * r1 + dot(gr, ry) * r2) / max(abs(det), 1e-7) * 2.4;
	float bl = length(bend);
	NORMAL = normalize(NORMAL - bend * min(1.0, 0.9 / max(bl, 1e-4)));

	vec3 hot = COLOR.rgb * mix(vec3(1.0), tint.rgb, g > 0.0 ? 1.0 : 0.0);
	c = mix(c * 1.15, hot * 0.25, g);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	ALBEDO = c;
	// glowing parts are brighter where they face you: they look round instead of flat
	EMISSION = hot * g * energy * (0.45 + 0.85 * ndv) * (1.0 + beat * sin(TIME * 3.0 + ph))
		+ bounce(c, l, NORMAL, VIEW, VIEW_MATRIX, mix(vec3(0.75, 0.9, 0.85), c / max(l, 0.02) * 0.5, 0.5), 0.55) * (1.0 - g);
	ROUGHNESS = mix(rough, 0.35, shiny);
	SPECULAR = 0.45;
}
