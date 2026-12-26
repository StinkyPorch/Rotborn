// The sky over the Fungal Caverns, drawn on the flat roof but worked out from the way you look, so it stays
// put like a real sky far away. (2026-12-26: open all the way to the walls; the dark broken rim is gone)
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;

#include "res://shaders/sky.gdshaderinc"

varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { ALBEDO = sky_at(normalize(wp - CAMERA_POSITION_WORLD)); }
