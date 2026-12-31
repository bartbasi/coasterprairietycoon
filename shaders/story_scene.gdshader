// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The story ride's scenes inside the show building (src/models/trains/
// story_scenes.gd). The building is dark: each scene is lit only by its own
// colored lamp, worked out here for up to five lamps, with no light nodes.
// Vertex colors carry the color and the finish (alpha, as in
// shaders/bright_light.gdshaderinc); the glow finish shines by itself.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

// Per lamp: xyz in world meters and w the reach in meters (0 for none).
uniform vec4 lamp_at[5];
// Per lamp: rgb linear color and a strength.
uniform vec4 lamp_col[5];
// What the dark room gives everything, so shapes never go fully black.
uniform float dark = 0.07;

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec3 n = normalize(v_normal);
	vec3 light = vec3(dark);
	for (int i = 0; i < 5; i++) {
		float reach = lamp_at[i].w;
		if (reach <= 0.0) {
			continue;
		}
		vec3 d = lamp_at[i].xyz - v_world;
		float dist = length(d);
		float fall = 1.0 - smoothstep(0.0, reach, dist);
		// Wrapped light: the side away from the lamp still gets a little.
		float facing = clamp(dot(n, d / max(dist, 0.001)) * 0.65 + 0.35, 0.0, 1.0);
		light += lamp_col[i].rgb * lamp_col[i].a * fall * fall * facing;
	}
	vec3 c = base * light;
	// The glow finish (vertex alpha near 0.2) shines by itself.
	if (COLOR.a > 0.1 && COLOR.a < 0.3) {
		c = base * 1.3;
	}
	ALBEDO = c;
}
