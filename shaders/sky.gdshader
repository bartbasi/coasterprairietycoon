// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The sky behind the park. The park camera looks down, so the sky only shows
// above the far land: a pale horizon over most of the screen that turns clear
// blue toward the top. The ride camera looks out level (eye_sky 1), so there
// the sky follows the view direction: pale at the horizon, blue overhead, the
// right way up in a loop too. A few soft stars come out at night.
shader_type sky;

uniform vec3 top = vec3(0.07, 0.47, 0.91);
uniform vec3 bottom = vec3(0.69, 0.9, 1.0);
uniform float night = 0.0;
uniform float eye_sky = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float star_at(vec2 uv, vec2 cells) {
	vec2 cell = floor(uv * cells);
	vec2 f = fract(uv * cells) - 0.5;
	return step(0.985, hash(cell)) * (1.0 - smoothstep(0.05, 0.25, length(f)));
}

void sky() {
	float t;
	if (AT_CUBEMAP_PASS) {
		t = clamp(EYEDIR.y * 1.5, 0.0, 1.0);
		COLOR = mix(bottom, top, t);
	} else if (eye_sky > 0.5) {
		t = smoothstep(0.0, 0.6, EYEDIR.y);
		vec3 c = mix(bottom, top, t);
		if (night > 0.01) {
			// Stars on a grid over the dome, by direction, so they stay put
			// when the view turns.
			vec2 uv = vec2(atan(EYEDIR.x, EYEDIR.z) / 6.2832 + 0.5, EYEDIR.y);
			c += vec3(0.9, 0.9, 1.0) * star_at(uv, vec2(220.0, 90.0)) * night * t;
		}
		COLOR = c;
	} else {
		t = smoothstep(0.55, 0.0, SCREEN_UV.y);
		vec3 c = mix(bottom, top, t * t * (3.0 - 2.0 * t));
		if (night > 0.01) {
			c += vec3(0.9, 0.9, 1.0) * star_at(SCREEN_UV, vec2(160.0, 100.0)) * night * t;
		}
		COLOR = c;
	}
}
