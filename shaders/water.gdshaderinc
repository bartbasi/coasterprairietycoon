// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The body of the water shader, included by shaders/water.gdshader and by
// water_ug_cut.gdshader, which the underground view uses while it is on.
//
// Water: bright shallow to deep blue by depth (vertex alpha, 0 at the shore),
// drifting ripple lines, a white foam line at the shore that breathes, a sky
// sheen and little sparkles that wink in the sun.
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/bright_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/night_light.gdshaderinc"
#include "res://shaders/land_mask.gdshaderinc"
#ifdef UG_CUT
#include "res://shaders/underground.gdshaderinc"
#endif

uniform vec3 deep = vec3(0.007, 0.25, 0.58);
uniform vec3 shallow = vec3(0.08, 0.67, 0.75);
uniform vec3 foam = vec3(1.0);
uniform vec4 map_rect = vec4(-100000.0, -100000.0, 100000.0, 100000.0);
uniform float haze_start = 40.0;
uniform float haze_end = 260.0;
uniform vec3 haze_color = vec3(0.69, 0.9, 1.0);
// Haze by distance from the camera, for the ride camera's level view. Off
// while view_haze_end is 0 (the park camera). When on, far land turns to the
// pale horizon color, which is what the sky shows at the horizon then.
uniform float view_haze_start = 0.0;
uniform float view_haze_end = 0.0;

// 1 on the water of the map's own tiles (the terrain view sets it per
// mesh): its outline follows water_map, cut at a rounded line. Water past
// the map edge and in models keeps its own shape.
instance uniform float shore_on = 0.0;

varying vec3 v_world;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
#ifdef UG_CUT
	// The underground view cuts water away too.
	if (ug_in_cut(v_world.xz)) {
		discard;
	}
#endif
	float d = COLOR.a;
	float t = TIME * motion;
	vec2 p = v_world.xz;
	if (shore_on > 0.5 && mask_on > 0.0) {
		vec2 msize = vec2(textureSize(water_map, 0));
		vec2 muv = lm_uv(p, msize);
		if (lm_inside(muv)) {
			// Well inside the water (all four texels near are water) the
			// smoothing and the wobble cannot reach the cut or the depth, so
			// they are skipped there.
			float wm = texture(water_map, muv).r;
			if (wm > 0.01 && wm < 0.99) {
				wm = lm_soft(water_map, muv, msize).r;
				wm += lm_jag(p);
			} else if (wm <= 0.01) {
				discard;
			}
			if (wm < 0.5) {
				discard;
			}
			// The depth near the shore comes from the mask alone, so the
			// bright rim and the foam line follow the rounded edge and not
			// the tile corners.
			d = min(max(d, 0.4), (wm - 0.5) * 3.0);
		}
	}
	vec3 dw = fwidth(v_world);
	vec3 albedo = mix(shallow, deep, smoothstep(0.05, 0.85, d));
	// Ripples: soft rounded glints that drift and change shape.
	float c1 = sin(p.x * 0.9 + sin(p.y * 0.7 + t * 0.6) * 1.6) + sin(p.y * 1.1 + sin(p.x * 0.6 - t * 0.5) * 1.6);
	float c2 = sin(p.x * 1.6 - t * 0.7 + sin(p.y * 1.3) * 1.2) + sin(p.y * 1.9 + t * 0.5 + sin(p.x * 1.1) * 1.2);
	float ripple = smoothstep(1.25, 1.75, c1) * 0.7 + smoothstep(1.4, 1.85, c2) * 0.45;
	albedo = mix(albedo, mix(shallow, foam, 0.5), clamp(ripple, 0.0, 1.0) * 0.38 * smoothstep(0.1, 0.3, d));
	// A brighter rim where the water gets shallow, then the white foam line
	// at the shore, which swells and shrinks.
	albedo = mix(albedo, shallow * 1.25, (1.0 - smoothstep(0.1, 0.35, d)) * 0.6);
	float edge = 0.17 + 0.04 * sin(t * 1.4 + p.x * 0.6 + p.y * 0.5);
	float foam_band = 1.0 - smoothstep(edge - 0.04, edge, d);
	albedo = mix(albedo, foam, foam_band * 0.92);
	// Sparkles: a few cells per square meter light up for a moment.
	vec2 cell = floor(p * 1.2);
	float h = hash21(cell);
	vec2 spot = fract(p * 1.2) - vec2(hash21(cell + 3.1), hash21(cell + 7.7)) * 0.6 - 0.2;
	float wink = pow(max(sin(t * (1.5 + h * 2.0) + h * 40.0), 0.0), 16.0);
	vec2 sa = abs(spot);
	float star = max(1.0 - smoothstep(0.0, 0.1, sa.x * 6.0 + sa.y), 1.0 - smoothstep(0.0, 0.1, sa.y * 6.0 + sa.x));
	float sparkle = step(0.78, h) * wink * star * smoothstep(0.15, 0.3, d);
	// The sky sheen, brighter toward the top of the view.
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 sheen = sky_along(reflect(-wv, vec3(0.0, 1.0, 0.0)));
	vec2 out_lo = map_rect.xy - p;
	vec2 out_hi = p - map_rect.zw;
	float outside = length(max(max(out_lo, out_hi), vec2(0.0)));
	float haze = smoothstep(haze_start, haze_end, outside);
	// A thin pale line just past the map edge, about two pixels wide at
	// every zoom, so the edge reads while building and the land and water
	// still run on past it. Quieter than the white fence of owned land.
	if (view_haze_end <= 0.0) {
		float d_px = outside / max(max(dw.x, dw.z), 0.0001);
		haze = max(haze, 0.24 * smoothstep(0.0, 0.5, d_px) * (1.0 - smoothstep(1.4, 2.6, d_px)));
	}
	if (view_haze_end > 0.0) {
		haze = max(haze, smoothstep(view_haze_start, view_haze_end, distance(v_world, CAMERA_POSITION_WORLD)));
	}
	vec3 emit = sheen * 0.12 * (1.0 - foam_band) + vec3(1.0, 0.98, 0.9) * sparkle * (1.4 + night * 0.5);
	if (night > 0.0 || burst_light.w > 0.0) {
		// Lights on the shore and bursts in the sky reflect as wavering
		// streaks that run toward the camera.
		// Toward the camera along its own heading, the same for every
		// pixel: from the ray of each pixel, its tiny turn from one pixel to
		// the next, times world coordinates hundreds of meters long, made
		// the pattern below flicker into fine hard bands.
		vec2 toward = normalize(INV_VIEW_MATRIX[2].xz + vec2(0.0001, 0.0));
		vec2 side = vec2(-toward.y, toward.x);
		float wob = sin(dot(p, side) * 1.7 + t * 1.3) * 0.5 + sin(dot(p, toward) * 3.1 - t * 2.0) * 0.35;
		vec3 q = vec3(p.x, v_world.y + 2.0, p.y) + vec3(toward.x, 0.0, toward.y) * (2.5 + wob) + vec3(side.x, 0.0, side.y) * wob * 0.6;
		// Broken patches of light, not stripes: two slow waves across each
		// other, stretched toward the camera. Even rows of stripes read as
		// hard bands from a boat low on the water. Where the patches get
		// finer than about a pixel they fade to their mean.
		float along = dot(p, toward) * 1.6 + wob * 1.2 - t * 1.1;
		float across = dot(p, side) * 2.4 + sin(dot(p, toward) * 0.7 + t * 0.5) * 1.3;
		float glint = smoothstep(0.05, 0.75, 0.5 + 0.5 * sin(along) * sin(across));
		float fine = smoothstep(0.5, 1.4, 2.4 * max(max(dw.x, dw.z), 0.0));
		float streak = 0.55 + 0.45 * mix(glint, 0.4, fine);
		// Right by a lamp the reflection would burn to flat white: it is
		// held under a soft cap, so it keeps the lamp's color and the water
		// stays water.
		emit += (soft_cap(night_light_at(q) * night, 0.32) + burst_light_at(v_world) * 0.6) * streak * (1.0 - foam_band * 0.5);
		// The water mirrors a burst as a broad wash of its color too.
		emit += burst_light_at(v_world) * 0.2;
		albedo = night_albedo(albedo);
	}
	if (weather_on()) {
		// Cloud shadows pass over the water, and rain rings it.
		if (w_clouds > 0.0) {
			albedo *= weather_cloud_tint(v_world);
		}
		if (w_rain > 0.0) {
			emit += vec3(0.8, 0.9, 1.0) * weather_splash(v_world, length(dw)) * w_rain * 0.8;
			emit *= 1.0 - w_rain * 0.3 * (1.0 - foam_band);
		}
	}
	ROUGHNESS = ROUGH_GLOSS;
	ALBEDO = albedo * 0.8 * (1.0 - haze);
	EMISSION = emit * (1.0 - haze) + haze_color * haze;
}
