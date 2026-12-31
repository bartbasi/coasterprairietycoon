# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the card of a ready made coaster says about joining a path against what
## Connect for me then does, from the opening view. The look for a way (DesignTool)
## stands where the ride will stand with only the tiles its track really takes up,
## keeps off the other gate's step, tries the gates in both orders and counts a
## gate with a path on its front step as joined, as the planner does. So
## "No way to a path found" is never shown for a ride that joins, and a card with
## no warning never fails to join. The gate notes (a gate left out by the check,
## so the planner puts it elsewhere) may still be wrong now and then: counted, not
## held to zero. The same table for every park and design is printed by
## tests/tools/warn_table.gd.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

## Parks where the card said no way and the ride joined (before the look kept to the
## tiles of the track): the picture of the ghost at the end of the gate path. Every
## design each one builds, placed from the opening view by the sliced search.
const PARKS: PackedStringArray = ["sandbox_meadow", "clover_meadow_slice", "s02_brookside_commons",
	"s05_old_gristmill_fair", "s13_marigold_isles", "s15_thistledown_downs"]

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


## [says no way and joined, says fine and failed, gate notes that joined, gate notes that did not, fine and joined].
func _table(park_id: String) -> Array:
	var out: Array = [0, 0, 0, 0, 0]
	var names: PackedStringArray = PackedStringArray()
	var first: Park = Park.new(_defs(), 1)
	first.scenario.start(first, _defs().scenarios.get(park_id))
	for row: Dictionary in UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(first, _defs()))):
		var d: TrackDesign = row["design"]
		var park: Park = Park.new(_defs(), 1)
		park.scenario.start(park, _defs().scenarios.get(park_id))
		var rig: Variant = Rig.new(park)
		var host: ToolHost = rig.host
		var w: World = park.world
		var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
		tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
		host.set_free_view(Rect2(rig.at(tile) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
		var tool: DesignTool = DesignTool.new()
		tool.design = d
		tool.sliced = true
		host.designing = tool
		host._set_tool(tool)
		tool.finish_search()
		tool.finish_look()
		if not bool(host.info().get("can_confirm", false)):
			rig.free_all()
			continue
		var no_way: bool = tool.join_unsure and tool._look_note == DesignTool.NOTE_NO_WAY
		var gate_note: bool = tool.join_unsure and not no_way
		var made: CommandResult = park.execute(tool.command())
		host.close_tool()
		if made.ok:
			var ride: Ride = park.rides.ride(int(made.data.get("id", 0)))
			if not RideLink.problem(park, ride).is_empty():
				var plan: Dictionary = host.plan_connect(ride.id, true)
				if not (plan["commands"] as Array).is_empty() and park.finance.can_pay(int(plan["cost"])):
					host.connect_ride(ride.id, plan)
			var joined: bool = RideLink.problem(park, ride).is_empty()
			if no_way and joined:
				out[0] += 1
				names.append("%s in %s" % [d.name, park_id])
			elif not tool.join_unsure and not joined:
				out[1] += 1
				names.append("FAILS %s in %s" % [d.name, park_id])
			elif gate_note:
				out[2 if joined else 3] += 1
			elif not gate_note and joined:
				out[4] += 1
		rig.free_all()
	if not names.is_empty():
		print("    %s: %s" % [park_id, "; ".join(names)])
	return out


func test_the_card_matches_what_connect_for_me_does() -> void:
	var total: Array = [0, 0, 0, 0, 0]
	for park_id: String in PARKS:
		var row: Array = _table(park_id)
		for i: int in total.size():
			total[i] += int(row[i])
		assert_eq(int(row[0]), 0, "%s: a card said no way for a ride that joins" % park_id)
		assert_eq(int(row[1]), 0, "%s: a card said nothing for a ride that did not join" % park_id)
	print("    card against Connect for me: no way but joined %d, fine but failed %d, gate note and joined %d, gate note and not %d, fine and joined %d" % [total[0], total[1], total[2], total[3], total[4]])
	assert_true(int(total[4]) >= 100, "enough rides with no warning that joined to mean something")
