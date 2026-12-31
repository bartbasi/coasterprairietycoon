# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/capture/sixth_round.gd"
## The seventh QA round. By finger only. Windowed, one at a time:
##
##   bash tools/capture/seventh_round.sh window 600 --park=s02 --part=verify
##
## --part= (comma list): verify (the fixes of the sixth round: Demolish with riders on,
## running and paused, Undo after an edit on a ridden coaster, the nearest spot, the cards
## on the cover, the price line), hills (a hand built coaster, a ready made one on a slope,
## paths up a hill, the land tools; use --park=s03), shapes (the window turns between the
## inner and cover shapes in the middle of things), life (the app put away and brought
## back in the middle of a build and a test).
## Lines: R7| notes, FINDING| findings.


func _init() -> void:
	_out = "res://docs/soak/seventh/"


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
	await _tap("4x")
	for part: String in ["verify", "hills", "shapes", "cards", "cover", "play", "misc", "life"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"verify":
					await _task("the fixes of the sixth round", _t7_verify)
				"hills":
					await _task("a hilly park", _t7_hills)
				"shapes":
					await _task("the window changes shape", _t7_shapes)
				"cards":
					await _task("cards up while the window changes shape", _t7_cards)
				"cover":
					await _task("cards on the phone screen", _t7_cover)
				"misc":
					await _task("the leave card and a flat ride on a hill", _t7_misc)
				"play":
					await _task("Play inside the builder", _t7_play)
				"life":
					await _task("the app put away and back", _t7_life)
	_finish(0)


var _main: Node = null


## The words and button states a player has in front of them, short.
func _now(tag: String) -> void:
	var words: String = " | ".join(f.all_label_texts())
	print("R7| %s: words '%s' | buttons %s" % [tag, words.substr(0, 260), _buttons_now()])


func _riders_on(r: Ride, limit: float) -> bool:
	return await f.until(func() -> bool: return r.state == Ride.State.OPEN and r.phase == Ride.Phase.RUNNING, limit)


func _wait_state(r: Ride, ok: Callable, limit: float) -> bool:
	return await f.until(ok, limit)


## A cut that may wait for riders: one tap on Demolish last, the yes, and what the player sees
## 0.3 s, 1.5 s and 4 s later. Returns the seconds until the piece was off, or -1.
func _cut_watch(r: Ride, tag: String) -> float:
	var dl: UiButton = _panel().controls[&"demolish_last"]
	var before: int = r.track.segments.size()
	var t0: int = Time.get_ticks_msec()
	await f.tap_button(dl)
	await f.seconds(0.5)
	for n: Node in f.all_nodes():
		var card: UiConfirm = n as UiConfirm
		if card != null and card.accept_button != null and card.accept_button.is_visible_in_tree():
			var yes: UiButton = card.accept_button
			await f.tap_button(yes)
			break
	await f.seconds(0.3)
	print("R7| [%s] after the yes: pieces %d -> %d, Demolish off %s '%s', strip '%s'" % [tag, before, r.track.segments.size(), str(dl.disabled), dl.reason, _strip_text()])
	_now("%s +0.3 s" % tag)
	await f.shot("%s_a" % tag)
	await f.seconds(1.2)
	_now("%s +1.5 s" % tag)
	await f.shot("%s_b" % tag)
	var done: bool = r.track.segments.size() < before
	if not done:
		# The player taps again every few seconds. How long until a tap works?
		for k: int in 25:
			await f.seconds(2.0)
			if not dl.disabled:
				var b2: int = r.track.segments.size()
				await f.tap_button(dl)
				await f.seconds(0.6)
				for n2: Node in f.all_nodes():
					var c2: UiConfirm = n2 as UiConfirm
					if c2 != null and c2.accept_button != null and c2.accept_button.is_visible_in_tree():
						await f.tap_button(c2.accept_button)
						await f.seconds(0.5)
						break
				if r.track.segments.size() < b2:
					done = true
					break
	var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
	print("R7| [%s] piece off: %s after %.1f s, pieces now %d" % [tag, str(done), secs, r.track.segments.size()])
	return secs if done else -1.0


func _t7_verify() -> void:
	var p: Park = _park()
	await _ready_one(0, false)
	var r: Ride = _coaster()
	if r == null:
		f.finding("High", "ui-dev", "No coaster after the ready made placement", "", f.last_shot)
		return
	# 1. Demolish with riders on, the game running.
	var got: bool = await _riders_on(r, 150.0)
	print("R7| riders on the train: %s (state %d phase %d)" % [str(got), r.state, r.phase])
	if not await _open_editor(r):
		return
	print("R7| builder open: ride state %d, phase %d, Demolish off %s '%s'" % [r.state, r.phase, str(_panel().controls[&"demolish_last"].disabled), _panel().controls[&"demolish_last"].reason])
	_now("builder just open, riders on")
	await f.shot("v1_builder")
	var secs: float = await _cut_watch(r, "v1_running")
	# 2. Two more cuts, then Finish and Build, then Undo on a coaster that carried riders.
	await _cut_watch(r, "v1_second")
	await _cut_watch(r, "v1_third")
	var n_cut: int = r.track.segments.size()
	await _ctl("context")
	await _finish_wait(90.0)
	await _ctl("build")
	await f.seconds(1.5)
	var n_built: int = r.track.segments.size()
	print("R7| cut to %d, built back to %d" % [n_cut, n_built])
	for i: int in 6:
		var ub: UiButton = _panel().controls[&"undo"]
		var pieces: int = r.track.segments.size()
		var cash: int = p.finance.cash
		var why: String = await f.tap_button(ub)
		await f.seconds(0.9)
		print("R7| Undo %d: '%s' off %s '%s', pieces %d -> %d, cash %d -> %d, strip '%s'" % [i + 1, why, str(ub.disabled), ub.reason, pieces, r.track.segments.size(), cash, p.finance.cash, _strip_text()])
		if i == 0:
			await f.shot("v2_undo1")
		if ub.disabled:
			break
	await f.shot("v2_undone")
	# 3. Test the circuit again and open it.
	print("R7| circuit again: %d pieces, context '%s'" % [r.track.segments.size(), _context_words()])
	if _context_words() == "Test":
		await _ctl("context")
		await f.seconds(2.0)
		await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
		await f.seconds(2.0)
		print("R7| test: state %d, buttons %s" % [r.track.test_state, _buttons_now()])
		await _open_again(r, "v3")
	# 4. Demolish with riders on and the game paused.
	await _riders_on(r, 150.0)
	await _close_tool()
	await _clear()
	var hud: UiHud = _park_screen().get("hud") as UiHud
	await f.tap_button(hud.speed_buttons[0])
	await f.seconds(0.5)
	print("R7| game paused: riders phase %d, ride state %d" % [r.phase, r.state])
	if await _open_editor(r):
		print("R7| paused builder: ride state %d phase %d" % [r.state, r.phase])
		await f.shot("v4_paused_builder")
		var dl: UiButton = _panel().controls[&"demolish_last"]
		await f.tap_button(dl)
		await f.seconds(0.6)
		for n: Node in f.all_nodes():
			var card: UiConfirm = n as UiConfirm
			if card != null and card.accept_button != null and card.accept_button.is_visible_in_tree():
				await f.tap_button(card.accept_button)
				break
		await f.seconds(0.6)
		_now("paused, after the yes")
		await f.shot("v4_paused_after")
		await f.seconds(8.0)
		_now("paused, 8 s later")
		print("R7| paused: pieces %d, Demolish off %s '%s', strip '%s'" % [r.track.segments.size(), str(dl.disabled), dl.reason, _strip_text()])
		await f.shot("v4_paused_8s")
		# Run the game again from the park: does the wait end by itself?
		await f.tap_button(hud.speed_buttons[4]) if hud.speed_buttons.has(4) else await f.tap_button(hud.speed_buttons[1])
		await f.seconds(10.0)
		_now("running again, 10 s later")
		print("R7| after running again: Demolish off %s '%s', strip '%s'" % [str(dl.disabled), dl.reason, _strip_text()])
	await _close_tool()
	await _clear()
	# 5. The price line.
	await _prices6(r)
	await _close_panels_loose()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	# 6. The nearest spot.
	await _near7(r)


func _near7(first: Ride) -> void:
	f.reset_count()
	await _close_tool()
	await _clear()
	var p: Park = _park()
	await _tap("Build")
	await _tap("Coasters")
	var cards: Array = _ready_cards()
	if cards.is_empty():
		print("R7| no ready cards")
		return
	await f.tap_button((cards[1] if cards.size() > 1 else cards[0])[1] as UiButton)
	var cb: UiButton = _bar().confirm_button
	await f.until(func() -> bool: return cb != null and cb.is_visible_in_tree() and not cb.disabled, 40.0)
	print("R7| ghost found its own spot: confirm '%s'" % cb.label)
	await f.shot("n0_auto")
	var offs: Array[Vector2i] = [Vector2i(14, 10), Vector2i(-16, 10), Vector2i(0, 20), Vector2i(-30, 0), Vector2i(26, 4)]
	for k: int in offs.size():
		var near: Vector2i = first.track.station_tile + offs[k]
		near = Vector2i(clampi(near.x, 4, 90), clampi(near.y, 4, 90))
		await _bring(near)
		await f.tap(_tile_screen(near))
		await f.seconds(1.5)
		print("R7| hand pick %d at %s: confirm '%s' off %s %s | strip '%s' | words %s" % [k, str(near), cb.label, str(cb.disabled), cb.reason, _strip_text(), " | ".join(f.all_label_texts()).substr(0, 160)])
		await f.shot("n%d_pick" % (k + 1))
		if not cb.disabled and k == 2:
			await f.tap_button(cb)
			await f.seconds(2.0)
			print("R7| placed: rides %d" % p.rides.ids.size())
			break
	await _close_tool()
	await _clear()


## Heights of the map in steps of 8 tiles: lowest, highest.
func _terrain_stats() -> String:
	var w: World = _park().world
	var lo: int = 9999
	var hi: int = -9999
	for y: int in range(0, w.height, 4):
		for x: int in range(0, w.width, 4):
			var c: int = w.corner(x, y)
			lo = mini(lo, c)
			hi = maxi(hi, c)
	return "map %d x %d, corners from %d to %d" % [w.width, w.height, lo, hi]


## The highest tile within a radius of a tile that is not water.
func _leave_builder() -> void:
	var panel: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	print("R7| leave builder: panel %s visible %s tool '%s'" % [str(panel != null), str(panel.is_visible_in_tree()) if panel != null else "-", _tools().tool_name()])
	if panel != null and panel.is_visible_in_tree() and panel.controls.has(&"close"):
		var cl: UiButton = panel.controls[&"close"]
		await f.tap_button(cl)
		await f.seconds(0.8)
		_now("after Close in the builder")
		await f.shot("leave_builder")
	await _close_panels_loose()
	await _close_tool()
	await _clear()


func _hill_tile(near: Vector2i, radius: int) -> Vector2i:
	var w: World = _park().world
	var best: Vector2i = near
	var best_h: int = -9999
	for dy: int in range(-radius, radius + 1, 2):
		for dx: int in range(-radius, radius + 1, 2):
			var t: Vector2i = Vector2i(clampi(near.x + dx, 4, w.width - 4), clampi(near.y + dy, 4, w.height - 4))
			var h: int = w.corner(t.x, t.y)
			if h > best_h:
				best_h = h
				best = t
	return best


func _t7_hills() -> void:
	var p: Park = _park()
	print("R7| %s" % _terrain_stats())
	await _dump("h_start")
	await f.shot("h_overview")
	# 1. A coaster by hand: station, lift, drop, turns, three finishes, close, test.
	await _hill_hand()
	await _leave_builder()
	# 2. A ready made coaster on the slope, two of them.
	await _ready_one(0, false)
	await _ready_one(2, true)
	await _leave_builder()
	# 3. A path up the hill, a flat ride at the top and a queue.
	await _path_up()
	await _flat7()
	await _leave_builder()
	# 4. The land tools.
	await _land7()


func _hill_hand() -> void:
	_step("a coaster by hand on the hill")
	f.reset_count()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var p: Park = _park()
	var go: UiButton = await _new_track("Junior Coaster")
	if go == null:
		f.finding("High", "ui-dev", "No New track button for the Junior Coaster", "", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	var a: Vector2i = _anchor()
	var spots: Array[Vector2i] = [Vector2i(22, 40), Vector2i(20, 30), Vector2i(34, 14), Vector2i(30, 24), a + Vector2i(-18, -2)]
	var n0: int = p.rides.ids.size()
	for spot: Vector2i in spots:
		await _tap_tile(spot)
		await f.seconds(0.5)
		var bb: UiButton = _panel().controls[&"build"]
		print("R7| station spot %s (corner %d): Build '%s' off %s %s | strip '%s'" % [str(spot), p.world.corner(spot.x, spot.y), bb.label, str(bb.disabled), bb.reason, _strip_text()])
		await _dump("h_station_ghost")
		if not bb.disabled:
			await _ctl("build")
			await f.seconds(0.8)
			break
	var ride: Ride = _coaster()
	if ride == null or ride.track == null or p.rides.ids.size() <= n0:
		f.finding("High", "ui-dev", "No station could be placed by hand on the hill", "Tried %s." % str(spots), f.last_shot)
		await _close_panels_loose()
		return
	print("R7| station built at %s z %d" % [str(ride.track.station_tile), ride.track.station_z])
	await _ctl("s1")
	for i: int in 5:
		await _build_one()
	await _ctl("t1")
	for i: int in 3:
		await _build_one()
	await _ctl("t0")
	print("R7| lift and turn built by hand: %d pieces, top %.1f over the station, context '%s', strip '%s'" % [ride.track.segments.size(), ride.track.top() - float(ride.track.station_z), _context_words(), _strip_text()])
	await _dump("h_hand_half")
	# Finish it for me, three styles.
	await _ctl("context")
	var secs: float = await _finish_wait(90.0)
	print("R7| [hill] simple %.1f s. %s" % [secs, _finish_state("simple")])
	await f.shot("h_finish_simple")
	for style: String in ["Gentle", "Wild"]:
		await _chip(style)
		secs = await _finish_wait(90.0)
		var st: Dictionary = _fstate()
		print("R7| [hill] %s %.1f s. %s | fallback %s" % [style, secs, _finish_state(style), str(st.get("plain", false))])
		await f.shot("h_finish_%s" % style.to_lower())
	var build: UiButton = _panel().controls[&"build"]
	print("R7| [hill] Build says '%s' (off %s %s)" % [build.label, str(build.disabled), build.reason])
	if not build.disabled:
		await _ctl("build")
		await f.seconds(1.5)
	print("R7| [hill] after Build: %d pieces, context '%s', strip '%s'" % [ride.track.segments.size(), _context_words(), _strip_text()])
	await _finish_track(ride, "Hill Coaster")
	print("R7| [hill] test state %d, fail '%s', state %d, link '%s'" % [ride.track.test_state, ride.test_fail, ride.state, RideLink.problem(p, ride)])
	_now("hill coaster result")
	await _leave_builder()


## A flat ride at the top of the hill, queue drawn up the slope, exit path.
func _flat7() -> void:
	_step("a flat ride on the hill")
	f.reset_count()
	await _close_tool()
	await _clear()
	var p: Park = _park()
	var before: int = p.rides.ids.size()
	var go: UiButton = await _find_card("Carousel", PackedStringArray(["Gentle", "Thrill"]))
	if go == null:
		f.finding("Medium", "ui-dev", "No Carousel card on the Gentle or Thrill chips", "", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.6)
	var a: Vector2i = _anchor()
	var top: Vector2i = _hill_tile(a + Vector2i(-6, 4), 10)
	print("R7| flat ride at the high tile %s (corner %d), anchor %s corner %d" % [str(top), p.world.corner(top.x, top.y), str(a), p.world.corner(a.x, a.y)])
	await _tap_tile(top)
	await f.seconds(0.6)
	_now("flat ghost on the hill")
	await _dump("h_flat_ghost")
	await _confirm()
	await _dump("h_flat_entrance")
	await _confirm()
	await _dump("h_flat_exit")
	await _confirm()
	await f.seconds(0.8)
	await _dump("h_flat_offer")
	if p.rides.ids.size() <= before:
		print("R7| the flat ride was not placed: strip '%s'" % _strip_text())
		return
	var ride: Ride = p.rides.ride(p.rides.ids[p.rides.ids.size() - 1])
	print("R7| flat ride '%s' placed at %s, link '%s'" % [ride.name, str(ride.tile), RideLink.problem(p, ride)])
	_now("flat ride offer")
	var why: String = await _tap("Draw it myself")
	if why != "":
		var cn: UiButton = f.button("Connect", true)
		print("R7| no 'Draw it myself' (%s); a Connect button: %s" % [why, "none" if cn == null else cn.label])
		if cn != null:
			await f.tap_button(cn)
			await f.seconds(1.5)
			print("R7| after Connect: link '%s', strip '%s'" % [RideLink.problem(p, ride), _strip_text()])
		return
	var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
	var goal: Vector2i = _nearest_path(front)
	print("R7| queue from %s (corner %d) to the path at %s (corner %d)" % [str(front), p.world.corner(front.x, front.y), str(goal), p.world.corner(goal.x, goal.y)])
	await _bring(front)
	await f.drag([_tile_screen(ride.entrance), _tile_screen(goal)], 16)
	await f.seconds(0.8)
	_now("queue drawn up the hill")
	await _dump("h_flat_queue")
	await _confirm()
	await f.seconds(0.8)
	await _dump("h_flat_exit_path")
	await _confirm()
	await _dump("h_flat_connected")
	print("R7| flat ride link after drawing: '%s'" % RideLink.problem(p, ride))


func _path_up() -> void:
	_step("a path up a hill")
	f.reset_count()
	var p: Park = _park()
	var a: Vector2i = _anchor()
	var top: Vector2i = _hill_tile(a, 12)
	print("R7| path from %s (corner %d) up to %s (corner %d)" % [str(a), p.world.corner(a.x, a.y), str(top), p.world.corner(top.x, top.y)])
	await _close_tool()
	await _clear()
	await _tap("Paths")
	await f.seconds(0.6)
	await _tap("Path")
	await f.seconds(0.6)
	var n0: int = p.world.paths.ids.size()
	await _bring(top)
	# Along x, then along y: a player draws straight strokes.
	var corner_t: Vector2i = Vector2i(top.x, a.y)
	await f.drag([_tile_screen(a), _tile_screen(corner_t)], 16)
	await f.seconds(0.8)
	_now("path stroke 1")
	await _dump("h_path_stroke1")
	var b1: UiButton = _bar().confirm_button
	if b1 != null and b1.is_visible_in_tree() and not b1.disabled:
		await _confirm()
	await f.drag([_tile_screen(corner_t), _tile_screen(top)], 16)
	await f.seconds(0.8)
	_now("path stroke 2")
	await _dump("h_path_stroke2")
	var b2: UiButton = _bar().confirm_button
	if b2 != null and b2.is_visible_in_tree() and not b2.disabled:
		await _confirm()
	print("R7| paths %d -> %d, strip '%s'" % [n0, p.world.paths.ids.size(), _strip_text()])
	await _close_tool()
	await _clear()


func _land7() -> void:
	_step("the land tools")
	f.reset_count()
	var p: Park = _park()
	var a: Vector2i = _anchor()
	var spot: Vector2i = a + _inward() * 6
	await _close_tool()
	await _clear()
	await _tap("Land")
	await f.seconds(0.7)
	await _dump("h_land_menu")
	print("R7| land bar: %s" % _buttons_now())
	for mode: String in ["Raise", "Level", "Smooth"]:
		await _tap(mode)
		await f.seconds(0.4)
		var h0: int = p.world.corner(spot.x, spot.y)
		await _bring(spot)
		await f.tap(_tile_screen(spot))
		await f.seconds(0.6)
		var cb: UiButton = _bar().confirm_button
		print("R7| land %s: tapped %s, corner %d, confirm '%s' off %s %s, strip '%s'" % [mode, str(spot), h0, cb.label if cb != null else "none", str(cb.disabled) if cb != null else "-", cb.reason if cb != null else "", _strip_text()])
		await _dump("h_land_%s" % mode.to_lower())
		if cb != null and cb.is_visible_in_tree() and not cb.disabled:
			var cash0: int = p.finance.cash
			await f.tap_button(cb)
			await f.seconds(0.8)
			print("R7| land %s done: corner %d -> %d, cash %d -> %d" % [mode, h0, p.world.corner(spot.x, spot.y), cash0, p.finance.cash])
		spot += Vector2i(5, 0)
	# Undo the last land work from the park Undo.
	await f.seconds(0.4)
	var ub: UiButton = f.button("Undo")
	if ub != null:
		var hh: int = p.world.corner(spot.x - 5, spot.y)
		await f.tap_button(ub)
		await f.seconds(0.8)
		print("R7| land Undo: corner %d -> %d, off %s %s" % [hh, p.world.corner(spot.x - 5, spot.y), str(ub.disabled), ub.reason])
	await _close_tool()
	await _clear()


## Visible buttons that are partly off the screen (not counting a scrolled list).
func _lost7(tag: String) -> void:
	var v: Vector2 = f.visible_size()
	var out: PackedStringArray = PackedStringArray()
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b == null or not b.is_visible_in_tree() or b.label == "":
			continue
		if _under_scroll(b):
			continue
		var r: Rect2 = b.get_global_rect()
		if r.size.x < 4.0:
			continue
		if r.position.x < -2.0 or r.position.y < -2.0 or r.end.x > v.x + 2.0 or r.end.y > v.y + 2.0:
			out.append("%s (%.0f,%.0f to %.0f,%.0f)" % [b.label, r.position.x, r.position.y, r.end.x, r.end.y])
	print("R7| %s: window %s, logical %s, off screen: %s" % [tag, str(root.size), str(v), ", ".join(out) if not out.is_empty() else "none"])
	if not out.is_empty():
		f.finding("Medium", "ui-dev", "Buttons off the screen: %s" % tag, ", ".join(out), f.last_shot)


## One thing in the middle, turned to the cover shape and back: a picture each time.
func _turn(tag: String, check: Callable) -> void:
	await f.shot("%s_inner" % tag)
	await _shape(true)
	await _dump("%s_cover" % tag)
	_lost7("%s cover" % tag)
	if check.is_valid():
		print("R7| %s cover: %s" % [tag, str(await check.call())])
	await _shape(false)
	await _dump("%s_back" % tag)
	_lost7("%s back" % tag)
	if check.is_valid():
		print("R7| %s back: %s" % [tag, str(await check.call())])


func _t7_shapes() -> void:
	var p: Park = _park()
	# 1. The menu.
	await _tap("Menu")
	await f.seconds(0.6)
	await _turn("s_menu", func() -> String: return _buttons_now())
	await _tap("Resume")
	await f.seconds(0.6)
	# 2. A ghost in hand.
	await _tap("Build")
	await _tap("Coasters")
	var cards: Array = _ready_cards()
	if not cards.is_empty():
		await f.tap_button((cards[0] as Array)[1] as UiButton)
		var cb: UiButton = _bar().confirm_button
		await f.until(func() -> bool: return cb != null and cb.is_visible_in_tree() and not cb.disabled, 40.0)
		print("R7| ghost: confirm '%s'" % cb.label)
		await _turn("s_ghost", func() -> String:
			var c2: UiButton = _bar().confirm_button
			if c2 == null or not is_instance_valid(c2):
				return "no confirm button, tool '%s'" % _tools().tool_name()
			return "confirm '%s' off %s in view %s | turn %s cancel %s | tool '%s'" % [c2.label, str(c2.disabled), str(_in_view(c2)), str(f.button("Turn") != null), str(f.button("Cancel") != null), _tools().tool_name()])
		cb = _bar().confirm_button
		if cb != null and not cb.disabled:
			await f.tap_button(cb)
			await f.seconds(2.0)
			print("R7| placed after the turns: rides %d" % p.rides.ids.size())
		await _close_tool()
		await _clear()
	# 3. A ride panel open.
	var r: Ride = _coaster()
	if r != null and r.track != null:
		await _bring(r.track.station_tile)
		await f.tap(_tile_screen(r.track.station_tile))
		await f.seconds(1.0)
		await _turn("s_ridepanel", func() -> String:
			var pan: Control = _node_of("UiRidePanel")
			var x: UiButton = f.icon_button("close")
			return "panel %s in view %s, close in view %s" % [str(pan != null), str(_in_view(pan)), str(_in_view(x))])
		await _close_panels_loose()
	# 4. Building a track by hand.
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go != null:
		await _press(go)
		await f.seconds(0.8)
		var a: Vector2i = _anchor()
		await _tap_tile(a + Vector2i(-14, 6))
		await f.seconds(0.4)
		await _turn("s_station_ghost", func() -> String:
			var bb: UiButton = _panel().controls[&"build"]
			return "Build '%s' off %s in view %s, strip '%s'" % [bb.label, str(bb.disabled), str(_in_view(bb)), _strip_text()])
		await _ctl("build")
		await f.seconds(0.6)
		var nr: Ride = _coaster()
		if nr != null and nr.track != null:
			await _ctl("s1")
			for i: int in 3:
				await _build_one()
			var n1: int = nr.track.segments.size()
			await _turn("s_track_building", func() -> String:
				var missing: PackedStringArray = PackedStringArray()
				for k: StringName in _panel().controls:
					var b: UiButton = _panel().controls[k]
					if b.is_visible_in_tree() and not _in_view(b):
						missing.append(str(k))
				return "pieces %d, controls out of view: %s, context '%s', strip '%s'" % [nr.track.segments.size(), ",".join(missing), _context_words(), _strip_text()])
			print("R7| pieces %d before, %d after the turns" % [n1, nr.track.segments.size()])
			await _shape(true)
			var n2: int = nr.track.segments.size()
			await _build_one()
			await _build_one()
			print("R7| built on the cover shape: %d -> %d" % [n2, nr.track.segments.size()])
			await _shape(false)
			await _build_one()
			print("R7| built on the inner shape again: %d, tool '%s'" % [nr.track.segments.size(), _tools().tool_name()])
			# Finish it, test it, with a card up through a turn.
			await _ctl("context")
			await _finish_wait(90.0)
			await _ctl("build")
			await f.seconds(1.0)
			await _close_rounds(10)
			print("R7| closed: context '%s'" % _context_words())
			if _context_words() == "Test":
				for l: TrackSegment in nr.track.segments:
					if l.flags & TrackSegment.FLAG_LIFT != 0:
						l.flags &= ~TrackSegment.FLAG_LIFT
				print("R7| SETUP by script: lift pieces taken off so the test fails")
				await _ctl("context")
				await f.until(func() -> bool: return nr.track.test_state == TrackRide.TestState.PASSED or nr.track.test_state == TrackRide.TestState.FAILED, 240.0)
				await f.seconds(2.0)
				print("R7| test state %d. Buttons %s" % [nr.track.test_state, _buttons_now()])
				await _turn("s_card_failed", func() -> String:
					var miss: PackedStringArray = PackedStringArray()
					for t: String in ["Have the engineer", "Fix it myself", "Make this climb", "Keep building"]:
						var bt: UiButton = f.button(t, true)
						miss.append("%s: %s" % [t, "none" if bt == null else ("in view" if _in_view(bt) else "OUT of view")])
					return ", ".join(miss))
				var eng: UiButton = f.button("Have the engineer", true)
				if eng != null:
					await f.tap_button(eng)
					await f.seconds(1.5)
					await f.until(func() -> bool: return nr.track.test_state == TrackRide.TestState.PASSED, 240.0)
					await f.seconds(2.0)
					await _turn("s_card_passed", func() -> String:
						var miss2: PackedStringArray = PackedStringArray()
						for t2: String in ["Open", "Undo the fix", "Ride panel", "Save design", "Keep building"]:
							var bt2: UiButton = f.button(t2, true)
							miss2.append("%s: %s" % [t2, "none" if bt2 == null else ("in view" if _in_view(bt2) else "OUT of view")])
						return ", ".join(miss2))
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	# 5. The land bar.
	await _tap("Land")
	await f.seconds(0.6)
	await _turn("s_land", func() -> String: return _buttons_now())
	await _close_tool()
	await _clear()


func _card_words() -> String:
	var out: PackedStringArray = PackedStringArray()
	for n: Node in f.all_nodes():
		var c: UiModal = n as UiModal
		if c != null and c.is_visible_in_tree():
			out.append(c.get_script().get_global_name())
		var card: Control = n as Control
		if card != null and card.get_script() != null and card.is_visible_in_tree() and str(card.get_script().get_global_name()) in ["UiTestCard", "UiConfirm", "UiFxCard"]:
			out.append(str(card.get_script().get_global_name()))
	return ",".join(out)


func _t7_cards() -> void:
	var p: Park = _park()
	await _ready_one(0, false)
	var r: Ride = _coaster()
	await _riders_on(r, 150.0)
	if not await _open_editor(r):
		return
	# A. The Demolish card (the train is empty after a short wait).
	for i: int in 30:
		if not _panel().controls[&"demolish_last"].disabled:
			break
		await f.seconds(1.0)
	await f.tap_button(_panel().controls[&"demolish_last"])
	await f.seconds(0.6)
	print("R7| cards: after Demolish tap: cards '%s', words %s" % [_card_words(), " | ".join(f.all_label_texts()).substr(0, 120)])
	await _turn("c_demolish", func() -> String: return "cards '%s', buttons %s" % [_card_words(), _buttons_now()])
	var still: bool = _card_words().contains("UiConfirm")
	if still:
		for n: Node in f.all_nodes():
			var cf: UiConfirm = n as UiConfirm
			if cf != null and cf.cancel_button != null and cf.cancel_button.is_visible_in_tree():
				await f.tap_button(cf.cancel_button)
				break
	await f.seconds(0.5)
	# B. The failed test card, and what comes of it.
	await _ctl("context")
	await _finish_wait(60.0)
	await _ctl("build")
	await f.seconds(1.0)
	await _close_rounds(10)
	for l: TrackSegment in r.track.segments:
		if l.flags & TrackSegment.FLAG_LIFT != 0:
			l.flags &= ~TrackSegment.FLAG_LIFT
	print("R7| SETUP by script: lift pieces taken off so the test fails")
	await _ctl("context")
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(2.0)
	print("R7| cards: failed card up: cards '%s', buttons %s" % [_card_words(), _buttons_now()])
	await _turn("c_failed", func() -> String: return "cards '%s', buttons %s" % [_card_words(), _buttons_now()])
	# After the turn: how does a player get the engineer fix back?
	print("R7| cards: after the turns the buttons are %s" % _buttons_now())
	var ctxw: String = _context_words()
	print("R7| cards: context says '%s'" % ctxw)
	await _ctl("context")
	await f.seconds(2.0)
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.FAILED or r.track.test_state == TrackRide.TestState.PASSED, 240.0)
	await f.seconds(2.0)
	print("R7| cards: after tapping context: test %d, cards '%s', buttons %s" % [r.track.test_state, _card_words(), _buttons_now()])
	var eng: UiButton = f.button("Have the engineer", true)
	if eng != null:
		await f.tap_button(eng)
		await f.seconds(1.5)
		await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED, 240.0)
		await f.seconds(2.0)
		print("R7| cards: passed card: cards '%s', buttons %s" % [_card_words(), _buttons_now()])
		await _turn("c_passed", func() -> String: return "cards '%s', buttons %s" % [_card_words(), _buttons_now()])
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	# C. The Leave this park card.
	await _tap("Menu")
	await _tap("Load")
	await f.seconds(0.6)
	var op: UiButton = f.button("Open")
	if op != null:
		await f.tap_button(op)
		await f.seconds(0.8)
		await _turn("c_leave", func() -> String: return "cards '%s', buttons %s" % [_card_words(), _buttons_now()])
		var stay: UiButton = f.button("Stay here")
		if stay != null:
			var sw: String = await f.tap_button(stay)
			await f.seconds(0.8)
			print("R7| cards: tapped Stay here ('%s'): park screen %s, cards '%s', rides %d" % [sw, str(_park_screen() != null), _card_words() if _park_screen() != null else "-", _park().rides.ids.size() if _park_screen() != null else -1])
	await _close_panels_loose()


func _view_of(words: PackedStringArray) -> String:
	var out: PackedStringArray = PackedStringArray()
	for t: String in words:
		var b: UiButton = f.button(t, true)
		out.append("%s: %s" % [t, "none" if b == null else ("in view" if _in_view(b) else "OUT of view (%.0f to %.0f of %.0f)" % [b.get_global_rect().position.y, b.get_global_rect().end.y, f.visible_size().y])])
	return ", ".join(out)


## The result cards opened on the phone screen: what is in view and what needs a scroll.
func _t7_cover() -> void:
	await _ready_one(0, false)
	var r: Ride = _coaster()
	await _riders_on(r, 150.0)
	if not await _open_editor(r):
		return
	for i: int in 30:
		if not _panel().controls[&"demolish_last"].disabled:
			break
		await f.seconds(1.0)
	await _shape(true)
	for l: TrackSegment in r.track.segments:
		if l.flags & TrackSegment.FLAG_LIFT != 0:
			l.flags &= ~TrackSegment.FLAG_LIFT
	print("R7| SETUP by script: lift pieces taken off so the test fails")
	await _ctl("context")
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(2.0)
	await _dump("k_failed_cover")
	print("R7| cover failed card: %s" % _view_of(PackedStringArray(["Have the engineer", "Fix it myself", "Make this climb", "Keep building"])))
	var eng: UiButton = f.button("Have the engineer", true)
	if eng != null:
		await f.tap_button(eng)
		await f.seconds(1.5)
		await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED, 240.0)
		await f.seconds(2.0)
		await _dump("k_passed_cover")
		print("R7| cover passed card: %s" % _view_of(PackedStringArray(["Open", "Undo the fix", "Ride panel", "Save design", "Keep building"])))
	await _shape(false)
	await _close_panels_loose()


func _t7_play() -> void:
	await _ready_one(0, false)
	var r: Ride = _coaster()
	await _riders_on(r, 150.0)
	await _close_tool()
	await _clear()
	var hud: UiHud = _park_screen().get("hud") as UiHud
	await f.tap_button(hud.speed_buttons[0])
	await f.seconds(0.5)
	if not await _open_editor(r):
		return
	var dl: UiButton = _panel().controls[&"demolish_last"]
	print("R7| play: paused builder: Demolish off %s '%s', strip '%s'" % [str(dl.disabled), dl.reason, _strip_text()])
	var pl: UiButton = f.button("Play")
	print("R7| play: a Play button in the builder: %s" % ("none" if pl == null else "%s in view %s" % [pl.label, str(_in_view(pl))]))
	if pl != null:
		await f.tap_button(pl)
		await f.seconds(6.0)
		print("R7| play: after Play and 6 s: Demolish off %s '%s', strip '%s', ride phase %d" % [str(dl.disabled), dl.reason, _strip_text(), r.phase])
		await _cut_watch(r, "play_cut")
	print("R7| play: speed now: %s" % _buttons_now().substr(0, 120))
	await _leave_builder()


func _t7_misc() -> void:
	var p: Park = _park()
	# The Leave this park card, turned, then Stay here.
	var skip_leave: bool = OS.get_cmdline_user_args().has("--noleave")
	if not skip_leave:
		await _tap("Menu")
		await _tap("Load")
		await f.seconds(0.6)
	var op: UiButton = f.button("Open") if not skip_leave else null
	if op != null:
		await f.tap_button(op)
		await f.seconds(0.8)
		await _turn("m_leave", func() -> String: return "cards '%s', buttons %s" % [_card_words(), _buttons_now()])
		var stay: UiButton = f.button("Stay here")
		if stay != null:
			var sw: String = await f.tap_button(stay)
			await f.seconds(0.8)
			print("R7| misc: tapped Stay here ('%s'): park screen %s, cards '%s'" % [sw, str(_park_screen() != null), _card_words() if _park_screen() != null else "-"])
			await f.shot("m_after_stay")
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	# A flat ride on the hill, joined with Connect and open.
	var before: int = p.rides.ids.size()
	var go: UiButton = await _find_card("Carousel", PackedStringArray(["Gentle", "Thrill"]))
	if go == null:
		return
	await _press(go)
	await f.seconds(0.6)
	var a: Vector2i = _anchor()
	var top: Vector2i = _hill_tile(a + Vector2i(-6, 4), 10)
	await _tap_tile(top)
	await _confirm()
	await _confirm()
	await _confirm()
	await f.seconds(0.8)
	if p.rides.ids.size() <= before:
		print("R7| misc: flat ride not placed, strip '%s'" % _strip_text())
		return
	var ride: Ride = p.rides.ride(p.rides.ids[p.rides.ids.size() - 1])
	print("R7| misc: flat ride '%s' at %s (corner %d), path anchor corner %d, link '%s'" % [ride.name, str(ride.tile), p.world.corner(ride.tile.x, ride.tile.y), p.world.corner(a.x, a.y), RideLink.problem(p, ride)])
	var co: UiButton = f.button("Connect and open")
	if co == null:
		co = f.button("Connect", true)
	print("R7| misc: connect button: %s" % ("none" if co == null else co.label))
	if co != null:
		await f.tap_button(co)
		await f.seconds(2.0)
		print("R7| misc: after Connect: link '%s', ride state %d, strip '%s'" % [RideLink.problem(p, ride), ride.state, _strip_text()])
		await _dump("m_flat_connected")
		await f.seconds(10.0)
		print("R7| misc: 10 s later: link '%s', state %d, riders %d" % [RideLink.problem(p, ride), ride.state, ride.riders_total])


func _newest_save() -> Array:
	var best: String = ""
	var best_t: int = 0
	var stack: Array[String] = ["user://"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		var d: DirAccess = DirAccess.open(dir)
		if d == null:
			continue
		for sub: String in d.get_directories():
			stack.append(dir.path_join(sub))
		for fn: String in d.get_files():
			if fn.ends_with(".json") and not fn.begins_with("settings"):
				var path: String = dir.path_join(fn)
				var t: int = FileAccess.get_modified_time(path)
				if t >= best_t:
					best_t = t
					best = path
	return [best, best_t, FileAccess.get_file_as_string(best).length() if best != "" else 0]


func _app_away(seconds: float) -> void:
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await f.seconds(seconds)
	root.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await f.seconds(1.0)


func _t7_life() -> void:
	var p: Park = _park()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go == null:
		f.finding("High", "ui-dev", "No New track button for the Wooden Coaster", "", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	var a: Vector2i = _anchor()
	await _tap_tile(a + Vector2i(-14, 6))
	await _ctl("build")
	await f.seconds(0.6)
	var r: Ride = _coaster()
	if r == null or r.track == null:
		f.finding("High", "ui-dev", "The station was not built", "strip '%s'" % _strip_text(), await f.shot("no_station"))
		return
	await _ctl("s1")
	for i: int in 5:
		await _build_one()
	var n_save: int = r.track.segments.size()
	var before: Array = _newest_save()
	print("R7| life: %d pieces, cash %d. Newest file %s at %d (%d bytes)" % [n_save, p.finance.cash, str(before[0]), before[1], before[2]])
	# 1. Put away in the middle of a build.
	await f.seconds(1.5)
	await _app_away(3.0)
	var after: Array = _newest_save()
	print("R7| life: after pause the newest file %s at %d (%d bytes). pieces %d, tool '%s', strip '%s'" % [str(after[0]), after[1], after[2], r.track.segments.size(), _tools().tool_name(), _strip_text()])
	await f.shot("l_after_pause")
	_now("after the app came back")
	# 2. Two more pieces that are not saved, then go back to the last save.
	for i: int in 2:
		await _build_one()
	print("R7| life: two more pieces by hand: %d" % r.track.segments.size())
	await f.seconds(1.0)
	await _leave_builder()
	print("R7| life: builder left, pieces %d, tool '%s'" % [r.track.segments.size(), _tools().tool_name()])
	await _tap("Menu")
	await _tap("Load")
	await f.seconds(0.8)
	var op: UiButton = f.button("Open")
	if op != null:
		await f.tap_button(op)
		await f.seconds(0.8)
		var ow: UiButton = f.button("Open without saving")
		if ow != null:
			await f.tap_button(ow)
		else:
			print("R7| life: no 'Open without saving' button: %s" % _buttons_now())
	await f.until(func() -> bool: return _park_screen() != null, 40.0)
	await f.seconds(3.0)
	p = _park()
	r = _coaster()
	print("R7| life: back from the last save: rides %d, coaster %s, pieces %d, state %d" % [p.rides.ids.size(), "none" if r == null else r.name, -1 if r == null or r.track == null else r.track.segments.size(), -1 if r == null else r.state])
	await f.shot("l_reloaded")
	if r != null:
		await _bring(r.track.station_tile)
		await f.tap(_tile_screen(r.track.station_tile))
		await f.seconds(1.0)
		_now("ride page of the half built coaster")
		await f.shot("l_ride_page")
		var kb: UiButton = f.button("Keep building", true)
		if kb == null:
			kb = f.button("Edit track", true)
		if kb != null:
			await f.tap_button(kb)
			await f.seconds(1.0)
			print("R7| life: builder again, tool '%s', pieces %d, strip '%s'" % [_tools().tool_name(), r.track.segments.size(), _strip_text()])
			await _build_one()
			print("R7| life: one more piece: %d" % r.track.segments.size())
			# 3. Finish, test, and put the app away in the middle of the test.
			await _ctl("context")
			await _finish_wait(90.0)
			await _ctl("build")
			await f.seconds(1.0)
			await _close_rounds(10)
			print("R7| life: circuit closed: context '%s'" % _context_words())
			if _context_words() == "Test":
				await _ctl("context")
				await f.seconds(2.5)
				print("R7| life: test state %d, running %s" % [r.track.test_state, str(r.state == Ride.State.TESTING)])
				await _app_away(4.0)
				print("R7| life: after the app came back in the test: test state %d, ride state %d, strip '%s', context '%s'" % [r.track.test_state, r.state, _strip_text(), _context_words()])
				await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
				await f.seconds(2.0)
				print("R7| life: test ended: state %d, fail '%s'. Words: %s" % [r.track.test_state, r.test_fail, " | ".join(f.all_label_texts()).substr(0, 200)])
				await f.shot("l_test_done")
	# 4. A ghost in hand while the app is away.
	await _leave_builder()
	await _tap("Build")
	await _tap("Coasters")
	var cards: Array = _ready_cards()
	if not cards.is_empty():
		await f.tap_button((cards[0] as Array)[1] as UiButton)
		var cb: UiButton = _bar().confirm_button
		await f.until(func() -> bool: return cb != null and cb.is_visible_in_tree() and not cb.disabled, 40.0)
		var tool_before: String = _tools().tool_name()
		await _app_away(3.0)
		print("R7| life: ghost before '%s', after '%s', confirm '%s' off %s" % [tool_before, _tools().tool_name(), cb.label if is_instance_valid(cb) else "gone", str(cb.disabled) if is_instance_valid(cb) else "-"])
		await f.shot("l_ghost_after")
	await _close_tool()
	await _clear()
