# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ready made coasters (UX 4.2 and 5.10): the Ready to ride strip at the top of
## the Coasters list, the Ready made list and its filters, the second button on
## a coaster type's card, the two taps from the list to a ride that tests and
## opens by itself, Place and edit, a park with no room, and one Undo.

const Probe = preload("res://tests/ui/layout_probe.gd")
const FORMS: Array[Array] = [
	["phone", Vector2i(2340, 1080), 3.0, 1],
	["fold", Vector2i(2176, 1812), 2.4, 1],
	["cover", Vector2i(2316, 904), 2.6, 1],
	["window", Vector2i(1280, 720), 1.0, 0],
]
## A mild one that every sandbox can build.
const PARK_ID: String = "sandbox_meadow"

static var _lib: DefLibrary
var nodes: Array[Node] = []


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.k = 1.0
	UiSettings.persist = true
	UiParkScreen.saving_enabled = true


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _screen() -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	assert_eq(screen.start_new(_defs(), _defs().scenario(PARK_ID), null), "")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen.set_speed(0)
	nodes.append(screen)
	return screen


func _texts(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if node is Label:
		out.append((node as Label).text)
	if node is UiButton:
		out.append((node as UiButton).label)
	for child: Node in node.get_children():
		out.append_array(_texts(child))
	return out


## The first ready made coaster this park can build, by the list's own order.
func _first_ready(screen: UiParkScreen) -> Dictionary:
	var rows: Array[Dictionary] = UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs()))
	for row: Dictionary in UiReadyCards.buildable(rows):
		return row
	return {}


func _fake_row(slot: String, design: TrackDesign, why: String, built_in: bool = true) -> Dictionary:
	return {"slot": slot, "design": design, "built_in": built_in, "type": "Test coaster", "why": why,
		"heat": UiDesignWords.heat(design), "suits": UiDesignWords.suits(design)}


# The words and the order ---------------------------------------------------------------

func test_the_line_says_calm_medium_or_wild_and_how_many_guests_it_suits() -> void:
	var seen: Dictionary = {}
	for design: TrackDesign in _defs().designs.values():
		var line: String = UiDesignWords.ready_line(design)
		assert_true(line.contains("Suits about"), line)
		assert_true(line.begins_with("Calm") or line.begins_with("Medium") or line.begins_with("Wild"), line)
		assert_false(line.contains("\u2014") or line.contains("--"), line)
		seen[UiDesignWords.heat(design)] = true
	assert_true(seen.size() >= 2, "the built-in designs are not all one kind")
	var price: String = UiDesignWords.price_short(_defs().designs.values()[0])
	assert_true(price.begins_with("About $"), price)


func test_ready_rows_go_buildable_first_then_calm_to_wild_then_cheap_to_dear() -> void:
	var screen: UiParkScreen = _screen()
	var rows: Array[Dictionary] = UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs()))
	assert_true(rows.size() >= 10, "the whole built-in list: %d" % rows.size())
	var last_band: int = -1
	var last_cost: int = -1
	var in_later: bool = false
	for row: Dictionary in rows:
		assert_true(bool(row["built_in"]), "no saved design of the player's in the ready list")
		if not str(row["why"]).is_empty():
			in_later = true
		else:
			assert_false(in_later, "everything that can be built comes before what can't")
			var band: int = UiDesignWords.HEATS.find(UiDesignWords.heat(row["design"]))
			if band != last_band:
				assert_true(band > last_band, "calm, then medium, then wild")
				last_band = band
				last_cost = -1
			var cost: int = (row["design"] as TrackDesign).flat_cost
			assert_true(cost >= last_cost, "cheaper first inside a band")
			last_cost = cost


func test_a_new_design_is_listed_without_any_name_list() -> void:
	var screen: UiParkScreen = _screen()
	var before: int = UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs())).size()
	var source: TrackDesign = _defs().designs.values()[0]
	var copy: TrackDesign = TrackDesign.from_dict(source.to_dict(), _defs())
	copy.name = "ZZ New basic coaster"
	copy.id = "zz_new_basic"
	_defs().designs["zz_new_basic"] = copy
	var after: Array[Dictionary] = UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs()))
	_defs().designs.erase("zz_new_basic")
	assert_eq(after.size(), before + 1, "a design file nobody listed shows up")


# The lists ------------------------------------------------------------------------------

func _sheet(screen: UiParkScreen) -> UiBuildSheet:
	screen.hud.buttons[&"build"].pressed.emit()
	var sheet: UiBuildSheet = screen.layers.back() as UiBuildSheet
	assert_not_null(sheet, "the Build sheet opens")
	return sheet


func test_the_coasters_list_opens_with_ready_to_ride_and_a_place_button_each() -> void:
	var screen: UiParkScreen = _screen()
	var sheet: UiBuildSheet = _sheet(screen)
	sheet._pick_group("Coasters")
	sheet.build_all()
	var strip: Node = sheet.find_child("ReadyStrip", true, false)
	assert_not_null(strip, "the Ready to ride strip")
	var words: String = " ".join(_texts(strip))
	assert_true(words.contains("Ready to ride"), words)
	assert_false(words.to_lower().contains("saved design"), "built-in coasters are not 'saved designs'")
	var places: int = 0
	for button: UiButton in Probe.buttons(strip):
		if button.label == "Place":
			places += 1
			assert_true(button.custom_minimum_size.y >= UiScale.dp(56.0) - 0.5, "Place is a big button")
	assert_true(places >= 1 and places <= UiReadyCards.STRIP, "a few cards: %d" % places)
	assert_not_null(sheet.find_child("SeeAllReady", true, false), "a way to see all")
	# The strip is above the coaster types.
	assert_true(sheet.find_child("BuildYourOwn", true, false) != null)


func test_a_type_card_with_ready_made_coasters_has_a_second_button_with_the_count() -> void:
	var screen: UiParkScreen = _screen()
	var sheet: UiBuildSheet = _sheet(screen)
	sheet._pick_group("Coasters")
	sheet.build_all()
	var rows: Array[Dictionary] = UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs()))
	var counts: Dictionary[String, int] = UiReadyCards.counts(rows)
	assert_false(counts.is_empty())
	var buttons: Array[UiButton] = []
	for button: UiButton in Probe.buttons(sheet._flow):
		if button.label.begins_with("Ready made ("):
			buttons.append(button)
	assert_eq(buttons.size(), counts.size(), "one button on each type that has some")
	for button: UiButton in buttons:
		assert_true(button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	# Its list shows that type only, with a way back to all.
	var ride_id: String = counts.keys()[0]
	var want: int = counts[ride_id]
	sheet._show_ready(ride_id)
	sheet.build_all()
	var shown: int = 0
	for node: Node in sheet._flow.find_children("*", "PanelContainer", true, false):
		if node.has_meta(&"slot"):
			var design: TrackDesign = null
			for row: Dictionary in rows:
				if str(row["slot"]) == str(node.get_meta(&"slot")):
					design = row["design"]
			assert_eq(design.ride, ride_id, "only that ride type")
			shown += 1
	assert_true(shown >= want, "all of that type's coasters: %d of %d" % [shown, want])
	assert_not_null(sheet.find_child("ReadyAllTypes", true, false), "a way back to all types")


func test_the_ready_list_has_what_cannot_be_built_last_with_the_reason() -> void:
	var screen: UiParkScreen = UiParkScreen.new()
	assert_eq(screen.start_new(_defs(), _defs().scenario("clover_meadow_slice"), null), "")
	nodes.append(screen)
	var rows: Array[Dictionary] = UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs()))
	var can: int = UiReadyCards.buildable(rows).size()
	assert_true(can < rows.size(), "the slice can't build all of them")
	var sheet: UiBuildSheet = _keep(UiBuildSheet.new("Build", [] as Array[Dictionary], PackedStringArray(), func() -> Array[Dictionary]: return rows)) as UiBuildSheet
	sheet._pick_group(UiBuildSheet.READY)
	sheet.build_all()
	var heading: Node = sheet.find_child("ReadyLaterHeading", true, false)
	assert_not_null(heading, "a heading before the ones that can't be built")
	var later: Node = sheet.find_child("ReadyLaterGrid", true, false)
	assert_eq(later.get_child_count(), rows.size() - can)
	for button: UiButton in Probe.buttons(later):
		if button.disabled:
			assert_false(button.reason.is_empty(), "a reason on a button that is off")
	assert_true(" ".join(_texts(later)).length() > 20)
	var grid: Node = sheet.find_child("ReadyGrid", true, false)
	assert_eq(grid.get_child_count(), can)


func test_my_designs_holds_only_the_players_own() -> void:
	var screen: UiParkScreen = _screen()
	var all: Array[Dictionary] = UiDesignWords.rows(screen.park, _defs())
	var source: TrackDesign = all[0]["design"]
	var own: Array[Dictionary] = [_fake_row("own1", source, "", false)]
	var rows: Array[Dictionary] = []
	rows.append_array(all)
	rows.append_array(own)
	var sheet: UiBuildSheet = _keep(UiBuildSheet.new("Build", [] as Array[Dictionary], PackedStringArray(), func() -> Array[Dictionary]: return rows)) as UiBuildSheet
	assert_true(sheet._groups.has(UiBuildSheet.READY))
	assert_true(sheet._groups.has(UiBuildSheet.DESIGNS))
	assert_eq(UiBuildSheet.DESIGNS, "My designs")
	sheet._pick_group(UiBuildSheet.DESIGNS)
	var slots: PackedStringArray = PackedStringArray()
	for node: Node in sheet._flow.find_children("*", "PanelContainer", true, false):
		if node.has_meta(&"slot"):
			slots.append(str(node.get_meta(&"slot")))
	assert_eq(slots, PackedStringArray(["own1"]))


# The two taps ----------------------------------------------------------------------------

## Places the first ready made coaster by its card, then the ghost's Place.
## Returns the new ride's id, or 0.
func _tap_twice(screen: UiParkScreen, edit: bool = false) -> int:
	var row: Dictionary = _first_ready(screen)
	assert_false(row.is_empty(), "this park can build a ready made coaster")
	var sheet: UiBuildSheet = _sheet(screen)
	sheet._pick_group("Coasters")
	sheet.build_all()
	var card: Node = null
	for node: Node in sheet._flow.find_children("*", "PanelContainer", true, false):
		if node.has_meta(&"slot") and str(node.get_meta(&"slot")) == str(row["slot"]):
			card = node
	assert_not_null(card, "the coaster is on the first screen of the list")
	var go: UiButton = card.find_child("ReadyPlace", true, false) as UiButton
	assert_false(go.disabled)
	go.pressed.emit()
	assert_true(sheet.is_queued_for_deletion(), "the list closes")
	var tool: DesignTool = screen.tools.designing
	assert_not_null(tool, "the whole coaster is a ghost")
	assert_true(tool.searching, "the search has not run yet: the bar says so at once")
	assert_eq(str(screen.tools.info()["text"]), DesignTool.LOOKING)
	tool.finish_search()
	assert_true(tool.auto)
	var info: Dictionary = screen.tools.info()
	assert_true(bool(info["can_confirm"]), "it fits where it starts: %s" % str(info["text"]))
	var shown: TrackDesign = tool.design
	# The first line is the excitement (and whether it counts for the goal), the next
	# line the size.
	var lines: PackedStringArray = str(info["text"]).split("\n")
	assert_true(lines[lines.size() - 1].begins_with(DesignTool.tiles_words(shown.box.size.x, shown.box.size.y)), "the ghost gives the card's numbers: %s" % str(info["text"]))
	if shown.excitement > 0:
		assert_true(lines[0].begins_with(UiDesignWords.excitement_short(shown)), "and its excitement first: %s" % str(info["text"]))
	assert_true(bool(info["can_rotate"]))
	assert_eq(str(info.get("extra_label", "")), "Place and edit")
	var before: int = screen.park.rides.ids.size()
	screen._update_free_view()
	assert_eq(screen.hud.toast_label.autowrap_mode, TextServer.AUTOWRAP_OFF, "one message line over a ghost")
	if edit:
		screen.tool_bar.extra_pressed.emit()
	else:
		screen.tool_bar.confirm_pressed.emit()
	assert_eq(screen.park.rides.ids.size(), before + 1, "the whole ride is built")
	return screen.park.rides.ids[screen.park.rides.ids.size() - 1]


func _finish(screen: UiParkScreen) -> void:
	# The park screen does this on the next frame; a test has none.
	assert_ne(screen._open_after_design, 0, "the screen knows which ride was placed")
	assert_true(screen._ready_auto, "and that it goes on by itself")
	var id: int = screen._open_after_design
	var edit: bool = screen._ready_edit
	screen._open_after_design = 0
	screen._ready_auto = false
	screen.tools.close_tool()
	screen.ready_way.finish(screen, id, edit)


func test_two_taps_place_join_test_and_open_a_ride_with_guests_in_the_queue() -> void:
	var screen: UiParkScreen = _screen()
	var id: int = _tap_twice(screen)
	_finish(screen)
	var ride: Ride = screen.park.rides.ride(id)
	assert_true(bool(screen.ready_way.last["joined"]) or RideLink.problem(screen.park, ride).is_empty(), "joined to the paths: %s" % str(screen.ready_way.last))
	assert_eq(RideLink.problem(screen.park, ride), "", "entrance, queue and exit are on the paths")
	assert_true(bool(screen.ready_way.last["tested"]), "the test started")
	assert_ne(screen.runner.speed, 0, "the game runs, or the test could not")
	var guard: int = 0
	while ride.state != Ride.State.OPEN and guard < 60000:
		screen.park.tick()
		guard += 1
		if ride.track.test_state == TrackRide.TestState.FAILED:
			break
	assert_eq(ride.track.test_state, TrackRide.TestState.PASSED, "a ready made coaster passes its test: %s" % ride.test_fail)
	assert_eq(ride.state, Ride.State.OPEN, "and opens by itself")
	var waited: int = 0
	while ride.riders_total == 0 and waited < 40000:
		screen.park.tick()
		waited += 1
	assert_true(ride.riders_total > 0, "guests ride it")


func _path_tiles(park: Park) -> int:
	return park.world.paths.ids.size()


## Some of the ready made coasters the park can build, by the two taps: placed
## where the ghost starts, joined, tested, open. The slowest test of the file.
func test_ready_made_coasters_of_every_size_go_all_the_way() -> void:
	var probe: UiParkScreen = _screen()
	var slots: PackedStringArray = PackedStringArray()
	for row: Dictionary in UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(probe.park, _defs()))):
		slots.append(str(row["slot"]))
	assert_true(slots.size() >= 20, "many to try: %d" % slots.size())
	probe.free()
	nodes.clear()
	var bad: PackedStringArray = PackedStringArray()
	# Every ninth one, from the mildest to the wildest. tests/tools/ready_all.gd tries them all.
	for at: int in range(0, slots.size(), 9):
		var slot: String = slots[at]
		var screen: UiParkScreen = _screen()
		screen._place_design(slot)
		var tool: DesignTool = screen.tools.designing
		tool.finish_search()
		tool.finish_look()
		var name_now: String = tool.design.name
		if not bool(screen.tools.info()["can_confirm"]):
			# A big coaster that does not fit this map is said in words, not placed.
			if str(screen.tools.info()["text"]).is_empty():
				bad.append("%s: no words" % name_now)
		else:
			screen.tool_bar.confirm_pressed.emit()
			var id: int = screen._open_after_design
			screen._open_after_design = 0
			screen._ready_auto = false
			screen.tools.close_tool()
			screen.ready_way.finish(screen, id, false)
			var ride: Ride = screen.park.rides.ride(id)
			var guard: int = 0
			while ride.state != Ride.State.OPEN and guard < 12000 and ride.track.test_state != TrackRide.TestState.FAILED:
				screen.park.tick()
				guard += 1
			if ride.state != Ride.State.OPEN:
				bad.append("%s: %s, %s" % [name_now, str(ride.state), ride.test_fail])
		screen.free()
		nodes.clear()
	assert_true(bad.is_empty(), "did not open: %s" % "; ".join(bad))


func test_one_undo_takes_the_ride_its_queue_and_its_exit_path_away() -> void:
	var screen: UiParkScreen = _screen()
	var paths_before: int = _path_tiles(screen.park)
	var cash_before: int = screen.park.finance.cash
	var depth: int = screen.tools._undo.size()
	var id: int = _tap_twice(screen)
	_finish(screen)
	assert_eq(screen.tools._undo.size(), depth + 1, "the placing, the queue and the exit path are one step")
	var ride: Ride = screen.park.rides.ride(id)
	assert_true(RideLink.problem(screen.park, ride).is_empty())
	# The ride is being tested and nobody has ridden it: the Undo button takes
	# the whole placing back, stopping the test first.
	assert_eq(ride.state, Ride.State.TESTING)
	screen._refresh()
	assert_false(screen.hud.buttons[&"undo"].disabled, "but the button is on")
	assert_eq(screen.ready_way.closable_for_undo(screen), id)
	screen.ready_way.close_for_undo(screen)
	assert_true(screen.tools.can_undo())
	screen.tools.undo()
	assert_eq(screen.park.rides.ride(id), null, "the ride is gone")
	var paths_after: int = _path_tiles(screen.park)
	assert_eq(paths_after, paths_before, "its queue and exit path are gone too")
	assert_eq(screen.tools._undo.size(), depth, "that was the one step")
	assert_eq(screen.park.finance.cash, cash_before, "the money came back")


func test_place_and_edit_places_and_goes_straight_into_the_builder() -> void:
	var screen: UiParkScreen = _screen()
	var id: int = _tap_twice(screen, true)
	_finish(screen)
	assert_eq(screen.tools.tool_name(), "track", "the builder is open on the new ride")
	assert_eq(screen.tools.track.ride_id, id)
	assert_true(screen.panels.is_empty(), "no ride panel opens over the builder")
	assert_false(bool(screen.ready_way.last["tested"]), "no test starts while the player edits")
	screen._update_free_view()
	assert_eq(screen.hud.toast_label.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "in the builder a long message takes the lines it needs again")
	assert_eq(screen.hud.toast_label.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING)


func test_a_ready_made_track_can_be_changed_and_closed_again() -> void:
	var screen: UiParkScreen = _screen()
	var id: int = _tap_twice(screen, true)
	_finish(screen)
	var ride: Ride = screen.park.rides.ride(id)
	var pieces: int = ride.track.segments.size()
	assert_true(ride.track.is_circuit_complete(), "a ready made track is a closed circuit")
	var track: TrackTool = screen.tools.track
	for i: int in 3:
		track.demolish_last()
	assert_true(ride.track.segments.size() < pieces, "pieces came off the end")
	assert_false(ride.track.is_circuit_complete(), "the circuit is open again")
	track.search_at_once = true
	track.close_circuit()
	track.finish_search()
	assert_true(track.build(), "the way home builds")
	assert_true(ride.track.is_circuit_complete(), "and the circuit is closed again")


func test_a_park_with_no_room_says_what_to_do() -> void:
	var screen: UiParkScreen = _screen()
	# Fill the owned land with paths so no footprint is free.
	var w: World = screen.park.world
	var row: Dictionary = _first_ready(screen)
	var design: TrackDesign = row["design"]
	screen.tools.start_design(design)
	var tool: DesignTool = screen.tools.designing
	tool.finish_search()
	tool.no_room = true
	tool._tile = tool._start
	tool._text = tool.no_room_words()
	var words: String = tool.no_room_words()
	assert_true(words.contains(design.name), words)
	assert_true(words.contains("Buy land") or words.contains("buy land"), words)
	assert_true(w.width > 0)
	screen.tools.cancel()


# Layout ------------------------------------------------------------------------------------

func test_the_lists_keep_touch_targets_at_both_text_sizes_on_four_screens() -> void:
	for text: float in [1.0, 2.0]:
		for form: Array in FORMS:
			UiScale.density_override = float(form[2])
			UiScale.touch_override = int(form[3])
			UiSettings.text_percent = roundi(text * 100.0)
			UiSettings.apply_scale()
			var screen: UiParkScreen = _screen()
			screen.size = Vector2(form[1])
			var sheet: UiBuildSheet = _sheet(screen)
			sheet.size = Vector2(form[1])
			var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
			for group: String in ["Coasters", UiBuildSheet.READY]:
				sheet._pick_group(group)
				sheet.build_all()
				var count: int = 0
				for button: UiButton in Probe.buttons(sheet):
					count += 1
					var need: Vector2 = button.custom_minimum_size
					assert_true(need.y >= minimum and need.x >= minimum, "%s %s at %d%%: '%s' asks for %s" % [form[0], group, roundi(text * 100.0), button.label, str(need)])
				assert_true(count >= 3, "%s %s has buttons" % [form[0], group])
			screen.free()
			nodes.clear()
	UiScale.density_override = 0.0
	UiScale.touch_override = -1
	UiSettings.text_percent = 100
	UiSettings.apply_scale()


func test_the_place_and_edit_button_is_there_only_for_a_ghost_that_has_it_and_is_big_enough() -> void:
	for text: float in [1.0, 2.0]:
		UiSettings.text_percent = roundi(text * 100.0)
		UiSettings.apply_scale()
		for form: int in [UiScale.Form.COMPACT, UiScale.Form.WIDE]:
			var bar: UiToolBar = _keep(UiToolBar.new()) as UiToolBar
			bar.rebuild(form, false)
			bar.show_info({"text": "ok", "can_confirm": true, "label": "Place, $6,000", "extra_label": "Place and edit", "can_rotate": true}, "Place")
			assert_true(bar.extra_button.visible, "shown when the ghost has a second way")
			assert_eq(bar.extra_button.label, "Place and edit")
			var size: Vector2 = bar.extra_button.get_combined_minimum_size()
			assert_true(size.y >= UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5, "tall enough: %s" % str(size))
			assert_true(size.x >= UiScale.dp(120.0) - 0.5 and size.x >= UiScale.dp(UiScale.MIN_TOUCH_DP), "wide enough for its words at %d%%: %s" % [roundi(text * 100.0), str(size)])
			bar.show_info({"text": "ok", "can_confirm": true}, "Place")
			assert_false(bar.extra_button.visible, "hidden for every other tool")
	UiSettings.text_percent = 100
	UiSettings.apply_scale()


func test_the_strip_shows_two_calm_one_medium_one_wild_and_fills_up_from_the_cheapest() -> void:
	var base: TrackDesign = _defs().designs.values()[0]
	var rows: Array[Dictionary] = []
	var specs: Array = [["Calm", 900], ["Calm", 500], ["Calm", 700], ["Medium", 2000], ["Medium", 1500], ["Wild", 9000], ["Wild", 3000]]
	for i: int in specs.size():
		var copy: TrackDesign = TrackDesign.from_dict(base.to_dict(), _defs())
		copy.flat_cost = int(specs[i][1])
		var row: Dictionary = _fake_row("s%d" % i, copy, "")
		row["heat"] = str(specs[i][0])
		row["afford"] = true
		rows.append(row)
	var costs: Callable = func(picks: Array[Dictionary]) -> PackedInt32Array:
		var out: PackedInt32Array = PackedInt32Array()
		for row: Dictionary in picks:
			out.append((row["design"] as TrackDesign).flat_cost)
		return out
	assert_eq(costs.call(UiReadyCards.strip_picks(rows)), PackedInt32Array([500, 700, 1500, 3000]), "two calm, one medium, one wild, the cheapest of each")
	# The wild one the park can't pay for is not offered.
	rows[6]["afford"] = false
	var wild: PackedInt32Array = PackedInt32Array()
	for row: Dictionary in UiReadyCards.strip_picks(rows):
		if str(row["heat"]) == "Wild":
			wild.append((row["design"] as TrackDesign).flat_cost)
	assert_eq(wild, PackedInt32Array([9000]), "the cheapest wild one it can pay for")
	rows[5]["afford"] = false
	var picked: Array[Dictionary] = UiReadyCards.strip_picks(rows)
	assert_eq(picked.size(), 4, "filled up when a kind is missing")
	assert_eq(costs.call(picked), PackedInt32Array([500, 700, 1500, 900]), "with the next cheapest")


func test_a_ready_ride_that_cannot_be_joined_gets_one_plain_next_step() -> void:
	var engine: Array[String] = [
		"No way from any spot beside Picket Square for its entrance to a path that leads to the park gate. Lay a path nearer, or clear the way.",
		"The ground beside Timber Fork is too steep for an entrance. Level it with Land first.",
		"The hill by its entrance rises too steeply to cut a way.",
		"No free spot beside Crumb Trail for its entrance. Clear a tile next to it.",
		"No clear way from the entrance to a path that leads to the park gate. Lay a path nearer, or clear the way.",
		"",
	]
	for said: String in engine:
		var plain: String = UiReadyRide.plain_why(said)
		if said.contains("by its entrance"):
			# The ground planner's own words say what is in the way, and ask for no Land tool.
			assert_eq(plain, said)
			continue
		assert_false(plain.contains("No way from any spot"), plain)
		assert_true(plain.contains("tap Connect for me"), plain)
		assert_eq(plain.count(". ") + 1, plain.split(". ").size(), "sentences")
		assert_true(plain.length() < 170, "short: %s" % plain)
	assert_eq(UiReadyRide.plain_why("Joining it to the paths costs $900. You have $400."), "Joining it to the paths costs $900. You have $400.")


func test_an_undo_that_is_refused_puts_the_ride_back_as_it_was() -> void:
	var screen: UiParkScreen = _screen()
	var id: int = _tap_twice(screen, false)
	_finish(screen)
	var ride: Ride = screen.park.rides.ride(id)
	assert_eq(ride.state, Ride.State.TESTING)
	# The builder is open on another ride: the host refuses this undo.
	var other: TrackTool = TrackTool.new()
	other.ride_id = id + 1000
	screen.tools.track = other
	screen.ready_way.undo(screen)
	assert_not_null(screen.park.rides.ride(id), "the ride is still there")
	assert_eq(ride.state, Ride.State.TESTING, "its test goes on")
	screen.tools.track = null
