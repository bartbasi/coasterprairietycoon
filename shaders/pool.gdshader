// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Warm pools of lamp light on the ground at night, with a soft falloff.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform float night = 0.0;
uniform float strength = 0.55;

void fragment() {
	float a = COLOR.a;
	float f = a * a * (3.0 - 2.0 * a);
	ALBEDO = COLOR.rgb * f * night * strength;
}
