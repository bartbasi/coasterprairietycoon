// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Wind streaks past the rider's eye at speed (src/render/ride_fx.gd). The
// mesh is thin quads in the camera's own space: COLOR holds each streak's
// seeds (angle, how far out from the middle, where along, brightness), UV.x
// runs head (0) to tail (1) and UV.y across (-1 to 1). The streaks flow
// toward the eye by `travel`, the meters ridden, so they move only while the
// train does. They keep out of the middle of the view.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;

// 0 to 1: how strong the wind is.
uniform float amount = 0.0;
// Meters ridden; the streaks flow by this much.
uniform float travel = 0.0;
// Streak length, meters.
uniform float length_m = 2.0;
uniform vec3 tint : source_color = vec3(1.0);

const float SPAN = 30.0;
const float NEAR_Z = 0.8;

varying float v_alpha;
varying float v_across;

void vertex() {
	float a = COLOR.r * 6.2831853;
	// How far out from the middle, as the slope of the view ray.
	float out_k = mix(0.32, 0.95, COLOR.g);
	float z = -(NEAR_Z + SPAN - mod(COLOR.b * SPAN + travel, SPAN));
	float along = UV.x * length_m;
	float zz = z + along;
	vec3 dir_out = vec3(cos(a), sin(a) * 0.7, 0.0);
	vec3 p = dir_out * out_k * -z + vec3(0.0, 0.0, zz);
	vec3 side = normalize(cross(vec3(0.0, 0.0, 1.0), p) + vec3(1e-4, 0.0, 0.0));
	float w = 0.006 + 0.0016 * -zz;
	p += side * UV.y * w;
	VERTEX = p;
	NORMAL = vec3(0.0, 0.0, 1.0);
	// Fade in far off, out at the eye, and along the tail.
	float ends = smoothstep(-(NEAR_Z + SPAN), -(NEAR_Z + SPAN) + 8.0, z) * smoothstep(-NEAR_Z - 0.2, -NEAR_Z - 3.0, zz);
	v_alpha = amount * ends * (0.35 + 0.65 * COLOR.a) * (1.0 - UV.x * 0.85);
	v_across = UV.y;
}

void fragment() {
	ALBEDO = tint;
	ALPHA = v_alpha * (1.0 - v_across * v_across);
}
