# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The look picker (colors of rides, stalls and scenery): its swatches and
## chips, ready sets and Surprise me, and the session that shows each tap in
## the park at once but leaves one undo step for the whole visit.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe = preload("res://tests/ui/layout_probe.gd")

var park: Park
var nodes: Array[Node] = []
var saved_slots: Dictionary[String, PackedStringArray] = {}


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fx.park(64)
	# The shipped definitions may not name slots yet: give three rides and a stall some.


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	for key: String in saved_slots:
		if key.begins_with("ride:"):
			park.defs.ride(key.substr(5)).paint_slots = saved_slots[key]
		else:
			park.defs.stall(key.substr(6)).paint_slots = saved_slots[key]
	saved_slots.clear()
	Probe.reset()
	UiScale.k = 1.0


func _slots(def: Object, names: Array) -> void:
	var key: String = ("ride:" if def is RideDef else "stall:") + str(def.get("id"))
	saved_slots[key] = (def.get("paint_slots") as PackedStringArray).duplicate()
	def.set("paint_slots", PackedStringArray(names))


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _carousel() -> int:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 20, 20, 0))
	assert_true(made.ok, "the carousel is placed: %s" % made.error)
	return int(made.data.get("id", 0))


func _paint(a: int, b: int, c: int) -> PackedInt32Array:
	return PackedInt32Array([a, b, c, -1])


# The picker -------------------------------------------------------------------------

func test_the_grid_has_every_palette_color_at_48_dp() -> void:
	var picker: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof", "Horses"]), _paint(-1, -1, -1))) as UiPaintPicker
	assert_eq(picker.swatches.size(), PaintPalette.count())
	assert_eq(picker.swatches.size(), 24)
	var least: float = UiScale.dp(48.0) - 0.5
	for swatch: UiColorSwatch in picker.swatches:
		assert_true(swatch.custom_minimum_size.x >= least and swatch.custom_minimum_size.y >= least, "%s is big enough" % swatch.label)
	for button: UiButton in Probe.buttons(picker):
		assert_true(button.custom_minimum_size.x >= least and button.custom_minimum_size.y >= least, "'%s' is 48 dp" % button.label)


func test_a_tap_paints_the_chosen_slot_and_says_so() -> void:
	var picker: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof", "Horses"]), _paint(-1, -1, -1))) as UiPaintPicker
	var seen: Array[PackedInt32Array] = []
	picker.changed.connect(func(paint: PackedInt32Array) -> void: seen.append(paint))
	picker.swatches[4].pressed.emit()
	assert_eq(seen.size(), 1)
	assert_eq(seen[0], PackedInt32Array([4, -1, -1, -1]))
	assert_true(picker.swatches[4].chosen, "the tapped swatch is ticked")
	assert_false(picker.swatches[5].chosen)
	assert_eq(picker.chosen_label.text, "Roof: %s. Brightness %d of 5" % [PaintPalette.name_of(4), PaintPalette.brightness_of(4)], "its name and brightness are written out")
	picker.slot_chips[1].pressed.emit()
	assert_eq(picker.slot, 1)
	assert_eq(picker.chosen_label.text, "Horses: Own color")
	picker.swatches[9].pressed.emit()
	assert_eq(seen[1], PackedInt32Array([4, 9, -1, -1]))
	assert_true(picker.slot_chips[1].selected)
	assert_false(picker.slot_chips[0].selected)
	picker.own_button.pressed.emit()
	assert_eq(seen[2], PackedInt32Array([4, -1, -1, -1]))
	assert_true(picker.own_button.active, "Own color is marked by a tick when it is the choice")


func test_the_slot_chip_shows_the_slot_and_its_color_name() -> void:
	var picker: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Track", "Rails"]), _paint(0, -1, -1))) as UiPaintPicker
	assert_eq(picker.slot_chips[0].title, "Track")
	assert_eq(picker.slot_chips[0].display_name(), "Track: %s (chosen)" % PaintPalette.name_of(0), "the color is in the tip and in the dot")
	assert_eq(picker.slot_chips[1].display_name(), "Rails: Own color")
	assert_eq(picker.slot_chips.size(), 2, "one chip for each named slot")


func test_a_ready_set_fills_the_slots_it_has() -> void:
	var picker: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof", "Horses"]), _paint(-1, -1, -1))) as UiPaintPicker
	var seen: Array[PackedInt32Array] = []
	picker.changed.connect(func(paint: PackedInt32Array) -> void: seen.append(paint))
	assert_eq(picker.set_chips.size(), 4, "four sets for the theme shown")
	assert_eq(picker.theme_chips.size(), 8, "eight themes")
	picker.set_chips[0].pressed.emit()
	var want: Dictionary = UiPaintSets.ready(2)[0]
	assert_eq(seen[0], want["paint"])
	assert_eq(seen[0][2], -1, "a slot the thing does not have stays on its own color")
	assert_eq(seen[0][3], -1)


func test_surprise_me_gives_a_new_valid_set_within_the_slots() -> void:
	var picker: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof", "Horses", "Lights"]), _paint(3, 3, 3))) as UiPaintPicker
	var seen: Array[PackedInt32Array] = []
	picker.changed.connect(func(paint: PackedInt32Array) -> void: seen.append(paint))
	for i: int in 5:
		picker.surprise_button.pressed.emit()
	assert_eq(seen.size(), 5)
	for paint: PackedInt32Array in seen:
		assert_eq(paint.size(), 4)
		for slot: int in 3:
			assert_true(paint[slot] >= 0 and paint[slot] < PaintPalette.count(), "slot %d has a palette color" % slot)
		assert_eq(paint[3], -1, "the fourth slot is not touched")
		assert_ne(paint[0], paint[1], "the first two colors differ")


func test_done_and_cancel_say_which() -> void:
	var picker: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof"]), _paint(-1, -1, -1))) as UiPaintPicker
	var answers: Array[bool] = []
	picker.finished.connect(func(keep: bool) -> void: answers.append(keep))
	picker.done_button.pressed.emit()
	picker.cancel_button.pressed.emit()
	assert_eq(answers, [true, false] as Array[bool])


func test_use_for_all_shows_only_with_words() -> void:
	var none: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof"]), _paint(-1, -1, -1))) as UiPaintPicker
	assert_false(none.all_button.visible)
	var some: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof"]), _paint(-1, -1, -1), "Use for all carousels (3)")) as UiPaintPicker
	assert_true(some.all_button.visible)
	var asked: Array[bool] = []
	some.all_requested.connect(func() -> void: asked.append(true))
	some.all_button.pressed.emit()
	assert_eq(asked.size(), 1)


func test_the_check_mark_reads_on_every_color() -> void:
	for i: int in PaintPalette.count():
		var fill: Color = PaintPalette.color_of(i)
		var mark: Color = UiColorSwatch.mark_color(fill)
		var hi: float = maxf(UiPal.luminance(fill), UiPal.luminance(mark)) + 0.05
		var lo: float = minf(UiPal.luminance(fill), UiPal.luminance(mark)) + 0.05
		assert_true(hi / lo >= 3.0, "the tick on %s has contrast %.1f" % [PaintPalette.name_of(i), hi / lo])


# The ready sets and Surprise me --------------------------------------------------------

func test_every_ready_set_names_real_colors() -> void:
	assert_eq(UiPaintSets.theme_ids().size(), 8)
	for theme_row: Dictionary in UiPaintSets.THEMES:
		assert_eq(theme_row["sets"].size(), 4, "%s has four sets" % theme_row["name"])
		for row: Dictionary in theme_row["sets"]:
			for id: String in row["colors"]:
				assert_ne(UiPaintSets.index_of(id), -1, "%s has the color %s" % [row["name"], id])
	for theme_id: String in UiPaintSets.theme_ids():
		for count: int in [1, 2, 3, 4]:
			for set_row: Dictionary in UiPaintSets.ready(count, theme_id):
				var paint: PackedInt32Array = set_row["paint"]
				for slot: int in 4:
					assert_eq(paint[slot] != -1, slot < count, "%s fills slot %d only up to %d" % [set_row["name"], slot, count])


func test_a_theme_chip_shows_that_themes_sets() -> void:
	var picker: UiPaintPicker = _keep(UiPaintPicker.new(PackedStringArray(["Roof", "Horses"]), _paint(-1, -1, -1), "", "pirate")) as UiPaintPicker
	assert_eq(picker.theme_key, "pirate")
	assert_eq(picker.set_chips[0].title, "Jolly Crew")
	picker.theme_chips[7].pressed.emit()
	assert_eq(picker.theme_key, "candy")
	assert_eq(picker.set_chips[0].title, "Bubble Gum")
	assert_true(picker.theme_chips[7].active)
	assert_false(picker.theme_chips[2].active)


func test_surprise_is_valid_and_leaves_the_rest_alone_at_any_slot_count() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for count: int in [1, 2, 3, 4]:
		for i: int in 20:
			var paint: PackedInt32Array = UiPaintSets.surprise(count, PaintPalette.default_paint(), rng)
			for slot: int in 4:
				if slot < count:
					assert_true(paint[slot] >= 0 and paint[slot] < PaintPalette.count())
				else:
					assert_eq(paint[slot], -1)


func test_surprise_differs_from_the_one_on_screen() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var shown: PackedInt32Array = PackedInt32Array([0, 10, 17, 3])
	for i: int in 20:
		assert_ne(UiPaintSets.surprise(4, shown, rng), shown)


# The session -------------------------------------------------------------------------

func test_a_preview_shows_in_the_park_at_once() -> void:
	var id: int = _carousel()
	var target: UiPaintTarget = UiPaintTarget.of(park, "ride", id)
	assert_true(target.paintable())
	var session: UiPaintSession = UiPaintSession.new(target, null)
	assert_true(session.preview(_paint(0, 5, 17)))
	assert_eq(park.rides.ride(id).paint, _paint(0, 5, 17), "the ride wears it before the picker closes")


func test_cancel_brings_back_the_old_colors_and_leaves_no_undo() -> void:
	var id: int = _carousel()
	park.execute(RideArea.ride_paint(id, [1, 2, 3, -1]))
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	var session: UiPaintSession = UiPaintSession.new(UiPaintTarget.of(park, "ride", id), host)
	session.preview(_paint(8, 8, 8))
	session.preview(_paint(9, 9, 9))
	session.cancel()
	assert_eq(park.rides.ride(id).paint, _paint(1, 2, 3))
	assert_false(host.can_undo(), "a cancelled visit leaves nothing to undo")


func test_a_whole_visit_is_one_undo_step() -> void:
	var id: int = _carousel()
	park.execute(RideArea.ride_paint(id, [1, 2, 3, -1]))
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	var session: UiPaintSession = UiPaintSession.new(UiPaintTarget.of(park, "ride", id), host)
	for color: int in [4, 5, 6, 7]:
		session.preview(_paint(color, color, color))
	assert_false(host.can_undo(), "a tap alone adds no undo step")
	assert_true(session.commit())
	assert_eq(park.rides.ride(id).paint, _paint(7, 7, 7))
	assert_true(host.can_undo())
	host.undo()
	assert_eq(park.rides.ride(id).paint, _paint(1, 2, 3), "one undo puts the colors from before the visit back")
	assert_false(host.can_undo(), "and that was the only step")


func test_use_for_all_paints_every_ride_of_the_kind_in_one_step() -> void:
	var first: int = _carousel()
	var second: int = int(park.execute(RideArea.ride_place("carousel", 30, 30, 0)).data.get("id", 0))
	assert_true(second != 0)
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	var target: UiPaintTarget = UiPaintTarget.of(park, "ride", first)
	assert_eq(target.others(), [second] as Array[int])
	assert_eq(target.all_words(), "Use for all carousels (2)")
	var session: UiPaintSession = UiPaintSession.new(target, host)
	session.preview(_paint(2, 4, 6))
	assert_eq(session.commit_all(), 2)
	assert_eq(park.rides.ride(second).paint, _paint(2, 4, 6))
	host.undo()
	assert_eq(park.rides.ride(first).paint, PaintPalette.default_paint())
	assert_eq(park.rides.ride(second).paint, PaintPalette.default_paint(), "one undo takes both back")


func test_a_stall_is_painted_the_same_way() -> void:
	var made: CommandResult = park.execute(RideArea.stall_place("burger_stall", 24, 24, 0))
	assert_true(made.ok, made.error)
	var id: int = int(made.data.get("id", 0))
	var target: UiPaintTarget = UiPaintTarget.of(park, "stall", id)
	assert_eq(target.slots(), park.defs.stall("burger_stall").paint_slots, "the slots of the real definition")
	var session: UiPaintSession = UiPaintSession.new(target, null)
	assert_true(session.preview(PackedInt32Array([3, 12, -1, -1])))
	assert_eq(park.stalls.stall(id).paint, PackedInt32Array([3, 12, -1, -1]))


func test_a_thing_with_no_slots_cannot_be_painted() -> void:
	_slots(park.defs.ride("carousel"), [])
	var id: int = _carousel()
	var target: UiPaintTarget = UiPaintTarget.of(park, "ride", id)
	assert_false(target.paintable())
	var panel: UiRidePanel = _keep(UiRidePanel.new(id, park, null)) as UiRidePanel
	assert_null(UiLookPage.attach(UiStallPanel.new(0, park, null), "stall"), "no stall, no page")
	for tab: UiButton in panel.tab_buttons:
		assert_ne(tab.label, "Look", "no Look tab without slots")


func test_the_plural_words() -> void:
	assert_eq(UiPaintTarget.plural("burger stall"), "burger stalls")
	assert_eq(UiPaintTarget.plural("carousel"), "carousels")
	assert_eq(UiPaintTarget.plural("fox"), "foxes")
	assert_eq(UiPaintTarget.plural("bench"), "benches")
	assert_eq(UiPaintTarget.plural("candy"), "candies")
	assert_eq(UiPaintTarget.plural("toy"), "toys")
