// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The sign over a broken ride (BrokenSigns): a warning triangle with a "!",
// facing the camera, drawn over everything. Its size comes in the instance's
// scale (the view keeps it about the same on screen at every zoom). It is
// unshaded and reads no night value, so it is as bright at night as by day;
// its shape and the "!" tell it apart, with a dark rim that reads on any
// ground.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 fill : source_color = vec3(1.0, 0.72, 0.1);
uniform vec3 ink : source_color = vec3(0.07, 0.07, 0.13);
varying vec2 v_q;

void vertex() {
	v_q = VERTEX.xy;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * s, 0.0), 1.0);
}

// Distance to an upright equilateral triangle of circumradius-like size r.
float sd_tri(vec2 p, float r) {
	const float k = 1.7320508;
	p.x = abs(p.x) - r;
	p.y = p.y + r / k;
	if (p.x + k * p.y > 0.0) {
		p = vec2(p.x - k * p.y, -k * p.x - p.y) / 2.0;
	}
	p.x -= clamp(p.x, -2.0 * r, 0.0);
	return -length(p) * sign(p.y);
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

void fragment() {
	vec2 q = v_q + vec2(0.0, 0.14);
	float aa = fwidth(v_q.y) * 1.2;
	// A rounded triangle: dark rim outside, then the bright face.
	float d = sd_tri(q, 0.66) - 0.16;
	float rim = 1.0 - smoothstep(0.0, aa, d - 0.11);
	float face = 1.0 - smoothstep(0.0, aa, d);
	// The "!": a tapered bar and a dot.
	vec2 e = v_q - vec2(0.0, 0.02);
	float bar = sd_box(e - vec2(0.0, 0.19), vec2(0.075 - (0.19 - e.y) * 0.04, 0.27)) - 0.03;
	float dot_d = length(e - vec2(0.0, -0.27)) - 0.095;
	float mark = 1.0 - smoothstep(0.0, aa, min(bar, dot_d));
	vec3 c = mix(ink, fill, face);
	c = mix(c, ink, mark * face);
	ALBEDO = c;
	ALPHA = rim;
}
