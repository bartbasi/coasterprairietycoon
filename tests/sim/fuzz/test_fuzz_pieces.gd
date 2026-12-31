# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The newest track pieces in a fuzzer run of their own (SimFuzzer with
## focus_pieces, tests/sim/fuzz/fuzzer.gd), in a file of its own so it runs
## beside test_fuzz.gd.

const SAVE_EVERY: int = 25
const SEED: int = 11
## Steps of the run.
const FOCUS_STEPS: int = 60
## The newest track pieces: the trapdoor, the nine tile slope changes, the
## overbanked turn, and the other pieces for the tallest types.
const FOCUS_PIECES: PackedStringArray = ["tilt_drop", "slope_1_2_long9", "slope_m2_m1_long9", "overbank_l", "overbank_r",
	"outward_bank_l", "outward_bank_r", "slope_0_1_xxlong", "slope_m1_0_xxlong", "slope_2_3_xlong", "slope_3_2_xlong",
	"slope_m2_m3_xlong", "slope_m3_m2_xlong",
	"lean_curve_small_l_b1", "lean_curve_small_r_b1", "lean_curve_medium_l_b1", "lean_curve_medium_r_b1", "lean_curve_large_l_b1", "lean_curve_large_r_b1",
	"lean_curve_small_l_b2", "lean_curve_small_r_b2", "lean_curve_medium_l_b2", "lean_curve_medium_r_b2", "lean_curve_large_l_b2", "lean_curve_large_r_b2"]


## The newest track pieces on the flat park: half the steps build track on
## the trapdoor coaster or on "fuzz_giant" (the launched coaster with every
## new family), mostly the newest pieces where they fit the end, with every
## check after every step. Some of them get built.
func test_the_newest_track_pieces_survive_the_fuzzer() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var base: RideDef = lib.rides["launched_coaster"]
	var giant: RideDef = RideDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			giant.set(str(prop["name"]), base.get(str(prop["name"])))
	giant.id = "fuzz_giant"
	giant.track = base.track.duplicate(true)
	(giant.track["families"] as Array).append_array(["xxlong_slope", "xlong_vertical", "overbank", "outward_bank", "long9_slope"])
	giant.track["max_height"] = 150
	lib.rides[giant.id] = giant
	var f: SimFuzzer = SimFuzzer.new(lib, "flat", SEED)
	f.focus_types = PackedStringArray(["fuzz_giant", "trapdoor_coaster"])
	f.focus_pieces = FOCUS_PIECES
	f.save_every = SAVE_EVERY
	# Two tracks to go on from, built as recorded steps in two rows cleared
	# of trees: the trapdoor coaster up its chain to a level end at 41 m
	# (3 + 12 + 8 + 8 + 8 + 2), and the giant on the gentle climb.
	for row: Array in [[6, "trapdoor_coaster", ["straight", "slope_0_1:lift", "slope_1_2:lift", "slope_2_2:lift", "slope_2_2:lift", "slope_2_1:lift", "slope_1_0:lift"]],
			[16, "fuzz_giant", ["straight", "slope_0_1"]]]:
		var y: int = int(row[0])
		var trees: PackedInt32Array = PackedInt32Array()
		for ty: int in range(y - 2, y + 3):
			for tx: int in SimFuzzer.MAP:
				for e: Dictionary in f.park.world.elements_at(Vector2i(tx, ty)):
					if int(e["kind"]) == World.EL_SCENERY and not trees.has(int(e["id"])):
						trees.append(int(e["id"]))
		for sid: int in trees:
			f.apply_op({"cmd": WorldArea.scenery_remove(sid), "now": false})
		f.apply_op({"cmd": TrackArea.track_start(str(row[1]), 2, y, f.park.world.tile_low(Vector2i(2, y)), 1, 4), "now": false})
		var rid: int = 0
		for id: int in f.park.rides.ids:
			var r: Ride = f.park.rides.ride(id)
			if r != null and r.def != null and r.def.id == str(row[1]):
				rid = id
		assert_true(rid > 0, "%s: station" % row[1])
		for item: String in row[2]:
			var parts: PackedStringArray = item.split(":")
			f.apply_op({"cmd": TrackArea.track_build(rid, true, parts[0], parts[1] if parts.size() > 1 else "", 0), "now": false})
	assert_true(f.failure.is_empty(), "the two tracks: %s" % str(f.failure))
	f.run(FOCUS_STEPS)
	if not f.failure.is_empty():
		var small: Array = SimFuzzer.shrink(lib, "flat", SEED, f.ops, str(f.failure["check"]), 30, SAVE_EVERY)
		print(SimFuzzer.as_test("flat", SEED, small, f.failure, SAVE_EVERY))
	print("    newest pieces: %s" % JSON.stringify(f.stats))
	assert_true(f.failure.is_empty(), "newest pieces: %s" % str(f.failure))
	assert_true(int(f.stats.get("focus_built", 0)) >= 3, "some of the newest pieces built: %s" % JSON.stringify(f.stats))
