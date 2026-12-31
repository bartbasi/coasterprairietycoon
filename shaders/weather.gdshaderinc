// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Weather on surfaces: wet ground that darkens and shines, rain splashes,
// a white dusting of snow on faces that look up, and soft cloud shadows that
// drift over everything. The weather view (src/render/weather_view.gd) sets
// these on the shared materials. All of them are 0 with weather off, and the
// shaders skip this code then.
//
// w_time is the weather view's clock in seconds. It stops while the game is
// paused, so splashes and clouds stop with it.

uniform float w_wet = 0.0;
uniform float w_rain = 0.0;
uniform float w_snow = 0.0;
uniform float w_clouds = 0.0;
uniform float w_time = 0.0;
uniform vec2 w_wind = vec2(3.0, 1.8);
// What stands on each map tile, one texel per tile, made by the weather view:
// red is a path, green is a tree, a building or a ride. Linear filtering
// makes it fall off softly over the next tile, so snow thins toward path
// edges and under trees. w_mask_rect is (x0, z0, 1 / width, 1 / depth) of the
// map in meters; z 0 means no mask yet.
uniform sampler2D w_mask : filter_linear, repeat_disable, hint_default_black;
uniform vec4 w_mask_rect = vec4(0.0);
// 1 on the path view's paving and decks (set per instance): only they take
// puddles and rings on path tiles, not a stall roof or a train above one.
instance uniform float w_paving = 0.0;

float wx_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float wx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = wx_hash(i);
	float b = wx_hash(i + vec2(1.0, 0.0));
	float c = wx_hash(i + vec2(0.0, 1.0));
	float d = wx_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

bool weather_on() {
	return w_wet + w_snow + w_clouds > 0.001;
}

// Cloud shadow, 0 in the sun to 1 under a cloud. Soft shapes some 40 m
// across that drift with the wind.
float weather_cloud(vec3 world) {
	vec2 p = (world.xz - w_wind * w_time) * 0.022;
	float n = wx_noise(p) * 0.7 + wx_noise(p * 2.7 + 5.1) * 0.3;
	return smoothstep(0.45, 0.66, n);
}

// The shade of a passing cloud: darker and a little cooler, never grey.
vec3 weather_cloud_tint(vec3 world) {
	return mix(vec3(1.0), vec3(0.64, 0.7, 0.84), weather_cloud(world) * w_clouds);
}

// Rain splash rings on one flat surface point. Cells of about a meter each
// hold one ring that grows and fades. px_m is meters per pixel: rings fade
// out where they would be smaller than a few pixels.
float weather_splash(vec3 world, float px_m) {
	vec2 q = world.xz * 0.8;
	vec2 cell = floor(q);
	float h = wx_hash(cell);
	vec2 at = cell + vec2(0.25) + vec2(wx_hash(cell + 3.7), wx_hash(cell + 9.1)) * 0.5;
	float life = fract(w_time * 1.6 + h * 7.0);
	float r = life * 0.44;
	float d = length(q - at);
	float ring = 1.0 - smoothstep(0.0, 0.03 + px_m * 0.7, abs(d - r));
	return ring * (1.0 - life) * step(0.35, h) * (1.0 - smoothstep(0.05, 0.12, px_m));
}

// The mask at a world point: x path, y shelter. 0 outside the map.
vec2 weather_mask(vec3 world) {
	if (w_mask_rect.z <= 0.0) {
		return vec2(0.0);
	}
	vec2 uv = (world.xz - w_mask_rect.xy) * w_mask_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec2(0.0);
	}
	return texture(w_mask, uv).rg;
}

// Changes a lit surface for the weather. wn and wv are the world normal and
// the world direction to the eye. matte is true for matte surfaces, which
// turn glossy when wet. ground is true for the terrain (grass and stone),
// which gets no puddles and takes snow more thickly than paving and roofs.
// stone is how much cliff stone shows there, 0 to 1: snow keeps to its
// ledges. Returns the new roughness code.
float weather_surface(vec3 world, vec3 wn, vec3 wv, float px_m, bool matte, bool ground, float stone, float rough, inout vec3 albedo, inout vec3 emit) {
	float up = smoothstep(0.55, 0.92, wn.y);
	float out_rough = rough;
	if (w_clouds > 0.0) {
		albedo *= weather_cloud_tint(world);
	}
	if (w_wet > 0.0) {
		float wet = w_wet * up;
		vec3 sky = sky_along(reflect(-wv, vec3(0.0, 1.0, 0.0)));
		if (ground) {
			// Wet grass: a fresh, deeper green, hardly darker.
			albedo = mix(albedo, albedo * albedo * 1.6, wet * 0.25) * (1.0 - wet * 0.04);
			// A faint sheen of sky on the wet lawn.
			emit += sky * wet * 0.06;
		} else {
			// Everything wet darkens a little and shows a faint sheen of sky.
			// Puddles lie only on flat paving on path tiles (the mask's red):
			// darker, with a clear edge and the sky in them. Roofs, ride
			// tops and tree crowns get no puddles and no rings, which read
			// as pale stains there.
			float on_path = weather_mask(world).x * w_paving * smoothstep(0.95, 0.99, wn.y);
			float puddle = smoothstep(0.58, 0.64, wx_noise(world.xz * 0.45 + 2.0)) * on_path;
			// Wet paving darkens a little and shines; puddles hold the sky.
			albedo *= 1.0 - wet * (0.1 + on_path * 0.08 + puddle * 0.32);
			emit += sky * wet * (0.04 + on_path * 0.07 + puddle * 0.3);
			if (matte && wet > 0.4) {
				out_rough = ROUGH_GLOSS;
			}
			// Rings where rain falls on paving: on grass they hardly show,
			// and on roofs they read as spots.
			if (w_rain > 0.0) {
				emit += vec3(0.8, 0.88, 1.0) * weather_splash(world, px_m) * w_rain * on_path * 0.55;
			}
		}
	}
	if (w_snow > 0.0) {
		// An even white cover that grows as one fine dusting, with only a
		// little grain. Ground takes it most; it thins on steep faces, toward
		// path edges and under trees. Roofs, rides and tree tops facing up
		// get a lighter cap. Paths keep a thin dusting in the middle, so they
		// still read.
		vec2 mk = weather_mask(world);
		float up_s = ground ? smoothstep(0.74, 0.94, wn.y) : smoothstep(0.5, 0.85, wn.y);
		float cover = w_snow * up_s;
		if (ground) {
			// Grass shows through toward path edges and under trees.
			cover *= (1.0 - 0.5 * smoothstep(0.05, 0.75, mk.x)) * (1.0 - 0.55 * mk.y) * (1.0 - 0.8 * stone);
		} else {
			cover *= 1.0 - 0.72 * smoothstep(0.1, 0.7, mk.x);
		}
		// Grain about half a meter across, strongest while the snow is thin,
		// so it comes in as a dusting. Gone where it would shimmer.
		float grain = (wx_noise(world.xz * 2.1) - 0.5) * (1.0 - smoothstep(0.06, 0.2, px_m));
		float amt = clamp(cover * (1.0 + grain * (1.6 - cover)), 0.0, 1.0) * (ground ? 0.95 : 0.8);
		// Not pure white, so slopes in full sun keep their shape.
		albedo = mix(albedo, vec3(0.8, 0.85, 0.93), amt);
		if (amt > 0.5) {
			out_rough = ROUGH_MATTE;
		}
	}
	return out_rough;
}
