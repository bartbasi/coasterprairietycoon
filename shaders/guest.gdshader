// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Walking guests and staff (see guest_common.gdshaderinc for the packing).
shader_type spatial;
render_mode cull_back, depth_draw_opaque, skip_vertex_transform;

#include "res://shaders/bright_light.gdshaderinc"
#include "res://shaders/guest_common.gdshaderinc"
#include "res://shaders/underground.gdshaderinc"

varying vec3 v_col;
varying float v_gloss;
varying float v_glow;
varying vec3 v_world;

void vertex() {
	vec3 wn;
	vec3 wp = guest_world(VERTEX, NORMAL, COLOR, MODEL_MATRIX, TIME, wn);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	v_world = wp;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	v_col = g_color(COLOR, int(MODEL_MATRIX[3].x + 0.5));
	v_gloss = (g_part(COLOR) == PART_BALLOON || g_slot(COLOR) == 6 || g_slot(COLOR) == 13) ? 1.0 : 0.0;
	// The VIP's star shines a little, day and night.
	v_glow = (g_part(COLOR) == PART_BALLOON && g_cond(COLOR) == 16) ? 1.0 : 0.0;
}

void fragment() {
	ALBEDO = v_col;
	// Balloons, eyes and tools shine; everything else is cloth and skin.
	ROUGHNESS = v_gloss > 0.5 ? ROUGH_GLOSS : ROUGH_MATTE;
	EMISSION = v_col * (night * 0.3 + v_glow * 0.45);
	// In a tunnel: dark, with a little warm lamplight.
	float lit = ug_figure_light(v_world);
	if (lit < 1.0) {
		ALBEDO *= lit;
		EMISSION = mix(v_col * UG_WARM * 0.12, EMISSION, lit);
	}
}
