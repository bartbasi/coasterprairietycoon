# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name DesignArea
extends CommandArea
## Placing a saved track design (DESIGN 4.4, 21.2, UX 5.10): one command that
## builds the whole ride, all or nothing, as one undo entry.
##
## design_place carries the design itself (TrackDesign.to_dict()), so the
## command log replays it without any file. x and y are the station's first
## tile, z the platform's height, rot the way the station runs (World.DIRS).
##
## It may be placed only when the ride type and every family it uses are
## available here, every piece fits under the same rules as building it piece
## by piece (owned land, nothing in the way, not off the map, not too high),
## and the park can pay for everything: pieces, supports at this spot,
## trains and gates. Gates that do not fit at this spot (ground not level
## with the platform, something in the way) are left out and listed in the
## result's "skipped"; the player places them by hand. The ride is built
## closed and needs a normal test before it opens: DESIGN 4.4 says its
## ratings are recomputed in place, so the design's ratings are not copied.
## The map's own trees and small plants (placed by the scenario) on the
## ride's tiles are cleared in the same action, as demolishing them by hand
## would; the check result says how many ("trees") and what they give back
## ("trees_refund"). Anything the player built, paths and other scenery
## still refuse.
## The inverse is a full refund demolish, as for any new ride, then the
## cleared trees put back.

const TYPES: PackedStringArray = ["design_place"]


## paint, when given, colors the new ride instead of the design's own colors
## (RideArea.ride_paint).
static func design_place(design: Dictionary, x: int, y: int, z: int, rot: int, paint: Array = []) -> Dictionary:
	var out: Dictionary = {"type": "design_place", "design": design, "x": x, "y": y, "z": z, "rot": rot}
	if not paint.is_empty():
		out["paint"] = paint
	return out


func types() -> PackedStringArray:
	return TYPES


func check(park: Park, command: Dictionary) -> CommandResult:
	return plan_of(park, command)["result"]


## The check, and the design it read: {"result", "design"}. Pure.
func plan_of(park: Park, command: Dictionary) -> Dictionary:
	var design: TrackDesign = _design(park, command)
	if design == null:
		return {"result": CommandResult.failure("bad_value")}
	if not (CommandInput.has_int(command, "x", -4096, 4096) and CommandInput.has_int(command, "y", -4096, 4096)
			and CommandInput.has_int(command, "z", -1000, 1000) and CommandInput.has_int(command, "rot", 0, 3)):
		return {"result": CommandResult.failure("bad_value")}
	var result: CommandResult = check_design(park, design, int(command["x"]), int(command["y"]), int(command["z"]), int(command["rot"]))
	if result.ok and design.ride_def != null:
		var paint_problem: String = RideArea.place_paint_problem(design.ride_def.paint_slots, command)
		if paint_problem != "":
			result = CommandResult.failure(paint_problem, {"field": "paint"})
	return {"result": result, "design": design}


static func _design(park: Park, command: Dictionary) -> TrackDesign:
	var value: Variant = command.get("design")
	if not (value is Dictionary):
		return null
	return TrackDesign.from_dict(value, park.defs)


## Would the design fit with its station at (x, y), platform height z,
## running rot. Pure: the tool calls it every time the ghost moves, with a
## design it read once. On a refusal the data names the first problem:
## "index" (the piece, counting from 1; 0 for the station; -1 for the whole
## design), "piece" (its name) and "tile" where it is, plus the data
## TrackArea gives (blocker, max, height). On success the data holds "cost",
## "gates" (the gate commands' places that fit: {which, station, x, y, dir}),
## "skipped" ({which, station, tile, error} for each that does not), "box"
## ([x0, y0, x1, y1] in map tiles) and "trains".
static func check_design(park: Park, design: TrackDesign, x: int, y: int, z: int, rot: int) -> CommandResult:
	var w: World = park.world
	var candidates: PackedInt32Array = _map_plants(park, design.footprint(Vector2i(x, y), rot).grow(1))
	var ghost: Dictionary[int, bool] = {}
	for id: int in candidates:
		ghost[id] = true
	var plan: Array = []
	w.ghost_clear = ghost
	var was_on: bool = w.ghost_on
	w.ghost_on = true
	var res: CommandResult = _check_design(park, design, x, y, z, rot, plan)
	w.ghost_clear = {}
	w.ghost_on = was_on
	if not res.ok or candidates.is_empty():
		if res.ok:
			res.data["trees"] = 0
			res.data["trees_refund"] = 0
			res.data["clear"] = []
		return res
	var hits: Array = _hits(park, candidates, plan[0], res.data["gates"])
	var refund: int = 0
	var area: CommandArea = park.area_of("scenery_remove")
	for id: int in hits:
		refund += area.check(park, WorldArea.scenery_remove(id)).refund
	res.data["trees"] = hits.size()
	res.data["trees_refund"] = refund
	res.data["clear"] = hits
	return res


## The scenario's own trees and small plants with a tile in rect, by id. Pure.
static func _map_plants(park: Park, rect: Rect2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var w: World = park.world
	var seen: Dictionary[int, bool] = {}
	for ty: int in range(maxi(0, rect.position.y), mini(w.height, rect.end.y)):
		for tx: int in range(maxi(0, rect.position.x), mini(w.width, rect.end.x)):
			for e: Dictionary in w.elements_at(Vector2i(tx, ty)):
				var id: int = int(e["id"])
				if int(e["kind"]) != World.EL_SCENERY or seen.has(id):
					continue
				seen[id] = true
				var item: Dictionary = w.scenery_item(id)
				if item.is_empty() or not bool(item.get("scen", false)):
					continue
				var def: SceneryDef = park.defs.scenery_item(str(item["def"]))
				if def != null and ["tree", "plant"].has(str(def.model_params.get("piece", ""))):
					out.append(id)
	out.sort()
	return out


## The candidates whose boxes meet the planned track (as TrackArea.clearance
## measures it) or a gate that fits. Pure.
static func _hits(park: Park, candidates: PackedInt32Array, t: TrackRide, gates: Array) -> Array:
	var w: World = park.world
	var out: Array = []
	for id: int in candidates:
		var boxes: PackedInt32Array = w.element_boxes(World.EL_SCENERY, id)
		var hit: bool = false
		for i: int in range(0, boxes.size(), 3):
			var tile: Vector2i = Vector2i(boxes[i] % w.width, boxes[i] / w.width)
			var a: int = boxes[i + 1]
			var b: int = boxes[i + 2]
			for seg: TrackSegment in t.segments:
				for box: Array in seg.boxes:
					if int(box[0]) != tile.x or int(box[1]) != tile.y:
						continue
					var from: int = maxi(0, int(box[2]))
					var to: int = int(box[3])
					var low: int = maxi(from, w.tile_top(tile)) if int(box[4]) >= w.tile_top(tile) else from
					hit = hit or (a < to and low < b)
			for g: Dictionary in gates:
				if int(g["x"]) == tile.x and int(g["y"]) == tile.y:
					var level: int = t.station_ground(int(g["station"]))
					hit = hit or (a < level + 4 and level < b)
		if hit:
			out.append(id)
	return out


static func _check_design(park: Park, design: TrackDesign, x: int, y: int, z: int, rot: int, plan: Array) -> CommandResult:
	if design.problem != "":
		return CommandResult.failure("bad_design", {"text": design.problem, "index": -1})
	var why_not: Dictionary = design.availability(park)
	if not why_not.is_empty():
		why_not["index"] = -1
		return CommandResult.failure(str(why_not["error"]), why_not)
	if z < 0:
		return CommandResult.failure("too_low", {"index": 0, "tile": [x, y]})
	if z > World.MAX_HEIGHT:
		return CommandResult.failure("too_high", {"index": 0, "tile": [x, y], "max": World.MAX_HEIGHT})
	var def: RideDef = design.ride_def
	var t: TrackRide = TrackRide.new()
	t.setup(def, Vector2i(x, y), z, posmod(rot, 4), design.station_length)
	if design.operation == "shuttle" and not t.shuttle():
		t.operation = "shuttle"
		t.refresh()
	var station: TrackSegment = t.segments[0]
	var clear: Dictionary = TrackArea.clearance(park, 0, t, station, 0)
	if not clear.is_empty():
		var code: String = str(clear["error"])
		clear.erase("error")
		clear["index"] = 0
		clear["piece"] = "Station"
		return CommandResult.failure(code, clear)
	var station_piece: TrackPiece = TrackCatalog.station(design.station_length)
	var cost: int = TrackArea.piece_cost(def, station_piece, "") + TrackArea.support_cost(park, def, station, station_piece.units)
	cost += Underground.track_extra(park, station, TrackArea.piece_cost(def, station_piece, ""))
	# Each piece under the same check as building it by hand, on a stand-in
	# ride with id 0 that no real ride has, so only the plan's own track and
	# the world's things count.
	var stand_in: Ride = Ride.new()
	stand_in.def = def
	var area: TrackArea = TrackArea.new()
	var list: Array[Dictionary] = _builds(0, design)
	for i: int in list.size():
		var sub: Dictionary = list[i]
		var res: CommandResult = area._check_build(park, stand_in, t, sub)
		# Money is checked once, for the whole ride, at the end.
		if not res.ok and res.error != "no_cash":
			res.data["index"] = i + 1
			res.data["piece"] = str(res.data.get("name", TrackCatalog.piece(str(sub["piece"])).name))
			return res
		cost += res.cost
		var at_front: bool = sub["front"]
		var seg: TrackSegment = t.make_segment(TrackCatalog.piece(str(sub["piece"])), at_front)
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(str(sub["modifier"]))
		t.add_segment(seg, at_front)
	if t.shuttle() and t.shuttle_shape() == "":
		t.shuttle_done = true
		t.refresh()
	if not t.is_circuit_complete():
		return CommandResult.failure("bad_design", {"text": "The track in this design is not finished.", "index": -1})
	plan.append(t)
	for fx: Array in effects(design):
		if _fx_fits(park, t, int(fx[0]), int(fx[1])):
			cost += TrackRide.FX_COST[int(fx[1])]
	# With the design's own cars, as the apply's track_trains counts them.
	var trains: int = mini(design.trains, t.max_trains_with(design.cars))
	cost += TrackArea.vehicle_cost(def, design.cars, trains)
	var fitting: Array = []
	var skipped: Array = []
	var used: Array[Vector2i] = []
	for g: Dictionary in design.gates:
		var tile: Vector2i = Vector2i(x, y) + TrackDesign.turn(Vector2i(int(g["x"]), int(g["y"])), rot)
		var dir: int = posmod(int(g["dir"]) + rot, 4)
		var problem: String = _gate_problem(park, t, int(g["station"]), tile, dir, used, str(g["which"]))
		if problem != "":
			skipped.append({"which": g["which"], "station": g["station"], "tile": [tile.x, tile.y], "error": problem})
			continue
		used.append(tile)
		fitting.append({"which": g["which"], "station": g["station"], "x": tile.x, "y": tile.y, "dir": dir})
		cost += RideArea.gate_price(park, str(g["which"]), RideArea.gate_dug(park, tile, t.station_ground(int(g["station"]))))
	var foot: Rect2i = design.footprint(Vector2i(x, y), rot)
	var data: Dictionary = {
		"cost": cost, "name": design.name, "gates": fitting, "skipped": skipped, "trains": trains,
		"box": [foot.position.x, foot.position.y, foot.end.x - 1, foot.end.y - 1],
	}
	if not park.finance.can_pay(cost):
		data["cash"] = park.finance.cash
		return CommandResult.failure("no_cash", data, cost)
	return CommandResult.success(cost, 0, data)


## A place for the design in the middle of the map, facing north, for
## opening it to edit in the designer's field: {"x", "y", "z", "rot"}, or {}
## when it fits neither on the ground nor raised so its lowest point is at
## ground level. Pure.
static func edit_spot(park: Park, design: TrackDesign) -> Dictionary:
	var foot: Rect2i = design.footprint(Vector2i.ZERO, 0)
	@warning_ignore("integer_division")
	var tile: Vector2i = Vector2i(park.world.width / 2, park.world.height / 2) - foot.position - foot.size / 2
	if not park.world.in_map(tile):
		return {}
	var ground: int = park.world.tile_low(tile)
	for z: int in [ground, ground - design.low]:
		if check_design(park, design, tile.x, tile.y, z, 0).ok:
			return {"x": tile.x, "y": tile.y, "z": z, "rot": 0}
	return {}


## The design's track effects as [segment index, kind, sound], segment
## indexes as on the built ride: front pieces from 1, back pieces from the
## last segment down. Pure.
static func effects(design: TrackDesign) -> Array[Array]:
	var out: Array[Array] = []
	var total: int = 1 + design.front.size() + design.back.size()
	for i: int in design.front.size():
		if TrackDesign.fx_of(design.front[i]) != TrackSegment.FX_NONE:
			out.append([i + 1, TrackDesign.fx_of(design.front[i]), TrackDesign.sound_of(design.front[i])])
	for j: int in design.back.size():
		if TrackDesign.fx_of(design.back[j]) != TrackSegment.FX_NONE:
			out.append([total - 1 - j, TrackDesign.fx_of(design.back[j]), TrackDesign.sound_of(design.back[j])])
	return out


## True when the planned track can take the effect here: the place rule of
## TrackArea.fx_refusal (jets and confetti above ground) on top of what the
## design already checked. Pure.
static func _fx_fits(park: Park, t: TrackRide, index: int, kind: int) -> bool:
	if index <= 0 or index >= t.segments.size():
		return false
	if kind == TrackSegment.FX_JETS or kind == TrackSegment.FX_CONFETTI:
		for box: Array in t.segments[index].boxes:
			if Underground.box_state(park.world, box) != Underground.SURFACE:
				return false
	return true


## The track_build commands for every piece, front ones first, then back.
static func _builds(ride_id: int, design: TrackDesign) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Array in design.front:
		out.append(TrackArea.track_build(ride_id, true, str(p[0]), str(p[1]), int(p[2])))
	for p: Array in design.back:
		out.append(TrackArea.track_build(ride_id, false, str(p[0]), str(p[1]), int(p[2])))
	return out


## Why a gate can't stand at tile beside station s of the planned track, or
## "". The rules of RideArea's ride_gate check, with the planned track in
## place of the built one, so a gate the place would refuse is neither
## listed nor priced.
static func _gate_problem(park: Park, t: TrackRide, s: int, tile: Vector2i, dir: int, used: Array[Vector2i], which: String) -> String:
	if s >= t.station_count():
		return "bad_value"
	var problem: Dictionary = RideMove.gate_problem(park, t.station_tiles(s), t.station_ground(s), tile, dir, used, which, 0, t.segments)
	return str(problem.get("error", ""))


func apply(park: Park, command: Dictionary) -> CommandResult:
	return apply_plan(park, command, plan_of(park, command))


## The apply with the plan plan_of() just made for this command: the design
## read once and checked once (Park.apply_pending).
func apply_plan(park: Park, command: Dictionary, plan: Dictionary) -> CommandResult:
	var result: CommandResult = plan["result"]
	if not result.ok:
		return result
	var design: TrackDesign = plan["design"]
	# The map's own trees in the way go first, as one action with the ride.
	var replant: Array[Dictionary] = []
	for tree: Variant in result.data["clear"]:
		var cut: CommandResult = _run(park, WorldArea.scenery_remove(int(tree)))
		if cut.ok:
			replant.append_array(cut.inverse)
	var started: CommandResult = _run(park, TrackArea.track_start(design.ride, int(command["x"]), int(command["y"]),
		int(command["z"]), int(command["rot"]), design.station_length))
	if not started.ok:
		_replant(park, replant)
		return started
	var id: int = int(started.data["id"])
	var subs: Array[Dictionary] = _builds(id, design)
	if design.operation == "shuttle" and not park.rides.ride(id).track.shuttle():
		subs.push_front(TrackArea.track_operation(id, "shuttle"))
	if design.operation == "shuttle":
		subs.append(TrackArea.track_finish(id, true))
	for sub: Dictionary in subs:
		var res: CommandResult = _run(park, sub)
		if not res.ok:
			# Not after the check, but should it happen, take the ride away
			# with a full refund and fail as a whole.
			_run(park, RideArea.ride_demolish(id, true))
			_replant(park, replant)
			return res
	var r: Ride = park.rides.ride(id)
	var trains: int = int(result.data["trains"])
	if trains != r.track.train_count or design.cars != r.track.cars:
		var res: CommandResult = _run(park, TrackArea.track_trains(id, trains, design.cars))
		if not res.ok:
			_run(park, RideArea.ride_demolish(id, true))
			_replant(park, replant)
			return res
	for i: int in TrackDesign.SPEEDS.size():
		var which: String = TrackDesign.SPEEDS[i]
		if design.speeds[i] >= 0 and design.speeds[i] != TrackArea.speed_of(r.track, which):
			_run(park, TrackArea.track_speed(id, which, design.speeds[i]))
	# A setting this ride does not take is left at its default.
	for i: int in TrackDesign.SETTINGS.size():
		_run(park, RideArea.ride_set(id, TrackDesign.SETTINGS[i], design.settings[i]))
	var skipped: Array = result.data["skipped"]
	for g: Dictionary in result.data["gates"]:
		var res: CommandResult = _run(park, RideArea.ride_gate(id, str(g["which"]), int(g["x"]), int(g["y"]), int(g["dir"]), int(g["station"])))
		if not res.ok:
			skipped.append({"which": g["which"], "station": g["station"], "tile": [g["x"], g["y"]], "error": res.error})
	# Track effects (FEATURES F20); one the place can not take is left off.
	for fx: Array in effects(design):
		_run(park, TrackArea.track_fx(id, int(fx[0]), int(fx[1]), int(fx[2])))
	_run(park, RideArea.ride_rename(id, design.name))
	var paint: PackedInt32Array = PaintPalette.from_command(command["paint"]) if command.has("paint") else design.paint
	if not PaintPalette.is_default(paint):
		_run(park, RideArea.ride_paint(id, PaintPalette.to_save(paint)))
	# The cars of the design (FEATURES F21); a look the type no longer lists is skipped.
	if design.train_look != "":
		_run(park, RideArea.ride_train_look(id, design.train_look))
	result.data["id"] = id
	result.data["skipped"] = skipped
	result.inverse = [RideArea.ride_demolish(id, true)]
	result.inverse.append_array(replant)
	result.data.erase("clear")
	return result


static func _replant(park: Park, replant: Array[Dictionary]) -> void:
	for command: Dictionary in replant:
		_run(park, command)


## Runs another area's command inside this one: its own check and apply,
## not queued and not logged on its own.
static func _run(park: Park, command: Dictionary) -> CommandResult:
	var area: CommandArea = park.area_of(str(command["type"]))
	if area == null:
		return CommandResult.failure("unknown_command")
	return area.apply(park, command)
