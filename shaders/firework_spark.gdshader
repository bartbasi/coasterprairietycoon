// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// One firework spark per MultiMesh instance, moved entirely here: the
// fireworks view writes each spark once, at launch, and never touches it
// again. A spark flies with drag and gravity from its start, drawn as a
// glowing streak along its motion (its trail), and changes color over its
// life. Works from the ortho park camera and the perspective ride camera.
//
// Instance data (the transform is used as plain numbers):
//   origin            start position, world meters
//   basis column 0    start velocity, m/s
//   basis column 1    (start time s, life s, drag per s)
//   basis column 2    (gravity m/s2, size m, trail s)
//   COLOR             first color, a = look (0 plain, 1 crackle, 2 strobe,
//                     3 lift, 4 comet head)
//   INSTANCE_CUSTOM   last color, a = random 0 to 1
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float now = 0.0;
// 1 normal; lower with reduce motion (crackle and strobe go soft).
uniform float motion = 1.0;

varying vec3 v_col;
varying float v_fade;
varying vec2 v_uv;
varying float v_flick;
varying float v_hot;

vec3 pos_at(vec3 p0, vec3 v0, float k, float g, float t) {
	float e = exp(-k * t);
	float a = (1.0 - e) / k;
	return p0 + v0 * a - vec3(0.0, g, 0.0) * (t / k - a / k);
}

// Full strength color: the brightest channel at 1, so red stays red.
vec3 pure(vec3 c) {
	return c / max(max(c.r, max(c.g, c.b)), 0.02);
}

void vertex() {
	vec3 p0 = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 tk = MODEL_MATRIX[1].xyz;
	vec3 gs = MODEL_MATRIX[2].xyz;
	float t = now - tk.x;
	float life = tk.y;
	float k = max(tk.z, 0.01);
	float g = gs.x;
	float look = COLOR.a * 4.0;
	v_hot = 0.0;
	if (t < 0.0 || t > life || life <= 0.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
		v_fade = 0.0;
	} else {
		float u = t / life;
		vec3 p = pos_at(p0, v0, k, g, t);
		// The trail: where the spark was a moment ago, never before its start.
		vec3 q = pos_at(p0, v0, k, g, max(t - gs.z, 0.0));
		vec3 pv = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		vec3 qv = (VIEW_MATRIX * vec4(q, 1.0)).xyz;
		// One screen pixel in view units here, so sparks keep a few pixels of
		// width when the park camera is far out.
		float ortho = step(0.999, PROJECTION_MATRIX[3][3]);
		float px = 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) * mix(max(-pv.z, 0.1), 1.0, ortho);
		vec2 dir = pv.xy - qv.xy;
		float len = length(dir);
		dir = len > 0.0001 ? dir / len : vec2(0.0, 1.0);
		vec2 side = vec2(-dir.y, dir.x);
		float w = max(gs.y, px * 2.2);
		// VERTEX.y runs from the tail (-1) to the head (+1).
		float along = VERTEX.y * 0.5 + 0.5;
		vec3 c = mix(qv, pv, along);
		c.xy += dir * VERTEX.y * w + side * VERTEX.x * w * mix(0.5, 1.0, along);
		POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
		v_uv = vec2(VERTEX.x, along);
		// White hot for the first instant, then the full color (first to
		// last), then a darker ember shade while it falls.
		vec3 col = pure(mix(COLOR.rgb, INSTANCE_CUSTOM.rgb, smoothstep(0.2, 0.7, u)));
		vec3 ember = pure(col * vec3(1.0, 0.55, 0.3) + vec3(0.25, 0.06, 0.0)) * 0.55;
		col = mix(col, ember, smoothstep(0.6, 0.95, u));
		if (look < 2.5) {
			v_hot = 1.0 - smoothstep(0.02, 0.16, t);
		}
		v_col = col;
		float fade = (1.0 - smoothstep(0.7, 1.0, u)) * smoothstep(0.0, 0.02, t);
		float r = INSTANCE_CUSTOM.a;
		v_flick = 1.0;
		if (look > 0.5 && look < 1.5) {
			// Crackle: late in life each spark breaks into quick flashes.
			float f = step(0.5, fract(sin((floor(now * 24.0) + r * 91.0) * 12.9898) * 43758.5453));
			v_flick = mix(1.0, mix(0.6, f * 2.2, motion), smoothstep(0.45, 0.6, u));
		} else if (look > 1.5 && look < 2.5) {
			// Strobe: slow blinking points; a soft glow with reduce motion.
			float b = step(0.0, sin(now * 9.0 + r * 30.0));
			v_flick = mix(0.9, b * 1.8, motion);
		} else if (look > 2.5) {
			// The rising shell: a little flicker.
			v_flick = 0.8 + 0.2 * sin(now * 40.0 + r * 10.0) * motion;
		}
		// In the ride camera's perspective picture a spark close to the eye
		// fades out, so a burst the ride passes through never fills the view.
		if (ortho < 0.5) {
			fade *= smoothstep(3.0, 8.0, length(pv));
		}
		v_fade = fade;
	}
}

void fragment() {
	float x = v_uv.x;
	// Soft across, brightest at the head, thin toward the tail.
	float across = 1.0 - smoothstep(0.0, 1.0, abs(x));
	float head = smoothstep(0.0, 0.9, v_uv.y);
	head *= head;
	float core = (1.0 - smoothstep(0.0, 0.4, abs(x))) * smoothstep(0.75, 1.0, v_uv.y);
	// Pure color; white only in the hot core of the first instant. The
	// night glow blooms the bright heads in their own color.
	vec3 c = v_col * (across * head * 1.1 + core * 0.5);
	c = mix(c, vec3(1.0, 0.97, 0.9) * (across * head + core), v_hot * 0.85);
	ALBEDO = c * v_fade * v_flick;
}
