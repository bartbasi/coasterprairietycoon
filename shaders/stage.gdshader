// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The grass stage under a coaster on its card (UiThumbs): the vertex color
// as it is (grass fading into the card's color), and the sun's shadow
// darkening it by shadow_strength. No other light, so the colors match the
// card exactly. Opaque: the soft edge is in the colors, not in alpha.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float shadow_strength = 0.4;

void fragment() {
	ALBEDO = COLOR.rgb;
}

void light() {
	DIFFUSE_LIGHT += vec3(mix(1.0 - shadow_strength, 1.0, ATTENUATION));
}
