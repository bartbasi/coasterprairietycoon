// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Soft glow around a lamp at night, facing the camera. In the ride camera's
// perspective picture a lamp close to the eye fades out: its quad, pushed
// toward the camera, would otherwise fill the whole screen with its color
// (a station lamp beside a rear seat washed the view out yellow).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint = vec3(1.0, 0.8, 0.5);
uniform float night = 0.0;
// The lamps coming on at dusk (see night_light.gdshaderinc).
uniform vec3 lamp_front = vec3(0.0, 0.0, 1.0e6);
varying float v_on;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 p = center + vec3(VERTEX.xy * s, 0.6);
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
	v_on = 1.0 - smoothstep(lamp_front.z - 6.0, lamp_front.z, distance(MODEL_MATRIX[3].xz, lamp_front.xy));
	if (PROJECTION_MATRIX[3][3] < 0.5) {
		v_on *= smoothstep(3.0, 8.0, length(center));
	}
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = clamp(length(uv), 0.0, 1.0);
	// A small soft glow with a bright core: the bulb is the light.
	float a = pow(1.0 - r, 3.0) * 0.45 + pow(1.0 - r, 10.0) * 0.55;
	ALBEDO = tint * a * night * v_on;
}
