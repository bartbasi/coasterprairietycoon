# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/tools/finger_house.gd"
## Wall pieces by finger (FEATURES F26, UX 5.3 "On a wall"), with real
## touches in a window on the real park screen: pick a poster from the
## scenery sheet, tap a wall, tap it again for the other side, pick a neon
## sign and drag it along the row, then take the poster off with Demolish.
## The walls themselves are set up by commands; finger_house tests those.
##     bash scripts/gpu.sh 300 --path . --script res://tests/tools/finger_wall.gd -- --device=fold
## Options after "--": --device=fold,cover,phone --out=user://finger_wall/
## Exit code 0 means every check passed.

const POSTER: String = "poster_fair"
const NEON: String = "neon_star"


func _initialize() -> void:
	_guard = FingerGuard.new("finger wall")
	_out = "user://finger_wall/"
	super._initialize()


func _house(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var park: Park = screen.park
	if not await _aim(screen, cam, device):
		return
	# The row of walls on the plot's side toward the camera.
	var side: int = _door_side
	var row_y: int = _y0 + 2 if side == 0 else _y0 - 1
	var walls: Array[Vector2i] = []
	for x: int in range(_x0, _x0 + 3):
		var t: Vector2i = Vector2i(x, row_y)
		if park.execute(WorldArea.scenery_place_edge(WALL, t.x, t.y, side, 0)).ok:
			walls.append(t)
	_say(device, "walls", walls.size() == 3, "3 walls set up (%d)" % walls.size())
	if walls.size() < 3:
		return
	await _frames(3)
	_touches = 0

	# 1. Pick a poster and tap the first wall: it hangs on the side we see.
	if not await _choose(screen, device, POSTER):
		return
	var undo0: int = _undo(screen)
	var at: Vector2 = _face(screen, walls[0], side, 0)
	_touch(0, at, true)
	await _frames(3)
	var ghost: String = str(screen.tools.info().get("text", ""))
	_say(device, "ghost words", ghost.contains("$") and _faces(park, POSTER) == 0, "the price shows while the finger is down, nothing hung yet: \"%s\"" % ghost)
	_touch(0, at, false)
	_touches += 1
	await _frames(6)
	# The wall stands on the near tile's far edge, so the side we see faces
	# its own tile: face 0.
	var seen: int = park.world.face_piece(walls[0], side, 0, 0)
	_say(device, "poster", _faces(park, POSTER) == 1 and seen != 0, "one tap hangs it on the side the camera sees (%d, seen side %s): \"%s\"" % [_faces(park, POSTER), str(seen != 0), str(screen.tools.info().get("text", ""))])
	await _snap("%s_1_poster" % device)

	# 2. Tap the same wall again: the other side.
	await _tap_at(_face(screen, walls[0], side, 0))
	_say(device, "other side", park.world.faces_on(walls[0], side, 0).size() == 2, "the second tap fills the other side (%d on the wall)" % park.world.faces_on(walls[0], side, 0).size())
	await _snap("%s_2_both_sides" % device)

	# 3. Pick a neon sign and drag it along the other two walls.
	if not await _choose(screen, device, NEON):
		return
	var a: Vector2 = Vector2(_x0 + 1.15, row_y)
	var b: Vector2 = Vector2(_x0 + 2.85, row_y)
	var text: String = await _stroke(screen, [a, b] as Array[Vector2], World.EDGE_LEVEL_M * 0.5)
	_say(device, "row", _faces(park, NEON) == 2, "one drag hangs one on each wall (%d): \"%s\"" % [_faces(park, NEON), text])
	_say(device, "row words", text.contains("2 pieces"), "the row's price before the finger lifts: \"%s\"" % text)
	_say(device, "undo steps", _undo(screen) - undo0 == 3, "tap, tap, drag: 3 undo steps (%d)" % (_undo(screen) - undo0))
	await _snap("%s_3_neon_row" % device)

	# 4. Take the poster we see off with Demolish: the wall stays.
	await _close(screen)
	await _tap_hud(screen, &"demolish")
	var wall_id: int = park.world.edge_piece(walls[0], side, 0)
	await _tap_at(_face(screen, walls[0], side, 0))
	var demolisher: DemolishTool = screen.tools.demolisher as DemolishTool
	var marked: String = ""
	for m: Dictionary in demolisher.marks:
		marked += "%s " % _def(park, int(m["id"]))
	_say(device, "mark", marked.strip_edges() == POSTER, "a tap on the poster marks the poster, not the wall (%s): \"%s\"" % [marked, str(demolisher.info().get("text", ""))])
	await _snap("%s_4_marked" % device)
	await _tap(screen.tool_bar.confirm_button)
	_say(device, "taken off", _faces(park, POSTER) == 1 and not park.world.scenery_item(wall_id).is_empty(), "one poster left, the wall stands (%d)" % _faces(park, POSTER))
	screen.tools.close_tool()
	await _frames(2)
	_report.append("%s: poster, other side, neon row and one off in %d touches" % [device, _touches])


## Opens the scenery sheet, taps the item's theme chip and kind chip when
## they are not chosen yet, then the card's Place button.
func _choose(screen: UiParkScreen, device: String, def_id: String) -> bool:
	await _close(screen)
	await _tap_hud(screen, &"scenery")
	var sheet: UiBuildSheet = null
	for layer: Control in screen.layers:
		if layer is UiBuildSheet:
			sheet = layer as UiBuildSheet
	if sheet == null:
		_say(device, def_id, false, "the scenery sheet did not open")
		return false
	await _frames(4)
	var def: SceneryDef = screen.park.defs.scenery_item(def_id)
	for word: String in [UiCatalog.theme_words(def.theme), UiCatalog.scenery_kind(def)]:
		var chip: UiButton = null
		for b: Node in sheet.find_children("*", "UiButton", true, false):
			var button: UiButton = b as UiButton
			# The theme chip may say more ("Fairground" for the fair theme).
			if button.look == UiButton.Look.CHIP and button.label.begins_with(word) and button.is_visible_in_tree():
				chip = button
		if chip != null and not chip.active:
			await _tap(chip)
			await _frames(3)
	var card: Control = null
	for c: Node in sheet.find_children("*", "PanelContainer", true, false):
		if (c as Control).get_meta(&"def_id", "") == def_id:
			card = c as Control
	if card == null:
		var chips: PackedStringArray = PackedStringArray()
		for b0: Node in sheet.find_children("*", "UiButton", true, false):
			if (b0 as UiButton).look == UiButton.Look.CHIP and (b0 as UiButton).is_visible_in_tree():
				chips.append(("*" if (b0 as UiButton).active else "") + (b0 as UiButton).label)
		var cards: PackedStringArray = PackedStringArray()
		for c0: Node in sheet.find_children("*", "PanelContainer", true, false):
			if (c0 as Control).has_meta(&"def_id"):
				cards.append(str((c0 as Control).get_meta(&"def_id")))
		_say(device, def_id, false, "no card for %s under %s, %s. Chips: %s. Cards: %s" % [def_id, UiCatalog.theme_words(def.theme), UiCatalog.scenery_kind(def), ", ".join(chips), ", ".join(cards)])
		return false
	var scroll: ScrollContainer = null
	var up: Node = card.get_parent()
	while up != null and scroll == null:
		scroll = up as ScrollContainer
		up = up.get_parent()
	if scroll != null:
		var before: Vector2 = Vector2(scroll.scroll_horizontal, scroll.scroll_vertical)
		scroll.ensure_control_visible(card)
		await _frames(3)
		var moved: Vector2 = (Vector2(scroll.scroll_horizontal, scroll.scroll_vertical) - before).abs()
		_touches += ceili(maxf(moved.x / maxf(1.0, scroll.size.x), moved.y / maxf(1.0, scroll.size.y)))
	var go: UiButton = null
	for b2: Node in card.find_children("*", "UiButton", true, false):
		if (b2 as UiButton).label.begins_with("Place"):
			go = b2 as UiButton
	if go == null or go.disabled:
		_say(device, def_id, false, "the %s card has no Place button to tap" % def_id)
		return false
	await _tap(go)
	await _frames(3)
	var ok: bool = screen.tools.placer is FaceTool and str(screen.tools.placer.def_id) == def_id
	_say(device, "pick " + def_id, ok, "Place on the card opens the wall piece tool")
	return ok


func _faces(park: Park, def_id: String) -> int:
	var n: int = 0
	for id: int in park.world.face_ids():
		if str(park.world.scenery_item(id).get("def", "")) == def_id:
			n += 1
	return n


func _say(device: String, what: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger wall: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, what, text])
	if not ok:
		_failed += 1
