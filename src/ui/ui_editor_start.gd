# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiEditorStart
extends RefCounted
## A new scenario starts ready to play (DESIGN 4.3): flat land with a block of
## owned ground, the park entrance, a road from the south edge to it, the place
## guests arrive, a short path inside, a gentle goal and a small loan on offer.
## Every value can be changed. Nothing here is a rule of the game: it is the
## editor's starting point, made with the editor's own commands.

## The map sizes a new scenario may have: label, tiles per side.
const SIZES: Array[Array] = [["Small", 32], ["Medium", 48], ["Large", 64]]
const DEFAULT_SIZE: int = 48


## A new editing session of side x side tiles with the starter layout.
## Returns null when a command was refused (a bug, reported by the tests).
static func new_session(defs: DefLibrary, side: int = DEFAULT_SIZE, seed_value: int = 1) -> Park:
	var park: Park = ScenarioEditor.new_session(defs, side, side, seed_value)
	var w: World = park.world
	var gx: int = w.width / 2
	var gy: int = w.height - 8
	var z: int = w.tile_low(Vector2i(gx, gy))
	var steps: Array[Dictionary] = [
		ScenarioEditArea.land(Rect2i(3, 3, w.width - 6, gy - 2), "owned"),
		ScenarioEditArea.gate(gx, gy, 2),
	]
	var road: Array = []
	for y: int in range(gy + 1, w.height):
		road.append([gx, y, z, -1])
	steps.append(ScenarioEditArea.road(road))
	steps.append(ScenarioEditArea.arrival(gx, w.height - 1))
	var path: Array = []
	for y: int in range(gy - 4, gy):
		path.append([gx, y, z, -1])
	steps.append(WorldArea.path_place(path, PathNode.KIND_PATH, "paved"))
	steps.append(ScenarioEditArea.rule("max_loan", 2000000))
	steps.append(ScenarioEditArea.rule("loan_rate", 600))
	steps.append(ScenarioEditArea.goal({"kind": "guests", "target": 300}, []))
	for command: Dictionary in steps:
		var made: CommandResult = park.execute(command)
		if not made.ok:
			push_warning("The starter scenario step %s was refused: %s" % [str(command.get("type")), made.error])
	return park
