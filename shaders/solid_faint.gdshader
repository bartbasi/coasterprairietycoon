// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// A ride being moved, drawn where it stands: the model solid shader, see
// through and washed pale (ModelStyle.faint(), ParkView.set_ride_faint()).
shader_type spatial;

#define NO_GROUND
#define FAINT
#include "res://shaders/solid.gdshaderinc"
