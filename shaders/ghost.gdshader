// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Ghost previews for tools. An ok ghost is see through with the model's own
// colors. A refused ghost turns red and gets bold diagonal hatching, so the
// two differ by pattern as well as color.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, shadows_disabled;

uniform float refused = 0.0;
uniform vec3 ok_tint = vec3(0.9, 0.85, 0.7);
uniform vec3 bad_tint = vec3(0.6, 0.06, 0.03);
uniform vec3 ink = vec3(0.024, 0.016, 0.033);
// Player colors, as on the built thing (shaders/paint.gdshaderinc).
instance uniform float paint_code = 0.0;
instance uniform float paint_custom = 0.0;
instance uniform vec4 paint_lum = vec4(1.0);

#include "res://shaders/paint.gdshaderinc"

void vertex() {
	paint_vertex(COLOR, paint_custom > 0.5 ? INSTANCE_CUSTOM.w : paint_code, paint_lum);
}

void fragment() {
	vec3 base = mix(COLOR.rgb, ok_tint, 0.2);
	float stripe = step(0.5, fract((FRAGCOORD.x + FRAGCOORD.y) / 14.0));
	vec3 bad = mix(bad_tint, ink, stripe * 0.85);
	ALBEDO = mix(base, bad, refused);
	ALPHA = mix(0.72, 0.78, refused);
}
