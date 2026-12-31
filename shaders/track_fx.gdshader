// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Track effects set off by a passing train (FEATURES F20,
// src/render/track_extras.gd). Every bit is one MultiMesh instance, written
// once when its effect goes off, and moved here from its age alone, so the
// processor does nothing while it flies. The instance's transform is the
// track frame where the bit starts (x the side, y up, -z ahead); its color
// is the bit's color. INSTANCE_CUSTOM: r the time it went off, g the kind
// (1 water jets, 2 fog, 3 confetti, 5 sound), b a hash for the bit and a its
// place in the burst (0 to 1). UV is the corner, -1 to 1.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;

// Game seconds since the view's start of time (TrackExtras._epoch).
uniform float now = 0.0;
uniform float night = 0.0;
// 1 normal, smaller with Reduce motion.
uniform float motion = 1.0;

varying vec3 v_col;
varying vec2 v_uv;
varying float v_alpha;
varying float v_kind;

float hash(float x) {
	return fract(sin(x * 91.3458) * 47453.5453);
}

void vertex() {
	float age = now - INSTANCE_CUSTOM.r;
	float kind = INSTANCE_CUSTOM.g;
	float h = INSTANCE_CUSTOM.b;
	float k = INSTANCE_CUSTOM.a;
	vec3 p = vec3(0.0);
	vec3 vel = vec3(0.0, 1.0, 0.0);
	float len = 0.1;
	float wide = 0.1;
	float alpha = 0.0;
	float spin = 0.0;
	if (kind < 1.5) {
		// Water jets: a stream from the nozzle on one side arcs over the
		// riders to the other side, for 1.4 s.
		float side = hash(h * 3.1) < 0.5 ? -1.0 : 1.0;
		float a = age - k * 1.4;
		float fly = 0.8;
		if (a > 0.0 && a < fly) {
			float u = a / fly;
			float lean = (hash(h * 5.7) - 0.5) * 0.5;
			p = vec3(side * mix(1.45, -1.6, u), 0.25 + 10.4 * u * (1.0 - u) * (0.9 + 0.2 * hash(h)), lean * u);
			vel = vec3(-side * 3.05, 10.4 * (1.0 - 2.0 * u), lean) ;
			len = 0.45;
			wide = 0.16;
			alpha = 0.92 * (1.0 - smoothstep(0.8, 1.0, u));
		}
	} else if (kind < 2.5) {
		// Fog: puffs that roll out to the sides, swell, sink and fade in 4 s.
		float a = age - k * 0.8;
		float life = 3.2;
		if (a > 0.0 && a < life) {
			float u = a / life;
			float side = hash(h * 2.3) - 0.5;
			p = vec3(side * (1.0 + 3.5 * sqrt(u)), 0.2 + 0.9 * u - 0.6 * u * u, (hash(h * 7.9) - 0.5) * 2.0 * (0.4 + u));
			float r = mix(1.0, 3.4, sqrt(u)) * (0.8 + 0.4 * hash(h * 1.7));
			len = r;
			wide = r;
			alpha = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.55, 1.0, u)) * 0.55 * (1.0 + 0.4 * night);
		}
	} else if (kind < 3.5) {
		// Confetti: a burst up from the track that slows, drifts down,
		// flutters and fades in 3 s.
		float life = 3.0;
		if (age > 0.0 && age < life) {
			float ang = TAU * hash(h * 4.3);
			float up = 6.0 + 4.0 * hash(h * 8.1);
			float reach = 1.5 + 2.5 * hash(h * 6.6);
			float drag = 1.6;
			float e = (1.0 - exp(-drag * age)) / drag;
			p = vec3(cos(ang) * reach * e, up * e - 1.4 * age, sin(ang) * reach * e);
			p.x += sin(age * 3.0 + h * 20.0) * 0.35 * smoothstep(0.4, 1.2, age);
			spin = age * (5.0 + 6.0 * hash(h * 9.2)) + h * 30.0;
			// Half sizes: a paper 0.14 by 0.11 m, never under a few pixels.
			len = 0.07;
			wide = 0.055 * (0.25 + 0.75 * abs(cos(spin * 0.7)));
			vel = vec3(cos(spin), sin(spin), 0.0);
			alpha = 1.0 - smoothstep(life - 0.8, life, age);
		}
	} else {
		// Sound: rings that grow out of the speaker and fade, and notes
		// that float up.
		float a = age - k * 0.45;
		float life = 1.1;
		if (a > 0.0 && a < life) {
			float u = a / life;
			p = vec3(0.0, 0.5 + u * (hash(h) < 0.5 ? 0.3 : 1.6), 0.0);
			len = mix(0.25, 1.3, u);
			wide = len;
			alpha = (1.0 - u) * 0.8;
		}
	}
	vec3 c = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	// Never thinner than a few pixels, so the bits still read from the
	// park view far above.
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float m_px = 2.0 / PROJECTION_MATRIX[1][1] * (ortho ? 1.0 : max(-c.z, 0.05)) / max(VIEWPORT_SIZE.y, 1.0);
	if (kind < 1.5) {
		wide = max(wide, m_px * 2.2);
		len = max(len, m_px * 5.0);
	} else if (kind > 2.5 && kind < 3.5) {
		wide = max(wide, m_px * 2.5 * (0.25 + 0.75 * abs(cos(spin * 0.7))));
		len = max(len, m_px * 3.0);
	}
	vec3 dir = (MODELVIEW_MATRIX * vec4(vel, 0.0)).xyz;
	if (kind > 2.5 && kind < 3.5) {
		dir = vel;
	}
	dir.z = 0.0;
	dir = length(dir) > 1e-5 ? normalize(dir) : vec3(0.0, 1.0, 0.0);
	vec3 across = vec3(-dir.y, dir.x, 0.0);
	if (!ortho && kind > 1.5 && kind < 2.5) {
		// Fog puffs are meters wide where the riders pass: in the ride
		// camera's perspective picture a puff close to the eye fades out,
		// so it never fills the whole view.
		alpha *= smoothstep(3.0, 8.0, length(c));
	}
	if (alpha <= 0.0) {
		// Not flying now: folded away behind the eye.
		c = vec3(0.0, 0.0, 10.0);
	}
	VERTEX = c + dir * UV.y * len + across * UV.x * wide;
	v_col = COLOR.rgb;
	v_uv = UV;
	v_alpha = alpha;
	v_kind = kind;
}

void fragment() {
	float r = length(v_uv);
	float light = mix(1.0, 0.32, night);
	vec3 col = v_col * light;
	float a = v_alpha;
	if (v_kind < 1.5) {
		// A drop: a bright core with a soft edge; it catches the park's
		// lights a little at night.
		a *= smoothstep(1.0, 0.45, r);
		col = mix(col, vec3(1.0) * light, smoothstep(0.5, 0.0, r) * 0.6) + vec3(0.04, 0.06, 0.1) * night;
	} else if (v_kind < 2.5) {
		a *= pow(smoothstep(1.0, 0.0, r), 1.6);
		col = mix(col, vec3(0.62, 0.68, 0.9), night * 0.5);
	} else if (v_kind < 3.5) {
		// Paper: square, its two faces a little different.
		col *= 0.85 + 0.15 * step(0.0, v_uv.x * v_uv.y);
	} else {
		a *= smoothstep(0.14, 0.0, abs(r - 0.78));
		col = v_col * mix(1.0, 1.6, night);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
