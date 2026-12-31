# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The trapdoor (family "tilt", piece tilt_drop) as a builder element: the
## trapdoor coaster offers it, the builder levels the end and places it, the
## vertical drop goes on below it, and the element is off, with its words,
## where the rules say no. No other type shows it.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TYPE: String = "trapdoor_coaster"


func _item(p: Park, id: int, at_front: bool) -> Dictionary:
	for item: Dictionary in TrackBuilder.options(p, id, at_front)["elements"]:
		if str(item["id"]) == "tilt":
			return item
	return {}


## Station at (24, 40) heading east, on the ground. Up the chain: 3 m, 12 m,
## four steep pieces of 8 m and 8 m to gentle, 55 m, still climbing. The
## element first levels the end (gentle to flat, 2 m, 57 m), then places the
## trapdoor, whose end is 12 m straight down the hinge's tile edge (45 m),
## heading on east. Below it the bend from vertical to steep (16 m) ends at
## 29 m.
func test_the_trapdoor_coaster_places_it_and_drops_on() -> void:
	var p: Park = Fx.park(96, 0)
	var ids: Array = ["straight", "slope_0_1:lift", "slope_1_2:lift"]
	ids.append_array(Fx.times("slope_2_2:lift", 4))
	ids.append("slope_2_1:lift")
	var r: Ride = Fx.layout(p, 24, 40, 0, ids, false, true, TYPE)
	assert_not_null(r, "the lift")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(int(t.end_state(true)["z"]), 55, "3 + 12 + 4 x 8 + 8")
	var item: Dictionary = _item(p, r.id, true)
	assert_eq(str(item.get("state", "")), "ok", "offered at the front end: %s" % str(item))
	assert_eq(str(item.get("name", "")), "Trapdoor")
	var back: Dictionary = _item(p, r.id, false)
	assert_eq(str(back.get("state", "")), "back_end", "off at the back end: %s" % str(back))
	assert_false(str(back.get("text", "")).is_empty(), "with words")
	assert_eq(Fx.build(p, r.id, 0, 0, 0, "medium", "tilt"), "slope_1_0", "levels the end first")
	assert_eq(int(t.end_state(true)["z"]), 57)
	assert_eq(Fx.build(p, r.id, 0, 0, 0, "medium", "tilt"), "tilt_drop", "then the trapdoor")
	assert_true(t.has_tilt(), "the ride has it")
	var e: Dictionary = t.end_state(true)
	assert_eq([int(e["z"]), int(e["slope"]), int(e["bank"]), int(e["dir"])], [45, -3, 0, 1], "12 m down, pointing down, heading east")
	assert_eq(TrackCloser.walled(p, r), "vertical", "no way home before the drop levels out")
	assert_eq(Fx.build(p, r.id, 0, -2, 0, "medium"), "slope_m3_m2", "the drop goes on below it")
	assert_eq(int(t.end_state(true)["z"]), 29, "45 - 16")
	var again: Dictionary = _item(p, r.id, true)
	assert_eq(str(again.get("state", "")), "one_tilt", "one a ride: %s" % str(again))
	assert_false(str(again.get("text", "")).is_empty(), "with words")
	# Level again lower down (29 - 12 - 3 = 14 m, steep to gentle down is the
	# 12 m climbing piece run backwards): a second one is refused.
	for piece: String in ["slope_m2_m1", "slope_m1_0"]:
		var res: CommandResult = p.execute(TrackArea.track_build(r.id, true, piece))
		assert_true(res.ok, "%s: %s" % [piece, res.error])
	assert_eq(int(t.end_state(true)["z"]), 14)
	assert_eq(p.execute(TrackArea.track_build(r.id, true, "tilt_drop")).error, "one_tilt", "a second one is refused")


## A train too long to stand on a trapdoor turns the element off, with words.
func test_a_train_too_long_turns_it_off() -> void:
	var long: RideDef = RideDef.new()
	long.track = {"cars_max": 7}
	var t: TrackRide = TrackRide.new()
	t.def = long
	var off: Array = TrackBuilder._tilt_off(t, true)
	assert_eq(off.size(), 2, str(off))
	if off.size() == 2:
		assert_eq(str(off[0]), "train_long")
		assert_false(str(off[1]).is_empty(), "with words")


## Only a type that lists the family shows the element: every other tracked
## type has it hidden, and a launched coaster's element list leaves it out.
func test_no_other_type_shows_it() -> void:
	var p: Park = Fx.park(64, 0)
	var ids: Array = Fx.library().rides.keys()
	ids.sort()
	var shown: PackedStringArray = PackedStringArray()
	for id: Variant in ids:
		var d: RideDef = Fx.library().ride(str(id))
		if d == null or d.kind != "tracked":
			continue
		var families: Variant = d.track.get("families")
		if families is Array and (families as Array).has("tilt"):
			shown.append(str(id))
			continue
		assert_eq(TrackBuilder.family_state(p, d, "tilt"), "hidden", str(id))
	assert_true(shown.has(TYPE), "the trapdoor coaster lists it: %s" % ", ".join(shown))
	var other: int = Fx.start(p, 4, 30, 0, 1, 6, "launched_coaster")
	assert_true(other > 0, "station")
	if other == 0:
		return
	assert_true(_item(p, other, true).is_empty(), "not in the launched coaster's list")
	assert_eq(TrackBuilder.choose(p, Fx.library().ride("launched_coaster"), 0, 0, {"element": "tilt"}), "", "nor built for it")
