# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Track and train looks of one pack of tracked rides. registry.gd, track_looks.gd,
## train_cars.gd and track_far.gd read the tables and call the four functions for
## any look listed here. Interface (fixed):
##   TRACKS: look id -> {"colors": [rail, support, train], "train": train look id,
##     "underside": -0.5, "bed": true, "low": false, "hang": false}
##   TRAINS: look id -> {"track": track look id, "hang": false, "half_width": 0.8,
##     "rear": false, "all_front": false, "water": false, "hands": true}
##
## Pack l is the very thrilling coasters of RIDES_80 part 2 (T29 to T40). The
## drawing is in pack_l_tracks.gd (rails and supports) and pack_l_cars.gd
## (cars and seats).

const Tracks = preload("res://src/models/trains/pack_l_tracks.gd")
const CarLooks = preload("res://src/models/trains/pack_l_cars.gd")
## Pack m (twin spike, trapdoor, somersault and moonwalk coasters): the drawing is in
## its own files, the look tables are here.
const MTracks = preload("res://src/models/trains/pack_m_tracks.gd")
const MCars = preload("res://src/models/trains/pack_m_cars.gd")

const TRACKS: Dictionary[String, Dictionary] = {
	# A tall box spine under two light rails, on square columns.
	"floorless_spine": {"colors": ["violet", "mint", "coral"], "train": "floorless_car", "underside": -1.06, "bed": true, "low": false, "hang": false},
	# One narrow I beam, on slim posts.
	"blade_rail": {"colors": ["sun", "slate", "red"], "train": "blade_car", "underside": -0.58, "bed": true, "low": false, "hang": false},
	# Two rails over a triangle of tubes, on forked columns; striped kerbs low down.
	"superbike_track": {"colors": ["lime", "royal", "orange"], "train": "superbike", "underside": -0.92, "bed": true, "low": false, "hang": false},
	# Two side rails with hoops over the cars, a pipe the train runs through.
	"pipeline_rings": {"colors": ["sky", "orange", "violet"], "train": "pipeline_car", "underside": -0.6, "bed": true, "low": false, "hang": false},
	# A charged fin down the middle of every stretch, on lattice pylons.
	"storm_rail": {"colors": ["royal", "steel", "sun"], "train": "storm_car", "underside": -0.9, "bed": true, "low": false, "hang": false},
	# A box girder of four tubes, on tall A frames and towers.
	"skyline_girder": {"colors": ["orange", "white", "royal"], "train": "skyline_car", "underside": -0.9, "bed": true, "low": false, "hang": false},
	# A colored steel ribbon on timber ties, on timber bents with steel rods.
	"iron_timber": {"colors": ["red", "timber_dark", "sun"], "train": "giant_car", "underside": -0.48, "bed": true, "low": false, "hang": false},
	# One big round spine under rails on gull wing brackets, on tall masts.
	"cloud_spine": {"colors": ["gold", "white", "sky"], "train": "cloud_car", "underside": -1.01, "bed": true, "low": false, "hang": false},
	# Pack m. Two square rails over a lit spine, on a lattice spike and a screw spike.
	"twin_spike_rail": {"colors": ["navy", "warm_white", "orange"], "train": "twin_spike_car", "underside": -0.5, "bed": true, "low": false, "hang": false},
	# Wide steel girder with hazard blocks, on heavy legs; a tipping deck with hinges and counterweights.
	"trapdoor_rail": {"colors": ["rust", "steel_dark", "yellow"], "train": "trapdoor_car", "underside": -0.6, "bed": true, "low": false, "hang": false},
	# One fat round spine with bands, on tall narrow frames.
	"somersault_rail": {"colors": ["blue", "warm_white", "magenta"], "train": "somersault_car", "underside": -0.9, "bed": true, "low": false, "hang": false},
	# Silver rails on crescent brackets with violet lamps, on slim masts with a crescent cradle.
	"moonwalk_rail": {"colors": ["steel", "navy", "violet"], "train": "moonwalk_car", "underside": -0.7, "bed": true, "low": false, "hang": false},
}

const TRAINS: Dictionary[String, Dictionary] = {
	"floorless_car": {"track": "floorless_spine", "hang": false, "half_width": 1.3, "rear": false, "all_front": false, "water": false, "hands": true},
	"blade_car": {"track": "blade_rail", "hang": false, "half_width": 0.55, "rear": true, "all_front": false, "water": false, "hands": true},
	# Riders hold the handlebars.
	"superbike": {"track": "superbike_track", "hang": false, "half_width": 0.9, "rear": true, "all_front": false, "water": false, "hands": false},
	"pipeline_car": {"track": "pipeline_rings", "hang": false, "half_width": 1.08, "rear": false, "all_front": false, "water": false, "hands": true},
	"storm_car": {"track": "storm_rail", "hang": false, "half_width": 0.72, "rear": true, "all_front": false, "water": false, "hands": true},
	"skyline_car": {"track": "skyline_girder", "hang": false, "half_width": 0.7, "rear": true, "all_front": false, "water": false, "hands": true},
	"giant_car": {"track": "iron_timber", "hang": false, "half_width": 0.72, "rear": false, "all_front": false, "water": false, "hands": true},
	"cloud_car": {"track": "cloud_spine", "hang": false, "half_width": 1.05, "rear": true, "all_front": false, "water": false, "hands": true},
	"twin_spike_car": {"track": "twin_spike_rail", "hang": false, "half_width": 0.8, "rear": true, "all_front": false, "water": false, "hands": true},
	"trapdoor_car": {"track": "trapdoor_rail", "hang": false, "half_width": 0.8, "rear": true, "all_front": false, "water": false, "hands": true},
	# The wings reach 1.5 m out each side.
	"somersault_car": {"track": "somersault_rail", "hang": false, "half_width": 1.55, "rear": false, "all_front": false, "water": false, "hands": true},
	# Drawn the other way round: the view turns it half round (TrackRide.backwards).
	"moonwalk_car": {"track": "moonwalk_rail", "hang": false, "half_width": 0.8, "rear": true, "all_front": false, "water": false, "hands": true},
}


## Draws the rails (and anything between the supports) of one segment.
static func build_track(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	if MTracks.KINDS.has(kind):
		MTracks.build_track(kind, kit, small, seg, frames, look)
		return
	Tracks.build_track(kind, kit, small, seg, frames, look)


## Draws the supports of a look. False: use the columns every type gets.
static func build_supports(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> bool:
	if MTracks.KINDS.has(kind):
		return MTracks.build_supports(kind, kit, small, seg, look, world)
	return Tracks.build_supports(kind, kit, small, seg, look, world)


## Draws one car (seats, bars and all). seats are the places from seat_list().
static func build_car(train: String, kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	if MCars.KINDS.has(train):
		MCars.build_car(train, kit, c, part, seats)
		return
	CarLooks.build_car(train, kit, c, part, seats)


## Seats of a car, front row first, left before right, facing -Z.
static func seat_list(train: String, per_car: int) -> Array[Transform3D]:
	if MCars.KINDS.has(train):
		return MCars.seat_list(train, per_car)
	return CarLooks.seat_list(train, per_car)


## The bold track at middle (level 1) and far (level 2) zoom: true when the
## look drew its own. Not called yet: it needs a hook in track_far.gd (asked
## of the lead), until then every pack look draws the usual bold track.
static func build_far(kind: String, kit: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary, world: World, level: int) -> bool:
	if MTracks.KINDS.has(kind):
		return MTracks.build_far(kind, kit, seg, frames, look, world, level)
	return Tracks.build_far(kind, kit, seg, frames, look, world, level)
