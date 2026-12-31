// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The light tunnel's rings (FEATURES F20, src/render/track_extras.gd): one
// MultiMesh instance per ring. COLOR.rgb is the ring's color and COLOR.a how
// brightly it is lit now (0 to 1), set from the trains each frame. Unlit
// rings are a dark glassy tube; lit ones glow past white, so the night's
// glow pass blooms them.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float night = 0.0;

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	float lit = v_col.a;
	vec3 dark = v_col.rgb * mix(0.3, 0.1, night);
	vec3 bright = v_col.rgb * mix(1.3, 2.8, night) + vec3(0.25) * lit;
	ALBEDO = mix(dark, bright, lit);
}
