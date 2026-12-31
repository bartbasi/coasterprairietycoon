// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The halo round the track ghost: its back faces pushed out a few pixels
// along the normal, in ink round light track and in cream round dark track,
// so the ghost stands off grass, water and the night alike. Built track has
// no halo, so the ghost never looks built. A faint ghost keeps a lighter halo.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled;

uniform vec3 ink = vec3(0.024, 0.016, 0.033);
uniform vec3 cream = vec3(0.95, 0.9, 0.78);
uniform float width_px = 2.0;
uniform float alpha = 0.8;
// 1 draws the ghost faint (ghost_track.gdshader).
uniform float faint = 0.0;
uniform float faint_alpha = 0.6;
// Linear luminance above which the halo is ink.
uniform float light_from = 0.22;

varying vec3 halo;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 vn = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec2 dir = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy;
	float len = length(dir);
	if (len > 0.00001) {
		dir /= len;
	}
	clip.xy += dir * width_px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
	float lum = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	halo = lum > light_from ? ink : cream;
}

void fragment() {
	ALBEDO = halo;
	ALPHA = mix(alpha, faint_alpha, faint);
}
