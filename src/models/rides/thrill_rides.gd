# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Thrill rides. build() picks the model by params["kind"] and hands it to the
## file that draws it, one file per ride (thrill_*.gd). Shared helpers are in
## thrill_util.gd. See ContentUtil for the animator conventions.

const SHIPS: GDScript = preload("res://src/models/rides/thrill_ship.gd")
const ROCKET: GDScript = preload("res://src/models/rides/thrill_rocket.gd")
const FREEFALL: GDScript = preload("res://src/models/rides/thrill_freefall.gd")
const PENDULUM: GDScript = preload("res://src/models/rides/thrill_pendulum.gd")
const FLIP: GDScript = preload("res://src/models/rides/thrill_flip.gd")
const RING: GDScript = preload("res://src/models/rides/thrill_ring.gd")
const ARM: GDScript = preload("res://src/models/rides/thrill_arm.gd")
const SWING_TOWER: GDScript = preload("res://src/models/rides/thrill_swing_tower.gd")
const DRUM: GDScript = preload("res://src/models/rides/thrill_drum.gd")
const SIMULATOR: GDScript = preload("res://src/models/rides/thrill_simulator.gd")


static func build(params: Dictionary, style: ModelStyle) -> ModelResult:
	match str(params.get("kind", "")):
		"rocket_tower":
			return ROCKET.build(style)
		"freefall_tower":
			return FREEFALL.build(style)
		"looping_ship":
			return SHIPS.longship()
		"great_pendulum":
			return PENDULUM.build(style)
		"flip_gondola":
			return FLIP.build(style)
		"rising_ring":
			return RING.build(style)
		"twisting_arm":
			return ARM.build(style)
		"swing_tower":
			return SWING_TOWER.build(style)
		"spin_drum":
			return DRUM.build(style)
		"motion_simulator":
			return SIMULATOR.build(style)
	return null
