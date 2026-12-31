// Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
// Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
// The station of the ride the ride camera sits on: the model solid shader,
// thinned to a fine screen of dots and gone close to the eye, so a platform
// edge, gate or roof post right by the rider never fills the picture
// (ModelStyle.near_fade(), TrackView.set_eye_car()).
shader_type spatial;

#define NO_GROUND
#define STATION_FADE
#include "res://shaders/solid.gdshaderinc"
