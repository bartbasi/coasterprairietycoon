// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The solid shader for a park with underground building that may also cut
// holes: the ground at tunnel mouths, and the underground view's cut and
// fade. Only the ground uses it all the time; other models switch to it
// while the underground view is on (src/models/kit/model_style.gd).
shader_type spatial;

#define UNDERGROUND
#define UG_CUT
#include "res://shaders/solid.gdshaderinc"
