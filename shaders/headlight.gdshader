// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// A running train's lamps at night (TrackView._headlights()): every train in
// the park is in one MultiMesh of 2 m quads, so this adds one draw in all.
// INSTANCE_CUSTOM.rgb is the light, a the kind: 0 a soft glow round a lamp,
// facing the camera; 1 a soft cone of light lying ahead of the train, in the
// plane of its floor (quad y is forward). Nothing by day. Near the eye (the
// ride camera) it fades away, so the lamps never dazzle the first row. A
// glow's -Z is the way its lamp shines: in the ride camera's perspective
// picture a glow seen from behind its lamp fades out, so the head lamps of
// the car ahead do not flood a rear seat's view with light.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float night = 0.0;
// The lamps coming on at dusk (see night_light.gdshaderinc).
uniform vec3 lamp_front = vec3(0.0, 0.0, 1.0e6);
varying vec2 v_q;
varying vec4 v_c;
varying float v_on;

void vertex() {
	v_q = VERTEX.xy;
	v_c = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	v_on = 1.0 - smoothstep(lamp_front.z - 6.0, lamp_front.z, distance(o.xz, lamp_front.xy));
	vec3 eye;
	if (INSTANCE_CUSTOM.a < 0.5) {
		float s = length(MODEL_MATRIX[0].xyz);
		vec3 center = (VIEW_MATRIX * vec4(o, 1.0)).xyz;
		if (PROJECTION_MATRIX[3][3] < 0.5) {
			vec3 shine = -normalize(MODEL_MATRIX[2].xyz);
			v_on *= smoothstep(-0.1, 0.35, dot(shine, normalize(CAMERA_POSITION_WORLD - o)));
		}
		eye = center;
		POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * s, 0.6), 1.0);
	} else {
		eye = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
	// The orthographic park camera is far away; the ride camera is not.
	v_on *= smoothstep(3.0, 9.0, length(eye));
}

void fragment() {
	float a;
	if (v_c.a < 0.5) {
		float r = clamp(length(v_q), 0.0, 1.0);
		// A soft glow with a bright core, so the lamp is a clear point.
		a = pow(1.0 - r, 3.0) * 0.55 + pow(1.0 - r, 14.0) * 1.6;
	} else {
		// From the nose (y -1) out to the far end (y 1), widening a little
		// and fading out.
		float t = clamp(v_q.y * 0.5 + 0.5, 0.0, 1.0);
		float w = abs(v_q.x) / (0.4 + 0.6 * t);
		a = pow(1.0 - t, 1.6) * (1.0 - smoothstep(0.5, 1.0, w)) * smoothstep(0.0, 0.12, t);
	}
	ALBEDO = v_c.rgb * a * night * v_on;
}
