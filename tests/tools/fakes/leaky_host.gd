# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends ToolHost
## A host whose join builds and pays for a path and still says the ride is not
## joined, the way a plan that guessed wrong would (review round 41, M1).

## Where the stray path goes, and the plan's price shown for it.
var stray: Vector2i = Vector2i(2, 2)
var plan_cost: int = 100


func plan_connect(_ride_id: int, _wait: bool = false) -> Dictionary:
	return {"ok": true, "commands": [{"type": "noop"}] as Array[Dictionary], "cost": plan_cost, "note": "", "text": "", "spot": Vector2i(-1, -1),
		"stations": [] as Array[int], "missing": [] as Array[int], "count": 1, "replaced": 0}


func connect_ride(ride_id: int, _shown: Dictionary = {}) -> String:
	var r: CommandResult = park.execute(WorldArea.path_place([[stray.x, stray.y, park.world.tile_low(stray), -1]], PathNode.KIND_PATH, "paved"))
	if r.ok:
		_push_undo("stray path", 0, r.inverse.duplicate(), r.cost - r.refund)
	return "It still isn't joined to a path that leads to the park gate." if ride_id != 0 else ""
