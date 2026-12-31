// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// One tile of a views overlay (src/render/overlay_view.gd): a tint that lies
// on the ground or the path deck, with a pattern as its second signal.
// Packing, one MultiMesh instance per tile:
//   MODEL_MATRIX[0] = (tile x, unused, tile y) in tiles
//   MODEL_MATRIX[1] = heights of the north west, north east, south west corners
//   MODEL_MATRIX[2] = (south east height, pattern, pattern value)
//   MODEL_MATRIX[3] = (outline, lift, unused)
//   COLOR = the tint, INSTANCE_CUSTOM = the color of the lines and dots.
// Patterns: 0 plain, 1 hatching at the value in degrees, 2 cross hatching,
// 3 dots (value 0 to 12 is how many). Outline: 0 none, 1 solid, 2 dashed.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;

const float TILE = 4.0;

varying vec2 v_world;
varying vec2 v_uv;
varying vec4 v_line;
varying flat vec4 v_kind;

void vertex() {
	mat4 m = MODEL_MATRIX;
	vec2 corner = UV;
	float h_top = mix(m[1].x, m[1].y, corner.x);
	float h_bottom = mix(m[1].z, m[2].x, corner.x);
	float h = mix(h_top, h_bottom, corner.y);
	vec3 wp = vec3((m[0].x + corner.x) * TILE, h + m[3].y, (m[0].z + corner.y) * TILE);
	v_world = wp.xz;
	v_uv = corner;
	v_line = INSTANCE_CUSTOM;
	v_kind = vec4(m[2].y, m[2].z, m[3].x, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

float stripes(vec2 p, float degrees, float spacing, float width) {
	float a = radians(degrees);
	float d = dot(p, vec2(cos(a), sin(a)));
	float f = abs(fract(d / spacing) - 0.5) * 2.0;
	float aa = fwidth(d / spacing) * 2.0;
	return 1.0 - smoothstep(width - aa, width + aa, 1.0 - f);
}

void fragment() {
	vec4 col = COLOR;
	float line = 0.0;
	int pattern = int(v_kind.x + 0.5);
	float value = v_kind.y;
	if (pattern == 1) {
		line = stripes(v_world, value, 0.9, 0.3);
	} else if (pattern == 2) {
		line = max(stripes(v_world, 45.0, 1.1, 0.22), stripes(v_world, 135.0, 1.1, 0.22));
	} else if (pattern == 3) {
		// Dots on a 4 by 4 grid in the tile; the value says how many show.
		vec2 cell = floor(v_uv * 4.0);
		vec2 inside = fract(v_uv * 4.0) - 0.5;
		float order = mod(cell.x * 3.0 + cell.y * 7.0 + cell.x * cell.y, 16.0);
		float on = order < value * 16.0 / 12.0 ? 1.0 : 0.0;
		float r = length(inside);
		float aa = fwidth(r);
		line = on * (1.0 - smoothstep(0.22 - aa, 0.22 + aa, r));
	}
	int outline = int(v_kind.z + 0.5);
	if (outline > 0) {
		vec2 e2 = min(v_uv, 1.0 - v_uv);
		float e = min(e2.x, e2.y);
		float aa = fwidth(e);
		float edge = 1.0 - smoothstep(0.05 - aa, 0.05 + aa, e);
		if (outline == 2) {
			// Dashes run along whichever edge is nearer.
			float along = e2.x < e2.y ? v_uv.y : v_uv.x;
			edge *= step(0.5, fract(along * 4.0 + 0.25));
		}
		line = max(line, edge);
	}
	vec4 lc = v_line;
	ALBEDO = mix(col.rgb, lc.rgb, line);
	ALPHA = mix(col.a, lc.a, line);
}
