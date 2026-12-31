# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/capture/seventh_round.gd"
## The eighth QA round. By finger only. Windowed, one at a time:
##
##   bash tools/capture/eighth_round.sh window 600 --park=s03 --part=land
##
## --part= (comma list): land (all six land modes by finger, folding with a pick pending),
## station (the amber line of the station ghost), tapfix (a failed test, the strip's
## Tap here, folding with the card up), closing (a ride closed while its train is out),
## goal (the goal's words in a park and on a ride), newbie (a player who reads nothing
## and taps only the one obvious button), and the seventh round's parts: hills, cards,
## shapes, cover, life.
## Lines: R8| notes, FINDING| findings.


func _init() -> void:
	_out = "res://docs/soak/eighth/"


func _run() -> void:
	await f.frames(2)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	f.game_root.add_child(main)
	_main = main
	await f.frames(2)
	print("FH| window %s, logical %s, dp scale %.3f" % [root.size, f.visible_size(), UiScale.k])
	var up: bool = await f.until(func() -> bool: return main.get_node_or_null("AppShell") != null, 90.0)
	if not up:
		f.finding("Critical", "lead", "The app shell never loaded", "After 90 s the front door is still the only screen.")
		_finish(2)
		return
	_shell = main.get_node("AppShell")
	await f.seconds(1.0)
	await _enter_park()
	if _park_screen() == null:
		f.finding("Critical", "ui-dev", "The park did not open", "No park screen (%s)." % _park_kind)
		_finish(2)
		return
	if OS.get_cmdline_user_args().has("--fast4") or (not _part.split(",").has("newbie") and not _part.split(",").has("goal") and not _part.split(",").has("gates")):
		await _tap("4x")
	for part: String in ["goal", "land", "water", "warn", "hand", "hillfin", "gates", "station", "tapfix", "closing", "hills", "cards", "shapes", "cover", "life", "newbie"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"goal":
					await _task("the goal's words", _t8_goal)
				"water":
					await _task("water by finger", _t8_water)
				"land":
					await _task("the six land modes", _t8_land)
				"gates":
					await _task("First Gates, following the hints", _first_gates)
				"hillfin":
					await _task("Finish it for me on a hillside", _t8_hillfin)
				"hand":
					await _task("a hand built hill coaster", _hill_hand)
				"warn":
					await _task("warned station spots", _t8_warn)
				"station":
					await _task("the station's amber line", _t8_station)
				"tapfix":
					await _task("a failed test and Tap here", _t8_tapfix)
				"closing":
					await _task("a ride closed with its train out", _t8_closing)
				"hills":
					await _task("a hilly park", _t7_hills)
				"cards":
					await _task("cards up while the window changes shape", _t7_cards)
				"shapes":
					await _task("the window changes shape", _t7_shapes)
				"cover":
					await _task("cards on the phone screen", _t7_cover)
				"life":
					await _task("the app put away and back", _t7_life)
				"newbie":
					await _task("a player who reads nothing", _t8_newbie)
	_finish(0)


func _p8(text: String) -> void:
	print("R8| %s" % text)


func _land_bar() -> UiLandBar:
	return _park_screen().get("land_bar") as UiLandBar


func _hsum(r: Rect2i) -> int:
	var w: World = _park().world
	var total: int = 0
	for y: int in range(r.position.y, r.end.y + 1):
		for x: int in range(r.position.x, r.end.x + 1):
			total += w.corner(x, y)
	return total


func _hspread(r: Rect2i) -> int:
	var w: World = _park().world
	var lo: int = 9999
	var hi: int = -9999
	for y: int in range(r.position.y, r.end.y + 1):
		for x: int in range(r.position.x, r.end.x + 1):
			lo = mini(lo, w.corner(x, y))
			hi = maxi(hi, w.corner(x, y))
	return hi - lo


## An owned tile, the nearest to a wish, with 2 tiles of owned land round it.
func _owned_near(wish: Vector2i) -> Vector2i:
	var w: World = _park().world
	var best: Vector2i = wish
	var best_d: int = 999999
	for y: int in range(3, w.height - 3):
		for x: int in range(3, w.width - 3):
			var ok: bool = true
			for dy: int in range(-2, 3):
				for dx: int in range(-2, 3):
					if not w.is_owned(Vector2i(x + dx, y + dy)) or w.is_water(Vector2i(x + dx, y + dy)):
						ok = false
			if not ok:
				continue
			var d: int = absi(x - wish.x) + absi(y - wish.y)
			if d < best_d:
				best_d = d
				best = Vector2i(x, y)
	return best


func _sale_near(wish: Vector2i) -> Vector2i:
	var w: World = _park().world
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = 999999
	for y: int in range(1, w.height - 1):
		for x: int in range(1, w.width - 1):
			var t: Vector2i = Vector2i(x, y)
			if not w.is_for_sale(t):
				continue
			var d: int = absi(x - wish.x) + absi(y - wish.y)
			if d < best_d:
				best_d = d
				best = t
	return best


func _bar_state(tag: String) -> void:
	var lb: UiLandBar = _land_bar()
	var out: PackedStringArray = PackedStringArray()
	var all: Array[UiButton] = []
	all.append_array(lb.mode_buttons)
	all.append_array([lb.size_button, lb.step_button, lb.down_button, lb.up_button])
	all.append_array(lb.surface_buttons)
	for b: UiButton in all:
		if b != null and b.is_visible_in_tree():
			var c: Control = f.covered_by(b)
			out.append("%s%s%s" % [b.label if b.label != "" else str(b.icon), "" if _in_view(b) else " OUT" , "" if c == null else " COVERED by " + c.name])
	_p8("%s: window %s, land bar buttons: %s" % [tag, str(root.size), ", ".join(out)])


## The pending pick's words and the confirm button.
func _pick_state(tag: String) -> void:
	var lb: UiLandBar = _land_bar()
	var cb: UiButton = _bar().confirm_button
	_p8("%s: tool selection %s steps %d | confirm '%s' off %s %s in view %s | said '%s'" % [tag, str(lb.tool.selection) if lb.tool != null else "-", lb.tool.steps if lb.tool != null else 0, cb.label if cb != null else "none", str(cb.disabled) if cb != null else "-", cb.reason if cb != null else "", str(_in_view(cb)), lb.tool.status_text().substr(0, 150) if lb.tool != null else ""])


func _mode_tap(i: int) -> void:
	var lb: UiLandBar = _land_bar()
	var b: UiButton = lb.mode_buttons[i]
	if not b.is_visible_in_tree() or not _in_view(b) or f.covered_by(b) != null:
		f.finding("High", "ui-dev", "Land mode %s cannot be tapped (%s)" % [UiLandBar.MODE_KEYS[i], "hidden" if not b.is_visible_in_tree() else ("off screen" if not _in_view(b) else "covered")], "Window %s." % str(root.size), f.last_shot)
		b.pressed.emit()
		return
	await f.tap_button(b)
	await f.seconds(0.4)


func _t8_land() -> void:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
	await _close_tool()
	await _clear()
	await _tap("Land")
	await f.seconds(0.8)
	await _dump("l_open")
	_bar_state("open (Raise)")
	var cash0: int = p.finance.cash
	# 1. Raise: tap, two ups, fold, confirm.
	await _mode_tap(0)
	var spot: Vector2i = _owned_near(a + _inward() * 6)
	var rect: Rect2i = Rect2i(spot - Vector2i(1, 1), Vector2i(3, 3))
	_p8("raise at %s, corners sum %d spread %d" % [str(spot), _hsum(rect), _hspread(rect)])
	await _bring(spot)
	await f.tap(_tile_screen(spot))
	await f.seconds(0.6)
	_pick_state("raise picked")
	await f.shot("l_raise_picked")
	var lb: UiLandBar = _land_bar()
	var hs0: int = _hsum(rect)
	for k: int in 2:
		await f.tap_button(lb.up_button)
		await f.seconds(0.3)
	_pick_state("raise after 2 ups")
	await _shape(true)
	_bar_state("raise pending, cover")
	_pick_state("raise pending, cover")
	await f.shot("l_raise_cover")
	var cb: UiButton = _bar().confirm_button
	if cb != null and cb.is_visible_in_tree() and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.8)
	_p8("raise done on the cover: corners %d -> %d, cash %d -> %d" % [hs0, _hsum(rect), cash0, p.finance.cash])
	await _shape(false)
	await f.shot("l_raise_done")
	# Raise by dragging up on the same pick (a second spot).
	var spot2: Vector2i = spot + Vector2i(5, 0)
	await _bring(spot2)
	await f.tap(_tile_screen(spot2))
	await f.seconds(0.5)
	var from: Vector2 = _tile_screen(spot2)
	await f.drag([from, from + Vector2(0.0, -90.0)], 10)
	await f.seconds(0.5)
	_pick_state("raise by dragging up 90 px")
	await f.shot("l_raise_drag")
	var rect2: Rect2i = Rect2i(spot2 - Vector2i(1, 1), Vector2i(3, 3))
	var hs2: int = _hsum(rect2)
	cb = _bar().confirm_button
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.6)
	_p8("raise by drag: corners %d -> %d" % [hs2, _hsum(rect2)])
	# 2. Level: on the edge of the new block.
	await _mode_tap(1)
	var lspot: Vector2i = spot + Vector2i(2, 0)
	var lrect: Rect2i = Rect2i(lspot - Vector2i(1, 1), Vector2i(3, 3))
	await _bring(lspot)
	await f.tap(_tile_screen(lspot))
	await f.seconds(0.5)
	_p8("level at %s: spread %d before" % [str(lspot), _hspread(lrect)])
	_pick_state("level picked")
	await f.shot("l_level_picked")
	cb = _bar().confirm_button
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.7)
	_p8("level done: spread %d after, cash %d" % [_hspread(lrect), p.finance.cash])
	# 3. Smooth: on the other block's edge.
	await _mode_tap(2)
	var sspot: Vector2i = spot2 + Vector2i(2, 0)
	var srect: Rect2i = Rect2i(sspot - Vector2i(1, 1), Vector2i(3, 3))
	await _bring(sspot)
	await f.tap(_tile_screen(sspot))
	await f.seconds(0.5)
	_p8("smooth at %s: spread %d before" % [str(sspot), _hspread(srect)])
	_pick_state("smooth picked")
	cb = _bar().confirm_button
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.7)
	_p8("smooth done: spread %d after" % _hspread(srect))
	await f.shot("l_smooth_done")
	# 4. Water, on the cover shape: pick, one up.
	await _shape(true)
	await _mode_tap(3)
	var wspot: Vector2i = _owned_near(a + _inward() * 12)
	await _bring(wspot)
	await f.tap(_tile_screen(wspot))
	await f.seconds(0.5)
	lb = _land_bar()
	_bar_state("water on the cover")
	if lb.up_button != null and lb.up_button.is_visible_in_tree():
		await f.tap_button(lb.up_button)
		await f.seconds(0.3)
	_pick_state("water picked, one up")
	await f.shot("l_water_cover")
	cb = _bar().confirm_button
	var wet0: bool = w.is_water(wspot)
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.7)
	_p8("water at %s: wet %s -> %s, corner %d" % [str(wspot), str(wet0), str(w.is_water(wspot)), w.corner(wspot.x, wspot.y)])
	await f.shot("l_water_done")
	# 5. Buy.
	await _mode_tap(4)
	var sale: Vector2i = _sale_near(a)
	_p8("buy: land for sale nearest the path end: %s" % str(sale))
	if sale.x >= 0:
		await _bring(sale)
		await f.tap(_tile_screen(sale))
		await f.seconds(0.5)
		_pick_state("buy picked")
		await f.shot("l_buy_cover")
		cb = _bar().confirm_button
		var money0: int = p.finance.cash
		if cb != null and not cb.disabled:
			await f.tap_button(cb)
			await f.seconds(0.7)
		_p8("buy %s: owned %s, cash %d -> %d" % [str(sale), str(w.is_owned(sale)), money0, p.finance.cash])
	await _shape(false)
	# 6. Paint, on the inner shape: sand over six tiles.
	await _mode_tap(5)
	lb = _land_bar()
	if lb.surface_buttons.size() > 2:
		var sb: UiButton = lb.surface_buttons[2]
		_p8("paint: surface chip '%s' visible %s in view %s" % [sb.label, str(sb.is_visible_in_tree()), str(_in_view(sb))])
		await f.tap_button(sb)
		await f.seconds(0.3)
	var pa: Vector2i = _owned_near(a + _inward() * 4)
	var pb: Vector2i = pa + Vector2i(6, 0)
	await _bring(pa)
	var before: int = 0
	for x: int in range(pa.x, pb.x + 1):
		if w.paint.size() > 0 and w.paint[pa.y * w.width + x] == 2:
			before += 1
	await f.drag([_tile_screen(pa), _tile_screen(pb)], 14)
	await f.seconds(0.8)
	var after: int = 0
	for x2: int in range(pa.x, pb.x + 1):
		if w.paint.size() > 0 and w.paint[pa.y * w.width + x2] == 2:
			after += 1
	_p8("paint stroke %s to %s: sand tiles %d -> %d, cash %d, strip words %s" % [str(pa), str(pb), before, after, p.finance.cash, " | ".join(f.all_label_texts()).substr(0, 160)])
	await f.shot("l_paint_done")
	# 7. Undo, three times, from the Undo button.
	for k: int in 4:
		var ub: UiButton = f.button("Undo")
		if ub == null:
			_p8("undo %d: no Undo button, buttons %s" % [k, _buttons_now()])
			break
		var s0: int = _hsum(rect) + _hsum(rect2)
		await f.tap_button(ub)
		await f.seconds(0.8)
		_p8("undo %d: Undo off %s %s, corners %d -> %d, cash %d" % [k, str(ub.disabled), ub.reason, s0, _hsum(rect) + _hsum(rect2), p.finance.cash])
	await f.shot("l_undone")
	# 8. A pick pending while the window turns, in every mode, only checking the confirm survives.
	for i: int in 3:
		await _mode_tap(i)
		var q: Vector2i = _owned_near(a + _inward() * (8 + i))
		await _bring(q)
		await f.tap(_tile_screen(q))
		await f.seconds(0.4)
		_pick_state("turn test mode %d" % i)
		await _shape(true)
		_pick_state("turn test mode %d cover" % i)
		_lost7("land mode %d cover" % i)
		await _shape(false)
		_pick_state("turn test mode %d back" % i)
		await _close_tool()
		await _tap("Land")
		await f.seconds(0.4)
	await _close_tool()
	await _clear()


func _station_probe(tag: String, t: Vector2i) -> void:
	await _bring(t)
	var t0: int = Time.get_ticks_msec()
	await f.tap(_tile_screen(t))
	var strip: UiButton = _panel().controls[&"strip"]
	var bb: UiButton = _panel().controls[&"build"]
	var first_warn: int = -1
	var last: String = ""
	for k: int in 30:
		await f.seconds(0.2)
		last = strip.label
		if strip.icon == &"warn" and first_warn < 0:
			first_warn = Time.get_ticks_msec() - t0
	_p8("[%s] tile %s: strip '%s' icon %s | sub '%s' | Build '%s' off %s | first amber after %d ms" % [tag, str(t), last, str(strip.icon), strip.sub_label.substr(0, 80), bb.label, str(bb.disabled), first_warn])


func _t8_station() -> void:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go == null:
		f.finding("High", "ui-dev", "No New track button for the Wooden Coaster", "", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	# Candidates found from the map: an open spot, next to water, at an owned edge, on a hill foot.
	var open_t: Vector2i = _owned_near(a + _inward() * 8)
	var edge_t: Vector2i = Vector2i(-1, -1)
	var water_t: Vector2i = Vector2i(-1, -1)
	var hill_t: Vector2i = Vector2i(-1, -1)
	for y: int in range(4, w.height - 4):
		for x: int in range(4, w.width - 4):
			var t: Vector2i = Vector2i(x, y)
			if not w.is_owned(t) or w.is_water(t):
				continue
			var d: int = absi(x - a.x) + absi(y - a.y)
			if d > 45:
				continue
			if edge_t.x < 0 and (not w.is_owned(t + Vector2i(3, 0)) or not w.is_owned(t + Vector2i(-3, 0)) or not w.is_owned(t + Vector2i(0, 3)) or not w.is_owned(t + Vector2i(0, -3))):
				edge_t = t
			if water_t.x < 0 and (w.is_water(t + Vector2i(3, 0)) or w.is_water(t + Vector2i(-3, 0)) or w.is_water(t + Vector2i(0, 3)) or w.is_water(t + Vector2i(0, -3))):
				water_t = t
			if hill_t.x < 0 and absi(w.corner(x + 3, y) - w.corner(x, y)) >= 3:
				hill_t = t
	_p8("candidates: open %s, edge %s, water %s, hill %s" % [str(open_t), str(edge_t), str(water_t), str(hill_t)])
	await _station_probe("open", open_t)
	await f.shot("st_open")
	for pair: Array in [["edge", edge_t], ["water", water_t], ["hill", hill_t]]:
		var t2: Vector2i = pair[1]
		if t2.x < 0:
			continue
		await _station_probe(str(pair[0]), t2)
		await f.shot("st_%s" % str(pair[0]))
		if pair[0] == "edge":
			await _turn("st_edge", func() -> String: return "strip '%s' icon %s" % [_strip_text(), str(_panel().controls[&"strip"].icon)])
		# Turn the ghost round, see whether the line follows.
		var tb: UiButton = f.button("Turn")
		if tb != null:
			await f.tap_button(tb)
			await f.seconds(1.0)
			_p8("[%s] after Turn: strip '%s' icon %s" % [str(pair[0]), _strip_text(), str(_panel().controls[&"strip"].icon)])
			await f.shot("st_%s_turned" % str(pair[0]))
	# From a warned spot to an open one: does the line go away, and how fast?
	if water_t.x >= 0 or edge_t.x >= 0:
		var warned: Vector2i = water_t if water_t.x >= 0 else edge_t
		await _station_probe("warned again", warned)
		await _bring(open_t)
		var t0: int = Time.get_ticks_msec()
		await f.tap(_tile_screen(open_t))
		var gone: int = -1
		for k: int in 40:
			await f.seconds(0.1)
			if _panel().controls[&"strip"].icon != &"warn":
				gone = Time.get_ticks_msec() - t0
				break
		_p8("moved to the open spot: amber gone after %d ms, strip '%s'" % [gone, _strip_text()])
		# A drag of the ghost over a warned spot and back.
		await f.drag([_tile_screen(open_t), _tile_screen(warned), _tile_screen(open_t)], 14)
		await f.seconds(1.0)
		_p8("after a drag across the warned spot and back: strip '%s' icon %s" % [_strip_text(), str(_panel().controls[&"strip"].icon)])
		await f.shot("st_dragged")
		# Build there anyway (a warning is not a refusal): does it build and what then?
		await _station_probe("warned (to build)", warned)
		var bb: UiButton = _panel().controls[&"build"]
		if not bb.disabled:
			await _ctl("build")
			await f.seconds(1.0)
			_p8("built on the warned spot: strip '%s', context '%s'" % [_strip_text(), _context_words()])
			await f.shot("st_built_warned")
			await _ctl("s1")
			for i: int in 4:
				await _build_one()
			_p8("after 4 pieces: strip '%s', context '%s', pieces %d" % [_strip_text(), _context_words(), _coaster().track.segments.size() if _coaster() != null else -1])
			await _ctl("context")
			await _finish_wait(60.0)
			_p8("finish from the walled station: %s | strip '%s'" % [_finish_state("walled"), _strip_text()])
			await f.shot("st_finish_walled")
	await _leave_builder()


func _t8_tapfix() -> void:
	var p: Park = _park()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go == null:
		return
	await _press(go)
	await f.seconds(0.8)
	var a: Vector2i = _anchor()
	var tile: Vector2i = _owned_near(a + _inward() * 8)
	await _tap_tile(tile)
	await f.seconds(0.5)
	await _ctl("build")
	await f.seconds(0.6)
	var nr: Ride = _coaster()
	if nr == null or nr.track == null:
		_p8("no station built here; strip '%s'" % _strip_text())
		await _leave_builder()
		return
	await _ctl("s1")
	for i: int in 3:
		await _build_one()
	await _ctl("context")
	await _finish_wait(90.0)
	await _ctl("build")
	await f.seconds(1.0)
	await _close_rounds(10)
	_p8("closed: context '%s' strip '%s'" % [_context_words(), _strip_text()])
	if _context_words() != "Test":
		await _leave_builder()
		return
	for l: TrackSegment in nr.track.segments:
		if l.flags & TrackSegment.FLAG_LIFT != 0:
			l.flags &= ~TrackSegment.FLAG_LIFT
	_p8("SETUP by script: lift flags taken off so the test fails")
	await _ctl("context")
	await f.until(func() -> bool: return nr.track.test_state == TrackRide.TestState.PASSED or nr.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(2.0)
	_p8("test state %d. Buttons %s | words %s" % [nr.track.test_state, _buttons_now(), _card_words().substr(0, 300)])
	await f.shot("tf_card")
	# Close the card without choosing.
	var closers: PackedStringArray = ["Fix it myself", "Keep building", "Not now", "Close"]
	var used: String = ""
	for t: String in closers:
		var b: UiButton = f.button(t, true)
		if b != null and b.is_visible_in_tree() and f.covered_by(b) == null:
			used = t
			await f.tap_button(b)
			await f.seconds(1.0)
			break
	_p8("card closed with '%s': strip '%s' icon %s | sub '%s' | buttons %s" % [used, _strip_text(), str(_panel().controls[&"strip"].icon), _panel().controls[&"strip"].sub_label, _buttons_now()])
	await f.shot("tf_strip")
	var strip: UiButton = _panel().controls[&"strip"]
	# Wait five seconds: does the card come back by itself, or nag?
	await f.seconds(5.0)
	_p8("5 s later: card words '%s'" % _card_words().substr(0, 120))
	await f.tap_button(strip)
	await f.seconds(1.0)
	_p8("after a tap on the strip: card words '%s' | buttons %s" % [_card_words().substr(0, 200), _buttons_now()])
	await f.shot("tf_back")
	# Fold with the card up, then close it and tap the strip on the cover.
	await _shape(true)
	_p8("cover: card words '%s'" % _card_words().substr(0, 200))
	_lost7("failed card, cover")
	await f.shot("tf_cover")
	for t2: String in closers:
		var b2: UiButton = f.button(t2, true)
		if b2 != null and b2.is_visible_in_tree() and f.covered_by(b2) == null:
			await f.tap_button(b2)
			await f.seconds(1.0)
			break
	strip = _panel().controls[&"strip"]
	_p8("cover, card closed: strip '%s' sub '%s' in view %s" % [strip.label, strip.sub_label, str(_in_view(strip))])
	await f.shot("tf_cover_strip")
	await f.tap_button(strip)
	await f.seconds(1.0)
	_p8("cover, after a tap on the strip: card words '%s' | buttons %s" % [_card_words().substr(0, 200), _buttons_now()])
	await f.shot("tf_cover_back")
	await _shape(false)
	_p8("inner again: card words '%s'" % _card_words().substr(0, 200))
	await f.shot("tf_inner_again")
	var cash0: int = p.finance.cash
	var eng: UiButton = f.button("Have the engineer", true)
	if eng != null:
		_p8("engineer button '%s' off %s" % [eng.label, str(eng.disabled)])
		await f.tap_button(eng)
		await f.until(func() -> bool: return nr.track.test_state == TrackRide.TestState.PASSED, 240.0)
		await f.seconds(2.0)
		_p8("engineer: state %d, cash %d -> %d, words '%s'" % [nr.track.test_state, cash0, p.finance.cash, _card_words().substr(0, 200)])
		await f.shot("tf_passed")
	await _leave_builder()


func _guests_of(r: Ride) -> int:
	var p: Park = _park()
	var n: int = 0
	for id: int in p.guests.ids:
		var g: Guest = p.guests.guest(id)
		if g != null and g.state == Guest.State.RIDING and g.goal_id == r.id:
			n += 1
	return n


func _t8_closing() -> void:
	var p: Park = _park()
	await _ready_one(0, false)
	var r: Ride = _coaster()
	if r == null:
		return
	var got: bool = await _riders_on(r, 200.0)
	_p8("riders on: %s, state %d phase %d, riders %d" % [str(got), r.state, r.phase, r.rider_count()])
	await _close_tool()
	await _clear()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(1.0)
	await f.shot("cl_panel")
	var cbtn: UiButton = f.button("Close")
	if cbtn == null:
		_p8("no Close button on the ride page: %s" % _buttons_now())
		f.finding("High", "ui-dev", "No Close button on the ride page", _buttons_now(), f.last_shot)
		return
	# Close just as the train is moving with riders.
	await _wait_state(r, func() -> bool: return r.phase == Ride.Phase.RUNNING and r.rider_count() > 0, 120.0)
	_p8("closing: state %d phase %d riders %d guests riding %d" % [r.state, r.phase, r.rider_count(), _guests_of(r)])
	await f.tap_button(cbtn)
	await f.seconds(0.4)
	await f.shot("cl_after_tap")
	_p8("0.4 s after Close: state %d phase %d riders %d | buttons %s | words %s" % [r.state, r.phase, r.rider_count(), _buttons_now(), " | ".join(f.all_label_texts()).substr(0, 220)])
	var done_at: float = -1.0
	var t0: int = Time.get_ticks_msec()
	for k: int in 80:
		await f.seconds(1.0)
		if k % 8 == 0:
			_p8("+%d s: state %d phase %d riders %d guests riding %d queue %d" % [k + 1, r.state, r.phase, r.rider_count(), _guests_of(r), r.queue.size() if "queue" in r else -1])
		if r.rider_count() == 0 and r.phase == Ride.Phase.IDLE and done_at < 0.0:
			done_at = float(Time.get_ticks_msec() - t0) / 1000.0
			await f.shot("cl_settled")
			break
	_p8("riders off and train home after %.1f s; state %d" % [done_at, r.state])
	_now("after the closing")
	# Open it again.
	var ob: UiButton = f.button("Open")
	if ob != null:
		await f.tap_button(ob)
		await f.seconds(1.0)
		_p8("reopened: state %d, buttons %s" % [r.state, _buttons_now()])
	await _riders_on(r, 120.0)
	_p8("riders again: %d, state %d" % [r.rider_count(), r.state])
	# A flat ride closed while it runs: the first non tracked ride.
	var flat: Ride = null
	for id: int in p.rides.ids:
		var c: Ride = p.rides.ride(id)
		if c != null and not c.is_tracked() and c.state == Ride.State.OPEN:
			flat = c
			break
	if flat != null:
		await _wait_state(flat, func() -> bool: return flat.phase == Ride.Phase.RUNNING and flat.rider_count() > 0, 150.0)
		await _close_panels_loose()
		await _bring(flat.tile)
		await f.tap(_tile_screen(flat.tile))
		await f.seconds(1.0)
		var cb2: UiButton = f.button("Close")
		if cb2 != null:
			await f.tap_button(cb2)
			await f.seconds(0.5)
			_p8("flat ride %s closed while running: state %d phase %d riders %d" % [flat.name, flat.state, flat.phase, flat.rider_count()])
			await f.seconds(12.0)
			_p8("flat ride 12 s later: phase %d riders %d guests riding %d" % [flat.phase, flat.rider_count(), _guests_of(flat)])
			await f.shot("cl_flat")
	await _close_panels_loose()
	await _close_tool()
	await _clear()


func _t8_goal() -> void:
	var p: Park = _park()
	var hud: UiHud = _park_screen().get("hud") as UiHud
	_p8("start: goal chip '%s' (in view %s)" % [hud.goal_button.label, str(_in_view(hud.goal_button))])
	await f.shot("g_start")
	await f.tap_button(hud.goal_button)
	await f.seconds(1.0)
	_p8("goal page words: %s" % " | ".join(f.all_label_texts()).substr(0, 600))
	await f.shot("g_page")
	await _close_panels_loose()
	await _clear()
	# Ready made coasters, and what their pages and the goal page say.
	await _tap("4x")
	for idx: int in [0, 1]:
		await _ready_one(idx, false)
		var r: Ride = _coaster()
		if r == null:
			return
		await _close_tool()
		await _clear()
		await _bring(r.track.station_tile)
		await f.tap(_tile_screen(r.track.station_tile))
		await f.seconds(1.0)
		_p8("ride page of %s (exc %d): words %s" % [r.name, r.excitement, " | ".join(f.all_label_texts()).substr(0, 1600)])
		await f.shot("g_ride%d" % idx)
		await _close_panels_loose()
		await _clear()
		await f.seconds(20.0)
		_p8("chip now %s" % hud.goal_button.label)
		await f.tap_button(hud.goal_button)
		await f.seconds(1.0)
		_p8("goal page after coaster %d: %s" % [idx, " | ".join(f.all_label_texts()).substr(0, 1400)])
		await f.shot("g_page%d" % idx)
		await _close_panels_loose()
		await _clear()



## A player who reads nothing: taps the one lit button, never anything else.
var _pics_done: bool = false


func _t8_newbie() -> void:
	# A player who reads nothing and taps the one lit thing. Idle with a page open:
	# the page is closed, as a player would. --no2x leaves the 2x step alone, so the
	# run shows 1x; --long=N runs N seconds (default 600).
	var p: Park = _park()
	var ps: Control = _park_screen()
	var hud: UiHud = ps.get("hud") as UiHud
	var skip_fast: bool = OS.get_cmdline_user_args().has("--no2x")
	var limit_ms: int = 600000
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--long="):
			limit_ms = int(a.substr(7)) * 1000
	var t0: int = Time.get_ticks_msec()
	var idle: int = 0
	var taps: int = 0
	var last_id: int = 0
	var dark_since: int = -1
	var worst_gap: int = 0
	var seen: Dictionary = {}
	_p8("newbie start (no2x %s, %d s): cash %d guests %d rides %d" % [str(skip_fast), limit_ms / 1000, p.finance.cash, p.guests.ids.size(), p.rides.ids.size()])
	await f.shot("nb_start")
	for step: int in 400:
		if (Time.get_ticks_msec() - t0) > limit_ms:
			break
		var pick: UiButton = null
		var why: String = ""
		var orange: Array[UiButton] = []
		var step_id: String = str(ps.get("_next_step").get("id", "")) if ps.get("_next_step") != null else ""
		for n: Node in f.all_nodes():
			var b: UiButton = n as UiButton
			if b == null or not b.is_visible_in_tree() or b.disabled or f.covered_by(b) != null or b.get_global_rect().size.x < 8.0:
				continue
			if b.name == &"NextStepButton":
				if skip_fast and step_id == "faster":
					continue
				pick = b
				why = "next step " + step_id
				break
			if b.look == UiButton.Look.PRIMARY and b.get_instance_id() != last_id:
				orange.append(b)
		if pick == null and not orange.is_empty():
			orange.sort_custom(func(l: UiButton, r: UiButton) -> bool: return l.get_global_rect().position.y < r.get_global_rect().position.y or (l.get_global_rect().position.y == r.get_global_rect().position.y and l.get_global_rect().position.x < r.get_global_rect().position.x))
			pick = orange[0]
			why = "orange button, %d on screen" % orange.size()
		if pick == null:
			for t: String in ["Got it", "Next", "Continue", "OK", "Okay", "Start", "Yes"]:
				var bt: UiButton = f.button(t)
				if bt != null and bt.is_visible_in_tree() and not bt.disabled and f.covered_by(bt) == null:
					pick = bt
					why = "card button"
					break
		var now_ms: int = Time.get_ticks_msec() - t0
		var now: String = "%ds" % int(now_ms / 1000)
		if pick == null:
			idle += 1
			if dark_since < 0:
				dark_since = now_ms
			var gap: int = int((now_ms - dark_since) / 1000)
			var listed: PackedStringArray = PackedStringArray()
			for st: Dictionary in NextStep.all(p):
				listed.append(str(st.get("id", "")))
			var ms: PackedStringArray = PackedStringArray()
			for mi: int in p.scenario.def.milestones.size():
				var mp: Dictionary = Objectives.milestone_part(p, p.scenario.def, p.scenario.def.milestones[mi])
				ms.append("%d:%s%s" % [mi, str(mp.get("have", mp)), "*" if p.scenario.milestones_done[mi] else ""])
			_p8("milestones %s; stalls %s" % [" ".join(ms), str(p.stalls.ids.size())])
			_p8("%s listed steps: %s, watch has '%s', dismissed %s, goal shut %s, busy %s" % [now, ",".join(listed), str((ps.get("next_watch") as NextStepWatch).current().get("id", "")), str((ps.get("next_watch") as NextStepWatch).dismissed_ids()), str((ps.get("next_watch") as NextStepWatch)._goal_quiet), str(ps.call("_next_busy"))])
			_p8("%s step %d: nothing lit (dark %d s), speed %d, layer %s, tool '%s'. words: %s" % [now, step, gap, _speed(), str(ps.call("has_layer")), _tools().tool_name(), " | ".join(f.all_label_texts()).substr(0, 200)])
			var tp: UiTrackPanel = ps.get("track_panel") as UiTrackPanel
			var builder_up: bool = tp != null and tp.controls.has(&"close") and (tp.controls[&"close"] as UiButton).is_visible_in_tree()
			if gap >= 10 and (builder_up or bool(ps.call("has_layer")) or not _tools().tool_name().is_empty()):
				await _close_panels_loose()
				await _close_tool()
				_p8("%s closed the page or tool" % now)
			await f.seconds(5.0)
			if idle == 3 or gap > 30 and gap < 40:
				await f.shot("nb_idle_%d" % int(now_ms / 1000))
			continue
		if dark_since >= 0:
			var dark: int = int((now_ms - dark_since) / 1000)
			worst_gap = maxi(worst_gap, dark)
			if dark > 30:
				_p8("GAP %d s with nothing lit, ended at %s" % [dark, now])
			dark_since = -1
		if step_id == "first_coaster" and not _pics_done:
			_pics_done = true
			await f.shot("nb_first_coaster_inner")
			await _shape(true)
			await f.shot("nb_first_coaster_cover")
			await _shape(false)
			# The screen was made again for each shape: look for the button again.
			continue
		taps += 1
		seen[why] = int(seen.get(why, 0)) + 1
		last_id = pick.get_instance_id() if not why.begins_with("next step") else 0
		_p8("%s step %d: tap '%s' (%s) | rides %d open %d guests %d cash %d speed %d" % [now, step, pick.label, why, p.rides.ids.size(), _open_count(), p.guests.ids.size(), p.finance.cash, _speed()])
		await f.tap_button(pick)
		await f.seconds(1.5)
		if step % 8 == 7:
			await f.shot("nb_%02d" % step)
	_p8("newbie end after %d s: taps %d, idle polls %d, worst dark stretch %d s" % [int((Time.get_ticks_msec() - t0) / 1000), taps, idle, worst_gap])
	var counts: PackedStringArray = PackedStringArray()
	var keys: Array = seen.keys()
	keys.sort()
	for k: Variant in keys:
		counts.append("%s x%d" % [str(k), int(seen[k])])
	_p8("taps by step: %s" % "; ".join(counts))
	_p8("end state: rides %d open %d, guests %d, cash %d, rating %d, goal chip '%s', date %s" % [p.rides.ids.size(), _open_count(), p.guests.ids.size(), p.finance.cash, p.rating.value, hud.goal_button.label if hud != null and hud.goal_button != null else "", str(p.clock.day_count())])
	await f.shot("nb_end")


func _speed() -> int:
	var ps: Control = _park_screen()
	var runner: Object = ps.get("runner") as Object
	return int(runner.get("speed")) if runner != null else 0


func _open_count() -> int:
	var n: int = 0
	var p: Park = _park()
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN:
			n += 1
	return n


## Water by finger on flat ground, with the picture after each tap.
func _t8_water() -> void:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
	await _close_tool()
	await _clear()
	await _tap("Land")
	await f.seconds(0.6)
	await _mode_tap(3)
	var spot: Vector2i = _owned_near(a + _inward() * 9)
	await _bring(spot)
	var at: Vector2 = _tile_screen(spot)
	_p8("water test at %s, screen %s, ground %d, window %s" % [str(spot), str(at), w.corner(spot.x, spot.y), str(root.size)])
	await f.tap(at)
	await f.seconds(0.5)
	var lb: UiLandBar = _land_bar()
	_pick_state("water picked")
	for k: int in 3:
		await f.tap_button(lb.up_button)
		await f.seconds(0.3)
		_pick_state("water after Up %d" % (k + 1))
	await f.shot("w_three_up")
	for k2: int in 2:
		await f.tap_button(lb.down_button)
		await f.seconds(0.3)
		_pick_state("water after Down %d" % (k2 + 1))
	var cb: UiButton = _bar().confirm_button
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.7)
	_p8("water done: wet %s at %s, corner %d, cash %d" % [str(w.is_water(spot)), str(spot), w.corner(spot.x, spot.y), p.finance.cash])
	await f.shot("w_done")
	await _close_tool()
	await _clear()


## Looks for station spots that warn, by tapping owned tiles, then plays with the first.
func _t8_warn() -> void:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go == null:
		return
	await _press(go)
	await f.seconds(0.8)
	var tt: TrackTool = _tools().track
	var tiles: Array[Vector2i] = []
	for y: int in range(3, w.height - 3, 3):
		for x: int in range(3, w.width - 3, 3):
			if w.is_owned(Vector2i(x, y)) and not w.is_water(Vector2i(x, y)):
				tiles.append(Vector2i(x, y))
	tiles.sort_custom(func(l: Vector2i, r: Vector2i) -> bool: return absi(l.x - a.x) + absi(l.y - a.y) < absi(r.x - a.x) + absi(r.y - a.y))
	_p8("owned sample tiles %d" % tiles.size())
	var warned: Array = []
	var clear_t: Vector2i = Vector2i(-1, -1)
	var tried: int = 0
	for t: Vector2i in tiles:
		if (warned.size() >= 4 and clear_t.x >= 0 and (warned[0] as Array)[0].distance_to(clear_t) >= 9.0) or tried >= 70:
			break
		tried += 1
		await _bring(t)
		await f.tap(_tile_screen(t))
		await f.seconds(0.4)
		var txt: String = tt.station_warning()
		var strip: UiButton = _panel().controls[&"strip"]
		if txt.is_empty():
			if strip.icon == &"check" and (clear_t.x < 0 or (not warned.is_empty() and (warned[0] as Array)[0].distance_to(clear_t) < 9.0)):
				clear_t = t
			continue
		warned.append([t, txt])
		_p8("WARN at %s: '%s' | strip '%s' icon %s | Build off %s" % [str(t), txt, strip.label, str(strip.icon), str(_panel().controls[&"build"].disabled)])
		await f.shot("wn_%d" % warned.size())
	_p8("tried %d, warned %d, first clear %s" % [tried, warned.size(), str(clear_t)])
	if warned.is_empty():
		await _leave_builder()
		return
	var wt: Vector2i = (warned[0] as Array)[0]
	await _bring(wt)
	await f.tap(_tile_screen(wt))
	await f.seconds(0.6)
	var strip2: UiButton = _panel().controls[&"strip"]
	_p8("first warned tile %s: strip '%s' sub '%s' icon %s" % [str(wt), strip2.label, strip2.sub_label, str(strip2.icon)])
	await f.shot("wn_first")
	# Does it nag? Wait, read again, tap the strip.
	await f.seconds(6.0)
	_p8("6 s later: strip '%s' icon %s, toast words %s" % [strip2.label, str(strip2.icon), " | ".join(f.all_label_texts()).substr(0, 160)])
	_p8("(strip not tapped: it opens a Ride stats sheet, seen in the first run) words %s" % " | ".join(f.all_label_texts()).substr(0, 200))
	if _card_words().contains("Ride stats"):
		await _modal_close()
	_p8("after closing the stats sheet: words %s" % " | ".join(f.all_label_texts()).substr(0, 120))
	# Turn it round.
	var tb: UiButton = f.button("Turn")
	if tb != null:
		for k: int in 4:
			await f.tap_button(tb)
			await f.seconds(0.9)
			_p8("Turn %d: strip '%s' icon %s | warning '%s'" % [k + 1, strip2.label, str(strip2.icon), tt.station_warning()])
			if k == 0:
				await f.shot("wn_turned")
	# Fold with the warning up.
	await _turn("wn_fold", func() -> String: return "strip '%s' icon %s in view %s | build off %s" % [_panel().controls[&"strip"].label, str(_panel().controls[&"strip"].icon), str(_in_view(_panel().controls[&"strip"])), str(_panel().controls[&"build"].disabled)])
	# Move to a clear tile: how long until the amber goes?
	if clear_t.x >= 0:
		await _bring(clear_t)
		var t0: int = Time.get_ticks_msec()
		await f.tap(_tile_screen(clear_t))
		var gone: int = -1
		for k2: int in 40:
			await f.seconds(0.1)
			if _panel().controls[&"strip"].icon != &"warn":
				gone = Time.get_ticks_msec() - t0
				break
		_p8("to the clear tile %s: amber gone after %d ms, strip '%s'" % [str(clear_t), gone, _strip_text()])
		# A drag of the ghost from the clear tile over a warned tile and back.
		await f.drag([_tile_screen(clear_t), _tile_screen(wt), _tile_screen(clear_t)], 14)
		await f.seconds(1.0)
		_p8("after dragging over the warned tile and back: strip '%s' icon %s" % [_strip_text(), str(_panel().controls[&"strip"].icon)])
		# A drag that ends on the warned tile.
		await f.drag([_tile_screen(clear_t), _tile_screen(wt)], 14)
		await f.seconds(0.2)
		_p8("0.2 s after a drag that ends on the warned tile: strip '%s' icon %s" % [_strip_text(), str(_panel().controls[&"strip"].icon)])
		await f.seconds(0.8)
		_p8("1 s after: strip '%s' icon %s" % [_strip_text(), str(_panel().controls[&"strip"].icon)])
		await f.shot("wn_drag_end")
	# Build there anyway.
	await _bring(wt)
	await f.tap(_tile_screen(wt))
	await f.seconds(0.8)
	await _ctl("build")
	await f.seconds(1.0)
	var r: Ride = _coaster()
	_p8("built on the warned tile: ride %s, strip '%s', context '%s'" % [str(r != null), _strip_text(), _context_words()])
	await f.shot("wn_built")
	if r != null and r.track != null:
		await _ctl("s1")
		for i: int in 3:
			await _build_one()
		await _ctl("context")
		await _finish_wait(60.0)
		_p8("Finish on the warned station: %s | strip '%s'" % [_finish_state("warned"), _strip_text()])
		await f.shot("wn_finish")
	await _leave_builder()


## Taps the X of the card on top.
func _modal_close() -> void:
	for n: Node in f.all_nodes():
		var m: UiModal = n as UiModal
		if m == null or not m.is_visible_in_tree():
			continue
		for c: Node in f.all_nodes():
			var b: UiButton = c as UiButton
			if b != null and m.is_ancestor_of(b) and b.is_visible_in_tree() and b.icon == &"close":
				await f.tap_button(b)
				await f.seconds(0.6)
				return


## A coaster by hand whose station stands on a slope the amber line has no word about:
## lift, a few pieces, then Finish it for me in the three styles.
func _t8_hillfin() -> void:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go == null:
		return
	await _press(go)
	await f.seconds(0.8)
	var tt: TrackTool = _tools().track
	var tiles: Array[Vector2i] = []
	for y: int in range(4, w.height - 4, 2):
		for x: int in range(4, w.width - 4, 2):
			var t: Vector2i = Vector2i(x, y)
			if not w.is_owned(t) or w.is_water(t):
				continue
			var lo: int = 999
			var hi: int = -999
			for dy: int in range(-3, 4):
				for dx: int in range(-3, 4):
					var c: int = w.corner(x + dx, y + dy)
					lo = mini(lo, c)
					hi = maxi(hi, c)
			if hi - lo >= 3 and hi - lo <= 12:
				tiles.append(t)
	tiles.sort_custom(func(l: Vector2i, r: Vector2i) -> bool: return absi(l.x - a.x) + absi(l.y - a.y) < absi(r.x - a.x) + absi(r.y - a.y))
	_p8("hillside owned tiles: %d" % tiles.size())
	var placed: bool = false
	var tried: int = 0
	var n0: int = p.rides.ids.size()
	for t2: Vector2i in tiles:
		if tried >= 25:
			break
		tried += 1
		await _bring(t2)
		await f.tap(_tile_screen(t2))
		await f.seconds(0.5)
		var bb: UiButton = _panel().controls[&"build"]
		var warn: String = tt.station_warning()
		if bb.disabled:
			continue
		if not warn.is_empty():
			_p8("hill spot %s warns: '%s'" % [str(t2), warn])
			continue
		_p8("hill spot %s ok (corner %d): strip '%s'" % [str(t2), w.corner(t2.x, t2.y), _strip_text()])
		await _ctl("build")
		await f.seconds(0.8)
		placed = p.rides.ids.size() > n0
		break
	if not placed:
		_p8("no hillside station could be placed in %d tries" % tried)
		await _leave_builder()
		return
	var ride: Ride = _coaster()
	_p8("station at %s z %d" % [str(ride.track.station_tile), ride.track.station_z])
	await _ctl("s1")
	for i: int in 4:
		await _build_one()
	_p8("after 4 pieces: %d pieces, top %.1f over the station, context '%s', strip '%s'" % [ride.track.segments.size(), ride.track.top() - float(ride.track.station_z), _context_words(), _strip_text()])
	await f.shot("hf_half")
	if _context_words() != "Finish it for me":
		_p8("no Finish button: buttons %s" % _buttons_now())
		await _leave_builder()
		return
	await _ctl("context")
	var secs: float = await _finish_wait(90.0)
	_p8("[hillside] simple %.1f s. %s" % [secs, _finish_state("simple")])
	await f.shot("hf_simple")
	for style: String in ["Gentle", "Wild"]:
		await _chip(style)
		secs = await _finish_wait(90.0)
		_p8("[hillside] %s %.1f s. %s" % [style, secs, _finish_state(style)])
		await f.shot("hf_%s" % style.to_lower())
	await _chip("Simple")
	await _finish_wait(90.0)
	var build: UiButton = _panel().controls[&"build"]
	if not build.disabled:
		await _ctl("build")
		await f.seconds(1.5)
	await _finish_track(ride, "Hill Wooden")
	_p8("[hillside] test state %d, fail '%s', ride state %d, link '%s', exc %d" % [ride.track.test_state, ride.test_fail, ride.state, RideLink.problem(p, ride), ride.excitement])
	await f.shot("hf_end")
	await _leave_builder()
