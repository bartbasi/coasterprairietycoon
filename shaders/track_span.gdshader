// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The pieces chosen for Cut out (src/render/track_span.gd): their rails and
// supports drawn over everything in bold red and cream diagonal stripes, so
// they read by the pattern as well as the color. The stripes are a few
// screen pixels wide at any zoom, and the edges turning away from the eye
// go darker so the shape of a loop still reads.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, shadows_disabled;

uniform vec3 red = vec3(0.7, 0.05, 0.04);
uniform vec3 cream = vec3(0.95, 0.9, 0.8);
uniform vec3 ink = vec3(0.024, 0.016, 0.033);
// Stripe width as a share of the screen height.
uniform float stripe_share = 0.011;
// Pushes the mesh out along its normals, meters: the far out line.
uniform float grow = 0.0;

void vertex() {
	VERTEX += NORMAL * grow;
}

void fragment() {
	float w = max(5.0, VIEWPORT_SIZE.y * stripe_share);
	float band = step(0.5, fract((FRAGCOORD.x - FRAGCOORD.y) / (2.0 * w)));
	vec3 col = mix(red, cream, band);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	col = mix(col, ink, smoothstep(0.55, 0.95, rim) * 0.6);
	ALBEDO = col;
	ALPHA = 0.9;
}
