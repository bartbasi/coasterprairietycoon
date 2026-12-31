// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// A thin wash over the whole screen while an overlay is on, so the park goes
// calm and the overlay reads at once (src/render/overlay_view.gd).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform vec4 wash : source_color = vec4(0.95, 0.95, 0.92, 0.45);

void vertex() {
	POSITION = vec4(UV * 2.0 - 1.0, 0.5, 1.0);
}

void fragment() {
	ALBEDO = wash.rgb;
	ALPHA = wash.a;
}
