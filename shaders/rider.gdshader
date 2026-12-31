// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Riders in seats: a normal MultiMesh transform at the hips, facing -Z. The
// look bits are in INSTANCE_CUSTOM.r and how far the arms are up in .g; a
// negative .g means "not given", and the arms follow how far the seat tips.
// .b is the figure's size (a teen is a little smaller; 0 means 1).
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/bright_light.gdshaderinc"
#include "res://shaders/guest_common.gdshaderinc"
#include "res://shaders/underground.gdshaderinc"

varying vec3 v_col;
varying float v_gloss;
varying vec3 v_world;

void vertex() {
	int l = int(INSTANCE_CUSTOM.r + 0.5);
	float arms = INSTANCE_CUSTOM.g;
	if (arms < 0.0) {
		vec3 up = normalize(MODEL_MATRIX[1].xyz);
		arms = clamp((1.0 - up.y) * 2.5, 0.0, 1.0);
	}
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float seed = fract(INSTANCE_CUSTOM.r * 0.137);
	// Riders smile.
	g_mouth(v, COLOR, 1.0);
	g_pose(v, n, g_part(COLOR), l, 0.0, 0.0, 1.0, arms, TIME, seed);
	if (!g_visible(g_cond(COLOR), l) || g_cond(COLOR) == 7 || g_cond(COLOR) == 9) {
		v = vec3(0.0);
	}
	// Hips to the seat, turned to face -Z. A teen is a little smaller (.b).
	float size = INSTANCE_CUSTOM.b > 0.01 ? INSTANCE_CUSTOM.b : 1.0;
	bool kid = ((l >> 13) & 1) == 1;
	v *= size;
	v.y -= (kid ? 0.62 * 0.66 : 0.62) * size;
	VERTEX = vec3(-v.x, v.y, -v.z);
	NORMAL = vec3(-n.x, n.y, -n.z);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = g_color(COLOR, l);
	v_gloss = (g_part(COLOR) == PART_BALLOON || g_slot(COLOR) == 6 || g_slot(COLOR) == 13) ? 1.0 : 0.0;
}

void fragment() {
	ALBEDO = v_col;
	// Balloons, eyes and tools shine; everything else is cloth and skin.
	ROUGHNESS = v_gloss > 0.5 ? ROUGH_GLOSS : ROUGH_MATTE;
	EMISSION = v_col * night * 0.3;
	// In a tunnel: dark, with a little warm lamplight.
	float lit = ug_figure_light(v_world);
	if (lit < 1.0) {
		ALBEDO *= lit;
		EMISSION = mix(v_col * UG_WARM * 0.12, EMISSION, lit);
	}
}
