// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Moving parts of a few scenery models, turned in the vertex shader so a
// whole item type costs one draw and no script work. Included by
// solid.gdshaderinc. src/render/scenery_view.gd sets the three instance
// uniforms on the item types that have "anim" in their model_params, and
// leaves every other node at kind 0 (one comparison, nothing else).
//
// anim_t is the park's own clock in seconds, so everything stands still when
// the park is paused. anim_hour is the park's hour of day, 0 to 24.
// Kinds: 1 windmill sails, 2 lighthouse beams, 3 balloon, 4 clock hands,
// 5 dancing fountain, 6 bunting. The parts are found by where they sit in
// the model (the numbers match src/models/scenery/landmarks.gd and fun.gd).

instance uniform float anim_kind = 0.0;
instance uniform float anim_t = 0.0;
instance uniform float anim_hour = 0.0;

vec3 anim_rot_z(vec3 p, vec3 pivot, float a) {
	vec3 q = p - pivot;
	float c = cos(a);
	float s = sin(a);
	return pivot + vec3(q.x * c - q.y * s, q.x * s + q.y * c, q.z);
}

vec3 anim_rot_y(vec3 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c);
}

// Distance from p to the segment a to b (2D).
float anim_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

// A number from 0 to 1 for a place, the same every run.
float anim_hash(vec2 p) {
	return fract(sin(dot(floor(p * 0.25), vec2(12.9898, 78.233))) * 43758.5453);
}

// One fountain pattern (FEATURES F11): 0 jets in turn, 1 all together,
// 2 rings going out.
float anim_jets(int pattern, vec3 v, float t) {
	if (pattern == 1) {
		return 0.55 + 0.45 * sin(t * 1.6);
	} else if (pattern == 2) {
		return 0.6 + 0.4 * sin(t * 3.0 - length(v.xz) * 4.0);
	}
	float ph = atan(v.z, v.x) * 4.0 + length(v.xz) * 3.0;
	return 0.62 + 0.38 * sin(t * 2.3 + ph);
}

// at: where the item stands (x, z), so neighbors differ.
void scenery_anim(inout vec3 v, inout vec3 n, float finish, float dark, vec2 at) {
	int kind = int(anim_kind + 0.5);
	if (kind == 0) {
		return;
	}
	float t = anim_t;
	if (kind == 1) {
		// Sails: the flat disc in front of the hub, about 4 m across.
		vec3 hub = vec3(0.0, 6.3, 2.0);
		vec2 d = v.xy - hub.xy;
		float r = length(d);
		if (v.z > 1.86 && v.z < 2.2 && r > 0.3 && r < 4.3) {
			float a = t * 0.32;
			v = anim_rot_z(v, hub, a);
			n = anim_rot_z(n, vec3(0.0), a);
		}
	} else if (kind == 2) {
		// Two beams along the x axis (glow finish, out past the lens). They
		// grow to full length with the dark, and sweep around the tower.
		vec2 h = v.xz;
		if (finish > 0.1 && finish < 0.3 && length(h) > 0.7 && v.y > 7.5) {
			float g = smoothstep(0.1, 0.6, dark);
			float d = max(abs(v.x) - 0.72, 0.0);
			float side = v.x < 0.0 ? -1.0 : 1.0;
			float cy = 7.2 + 0.78;
			v.x = side * (0.72 + d * 6.0 * g);
			// Widens with distance and is not narrowed again: the colors of the
			// mesh fade to dark, so the ray is widest and faintest at its far end.
			float w = g * (1.0 + d * 2.2);
			v.y = cy + (v.y - cy) * w;
			v.z = v.z * w;
			float a = t * 0.9;
			v = anim_rot_y(v, a);
			n = anim_rot_y(n, a);
		}
	} else if (kind == 3) {
		// Balloon: the whole thing rides up and down and leans, the ropes
		// stay pinned to the ground.
		float f = clamp(v.y / 8.0, 0.0, 1.0);
		v.y += sin(t * 0.9) * 0.14 * f;
		v.x += sin(t * 0.6) * 0.18 * f * f;
		v.z += cos(t * 0.5) * 0.12 * f * f;
	} else if (kind == 4) {
		// Clock hands on the four faces. The mesh shows ten past ten.
		float s = floor(atan(v.x, v.z) / 1.5707963 + 4.5);
		float yaw = (s - 4.0) * 1.5707963;
		vec3 q = anim_rot_y(v, -yaw);
		vec3 c = vec3(0.0, 9.65, 1.56);
		vec2 d = q.xy - c.xy;
		if (v.y > 9.0 && v.y < 10.3 && q.z > 1.645 && q.z < 1.75 && length(d) < 0.85) {
			float hour_now = 10.0 + 10.0 / 60.0;
			// Static hand directions (angle clockwise from up).
			float ah = mod(hour_now, 12.0) / 12.0 * 6.2831853;
			float am = fract(hour_now) * 6.2831853;
			vec2 dh = vec2(sin(ah), cos(ah));
			vec2 dm = vec2(sin(am), cos(am));
			float to_h = anim_seg(d, vec2(0.0), dh * 0.5);
			float to_m = anim_seg(d, vec2(0.0), dm * 0.78);
			float target = to_m < to_h ? fract(anim_hour) * 6.2831853 : mod(anim_hour, 12.0) / 12.0 * 6.2831853;
			float from = to_m < to_h ? am : ah;
			// Clockwise turn of target - from, drawn as a rotation about z.
			float turn = -(target - from);
			vec3 r = anim_rot_z(vec3(d, q.z), vec3(0.0, 0.0, q.z), turn);
			vec3 qr = vec3(c.xy + r.xy, q.z);
			v = anim_rot_y(qr, yaw);
			n = anim_rot_y(anim_rot_z(anim_rot_y(n, -yaw), vec3(0.0), turn), yaw);
		}
	} else if (kind == 5) {
		// Fountain: the jets (moving water above the basin) rise and fall.
		// Every 20 s it moves on to the next of three patterns, from a start
		// that depends on where it stands, blending over 1.5 s.
		// Moving water only (alpha 0): neon (0.06) stands still.
		if (finish < 0.03 && v.y > 0.4) {
			float step_n = floor(t / 20.0) + floor(anim_hash(at) * 3.0);
			int now = int(mod(step_n, 3.0));
			int before = int(mod(step_n + 2.0, 3.0));
			float k = smoothstep(0.0, 1.5, mod(t, 20.0));
			float s = mix(anim_jets(before, v, t), anim_jets(now, v, t), k);
			v.y = 0.34 + (v.y - 0.34) * s;
		}
	} else if (kind == 6) {
		// Bunting: the flags ripple along the line, the pennants wave.
		float w = 1.0 - smoothstep(1.6, 1.9, abs(v.x));
		if (v.y > 2.2 && v.y < 3.45) {
			v.y += sin(v.x * 4.0 + t * 5.0) * 0.045 * w;
			v.z += cos(v.x * 3.0 + t * 4.2) * 0.09 * w;
		}
		if (v.y > 3.49) {
			float tip = clamp(abs(abs(v.x) - 1.9) / 0.55, 0.0, 1.0);
			v.z += sin(t * 7.0 + abs(v.x) * 5.0) * 0.14 * tip;
		}
	}
}
