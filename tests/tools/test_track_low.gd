# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A drop that would leave no room to level out above the ground is told
## before it is built, and a held Build stops before it (UX 4.9, 4.12).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = Fx.park(64, 24)
	park.world.underground = false
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func _climb() -> int:
	var id: int = Fx.start(park, 30, 50, park.world.tile_top(Vector2i(30, 50)), 0)
	assert_true(id > 0)
	# Up 20 m on the lift, as the finger built it on Clover Meadow.
	for item: String in ["straight", "slope_0_1_long", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0_long"]:
		var r: CommandResult = park.execute(TrackArea.track_build(id, true, item, "lift" if item.begins_with("slope") else ""))
		assert_true(r.ok, "%s: %s" % [item, r.error])
	return id


func test_a_steep_drop_that_ends_too_low_is_warned_and_stops_the_hold() -> void:
	var id: int = _climb()
	host.edit_track(id)
	var track: TrackTool = host.track
	track.select("slope", -2)
	var seen: bool = false
	for i: int in 8:
		if str(track.readout()["warning"]) == TrackTool.TOO_LOW:
			seen = true
			break
		assert_true(track.can_repeat(), "the hold goes on while there is room: %s" % track.readout()["line1"])
		assert_true(track.build())
	assert_true(seen, "the low drop is told before it is built")
	assert_false(track.can_repeat(), "a held Build stops before it")
	assert_true(bool(track.readout()["ok"]), "a warning, not a refusal: Build still builds it")
	track.select("slope", 0)
	assert_ne(str(track.readout()["warning"]), TrackTool.TOO_LOW, "Flat now levels out: no warning")


func test_with_underground_building_there_is_no_warning() -> void:
	var id: int = _climb()
	park.world.underground = true
	host.edit_track(id)
	var track: TrackTool = host.track
	track.select("slope", -2)
	for i: int in 6:
		assert_ne(str(track.readout()["warning"]), TrackTool.TOO_LOW)
		if not track.build():
			break


func test_the_drop_back_to_flat_is_counted_from_the_pieces() -> void:
	assert_eq(TrackTool.level_out_drop(0), 0)
	assert_true(TrackTool.level_out_drop(-1) > 0)
	assert_true(TrackTool.level_out_drop(-2) > TrackTool.level_out_drop(-1))
	assert_true(TrackTool.level_out_drop(-1, true) > TrackTool.level_out_drop(-1), "the long slope change drops more")
