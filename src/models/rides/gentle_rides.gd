# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Gentle rides, attractions and the bumper boats. build() picks the shape by
## params["kind"]. See ContentUtil for the animator conventions.

const BIG_WHEEL: GDScript = preload("res://src/models/rides/gentle_big_wheel.gd")
const BOATS: GDScript = preload("res://src/models/rides/gentle_bumper_boats.gd")
const CIRCUS: GDScript = preload("res://src/models/rides/gentle_circus_tent.gd")
const CINEMA: GDScript = preload("res://src/models/rides/gentle_cinema_3d.gd")
const SPIRAL: GDScript = preload("res://src/models/rides/gentle_spiral_slide.gd")
const MINI_GOLF: GDScript = preload("res://src/models/rides/gentle_mini_golf.gd")
const HEDGE: GDScript = preload("res://src/models/rides/gentle_hedge_maze.gd")
const FUN_HOUSE: GDScript = preload("res://src/models/rides/gentle_fun_house.gd")
const HAUNTED: GDScript = preload("res://src/models/rides/gentle_haunted_house.gd")
const BUMPER_CARS: GDScript = preload("res://src/models/rides/gentle_bumper_cars.gd")
const OBSERVATION: GDScript = preload("res://src/models/rides/gentle_observation_tower.gd")
const BOAT_HIRE: GDScript = preload("res://src/models/rides/gentle_boat_hire.gd")


static func build(params: Dictionary, style: ModelStyle) -> ModelResult:
	match str(params.get("kind", "")):
		"big_wheel":
			return BIG_WHEEL.build(style)
		"observation_tower":
			return OBSERVATION.build(style)
		"bumper_cars":
			return BUMPER_CARS.build(style)
		"haunted_house":
			return HAUNTED.build(style)
		"fun_house":
			return FUN_HOUSE.build(style)
		"hedge_maze":
			return HEDGE.build(int(params.get("seed", 1)), int(params.get("size", 5)))
		"mini_golf":
			return MINI_GOLF.build(style)
		"spiral_slide":
			return SPIRAL.build(style)
		"cinema_3d":
			return CINEMA.build(style)
		"circus_tent":
			return CIRCUS.build(style)
		"bumper_boats":
			return BOATS.build(style)
		"rowing_boats", "swan_boats":
			return BOAT_HIRE.build(params, style)
	return null
