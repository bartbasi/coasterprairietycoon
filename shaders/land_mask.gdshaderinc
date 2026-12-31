// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Soft edged masks of the map, one texel per tile, read smoothly and cut at
// a crisp line: shores and painted ground end in clear lines with rounded
// corners, not in stairs of tile edges. Included by the solid shader (the
// ground: sand band at the shore, painted ground) and the water shader (the
// water's own outline). src/render/terrain_view.gd fills the maps.
//
// A tile's texel sits at its middle, so the smooth value is 0.5 exactly on a
// straight edge between a tile in and a tile out, and corners round off by
// less than a quarter of a tile.

// 1 where a tile holds water.
uniform sampler2D water_map : filter_linear, repeat_disable;
// 1 once the terrain view has filled the maps.
uniform float mask_on = 0.0;

float lm_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float lm_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = lm_hash(i);
	float b = lm_hash(i + vec2(1.0, 0.0));
	float c = lm_hash(i + vec2(0.0, 1.0));
	float d = lm_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// The map texture coordinate of a world point (tiles are 4 m), or a value
// out of 0 to 1 off the map.
vec2 lm_uv(vec2 q, vec2 tex_size) {
	return q / (tex_size * 4.0);
}

bool lm_inside(vec2 uv) {
	return uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0;
}

// The mask a little smoother than plain filtering: the middle and four
// reads 0.4 of a tile away. A diagonal run of tiles then gives a smooth
// line, not a wave with a bump per tile; a straight edge stays on the tile
// edge, and a lone tile stays a round pond. Only worth calling where the
// plain read is over 0.01 (elsewhere it cannot reach the cut).
vec4 lm_soft(sampler2D m, vec2 uv, vec2 tex_size) {
	vec2 o = vec2(0.4) / tex_size;
	vec4 c = texture(m, uv) * 2.0;
	c += texture(m, uv + vec2(o.x, 0.0)) + texture(m, uv - vec2(o.x, 0.0));
	c += texture(m, uv + vec2(0.0, o.y)) + texture(m, uv - vec2(0.0, o.y));
	return c / 6.0;
}

// A small wobble added to a mask value before the cut, so edges are a
// little irregular. At most 0.07, so a shore moves less than a tenth of a
// tile.
float lm_jag(vec2 q) {
	return (lm_noise(q * 0.8 + 5.0) - 0.5) * 0.1 + (lm_noise(q * 0.31 + 11.0) - 0.5) * 0.04;
}

// 0 to 1: how much of this pixel is past the cut at mark, antialiased.
float lm_cut(float v, float mark) {
	float aa = fwidth(v) * 0.75 + 0.002;
	return smoothstep(mark - aa, mark + aa, v);
}
