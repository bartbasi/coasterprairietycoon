# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Fill for me: the same show for the same track and pads, only valid cues, in
## the cash, using the pads, ending on a finale, and sent with the existing
## commands.

const Fixture = preload("res://tests/ui/show_fixture.gd")


func _ids(park: Park) -> PackedInt32Array:
	return Fireworks.pad_ids(park)


func test_every_track_gives_a_valid_show() -> void:
	var park: Park = Fixture.park(3)
	assert_eq(_ids(park).size(), 3, "three pads for the test")
	for id: String in park.defs.show_track_ids():
		var track: ShowTrackDef = park.defs.show_track(id)
		var cues: Array[Dictionary] = UiShowFill.make(park, track, _ids(park), -1)
		assert_false(cues.is_empty(), "%s has cues" % id)
		assert_true(cues.size() <= Fireworks.MAX_CUES, "%s stays under the cue cap" % id)
		var last: int = 0
		for c: Dictionary in cues:
			assert_true(int(c["ms"]) >= 0 and int(c["ms"]) < track.length_s * 1000, "%s: ms in range" % id)
			assert_true(Fireworks.effect_allows(str(c["effect"]), str(c["height"])), "%s: %s at %s" % [id, str(c["effect"]), str(c["height"])])
			assert_true(_ids(park).has(int(c["pad"])), "%s: a real pad" % id)
			assert_true(int(c["ms"]) >= last, "%s: in time order" % id)
			last = int(c["ms"])
		assert_true(last >= track.length_s * 1000 * 0.85, "%s: the finale is near the end" % id)


func test_same_result_twice() -> void:
	var a: Park = Fixture.park(3)
	var b: Park = Fixture.park(3, 99)
	var track: ShowTrackDef = a.defs.show_track(a.defs.show_track_ids()[1])
	var one: Array[Dictionary] = UiShowFill.make(a, track, _ids(a), 100000)
	var two: Array[Dictionary] = UiShowFill.make(a, track, _ids(a), 100000)
	assert_eq(one, two)
	var other: Array[Dictionary] = UiShowFill.make(b, track, _ids(b), 100000)
	assert_eq(one.size(), other.size(), "the park seed does not change it")


func test_uses_every_pad_and_a_varied_look() -> void:
	var park: Park = Fixture.park(3)
	var track: ShowTrackDef = park.defs.show_track(park.defs.show_track_ids()[2])
	var cues: Array[Dictionary] = UiShowFill.make(park, track, _ids(park), -1)
	var pads: Dictionary[int, bool] = {}
	var effects: Dictionary[String, bool] = {}
	var colors: Dictionary[String, bool] = {}
	for c: Dictionary in cues:
		pads[int(c["pad"])] = true
		effects[str(c["effect"])] = true
		colors[str(c["color"])] = true
	assert_eq(pads.size(), 3, "every pad fires")
	assert_true(effects.size() >= 4, "several effects")
	assert_true(colors.size() >= 4, "several colors")


func test_stays_inside_the_cash() -> void:
	var park: Park = Fixture.park(2)
	var track: ShowTrackDef = park.defs.show_track(park.defs.show_track_ids()[3])
	var rich: Array[Dictionary] = UiShowFill.make(park, track, _ids(park), -1)
	var rich_cost: int = UiShowFill.cost_of(park, rich)
	for budget: int in [rich_cost / 2, rich_cost / 5, 5000]:
		var cues: Array[Dictionary] = UiShowFill.make(park, track, _ids(park), budget)
		assert_true(UiShowFill.cost_of(park, cues) <= budget, "a budget of %d is kept" % budget)
		assert_false(cues.is_empty(), "a small budget still buys something")
	assert_true(UiShowFill.make(park, track, _ids(park), 1).is_empty(), "one cent buys nothing")


func test_no_pads_no_show() -> void:
	var park: Park = Fixture.park(0)
	var track: ShowTrackDef = park.defs.show_track(park.defs.show_track_ids()[0])
	assert_true(UiShowFill.make(park, track, PackedInt32Array(), -1).is_empty())


func test_the_park_accepts_the_cues() -> void:
	var park: Park = Fixture.park(3)
	var track: ShowTrackDef = park.defs.show_track(park.defs.show_track_ids()[0])
	var added: CommandResult = park.execute(FireworksArea.show_add("Test", track.id))
	assert_true(added.ok)
	var slot: int = int(added.data["slot"])
	var cues: Array[Dictionary] = UiShowFill.make(park, track, _ids(park), UiShowFill.budget_for(park))
	var result: CommandResult = park.execute(FireworksArea.cue_add(slot, cues))
	assert_true(result.ok, "the park took the cues: %s" % result.error)
	assert_eq(park.day_night.fireworks.show_at(slot).cues.size(), cues.size())


func test_budget_for_is_inside_cash() -> void:
	var park: Park = Fixture.park(1)
	var budget: int = UiShowFill.budget_for(park)
	if park.finance.enabled:
		assert_true(budget <= park.finance.cash and budget > 0)
	else:
		assert_eq(budget, -1)
