// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The shared vertex color material for every model: the solid shader
// without the ground's detail (grass, paint, shore, stone, snow, lava),
// which only the ground material uses. The body is in solid.gdshaderinc.
shader_type spatial;

#define NO_GROUND
#include "res://shaders/solid.gdshaderinc"
