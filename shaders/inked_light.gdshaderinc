// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The direction B light: three flat bands (shade, half and full light), hard
// shadows, and a fine printed dot screen in the shade band. All light is done
// here, so shade_color stands in for ambient light.

uniform vec3 shade_color = vec3(0.16, 0.13, 0.25);
uniform float night = 0.0;

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float sh = smoothstep(0.4, 0.6, ATTENUATION);
	float l = ndl * sh;
	float band = smoothstep(0.02, 0.06, l) * 0.5 + smoothstep(0.22, 0.26, l) * 0.5;
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / 5.0;
	vec2 f = fract(g) - 0.5;
	float dots = 1.0 - smoothstep(0.24, 0.32, length(f));
	float shade = 1.0 - dots * 0.28 * (1.0 - step(0.25, band));
	DIFFUSE_LIGHT += shade_color * shade + LIGHT_COLOR / PI * band;
}
