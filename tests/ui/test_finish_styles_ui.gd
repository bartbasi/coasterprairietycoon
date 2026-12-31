# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The finish styles on the builder screen: what each style is in a few words
## under the chips, the strip and the buttons while a slow style is looked for,
## the words when a style found no room, and "Another one" going off when there
## is no other one. On the cover screen, the phone and the open Fold5, at normal
## and at double text.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

const COVER: Array = ["cover", Vector2i(2316, 904), 2.6, 1]


## A finisher that takes a number of steps and then gives the route it is told.
class Slow extends TrackFinisher:
	static var steps: PackedStringArray = PackedStringArray()
	static var steps_needed: int = 0
	static var plain_now: bool = false
	static var no_more_from: int = 99
	var steps_done: int = 0

	func step(_budget: int = STEP) -> bool:
		steps_done += 1
		if steps_done <= steps_needed:
			return false
		route = steps
		take_off = 0
		plain = plain_now
		guess = {"passes": true, "suits": 80}
		adds = {}
		if variant >= no_more_from:
			route = PackedStringArray()
			no_more = true
			why = "no_more"
		done = true
		return true

	func command() -> Dictionary:
		if route.is_empty():
			return {}
		return TrackBuilder.route_command(_park, _ride_id, route)


var rig: Variant
var panel: UiTrackPanel
var track: TrackTool


func after_each() -> void:
	ToolText.styles_stand_in = []
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	Probe.reset()
	UiScale.k = 1.0


func _open(device: Array, text: float) -> void:
	ToolText.styles_stand_in = [0, 1, 2]
	Slow.steps_needed = 0
	Slow.plain_now = false
	Slow.no_more_from = 99
	var park: Park = Fx.park(96)
	park.finance.add(park, "L01", 100000000)
	var ride_id: int = Fx.start(park, 20, 30, 0, 1, 3)
	for i: int in 5:
		assert_true(park.execute(TrackArea.track_build(ride_id, true, "straight")).ok)
	Slow.steps = TrackCloser.new(park, ride_id, false).run_all()
	rig = Rig.new(park)
	var host: ToolHost = rig.host
	host.edit_track(ride_id)
	track = host.track
	host.now_override = 100000
	track.finisher_factory = func(p: Park, id: int, style: int, variant: int) -> TrackFinisher: return Slow.new(p, id, style, variant)
	Probe.use(device)
	UiScale.text_scale = text
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.refresh()


func _look() -> void:
	var guard: int = 0
	while track.is_searching() and guard < 100:
		track.frame(0)
		guard += 1
	panel.refresh()


func _width(text: String, bold: bool) -> float:
	var font: Font = UiFont.bold() if bold else UiFont.regular()
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(14.0 if bold else 12.0)).x


func _each(body: Callable) -> void:
	for device: Array in [COVER, Probe.DEVICES[0], Probe.DEVICES[1]]:
		for text: float in [1.0, 2.0]:
			_open(device, text)
			body.call("%s at %d%%" % [device[0], roundi(text * 100.0)])
			after_each()


func test_the_words_under_the_chips_say_what_the_finish_is_worth_and_fit_the_card() -> void:
	_each(func(tag: String) -> void:
		(panel.controls[&"context"] as UiButton).pressed.emit()
		_look()
		var asked: PackedStringArray = PackedStringArray()
		for k: int in 3:
			panel.finish_chips[k].pressed.emit()
			_look()
			assert_true(panel.finish_words.visible, tag)
			var facts: Dictionary = track.finish_state()["facts"]
			var shown: int = int(track.finish_state()["shown_style"])
			if shown == k and facts.has(k):
				# The facts of the finish on show: pieces, price, how exciting.
				asked.append(panel._facts_line(facts[k] as Dictionary, facts.get(0, {}) as Dictionary if k != 0 else {}))
				assert_true(panel.finish_words.text.begins_with(asked[k]), "%s: %s" % [tag, panel.finish_words.text])
				if int(facts[k]["excitement"]) >= 0:
					assert_true(panel.finish_words.text.contains("Excitement"), "%s: how exciting: %s" % [tag, panel.finish_words.text])
				if int(facts[k]["excitement"]) >= 0:
					assert_false(panel.finish_words.text.split("\n")[0].contains("goes "), "%s: the facts, not the sentence about the style" % tag)
			else:
				asked.append(panel.finish_words.text)
			var rect: Rect2 = Rect2(panel.finish_words.position, panel.finish_words.size)
			assert_true(Rect2(panel.finish_back.position, panel.finish_back.size).encloses(rect), "%s: the words are inside the card" % tag)
			var needed: float = UiFont.regular().get_multiline_string_size(asked[k], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, UiScale.sp(12.0)).y
			assert_true(rect.size.y >= needed - 0.5, "%s: room for every line of the words" % tag)
			for chip: UiButton in panel.finish_chips:
				assert_false(rect.intersects(Rect2(chip.position, chip.size)), "%s: the words are clear of the chips" % tag)
			assert_false(rect.intersects(Rect2(panel.finish_another.position, panel.finish_another.size)) and panel.finish_another.visible, "%s: and of Another one" % tag))


func test_while_a_slow_style_is_looked_for_the_screen_says_so_and_build_waits() -> void:
	_each(func(tag: String) -> void:
		(panel.controls[&"context"] as UiButton).pressed.emit()
		_look()
		Slow.steps_needed = 5
		panel.finish_chips[1].pressed.emit()
		assert_true(track.is_searching(), tag)
		assert_true(panel.finish_chips[1].active, "%s: the chip asked for is marked at once" % tag)
		assert_eq(panel.strip.label, "Looking for a gentle finish...", tag)
		assert_true(panel.strip.sub_label.begins_with("Gentle goes on calmly."), "%s: %s" % [tag, panel.strip.sub_label])
		assert_true(_width(panel.strip.sub_label, false) <= panel.strip.size.x - UiScale.dp(70.0) + 0.5, "%s: it fits" % tag)
		assert_eq(panel.strip.icon, &"info", tag)
		var build: UiButton = panel.controls[&"build"] as UiButton
		assert_true(build.disabled, "%s: Build waits" % tag)
		assert_eq(build.label, "Build", tag)
		var context: UiButton = panel.controls[&"context"] as UiButton
		assert_eq(context.label, "Cancel", tag)
		assert_false(context.disabled, tag)
		# Another one is drawn off while it looks, and a tap on it does nothing.
		assert_true(panel.finish_another.visible and panel.finish_another.disabled, "%s: Another one is off while it looks" % tag)
		var asked: int = track.finish_variant
		track.another_finish()
		assert_eq(track.finish_variant, asked, "%s: and does nothing" % tag)
		for chip: UiButton in panel.finish_chips:
			assert_false(chip.disabled, "%s: a chip works while it looks" % tag)
		# Wild in the middle of it, then Cancel.
		panel.finish_chips[2].pressed.emit()
		assert_eq(panel.strip.label, "Looking for a wild finish...", tag)
		assert_true(panel.finish_chips[2].active and not panel.finish_chips[1].active, tag)
		assert_true((panel.controls[&"build"] as UiButton).disabled, tag)
		context.pressed.emit()
		assert_true(track.is_searching(), "%s: Cancel under the same finger is ignored" % tag)
		rig.host.now_override += 1000
		context.pressed.emit()
		assert_false(track.is_searching(), tag)
		assert_false(panel.finish_back.visible, "%s: the chips go" % tag)
		assert_false(track.finish_state()["found"], tag))


func test_a_style_with_no_room_keeps_its_chip_and_the_words_say_the_simple_one_shows() -> void:
	_each(func(tag: String) -> void:
		(panel.controls[&"context"] as UiButton).pressed.emit()
		_look()
		Slow.plain_now = true
		panel.finish_chips[2].pressed.emit()
		_look()
		assert_true(panel.finish_chips[2].active, "%s: the chip the player tapped stays marked" % tag)
		assert_false(panel.finish_chips[0].active, tag)
		# The chip is greyed (the search found none), so its description goes and
		# only the reason stays, and "You get the simple one." when it fits the line.
		assert_true(panel.finish_chips[2].barred, "%s: greyed" % tag)
		assert_true(panel.finish_words.text.begins_with("Wild: No wild finish here."), "%s: the words under it are honest: %s" % [tag, panel.finish_words.text])
		assert_false(panel.finish_words.text.contains("goes on fast"), "%s: no description of a style that is not laid" % tag)
		panel._finish_row_w = 5000.0
		assert_true(panel._finish_text(track.finish_state()).contains("You get the simple one."), "%s: and what the player gets, when it fits" % tag)
		panel._finish_row_w = 10.0
		assert_false(panel._finish_text(track.finish_state()).contains("You get the simple one."), "%s: left out when it does not" % tag)
		var line: String = panel.strip.sub_label
		assert_true(line.begins_with("No wild"), "%s: %s" % [tag, line])
		assert_false(line.to_lower().contains("room"), "%s: the game does not say why: %s" % [tag, line])
		assert_true(line.contains("This is the simple one.") or line.ends_with("Simple's."), "%s: it says it is the simple one: %s" % [tag, line])
		assert_false(line.contains("..."), tag)
		assert_true(_width(line, false) <= panel.strip.size.x - UiScale.dp(70.0) + 0.5, "%s: it fits: %s" % [tag, line])
		assert_false(panel.finish_another.visible, "%s: no other one of a fallback" % tag)
		assert_false((panel.controls[&"build"] as UiButton).disabled, "%s: Build works" % tag)
		assert_false((panel.controls[&"build"] as UiButton).label.to_lower().contains("wild"), tag))


func test_another_one_goes_off_when_there_is_no_other_one() -> void:
	_each(func(tag: String) -> void:
		(panel.controls[&"context"] as UiButton).pressed.emit()
		_look()
		panel.finish_chips[1].pressed.emit()
		_look()
		assert_true(panel.finish_another.visible, tag)
		assert_false(panel.finish_another.disabled, tag)
		Slow.no_more_from = 1
		panel.finish_another.pressed.emit()
		_look()
		assert_true(panel.finish_another.visible, "%s: still there" % tag)
		assert_true(panel.finish_another.disabled, "%s: but off" % tag)
		assert_eq(panel.finish_another.reason, "No other one found.", tag)
		assert_true(panel.strip.sub_label.begins_with("No other one found."), "%s: %s" % [tag, panel.strip.sub_label])
		assert_false((panel.controls[&"build"] as UiButton).disabled, "%s: Build still works on the finish shown" % tag)
		assert_true(panel.finish_chips[1].active, "%s: Gentle is still the one marked" % tag)
		# Another style has its own list.
		Slow.no_more_from = 99
		panel.finish_chips[2].pressed.emit()
		_look()
		assert_false(panel.finish_another.disabled, "%s: Wild has others" % tag))
