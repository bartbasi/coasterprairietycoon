// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Night bulbs: lights along coaster track and strings of lights between path
// lamps. Each instance has a color (COLOR) and custom data: x is its distance
// along its track or string in meters, y is 0 for a track bulb (a pulse runs
// along the track) and 1 for a string bulb (it twinkles gently). Brighter
// than 1 so the night glow catches it. Reduce motion holds them steady.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float night = 0.0;
uniform float motion = 1.0;
// The lamps coming on at dusk (see night_light.gdshaderinc).
uniform vec3 lamp_front = vec3(0.0, 0.0, 1.0e6);

varying vec3 v_col;
varying vec2 v_custom;
varying float v_on;

void vertex() {
	v_col = COLOR.rgb;
	v_custom = INSTANCE_CUSTOM.xy;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_on = 1.0 - smoothstep(lamp_front.z - 6.0, lamp_front.z, distance(w.xz, lamp_front.xy));
}

void fragment() {
	float t = TIME * motion;
	float d = v_custom.x;
	float glow;
	if (v_custom.y < 0.5) {
		// A bright band about 6 m long runs along the track every 30 m.
		float ph = fract(d / 30.0 - t * 0.45);
		float band = smoothstep(0.0, 0.08, ph) * (1.0 - smoothstep(0.08, 0.22, ph));
		glow = 0.75 + band * 1.6 * motion;
	} else {
		glow = 0.95 + 0.25 * sin(t * 2.3 + d * 2.7) * motion;
	}
	ALBEDO = v_col * glow * (0.35 + night * 1.25) * mix(0.25, 1.0, v_on);
}
