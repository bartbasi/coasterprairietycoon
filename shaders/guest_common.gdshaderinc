// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Guests, staff and riders drawn from MultiMeshes. For walking figures the
// instance transform is not a transform: it packs the movement segment, so
// the shader places the figure between ticks and the processor touches an
// instance only when its segment changes. The MultiMesh node must sit at the
// world origin.
//   column 0: segment start A (world)
//   column 1: segment end B (world)
//   column 2: t0, t1 (ticks since the view's base tick), facing yaw
//   column 3: look bits, pose, size
// Poses: 0 walk or stand, 1 sit, 2 hidden.
//
// Include shaders/bright_light.gdshaderinc first (for motion).
//
// Look bits (crowd_view.gd look_bits()): 0-2 shirt, 3-4 pants, 5-6 skin,
// 7-8 hair color, 9-10 hair style (short, long, bun, cap), 11-12 outfit
// (trousers, shorts, dress), 13 kid, 14 balloon, 15 backpack, 16 holding
// food, 17-19 accent color, 20-21 staff job. Guests only (never staff):
// 20 VIP (top hat, grand coat, gold star), 21 sick (a little green),
// 22 a hat bought in the park, 23 an open umbrella (walking figures only).
// Staff only: 22 busy mowing or watering (the broom is put away).
//
// Mesh vertex colors are codes, not colors: red is the color slot (x15),
// green the body part (x15), blue the condition that shows the vertex (x31).
// A vertex whose condition is off collapses to a point, so one mesh holds
// every hair style, outfit and prop.

uniform float now = 0.0;
uniform float scale = 1.0;
uniform float staff_layer = 0.0;
uniform vec3 shirts[8];
uniform vec3 pants[4];
uniform vec3 skins[4];
uniform vec3 hairs[4];
uniform vec3 accents[8];
uniform vec3 staff_main[12];
uniform vec3 staff_second[12];
uniform vec3 staff_tool[12];
uniform vec3 staff_hat[12];
uniform vec3 staff_skin[12];
// shoe, white, eye, pink, wood, metal, belly, VIP coat
uniform vec3 fixed_cols[8];
// While someone rides (crowd_view.gd set_wave()): the rider's eye, and 1 to
// let walking figures near it look up, turn and wave.
uniform vec3 wave_at = vec3(0.0);
uniform float wave_on = 0.0;

const int PART_BODY = 0;
const int PART_LEG_L = 1;
const int PART_LEG_R = 2;
const int PART_ARM_L = 3;
const int PART_ARM_R = 4;
const int PART_HEAD = 5;
const int PART_BALLOON = 6;
// How far the head is drawn below where the meshes put it (g_pose()).
const float HEAD_DROP = 0.08;

int g_slot(vec4 col) { return int(col.r * 15.0 + 0.5); }
int g_part(vec4 col) { return int(col.g * 15.0 + 0.5); }
int g_cond(vec4 col) { return int(col.b * 31.0 + 0.5); }

bool g_visible(int cond, int l) {
	if (cond == 0) {
		return true;
	}
	int style = (l >> 9) & 3;
	int outfit = (l >> 11) & 3;
	int job = (l >> 20) & 3;
	if (cond == 2) { return style == 1; }
	if (cond == 3) { return style == 2; }
	// The cap goes under a bought hat or the VIP's top hat (guests only use
	// these two conditions, where bits 20 and 22 are the VIP and the hat).
	if (cond == 4) { return style == 3 && ((l >> 20) & 1) == 0 && ((l >> 22) & 1) == 0; }
	// The VIP's long coat covers a dress.
	if (cond == 6) { return outfit == 2 && ((l >> 20) & 1) == 0; }
	if (cond == 7) { return ((l >> 14) & 1) == 1; }
	if (cond == 8) { return ((l >> 15) & 1) == 1; }
	if (cond == 9) { return ((l >> 16) & 1) == 1; }
	if (cond >= 10 && cond <= 13) { return job == cond - 10; }
	if (cond == 14) { return job != 3; }
	if (cond == 15) { return ((l >> 23) & 1) == 1; }
	if (cond == 16) { return ((l >> 20) & 1) == 1; }
	if (cond == 17) { return ((l >> 22) & 1) == 1; }
	// The broom: handyman, not mowing or watering (bit 22 on staff).
	if (cond == 18) { return job == 0 && ((l >> 22) & 1) == 0; }
	// Costume parts (staff only): one condition per entertainer costume.
	if (cond >= 19 && cond <= 27) { return job == 3 && ((l >> 9) & 15) == cond - 19; }
	// The mouth, on every face but a costume's.
	if (cond == 28) { return !(staff_layer > 0.5 && job == 3); }
	return true;
}

vec3 g_color(vec4 col, int l) {
	int slot = g_slot(col);
	bool staff = staff_layer > 0.5;
	int job = (l >> 20) & 3;
	int outfit = (l >> 11) & 3;
	// Staff palette entry: the job, or for an entertainer its costume.
	int pj = (staff && job == 3) ? 3 + min((l >> 9) & 15, 8) : job;
	vec3 legs = staff ? staff_second[pj] : pants[(l >> 3) & 3];
	if (slot == 0) { return staff ? staff_main[pj] : shirts[l & 7]; }
	if (slot == 1) { return legs; }
	if (slot == 2) {
		if (staff && job == 3) { return staff_skin[pj]; }
		vec3 skin = skins[(l >> 5) & 3];
		// A sick guest looks a little green.
		return (!staff && ((l >> 21) & 1) == 1) ? mix(skin, vec3(0.32, 0.62, 0.18), 0.38) : skin;
	}
	if (slot == 3) { return hairs[(l >> 7) & 3]; }
	if (slot == 4) { return fixed_cols[0]; }
	if (slot == 5) { return fixed_cols[1]; }
	if (slot == 6) { return fixed_cols[2]; }
	if (slot == 7) { return accents[(l >> 17) & 7]; }
	if (slot == 8) { return (staff || outfit == 0 || outfit == 3) ? legs : skins[(l >> 5) & 3]; }
	if (slot == 9) { return staff_tool[pj]; }
	if (slot == 10) { return fixed_cols[3]; }
	if (slot == 11) { return fixed_cols[6]; }
	if (slot == 12) { return fixed_cols[4]; }
	if (slot == 14) { return staff_hat[pj]; }
	if (slot == 15) { return fixed_cols[7]; }
	return fixed_cols[5];
}

vec3 g_rot_x(vec3 p, vec3 pivot, float a) {
	vec3 q = p - pivot;
	float c = cos(a);
	float s = sin(a);
	return pivot + vec3(q.x, q.y * c - q.z * s, q.y * s + q.z * c);
}

vec3 g_rot_z(vec3 p, vec3 pivot, float a) {
	vec3 q = p - pivot;
	float c = cos(a);
	float s = sin(a);
	return pivot + vec3(q.x * c - q.y * s, q.x * s + q.y * c, q.z);
}

// Bends the mouth (condition 28) by mood, -1 a frown to 1 a smile: the
// middle drops for a smile and rises for a frown, the corners stay.
void g_mouth(inout vec3 v, vec4 col, float mood) {
	if (g_cond(col) == 28) {
		v.y -= mood * 0.02 * (1.0 - clamp(abs(v.x) / 0.055, 0.0, 1.0));
	}
}

// Poses a vertex in the figure's own space (feet at the origin, front +Z,
// about 1.7 m tall). walk is the stride phase, moving 0 or 1, sit 0 or 1,
// arms 0 (hands down or on the bar) to 1 (both arms up), t a free running
// clock for idle motion.
void g_pose(inout vec3 v, inout vec3 n, int part, int l, float walk, float moving, float sit, float arms, float t, float seed) {
	bool kid = ((l >> 13) & 1) == 1;
	bool balloon = ((l >> 14) & 1) == 1;
	// The head sits down on the shoulders, so no gap shows under the chin.
	// An entertainer's costume head is built to sit where it is.
	if (part == PART_HEAD && !(staff_layer > 0.5 && ((l >> 20) & 3) == 3)) {
		v.y -= HEAD_DROP;
	}
	if (kid && (part == PART_HEAD)) {
		v = vec3(0.0, 1.14 - HEAD_DROP, 0.0) + (v - vec3(0.0, 1.14 - HEAD_DROP, 0.0)) * 1.28;
	}
	float swing = sin(walk) * moving;
	// Legs: swing from the hip, or fold forward to sit.
	if (part == PART_LEG_L || part == PART_LEG_R) {
		float side = part == PART_LEG_L ? 1.0 : -1.0;
		vec3 hip = vec3(0.0, 0.62, 0.0);
		if (sit > 0.5) {
			if (v.y > 0.36) {
				v = g_rot_x(v, hip, -1.5);
				n = g_rot_x(n, vec3(0.0), -1.5);
			} else {
				v += vec3(0.0, 0.26, 0.26);
			}
		} else {
			float a = -swing * side * 0.6;
			v = g_rot_x(v, hip, a);
			n = g_rot_x(n, vec3(0.0), a);
		}
	}
	// Arms: swing opposite the legs, hold a bar, or go up.
	if (part == PART_ARM_L || part == PART_ARM_R) {
		float side = part == PART_ARM_L ? -1.0 : 1.0;
		vec3 shoulder = vec3(0.235 * side, 1.06, 0.0);
		float fwd = swing * side * 0.55;
		if (sit > 0.5) {
			fwd = 0.9 * (1.0 - arms);
		}
		if (part == PART_ARM_L && balloon && sit < 0.5) {
			fwd = 0.7;
		}
		if (part == PART_ARM_R && ((l >> 23) & 1) == 1 && sit < 0.5) {
			fwd = 0.6;
		}
		v = g_rot_x(v, shoulder, -fwd);
		n = g_rot_x(n, vec3(0.0), -fwd);
		float up = arms * (3.14159 - 0.45) * side;
		v = g_rot_z(v, shoulder, up);
		n = g_rot_z(n, vec3(0.0), up);
	}
	if (part == PART_BALLOON) {
		float sway = sin(t * 1.3 + seed * 3.0) * 0.1 * motion;
		float h = max(v.y - 0.9, 0.0);
		v.x += sway * h;
		v.z += cos(t * 1.1 + seed * 2.0) * 0.05 * h * motion;
		v.y += sin(t * 2.0 + seed) * 0.03 * h * motion;
	}
	if (sit < 0.5) {
		// A bouncy step and a little side to side waddle; a slow sway when
		// standing still.
		float hop = abs(sin(walk)) * 0.075 * moving;
		v.y += hop;
		v.x += sin(walk) * 0.04 * v.y * moving;
		float idle = (1.0 - moving) * sin(t * 1.7 + seed * 5.0) * 0.025 * motion;
		v.x += idle * v.y;
	}
	if (kid) {
		v *= 0.66;
	}
}

// World position of a walking figure's vertex, and its normal turned the
// same way. Hidden vertices collapse to the figure's feet.
vec3 guest_world(vec3 v, vec3 n, vec4 col, mat4 m, float t, out vec3 wn) {
	vec3 a = m[0].xyz;
	vec3 b = m[1].xyz;
	float t0 = m[2].x;
	float t1 = m[2].y;
	float yaw = m[2].z;
	int l = int(m[3].x + 0.5);
	float pose = m[3].y;
	float size = m[3].z;
	float seed = fract(m[3].x * 0.137 + m[2].x * 0.01);
	float span = max(t1 - t0, 0.0001);
	float k = clamp((now - t0) / span, 0.0, 1.0);
	vec3 p = mix(a, b, k);
	float s = scale * size;
	int part = g_part(col);
	if (pose > 1.5 || !g_visible(g_cond(col), l)) {
		// Hidden: a point at the feet, with none of the posing below. Most
		// of a figure's vertices are props it does not have, and a whole
		// figure hides while its guest is on a ride or in a shop.
		wn = n;
		return p;
	}
	float moving = (t1 > t0 && now < t1 && distance(a, b) > 0.01) ? 1.0 : 0.0;
	float walk = distance(a, b) * k * 4.2 + seed * 6.28;
	float sit = (pose > 0.5 && pose < 1.5) ? 1.0 : 0.0;
	vec3 lv = v;
	vec3 ln = n;
	// The mood rides in the pose number's fraction (crowd_view.gd MOOD_SPAN).
	g_mouth(lv, col, clamp((pose - floor(pose + 0.5)) / 0.4, 0.0, 1.0) * 2.0 - 1.0);
	if (part == PART_BALLOON && g_cond(col) == 16) {
		// The VIP's star grows as the camera pulls back, so a VIP stands
		// out in a crowd at any zoom.
		vec3 c = vec3(0.0, 2.45, 0.0);
		lv = c + (lv - c) * (1.0 + max(scale - 1.0, 0.0) * 4.0);
	}
	g_pose(lv, ln, part, l, walk, moving * (1.0 - sit), sit, 0.0, t, seed);
	if (sit > 0.5) {
		lv.y -= 0.17;
	}
	// Near the rider's train: look up at it, turn to it and wave.
	if (wave_on > 0.0 && sit < 0.5) {
		vec3 d = wave_at - p;
		float wave = wave_on * (1.0 - smoothstep(8.0, 18.0, length(d.xz))) * (1.0 - smoothstep(25.0, 40.0, abs(d.y)));
		if (wave > 0.0) {
			float k_size = ((l >> 13) & 1) == 1 ? 0.66 : 1.0;
			if (part == PART_ARM_R) {
				float up = (2.5 + sin(t * 9.0 + seed * 6.0) * 0.35 * motion) * wave;
				lv = g_rot_z(lv, vec3(0.235, 1.06, 0.0) * k_size, up);
				ln = g_rot_z(ln, vec3(0.0), up);
			}
			if (part == PART_HEAD) {
				lv = g_rot_x(lv, vec3(0.0, 1.16 - HEAD_DROP, 0.0) * k_size, -0.45 * wave);
				ln = g_rot_x(ln, vec3(0.0), -0.45 * wave);
			}
			float to_eye = atan(d.x, d.z);
			yaw += wave * (mod(to_eye - yaw + 3.14159, 6.28318) - 3.14159);
		}
	}
	lv *= s;
	float c = cos(yaw);
	float sn = sin(yaw);
	vec3 r = vec3(c * lv.x + sn * lv.z, lv.y, -sn * lv.x + c * lv.z);
	wn = vec3(c * ln.x + sn * ln.z, ln.y, -sn * ln.x + c * ln.z);
	return p + r;
}
