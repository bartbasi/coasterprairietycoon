// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The shared light for "Bright day at the fair" (docs/art/DIRECTION.md).
// Warm sun with a soft edge, sky blue fill from above, green bounce from
// below, a soft sky rim, and a clean highlight on gloss, metal and glass.
// The environment gives no ambient light: the fill here does that job, so it
// is added once, in the sun's pass.
//
// Finishes travel in vertex color alpha (1.0 matte, 0.8 gloss, 0.6 metal,
// 0.4 glass, 0.2 glow). The fragment function turns the finish into a
// ROUGHNESS code (finish_roughness), and light() reads ROUGHNESS back, so a
// shader that leaves ROUGHNESS at 1.0 gets plain matte light.

uniform vec3 shade_color = vec3(0.17, 0.32, 0.5);
uniform vec3 bounce_color = vec3(0.15, 0.24, 0.1);
uniform vec3 sky_top = vec3(0.07, 0.47, 0.91);
uniform vec3 sky_horizon = vec3(0.69, 0.9, 1.0);
uniform float night = 0.0;
uniform float motion = 1.0;
// A warm glow from the low sky at dusk, added to every face (ModelStyle).
uniform vec3 warm_tint = vec3(0.0);
// How much of the soft sky rim a material takes. Leafy crowns take little:
// a round crown is mostly rim from above, and a blue rim turns it dusty.
uniform float rim_k = 0.9;

const float ROUGH_MATTE = 1.0;
const float ROUGH_GLOSS = 0.5;
// Gloss from a model's finish. It shines like ROUGH_GLOSS, but light() may
// keep its highlight off faces that look straight up (see HV_TOP). Water,
// flowing water, wet ground and guests use ROUGH_GLOSS and keep their look.
const float ROUGH_PAINT = 0.45;
const float ROUGH_METAL = 0.35;
const float ROUGH_GLASS = 0.2;
const float ROUGH_GLOW = 0.9;
// The highest the sun's highlight direction may point on a model's gloss,
// metal or glass by day (the cosine from straight up). Gloss needs 0.95 and
// metal 0.91 to start a highlight, so a level face stays clear. The other
// camera turns sit between 0.65 and 0.79, so 0.85 makes the odd turn look
// like them, and a shallow cone does not catch the tilted highlight whole.
const float HV_TOP = 0.85;

// 0 matte, 1 gloss, 2 metal, 3 glass, 4 glow. Each code has a window of 0.1
// either side, so 8 bit vertex colors still land on the right finish.
// Alpha under 0.1 is flow (0) or neon (0.06): the solid material tells them
// apart itself (FINISH_NEON_CODE) and gives neon the glass highlight.
const int FINISH_NEON_CODE = 5;
int finish_code(float a) {
	return int(clamp(floor((1.0 - a) * 5.0 + 0.5), 0.0, 4.0));
}

float finish_roughness(int f) {
	if (f == 1) {
		return ROUGH_PAINT;
	} else if (f == 2) {
		return ROUGH_METAL;
	} else if (f == 3 || f == FINISH_NEON_CODE) {
		return ROUGH_GLASS;
	} else if (f == 4) {
		return ROUGH_GLOW;
	}
	return ROUGH_MATTE;
}

// The sky seen along a world direction, for metal and glass reflections. A
// cheap gradient with a bright band at the horizon and green ground below.
vec3 sky_along(vec3 d) {
	float y = d.y;
	vec3 up = mix(sky_horizon, sky_top, smoothstep(0.0, 0.65, y));
	vec3 ground = mix(sky_horizon * 0.55, vec3(0.16, 0.36, 0.08) * (1.0 - night * 0.8), smoothstep(0.0, -0.35, y));
	vec3 c = y >= 0.0 ? up : ground;
	c += sky_horizon * 0.35 * (1.0 - smoothstep(0.0, 0.12, abs(y)));
	return c;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		// Soft edge: the light wraps a little past the terminator, and stays
		// close to plain Lambert on lit faces so slopes still read.
		float wrap = clamp((ndl + 0.15) / 1.15, 0.0, 1.0);
		wrap = mix(wrap * wrap, wrap, smoothstep(0.0, 0.4, wrap));
		float sun = wrap * ATTENUATION;
		vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		float h = dot(NORMAL, up);
		vec3 fill = mix(bounce_color, shade_color, smoothstep(-0.8, 0.9, h));
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * smoothstep(-0.3, 0.6, h);
		DIFFUSE_LIGHT += fill + warm_tint + shade_color * rim * rim_k + LIGHT_COLOR / PI * sun;
		if (warm_tint.r > 0.0) {
			// Golden hour: a soft bright warmth from the side of the picture
			// the sun is on, and orange edges on faces that catch the low sun.
			vec2 to_sun = normalize(LIGHT.xy + vec2(0.0001, 0.0));
			float side = clamp(dot((SCREEN_UV - 0.5) * vec2(2.0, -2.0), to_sun) * 0.6 + 0.5, 0.0, 1.0);
			float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0) * clamp(ndl, 0.0, 1.0) * ATTENUATION;
			DIFFUSE_LIGHT += warm_tint * (side * side * 1.6 + edge * 5.0 * rim_k);
			// Added after the surface color (so green grass shows it too): a
			// clear blue in the shadows and a soft warm haze on the sun's side.
			float gold = clamp(warm_tint.r * 10.0, 0.0, 1.0);
			float shadowed = clamp((1.0 - ATTENUATION) + (1.0 - smoothstep(0.0, 0.2, ndl)), 0.0, 1.0);
			SPECULAR_LIGHT += vec3(0.012, 0.03, 0.085) * gold * shadowed + warm_tint * side * side * 0.2;
		}
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * clamp(ndl * 0.8 + 0.2, 0.0, 1.0) * ATTENUATION;
	}
	if (ROUGHNESS < 0.8) {
		float shin = 48.0;
		float k = 0.5;
		vec3 tint = vec3(1.0);
		if (ROUGHNESS < 0.3) {
			shin = 160.0;
			k = 1.1;
		} else if (ROUGHNESS < 0.42) {
			shin = 26.0;
			k = 0.85;
			tint = mix(vec3(1.0), ALBEDO * 2.0, 0.5);
		}
		vec3 hv = normalize(LIGHT + VIEW);
		// From one camera turn the sun's highlight direction points almost
		// straight up, and in the flat view every level gloss face then lights
		// up whole, all at once. By day, tilt that direction down to HV_TOP:
		// a level face falls below the highlight, while a ball, a pipe or a
		// slope still finds its spot, a little to the side.
		float hv_top = mix(HV_TOP, 1.0, night);
		vec3 wup = VIEW_MATRIX[1].xyz;
		float hup = dot(hv, wup);
		if (LIGHT_IS_DIRECTIONAL && ROUGHNESS < 0.47 && hup > hv_top) {
			vec3 hz = hv - wup * hup;
			hv = hz * (sqrt(1.0 - hv_top * hv_top) * inversesqrt(max(dot(hz, hz), 1e-8))) + wup * hv_top;
		}
		float s = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), shin);
		s = smoothstep(0.08, 0.6, s);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * tint * s * k * ATTENUATION * clamp(ndl * 4.0, 0.0, 1.0);
	}
}
