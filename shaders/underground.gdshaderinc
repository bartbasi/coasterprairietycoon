// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Underground building, for the solid variants and the figures. The
// underground view (src/render/underground_view.gd) sets these through
// ModelStyle.set_underground() and set_underground_cut().

// Corner heights in meters, (map width + 1) by (map height + 1).
uniform sampler2D ug_height : filter_linear, repeat_disable;
// One texel per tile: 1 where a tunnel mouth opens the ground. Read sharp for
// the hole and soft for the fade into a tunnel.
uniform sampler2D ug_holes : filter_nearest, repeat_disable;
uniform sampler2D ug_soft : filter_linear, repeat_disable;
// The map size in tiles.
uniform vec2 ug_tiles = vec2(1.0);
// The underground view: center x and z, radius in meters, and 1 while on.
uniform vec4 ug_cut = vec4(0.0);
// 1 in a park with underground building. The figures read it; the solid
// variants are only used in such parks anyway.
uniform float ug_on = 0.0;

// The ride camera's eye, and how much warm light the rider's own car
// carries in a tunnel (0 off the ride). Set by ModelStyle.set_underground_eye().
uniform vec4 ug_eye = vec4(0.0);

const vec3 UG_WARM = vec3(1.0, 0.68, 0.38);

// The ground height under a world point, smooth between the corners.
float ug_ground(vec2 q) {
	vec2 uv = (q / 4.0 + 0.5) / (ug_tiles + 1.0);
	return texture(ug_height, uv).r;
}

// 1 on a tile with a tunnel mouth, else 0. 0 off the map.
float ug_hole(vec2 q) {
	vec2 t = q / 4.0;
	if (t.x < 0.0 || t.y < 0.0 || t.x >= ug_tiles.x || t.y >= ug_tiles.y) {
		return 0.0;
	}
	return texture(ug_holes, t / ug_tiles).r;
}

// The same, smooth from tile middle to tile middle: one half at the edge of
// a mouth tile, 0 two meters on.
float ug_soft_at(vec2 q) {
	return texture(ug_soft, q / (4.0 * ug_tiles)).r;
}

// True inside the underground view's circle.
bool ug_in_cut(vec2 q) {
	return ug_cut.w > 0.5 && distance(q, ug_cut.xy) < ug_cut.z;
}

// 0 outside the circle to 1 three meters in: the soft edge.
float ug_inside(vec2 q) {
	if (ug_cut.w < 0.5) {
		return 0.0;
	}
	return 1.0 - smoothstep(ug_cut.z - 3.0, ug_cut.z, distance(q, ug_cut.xy));
}

// An even 4 by 4 screen of thresholds in 0 to 1, for fading by dots.
float ug_dots(vec2 frag) {
	ivec2 p = ivec2(mod(floor(frag), 4.0));
	int i = p.x + p.y * 4;
	const float M[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (M[i] + 0.5) / 16.0;
}

// How a figure at a world point is lit: 1 in the open, dark in a tunnel.
// Only in a park with underground building and outside the view's circle.
float ug_figure_light(vec3 w) {
	if (ug_on < 0.5 || ug_hole(w.xz) > 0.5) {
		return 1.0;
	}
	float below = step(w.y, ug_ground(w.xz) - 0.35);
	return mix(1.0, 0.08, below * (1.0 - ug_inside(w.xz)));
}
