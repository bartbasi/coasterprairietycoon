// Coaster. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Player colors (src/models/kit/mesh_kit.gd, paint_from()). A painted vertex
// keeps its finish in the alpha, less 0.02 per paint slot (1 to 4). A thing
// the player painted carries a paint code: 0 for none, else 1 plus the sum
// of (color index + 1) * 25^slot (ModelStyle.paint_code()).

// Set on every shared material by ModelStyle from PaintPalette, so the
// palette is written in one place.
uniform vec3 paint_colors[24];

// Recolors one vertex for a paint code: the chosen color, as light or dark
// against it as the vertex is against the slot's own color (lum, per slot).
// Leaves the vertex alone when the code or its slot is the own color.
void paint_vertex(inout vec4 col, float code, vec4 lum) {
	if (code < 0.5) {
		return;
	}
	float fin = ceil(col.a * 5.0 - 0.05) * 0.2;
	int slot = int(floor((fin - col.a) * 50.0 + 0.5)) - 1;
	if (slot < 0 || slot > 3) {
		return;
	}
	int c = int(code + 0.5) - 1;
	int p = slot == 0 ? 1 : (slot == 1 ? 25 : (slot == 2 ? 625 : 15625));
	int idx = (c / p) % 25;
	if (idx == 0) {
		return;
	}
	float k = clamp(dot(col.rgb, vec3(0.2126, 0.7152, 0.0722)) / max(lum[slot], 0.02), 0.0, 2.0);
	col = vec4(paint_colors[idx - 1] * k, fin);
}
