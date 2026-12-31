// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Night light for the solid and water materials. Include it after
// bright_light.gdshaderinc (it reads night).
//
// By night the land and models turn a moonlit blue (night_albedo), and the
// light of lamps, stalls and rides comes from a small map made in code by
// the lighting view: two texels per tile, rgb the light's color (halved, so
// 1.0 is 0.5), alpha the height of the lights there (meters / 64). Lit
// surfaces get their true colors back, so color gathers around the lights.
// Firework bursts add their light: burst_light is the strongest one's
// position and strength, burst_color its color, and burst_more and
// burst_more_color three more, all set by the fireworks view.
uniform sampler2D night_light : filter_linear, repeat_disable, hint_default_black;
// (x0, z0, 1 / width, 1 / depth) of the map in meters; z 0 means no map yet.
uniform vec4 night_light_rect = vec4(0.0);
uniform vec4 burst_light = vec4(0.0);
// The lamps coming on at dusk (ModelStyle.set_lamp_front()): xy the park
// gate, z how far from it they are on, in meters. Past it they are off.
uniform vec3 lamp_front = vec3(0.0, 0.0, 1.0e6);
// How bright the light of lamps and rides may get on a surface at most
// (luminance): built things and the ground. Lit things keep their color
// and their shading instead of burning to white.
const float LIT_CAP = 0.85;
const float LIT_CAP_GROUND = 0.42;
uniform vec3 burst_color = vec3(0.0);
uniform vec4 burst_more[3];
uniform vec3 burst_more_color[3];

vec3 one_burst(vec3 w, vec4 b, vec3 c) {
	// Height counts for less than distance across, so a burst high above
	// still leaves a pool of its color on the ground below.
	vec3 d = w - b.xyz;
	float d2 = dot(d.xz, d.xz) + d.y * d.y * 0.35;
	return c * b.w / (1.0 + d2 * 0.002);
}

// The light from lamps and rides at a world point, linear.
vec3 night_light_at(vec3 w) {
	if (night_light_rect.z <= 0.0) {
		return vec3(0.0);
	}
	vec2 uv = (w.xz - night_light_rect.xy) * night_light_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec3(0.0);
	}
	vec4 t = texture(night_light, uv);
	// Lamps light what is near their height and below, not a coaster high
	// above them.
	float above = w.y - t.a * 64.0;
	return t.rgb * 2.0 * (1.0 - smoothstep(3.0, 11.0, above));
}

// 1 where the lamps are on, 0 past the front, soft over the last 6 m.
float lamp_on_at(vec3 w) {
	return 1.0 - smoothstep(lamp_front.z - 6.0, lamp_front.z, distance(w.xz, lamp_front.xy));
}

// Light that rises like it should while it is dim and never passes cap:
// all channels scaled together, so the hue stays.
vec3 soft_cap(vec3 l, float cap) {
	float ll = dot(l, vec3(0.2126, 0.7152, 0.0722));
	return l * inversesqrt(1.0 + (ll / cap) * (ll / cap));
}

// A firework flash at a world point: soft, wide, and fading with distance.
vec3 burst_light_at(vec3 w) {
	if (burst_light.w <= 0.0) {
		return vec3(0.0);
	}
	vec3 l = one_burst(w, burst_light, burst_color);
	for (int i = 0; i < 3; i++) {
		if (burst_more[i].w > 0.0) {
			l += one_burst(w, burst_more[i], burst_more_color[i]);
		}
	}
	return l;
}

// Set from ModelStyle: rgb is the tint, a how much of it. Gold and rose at
// dusk, pink and cool blue at dawn, moonlit blue at night.
uniform vec4 night_grade = vec4(0.62, 0.8, 1.35, 0.0);

// Graded color: toward the tint at the same lightness.
vec3 night_albedo(vec3 a) {
	float l = dot(a, vec3(0.2126, 0.7152, 0.0722));
	return mix(a, l * night_grade.rgb + a * 0.12, night_grade.a);
}
