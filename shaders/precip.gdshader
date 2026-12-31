// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Falling rain streaks or snowflakes, all moved here on the graphics card.
// The mesh holds one quad per drop. Each quad's four vertices share a seed
// point in a unit box (VERTEX), a random number (COLOR.r) and a corner (UV).
// Drops live in a box that follows the camera focus but wraps in world space,
// so they never slide when the camera pans. The box and the drop size scale
// with the zoom, so rain looks the same on screen at every zoom.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Middle of the box in world meters (the camera focus).
uniform vec3 center = vec3(0.0);
// Box width and height in meters.
uniform float box = 80.0;
uniform float tall = 30.0;
// Share of the drops shown, 0 to 1.
uniform float amount = 0.0;
// 0 rain, 1 snow.
uniform float snow = 0.0;
// Fall speed in meters per second at zoom scale 1 (box 80).
uniform float speed = 30.0;
// Drop length and width in meters.
uniform float drop_len = 1.4;
uniform float drop_w = 0.05;
// Sideways drift with the wind, meters per meter fallen.
uniform vec2 slant = vec2(0.12, 0.06);
uniform vec4 tint : source_color = vec4(0.85, 0.92, 1.0, 0.45);
// The weather clock in seconds; it stops while the game is paused.
uniform float w_time = 0.0;

varying vec2 v_uv;
varying float v_alpha;

void vertex() {
	vec3 s = VERTEX;
	float r = COLOR.r;
	float show = step(r, amount);
	float scale = box / 80.0;
	float v = speed * scale * (0.85 + 0.3 * r) * (snow > 0.5 ? 0.12 : 1.0);
	float phase = fract(s.y - w_time * v / tall);
	vec3 p;
	p.x = center.x + (fract(s.x - center.x / box) - 0.5) * box;
	p.z = center.z + (fract(s.z - center.z / box) - 0.5) * box;
	p.y = center.y - tall * 0.2 + phase * tall;
	// Drift with the wind as it falls; snow also flutters.
	// Rain leans across the screen (along the camera's right), so the slant
	// shows from every one of the four views. Each streak leans a little
	// differently, so the rain looks uneven. Snow drifts with the wind.
	vec2 side = normalize(INV_VIEW_MATRIX[0].xz + vec2(0.0001, 0.0));
	vec2 lean = snow > 0.5 ? slant : side * length(slant) * (0.75 + 0.5 * fract(r * 13.7));
	p.xz += lean * phase * tall;
	if (snow > 0.5) {
		float f = w_time * (0.8 + r) + r * 40.0;
		p.x += sin(f) * 0.5 * scale;
		p.z += cos(f * 0.7) * 0.4 * scale;
	}
	vec3 cam_right = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_up = INV_VIEW_MATRIX[1].xyz;
	vec3 cam_back = INV_VIEW_MATRIX[2].xyz;
	vec3 down = normalize(vec3(lean.x, -1.0, lean.y));
	vec3 across;
	vec3 along;
	if (snow > 0.5) {
		float size = drop_w * (0.7 + 0.6 * r);
		across = cam_right * size;
		along = cam_up * size * 2.0;
	} else {
		across = normalize(cross(down, cam_back)) * drop_w;
		along = -down * drop_len * (0.5 + r);
	}
	p += across * UV.x + along * (UV.y - 0.5);
	// Fade in at the top of the box and out at the bottom.
	v_alpha = show * smoothstep(0.0, 0.08, phase) * (1.0 - smoothstep(0.85, 1.0, phase));
	v_uv = UV;
	VERTEX = p;
	if (show < 0.5) {
		VERTEX = vec3(0.0, -10000.0, 0.0);
	}
}

void fragment() {
	float a;
	if (snow > 0.5) {
		vec2 q = vec2(v_uv.x, v_uv.y * 2.0 - 1.0);
		a = 1.0 - smoothstep(0.35, 1.0, length(q));
	} else {
		// A thin streak, brightest at the bottom end.
		a = (1.0 - abs(v_uv.x)) * (0.25 + 0.75 * (1.0 - v_uv.y));
	}
	ALBEDO = tint.rgb;
	ALPHA = clamp(a * tint.a * v_alpha, 0.0, 1.0);
}
