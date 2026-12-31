// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// Thick grass close round the ride camera (src/render/ride_fx.gd): the
// shared foliage look, with every tuft shrinking into the ground toward the
// edge of the patch, so the patch can move with the rider and nothing pops.
shader_type spatial;

#define NEAR_FADE
#define NO_GROUND
#include "res://shaders/solid.gdshaderinc"
