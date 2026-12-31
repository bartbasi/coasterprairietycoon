// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The track ghost (pieces shown before the player pays): the track's own
// color, barely lifted, with a little made up light so rails read round, at
// any time of day. A refused ghost turns red with bold diagonal hatching, as
// the other ghosts do. Drawn over its halo (ghost_halo.gdshader). A faint
// ghost (an old answer while a new one is looked for) is paler and more see
// through. A faint refused ghost keeps its red and its hatching, a little
// less see through than a faint ok one.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, shadows_disabled;

uniform float refused = 0.0;
uniform vec3 ok_tint = vec3(0.9, 0.85, 0.7);
uniform vec3 bad_tint = vec3(0.6, 0.06, 0.03);
uniform vec3 ink = vec3(0.024, 0.016, 0.033);
// How much of ok_tint is mixed in, and how see through the ghost is.
uniform float lift = 0.08;
uniform float alpha_ok = 0.9;
// 1 draws the ghost faint.
uniform float faint = 0.0;
uniform float faint_alpha = 0.42;
uniform float faint_wash = 0.45;
uniform float faint_alpha_bad = 0.62;

void fragment() {
	// Light from up and behind the camera, so tops are brighter than sides.
	float shade = 0.78 + 0.34 * clamp(dot(NORMAL, normalize(vec3(0.2, 0.9, 0.4))), 0.0, 1.0);
	vec3 base = mix(COLOR.rgb, ok_tint, lift) * shade;
	float stripe = step(0.5, fract((FRAGCOORD.x + FRAGCOORD.y) / 14.0));
	vec3 bad = mix(bad_tint, ink, stripe * 0.85);
	vec3 col = mix(base, bad, refused);
	float grey = dot(col, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(col, vec3(grey), faint * faint_wash * (1.0 - refused));
	ALPHA = mix(mix(alpha_ok, 0.82, refused), mix(faint_alpha, faint_alpha_bad, refused), faint);
}
