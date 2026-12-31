# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TreeClearing
extends RefCounted
## Building clears the map's own trees and plants (DESIGN 5.3, 21.2).
##
## Everything the player places clears, in the same action, the trees and
## small plants the scenario put on the map (scenery with "scen" set whose
## model piece is "tree" or "plant") that would stand in its way: flat rides,
## stalls, ride gates, paths and queues (raised ones too, where the tree would
## touch), track pieces, scenery, raising, lowering or smoothing land,
## setting the water level, and moving a ride (RideMove).
## What the player planted, other scenery and anything built still refuse.
## Saved designs clear their own way (DesignArea).
##
## Park.check() runs the command's own check once with World.ghost_collect
## on, so the blocker tests look through those trees and list the ones they
## pass. On success the data adds "trees" (how many), "trees_refund" (what
## removing them gives back: nothing, as for any scenario scenery, ECONOMY
## 2.6) and "clear" (their ids, ascending). Applying removes them first, then
## runs the command, and adds one scenery_restore per tree after the
## command's own inverse, so one Undo puts back both. A command that is not
## undoable stays that way. Plain functions: the state is the park's.

const TYPES: PackedStringArray = [
	"ride_place", "ride_gate", "stall_place", "path_place", "scenery_place",
	"track_start", "track_build", "track_batch", "land_raise", "land_level", "land_smooth", "land_shape", "water_set",
	"ride_move",
]
const PIECES: PackedStringArray = ["tree", "plant"]


## The command's check with the map's trees and plants looked through. Pure:
## the world's ghost fields are set back before it returns.
static func check(park: Park, area: CommandArea, command: Dictionary) -> CommandResult:
	if park.world.ghost_collect:
		# Already inside a clearing check: that one lists the trees.
		return area.check(park, command)
	return _checked(park, area, command, false)["result"]


## check() for an area that plans (CommandArea.plan_of): the plan, its
## result as check() gives it, or {} when the area has no plan. Pure.
static func plan(park: Park, area: CommandArea, command: Dictionary) -> Dictionary:
	if park.world.ghost_collect:
		return {}
	return _checked(park, area, command, true)


static func _checked(park: Park, area: CommandArea, command: Dictionary, planned: bool) -> Dictionary:
	var w: World = park.world
	_fill_defs(park)
	var was_on: bool = w.ghost_on
	w.ghost_collect = true
	w.ghost_on = true
	w.ghost_found = PackedInt32Array()
	var out: Dictionary = area.plan_of(park, command) if planned else {"result": area.check(park, command)}
	if out.is_empty():
		w.ghost_collect = false
		w.ghost_on = was_on
		w.ghost_found = PackedInt32Array()
		return out
	var res: CommandResult = out["result"]
	var found: PackedInt32Array = w.ghost_found
	w.ghost_collect = false
	w.ghost_on = was_on
	w.ghost_found = PackedInt32Array()
	if not res.ok:
		return out
	found.sort()
	var clear: Array = []
	var refund: int = 0
	var remover: CommandArea = park.area_of("scenery_remove")
	for id: int in found:
		clear.append(id)
		refund += remover.check(park, WorldArea.scenery_remove(id)).refund
	res.data["trees"] = clear.size()
	res.data["trees_refund"] = refund
	res.data["clear"] = clear
	return out


## Applies a command that passed check() above, whose result is passed in.
## made: what plan() gave for this command just before, or {}. Used only
## when no tree is in the way: then nothing changed since it was made.
static func apply(park: Park, area: CommandArea, command: Dictionary, checked: CommandResult, made: Dictionary = {}) -> CommandResult:
	var clear: Variant = checked.data.get("clear", [])
	if not (clear is Array) or (clear as Array).is_empty():
		var plain: CommandResult = area.apply_plan(park, command, made) if not made.is_empty() else area.apply(park, command)
		if plain.ok:
			plain.data["trees"] = 0
			plain.data["trees_refund"] = 0
		return plain
	var remover: CommandArea = park.area_of("scenery_remove")
	var replant: Array[Dictionary] = []
	var refund: int = 0
	for v: Variant in clear:
		var cut: CommandResult = remover.apply(park, WorldArea.scenery_remove(int(v)))
		if cut.ok:
			replant.append_array(cut.inverse)
			refund += cut.refund
	var res: CommandResult = area.apply(park, command)
	if not res.ok:
		# Should not happen after the check; put the trees back as they were.
		var planter: CommandArea = park.area_of("scenery_restore")
		for restore: Dictionary in replant:
			planter.apply(park, restore)
		return res
	if not res.inverse.is_empty():
		res.inverse.append_array(replant)
	res.data["trees"] = replant.size()
	res.data["trees_refund"] = refund
	return res


## True for one of the map's own trees or plants (an element kind and id),
## the things building clears. Pure. For planners that search their own way
## through World.element_blocker() (the ride link), so a plan may lead
## through them as the commands now do.
static func clears(park: Park, kind: int, id: int) -> bool:
	if kind != World.EL_SCENERY:
		return false
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty() or not bool(item.get("scen", false)):
		return false
	var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
	return def != null and PIECES.has(str(def.model_params.get("piece", "")))


## The scenery def ids whose model piece is a tree or a plant, built again
## only when the number of scenery defs changes.
static func _fill_defs(park: Park) -> void:
	var w: World = park.world
	if w.ghost_defs_count == park.defs.scenery.size():
		return
	var defs: Dictionary[String, bool] = {}
	# Builds a set, so the order of this loop changes nothing.
	for id: String in park.defs.scenery.keys():
		var def: SceneryDef = park.defs.scenery[id]
		if def != null and PIECES.has(str(def.model_params.get("piece", ""))):
			defs[id] = true
	w.ghost_defs = defs
	w.ghost_defs_count = park.defs.scenery.size()
