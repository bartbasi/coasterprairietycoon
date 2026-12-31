// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Marks of the views overlays (src/render/overlay_view.gd): letters, badges,
// faces and icons that face the screen at a fixed size, over everything.
// Packing, one MultiMesh instance per mark:
//   MODEL_MATRIX[0], [1] = where it stands, from a to b (world meters)
//   MODEL_MATRIX[2] = (tick at a, tick at b, size), the ticks the same for a
//                     mark that stays put; size scales it (0 is 1)
//   MODEL_MATRIX[3] = (offset x, offset y, kind); offsets in atlas pixels,
//                     y up, from the point to the mark's lower left corner
//   COLOR = the fill, INSTANCE_CUSTOM = (u, v, width, height) in atlas
//   pixels: for a letter, its place in the atlas; for an icon, only the size.
// Kinds: 0 letter, 1 pill, 2 round badge, 3 to 5 faces (smile, flat,
// frown), 6 drop, 7 coin, 8 lamp.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform sampler2D atlas : filter_linear, repeat_disable;
uniform vec2 atlas_size = vec2(512.0, 512.0);
// Screen pixels per atlas pixel.
uniform float scale = 0.5;
// Ticks since the view's base tick, with the fraction.
uniform float now = 0.0;
uniform vec4 ink : source_color = vec4(0.09, 0.09, 0.13, 1.0);

varying vec2 v_uv;
varying vec2 v_px;
varying flat vec4 v_rect;
varying flat float v_kind;

void vertex() {
	mat4 m = MODEL_MATRIX;
	float t0 = m[2].x;
	float t1 = m[2].y;
	float k = t1 > t0 ? clamp((now - t0) / (t1 - t0), 0.0, 1.0) : 1.0;
	vec3 p = mix(m[0].xyz, m[1].xyz, k);
	vec4 eye = VIEW_MATRIX * vec4(p, 1.0);
	// View units per screen pixel (the park camera is orthographic).
	float upp = 2.0 / (PROJECTION_MATRIX[0][0] * VIEWPORT_SIZE.x);
	vec4 rect = INSTANCE_CUSTOM;
	vec2 corner = vec2(UV.x, 1.0 - UV.y);
	float size = m[2].z > 0.0 ? m[2].z : 1.0;
	vec2 px = (m[3].xy + corner * rect.zw) * scale * size;
	eye.xy += px * upp;
	VERTEX = eye.xyz;
	v_uv = UV;
	v_px = rect.zw * scale * size;
	v_rect = rect;
	v_kind = m[3].z;
}

// Signed distance to a rounded box with half size b and corner radius r.
float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Fill, then a dark ring of about 1.6 screen pixels, from a distance in
// screen pixels (negative inside).
vec4 badge(float d, vec3 fill) {
	float ring = 1.6;
	float a = clamp(0.5 - d, 0.0, 1.0);
	float inner = clamp(0.5 - (d + ring), 0.0, 1.0);
	return vec4(mix(ink.rgb, fill, inner), a);
}

void fragment() {
	int kind = int(v_kind + 0.5);
	vec4 col = COLOR;
	vec4 outc = vec4(0.0);
	// Position in screen pixels from the middle of the mark, y up.
	vec2 p = (vec2(v_uv.x, 1.0 - v_uv.y) - 0.5) * v_px;
	float rad = min(v_px.x, v_px.y) * 0.5;
	if (kind == 0) {
		vec2 uv = (v_rect.xy + v_uv * v_rect.zw) / atlas_size;
		float a = texture(atlas, uv).a;
		outc = vec4(col.rgb, a);
	} else if (kind == 1) {
		outc = badge(box(p, v_px * 0.5 - 0.5, rad - 0.5), col.rgb);
	} else if (kind == 2) {
		outc = badge(length(p) - rad + 0.5, col.rgb);
	} else if (kind >= 3 && kind <= 5) {
		outc = badge(length(p) - rad + 0.5, col.rgb);
		vec2 q = p / rad;
		// Eyes.
		float e = min(length(q - vec2(-0.33, 0.22)), length(q - vec2(0.33, 0.22))) - 0.13;
		// Mouth: a smile curves up, a frown down, flat is a line.
		float bend = kind == 3 ? 0.28 : (kind == 5 ? -0.28 : 0.0);
		float mx = clamp(q.x, -0.42, 0.42);
		float my = -0.3 + bend * (mx * mx / 0.18 - 1.0) * 0.5 - (kind == 5 ? 0.12 : 0.0);
		float mouth = length(q - vec2(mx, my)) - 0.09;
		float f = min(e, mouth) * rad;
		outc.rgb = mix(outc.rgb, ink.rgb, clamp(0.5 - f, 0.0, 1.0));
	} else if (kind == 6) {
		// A drop: a circle with a point on top.
		vec2 q = p / rad;
		float circle = length(q - vec2(0.0, -0.25)) - 0.62;
		float tip = max(abs(q.x) * 1.35 + (q.y - 0.95) * 0.7, -q.y - 0.2);
		float d = min(circle, max(tip, -1.0)) * rad;
		outc = badge(d, col.rgb);
	} else if (kind == 7) {
		outc = badge(length(p) - rad + 0.5, col.rgb);
		float inner = abs(length(p) - rad * 0.62) - 0.8;
		float bar = box(p, vec2(rad * 0.1, rad * 0.38), 0.5);
		outc.rgb = mix(outc.rgb, ink.rgb, clamp(0.5 - min(inner, bar), 0.0, 1.0) * 0.85);
	} else if (kind == 8) {
		// A lamp: a bright bulb on a short dark stem.
		vec2 q = p / rad;
		float bulb = length(q - vec2(0.0, 0.18)) - 0.7;
		float stem = box(q - vec2(0.0, -0.72), vec2(0.28, 0.22), 0.05);
		outc = badge(min(bulb, stem) * rad, col.rgb);
		float spot = length(q - vec2(-0.22, 0.42)) - 0.16;
		outc.rgb = mix(outc.rgb, vec3(1.0), clamp(0.5 - spot * rad, 0.0, 1.0) * 0.8);
	}
	if (outc.a < 0.01) {
		discard;
	}
	ALBEDO = outc.rgb;
	ALPHA = outc.a * col.a;
}
