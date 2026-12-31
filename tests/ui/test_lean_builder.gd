# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The leaning curve in the builder: the strip says "Too sharp" with the
## leaning curve that takes it, the orange button offers it (above the stall
## words), a held Build that stops says why, and the picker lists it.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var rig: Variant
var host: ToolHost
var track: TrackTool
var panel: UiTrackPanel
var park: Park
var ride: Ride
var said: Array[String] = []


func after_each() -> void:
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	Probe.reset()
	UiScale.k = 1.0


## The looping coaster after a 11 m drop (the track agent's fixture), with the
## flat medium curve on the ghost: the train comes to it too fast. chain false
## leaves the climb with no chain, where the train stops as built.
func _open(chain: bool, turn: int = 1) -> void:
	park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3, chain) + ["straight"]
	ride = Fx.layout(park, 20, 40, 0, ids, false)
	assert_not_null(ride, "built")
	rig = Rig.new(park)
	host = rig.host
	host.edit_track(ride.id)
	track = host.track
	track.search_at_once = true
	var device: Array = Probe.DEVICES[0]
	Probe.use(device)
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.hint.connect(func(text: String) -> void: said.append(text))
	track.select("turn", turn)
	if turn != 0:
		track.select("size", "medium")
		track.select("bank", 0)
	panel.refresh()


func test_the_strip_says_too_sharp_and_the_orange_button_offers_the_leaning_curve() -> void:
	_open(true)
	var hint: Dictionary = track.lean_hint()
	assert_true(bool(hint.get("cures", false)), "the fixture needs a cure: %s" % hint)
	var strip_text: String = panel.strip.label
	assert_true(strip_text.begins_with("Too sharp at "), strip_text)
	assert_eq(panel.strip.icon, &"warn", "with the warning icon")
	var context: UiButton = panel.controls[&"context"]
	assert_true(context.visible)
	assert_eq(context.look, UiButton.Look.PRIMARY, "the one orange button")
	assert_eq(context.label, "Use a leaning curve, $17 more")
	context.pressed.emit()
	assert_eq(str(track._ghost_cmd.get("piece", "")), "lean_curve_medium_r_b2", "the ghost leans")
	assert_true(panel.lean_cure().is_empty(), "no offer once the ghost leans")
	assert_ne(context.label, "Use a leaning curve, $17 more")
	assert_true(track.build())
	assert_eq(ride.track.segments[ride.track.front_count].piece, "lean_curve_medium_r_b2", "the next Build built it")


func test_the_leaning_curve_stands_above_the_stall_words() -> void:
	_open(false)
	assert_true(["lift_climb", "stall_repair", "close", ""].has(track.context_action()), track.context_action())
	assert_ne(track.context_label(), "Use a leaning curve", "the tool's own words are the stall ones")
	var hint: Dictionary = track.lean_hint()
	assert_true(bool(hint.get("lifted", false)), "guessed with the chain")
	assert_true(bool(hint.get("cures", false)), str(hint))
	var context: UiButton = panel.controls[&"context"]
	assert_true(context.label.begins_with("Use a leaning curve"), context.label)
	assert_true(panel.strip.label.begins_with("Too sharp at "), "the stall words do not hide it: %s" % panel.strip.label)


func test_a_straight_shows_the_usual_button_and_strip() -> void:
	_open(true, 0)
	assert_true(track.lean_hint().is_empty())
	assert_true(panel.lean_cure().is_empty())
	assert_false(panel.strip.label.begins_with("Too sharp"), panel.strip.label)
	assert_eq(panel.context_text(), track.context_label())


func test_with_money_off_the_button_has_no_price() -> void:
	_open(true)
	park.finance.enabled = false
	track.refresh()
	panel.refresh()
	assert_eq(panel.controls[&"context"].label, "Use a leaning curve")


func test_a_held_build_that_stops_before_the_rough_piece_says_why() -> void:
	_open(true)
	var build: UiButton = panel.controls[&"build"]
	build.repeat_count = 2
	var before: int = ride.track.segments.size()
	panel._build(build)
	assert_eq(ride.track.segments.size(), before, "nothing was built")
	assert_eq(said.size(), 1, "it says why at once")
	assert_true(said[0].begins_with("Too sharp at "), said[0])
	# A tap still builds the rough piece.
	build.repeat_count = 0
	panel._build(build)
	assert_eq(ride.track.segments.size(), before + 1, "a tap builds it")


func test_the_picker_lists_the_leaning_curve_with_its_own_icon() -> void:
	_open(true, 0)
	panel.toggle_elements()
	assert_true(panel.has_tray())
	var tile: UiButton = null
	for b: UiButton in Probe.buttons(panel._tray):
		if b.label == "Leaning curve":
			tile = b
	assert_not_null(tile, "a Leaning curve tile")
	if tile == null:
		return
	assert_eq(tile.icon, &"lean_curve")
	assert_true(UiIcons.NAMES.has("lean_curve"), "the icon is drawn")
	assert_false(tile.disabled)
	tile.pressed.emit()
	assert_eq(str(track.selection.get("element", "")), "lean_curve")
	assert_true(str(track._ghost_cmd.get("piece", "")).begins_with("lean_curve_"), str(track._ghost_cmd.get("piece", "")))
