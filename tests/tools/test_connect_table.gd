# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A table over the campaign parks and the sandbox: for each basic design that
## the park opens on day one, one tap places it from the opening view, and then
## Connect for me must join it to a path that leads to the park gate. The table
## is printed, and the joined count must not fall below what it was.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Basic: GDScript = preload("res://tests/track/test_basic_designs.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

## How many of the placed designs join, at least, by park. Before walls were
## read: 84 of 102. With the planner round walls and hedges: 99. Now 100 of 102:
## the start search looks, for the best spots that fit, whether every gate has
## a way to a path (the planner's way search from the gate, DesignTool) and takes
## such a spot, so s20 Gravel Ring joins. The two left need the land or the
## design changed, not the plan: s05 Lumber Corner (steep ground on every side)
## and s13 Crumb Trail (every tile beside it is path, slope or its own track).
## Then the ranking gave a step inside EASY_REACH a small cost (NEAR_COST) and the
## search looked on for a fit when the first checks found none: 127 of 128 now
## (the floors below are what each park gives, they only rise). Lumber Corner is a
## design in two parks, and the two cases differ: s05 Lumber Corner (named above)
## joins now. One is left, s08 Lumber Corner, and a spot that joins it exists: 42 of its 1969 ranked spots
## do, the first at rank 210. The 209 before it do not fit at all (in the first 400:
## 255 too close to water, 83 with the ground in the way, 55 blocked by scenery),
## and a full check of each is the slow part, so the search stops after its checks.
## A cheap filter on the water under the footprint fixed it and broke s13
## Bumblebee Bounce, for 5 to 9% more search time, so it was dropped. The numbers
## per design are printed by tests/tools/reach_probe.gd.
const JOINED_AT_LEAST: Dictionary = {
	"clover_meadow_slice": 3,
	"s02_brookside_commons": 2,
	"s03_pinecone_hollow": 9,
	"s04_harbor_lights_pier": 5,
	"s05_old_gristmill_fair": 3,
	"s06_saltmarsh_flats": 5,
	"s07_copperbluff_quarry": 9,
	"s08_twin_ponds_estate": 4,
	"s09_windmill_ridge": 7,
	"s10_lantern_bay_boardwalk": 11,
	"s11_redrock_canyon": 1,
	"s12_frostline_lodge": 5,
	"s13_marigold_isles": 4,
	"s14_sunken_garden_works": 2,
	"s15_thistledown_downs": 12,
	"s16_cinderpeak_caldera": 2,
	"s17_halfmoon_lagoon": 3,
	"s18_glassridge_heights": 8,
	"s19_driftwood_delta": 9,
	"s20_starlight_exposition": 8,
	"sandbox_meadow": 14,
}

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


## [placed, joined, names of the ones that did not join] for one park.
func _row(park_id: String) -> Array:
	var placed: int = 0
	var joined: int = 0
	var left: PackedStringArray = PackedStringArray()
	for b: Array in Basic.BASIC:
		var d: TrackDesign = _defs().designs.get(str(b[0]))
		if d == null:
			continue
		var park: Park = Park.new(_defs(), 1)
		park.scenario.start(park, _defs().scenarios.get(park_id))
		if not d.availability(park).is_empty() or d.flat_cost > park.finance.cash:
			continue
		var rig: Variant = Rig.new(park)
		var host: ToolHost = rig.host
		var gate: Vector2 = (Vector2(park.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
		host.set_free_view(Rect2(gate - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
		host.start_design(d)
		var tool: DesignTool = host.designing
		if tool == null:
			rig.free_all()
			continue
		var made: CommandResult = park.execute(tool.command())
		host.close_tool()
		if made.ok:
			placed += 1
			var ride: Ride = park.rides.ride(int(made.data.get("id", 0)))
			if ride != null:
				var why: String = ""
				if not RideLink.problem(park, ride).is_empty():
					why = host.connect_ride(ride.id)
				if RideLink.problem(park, ride).is_empty():
					joined += 1
				else:
					left.append("%s (%s)" % [b[0], why])
		rig.free_all()
	return [placed, joined, left]


func test_table_of_one_tap_placements_and_joins() -> void:
	var total_placed: int = 0
	var total_joined: int = 0
	for park_id: String in Basic.PARKS:
		var row: Array = _row(park_id)
		total_placed += int(row[0])
		total_joined += int(row[1])
		print("    %s: placed %d, joined %d%s" % [park_id, row[0], row[1], ("\n        NOT: " + "\n        NOT: ".join(row[2] as PackedStringArray)) if not (row[2] as PackedStringArray).is_empty() else ""])
		if JOINED_AT_LEAST.has(park_id):
			assert_true(int(row[1]) >= int(JOINED_AT_LEAST[park_id]), "%s joins %d of %d" % [park_id, row[1], row[0]])
	print("    all parks: placed %d, joined %d" % [total_placed, total_joined])
