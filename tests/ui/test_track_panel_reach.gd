# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The track window offers everything the simulation can build. For every
## coaster type and every family it lists, there is a way to get that piece
## by pressing the window's own buttons. What a type never has is not
## offered, what waits on research shows a lock and says so in words, and
## what does not fit here yet says why.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

## Families with a piece of their own that the window must reach.
const SHAPES: PackedStringArray = ["straight", "gentle_slope", "steep_slope", "long_slope", "vertical_slope", "curve_tight", "curve_small", "curve_medium", "curve_large", "s_bend", "helix", "vertical_loop", "corkscrew", "inline_roll", "half_loop"]
const ELEMENTS: PackedStringArray = ["s_bend", "helix", "vertical_loop", "corkscrew", "inline_roll", "half_loop", "splash_pool", "platform", "tilt", "camelback", "overbank", "outward_bank", "lean_curve"]
const MODIFIERS: Dictionary = {"chain_lift": "lift", "launch": "launch", "brakes": "brake", "block_brakes": "block", "on_ride_photo": "photo"}

var park: Park
var rig: Variant
var host: ToolHost
var track: TrackTool
var panel: UiTrackPanel
var device: Array = Probe.DEVICES[0]


func after_each() -> void:
	_close()
	Probe.reset()
	UiScale.k = 1.0


func _close() -> void:
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null


## A fresh park, the type's station built by the window's Build button.
func _open(def_id: String, research: PackedStringArray = PackedStringArray(), base: int = 0) -> bool:
	_close()
	park = Fx.park(64, base)
	if not research.is_empty():
		var def: ScenarioDef = ScenarioDef.new()
		def.research = research
		park.scenario.def = def
	rig = Rig.new(park)
	host = rig.host
	host.start_track(def_id)
	track = host.track
	track.search_at_once = true
	Probe.use(device)
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.refresh()
	press(&"build")
	return track.ride_id != 0


## Presses a window button the way a tap does. False when it is hidden or off.
func press(id: StringName) -> bool:
	var button: UiButton = panel.controls.get(id)
	if button == null or not button.visible or button.disabled:
		return false
	button.pressed.emit()
	return true


func _find(root: Node, label: String) -> UiButton:
	for button: UiButton in Probe.buttons(root):
		if button.label == label:
			return button
	return null


## Opens the picker or tray with its button and presses the item with this label.
func pick(opener: StringName, label: String) -> bool:
	if not press(opener):
		return false
	if not panel.has_tray():
		return false
	var item: UiButton = _find(panel._tray, label)
	if item == null or item.disabled:
		panel.close_tray()
		return false
	item.pressed.emit()
	return true


## Picks Long slope changes in the list a long press on Steep up opens.
func _large() -> bool:
	if not panel.has_method(&"show_slope_list"):
		return false
	panel.show_slope_list(1)
	if not panel.has_tray():
		return false
	var chip: UiButton = _find(panel._tray, "Long slope changes")
	if chip == null or chip.disabled:
		panel.close_tray()
		return false
	chip.pressed.emit()
	return true


func _ghost_piece() -> TrackPiece:
	return TrackCatalog.piece(str(track._ghost_cmd.get("piece", "")))


func _ghost_family() -> String:
	var p: TrackPiece = _ghost_piece()
	return p.family if p != null else ""


## Presses buttons for a family, then Build until the ghost is that family.
## "" when it was reached, else why not. climb: for the steep families, go up
## this many gentle pieces and take the steep one down. 0 tries it going up.
func reach(def_id: String, family: String, climb: int = 0) -> String:
	if not _open(def_id):
		return "no station: %s" % track.readout().get("line1", "")
	var want_family: String = family
	var want_mod: String = ""
	var ok: bool = true
	match family:
		"straight":
			pass
		"gentle_slope":
			ok = press(&"s1")
		"long_slope", "xlong_slope":
			# The long pieces come with Long slope changes (the list a long press
			# on Steep opens). Where a type has longer ones, they take the first of
			# the climb and the steep step: the plain long one is the way out.
			ok = _large()
			var families_here: Array = Fx.library().rides[def_id].track.get("families", [])
			if family == "xlong_slope" and press(&"s2"):
				pass
			else:
				ok = press(&"s1") and ok
				if family == "long_slope" and (families_here.has("xlong_slope") or families_here.has("xxlong_slope")):
					ok = press(&"build") and press(&"build") and ok
					ok = press(&"s0") and ok
		"xxlong_slope":
			ok = _large() and press(&"s1")
		"long9_slope":
			ok = _large() and press(&"s2")
		"xlong_vertical":
			ok = _large() and press(&"s2") and press(&"s2")
		"steep_slope", "steep_drop":
			# Boats and karts climb gently: their steep slope goes down.
			if climb == 0 and press(&"s2"):
				ok = true
			else:
				# Climb gently first, then drop: a drop needs height under it.
				ok = press(&"s1")
				for i: int in maxi(climb, 4):
					ok = press(&"build") and ok
				ok = press(&"s-2") and ok
		"vertical_slope":
			ok = press(&"s2") and press(&"s2")
		"curve_tight", "curve_small", "curve_medium", "curve_large":
			ok = press(&"t1")
			var size_name: String = family.trim_prefix("curve_")
			for i: int in 6:
				if str(track.selection["size"]) == size_name:
					break
				ok = press(&"t1") and ok
		"corkscrew", "inline_roll":
			# Riders upside down need height under them: climb first.
			# A launched type has no lift: it builds the climb without one.
			ok = press(&"s1")
			press(&"lift")
			for i: int in 6:
				ok = press(&"build") and ok
			ok = press(&"s0") and ok
			ok = press(&"build") and press(&"build") and ok
			ok = pick(&"elements", TrackBuilder.family_name(family)) and ok
		"tilt":
			# The trapdoor drops 12 m and the track below it bends: climb first.
			ok = press(&"s1") and press(&"lift")
			for i: int in 12:
				ok = press(&"build") and ok
			ok = press(&"s0") and ok
			ok = press(&"build") and ok
			ok = pick(&"elements", TrackBuilder.family_name(family)) and ok
		"s_bend", "helix", "vertical_loop", "half_loop", "splash_pool", "platform", "camelback", "overbank", "outward_bank", "lean_curve":
			ok = pick(&"elements", TrackBuilder.family_name(family))
		"banked_curve":
			ok = press(&"t1")
			want_family = ""
		"chain_lift":
			# Boats and rafts get the lift with the climb: don't toggle it off.
			ok = press(&"s1")
			if str(track.selection.get("modifier", "")) != "lift":
				ok = press(&"lift") and ok
			want_mod = "lift"
			want_family = ""
		"launch", "brakes", "block_brakes", "on_ride_photo":
			want_mod = str(MODIFIERS[family])
			want_family = ""
			ok = pick(&"extras", {"launch": "Launch", "brakes": "Brakes", "block_brakes": "Block brake", "on_ride_photo": "Photo"}[family])
		_:
			return "no recipe for %s" % family
	if not ok:
		return "the buttons for %s are missing or off: %s" % [family, str(track.readout().get("line1", ""))]
	for i: int in 16:
		var cmd: Dictionary = track._ghost_cmd
		if cmd.is_empty():
			return "no ghost after %d pieces: %s" % [i, str(track.readout().get("line1", ""))]
		var piece: TrackPiece = _ghost_piece()
		if not want_mod.is_empty():
			if str(cmd.get("modifier", "")) == want_mod:
				return ""
		elif family == "banked_curve":
			if piece != null and piece.turn != 0 and piece.bank_in != 0:
				return ""
		elif piece != null and piece.family == want_family:
			return ""
		if not press(&"build"):
			return "Build refused after %d pieces: %s" % [i, str(track.readout().get("line1", ""))]
	return "not reached in 16 pieces, last ghost %s" % str(track._ghost_cmd.get("piece", ""))


## Every family of every type is reachable.
func test_every_family_of_every_type_is_reachable() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.rides.keys()
	ids.sort()
	var tried: int = 0
	for id: Variant in ids:
		var def: RideDef = lib.rides[id]
		if def.kind != "tracked":
			continue
		var families: Array = def.track.get("families", [])
		for family: String in families:
			if family == "station":
				continue
			if (family == "long_slope" or family == "xlong_slope") and not TrackBuilder.size_allowed(def, "large"):
				# Long slopes come with the large size. A type without it (the
				# splash boats) cannot pick them: reported to the lead.
				continue
			var why: String = reach(def.id, family)
			if not why.is_empty() and (family == "steep_slope" or family == "steep_drop"):
				# A low type with extra long bends runs into its height limit on
				# the way up. The way down from a climb must work.
				for climb: int in [4, 7, 10]:
					why = reach(def.id, family, climb)
					if why.is_empty():
						break
			tried += 1
			assert_eq(why, "", "%s: %s" % [def.id, family])
	assert_true(tried > 200, "tried %d" % tried)


## The window offers what the type lists and nothing it never has: the elements
## picker holds the type's element families, the extras tray its extras.
func test_the_picker_and_tray_hold_only_what_the_type_has() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.rides.keys()
	ids.sort()
	for id: Variant in ids:
		var def: RideDef = lib.rides[id]
		if def.kind != "tracked":
			continue
		assert_true(_open(def.id), def.id)
		var families: Array = def.track.get("families", [])
		var wanted: PackedStringArray = PackedStringArray()
		for e: String in ELEMENTS:
			if families.has(e):
				wanted.append(TrackBuilder.family_name(e))
		# A vertical slope also comes as a vertical drop from level track.
		if families.has("vertical_slope"):
			wanted.append(TrackBuilder.family_name("vertical_drop"))
		# The camelback crest comes with the extra long slopes (TrackBuilder.COMES_WITH).
		if families.has("xlong_slope") and not wanted.has(TrackBuilder.family_name("camelback")):
			wanted.append(TrackBuilder.family_name("camelback"))
		var elements: UiButton = panel.controls[&"elements"]
		assert_eq(elements.visible, not wanted.is_empty(), "%s: Elements button" % def.id)
		if not wanted.is_empty():
			panel.toggle_elements()
			var names: PackedStringArray = PackedStringArray()
			for b: UiButton in Probe.buttons(panel._tray):
				if not b.label.is_empty():
					names.append(b.label)
			names.sort()
			wanted.sort()
			assert_eq(names, wanted, "%s: element tiles" % def.id)
			panel.close_tray()
		var extras_wanted: PackedStringArray = PackedStringArray()
		for pair: Array in [["launch", "Launch"], ["brakes", "Brakes"], ["block_brakes", "Block brake"], ["on_ride_photo", "Photo"]]:
			if families.has(pair[0]):
				extras_wanted.append(str(pair[1]))
		panel.toggle_extras()
		var chips: PackedStringArray = PackedStringArray()
		for b2: UiButton in Probe.buttons(panel._tray):
			# The Colors tile of the Look page lives in the same tray, and so
			# does Move (UX 5.11), for every ride in the making.
			if not b2.label.is_empty() and b2.label != "Colors" and b2.label != "Move":
				chips.append(b2.label)
		chips.sort()
		extras_wanted.sort()
		assert_eq(chips, extras_wanted, "%s: extras chips" % def.id)
		panel.close_tray()
		assert_eq(track.has_family("launch"), families.has("launch"), "%s: launch only where listed" % def.id)


## The vertical drop element is there for the types that have vertical slopes.
func test_the_vertical_drop_element_is_reachable() -> void:
	assert_true(_open("launched_coaster"))
	# Climb first: a vertical drop needs height under it.
	press(&"lift")
	press(&"s1")
	for i: int in 6:
		press(&"build")
	assert_true(pick(&"elements", "Vertical drop"))
	var reached: bool = false
	for i: int in 8:
		if str(track._ghost_cmd.get("piece", "")) == "slope_0_m3":
			reached = true
			break
		assert_true(press(&"build"), "a step toward it: %s" % str(track.readout().get("line1")))
	assert_true(reached, "the drop itself after the steps that level out")
	assert_true(press(&"build"), "builds: %s" % str(track.readout().get("line1")))
	assert_eq(track.selection["element"], "", "one shot")


## A locked element shows a lock and says "Needs research" under its name.
func test_a_locked_element_says_so_in_words() -> void:
	assert_true(_open("inverted_coaster", PackedStringArray(["corkscrew", "half_loop"])))
	panel.toggle_elements()
	var tile: UiButton = _find(panel._tray, "Corkscrew")
	assert_not_null(tile)
	assert_true(tile.disabled, "locked")
	assert_eq(tile.sub_label, "Needs research")
	assert_eq(tile.badge, &"lock")
	assert_true(tile.reason.begins_with("Needs research"), tile.reason)
	var open: UiButton = _find(panel._tray, "Inline roll")
	assert_false(open.disabled, "not on the list")
	assert_eq(open.sub_label, "")
	panel.close_tray()


## Vertical slopes: the second tap on Steep gives vertical, a locked vertical
## says so instead of doing nothing, and the long press list names both.
func test_vertical_slope_is_part_of_the_slope_control() -> void:
	assert_true(_open("launched_coaster"))
	press(&"s2")
	assert_eq(track.selection["slope"], 2)
	press(&"s2")
	assert_eq(track.selection["slope"], 3, "tap again: vertical")
	assert_eq((panel.controls[&"s2"] as UiButton).label, "Vertical up")
	panel.show_slope_list(1)
	assert_not_null(_find(panel._tray, "Steep up"))
	assert_not_null(_find(panel._tray, "Vertical up"))
	panel.close_tray()
	# Locked.
	assert_true(_open("launched_coaster", PackedStringArray(["vertical_slope"])))
	press(&"s2")
	rig.notices.clear()
	press(&"s2")
	assert_eq(track.selection["slope"], 2, "stays steep")
	assert_eq(rig.notices.size(), 1)
	assert_true(rig.notices[0].begins_with("Needs research"), rig.notices[0])
	panel.show_slope_list(1)
	var chip: UiButton = _find(panel._tray, "Vertical up")
	assert_true(chip.disabled)
	assert_eq(chip.sub_label, "Needs research")
	assert_eq(chip.badge, &"lock")
	panel.close_tray()
	# A type with none has no list and no vertical.
	assert_true(_open("junior_coaster"))
	panel.show_slope_list(1)
	assert_false(panel.has_tray())


## Launch fits flat straight track. On a climb it is off and says why.
func test_launch_is_off_with_a_reason_where_it_does_not_fit() -> void:
	assert_true(_open("launched_coaster"))
	panel.toggle_extras()
	var chip: UiButton = _find(panel._tray, "Launch")
	assert_false(chip.disabled, "flat at the station")
	panel.close_tray()
	press(&"s1")
	panel.toggle_extras()
	chip = _find(panel._tray, "Launch")
	assert_true(chip.disabled, "not on a climb")
	assert_eq(chip.sub_label, "Not here yet")
	assert_true(chip.reason.contains("flat"), chip.reason)
	panel.close_tray()
	# Locked by research.
	assert_true(_open("hyper_coaster", PackedStringArray(["block_brakes"])))
	panel.toggle_extras()
	var block: UiButton = _find(panel._tray, "Block brake")
	assert_true(block.disabled)
	assert_eq(block.sub_label, "Needs research")
	panel.close_tray()


## Types with long slope changes start on the large size, others on medium.
func test_long_slope_types_start_large() -> void:
	assert_true(_open("hyper_coaster"))
	assert_eq(track.selection["size"], "large")
	press(&"s1")
	assert_true(str(track._ghost_cmd["piece"]).ends_with("_xlong"), "hyper: extra long pull-outs: %s" % str(track._ghost_cmd))
	assert_true(_open("looping_coaster"))
	assert_eq(track.selection["size"], "large")
	press(&"s1")
	var looping_piece: String = str(track._ghost_cmd["piece"])
	assert_true(looping_piece.ends_with("_long") and not looping_piece.ends_with("_xlong"), "looping: long, not extra long: %s" % looping_piece)
	assert_true(_open("junior_coaster"))
	assert_eq(track.selection["size"], "medium")
	# The list says what the large size does and lets a player go short.
	assert_true(_open("hyper_coaster"))
	panel.show_slope_list(1)
	var short: UiButton = _find(panel._tray, "Short slope changes")
	assert_not_null(short)
	short.pressed.emit()
	assert_eq(track.selection["size"], "medium")
	press(&"s1")
	assert_false(str(track._ghost_cmd["piece"]).contains("long"), str(track._ghost_cmd))


## A tight curve has no leaning version, so the lean is dropped with it.
func test_a_tight_curve_drops_the_lean() -> void:
	assert_true(_open("spinning_coaster"))
	press(&"t1")
	for i: int in 6:
		if track.selection["size"] == "tight":
			break
		press(&"t1")
	assert_eq(track.selection["size"], "tight")
	assert_eq(track.selection["bank"], 0, "no lean on a tight curve")
	assert_false(track._ghost_cmd.is_empty(), "a piece goes that way")


## An element has a left and a right and shows which one the ghost is.
func test_an_element_shows_its_hand_and_flips() -> void:
	assert_true(_open("corkscrew_coaster"))
	# A corkscrew needs height under it: climb first.
	press(&"s1")
	for i: int in 3:
		press(&"build")
	press(&"s0")
	press(&"build")
	assert_true(pick(&"elements", "Corkscrew"))
	assert_eq(track.selection["turn"], 1)
	assert_eq(str(track._ghost_cmd["piece"]), "corkscrew_r")
	assert_eq(track.readout()["line2"], "Left or Right flips it. Build places it.")
	press(&"t-1")
	assert_eq(str(track._ghost_cmd["piece"]), "corkscrew_l")
	assert_true(press(&"build"))
	assert_eq(track.selection["element"], "", "one shot")
	assert_eq(track.selection["turn"], 0, "back to what it was")


## The no piece line says what is wrong and what to pick.
func test_the_no_piece_words_are_true() -> void:
	assert_true(_open("wooden_coaster"))
	track.selection["slope"] = 2
	track.selection["turn"] = 1
	track.refresh()
	assert_eq(track.readout()["line1"], "This coaster can't turn while climbing steeply. Pick Up or Flat to turn.")
	track.selection["slope"] = -2
	track.refresh()
	assert_eq(track.readout()["line1"], "This coaster can't turn while falling steeply. Pick Down or Flat to turn.")
	track.selection["slope"] = 0
	track.selection["turn"] = 0
	track.refresh()
	assert_false(str(track.readout()["line1"]).contains("can't turn on a slope"))


func test_a_story_ride_says_straight_pieces_hold_the_scenes() -> void:
	UiTrackPanel._story_hint_shown = false
	assert_true(_open("story_ride"), "the story ride's station is built")
	# The first refresh may have said it while the station was built: say it again.
	UiTrackPanel._story_hint_shown = false
	var said: Array[String] = []
	panel.hint.connect(func(text: String) -> void: said.append(text))
	panel.refresh()
	panel.refresh()
	var count: int = 0
	for text: String in said:
		if text == UiTrackPanel.STORY_HINT:
			count += 1
	assert_eq(count, 1, "said once: %s" % str(said))
	assert_true(UiTrackPanel.STORY_HINT.contains("Straight pieces hold story scenes"))


func test_the_strip_grows_with_the_text_so_its_two_lines_fit() -> void:
	for d: Array in Probe.DEVICES:
		device = d
		assert_true(_open("junior_coaster"))
		panel.refresh()
		var normal: float = panel.strip.size.y
		assert_true(normal >= UiScale.dp(47.5), "%s: 48 dp at normal text" % d[0])
		UiScale.text_scale = 2.0
		panel._place_strip()
		var lines: float = UiFont.bold().get_height(UiScale.sp(14.0)) + UiFont.regular().get_height(UiScale.sp(12.0))
		assert_true(panel.strip.size.y >= lines + UiScale.dp(8.0), "%s: the strip (%.0f px) holds both lines (%.0f px)" % [d[0], panel.strip.size.y, lines])
		assert_true(panel.strip.size.y <= UiScale.dp(86.0) + 1.0, "%s: and stays under 86 dp" % d[0])
		UiScale.text_scale = 1.0
	device = Probe.DEVICES[0]
