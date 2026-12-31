# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Track and train looks of pack k, the eight medium tracked rides M33 to M40
## (docs/design/RIDES_80.md part 2). registry.gd, track_looks.gd,
## train_cars.gd and track_far.gd read the tables and call the four
## functions for any look listed here. Interface (fixed):
##   TRACKS: look id -> {"colors": [rail, support, train], "train": train look id,
##     "underside": -0.5, "bed": true, "low": false, "hang": false}
##   TRAINS: look id -> {"track": track look id, "hang": false, "half_width": 0.8,
##     "rear": false, "all_front": false, "water": false, "hands": true}

const Tracks = preload("res://src/models/trains/pack_k_tracks.gd")
const CarLooks = preload("res://src/models/trains/pack_k_cars.gd")

const TRACKS: Dictionary[String, Dictionary] = {
	"toboggan_trough": {"colors": ["steel", "timber_dark", "red"], "train": "toboggan", "underside": -0.2, "bed": true, "low": true, "hang": false},
	"treetop_rail": {"colors": ["yellow", "timber_dark", "orange"], "train": "treetop_cycle", "underside": -0.2, "bed": false, "low": false, "hang": true},
	"steeple_rails": {"colors": ["white", "timber_dark", "coral"], "train": "steeple_horses", "underside": -0.3, "bed": true, "low": false, "hang": false},
	"soapbox_road": {"colors": ["timber", "timber_dark", "red"], "train": "soapbox", "underside": -0.3, "bed": false, "low": true, "hang": false},
	"dragon_spine": {"colors": ["leaf", "gold", "red"], "train": "dragon", "underside": -0.7, "bed": true, "low": false, "hang": false},
	"sidecar_track": {"colors": ["tarmac", "red", "sun"], "train": "sidecar", "underside": -0.65, "bed": true, "low": false, "hang": false},
	"longboat_rail": {"colors": ["timber", "timber_dark", "teal"], "train": "longboat", "underside": -0.2, "bed": false, "low": false, "hang": true},
	"bamboo_channel": {"colors": ["gold", "timber_dark", "lime"], "train": "bamboo_raft", "underside": -0.55, "bed": true, "low": false, "hang": false},
}
const TRAINS: Dictionary[String, Dictionary] = {
	"toboggan": {"track": "toboggan_trough", "hang": false, "half_width": 1.15, "rear": false, "all_front": true, "water": false, "hands": true},
	"treetop_cycle": {"track": "treetop_rail", "hang": true, "half_width": 1.45, "rear": false, "all_front": true, "water": false, "hands": false},
	"steeple_horses": {"track": "steeple_rails", "hang": false, "half_width": 1.75, "rear": false, "all_front": false, "water": false, "hands": true},
	"soapbox": {"track": "soapbox_road", "hang": false, "half_width": 1.2, "rear": false, "all_front": true, "water": false, "hands": true},
	"dragon": {"track": "dragon_spine", "hang": false, "half_width": 0.85, "rear": true, "all_front": false, "water": false, "hands": true},
	"sidecar": {"track": "sidecar_track", "hang": false, "half_width": 1.35, "rear": false, "all_front": true, "water": false, "hands": true},
	"longboat": {"track": "longboat_rail", "hang": true, "half_width": 0.8, "rear": false, "all_front": true, "water": false, "hands": true},
	"bamboo_raft": {"track": "bamboo_channel", "hang": false, "half_width": 1.0, "rear": false, "all_front": true, "water": true, "hands": true},
}


## Draws the rails (and anything between the supports) of one segment.
static func build_track(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	Tracks.build(kind, kit, small, seg, frames, look)


## Draws the supports of a look. False: use the columns every type gets.
static func build_supports(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> bool:
	return Tracks.supports(kind, kit, small, seg, look, world)


## Draws one car (seats, bars and all). seats are the places from seat_list().
static func build_car(train: String, kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	CarLooks.build(train, kit, c, part, seats)


## Seats of a car, front row first, left before right, facing -Z.
static func seat_list(train: String, per_car: int) -> Array[Transform3D]:
	return CarLooks.seat_list(train, per_car)


## The bold track at middle and far zoom. False means the shared one.
static func build_far(kind: String, kit: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary, world: World, level: int) -> bool:
	return Tracks.build_far(kind, kit, seg, frames, look, world, level)
