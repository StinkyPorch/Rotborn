// What the cavern has grown on a hero: see hero.gdshaderinc. No normal map: at the very top of a cap the
// tangent is undefined, and one broken pixel there glowed like a floodlight (2026-12-24).
shader_type spatial;
render_mode cull_disabled;
#define GROWTH
#include "res://shaders/hero.gdshaderinc"
