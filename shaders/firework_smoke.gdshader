// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Firework smoke: soft puffs that drift with the wind and spread, glowing in
// their burst's color at first and lit by any burst nearby after that.
// Moved here from data written once (see fireworks_view.gd):
//   origin            start position
//   basis column 0    drift, m/s
//   basis column 1    (start time s, life s, radius m)
//   COLOR             the burst's color
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float now = 0.0;
uniform vec4 burst_light = vec4(0.0);
uniform vec3 burst_color = vec3(0.0);

varying vec3 v_col;
varying float v_alpha;
varying vec2 v_uv;

void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz;
	vec3 drift = MODEL_MATRIX[0].xyz;
	vec3 tl = MODEL_MATRIX[1].xyz;
	float t = now - tl.x;
	if (t < 0.0 || t > tl.y || tl.y <= 0.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
		v_alpha = 0.0;
	} else {
		float u = t / tl.y;
		vec3 p = p0 + drift * t;
		float r = tl.z * (0.55 + 0.9 * sqrt(u));
		vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		c.xy += VERTEX.xy * r;
		POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
		v_uv = VERTEX.xy;
		vec3 own = COLOR.rgb * 0.5 * exp(-t * 1.2);
		float d = distance(p, burst_light.xyz);
		vec3 lit = burst_color * burst_light.w * 0.6 / (1.0 + d * d * 0.004);
		// Thin, soft and tinted by its burst, never a grey blot.
		v_col = mix(vec3(0.2, 0.22, 0.34), COLOR.rgb * 0.6 + vec3(0.1, 0.1, 0.16), 0.5) + own + lit;
		v_alpha = 0.16 * smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.4, 1.0, u));
		// In the ride camera's perspective picture a puff close to the eye
		// fades out, so the ride never drives into a grey veil.
		if (PROJECTION_MATRIX[3][3] < 0.5) {
			v_alpha *= smoothstep(3.0, 8.0, length((VIEW_MATRIX * vec4(p, 1.0)).xyz));
		}
	}
}

void fragment() {
	float d = length(v_uv);
	float a = 1.0 - smoothstep(0.0, 1.0, d);
	a = a * a * v_alpha;
	ALBEDO = v_col;
	ALPHA = a;
}
