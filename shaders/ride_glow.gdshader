// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Lights streaming past the rider at night (src/render/ride_fx.gd). One
// instance per lamp or track bulb, at its place in the world, with its
// color. Each is drawn as a soft glow pulled out into a trail along the way
// it moved across the view since the last frame (prev_view), so lights
// close by and lights the train turns past stream the most. A light that
// does not move draws nothing: the park's own lamps show it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;

// The world to view transform of the last frame.
uniform mat4 prev_view;
// Scale from one frame's move to the trail drawn (seconds of trail over the
// frame time).
uniform float trail = 1.0;
uniform float amount = 0.0;
// Glow half width and the longest trail, meters.
uniform float size = 0.16;
uniform float max_len = 3.5;

varying float v_t;
varying float v_across;
varying vec3 v_col;
varying float v_alpha;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 now_v = (VIEW_MATRIX * vec4(o, 1.0)).xyz;
	vec3 prev_v = (prev_view * vec4(o, 1.0)).xyz;
	vec3 tr = (prev_v - now_v) * trail;
	float len = length(tr);
	if (len > max_len) {
		tr *= max_len / len;
		len = max_len;
	}
	vec3 along = len > 1e-4 ? tr / len : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(along, now_v) + vec3(0.0, 1e-5, 0.0));
	float w = size * (1.0 + 0.02 * -now_v.z);
	vec3 p = now_v + along * mix(-w, len + w * 0.5, UV.x) + side * UV.y * w;
	VERTEX = p;
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_t = UV.x;
	v_across = UV.y;
	v_col = COLOR.rgb;
	// Lights that barely move draw nothing; trails fade far off, and so do
	// the rail bulbs right under the rider, which would smear over the
	// bottom of the view.
	v_alpha = amount * smoothstep(0.3, 2.0, len / w) * (1.0 - smoothstep(30.0, 60.0, -now_v.z)) * smoothstep(1.5, 4.5, length(now_v));
}

void fragment() {
	float tail = pow(1.0 - v_t, 1.6);
	ALBEDO = v_col * (0.9 + 1.1 * tail);
	ALPHA = clamp(0.75 * v_alpha * tail * (1.0 - v_across * v_across), 0.0, 1.0);
}
