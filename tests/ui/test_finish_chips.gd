# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Finish it for me chips in the builder: Simple, Gentle and Wild with a
## picture and a word each, Simple marked first, Another one for Gentle and Wild
## only. Every target is 48 dp or more, inside the safe area and clear of the
## other controls, on the phone, the open Fold5 and the window, at normal and
## at double text.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

## The real finisher that notes the style it was asked for, so a chip test can
## say the route behind the chip is the style's (search_at_once would skip it).
class Spy extends TrackFinisher:
	static var asked: Array[int] = []

	func _init(park_in: Park, id_in: int, wanted: int = Style.SIMPLE, which: int = 0) -> void:
		super._init(park_in, id_in, wanted, which)
		asked.append(wanted)


var rig: Variant
var host: ToolHost
var track: TrackTool
var panel: UiTrackPanel
var park: Park
var ride_id: int = 0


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


func _open(device: Array, text: float, styles: Array[int] = [0, 1, 2]) -> void:
	ToolText.styles_stand_in = styles
	park = Fx.park(96)
	park.finance.add(park, "L01", 100000000)
	ride_id = Fx.start(park, 20, 30, 0, 1, 3)
	for i: int in 5:
		assert_true(park.execute(TrackArea.track_build(ride_id, true, "straight")).ok)
	rig = Rig.new(park)
	host = rig.host
	host.edit_track(ride_id)
	track = host.track
	track.search_at_once = true
	Probe.use(device)
	UiScale.text_scale = text
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.refresh()


func _rect(c: Control) -> Rect2:
	return Rect2(c.position, c.size)


func test_the_chips_show_after_the_tap_with_simple_first_and_marked() -> void:
	_open(Probe.DEVICES[1], 1.0)
	assert_false(panel.finish_back.visible, "nothing before the tap")
	var context: UiButton = panel.controls[&"context"]
	assert_eq(context.label, "Finish it for me")
	context.pressed.emit()
	assert_true(panel.finish_back.visible)
	assert_eq(panel.finish_chips.size(), 3)
	var names: Array[String] = []
	for chip: UiButton in panel.finish_chips:
		assert_true(chip.visible)
		assert_ne(chip.icon, &"", "a picture")
		names.append(chip.label)
	assert_eq(names, ["Simple", "Gentle", "Wild"])
	assert_true(panel.finish_chips[0].position.x < panel.finish_chips[1].position.x and panel.finish_chips[1].position.x < panel.finish_chips[2].position.x)
	assert_true(panel.finish_chips[0].active, "Simple is on")
	assert_false(panel.finish_chips[1].active)
	assert_false(panel.finish_another.visible, "Simple has no other one")


func test_cancel_is_quiet_only_build_is_orange_and_the_strip_is_left_aligned() -> void:
	_open(Probe.DEVICES[1], 1.0)
	var context: UiButton = panel.controls[&"context"]
	assert_eq(context.look, UiButton.Look.PRIMARY, "Finish it for me is the orange one before the tap")
	assert_true(panel.strip.sub_left, "both lines of the strip start at the left")
	context.pressed.emit()
	assert_eq(context.label, "Cancel")
	assert_eq(context.look, UiButton.Look.NORMAL, "quiet")
	assert_eq(panel.controls[&"build"].look, UiButton.Look.PRIMARY)
	var orange: int = 0
	for key: StringName in panel.controls:
		var b: UiButton = panel.controls[key]
		if b.visible and b.look == UiButton.Look.PRIMARY:
			orange += 1
	assert_eq(orange, 1, "only Build is orange")


func test_on_the_tall_screen_the_chips_stand_at_the_bottom_and_the_view_gets_the_room() -> void:
	_open(Probe.DEVICES[1], 1.0)
	var before: Rect2 = panel.free_view()
	(panel.controls[&"context"] as UiButton).pressed.emit()
	var safe: Rect2 = Probe.safe(Probe.DEVICES[1])
	var card: Rect2 = _rect(panel.finish_back)
	assert_true(safe.end.y - card.end.y < UiScale.dp(12.0), "the chips stand at the bottom: %s in %s" % [str(card), str(safe)])
	var s2: UiButton = panel.controls[&"s2"]
	assert_true(card.position.y > s2.position.y, "lower than the top of the button columns")
	var view: Rect2 = panel.free_view()
	assert_true(view.end.y <= card.position.y + 0.5)
	assert_true(view.end.y > s2.position.y, "the view reaches down past the top of the columns")
	# Another one coming and going leaves the view alone.
	panel.finish_chips[1].pressed.emit()
	assert_eq(panel.free_view(), view, "the view keeps its room whether Another one shows or not")
	assert_true(view.size.y > before.size.y * 0.5)


## With the finisher's own list, as it is now (Simple only), no card shows.
func test_with_the_real_list_no_card_shows() -> void:
	_open(Probe.DEVICES[1], 1.0)
	ToolText.styles_stand_in = []
	assert_eq(ToolText.finish_styles().size(), TrackFinisher.styles_ready().size())
	(panel.controls[&"context"] as UiButton).pressed.emit()
	if TrackFinisher.styles_ready().size() == 1:
		assert_false(panel.finish_back.visible, "no card")


## Only Simple ready: no card, no chip, the view keeps all its room, and the
## button still finds the Simple way, with Build and Cancel.
func test_with_one_style_there_is_no_card_and_the_view_keeps_its_room() -> void:
	for device: Array in [Probe.DEVICES[0], Probe.DEVICES[1], Probe.DEVICES[2]]:
		_open(device, 1.0, [0])
		var before: Rect2 = panel.free_view()
		(panel.controls[&"context"] as UiButton).pressed.emit()
		assert_true(track.finish_state()["found"], "the Simple way is found")
		assert_false(panel.finish_back.visible, "no card")
		for chip: UiButton in panel.finish_chips:
			assert_false(chip.visible, "no chip")
		assert_false(panel.finish_another.visible)
		assert_eq(panel.free_view(), before, "the view keeps the room it had")
		assert_eq((panel.controls[&"context"] as UiButton).label, "Cancel")
		assert_true((panel.controls[&"build"] as UiButton).visible, "Build is there")
		after_each()


## Two styles ready: two chips, shared room, none under 48 dp, no overlap.
func test_with_two_styles_only_those_chips_show() -> void:
	_open(Probe.DEVICES[1], 1.0, [0, 1])
	(panel.controls[&"context"] as UiButton).pressed.emit()
	assert_true(panel.finish_back.visible)
	assert_true(panel.finish_chips[0].visible)
	assert_true(panel.finish_chips[1].visible)
	assert_false(panel.finish_chips[2].visible, "Wild is not ready")
	var a: Rect2 = _rect(panel.finish_chips[0])
	var b: Rect2 = _rect(panel.finish_chips[1])
	assert_false(a.intersects(b))
	assert_true(minf(a.size.x, a.size.y) >= UiScale.dp(48.0) - 0.5)
	assert_true(minf(b.size.x, b.size.y) >= UiScale.dp(48.0) - 0.5)
	assert_true(_rect(panel.finish_back).encloses(a) and _rect(panel.finish_back).encloses(b))
	panel.finish_chips[1].pressed.emit()
	assert_eq(track.finish_state()["style"], TrackFinisher.Style.GENTLE)
	assert_true(panel.finish_another.visible, "Another one for Gentle")


func _look() -> void:
	var guard: int = 0
	while track.is_searching() and guard < 3000:
		track.frame(0)
		guard += 1
	panel.refresh()


func test_tapping_a_chip_asks_the_finisher_for_that_style() -> void:
	_open(Probe.DEVICES[1], 1.0)
	track.search_at_once = false
	Spy.asked = []
	track.finisher_factory = func(p: Park, id: int, style: int, variant: int) -> TrackFinisher: return Spy.new(p, id, style, variant)
	host.now_override = 100000
	(panel.controls[&"context"] as UiButton).pressed.emit()
	_look()
	assert_eq(Spy.asked, [TrackFinisher.Style.SIMPLE] as Array[int], "the first tap asks for Simple")
	panel.finish_chips[1].pressed.emit()
	_look()
	assert_eq(Spy.asked[Spy.asked.size() - 1], TrackFinisher.Style.GENTLE, "the Gentle chip asks for Gentle")
	panel.finish_chips[2].pressed.emit()
	_look()
	assert_eq(Spy.asked[Spy.asked.size() - 1], TrackFinisher.Style.WILD, "the Wild chip asks for Wild")
	panel.finish_chips[0].pressed.emit()
	_look()
	assert_eq(Spy.asked[Spy.asked.size() - 1], TrackFinisher.Style.SIMPLE, "Simple again")
	assert_eq(Spy.asked.size(), 4, "one finisher for each tap")


func test_tapping_a_chip_changes_the_style_and_another_one_shows_for_gentle_and_wild() -> void:
	_open(Probe.DEVICES[1], 1.0)
	(panel.controls[&"context"] as UiButton).pressed.emit()
	panel.finish_chips[2].pressed.emit()
	assert_eq(track.finish_state()["style"], TrackFinisher.Style.WILD)
	assert_true(panel.finish_chips[2].active)
	assert_false(panel.finish_chips[0].active)
	assert_true(panel.finish_another.visible)
	panel.finish_another.pressed.emit()
	assert_eq(track.finish_variant, 1)
	panel.finish_chips[1].pressed.emit()
	assert_eq(track.finish_state()["style"], TrackFinisher.Style.GENTLE)
	assert_eq(track.finish_variant, 0)
	assert_true(panel.finish_another.visible)
	panel.finish_chips[0].pressed.emit()
	assert_false(panel.finish_another.visible, "Simple again")
	# Cancel: the chips go.
	assert_true(track.cancel())
	panel.refresh()
	assert_false(panel.finish_back.visible)
	# The next tap starts at Simple whatever was chosen before.
	(panel.controls[&"context"] as UiButton).pressed.emit()
	assert_true(panel.finish_chips[0].active)


func test_every_chip_is_big_enough_inside_the_safe_area_and_clear_of_the_controls() -> void:
	for device: Array in Probe.DEVICES:
		for text: float in [1.0, 2.0]:
			_open(device, text)
			(panel.controls[&"context"] as UiButton).pressed.emit()
			panel.finish_chips[1].pressed.emit()
			var safe: Rect2 = Probe.safe(device)
			var tag: String = "%s at %d%%" % [device[0], int(text * 100.0)]
			var min_side: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
			var shown: Array[UiButton] = []
			shown.assign(panel.finish_chips)
			shown.append(panel.finish_another)
			for chip: UiButton in shown:
				assert_true(chip.visible, "%s: %s shows" % [tag, chip.label])
				assert_true(chip.size.x >= min_side and chip.size.y >= min_side, "%s: %s is %s" % [tag, chip.label, str(chip.size)])
				assert_true(safe.encloses(_rect(chip)), "%s: %s inside the safe area %s %s" % [tag, chip.label, str(_rect(chip)), str(safe)])
				for key: StringName in panel.controls:
					var other: UiButton = panel.controls[key]
					if not other.visible or key == &"strip":
						continue
					assert_false(_rect(chip).intersects(_rect(other)), "%s: %s over %s" % [tag, chip.label, key])
				assert_false(_rect(chip).intersects(_rect(panel.strip)), "%s: %s over the strip" % [tag, chip.label])
			# The card is not in the free view, so the ghost stays clear of it.
			assert_true(panel.free_view().end.y <= panel.finish_back.position.y + 0.5, "%s: the free view stops above the chips" % tag)
			panel.free()
			panel = null
			rig.free_all()
			rig = null
			Probe.reset()


## A style the searches found no way for is greyed with a sign before the tap, its
## words stand under the chips, and the chip still taps (it searches again). The
## panel reads it at each refresh and keeps nothing.
func test_a_barred_style_is_greyed_with_a_sign_and_words_and_still_taps() -> void:
	var G: int = TrackFinisher.Style.GENTLE
	var W: int = TrackFinisher.Style.WILD
	for device: Array in Probe.DEVICES:
		for text: float in [1.0, 2.0]:
			_open(device, text)
			(panel.controls[&"context"] as UiButton).pressed.emit()
			assert_false(panel.finish_chips[G].barred, "nothing is known before a search")
			track._search_key = track._track_key()
			track._bar(G, "not_found")
			track._bar(W, "wild_enough")
			panel.refresh()
			var where: String = "%s at %s" % [str(device[0]), str(text)]
			assert_false(panel.finish_chips[0].barred, "Simple is never greyed: " + where)
			for style: int in [G, W]:
				var chip: UiButton = panel.finish_chips[style]
				assert_true(chip.barred and chip.badge == &"no", "greyed with a sign: " + where)
				assert_false(chip.disabled, "and still a button: " + where)
				assert_true(chip.visible)
			var words: String = panel.finish_words.text
			assert_true(words.contains("Gentle: No gentle finish here."), "the words say why: " + words)
			assert_true(words.contains("Wild: Already as wild as can be."), words)
			# The card holds the words, and the chips stay 48 dp or more.
			assert_true(_rect(panel.finish_back).encloses(_rect(panel.finish_words)), "the card holds the words: " + where)
			assert_true(minf(panel.finish_chips[G].size.x, panel.finish_chips[G].size.y) >= UiScale.dp(48.0) - 0.5)
			# A tap still searches for that style.
			panel.finish_chips[G].pressed.emit()
			assert_eq(track.finish_state()["style"], G, "the tap went through: " + where)
			# Forgotten by itself: nothing is kept in the panel.
			track._barred = {}
			panel.refresh()
			assert_false(panel.finish_chips[G].barred or panel.finish_chips[W].barred, "forgotten: " + where)
			assert_false(panel.finish_words.text.contains("No gentle finish here."), "and the words go: " + panel.finish_words.text)
			after_each()


## The words under the chips choose their length by the width of the row, so the
## row's width is known before the first words are made, and again after a change of
## text size (it was 0 on the first show, and the old width after a change).
func test_the_row_width_is_set_before_the_words_are_made() -> void:
	for text: float in [1.0, 1.5]:
		_open(Probe.DEVICES[1], text)
		assert_true(panel._finish_row_w > 0.0, "set at the first look, text %s" % str(text))
		assert_eq(panel._finish_row_w, panel._finish_row_width(), "text %s: the same as the card is measured with" % str(text))
		panel.controls[&"context"].pressed.emit()
		assert_eq(panel._finish_row_w, panel._finish_row_width(), "text %s: and after the tap" % str(text))
		panel.free()
		panel = null
		rig.free_all()
		rig = null
		Probe.reset()


func _both_shapes() -> Array[Array]:
	return [
		["fold5", Vector2i(2176, 1812), 2.625, 1],
		["cover5", Vector2i(2316, 904), 2.625, 1],
	]


## The key of the card (what is on show) used to be kept through a rebuild, so the
## new chips and words stayed hidden after a fold, an unfold or a turn. Through the
## real rebuild of the panel, in both directions, at normal and large text.
func test_the_chips_and_their_words_stay_through_a_fold_and_an_unfold() -> void:
	var shapes: Array[Array] = _both_shapes()
	for text: float in [1.0, 1.5]:
		for way: int in 2:
			var from: Array = shapes[way]
			var to: Array = shapes[1 - way]
			var tag: String = "%s to %s at %s" % [str(from[0]), str(to[0]), str(text)]
			_open(from, text)
			(panel.controls[&"context"] as UiButton).pressed.emit()
			assert_true(panel.finish_back.visible and panel.finish_chips[0].visible, "before: " + tag)
			Probe.use(to)
			UiScale.text_scale = text
			panel.rebuild(UiScale.form_of(Vector2(to[1]) / float(to[2])), false, Probe.safe(to))
			assert_true(panel.finish_back.visible, "the card is there after the change: " + tag)
			assert_true(panel.finish_words.visible and not panel.finish_words.text.is_empty(), "its words are there: " + tag)
			for chip: UiButton in panel.finish_chips:
				assert_true(chip.visible, "%s: the chip %s" % [tag, chip.label])
				assert_true(_rect(panel.finish_back).grow(1.0).encloses(_rect(chip)), "%s: the chip %s stands in the card" % [tag, chip.label])
			assert_true(panel.finish_chips[0].active, "Simple is still marked: " + tag)
			# And back the other way.
			Probe.use(from)
			UiScale.text_scale = text
			panel.rebuild(UiScale.form_of(Vector2(from[1]) / float(from[2])), false, Probe.safe(from))
			assert_true(panel.finish_back.visible and panel.finish_chips[2].visible, "and back: " + tag)
			panel.free()
			panel = null
			rig.free_all()
			rig = null
			Probe.reset()


## The words under the chips say what the finish on show is worth, and each chip
## whose finish is known has its price under its word. A style not looked at yet has
## none, and no search is made for it.
func test_the_words_say_the_facts_and_the_known_chips_say_their_price() -> void:
	_open(Probe.DEVICES[1], 1.0)
	track.search_at_once = false
	Spy.asked = []
	track.finisher_factory = func(p: Park, id: int, style: int, variant: int) -> TrackFinisher: return Spy.new(p, id, style, variant)
	host.now_override = 100000
	(panel.controls[&"context"] as UiButton).pressed.emit()
	assert_eq(panel.finish_words.text, ToolText.finish_style_words(TrackFinisher.Style.SIMPLE), "first look: the sentence about the style")
	_look()
	var facts: Dictionary = track.finish_state()["facts"]
	assert_true(facts.has(TrackFinisher.Style.SIMPLE), "Simple is known")
	var simple: Dictionary = facts[TrackFinisher.Style.SIMPLE]
	assert_eq(panel.finish_words.text, panel._facts_line(simple), "the facts of the finish on show")
	assert_false(panel.finish_words.text.contains("$") or panel.finish_words.text.contains("piece"), "the price and the pieces stand on the strip and the chip, not here")
	assert_false(panel.finish_words.text.contains("goes straight home"), "the sentence is for the first look only")
	assert_eq(panel.finish_chips[0].sub_label, panel._chip_price(simple), "Simple has its price")
	assert_ne(panel.finish_chips[0].sub_label, "")
	assert_eq(panel.finish_chips[1].sub_label, "", "Gentle is not known: no price")
	assert_eq(panel.finish_chips[2].sub_label, "")
	assert_eq(Spy.asked.size(), 1, "no search was made for the others")
	panel.finish_chips[1].pressed.emit()
	_look()
	assert_eq(panel.finish_chips[0].sub_label, panel._chip_price(simple), "Simple keeps its price")
	assert_eq(Spy.asked.size(), 2)
	var after: Dictionary = track.finish_state()["facts"]
	if after.has(TrackFinisher.Style.GENTLE):
		assert_eq(panel.finish_chips[1].sub_label, panel._chip_price(after[TrackFinisher.Style.GENTLE] as Dictionary))
		assert_ne(panel.finish_chips[1].sub_label, "")
	else:
		assert_true(panel.finish_chips[1].barred, "else it is greyed")
		assert_eq(panel.finish_chips[1].sub_label, "")
	# They stand for the track as it is, and a change of it forgets them all.
	assert_true(track.cancel())
	panel.refresh()
	assert_true(track.finish_state()["facts"].has(TrackFinisher.Style.SIMPLE), "the same track: still known")
	track.close_circuit()
	_look()
	assert_true(track.build())
	assert_eq(track.finish_state()["facts"], {}, "a changed track: nothing")


## Under the chips only what stands nowhere else: how exciting the finish will be,
## against Simple's when that is known and not the same (cut to one decimal for
## both). Simple itself has no comparison.
func test_the_words_say_the_excitement_against_simples() -> void:
	_open(Probe.DEVICES[1], 1.0)
	panel._finish_row_w = 5000.0
	var gentle: Dictionary = {"excitement": 229, "pieces": 20, "price": 100, "money": true}
	assert_eq(panel._facts_line(gentle, {"excitement": 190}), "Excitement 2.2. Simple has 1.9.")
	assert_eq(panel._facts_line(gentle, {"excitement": 221}), "Excitement 2.2.", "the same to one decimal: one number")
	assert_eq(panel._facts_line(gentle, {}), "Excitement 2.2.", "Simple not known")
	assert_eq(panel._facts_line({"excitement": 190}), "Excitement 1.9.", "Simple itself")
	assert_eq(panel._facts_line({"excitement": -1, "pieces": 3}, {"excitement": 190}), "", "no guess: nothing to say")
	panel._finish_row_w = 10.0
	assert_eq(panel._facts_line(gentle, {"excitement": 190}), "Excitement 2.2.", "one line: Simple's number goes when it does not fit")


## The card is as high as what it shows, and stands on its bottom edge: Another one
## keeps its place when longer words (a barred style) grow the card upward.
func test_the_card_has_no_empty_band_and_another_one_keeps_its_place() -> void:
	for device: Array in [Probe.DEVICES[1], ["fold5", Vector2i(2176, 1812), 2.625, 1], ["cover5", Vector2i(2316, 904), 2.625, 1]]:
		for text: float in [1.0, 1.5]:
			var tag: String = "%s at %s" % [str(device[0]), str(text)]
			_open(device, text)
			track.search_at_once = false
			Spy.asked = []
			track.finisher_factory = func(p: Park, id: int, style: int, variant: int) -> TrackFinisher: return Spy.new(p, id, style, variant)
			host.now_override = 100000
			(panel.controls[&"context"] as UiButton).pressed.emit()
			_look()
			panel.finish_chips[1].pressed.emit()
			_look()
			if not panel.finish_another.visible:
				panel.free()
				panel = null
				rig.free_all()
				rig = null
				Probe.reset()
				continue
			var gap: float = UiScale.dp(6.0)
			var words_end: float = panel.finish_words.position.y + panel.finish_words.size.y
			assert_true(panel.finish_another.position.y - words_end <= gap + 1.5, "%s: no empty band: %s" % [tag, str(panel.finish_another.position.y - words_end)])
			var card_end: float = panel.finish_back.position.y + panel.finish_back.size.y
			assert_true(absf(card_end - (panel.finish_another.position.y + panel.finish_another.size.y) - gap) <= 1.5, "%s: Another one stands on the bottom of the card" % tag)
			var another_y: float = panel.finish_another.position.y
			var card_y: float = panel.finish_back.position.y
			# A longer text: a line about a barred style comes under the words.
			track._bar(TrackFinisher.Style.WILD, "not_found")
			panel.refresh()
			assert_eq(panel.finish_another.position.y, another_y, "%s: Another one has not moved" % tag)
			assert_true(panel.finish_back.position.y < card_y, "%s: the card grew upward" % tag)
			panel.free()
			panel = null
			rig.free_all()
			rig = null
			Probe.reset()


## What is rough stays on the strip: where the second line has no room for the whole
## sentence about it, a shorter form of it stands in place of the later words.
func test_the_strip_keeps_what_is_rough_at_every_size() -> void:
	for device: Array in [Probe.DEVICES[0], Probe.DEVICES[1], ["fold5", Vector2i(2176, 1812), 2.625, 1], ["cover5", Vector2i(2316, 904), 2.625, 1]]:
		for text: float in [1.0, 1.3, 1.5, 2.0]:
			var tag: String = "%s at %s" % [str(device[0]), str(text)]
			_open(device, text)
			(panel.controls[&"context"] as UiButton).pressed.emit()
			track._finish_guess = {"passes": true, "rough": "own", "rough_what": 1, "rough_g": 1.8, "suits": 36}
			track.changed.emit()
			panel.refresh()
			assert_true(track.finish_state()["found"], tag)
			assert_true(panel.strip.sub_label.to_lower().contains("rough"), "%s: %s" % [tag, panel.strip.sub_label])
			panel.free()
			panel = null
			rig.free_all()
			rig = null
			Probe.reset()
