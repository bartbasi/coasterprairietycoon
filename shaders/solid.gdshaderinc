// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The body of the shared solid shader, included by shaders/solid.gdshader
// (the ground), shaders/solid_model.gdshader (every model: NO_GROUND)
// and by the two variants for parks with underground building
// (solid_ug.gdshader, and solid_ug_cut.gdshader for the ground and the
// underground view, which can cut holes).
//
// The shared vertex color material for every model, terrain and path. The
// finish (matte, gloss, metal, glass, glow) comes from vertex color alpha, so
// one mesh with one material can mix all five. A sixth code, alpha 0, is
// moving water (fountains, falls): it runs in this shader with no script work.
//
// The ground material (detail 1) reads alpha as the rock amount instead, and
// draws layered stone where it is high (see src/render/terrain_view.gd).
//
// FAINT (shaders/solid_faint.gdshader): a ride being moved, see through and
// washed pale where it stands, so its ghost reads as the ride. Plain alpha
// blending: it casts no shadow.
#ifdef FAINT
render_mode cull_back;
uniform float faint_alpha = 0.38;
#else
#ifdef STATION_FADE
// STATION_FADE (shaders/solid_near.gdshader): the eye (xyz) and the radius
// (w) inside which the surface thins out to nothing. Not NEAR_FADE, which is
// the ride camera's near grass.
uniform vec4 near_fade_eye = vec4(0.0, -10000.0, 0.0, 0.0);
#endif
render_mode cull_back, depth_draw_opaque;
#endif

#include "res://shaders/bright_light.gdshaderinc"
#include "res://shaders/weather.gdshaderinc"
#include "res://shaders/night_light.gdshaderinc"
#include "res://shaders/scenery_anim.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/land_mask.gdshaderinc"
#ifdef UNDERGROUND
#include "res://shaders/underground.gdshaderinc"
#endif

// Haze over land far outside the map, so the world fades into the sky.
// map_rect is (x0, z0, x1, z1) in world meters.
uniform vec4 map_rect = vec4(-100000.0, -100000.0, 100000.0, 100000.0);
uniform float haze_start = 40.0;
uniform float haze_end = 260.0;
uniform vec3 haze_color = vec3(0.69, 0.9, 1.0);
// Haze by distance from the camera, for the ride camera's level view. Off
// while view_haze_end is 0 (the park camera).
uniform float view_haze_start = 0.0;
uniform float view_haze_end = 0.0;

// Plants sway a little in the wind (the foliage material sets this to 1).
// Higher parts move more; each instance has its own phase.
uniform float sway = 0.0;
#ifdef NEAR_FADE
// The ride camera's near grass (shaders/ride_grass.gdshader): each instance
// shrinks into the ground toward fade_radius meters from fade_eye, so
// nothing pops in at the edge of the patch.
uniform vec3 fade_eye = vec3(0.0);
uniform float fade_radius = 20.0;
#endif
// Ground only (the ground material sets this to 1): soft patches of lighter
// and darker grass, finer than one tile, so lawns never look flat.
uniform float detail = 0.0;
// Cliff stone for the ground, linear. The terrain view sets them from the
// palette.
uniform vec3 strata_warm = vec3(0.69, 0.35, 0.13);
uniform vec3 strata_light = vec3(0.86, 0.77, 0.6);
uniform vec3 strata_dark = vec3(0.43, 0.19, 0.08);
// Old lava (land masks, blue of water_map): the cooled crust and the glow in
// its cracks, linear.
uniform vec3 lava_crust = vec3(0.05, 0.04, 0.055);
uniform vec3 lava_glow = vec3(1.0, 0.27, 0.03);
// Seasons, on the ground and foliage materials (the terrain view sets them):
// green grass and leaves lean toward a season's color. rgb is the color,
// linear, and a is how far. Leaves are the parts of a plant above about
// 1.5 m; lower parts (tufts, bushes) follow the grass. season_spread
// scatters leaf colors from gold to red from tree to tree.
uniform vec4 season_grass = vec4(0.0);
uniform vec4 season_leaf = vec4(0.0);
uniform float season_spread = 0.0;
// Late dusk: how much the lawn's green is kept against the orange sun and the
// blue shade (ModelStyle.apply_night()).
uniform float dusk_green = 0.0;
// Pines, palms and cacti (the evergreen material): their crowns follow the
// grass a little and never turn to autumn colors.
uniform float evergreen = 0.0;
// Gardens (src/render/garden_view.gd), ground only: grass length per map
// tile, 0 to 1 for lengths 0 to 3, and the color long grass leans to.
uniform sampler2D grass_map : filter_linear, repeat_disable;
uniform float grass_on = 0.0;
uniform vec3 grass_long = vec3(0.11, 0.32, 0.04);
// The park's own land, one texel per tile (1 owned), set by the park view:
// mowing stripes inside, meadow flowers outside. park_on 0 means no map.
uniform sampler2D park_map : filter_linear, repeat_disable;
uniform float park_on = 0.0;
// 1 on the Low graphics setting: the ground leaves out its broad swells,
// cloud shadows and meadow flowers (ModelStyle.set_lite()).
uniform float lite = 0.0;
// Painted ground, ground only (src/render/terrain_view.gd): per tile 1 for
// short grass (r), sand (g), dirt (b) and rock (a), read smoothly and cut at
// a crisp, slightly ragged line, in these colors (linear). shore_sand and
// shore_amt make the sand band along water (water_map in land_mask).
uniform sampler2D paint_map : filter_linear, repeat_disable;
uniform vec3 paint_short = vec3(0.3, 0.6, 0.2);
uniform vec3 paint_sand = vec3(0.8, 0.7, 0.45);
uniform vec3 paint_dirt = vec3(0.45, 0.28, 0.15);
uniform vec3 paint_rock = vec3(0.45, 0.42, 0.4);
uniform vec3 shore_sand = vec3(0.8, 0.7, 0.45);
uniform float shore_amt = 0.5;
// Mountain land only (alpine ground, src/render/terrain_view.gd): ground
// above this height in meters keeps snow on its flatter faces.
uniform float snow_line = 100000.0;
// Seeing inside (src/render/scenery_view.gd): cut_kind is 1 on walls,
// fences and hedges on tile edges (their MultiMesh custom data holds the
// level, the model's height and which side its room is on, 1 its front, -1
// its back, 0 both) and 2 on roofs; 0 on everything else, which
// then costs one comparison. cut_at is the middle of the cut (xyz) and its
// radius (w); cut_way is the camera's forward way on the ground (xy) and how
// far the cut is in, 0 to 1 (z).
instance uniform float cut_kind = 0.0;
// Player colors (shaders/paint.gdshaderinc): the paint code of this thing,
// or with paint_custom on, of each MultiMesh instance in its custom data's
// w; paint_lum is the model's own luminance per slot.
instance uniform float paint_code = 0.0;
instance uniform float paint_custom = 0.0;
instance uniform vec4 paint_lum = vec4(1.0);
instance uniform vec4 cut_at = vec4(0.0);
// A ride's own light by night (RideView._ride_light(), TrackView's track
// and cars): rgb the warm light it throws on itself, a its foot and height
// in whole meters as foot * 256 + height. Zero on everything else. It lights
// the ride over its whole height, wherever its parts swing, without any map
// read. The fraction of a is how far its bulbs are out at night (0 all on,
// 0.75 all out: a closed coaster's track, TrackView._track_light()). On a
// coaster's car copies a is -1: each car's strength is in its custom data's
// red (v_car_light), which also lights its lamps, with no fall off, and its
// role in green (1 first car, 2 last, 3 both, 0 neither; see LAMP_A).
instance uniform vec4 ride_light = vec4(0.0);
instance uniform vec3 cut_way = vec3(0.0);

varying vec3 v_world;
varying vec2 v_center;
varying float v_local_y;
// 1 where seeing inside cut a wall down: its new top.
varying float v_cap;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Value noise in 0 to 1, read from noise_map (ModelStyle.noise_texture()):
// random values on a 128 grid that repeats. Reading between four texels with
// the smooth step already in the place read gives the same noise as four
// hashes and three mixes, at one read.
uniform sampler2D noise_map : filter_linear, repeat_enable;
const float NOISE_N = 128.0;
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_map, (i + f + 0.5) / NOISE_N, 0.0).r;
}

// The same at one read, four unrelated noises: one in each channel.
vec4 vnoise4(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_map, (i + f + 0.5) / NOISE_N, 0.0);
}

varying float v_car_light;
// How much the glow parts here glow at night (ride_light), 0 to 1.
varying float v_bulb_on;
// A train car's head or tail lamp (ModelStyle.FINISH_LAMP): a glow finish
// the paint never takes. Head lamps are the light ones.
const float LAMP_A = 27.0 / 255.0;

void vertex() {
	v_car_light = ride_light.a < 0.0 ? INSTANCE_CUSTOM.r : 0.0;
	v_bulb_on = ride_light.a < 0.0 ? clamp(INSTANCE_CUSTOM.r, 0.0, 1.0) : 1.0 - fract(ride_light.a) / 0.75;
	if (ride_light.a < 0.0 && abs(COLOR.a - LAMP_A) < 0.0019) {
		// On a car copy, head lamps only on the first car, tail lamps only on
		// the last: the others fold away to nothing.
		int role = int(INSTANCE_CUSTOM.g + 0.5);
		bool shown = COLOR.g > 0.45 ? (role == 1 || role == 3) : (role >= 2);
		if (!shown) {
			VERTEX = vec3(0.0);
		}
	}
	paint_vertex(COLOR, paint_custom > 0.5 ? INSTANCE_CUSTOM.w : paint_code, paint_lum);
#ifdef NEAR_FADE
	VERTEX *= 1.0 - smoothstep(fade_radius * 0.55, fade_radius, distance(MODEL_MATRIX[3].xz, fade_eye.xz));
#endif
	scenery_anim(VERTEX, NORMAL, COLOR.a, night, MODEL_MATRIX[3].xz);
	if (sway > 0.0) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float ph = TIME * 1.7 * motion + dot(o.xz, vec2(0.21, 0.17));
		float h = max(VERTEX.y, 0.0);
		float a = sway * motion * (0.022 * h + 0.06 * min(h, 0.5));
		VERTEX.x += sin(ph) * a;
		VERTEX.z += sin(ph * 0.8 + 1.3) * a * 0.6;
	}
	v_cap = 0.0;
	if (cut_kind > 0.5 && cut_way.z > 0.0) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float amt = cut_way.z * (1.0 - smoothstep(cut_at.w - 4.0, cut_at.w, distance(o.xz, cut_at.xz)));
		if (cut_kind > 1.5 && cut_kind < 2.5) {
			// A roof shrinks away into its middle.
			VERTEX *= 1.0 - amt;
		} else if (amt > 0.0 && (INSTANCE_CUSTOM.x > 0.5 || INSTANCE_CUSTOM.y > 2.0)
				&& (INSTANCE_CUSTOM.z == 0.0 || dot(normalize(MODEL_MATRIX[2].xz) * INSTANCE_CUSTOM.z, cut_way.xy) > 0.1)) {
			// Only pieces over 2 m, or stacked, drop: a fence hides nothing.
			// An edge piece whose room lies beyond it, seen from the
			// camera, drops to a stub 0.6 m over the ground (in the piece's
			// own frame, so the stub follows the edge's slope); the pieces
			// stacked on it sink into it. Its shadow follows (the shadow
			// pass runs this too).
			float top = 0.6 - 3.05 * INSTANCE_CUSTOM.x;
			if (cut_kind > 2.5) {
				// A poster, awning or sign hanging on the wall goes with it: it
				// shrinks to nothing once the wall drops.
				VERTEX *= 1.0 - smoothstep(0.0, 0.3, amt);
			}
			float cut = mix(INSTANCE_CUSTOM.y + 0.1, top, amt);
			if (VERTEX.y > cut) {
				VERTEX.y = cut;
				v_cap = 1.0;
			}
		}
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_center = MODEL_MATRIX[3].xz;
	v_local_y = VERTEX.y;
}

// Layered cliff stone at a world point: bands about a meter tall, each a
// little lighter at its top edge, with a dark crack under it. The bands fade
// to a plain blend where they would be too thin to see, so far zoom does
// not shimmer.
vec3 strata(vec3 w, float wobble, float band_w, vec3 turf) {
	float band = (w.y + wobble) / 1.15;
	float id = floor(band);
	float fb = fract(band);
	float pick = hash12(vec2(id, 7.3));
	vec3 c = pick < 0.4 ? strata_warm : (pick < 0.75 ? mix(strata_warm, strata_light, 0.55) : strata_light);
	float fine = 1.0 - smoothstep(0.12, 0.4, band_w);
	c *= mix(1.0, 0.84 + 0.26 * fb, fine);
	// Close up (the ride camera beside a cutting): the rock is mottled,
	// broken by upright joints, and grass clings to the ledges, so the face
	// reads as ground and not as flat painted bands.
	float close = 1.0 - smoothstep(0.015, 0.06, band_w);
	if (close > 0.0) {
		float u = w.x + w.z * 0.93;
		float m1 = vnoise(vec2(u, w.y) * 1.7 + id * 3.1);
		float m2 = vnoise(vec2(u, w.y) * 5.3 + 11.0);
		c *= mix(1.0, 0.8 + 0.32 * m1 + 0.14 * (m2 - 0.5), close);
		float jf = abs(fract(u / 1.4 + hash12(vec2(id, 2.1)) * 3.0) - 0.5);
		float joint = (1.0 - smoothstep(0.008, 0.022, jf)) * smoothstep(0.15, 0.3, fb) * step(0.3, hash12(vec2(id, floor(u / 1.4 + 0.5))));
		c = mix(c, strata_dark, joint * 0.55 * close);
		float ledge = smoothstep(0.84, 0.94, fb + (m1 - 0.5) * 0.18) * smoothstep(0.35, 0.6, m2);
		c = mix(c, turf * (0.85 + 0.3 * m2), ledge * close * 0.9);
	}
	float crack = 1.0 - smoothstep(0.0, 0.07 + band_w, fb);
	c = mix(c, strata_dark, crack * 0.75 * fine);
	return mix(mix(strata_warm, strata_light, 0.4), c, fine * 0.85 + 0.15);
}

void fragment() {
#ifdef STATION_FADE
	// A fine screen of dots that thins out toward the eye: whole outside the
	// radius, gone inside 40 percent of it. Only in the ride camera's own
	// picture (a perspective one): the sun's shadow pass is orthographic, so
	// the station's shadow stays whole.
	float near_keep = smoothstep(near_fade_eye.w * 0.4, max(near_fade_eye.w, 0.001), distance(v_world, near_fade_eye.xyz));
	if (PROJECTION_MATRIX[3][3] < 0.5 && near_keep < 0.999 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) >= near_keep) {
		discard;
	}
#endif
	vec3 base = COLOR.rgb;
	// Meters per pixel, taken here where every pixel runs it.
	vec3 dw = fwidth(v_world);
	bool ground = detail > 0.0;
	// Under the ground (src/render/underground_view.gd), in the variants
	// for parks with underground building only.
	bool ug_below = false;
	float ug_in = 0.0;
#ifdef UNDERGROUND
	// UV.y marks the underground parts: 10 a tunnel's floor and low walls,
	// 20 its roof, 30 a tunnel mouth or the cut of the underground view.
	float ug_flag = UV.y;
	bool ug_marked = ug_flag > 5.0;
	ug_in = ug_inside(v_world.xz);
#ifdef UG_CUT
	bool ug_cut_here = ug_in_cut(v_world.xz);
	// The ground opens at a tunnel mouth and inside the cut.
	if (ground && !ug_marked && (ug_cut_here || ug_hole(v_world.xz) > 0.5)) {
		discard;
	}
	// The cut shows a tunnel without its roof.
	if (ug_cut_here && ug_flag > 15.0 && ug_flag < 25.0) {
		discard;
	}
#endif
	ug_below = !ground && ug_flag < 25.0 && (ug_marked || (ug_hole(v_world.xz) < 0.5 && v_world.y < ug_ground(v_world.xz) - 0.35));
#ifdef UG_CUT
	// Things on the surface over the cut fade to a fine screen of dots.
	if (ug_in > 0.0 && !ground && !ug_marked && !ug_below && ug_dots(FRAGCOORD.xy) < ug_in * 0.85) {
		discard;
	}
#endif
#endif
	bool flow = !ground && COLOR.a < 0.03;
	// Neon (alpha 0.06) sits between flow and the paint steps of glow.
	bool neon = !ground && !flow && COLOR.a < 0.1;
	int f = (ground || flow) ? 0 : (neon ? FINISH_NEON_CODE : finish_code(COLOR.a));
	ROUGHNESS = flow ? ROUGH_GLOSS : finish_roughness(f);
	METALLIC = 0.0;
	vec3 albedo = base;
	vec3 emit = vec3(0.0);
	// How much cliff stone shows, for the snow.
	float stone_m = 0.0;
	// How much sand, dirt or rock paint (or shore sand) covers the grass.
	float paint_m = 0.0;
	if (f > 0) {
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 r = reflect(-wv, wn);
		float fres = pow(1.0 - clamp(dot(wn, wv), 0.0, 1.0), 4.0);
		vec3 env = sky_along(r);
		if (f == 1) {
			// Gloss: lacquer that picks up a little sky at the edges.
			emit = env * fres * 0.18;
		} else if (f == 2) {
			// Metal: the color tints a sky reflection.
			albedo = base * 0.45;
			emit = env * mix(base, vec3(1.0), 0.2) * (0.55 + fres * 0.5);
		} else if (f == 3) {
			// Glass: dark tinted pane that shows the sky, lit from inside at night.
			albedo = base * 0.3;
			emit = env * (0.35 + fres * 0.6) + base * vec3(1.0, 0.85, 0.55) * night * 1.4;
		} else if (f == FINISH_NEON_CODE) {
			// Neon: a grey glass tube with a hint of its color by day; at night,
			// when the lamps come on, it shines steady in its own color.
			float on = night * lamp_on_at(v_world) * v_bulb_on;
			vec3 grey = vec3(dot(base, vec3(0.2126, 0.7152, 0.0722)));
			albedo = mix(grey, base, 0.2) * 0.35 * (1.0 - on);
			emit = env * (0.3 + fres * 0.6) * (1.0 - on * 0.7) + base * on * 3.0;
		} else {
			// Glow: bright by day, glowing at night, with a gentle chase. The
			// brightest things in the park at night; they come on with the
			// lamp front at dusk.
			float chase = 0.72 + 0.28 * sin(TIME * 3.5 * motion - dot(v_world.xz, vec2(0.9, 0.7)));
			if (abs(COLOR.a - LAMP_A) < 0.0019) {
				// A car's lamps burn steady, softer right by the eye (the
				// first row in the ride camera).
				chase = 1.15 * mix(0.06, 1.0, smoothstep(3.0, 10.0, length(VERTEX)));
			}
			albedo = base * 0.55;
			emit = base * (0.55 + night * 2.6 * lamp_on_at(v_world) * v_bulb_on) * chase;
		}
	}
	if (flow) {
		// Moving water. Steep faces (falls, jets, arcs) carry bright streaks
		// that run down; flat water (basins, pools) gets rings that spread
		// from the piece's middle and drifting glints. Reduce motion stops it.
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float t = TIME * motion;
		float flat_part = smoothstep(0.75, 0.92, wn.y);
		vec2 side = normalize(vec2(-wn.z, wn.x) + vec2(0.0001, 0.0));
		float lane = floor(dot(v_world.xz, side) * 7.0);
		float ph = hash12(vec2(lane, 1.7));
		float s = fract(v_world.y * 1.3 + t * (1.6 + ph) + ph * 5.0);
		float streak = smoothstep(0.45, 0.8, s) * (1.0 - smoothstep(0.8, 1.0, s)) * (0.55 + 0.45 * ph);
		float d = length(v_world.xz - v_center);
		float ring = smoothstep(0.55, 1.0, sin(d * 8.0 - t * 3.2)) * (1.0 - smoothstep(0.5, 3.5, d) * 0.6);
		float glint = smoothstep(1.3, 1.8, sin(v_world.x * 2.3 + sin(v_world.z * 1.9 + t * 0.9) * 1.5) + sin(v_world.z * 2.1 - t * 0.7));
		float pattern = mix(streak, max(ring * 0.75, glint * 0.6), flat_part);
		vec3 sheen = sky_along(reflect(-wv, wn));
		albedo = base * 0.7;
		emit = sheen * 0.16 + mix(base, vec3(1.0), 0.7) * pattern * 0.5 + base * night * (0.25 + pattern * 0.6);
	}
#ifndef NO_GROUND
	// The ground's own detail. Models are drawn with solid_model.gdshader,
	// which leaves this out (NO_GROUND): a shorter shader runs faster on the
	// phone's graphics chip for every model pixel.
	if (ground) {
		vec2 q = v_world.xz;
		// Meters per pixel on the ground, for detail that fades out before
		// it is too fine to draw cleanly.
		float px = max(dw.x, dw.z);
		// The two meter noise is too fine to see far out: not read there.
		float n1 = px < 0.35 ? mix(vnoise(q * 0.55), 0.5, smoothstep(0.2, 0.35, px)) : 0.5;
		// One read for the 6 m noise and the daisies' drifts (green channel).
		vec4 n2s = vnoise4(q * 0.16 + 17.0);
		float n2 = n2s.r;
		float n = n1 * 0.55 + n2 * 0.45;
		float green = smoothstep(0.02, 0.12, albedo.g - max(albedo.r, albedo.b));
		// The fine two meter mottle stays faint on grass (strong, it reads as
		// a blurred picture); bare ground keeps it.
		albedo *= mix(0.9 + 0.2 * n, 0.95 + 0.1 * n1 + 0.1 * (n2 - 0.5), green);
		// Three close greens some 5 to 20 m across: a sunny yellow green, the
		// lawn's own and a cool deep green. Felt more than seen: no stains.
		float n3 = lite > 0.5 ? n2 : vnoise(q * 0.055 + 41.0);
		albedo = mix(albedo, albedo * vec3(1.13, 1.07, 0.76), smoothstep(0.56, 0.86, n2) * mix(0.5, 0.65, green));
		albedo = mix(albedo, albedo * vec3(0.8, 0.92, 0.9), smoothstep(0.45, 0.8, n3) * 0.65 * green);
		albedo = mix(albedo, albedo * vec3(1.02, 1.09, 1.0), (1.0 - smoothstep(0.15, 0.42, n3)) * 0.6 * green);
		float own = 1.0;
		if (park_on > 0.0) {
			vec2 puv = q / (vec2(textureSize(park_map, 0)) * 4.0);
			own = (puv.x > 0.0 && puv.y > 0.0 && puv.x < 1.0 && puv.y < 1.0) ? texture(park_map, puv).r : 0.0;
		}
		// Mowing stripes on the park's lawn: one tile wide, all one way, with
		// a clean edge on the tile lines, so they line up with the paths. With
		// the land masks, only on flat unpainted lawn (green of water_map),
		// so hills and banks look like grass, not a mown field. The masks
		// are read once here (both are one texel per tile).
		float mown = own;
		vec2 msize = vec2(1.0);
		vec2 muv = vec2(0.0);
		bool in_mask = false;
		vec4 wg = vec4(0.0);
		vec4 pm = vec4(0.0);
		if (mask_on > 0.0) {
			msize = vec2(textureSize(water_map, 0));
			muv = lm_uv(q, msize);
			in_mask = lm_inside(muv);
			if (in_mask) {
				wg = texture(water_map, muv);
				pm = texture(paint_map, muv);
			}
			mown = wg.y;
		}
		// Grass length from the gardens (0 mown to 1 meadow), read once here:
		// longer grass loses the stripes.
		float gl = 0.0;
		if (grass_on > 0.0) {
			vec2 guv = q / (vec2(textureSize(grass_map, 0)) * 4.0);
			if (guv.x > 0.0 && guv.y > 0.0 && guv.x < 1.0 && guv.y < 1.0) {
				gl = texture(grass_map, guv).r;
			}
		}
		// (Squares of turned stripes read as a carpet pattern at play zoom.)
		float band = sin(q.x * 0.7854);
		float sw = fwidth(band) + 0.12;
		float stripe = smoothstep(-sw, sw, band);
		// The light stripe a little warmer and the dark one a little cooler,
		// as mown grass catches the light, so they read clearly at play zoom.
		albedo *= 1.0 + (stripe - 0.5) * mown * (1.0 - smoothstep(0.0, 0.5, gl)) * green * (1.0 - stone_m) * vec3(0.21, 0.16, 0.07);
		float total = pm.r + pm.g + pm.b + pm.a;
		bool shore = wg.x > 0.01 && shore_amt > 0.0;
		// The smooth read of the water map and the edge wobble, worked out
		// once for the shore, the stone and the lava, and only where one of
		// them has an edge (a plain read between 0 and 1).
		bool w_edge = in_mask && (shore || (wg.a > 0.001 && wg.a < 0.999) || (wg.b > 0.001 && wg.b < 0.999));
		bool edges = w_edge || (in_mask && total > 0.01);
		vec4 ws = wg;
		float jag = 0.0;
		// Real branches, not a choice of two values: a choice may read both.
		if (w_edge) {
			ws = lm_soft(water_map, muv, msize);
		}
		if (edges) {
			jag = lm_jag(q);
		}
		// Only near water or paint is there an edge to draw; elsewhere (most
		// of the lawn) none of this costs anything.
		if (in_mask && (shore || total > 0.01)) {
			// Sand along the water, on the same rounded line as the water's
			// own edge, a third of a tile wide.
			if (shore) {
				float wm = ws.r;
				float sb = lm_cut(wm + jag, 0.2) * shore_amt;
				albedo = mix(albedo, shore_sand * (0.94 + 0.12 * n1), sb);
				paint_m = sb;
			}
			// Painted tiles end in a clear line with rounded corners. The
			// kind is the strongest paint here; the edge is where all paint
			// together passes one half, so two kinds side by side meet with
			// no grass line between them.
			if (total > 0.01) {
				pm = lm_soft(paint_map, muv, msize);
				total = pm.r + pm.g + pm.b + pm.a;
				float m = lm_cut(total + jag, 0.5);
				vec3 pc = paint_short;
				float best = pm.r;
				float dry = 0.0;
				if (pm.g > best) { best = pm.g; pc = paint_sand; dry = 1.0; }
				if (pm.b > best) { best = pm.b; pc = paint_dirt; dry = 1.0; }
				if (pm.a > best) { best = pm.a; pc = paint_rock; dry = 1.0; }
				if (dry < 0.5) {
					// Short grass: a border broken by tufts, pushed out and back
					// by up to a meter, and fine streaks inside, so a patch reads
					// as other grass and not as a smooth pale stain.
					float tuft = vnoise(q * 1.7 + 7.0) * 0.6 + vnoise(q * 4.9) * 0.4;
					m = lm_cut(total + jag + (tuft - 0.5) * 0.4, 0.5);
					pc *= 0.88 + 0.24 * vnoise(q * vec2(2.6, 1.1) + vec2(q.y * 0.5, 0.0));
				}
				if (pm.a >= best) {
					// Rock paint is broken stone in the cliffs' own colors:
					// light and dark patches and fine dark cracks that wander
					// between slabs, gone when too fine to see.
					float c1 = abs(vnoise(q * 0.32 + 3.0) - 0.5);
					// Width from the scale on screen (fwidth(c1) falls to
					// nothing right on a crack and would break it up).
					float f1 = max(0.22 * (fwidth(q.x) + fwidth(q.y)), 0.003);
					float crack = (1.0 - smoothstep(0.3 * f1, 1.3 * f1, c1)) * (1.0 - smoothstep(0.06, 0.15, f1));
					pc = mix(paint_rock, strata_light, 0.4 * smoothstep(0.35, 0.75, n2)) * (0.9 + 0.2 * n1);
					pc = mix(pc, strata_dark * 0.75, crack * 0.35);
				}
				albedo = mix(albedo, pc * (0.9 + 0.2 * n), m);
				paint_m = mix(paint_m, dry, m);
			}
		}
		green *= 1.0 - paint_m;
		if (dusk_green > 0.0) {
			albedo = mix(albedo, albedo * vec3(0.72, 1.18, 0.7), dusk_green * green * 0.7);
		}
		// A soft contact shade on the grass along paths and queues, so a path
		// lies in the lawn and not on it: the path mask (one texel per tile,
		// read smoothly) is one half at a path's edge and falls to nothing
		// about a meter out.
		// Rides, stalls and trees (the mask's green) get a softer one.
		if (w_mask_rect.z > 0.0) {
			vec2 near_m = weather_mask(v_world);
			albedo *= 1.0 - (0.2 * smoothstep(0.22, 0.5, near_m.x) + 0.12 * smoothstep(0.2, 0.5, near_m.y)) * max(green, 0.5);
		}
		// And a soft darker line along the park fence (own is one half on
		// the fence line, read smoothly).
		if (park_on > 0.0) {
			albedo *= 1.0 - 0.1 * smoothstep(0.55, 0.95, 1.0 - abs(own * 2.0 - 1.0)) * green;
		}
		// Shadows of clouds drift slowly over the land by day.
		// Not under the weather's own clouds (they shade the land already),
		// nor at night.
		if (night < 0.99 && w_clouds <= 0.0 && lite < 0.5) {
			float cs = vnoise(q * 0.018 + TIME * vec2(0.05, 0.02) * motion);
			albedo *= 1.0 - 0.17 * smoothstep(0.56, 0.72, cs) * (1.0 - night);
		}
		// Outside the fence: deeper, wilder, with patches of meadow flowers.
		// Meadow flowers: not in the rain, when nobody looks at them.
		if (own < 0.99 && green > 0.0 && paint_m < 0.5 && w_rain <= 0.0 && lite < 0.5) {
			float wild = 1.0 - own;
			// Long meadow grass combed by the wind: soft streaks a few meters
			// long, gone where finer than a few pixels. (A plain mottle here
			// read as a blurred picture.)
			vec2 sq = vec2(q.x * 0.8 + q.y * 0.6, q.y * 0.8 - q.x * 0.6);
			float comb = px < 0.2 ? vnoise(sq * vec2(0.35, 2.2) + 91.0) : 0.5;
			float tone = mix(1.0, 0.86 + 0.28 * comb, 1.0 - smoothstep(0.08, 0.2, px)) * (0.94 + 0.12 * n2);
			albedo = mix(albedo, albedo * vec3(0.74, 0.84, 0.7) * tone, wild * green);
			// Flowers grow in drifts, not as an even speckle: fewer, a little
			// bigger, mostly gold and violet so they never read as salt.
			vec2 cell = floor(q * 1.1);
			// Four random values for the cell at one read.
			vec4 hh = texelFetch(noise_map, ivec2(mod(cell, NOISE_N)), 0);
			float h = hh.g;
			vec2 inside = fract(q * 1.1) - 0.5;
			float spot = 1.0 - smoothstep(0.13, 0.21, length(inside + (hh.ba - 0.5) * 0.5));
			float patch_f = smoothstep(0.58, 0.8, n3);
			if (h > 1.0 - 0.4 * patch_f) {
				float hue = hh.r;
				vec3 bloom = hue < 0.2 ? vec3(1.0, 0.95, 0.85) : (hue < 0.6 ? vec3(1.0, 0.72, 0.1) : vec3(0.7, 0.35, 1.0));
				albedo = mix(albedo, bloom, spot * wild * green);
			}
		}
		// Clover and daisies in patches on the park's lawn, only at play zoom
		// and nearer, where they are a few pixels big, so nothing sparkles.
		if (own > 0.5 && green > 0.0 && paint_m < 0.5 && lite < 0.5 && px < 0.09) {
			float near_f = (1.0 - smoothstep(0.05, 0.09, px)) * green;
			// Clover: soft patches of a cooler, deeper green with pale leaves.
			float cl = smoothstep(0.64, 0.8, vnoise(q * 0.29 + 63.0));
			// Clover grows in the mown lawn, not in long grass.
			cl *= 1.0 - smoothstep(0.2, 0.5, gl);
			if (cl > 0.0) {
				albedo = mix(albedo, albedo * vec3(0.84, 0.98, 0.96), cl * 0.55 * near_f);
				vec2 lq = q * 3.2;
				vec4 lh = texelFetch(noise_map, ivec2(mod(floor(lq) + 40.0, NOISE_N)), 0);
				float ld = length(fract(lq) - 0.5 + (lh.ba - 0.5) * 0.4) / 3.2;
				float leaf = 1.0 - smoothstep(0.05 - px * 0.5, 0.05 + px * 0.5, ld);
				albedo = mix(albedo, albedo * vec3(1.15, 1.22, 1.05), leaf * step(0.45, lh.g) * cl * near_f * (1.0 - smoothstep(0.035, 0.06, px)));
			}
			// Daisies, and a few buttercups, in drifts.
			// Few and in clear drifts: spread evenly, white dots read as salt.
			float drift = smoothstep(0.68, 0.88, n2s.g);
			if (drift > 0.0) {
				vec2 dq = q * 1.7;
				vec4 dh = texelFetch(noise_map, ivec2(mod(floor(dq) + 70.0, NOISE_N)), 0);
				if (dh.g > 1.0 - 0.3 * drift) {
					float dd = length(fract(dq) - 0.5 + (dh.ba - 0.5) * 0.5) / 1.7;
					float petal = 1.0 - smoothstep(0.085 - px * 0.5, 0.085 + px * 0.5, dd);
					float eye = 1.0 - smoothstep(0.03 - px * 0.3, 0.03 + px * 0.3, dd);
					vec3 bloom = dh.r < 0.22 ? vec3(1.0, 0.78, 0.08) : mix(vec3(1.0, 0.98, 0.93), vec3(1.0, 0.72, 0.05), eye);
					albedo = mix(albedo, bloom, petal * near_f);
				}
			}
		}
		if (gl > 0.01) {
			// Longer grass: the lawn's own green, deeper and richer, combed
			// into soft streaks, and at full length it is meadow. Mown and
			// long grass meet in a soft edge over a tile with a little
			// wobble, so a patch never reads as a stain.
			float streak = vnoise(q * vec2(3.1, 0.9) + vec2(q.y * 0.7, 0.0));
			vec3 longc = mix(albedo * vec3(0.9, 0.97, 0.85), grass_long, 0.1) * mix(1.0, 0.9 + 0.2 * streak, 1.0 - smoothstep(0.06, 0.16, px));
			float gm = smoothstep(0.0, 1.0, gl + (n2 - 0.5) * 0.3);
			albedo = mix(albedo, longc, gm * 0.8 * (1.0 - paint_m));
		}
		float rock = 1.0 - COLOR.a;
		// On the map, stone comes from the stone mask (alpha of water_map:
		// the tiles the mesh draws as cliff stone), read smoothly and cut at
		// a rounded, slightly ragged line, so its edge never follows the
		// mesh's triangles: no teeth where a wall meets a floor, a rim or
		// paint. Away from an edge the plain read is 0 or 1 and costs nothing
		// more. Past the map edge the meadow keeps its vertex rock.
		bool rock_cut = false;
		if (in_mask) {
			rock = wg.a;
			if (rock > 0.001 && rock < 0.999) {
				rock = lm_cut(ws.a + jag, 0.5);
			}
			rock_cut = true;
		}
		if (rock > 0.12 || (rock_cut && rock > 0.0)) {
			// Off the map: stone wherever the rock amount passes a low mark,
			// with noise for a ragged edge where a cliff dies out sideways.
			float r = rock + (n1 - 0.5) * 0.16 + (n2 - 0.5) * 0.08;
			float m = rock_cut ? rock : smoothstep(0.2, 0.3, r);
			vec3 stone = strata(v_world, (n2 - 0.5) * 0.9, dw.y / 1.15, albedo);
			stone *= rock_cut ? 1.0 : 0.85 + 0.15 * smoothstep(0.3, 0.6, r);
			albedo = mix(albedo, stone, m);
			stone_m = m;
		}
		// Snow on high mountain land: above the snow line, with a ragged
		// edge, thinning on steep faces (the smooth normal, so the edge
		// never follows the triangles) so cliff bands still show.
		if (v_world.y > snow_line - 4.0) {
			vec3 sns = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			// Broad noise only: the fine one shows its grid as blocks
			// where a gentle slope spreads the edge out.
			float sn = smoothstep(snow_line - 1.5, snow_line + 1.5, v_world.y + (n2 - 0.5) * 4.0 + (n3 - 0.5) * 5.0);
			sn *= smoothstep(0.3, 0.6, sns.y);
			// Only on the map, fading out a few tiles past its edge: the
			// made up hills outside would catch it in loose blotches.
			float mout = 99.0;
			if (mask_on > 0.0) {
				vec2 mo = max(max(-muv, muv - 1.0), vec2(0.0)) * msize;
				mout = max(mo.x, mo.y);
			}
			sn *= 1.0 - smoothstep(0.5, 4.0, mout);
			albedo = mix(albedo, vec3(0.8, 0.85, 0.92) * (0.94 + 0.08 * n1), sn);
			paint_m = max(paint_m, sn);
		}
		// Old lava flows (blue of water_map): a dark cooled crust in plates
		// with fine cracks that glow orange, faintly by day and strongly at
		// night, slowly pulsing (steady with reduced motion). Only on flat
		// faces: the flow's sides stay cliff stone and its top reads as
		// ground to build on. The cracks fade out when too fine to see.
		if (in_mask && wg.b > 0.001) {
			float lv = wg.b;
			if (lv < 0.999) {
				lv = lm_cut(ws.b + jag, 0.5);
			}
			vec3 fnl = normalize(cross(dFdx(v_world), dFdy(v_world)));
			lv *= smoothstep(0.82, 0.92, abs(fnl.y));
			if (lv > 0.0) {
				// Plates about 2.5 m across: a good few pixels at play zoom.
				vec2 cq = q * 0.4;
				vec2 cell = floor(cq);
				vec2 fq = fract(cq);
				float d1 = 8.0;
				float d2 = 8.0;
				vec2 c1 = cell;
				for (int j = -1; j <= 1; j++) {
					for (int i = -1; i <= 1; i++) {
						vec2 o = vec2(float(i), float(j));
						vec2 pt = o + 0.1 + 0.8 * vec2(hash12(cell + o + 1.7), hash12(cell + o + 9.3));
						float d = length(pt - fq);
						if (d < d1) {
							d2 = d1;
							d1 = d;
							c1 = cell + o;
						} else if (d < d2) {
							d2 = d;
						}
					}
				}
				float edge = d2 - d1;
				float px = fwidth(cq.x) + fwidth(cq.y);
				// Cracks about a pixel wide at any zoom and a few centimeters
				// close up, gone when plates get too small to tell apart. The
				// width comes from the plate scale on screen, not from
				// fwidth(edge): that falls to nothing right on a crack (the
				// two sides cancel), which broke the lines into dashes.
				float seen = 1.0 - smoothstep(0.25, 0.5, px);
				float fe = max(0.6 * px, 0.05);
				float crack = (1.0 - smoothstep(0.15 * fe, 0.7 * fe, edge)) * seen;
				float ph = hash12(c1 + 4.4);
				vec3 crust = lava_crust * (0.85 + 0.35 * ph + 0.2 * n1);
				crust *= 0.88 + 0.17 * smoothstep(0.0, 0.3, edge);
				albedo = mix(albedo, crust, lv);
				stone_m = max(stone_m, lv);
				paint_m = max(paint_m, lv);
				float pulse = 1.0 + 0.4 * motion * sin(TIME * 0.7 + ph * 6.283);
				albedo = mix(albedo, lava_glow * 0.4, crack * lv * 0.4);
				emit += lava_glow * crack * lv * pulse * mix(0.25, 2.4, night);
				// Too far out for the cracks: a faint warm glow over the flow
				// at night instead, so it still reads as lava.
				emit += lava_glow * (1.0 - seen) * lv * night * 0.05 * pulse;
			}
		}
	}
#endif
	if (season_grass.a + season_leaf.a > 0.0 && (ground || sway > 0.0)) {
		float green = smoothstep(0.02, 0.12, base.g - max(base.r, base.b)) * (1.0 - stone_m) * (1.0 - paint_m) * (1.0 - 0.65 * evergreen);
		if (green > 0.0) {
			float crown = ground ? 0.0 : smoothstep(1.1, 1.9, v_local_y) * (1.0 - evergreen);
			vec4 s = mix(season_grass, season_leaf, crown);
			vec3 tc = s.rgb;
			if (season_spread > 0.0) {
				float h = hash12(floor(v_center * 0.37) + 0.5);
				vec3 other = h < 0.5 ? vec3(0.75, 0.08, 0.03) : vec3(0.95, 0.6, 0.02);
				tc = mix(tc, other, abs(h - 0.5) * 1.6 * season_spread * crown);
			}
			const vec3 LUM = vec3(0.2126, 0.7152, 0.0722);
			// Grass keeps most of its own lightness; tree crowns keep less of
			// it, so autumn leaves stay bright orange and gold, not brown.
			vec3 graded = mix(tc, tc * dot(albedo, LUM) / max(dot(tc, LUM), 0.002), mix(0.6, 0.25, crown));
			albedo = mix(albedo, graded, green * s.a);
		}
	}
	if (sway > 0.0 && !ground) {
		// Leaves a little richer than the lawn, so trees read as real green.
		float l = dot(albedo, vec3(0.2126, 0.7152, 0.0722));
		albedo = max(mix(vec3(l), albedo, 1.2), vec3(0.0));
	}
	if (weather_on() && !ug_below) {
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float px_m = length(dw);
		ROUGHNESS = weather_surface(v_world, wn, wv, px_m, f == 0 && !flow, ground, stone_m, ROUGHNESS, albedo, emit);
	}
	if (night > 0.0 || burst_light.w > 0.0) {
		// Moonlit blue, with true colors back where lamps, rides and bursts
		// light it.
		vec3 lit = night_light_at(v_world) * night * lamp_on_at(v_world);
		if (ride_light.a < 0.0) {
			lit = max(lit, ride_light.rgb * v_car_light * night * lamp_on_at(v_world));
		} else if (ride_light.a != 0.0) {
			// Full at the foot, easing to half at the top, never gone.
			float foot = floor(ride_light.a / 256.0);
			float tall = max(floor(ride_light.a - foot * 256.0), 2.0);
			float up_k = clamp((v_world.y - foot) / tall, 0.0, 1.0);
			lit = max(lit, ride_light.rgb * mix(1.0, 0.5, up_k * up_k) * night * lamp_on_at(v_world));
		}
		const vec3 LUM_N = vec3(0.2126, 0.7152, 0.0722);
		float ll = dot(lit, LUM_N);
		// Pools lean to a warm cream, so pale paths under lamps read as
		// lamplight, not pink. Built things keep more of the lights' own
		// colors, so a lime ride stays lime.
		lit = mix(lit, ll * vec3(1.0, 0.78, 0.52) * 1.15, ground ? 0.5 : 0.25);
		// Many bulbs together add up: the light is held under a ceiling, so
		// a lit ride keeps its color and white keeps its form.
		lit = soft_cap(lit, ground ? LIT_CAP_GROUND : LIT_CAP);
		if (!ground) {
			// The light comes from lamps above and around: tops get the
			// most, sides less, so lit shapes keep their form.
			float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
			lit *= 0.6 + 0.4 * clamp(up * 0.5 + 0.5, 0.0, 1.0);
		}
		ll = dot(lit, LUM_N);
		if (view_haze_end > 0.0) {
			// In the ride camera, pale things right by the eye (a station deck
			// under its lights) would burn to white: close by, the light is
			// held under a ceiling.
			float near_eye = 1.0 - smoothstep(8.0, 24.0, distance(v_world, CAMERA_POSITION_WORLD));
			lit *= mix(1.0, min(1.0, 0.3 / max(dot(lit, LUM_N), 0.001)), near_eye);
			ll = dot(lit, LUM_N);
		}
		// Grass under a lamp keeps reading as grass, softened toward the
		// lamp's warm light: at full green the pools read as green spots.
		float lum_a = dot(albedo, LUM_N);
		vec3 lit_albedo = ground ? mix(albedo, vec3(lum_a) * 1.15, 0.5) : albedo;
		emit += lit_albedo * lit;
		// A running coaster's cars carry their own warm light on top of what
		// lights them, so the train stands out from its lit track and can be
		// followed through the dark (dark paint glows a little too).
		emit += (albedo * 0.7 + 0.1) * ride_light.rgb * v_car_light * 0.6 * night * lamp_on_at(v_world);
		// A firework lights everything in its own color: red reads red on
		// green grass too.
		emit += mix(albedo, vec3(lum_a) + 0.1, 0.7) * burst_light_at(v_world);
		// Less moon blue where a lamp is the main light. Pale built things
		// (paths, decks) keep a little warmth; open ground goes deeper blue.
		vec3 graded = night_albedo(albedo);
		if (ground) {
			graded *= 1.0 - 0.22 * night_grade.a;
		} else {
			float pale = smoothstep(0.4, 0.75, lum_a);
			graded = mix(graded, albedo * vec3(0.5, 0.42, 0.36), pale * 0.8 * night_grade.a);
			// A faint warm spill of lamplight on pale paving and decks.
			emit += albedo * vec3(0.06, 0.04, 0.018) * pale * night;
		}
		albedo = mix(graded, albedo * 0.45, smoothstep(0.06, 0.5, ll) * (ground ? 0.45 : 0.7));
	}
	float ug_fade = 1.0;
#ifdef UG_CUT
	if (ground && ug_cut.w > 0.5) {
		// A soft shade on the ground round the cut, so its edge reads.
		float rim = distance(v_world.xz, ug_cut.xy) - ug_cut.z;
		float k = rim > 0.0 ? 0.4 * (1.0 - smoothstep(0.0, 2.5, rim)) : 0.0;
		albedo *= 1.0 - k;
		emit *= 1.0 - k;
	}
#endif
#ifdef UNDERGROUND
	if (ug_below) {
		// In a tunnel: no sun or sky, only warm lamplight (UV.x on the
		// tunnel walls, a little everywhere). From the park camera the inside
		// fades to dark a few meters in from the mouth. The cut of the
		// underground view shows it in plain daylight.
		float lamp_k = 0.05 + UV.x * 1.1;
		if (ug_eye.w > 0.0) {
			// The rider's car carries a warm light of its own: the car, the
			// arms and the wall close by. Faces turned to the eye catch more,
			// so the rock keeps its form as it rushes past.
			float near_eye = 1.0 - smoothstep(0.5, 3.4, distance(v_world, ug_eye.xyz));
			float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
			lamp_k = lamp_k * (0.7 + 0.5 * facing) + ug_eye.w * near_eye * near_eye * (0.3 + 0.4 * facing);
		}
		vec3 lamp = base * UG_WARM * lamp_k;
		vec3 dark_emit = (f >= 4 ? emit : vec3(0.0)) + lamp;
		albedo = mix(albedo * 0.06, albedo, ug_in);
		emit = mix(dark_emit, emit, ug_in);
		if (view_haze_end <= 0.0) {
			ug_fade = mix(smoothstep(0.05, 0.5, ug_soft_at(v_world.xz)), 1.0, ug_in);
		}
	}
#endif
	vec2 out_lo = map_rect.xy - v_world.xz;
	vec2 out_hi = v_world.xz - map_rect.zw;
	float outside = length(max(max(out_lo, out_hi), vec2(0.0)));
	float haze = smoothstep(haze_start, haze_end, outside);
	// A thin pale line just past the map edge, about two pixels wide at
	// every zoom, so the edge reads while building and the land and water
	// still run on past it. Quieter than the white fence of owned land. On
	// the ground only: on a tree or a roof across the edge it drew a pale
	// loop.
	if (view_haze_end <= 0.0 && ground) {
		float d_px = outside / max(max(dw.x, dw.z), 0.0001);
		haze = max(haze, 0.24 * smoothstep(0.0, 0.5, d_px) * (1.0 - smoothstep(1.4, 2.6, d_px)));
	}
	if (view_haze_end > 0.0) {
		haze = max(haze, smoothstep(view_haze_start, view_haze_end, distance(v_world, CAMERA_POSITION_WORLD)));
	}
	// Far out the haze turns from the pale horizon to sky blue.
	vec3 hc = mix(haze_color, sky_top, smoothstep(haze_end, haze_end * 3.5, outside) * 0.8);
	if (view_haze_end > 0.0) {
		// The ride camera's sky is pale at the horizon, so far land fades to
		// that, not to the blue overhead.
		hc = haze_color;
	}
	if (ug_below) {
		haze = 0.0;
	}
	// The cut top of a wall while seeing inside: darker, so it reads as a
	// cut and not as the wall's own top.
	if (v_cap > 0.99) {
		albedo *= 0.45;
		emit *= 0.45;
	}
	if (f < 4 && !flow) {
		// Whatever adds up on a surface that is not a light (lamps, sky,
		// moon), the brightest channel bends softly under 1, the others
		// with it: no burnt white on lit rides, the hue stays.
		float m = max(emit.r, max(emit.g, emit.b));
		if (m > 0.78) {
			emit *= (0.78 + 0.2 * (1.0 - exp((0.78 - m) / 0.2))) / m;
		}
	}
#ifdef FAINT
	// Washed toward a pale grey so the ride's own colors step back.
	float wash_l = dot(albedo, vec3(0.3, 0.55, 0.15));
	albedo = mix(albedo, vec3(wash_l * 0.6 + 0.3), 0.5);
	// Its lights dim more by night, when they would carry it as built.
	emit *= mix(0.5, 0.3, night);
	ALPHA = faint_alpha;
#endif
	ALBEDO = albedo * (1.0 - haze) * ug_fade;
	EMISSION = (emit * (1.0 - haze) + hc * haze) * ug_fade;
}
