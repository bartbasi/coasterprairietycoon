// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// A short burst of soft drops or leaves when the player taps scenery
// (FEATURES F11, src/render/scenery_view.gd): puffs leave a point, spread,
// go up and fall (arc) or only fall, and fade. progress runs 0 to 1 over
// the burst, set by the view. UV is a puff's corner (-1 to 1), COLOR.a its
// start delay, COLOR.r and COLOR.g its way out.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform float progress = 0.0;
uniform float rise = 2.0;
uniform float arc = 1.0;
uniform float spread = 1.6;
uniform float size0 = 0.14;
uniform float grow = 0.25;
uniform float alpha_k = 0.6;
uniform vec3 tint = vec3(0.85, 0.95, 1.0);

varying float v_a;
varying vec2 v_uv;

void vertex() {
	float t = clamp(progress * 1.3 - COLOR.a * 0.3, 0.0, 1.0);
	vec3 c = VERTEX + vec3(COLOR.r - 0.5, 0.0, COLOR.g - 0.5) * spread * t;
	c.y += arc > 0.5 ? rise * 4.0 * t * (1.0 - t) : rise * t;
	vec3 v = (MODELVIEW_MATRIX * vec4(c, 1.0)).xyz;
	v.xy += UV * (size0 + grow * t);
	VERTEX = v;
	v_a = t > 0.0 ? (1.0 - t) * alpha_k : 0.0;
	v_uv = UV;
}

void fragment() {
	ALBEDO = tint;
	ALPHA = v_a * smoothstep(1.0, 0.2, length(v_uv));
}
