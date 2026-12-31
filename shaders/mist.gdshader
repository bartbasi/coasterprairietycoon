// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// A mister's spray (FEATURES F10, src/render/mist_view.gd): soft puffs that
// leave the pipe, sink, drift toward the middle of the queue and fade. Each
// puff is a quad around its start point: UV is the corner (-1 to 1), COLOR.a
// its phase, COLOR.r and COLOR.g how far it drifts.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform float strength = 1.0;
uniform vec3 tint = vec3(0.92, 0.97, 1.0);

varying float v_a;
varying vec2 v_uv;

void vertex() {
	float t = fract(TIME * 0.42 + COLOR.a);
	vec3 c = VERTEX;
	c.y -= 1.45 * t * (0.7 + 0.3 * t);
	c.z += 0.9 * t * (0.6 + COLOR.r);
	c.x += (COLOR.g - 0.5) * 0.5 * t;
	float size = 0.16 + 0.5 * t;
	vec3 v = (MODELVIEW_MATRIX * vec4(c, 1.0)).xyz;
	v.xy += UV * size;
	VERTEX = v;
	v_a = sin(3.14159 * t) * 0.34 * strength;
	v_uv = UV;
}

void fragment() {
	float r = length(v_uv);
	ALBEDO = tint;
	ALPHA = v_a * smoothstep(1.0, 0.15, r);
}
