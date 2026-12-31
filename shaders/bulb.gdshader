// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Lamp heads and ride bulbs: the whole mesh glows, bright by day and strong at
// night. New models use the glow finish on the solid material instead.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/bright_light.gdshaderinc"

uniform float glow = 3.0;
// The lamps coming on at dusk (see night_light.gdshaderinc).
uniform vec3 lamp_front = vec3(0.0, 0.0, 1.0e6);
varying float v_on;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_on = 1.0 - smoothstep(lamp_front.z - 6.0, lamp_front.z, distance(w.xz, lamp_front.xy));
}

void fragment() {
	ALBEDO = COLOR.rgb * 0.6;
	ROUGHNESS = ROUGH_GLOW;
	EMISSION = COLOR.rgb * (0.45 + night * glow * v_on);
}
