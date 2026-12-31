# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The tutorial's finger never points at a button that is off, in any of the
## steps. In the builder it points at Undo instead and the card says why.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")


class FakeScreen extends Control:
	var track_panel: UiTrackPanel
	var tool_bar: UiToolBar
	var panels: Array = []
	var layers: Array = []


var fake: FakeScreen
var tut: UiTutorial
var rig: Variant


func before_each() -> void:
	fake = FakeScreen.new()
	fake.size = Vector2(1200.0, 800.0)
	tut = UiTutorial.new()
	tut.screen = fake


func after_each() -> void:
	tut.free()
	fake.free()
	if rig != null:
		rig.free_all()
		rig = null


## A target as resolve() gives it for a button. The test tree is not on
## screen, so this does not go through _control's on-screen check.
func _at(b: UiButton) -> Dictionary:
	var r: Rect2 = b.get_global_rect()
	return {"kind": "control", "gesture": "tap", "control": b, "rect": r, "from": r.get_center(), "to": r.get_center()}


func _button(at: Vector2, off: bool) -> UiButton:
	var b: UiButton = UiButton.new()
	b.position = at
	b.size = Vector2(120.0, 56.0)
	b.disabled = off
	fake.add_child(b)
	return b


func test_no_step_points_at_a_button_that_is_off() -> void:
	var off: UiButton = _button(Vector2(100.0, 100.0), true)
	var on: UiButton = _button(Vector2(400.0, 100.0), false)
	assert_eq(Tutorial.count(), Tutorial.STEPS.size())
	for i: int in Tutorial.count():
		var step: Dictionary = Tutorial.STEPS[i]
		for part: Dictionary in step["parts"]:
			# Every word finds a button, and every button is off.
			var all_off: Dictionary = tut._find_target(part, func(_w: String) -> Dictionary: return _at(off))
			assert_false(UiTutorial.is_dead(all_off), "step %d (%s), part %s points at a button that is off" % [i + 1, step["id"], part["text"]])
			# The first word's button is off, a later one is on: the later one.
			var words: Array = part["targets"]
			var first: String = str(words[0])
			var mixed: Dictionary = tut._find_target(part, func(w: String) -> Dictionary: return _at(off if w == first else on))
			assert_false(UiTutorial.is_dead(mixed), "step %d (%s): %s" % [i + 1, step["id"], str(mixed)])
			if words.size() > 1:
				assert_true(mixed.get("control") == on, "step %d (%s): the next word's button that is on: %s, word %s" % [i + 1, step["id"], str(mixed), tut.target_word])


func test_in_the_builder_a_refused_piece_points_at_undo_with_the_reason() -> void:
	rig = Rig.new()
	var def: RideDef = rig.park.add_ride_def("steel_coaster", Vector2i(1, 1), "tracked")
	def.name = "Steel coaster"
	rig.host.start_track("steel_coaster")
	tut.tools = rig.host
	var panel: UiTrackPanel = UiTrackPanel.new()
	fake.add_child(panel)
	fake.track_panel = panel
	var build: UiButton = _button(Vector2(900.0, 650.0), true)
	build.reason = "Not your land. Buy it with the Land tool."
	var undo: UiButton = _button(Vector2(760.0, 650.0), false)
	panel.controls[&"build"] = build
	panel.controls[&"undo"] = undo
	var part: Dictionary = {"text": "Down to the ground", "targets": ["track:build"]}
	var found: Dictionary = tut._find_target(part, func(_w: String) -> Dictionary: return _at(build))
	assert_true(found.get("control") == undo, "points at Undo: %s" % str(found))
	assert_eq(tut.target_word, "undo")
	assert_false(tut._blocked.is_empty(), "the card has the reason")
	assert_false(tut._blocked.contains(". "), "one sentence: %s" % tut._blocked)
	# Nothing to undo: no finger on either.
	undo.disabled = true
	var none: Dictionary = tut._find_target(part, func(_w: String) -> Dictionary: return _at(build))
	assert_false(UiTutorial.is_dead(none))
	assert_false(none.get("control") == build)


func test_the_last_card_reads_the_goal_from_the_scenario() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 7)
	park.scenario.start(park, lib.scenario(Tutorial.SCENARIO_ID))
	var goal: int = int(lib.scenario(Tutorial.SCENARIO_ID).objective.get("target", 0))
	assert_true(goal > 0)
	assert_eq(UiTutorial.goal_guests(park), goal)
	tut.park = park
	tut.tutorial = Tutorial.new()
	tut._fill_card({}, true)
	assert_true(tut._body.text.contains("Have %d guests" % goal), tut._body.text)


func test_the_win_card_waits_while_the_tutorial_cards_show() -> void:
	tut.tutorial = Tutorial.new()
	tut.visible = true
	assert_true(tut.holds_end_card(), "cards still show")
	tut.tutorial.end()
	assert_false(tut.holds_end_card(), "skipped or done: the win card may show")
