# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/capture/eighth_round.gd"
## The ninth QA round. By finger only. Windowed, one at a time:
##
##   bash tools/capture/ninth_round.sh window 900 --park=s03 --part=five1
##
## --part= (comma list): five1 (Junior on flat ground, Wooden on a hill, Mine Train on a hill
## whose test is forced to fail and repaired), five2 (Wild Mouse, Soapbox Derby), edit (a ready
## made coaster, a piece changed in the middle, finished again), paths (paths beside and under a
## long coaster, pieces laid fast, undo at once, land raised under a half drawn coaster),
## ways (a station built on a warned spot and each way out it names, an entrance on a stone
## base), second (a lit button follower at 4x for the second hour, with every idle stretch noted).
## Lines: R9| notes, FINDING| findings. Pieces laid in a hurry leave "long frame" lines in the log.


func _init() -> void:
	_out = "res://docs/soak/ninth/"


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
	for part: String in ["five1", "five2", "five3", "soap", "long", "edit", "paths", "ways", "clear", "base", "second", "huge", "hugeq", "place"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"five1":
					await _task("three coasters by hand", _t9_five1)
				"five3":
					await _task("a mine train on a hill, failing", _t9_five3)
				"long":
					await _task("a long coaster, land raised under it", _t9_long)
				"soap":
					await _task("soapbox derby", _t9_soap)
				"five2":
					await _task("two more coasters by hand", _t9_five2)
				"edit":
					await _task("a ready made coaster edited", _t9_edit)
				"paths":
					await _task("paths, speed, undo and land under a coaster", _t9_paths)
				"ways":
					await _task("a warned station and the ways out", _t9_ways)
				"clear":
					await _task("clear what stands behind the station", _t9_clear)
				"base":
					await _task("an entrance on a stone base", _base9)
				"second":
					await _task("the second hour", _t9_second)
				"huge":
					await _task("a huge ready made coaster", _t9_huge)
				"hugeq":
					await _task("a huge coaster, demolished while drawn", _t9_hugeq)
				"place":
					await _task("where the time of a Place tap goes", _t9_place)
	_finish(0)


## --huge=word: part of the name of the ready made coaster the huge part places.
var _huge_word: String = "Anvil"
## --words=a,b,c and --edit=0|1: the place part puts each ready made coaster down (Place, or Place and edit).
var _place_words: PackedStringArray = PackedStringArray(["Larch"])
var _place_edit: bool = false
var _pt_wanted: bool = false
var _pt_quiet: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--huge="):
			_huge_word = arg.get_slice("=", 1)
		if arg == "--pt":
			_pt_wanted = true
		if arg == "--ptquiet":
			_pt_wanted = true
			_pt_quiet = true
		if arg.begins_with("--words="):
			_place_words = arg.get_slice("=", 1).split(",")
		if arg.begins_with("--edit="):
			_place_edit = arg.get_slice("=", 1) == "1"
	super()


func _p9(text: String) -> void:
	print("R9| %s" % text)


## The station ghost on a spot with no warning: hill (ground varies 3 to 12 m over 7 tiles) or flat.
## Takes the n-th such tile counted from the path end, so each coaster gets a new place.
func _station9(hill: bool, skip: int) -> Ride:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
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
			var spread: int = hi - lo
			if (hill and spread >= 3 and spread <= 12 and w.corner(x, y) * 2 >= lo + hi) or (not hill and spread <= 1):
				tiles.append(t)
	tiles.sort_custom(func(l: Vector2i, r: Vector2i) -> bool: return absi(l.x - a.x) + absi(l.y - a.y) < absi(r.x - a.x) + absi(r.y - a.y))
	_p9("%s candidates %d, skipping %d" % ["hill" if hill else "flat", tiles.size(), skip])
	var n0: int = p.rides.ids.size()
	var tried: int = 0
	var seen: int = 0
	for t2: Vector2i in tiles:
		if tried >= 40:
			break
		await _bring(t2)
		await f.tap(_tile_screen(t2))
		await f.seconds(0.45)
		var bb: UiButton = _panel().controls[&"build"]
		var wtext: String = tt.station_warning()
		if bb.disabled or not wtext.is_empty():
			if tried < 8:
				_p9("rejected %s: Build off %s '%s', warning '%s', strip '%s'" % [str(t2), str(bb.disabled), bb.reason, wtext, _strip_text()])
			tried += 1
			continue
		seen += 1
		if seen <= skip:
			continue
		tried += 1
		await _ctl("build")
		await f.seconds(0.8)
		if p.rides.ids.size() > n0:
			var r: Ride = _coaster()
			_p9("station at %s z %d (ground %d)" % [str(r.track.station_tile), r.track.station_z, w.corner(t2.x, t2.y)])
			return r
	_p9("no station could be placed in %d tries" % tried)
	return null


func _next9(r: Ride, title: String) -> void:
	for i: int in 8:
		var tapped: String = ""
		for t: String in ["Place entrance and exit, connect, open", "Connect and open", "Connect for me", "Open it", "Open and ride", "Just open"]:
			var b: UiButton = f.button(t)
			if b != null and b.is_visible_in_tree() and not b.disabled and f.covered_by(b) == null:
				tapped = t
				await f.tap_button(b)
				break
		if tapped.is_empty():
			if f.button("Draw it myself") != null:
				tapped = "Draw it myself"
				await _tap("Draw it myself")
				await f.seconds(0.6)
				await _place_gates(r)
				await _queue_and_exit(r, title)
			else:
				break
		await f.seconds(0.9)
	_p9("[%s] after the next steps: ride state %d, link '%s', excitement %d, buttons %s" % [title, r.state, RideLink.problem(_park(), r), r.excitement, _buttons_now().substr(0, 120)])


## One coaster by hand, from the station to an open ride. Folds in the middle.
func _hand9(title: String, hill: bool, idx: int, style_pick: String, force_fail: bool) -> Ride:
	var p: Park = _park()
	_step("hand coaster %d: %s" % [idx, title])
	f.reset_count()
	var t0: int = Time.get_ticks_msec()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track(title)
	if go == null:
		_p9("no New track card for %s" % title)
		f.finding("Medium", "ui-dev", "No New track card for %s" % title, "Pinecone Hollow lists it as available.", f.last_shot)
		return null
	await _press(go)
	await f.seconds(0.6)
	var r: Ride = await _station9(hill, idx * 5)
	if r == null:
		f.finding("High", "ui-dev", "No station spot for %s (%s)" % [title, "hill" if hill else "flat"], "40 tries with no warning and Build on.", f.last_shot)
		await _leave_builder()
		return null
	await _ctl("s1")
	for i: int in 3:
		await _build_one()
	await _ctl("s0")
	await _build_one()
	await _ctl("t1")
	for i: int in 2:
		await _build_one()
	await _ctl("t0")
	_p9("[%s] half: %d pieces, top %.1f over the station, context '%s', strip '%s'" % [title, r.track.segments.size(), r.track.top() - float(r.track.station_z), _context_words(), _strip_text()])
	await _turn("c%d_half" % idx, func() -> String: return "pieces %d, context '%s', strip '%s', Build off %s" % [r.track.segments.size(), _context_words(), _strip_text(), str(_panel().controls[&"build"].disabled)])
	await _shape(true)
	var n1: int = r.track.segments.size()
	await _build_one()
	await _build_one()
	_p9("[%s] built on the cover: %d -> %d" % [title, n1, r.track.segments.size()])
	await _shape(false)
	if _context_words() != "Finish it for me":
		_p9("[%s] no Finish button, context '%s', buttons %s" % [title, _context_words(), _buttons_now().substr(0, 160)])
	else:
		await _ctl("context")
		var secs: float = await _finish_wait(90.0)
		_p9("[%s] simple %.1f s: %s" % [title, secs, _finish_state("simple")])
		await f.shot("c%d_simple" % idx)
		for st: String in ["Gentle", "Wild"]:
			await _chip(st)
			secs = await _finish_wait(90.0)
			_p9("[%s] %s %.1f s: %s" % [title, st, secs, _finish_state(st)])
			await f.shot("c%d_%s" % [idx, st.to_lower()])
		await _chip(style_pick)
		await _finish_wait(90.0)
		var bd: UiButton = _panel().controls[&"build"]
		_p9("[%s] building the %s finish: Build '%s' off %s" % [title, style_pick, bd.label, str(bd.disabled)])
		if not bd.disabled:
			await _ctl("build")
			await f.seconds(1.5)
	_p9("[%s] after Build: %d pieces, context '%s', strip '%s'" % [title, r.track.segments.size(), _context_words(), _strip_text()])
	var closed: bool = await _close_rounds(12)
	_p9("[%s] circuit closed %s, context '%s'" % [title, str(closed), _context_words()])
	await f.shot("c%d_closed" % idx)
	if not closed:
		f.finding("Medium", "ui-dev", "%s did not close in 12 rounds" % title, "Context '%s'." % _context_words(), f.last_shot)
		await _leave_builder()
		return r
	if force_fail:
		for l: TrackSegment in r.track.segments:
			if l.flags & TrackSegment.FLAG_LIFT != 0:
				l.flags &= ~TrackSegment.FLAG_LIFT
		_p9("[%s] SETUP by script: lift flags taken off so the test fails" % title)
	await _ctl("context")
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(1.5)
	_p9("[%s] test state %d, fail '%s', excitement %d, words %s" % [title, r.track.test_state, r.test_fail, r.excitement, _buttons_now().substr(0, 200)])
	await f.shot("c%d_test" % idx)
	if r.track.test_state == TrackRide.TestState.FAILED:
		await _turn("c%d_failcard" % idx, func() -> String: return "card words '%s' | %s" % [_card_words(), _buttons_now().substr(0, 150)])
		var cash0: int = p.finance.cash
		var eng: UiButton = f.button("Have the engineer", true)
		if eng != null:
			await f.tap_button(eng)
			await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
			await f.seconds(1.5)
			_p9("[%s] engineer: state %d, cash %d -> %d, excitement %d" % [title, r.track.test_state, cash0, p.finance.cash, r.excitement])
			await f.shot("c%d_repaired" % idx)
		else:
			f.finding("High", "ui-dev", "A failed test of %s with no engineer button" % title, _buttons_now(), f.last_shot)
	if r.track.test_state == TrackRide.TestState.PASSED:
		await _next9(r, title)
	_p9("[%s] done in %d s, %d touches, ride state %d" % [title, (Time.get_ticks_msec() - t0) / 1000, f.counted, r.state])
	await f.shot("c%d_end" % idx)
	await _leave_builder()
	return r


func _t9_five1() -> void:
	_p9("terrain: %s" % _terrain_stats())
	await _hand9("Junior Coaster", false, 0, "Simple", false)
	await _hand9("Wooden Coaster", true, 1, "Gentle", false)
	await _hand9("Mine Train Coaster", true, 2, "Wild", true)
	_p9("rides now %d, cash %d" % [_park().rides.ids.size(), _park().finance.cash])


func _t9_five3() -> void:
	await _hand9("Mine Train Coaster", true, 2, "Wild", true)


func _t9_five2() -> void:
	await _hand9("Wild Mouse", false, 3, "Wild", false)
	await _hand9("Soapbox Derby", false, 4, "Simple", false)
	_p9("rides now %d, cash %d" % [_park().rides.ids.size(), _park().finance.cash])


## A ready made coaster put down with Place and edit, three pieces cut off its end, two built
## differently, then finished again.
func _t9_edit() -> void:
	var p: Park = _park()
	await _ready_one(1, true)
	var r: Ride = _coaster()
	if r == null or r.track == null:
		f.finding("High", "ui-dev", "No coaster after Place and edit", "", f.last_shot)
		return
	var n0: int = r.track.segments.size()
	_p9("placed '%s': %d pieces, state %d, builder open %s, context '%s'" % [r.name, n0, r.state, str(_tools().tool_name().begins_with("track")), _context_words()])
	# The ride may be riding on its camera: the orange X ends it.
	var cam: UiButton = null
	for n: Node in f.all_nodes():
		var ub0: UiButton = n as UiButton
		if ub0 != null and ub0.is_visible_in_tree() and ub0.icon == &"close" and ub0.look == UiButton.Look.PRIMARY:
			cam = ub0
	if cam != null:
		_p9("the ride camera is up after Place and edit; closing it")
		await f.tap_button(cam)
		await f.seconds(1.0)
	await _close_panels_loose()
	if not await _open_editor(r):
		return
	_p9("editor open: ride state %d, pieces %d, context '%s'" % [r.state, r.track.segments.size(), _context_words()])
	await f.shot("e_open")
	for k: int in 4:
		var before: int = r.track.segments.size()
		await _cut_watch(r, "e_cut%d" % k)
		_p9("cut %d: %d -> %d pieces" % [k + 1, before, r.track.segments.size()])
	await _turn("e_cut", func() -> String: return "pieces %d, context '%s', strip '%s'" % [r.track.segments.size(), _context_words(), _strip_text()])
	await _ctl("t-1")
	for i: int in 2:
		await _build_one()
	await _ctl("t0")
	_p9("two left turns laid: %d pieces, strip '%s'" % [r.track.segments.size(), _strip_text()])
	await f.shot("e_changed")
	await _shape(true)
	await _ctl("context")
	await _finish_wait(90.0)
	_p9("finish on the cover: %s" % _finish_state("cover"))
	await f.shot("e_finish_cover")
	await _shape(false)
	await _chip("Gentle")
	await _finish_wait(90.0)
	await _ctl("build")
	await f.seconds(1.5)
	var closed: bool = await _close_rounds(12)
	_p9("closed %s, context '%s', pieces %d" % [str(closed), _context_words(), r.track.segments.size()])
	if closed:
		await _ctl("context")
		await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
		await f.seconds(1.5)
		_p9("retest: state %d, fail '%s', exc %d, buttons %s" % [r.track.test_state, r.test_fail, r.excitement, _buttons_now().substr(0, 160)])
		await f.shot("e_retest")
		if r.track.test_state == TrackRide.TestState.FAILED and f.button("Have the engineer", true) != null:
			await f.tap_button(f.button("Have the engineer", true))
			await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED, 240.0)
			await f.seconds(1.5)
		await _next9(r, "edited ready made")
	await _leave_builder()


func _fast(n: int) -> int:
	var b: UiButton = _panel().controls[&"build"]
	var laid: int = 0
	for i: int in n:
		if b.disabled:
			break
		await f.tap_button(b)
		laid += 1
	return laid


func _t9_paths() -> void:
	var p: Park = _park()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go == null:
		return
	await _press(go)
	await f.seconds(0.6)
	var r: Ride = await _station9(false, 0)
	if r == null:
		await _leave_builder()
		return
	# Pieces as fast as a thumb: no waiting between taps, mixed shapes.
	var t0: int = Time.get_ticks_msec()
	await _ctl("s1")
	var laid: int = await _fast(6)
	await _ctl("s0")
	laid += await _fast(4)
	await _ctl("t1")
	laid += await _fast(8)
	await _ctl("t0")
	laid += await _fast(6)
	await _ctl("t1")
	laid += await _fast(8)
	_p9("fast: %d taps, %d pieces, %d ms, strip '%s'" % [laid, r.track.segments.size(), Time.get_ticks_msec() - t0, _strip_text()])
	await f.shot("p_fast")
	# Undo at once, three times, no waiting.
	var ub: UiButton = _panel().controls[&"undo"]
	var n1: int = r.track.segments.size()
	for k: int in 4:
		if ub.disabled:
			break
		await f.tap_button(ub)
	await f.seconds(0.5)
	_p9("undo x4 at once: %d -> %d pieces, Undo off %s '%s'" % [n1, r.track.segments.size(), str(ub.disabled), ub.reason])
	await f.shot("p_undone")
	await _fast(10)
	_p9("then 10 more: %d pieces" % r.track.segments.size())
	await _ctl("context")
	await _finish_wait(90.0)
	await _chip("Wild")
	await _finish_wait(90.0)
	await _ctl("build")
	await f.seconds(1.5)
	await _close_rounds(12)
	_p9("long coaster: %d pieces, length %.0f m, context '%s'" % [r.track.segments.size(), r.track.length() if r.track.has_method("length") else -1.0, _context_words()])
	await f.shot("p_long")
	await _turn("p_long", func() -> String: return "pieces %d, context '%s'" % [r.track.segments.size(), _context_words()])
	await _leave_builder()
	# Paths beside and under it.
	var a: Vector2i = r.track.station_tile
	await _tap("Paths")
	await f.seconds(0.5)
	await _tap("Path")
	await f.seconds(0.5)
	# Find a segment tile far from the station to cross.
	var far: Vector2i = a
	var far_d: int = 0
	for s: TrackSegment in r.track.segments:
		var d: int = absi(s.tile_out.x - a.x) + absi(s.tile_out.y - a.y)
		if d > far_d:
			far_d = d
			far = s.tile_out
	_p9("station %s, farthest piece %s (%d tiles)" % [str(a), str(far), far_d])
	var from: Vector2i = Vector2i(clampi(a.x - 3, 3, 90), clampi(a.y - 3, 3, 90))
	var to: Vector2i = Vector2i(clampi(far.x - 3, 3, 90), clampi(far.y - 3, 3, 90))
	await _bring(from)
	var t1: int = Time.get_ticks_msec()
	await f.drag([_tile_screen(from), _tile_screen(Vector2i(from.x, to.y)), _tile_screen(to)], 16)
	await f.seconds(0.8)
	_now("path beside the coaster, stroke drawn")
	await f.shot("p_beside")
	var cb: UiButton = _bar().confirm_button
	if cb != null and cb.is_visible_in_tree() and not cb.disabled:
		var n0: int = p.world.paths.ids.size()
		await f.tap_button(cb)
		await f.seconds(1.0)
		_p9("path beside: %d -> %d path nodes, took %d ms with the stroke, strip '%s'" % [n0, p.world.paths.ids.size(), Time.get_ticks_msec() - t1, _strip_text()])
	else:
		_p9("path beside: no confirm: %s" % _buttons_now().substr(0, 150))
	await _turn("p_beside", func() -> String: return "tool '%s'" % _tools().tool_name())
	# Under: a stroke that runs through the middle of the coaster.
	var mid: Vector2i = Vector2i((a.x + far.x) / 2, (a.y + far.y) / 2)
	var u0: Vector2i = Vector2i(clampi(mid.x - 4, 3, 90), mid.y)
	var u1: Vector2i = Vector2i(clampi(mid.x + 4, 3, 90), mid.y)
	await _bring(mid)
	await f.drag([_tile_screen(u0), _tile_screen(u1)], 16)
	await f.seconds(0.8)
	_now("path under the coaster, stroke drawn")
	await f.shot("p_under")
	cb = _bar().confirm_button
	if cb != null and cb.is_visible_in_tree() and not cb.disabled:
		var n3: int = p.world.paths.ids.size()
		await f.tap_button(cb)
		await f.seconds(1.0)
		_p9("path under: %d -> %d nodes, strip '%s'" % [n3, p.world.paths.ids.size(), _strip_text()])
		await f.shot("p_under_done")
	else:
		_p9("path under: no confirm (%s)" % _buttons_now().substr(0, 150))
	await _close_tool()
	await _clear()
	# Land raised under the coaster. First while it is half drawn: build a new one and raise under it.
	await _tap("Land")
	await f.seconds(0.5)
	await _mode_tap(0)
	var under: Vector2i = mid
	await _bring(under)
	var h0: int = p.world.corner(under.x, under.y)
	await f.tap(_tile_screen(under))
	await f.seconds(0.5)
	var lb: UiLandBar = _land_bar()
	await f.tap_button(lb.up_button)
	await f.tap_button(lb.up_button)
	await f.seconds(0.4)
	_pick_state("raise under the finished coaster")
	await f.shot("p_land_under")
	cb = _bar().confirm_button
	var t2: int = Time.get_ticks_msec()
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(1.0)
	_p9("raise under a finished coaster: corner %d -> %d, took %d ms, strip/status '%s', ride state %d" % [h0, p.world.corner(under.x, under.y), Time.get_ticks_msec() - t2, _strip_text(), r.state])
	await f.shot("p_land_done")
	await _close_tool()
	await _clear()


func _t9_ways() -> void:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
	# 1. A warned spot, found by tapping; build there; read what the strip offers.
	for round_i: int in 3:
		await _close_panels_loose()
		await _close_tool()
		await _clear()
		var go: UiButton = await _new_track("Wooden Coaster")
		if go == null:
			return
		await _press(go)
		await f.seconds(0.6)
		var tt: TrackTool = _tools().track
		var tiles: Array[Vector2i] = []
		for y: int in range(3, w.height - 3, 3):
			for x: int in range(3, w.width - 3, 3):
				if w.is_owned(Vector2i(x, y)) and not w.is_water(Vector2i(x, y)):
					tiles.append(Vector2i(x, y))
		tiles.sort_custom(func(l: Vector2i, r: Vector2i) -> bool: return absi(l.x - a.x) + absi(l.y - a.y) < absi(r.x - a.x) + absi(r.y - a.y))
		var warned: Vector2i = Vector2i(-1, -1)
		var text: String = ""
		var seen: int = 0
		for t: Vector2i in tiles:
			if seen > 70:
				break
			seen += 1
			await _bring(t)
			await f.tap(_tile_screen(t))
			await f.seconds(0.4)
			text = tt.station_warning()
			if not text.is_empty():
				warned = t
				break
		if warned.x < 0:
			_p9("no warned spot found")
			await _leave_builder()
			return
		_p9("warned spot %s: '%s'" % [str(warned), text])
		await f.shot("w%d_ghost" % round_i)
		await _ctl("build")
		await f.seconds(1.0)
		var r: Ride = _coaster()
		if r == null:
			_p9("not built")
			await _leave_builder()
			return
		_p9("built there. strip '%s' | sub '%s' | context '%s'" % [_strip_text(), _panel().controls[&"strip"].sub_label, _context_words()])
		await f.shot("w%d_built" % round_i)
		await _ctl("s1")
		for kk: int in 3:
			await _build_one()
		await f.seconds(0.6)
		_p9("three pieces laid: strip '%s' | sub '%s' | context '%s'" % [_strip_text(), _panel().controls[&"strip"].sub_label, _context_words()])
		var ctx: UiButton = _panel().controls[&"context"]
		_p9("Finish button: '%s' look %d off %s '%s'" % [ctx.label, ctx.look, str(ctx.disabled), ctx.reason])
		await f.tap_button(ctx)
		await f.seconds(1.5)
		_p9("after tapping it: strip '%s' | toast words %s" % [_strip_text(), " | ".join(f.all_label_texts()).substr(0, 200)])
		await f.shot("w%d_finish_tapped" % round_i)
		if round_i == 0:
			# Way 1: Undo.
			var ub: UiButton = _panel().controls[&"undo"]
			var n0: int = p.rides.ids.size()
			await f.tap_button(ub)
			await f.seconds(1.0)
			_p9("way Undo: rides %d -> %d, builder tool '%s', strip '%s'" % [n0, p.rides.ids.size(), _tools().tool_name(), _strip_text()])
			await f.shot("w0_undone")
		elif round_i == 1:
			# Way 2: Demolish, from the ride page.
			var n1: int = p.rides.ids.size()
			await _leave_builder()
			await _bring(r.track.station_tile)
			await f.tap(_tile_screen(r.track.station_tile))
			await f.seconds(1.0)
			var dm: UiButton = f.button("Demolish")
			_p9("ride page buttons: %s" % _buttons_now().substr(0, 200))
			if dm != null:
				await f.tap_button(dm)
				await f.seconds(0.7)
				for n: Node in f.all_nodes():
					var card: UiConfirm = n as UiConfirm
					if card != null and card.accept_button != null and card.accept_button.is_visible_in_tree():
						await f.tap_button(card.accept_button)
						break
			await f.seconds(1.0)
			_p9("way Demolish: rides %d -> %d, cash %d" % [n1, p.rides.ids.size(), p.finance.cash])
			await f.shot("w1_demolished")
		else:
			# Way 3: the cause. Buy the land beside the station, then see the strip.
			await _leave_builder()
			await _tap("Land")
			await f.seconds(0.5)
			await _mode_tap(4)
			var sale: Vector2i = _sale_near(r.track.station_tile)
			_p9("buy: for sale near the station %s: %s" % [str(r.track.station_tile), str(sale)])
			if sale.x >= 0:
				await _bring(sale)
				await f.drag([_tile_screen(sale), _tile_screen(sale + Vector2i(3, 3))], 10)
				await f.seconds(0.5)
				_pick_state("buy picked")
				await f.shot("w2_buy")
				var cb: UiButton = _bar().confirm_button
				if cb != null and not cb.disabled:
					await f.tap_button(cb)
					await f.seconds(0.8)
			await _close_tool()
			await _clear()
			await _bring(r.track.station_tile)
			await f.tap(_tile_screen(r.track.station_tile))
			await f.seconds(1.0)
			var edit: UiButton = f.button("Edit track")
			if edit != null:
				await f.tap_button(edit)
				await f.seconds(1.0)
			_p9("after buying: strip '%s', context '%s'" % [_strip_text(), _context_words()])
			await f.shot("w2_after_buy")
			await _leave_builder()


## An entrance on a stone base: raise a 3 by 3 plateau 2 m on flat ground, put a Carousel on it.
func _base9() -> void:
	var p: Park = _park()
	var w: World = p.world
	var a: Vector2i = _anchor()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var spot: Vector2i = Vector2i(-1, -1)
	var best_d: int = 99999
	var pnodes: Array[Vector2i] = []
	for pid: int in w.paths.ids:
		pnodes.append(w.paths.node(pid).tile)
	for y: int in range(8, w.height - 8):
		for x: int in range(8, w.width - 8):
			var ok: bool = true
			for dy: int in range(-4, 5):
				for dx: int in range(-4, 5):
					var t: Vector2i = Vector2i(x + dx, y + dy)
					if not w.is_owned(t) or w.is_water(t) or w.corner(x + dx, y + dy) != w.corner(x, y):
						ok = false
			for pt: Vector2i in pnodes:
				if absi(pt.x - x) < 7 and absi(pt.y - y) < 7:
					ok = false
					break
			if ok and absi(x - a.x) + absi(y - a.y) < best_d:
				best_d = absi(x - a.x) + absi(y - a.y)
				spot = Vector2i(x, y)
	_p9("flat 9 by 9 spot: %s" % str(spot))
	if spot.x < 0:
		return
	await _tap("Land")
	await f.seconds(0.5)
	await _mode_tap(0)
	await _bring(spot)
	await f.tap(_tile_screen(spot))
	await f.seconds(0.4)
	var lb: UiLandBar = _land_bar()
	await f.tap_button(lb.up_button)
	await f.tap_button(lb.up_button)
	var cb: UiButton = _bar().confirm_button
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.8)
	_p9("plateau: corner %d (was flat), neighbour corner %d" % [w.corner(spot.x, spot.y), w.corner(spot.x + 3, spot.y)])
	await f.shot("b_plateau")
	await _close_tool()
	await _clear()
	var go: UiButton = await _find_card("Carousel", PackedStringArray(["Gentle", "Thrill"]))
	if go == null:
		return
	await _press(go)
	await f.seconds(0.6)
	await _bring(spot)
	await f.tap(_tile_screen(spot))
	await f.seconds(0.7)
	_now("flat ride ghost on the plateau")
	await f.shot("b_ghost")
	var n0: int = p.rides.ids.size()
	await _confirm()
	await f.seconds(0.6)
	await f.shot("b_entrance_ghost")
	_now("entrance step")
	await _confirm()
	await f.seconds(0.6)
	await f.shot("b_exit_ghost")
	_now("exit step")
	await _confirm()
	await f.seconds(1.0)
	await f.shot("b_placed")
	_p9("placed: rides %d -> %d" % [n0, p.rides.ids.size()])
	var co: UiButton = f.button("Connect and open")
	if co != null:
		await f.tap_button(co)
		await f.seconds(2.0)
		await f.shot("b_connected")
	if p.rides.ids.size() > n0:
		var r2: Ride = p.rides.ride(p.rides.ids[p.rides.ids.size() - 1])
		_p9("ride at %s level %d, entrance %s ground %d, exit %s ground %d" % [str(r2.tile), w.corner(r2.tile.x, r2.tile.y), str(r2.entrance), w.corner(r2.entrance.x, r2.entrance.y), str(r2.exit), w.corner(r2.exit.x, r2.exit.y)])
		await _turn("b_done", func() -> String: return "rides %d" % p.rides.ids.size())
	await _close_tool()
	await _clear()


## The second hour: follow the lit buttons at 4x, note every stretch with nothing lit.
func _t9_second() -> void:
	var p: Park = _park()
	var hud: UiHud = _park_screen().get("hud") as UiHud
	var t0: int = Time.get_ticks_msec()
	var idle_since: int = -1
	var last_id: int = 0
	var taps: int = 0
	var shots: int = 0
	var counts: Dictionary = {}
	_p9("start: cash %d, rides %d, goal '%s'" % [p.finance.cash, p.rides.ids.size(), hud.goal_button.label])
	for step: int in 400:
		if (Time.get_ticks_msec() - t0) > 400000:
			break
		var pick: UiButton = null
		var why: String = ""
		var orange: Array[UiButton] = []
		for n: Node in f.all_nodes():
			var b: UiButton = n as UiButton
			if b == null or not b.is_visible_in_tree() or b.disabled or f.covered_by(b) != null or b.get_global_rect().size.x < 8.0:
				continue
			if int(counts.get(b.label, 0)) >= 8:
				continue
			if b.name == &"NextStepButton":
				pick = b
				why = "next step"
				break
			if b.look == UiButton.Look.PRIMARY and b.get_instance_id() != last_id:
				orange.append(b)
		if pick == null and not orange.is_empty():
			orange.sort_custom(func(l: UiButton, r: UiButton) -> bool: return l.get_global_rect().position.y < r.get_global_rect().position.y)
			pick = orange[0]
			why = "orange"
		var secs: int = int((Time.get_ticks_msec() - t0) / 1000)
		if pick == null:
			if idle_since < 0:
				idle_since = Time.get_ticks_msec()
			await f.seconds(4.0)
			continue
		if idle_since >= 0:
			var idle_s: int = int((Time.get_ticks_msec() - idle_since) / 1000)
			if idle_s >= 12:
				_p9("%ds: IDLE %d s with nothing lit, ended by '%s'. rides %d open %d guests %d cash %d, chip '%s'" % [secs, idle_s, pick.label, p.rides.ids.size(), _open_count(), p.guests.ids.size(), p.finance.cash, hud.goal_button.label])
				if shots < 6:
					shots += 1
					await f.shot("s_idle%d" % shots)
			idle_since = -1
		taps += 1
		counts[pick.label] = int(counts.get(pick.label, 0)) + 1
		if int(counts[pick.label]) == 8:
			_p9("STUCK: '%s' tapped 8 times; cash %d; it stays lit. Not tapped again." % [pick.label, p.finance.cash])
			await f.shot("s_stuck")
		last_id = pick.get_instance_id() if why != "next step" else 0
		_p9("%ds tap '%s' (%s) | %s" % [secs, pick.label, why, " | ".join(f.all_label_texts()).substr(0, 110)])
		await f.tap_button(pick)
		await f.seconds(1.2)
		if p.rides.ids.size() >= 6 and step % 10 == 0:
			await f.shot("s_state%d" % step)
	_p9("end after %d s: taps %d, rides %d open %d, guests %d, cash %d, year %d month %d, chip '%s'" % [int((Time.get_ticks_msec() - t0) / 1000), taps, p.rides.ids.size(), _open_count(), p.guests.ids.size(), p.finance.cash, p.clock.year(), p.clock.month(), hud.goal_button.label])
	await f.shot("s_end")
	await f.tap_button(hud.goal_button)
	await f.seconds(1.0)
	_p9("goal page: %s" % " | ".join(f.all_label_texts()).substr(0, 900))
	await f.shot("s_goal")


func _t9_soap() -> void:
	await _hand9("Soapbox Derby", false, 0, "Simple", false)


## Lays pieces with no waits, turning when the way ahead is shut. Returns the pieces laid.
func _lay_many(r: Ride, want: int) -> int:
	var b: UiButton = _panel().controls[&"build"]
	var laid: int = 0
	var dir: int = 1
	var run: int = 0
	await _ctl("s0")
	while laid < want and r.track.segments.size() < 590:
		if b.disabled:
			dir = -dir
			await _ctl("t%d" % dir)
			run = 0
			if b.disabled:
				await _ctl("t%d" % -dir)
				if b.disabled:
					break
		await f.tap_button(b)
		laid += 1
		run += 1
		if run >= 7:
			await _ctl("t%d" % dir)
			run = 0
		elif run == 4:
			await _ctl("t0")
	return laid


## A long coaster drawn fast, land raised under it while it is only half drawn, then paths beside.
func _t9_long() -> void:
	var p: Park = _park()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track("Wooden Coaster")
	if go == null:
		return
	await _press(go)
	await f.seconds(0.6)
	var r: Ride = await _station9(false, 0)
	if r == null:
		await _leave_builder()
		return
	await _ctl("s1")
	await _fast(5)
	var t0: int = Time.get_ticks_msec()
	var laid: int = await _lay_many(r, 70)
	_p9("laid %d in %d ms, pieces %d, strip '%s'" % [laid, Time.get_ticks_msec() - t0, r.track.segments.size(), _strip_text()])
	await f.shot("l_70")
	await _shape(true)
	var laid2: int = await _lay_many(r, 25)
	_p9("on the cover: %d more, pieces %d" % [laid2, r.track.segments.size()])
	await f.shot("l_cover")
	await _shape(false)
	# Land raised under a piece in the middle, the coaster only half drawn.
	var segs: Array = r.track.segments
	var mid: TrackSegment = segs[segs.size() / 2] as TrackSegment
	var low: int = 9999
	for sg: Variant in segs:
		var seg: TrackSegment = sg as TrackSegment
		var clear: int = seg.z_out - p.world.corner(seg.tile_out.x, seg.tile_out.y)
		if seg.id > 2 and clear >= 0 and clear < low:
			low = clear
			mid = seg
	_p9("lowest piece above the ground: clearance %d at %s" % [low, str(mid.tile_out)])
	var under: Vector2i = mid.tile_out
	_p9("middle piece %d of %d at %s z %d; ground there %d" % [segs.size() / 2, segs.size(), str(under), mid.z_out, p.world.corner(under.x, under.y)])
	await _leave_builder()
	await _tap("Land")
	await f.seconds(0.5)
	await _mode_tap(0)
	await _bring(under)
	await f.tap(_tile_screen(under))
	await f.seconds(0.5)
	var lb: UiLandBar = _land_bar()
	for k: int in 3:
		await f.tap_button(lb.up_button)
	await f.seconds(0.3)
	_pick_state("raise under the middle")
	await f.shot("l_raise_pick")
	var cb: UiButton = _bar().confirm_button
	var h0: int = p.world.corner(under.x, under.y)
	var t1: int = Time.get_ticks_msec()
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(1.0)
	_p9("raised: corner %d -> %d in %d ms, said '%s'" % [h0, p.world.corner(under.x, under.y), Time.get_ticks_msec() - t1, _bar().label_text() if _bar().has_method("label_text") else ""])
	await f.shot("l_raised")
	await _close_tool()
	await _clear()
	# Back to the half drawn coaster.
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(0.9)
	var kb: UiButton = f.button("Keep building")
	if kb != null:
		await f.tap_button(kb)
		await f.seconds(1.0)
	if _tools().tool_name().begins_with("track"):
		_p9("editor again: pieces %d, strip '%s', context '%s'" % [r.track.segments.size(), _strip_text(), _context_words()])
		await f.shot("l_reopened")
		await _fast(4)
		await _ctl("context")
		await _finish_wait(120.0)
		_p9("finish after the raise: %s" % _finish_state("raised"))
		await f.shot("l_finish")
		await _leave_builder()
	# Paths beside it.
	await _tap("Paths")
	await f.seconds(0.5)
	await _tap("Path")
	await f.seconds(0.5)
	var a: Vector2i = r.track.station_tile
	var from: Vector2i = Vector2i(clampi(a.x + 3, 3, 90), clampi(a.y + 3, 3, 90))
	var to: Vector2i = Vector2i(clampi(under.x + 3, 3, 90), clampi(under.y + 3, 3, 90))
	await _bring(from)
	var t2: int = Time.get_ticks_msec()
	var n0: int = p.world.paths.ids.size()
	await f.drag([_tile_screen(from), _tile_screen(Vector2i(from.x, to.y)), _tile_screen(to)], 16)
	await f.seconds(1.0)
	_p9("path beside the long coaster: %d -> %d nodes in %d ms" % [n0, p.world.paths.ids.size(), Time.get_ticks_msec() - t2])
	await f.shot("l_path")
	await _close_tool()
	await _clear()


## "A path or ride stands behind the station. Clear it with Demolish.": do it, then see the strip.
func _t9_clear() -> void:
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
	await f.seconds(0.6)
	var tt: TrackTool = _tools().track
	var found: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in [Vector2i(27, 15), Vector2i(30, 15), Vector2i(24, 15), Vector2i(27, 18)]:
		await _bring(t)
		await f.tap(_tile_screen(t))
		await f.seconds(0.5)
		var wt: String = tt.station_warning()
		if wt.begins_with("A path or ride"):
			found = t
			break
	_p9("path behind spot: %s" % str(found))
	if found.x < 0:
		await _leave_builder()
		return
	await _ctl("build")
	await f.seconds(0.8)
	var r: Ride = _coaster()
	await _ctl("s1")
	for k: int in 3:
		await _build_one()
	await f.shot("cl_built")
	await _ctl("context")
	await f.seconds(1.0)
	_p9("tapped Finish: strip '%s'" % _strip_text())
	var st: Vector2i = r.track.station_tile
	# The path nodes nearest the station.
	var near: Array[Vector2i] = []
	for pid: int in w.paths.ids:
		var pn: PathNode = w.paths.node(pid)
		if pn.kind == PathNode.KIND_PATH and absi(pn.tile.x - st.x) + absi(pn.tile.y - st.y) <= 5:
			near.append(pn.tile)
	near.sort_custom(func(l: Vector2i, r2: Vector2i) -> bool: return absi(l.x - st.x) + absi(l.y - st.y) < absi(r2.x - st.x) + absi(r2.y - st.y))
	_p9("station %s, path tiles within 5: %s" % [str(st), str(near)])
	await _leave_builder()
	await _tap("Demolish")
	await f.seconds(0.5)
	var gone: int = 0
	for t2: Vector2i in near.slice(0, 4):
		await _bring(t2)
		await f.tap(_tile_screen(t2))
		await f.seconds(0.5)
		var cb: UiButton = _bar().confirm_button
		if cb != null and cb.is_visible_in_tree() and not cb.disabled:
			await f.tap_button(cb)
			await f.seconds(0.6)
			for n: Node in f.all_nodes():
				var card: UiConfirm = n as UiConfirm
				if card != null and card.accept_button != null and card.accept_button.is_visible_in_tree():
					await f.tap_button(card.accept_button)
					break
			await f.seconds(0.5)
			gone += 1
	_p9("demolished %d path tiles; path nodes now %d" % [gone, w.paths.ids.size()])
	await f.shot("cl_demolished")
	await _close_tool()
	await _clear()
	await _bring(st)
	await f.tap(_tile_screen(st))
	await f.seconds(0.9)
	var kb: UiButton = f.button("Keep building")
	if kb != null:
		await f.tap_button(kb)
		await f.seconds(1.0)
	_p9("builder again: strip '%s', context '%s'" % [_strip_text(), _context_words()])
	await _ctl("context")
	await _finish_wait(90.0)
	_p9("Finish now: %s" % _finish_state("cleared"))
	await f.shot("cl_finish")
	await _leave_builder()


# ---------------------------------------------------------------------------------------------
# Huge coasters: a ready made one of 100 pieces and more, in the sandbox, with frame times.
# ---------------------------------------------------------------------------------------------

## Counts every frame between begin() and report().
class FrameMeter:
	extends Node
	var on: bool = false
	var ms: PackedFloat32Array = PackedFloat32Array()
	var _last: int = 0

	func _process(_delta: float) -> void:
		var now: int = Time.get_ticks_usec()
		if on and _last != 0:
			ms.append(float(now - _last) / 1000.0)
		_last = now

	func begin() -> void:
		ms = PackedFloat32Array()
		on = true

	func report(label: String) -> String:
		on = false
		if ms.is_empty():
			return "%s: no frames" % label
		var sorted: PackedFloat32Array = ms.duplicate()
		sorted.sort()
		var sum: float = 0.0
		var o33: int = 0
		var o100: int = 0
		var o250: int = 0
		for v: float in ms:
			sum += v
			if v > 33.0:
				o33 += 1
			if v > 100.0:
				o100 += 1
			if v > 250.0:
				o250 += 1
		return "%s: %d frames in %.1f s, mean %.1f ms, p95 %.1f, worst %.0f ms, over 33 ms %d, over 100 ms %d, over 250 ms %d" % [label, ms.size(), sum / 1000.0, sum / float(ms.size()), sorted[int(0.95 * float(sorted.size() - 1))], sorted[sorted.size() - 1], o33, o100, o250]


var _meter: FrameMeter = null
var _seg_label: String = ""


## Ends the section before (a line FM| with its frame times) and begins a new one.
func _seg(label: String) -> void:
	if _pt != null:
		_pt.mark("SEG " + label)
	if _meter == null:
		_meter = FrameMeter.new()
		root.add_child(_meter)
	if _seg_label != "":
		print("FM| %s" % _meter.report(_seg_label))
	_seg_label = label
	if label != "":
		_meter.begin()


func _seg_screen(r: Ride, k: int) -> Vector2:
	var s: TrackSegment = r.track.segments[k]
	return _view().camera().to_screen(s.frame_at(s.length * 0.5).origin)


func _bring_seg(r: Ride, k: int) -> bool:
	for i: int in 7:
		var free: Rect2 = _tools().free_view().grow(-UiScale.dp(48.0))
		var sp: Vector2 = _seg_screen(r, k)
		if free.has_point(sp):
			return true
		var c: Vector2 = free.get_center()
		var d: Vector2 = (c - sp).limit_length(minf(free.size.x, free.size.y) * 0.8)
		await f.drag([c - d * 0.5, c + d * 0.5])
		await f.seconds(0.4)
	return _tools().free_view().grow(-UiScale.dp(48.0)).has_point(_seg_screen(r, k))


## Taps Yes on a confirm card if one is up. True when it did.
func _accept_card() -> bool:
	for n: Node in f.all_nodes():
		var card: UiConfirm = n as UiConfirm
		if card != null and card.accept_button != null and card.accept_button.is_visible_in_tree():
			await f.tap_button(card.accept_button)
			return true
	return false


## Build, Coasters, the strip of ready made cards until the one with this word in its name,
## then Place (and edit). Returns the ride, null when none stood.
func _ready_named(word: String, edit: bool) -> Ride:
	var p: Park = _park()
	var rides0: int = p.rides.ids.size()
	await _close_tool()
	await _clear()
	await _tap("Build")
	await _tap("Coasters")
	await f.seconds(0.8)
	var pick: Array = []
	var seen: PackedStringArray = PackedStringArray()
	var opened_all: bool = false
	for sweep: int in 60:
		var all_cards: Array = _ready_cards()
		var screen: Rect2 = Rect2(Vector2.ZERO, f.visible_size())
		var cards: Array = all_cards.filter(func(c: Array) -> bool: return screen.encloses((c[1] as UiButton).get_global_rect()))
		for c: Array in all_cards:
			if not seen.has(str(c[0])):
				seen.append(str(c[0]))
			if str(c[0]).contains(word) and cards.has(c):
				pick = c
		if not pick.is_empty():
			break
		if not opened_all:
			# The strip holds four cards. The whole list is behind See all.
			var all: UiButton = null
			for n: Node in f.all_nodes():
				var nb: UiButton = n as UiButton
				if nb != null and nb.name == &"SeeAllReady" and nb.is_visible_in_tree():
					all = nb
			if all == null:
				_p9("no See all button; cards %s" % str(seen))
				break
			await f.shot("h_strip_four")
			await f.tap_button(all)
			await f.seconds(1.0)
			opened_all = true
			_p9("See all tapped: cards now %d" % _ready_cards().size())
			await f.shot("h_see_all")
			continue
		if cards.is_empty():
			break
		var last: Rect2 = (cards[cards.size() - 1][1] as UiButton).get_global_rect()
		var first: Rect2 = (cards[0][1] as UiButton).get_global_rect()
		var x: float = last.get_center().x
		# Swipe the list up, from the last card on the screen to where the first one is.
		await f.drag([Vector2(x, last.get_center().y), Vector2(x, first.get_center().y)])
		await f.seconds(0.5)
	_p9("ready cards seen: %d: %s" % [seen.size(), ", ".join(seen)])
	if pick.is_empty():
		_p9("no card with '%s'" % word)
		return null
	await f.shot("h_ready_strip")
	var t0: int = Time.get_ticks_msec()
	await f.tap_button(pick[1] as UiButton)
	await f.seconds(1.0)
	var cb: UiButton = _bar().confirm_button
	var ready: bool = await f.until(func() -> bool: return cb != null and cb.is_visible_in_tree() and not cb.disabled, 90.0)
	_p9("'%s': ghost %s after %d ms, strip '%s'" % [str(pick[0]), "found" if ready else "NOT found", Time.get_ticks_msec() - t0, _strip_text()])
	await f.shot("h_ghost")
	if not ready:
		await _close_tool()
		return null
	var t1: int = Time.get_ticks_msec()
	if _pt != null:
		_pt.mark("TAP " + str(pick[0]))
	if edit and _bar().extra_button != null and _bar().extra_button.is_visible_in_tree() and not _bar().extra_button.disabled:
		await f.tap_button(_bar().extra_button)
	else:
		await f.tap_button(cb)
	await f.seconds(1.5)
	_p9("placed in %d ms (plus 1.5 s wait): rides %d -> %d" % [Time.get_ticks_msec() - t1, rides0, p.rides.ids.size()])
	if p.rides.ids.size() <= rides0:
		return null
	return _last_ride()


## Cuts count pieces out of the middle by finger: tap a piece, the card's Cut out, tap the last
## piece, the Cut out button, Yes. True when the track got shorter.
func _cut_mid(r: Ride, k: int, count: int, tag: String) -> bool:
	var before: int = r.track.segments.size()
	await _bring_seg(r, k)
	await f.tap(_seg_screen(r, k))
	await f.seconds(0.7)
	var cut: UiButton = f.button("Cut out from here", true)
	_p9("[%s] tapped piece %d of %d: buttons %s" % [tag, k, before, _buttons_now().substr(0, 160)])
	if cut == null:
		await f.shot("h_%s_nocard" % tag)
		return false
	await f.shot("h_%s_card" % tag)
	await f.tap_button(cut)
	await f.seconds(0.6)
	var last: int = k + count - 1
	await _bring_seg(r, last)
	await f.tap(_seg_screen(r, last))
	await f.seconds(0.8)
	_p9("[%s] span chosen: strip '%s', build label '%s'" % [tag, _strip_text(), _panel().controls[&"build"].label])
	await f.shot("h_%s_span" % tag)
	var t0: int = Time.get_ticks_msec()
	await _ctl("build")
	await f.seconds(0.6)
	var yes: bool = await _accept_card()
	await f.seconds(1.0)
	_p9("[%s] cut: %d -> %d pieces, %d ms, card %s, strip '%s'" % [tag, before, r.track.segments.size(), Time.get_ticks_msec() - t0, str(yes), _strip_text()])
	await f.shot("h_%s_cut" % tag)
	if r.track.segments.size() >= before and _tools().track != null and _tools().track.cutting():
		await _ctl("undo")
		await f.seconds(0.4)
		_p9("[%s] cut mode left by Cancel: cutting %s" % [tag, str(_tools().track.cutting())])
	return r.track.segments.size() < before


func _t9_huge() -> void:
	var p: Park = _park()
	if _pt_wanted and _pt == null:
		_pt = PtWatch.new()
		_pt.verbose = not _pt_quiet
		_pt.buffered = true
		_pt.slow_ms = 90.0
		root.add_child(_pt)
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var word: String = _huge_word
	_seg("place the huge ready made coaster")
	var r: Ride = await _ready_named(word, true)
	_seg("")
	if r == null:
		f.finding("High", "ui-dev", "No ready made coaster named '%s' to place" % word, "See the R9 lines.", f.last_shot)
		return
	_p9("HUGE '%s': %d pieces, state %d, builder tool '%s', cash %d" % [r.name, r.track.segments.size(), r.state, _tools().tool_name(), p.finance.cash])
	await f.shot("h_placed")
	await _turn("h_placed", func() -> String: return "pieces %d, context '%s'" % [r.track.segments.size(), _context_words()])
	if not _tools().tool_name().begins_with("track"):
		_p9("the builder is not open: %s" % _buttons_now().substr(0, 200))
		return
	# Edit in the middle: take 4 pieces out of the middle, then Finish it for me closes the gap.
	var n0: int = r.track.segments.size()
	_seg("cut four pieces out of the middle")
	var cut_ok: bool = await _cut_mid(r, n0 / 2, 4, "mid")
	_seg("")
	await _turn("h_mid", func() -> String: return "pieces %d, context '%s', strip '%s'" % [r.track.segments.size(), _context_words(), _strip_text()])
	if cut_ok:
		_seg("Finish it for me after the middle cut")
		var t0: int = Time.get_ticks_msec()
		await _ctl("context")
		var took: float = await _finish_wait(240.0)
		_seg("")
		_p9("finish of the gap: %.1f s, %s" % [took, _finish_state("gap")])
		await f.shot("h_gap_finish")
		await _turn("h_gap", func() -> String: return "pieces %d, context '%s'" % [r.track.segments.size(), _context_words()])
		_seg("Build the finish")
		await _ctl("build")
		await f.seconds(2.0)
		_seg("")
		_p9("built: %d pieces after %d ms, context '%s', strip '%s'" % [r.track.segments.size(), Time.get_ticks_msec() - t0, _context_words(), _strip_text()])
		await _close_rounds(12)
	# Edit at the end: take the last pieces off one by one (four), then thirty more in one cut so there is
	# room, lay 20 as fast as taps go, undo 20 as fast.
	_seg("take 26 pieces off the end, one at a time")
	var n2: int = r.track.segments.size()
	for k: int in 26:
		var b4: int = r.track.segments.size()
		await _cut_watch(r, "h_end%d" % k)
		if r.track.segments.size() >= b4:
			_p9("end cut %d did not take a piece: %d" % [k + 1, b4])
			break
	_seg("")
	_p9("end cuts: %d -> %d pieces, context %s, strip %s" % [n2, r.track.segments.size(), _context_words(), _strip_text()])
	await _turn("h_end", func() -> String: return "pieces %d, strip %s" % [r.track.segments.size(), _strip_text()])
	var base: int = r.track.segments.size()
	_seg("20 pieces laid fast")
	var t1: int = Time.get_ticks_msec()
	await _ctl("s0")
	var laid: int = await _fast(6)
	await _ctl("t1")
	laid += await _fast(7)
	await _ctl("t0")
	laid += await _fast(7)
	_seg("")
	_p9("fast: %d taps, pieces %d -> %d in %d ms, strip %s" % [laid, base, r.track.segments.size(), Time.get_ticks_msec() - t1, _strip_text()])
	await f.shot("h_fast")
	await _turn("h_fast", func() -> String: return "pieces %d, strip %s" % [r.track.segments.size(), _strip_text()])
	var ub: UiButton = _panel().controls[&"undo"]
	var n1: int = r.track.segments.size()
	_seg("undo 20 fast")
	var t2: int = Time.get_ticks_msec()
	var undone: int = 0
	for k: int in 20:
		if ub.disabled:
			break
		await f.tap_button(ub)
		undone += 1
	await f.seconds(0.8)
	_seg("")
	_p9("undo: %d taps, pieces %d -> %d in %d ms, Undo off %s %s" % [undone, n1, r.track.segments.size(), Time.get_ticks_msec() - t2, str(ub.disabled), ub.reason])
	await f.shot("h_undone")
	await _turn("h_undone", func() -> String: return "pieces %d, strip %s" % [r.track.segments.size(), _strip_text()])
	# Lay a few again and finish it so the coaster stands.
	await _ctl("s0")
	await _fast(3)
	await _ctl("context")
	await _finish_wait(240.0)
	_p9("finish at the end: %s" % _finish_state("end"))
	_seg("Build the end finish")
	await _ctl("build")
	await f.seconds(2.0)
	_seg("")
	await _close_rounds(12)
	_p9("closed: %d pieces, context '%s'" % [r.track.segments.size(), _context_words()])
	await _leave_builder()
	# A finished coaster asks to be joined to the paths: say yes so the card is gone.
	await f.seconds(1.5)
	var co: UiButton = f.button("Connect and open")
	if co != null:
		await f.tap_button(co)
		await f.seconds(2.0)
		_p9("Connect and open tapped: ride state %d" % r.state)
	else:
		_p9("no Connect card after leaving the builder: %s" % _buttons_now().substr(0, 160))
	# Paths beside and under, and land beside it.
	await _huge_paths(r)
	await _huge_land(r)
	await _huge_drawn(r)


## Paths beside and under the huge coaster, by drag.
func _huge_paths(r: Ride) -> void:
	var p: Park = _park()
	var a: Vector2i = r.track.station_tile
	await _close_panels_loose()
	await _tap("Paths")
	await f.seconds(0.5)
	await _tap("Path")
	await f.seconds(0.5)
	var far: Vector2i = a
	var far_d: int = 0
	var lo: Vector2i = a
	var hi: Vector2i = a
	for s: TrackSegment in r.track.segments:
		var d: int = absi(s.tile_out.x - a.x) + absi(s.tile_out.y - a.y)
		if d > far_d:
			far_d = d
			far = s.tile_out
		lo = Vector2i(mini(lo.x, s.tile_out.x), mini(lo.y, s.tile_out.y))
		hi = Vector2i(maxi(hi.x, s.tile_out.x), maxi(hi.y, s.tile_out.y))
	_p9("coaster spans tiles %s to %s, station %s, farthest piece %s" % [str(lo), str(hi), str(a), str(far)])
	var from: Vector2i = Vector2i(clampi(lo.x - 2, 2, 60), clampi(lo.y - 2, 2, 60))
	var to: Vector2i = Vector2i(clampi(lo.x - 2, 2, 60), clampi(hi.y + 2, 2, 60))
	await _bring(from)
	_seg("path beside the huge coaster")
	var t0: int = Time.get_ticks_msec()
	await f.drag([_tile_screen(from), _tile_screen(Vector2i(from.x, (from.y + to.y) / 2)), _tile_screen(to)], 16)
	await f.seconds(0.8)
	await f.shot("h_path_beside")
	var cb: UiButton = _bar().confirm_button
	var n0: int = p.world.paths.ids.size()
	if cb != null and cb.is_visible_in_tree() and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(1.0)
	_seg("")
	_p9("path beside: nodes %d -> %d, %d ms, strip '%s'" % [n0, p.world.paths.ids.size(), Time.get_ticks_msec() - t0, _strip_text()])
	await _turn("h_path_beside", func() -> String: return "tool '%s', strip '%s'" % [_tools().tool_name(), _strip_text()])
	var mid: Vector2i = Vector2i((lo.x + hi.x) / 2, (lo.y + hi.y) / 2)
	var u0: Vector2i = Vector2i(clampi(mid.x - 5, 2, 60), mid.y)
	var u1: Vector2i = Vector2i(clampi(mid.x + 5, 2, 60), mid.y)
	await _bring(mid)
	_seg("path under the huge coaster")
	var t1: int = Time.get_ticks_msec()
	await f.drag([_tile_screen(u0), _tile_screen(u1)], 16)
	await f.seconds(0.8)
	await f.shot("h_path_under")
	cb = _bar().confirm_button
	var n2: int = p.world.paths.ids.size()
	if cb != null and cb.is_visible_in_tree() and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(1.0)
	_seg("")
	_p9("path under: nodes %d -> %d, %d ms, strip '%s'" % [n2, p.world.paths.ids.size(), Time.get_ticks_msec() - t1, _strip_text()])
	await _turn("h_path_under", func() -> String: return "tool '%s', strip '%s'" % [_tools().tool_name(), _strip_text()])
	await _close_tool()
	await _clear()


## Land raised next to the coaster (a tile outside every piece's tiles).
func _huge_land(r: Ride) -> void:
	var p: Park = _park()
	var w: World = p.world
	var used: Dictionary = {}
	for s: TrackSegment in r.track.segments:
		for box: Array in s.boxes:
			for dy: int in range(-2, 3):
				for dx: int in range(-2, 3):
					used[Vector2i(int(box[0]) + dx, int(box[1]) + dy)] = true
	var at: Vector2i = Vector2i(-1, -1)
	var sp: Vector2i = r.track.station_tile
	var best: int = 99999
	for y: int in range(3, w.height - 3):
		for x: int in range(3, w.width - 3):
			var t: Vector2i = Vector2i(x, y)
			if used.has(t) or not w.is_owned(t) or w.is_water(t):
				continue
			var d: int = absi(x - sp.x) + absi(y - sp.y)
			# Next to the keep-out ring: a tile whose neighbour in x is in the ring.
			if used.has(Vector2i(x + 1, y)) and d < best:
				best = d
				at = t
	_p9("land beside: tile %s" % str(at))
	if at.x < 0:
		return
	await _close_panels_loose()
	await _tap("Land")
	await f.seconds(0.5)
	await _mode_tap(0)
	await _bring(at)
	await f.tap(_tile_screen(at))
	await f.seconds(0.5)
	var lb: UiLandBar = _land_bar()
	await f.tap_button(lb.up_button)
	await f.tap_button(lb.up_button)
	await f.seconds(0.4)
	await f.shot("h_land_pick")
	var h0: int = w.corner(at.x, at.y)
	var cb: UiButton = _bar().confirm_button
	_seg("land raised beside the huge coaster")
	var t0: int = Time.get_ticks_msec()
	if cb != null and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(1.2)
	_seg("")
	_p9("land beside: corner %d -> %d in %d ms, strip '%s'" % [h0, w.corner(at.x, at.y), Time.get_ticks_msec() - t0, _strip_text()])
	await f.shot("h_land_done")
	await _turn("h_land", func() -> String: return "tool '%s', strip '%s'" % [_tools().tool_name(), _strip_text()])
	await _close_tool()
	await _clear()


## Demolish while drawing: reopen the coaster to build on, cut its end, lay a few, demolish the
## last piece three times, then demolish the whole unfinished ride from its page.
func _huge_drawn(r: Ride) -> void:
	var p: Park = _park()
	await _close_panels_loose()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(1.0)
	var eb: UiButton = f.button("Edit track")
	if eb == null:
		_p9("no Edit track: %s" % _buttons_now().substr(0, 200))
		return
	_seg("Edit track on the huge coaster")
	var t0: int = Time.get_ticks_msec()
	await f.tap_button(eb)
	await f.seconds(1.5)
	_seg("")
	_p9("Edit track: builder '%s' after %d ms, pieces %d, state %d" % [_tools().tool_name(), Time.get_ticks_msec() - t0, r.track.segments.size(), r.state])
	await f.shot("h_edit_open")
	for k: int in 6:
		await _cut_watch(r, "h_drawn%d" % k)
	await _ctl("s0")
	await _fast(3)
	_p9("drawing: %d pieces, context '%s'" % [r.track.segments.size(), _context_words()])
	await f.shot("h_drawing")
	_seg("demolish last piece three times while drawing")
	for k: int in 3:
		var b4: int = r.track.segments.size()
		var dl: UiButton = _panel().controls[&"demolish_last"]
		await f.tap_button(dl)
		await f.seconds(0.4)
		await _accept_card()
		await f.seconds(0.4)
		_p9("demolish last %d: %d -> %d" % [k + 1, b4, r.track.segments.size()])
	_seg("")
	await _turn("h_drawn", func() -> String: return "pieces %d, strip '%s'" % [r.track.segments.size(), _strip_text()])
	await _leave_builder()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(1.0)
	var dm: UiButton = f.button("Demolish")
	var n1: int = p.rides.ids.size()
	var cash0: int = p.finance.cash
	if dm != null:
		_seg("demolish the unfinished huge ride")
		var t1: int = Time.get_ticks_msec()
		await f.tap_button(dm)
		await f.seconds(0.7)
		await f.shot("h_demolish_card")
		await _accept_card()
		await f.seconds(1.5)
		_seg("")
		_p9("demolish whole ride: rides %d -> %d, cash %d -> %d, %d ms" % [n1, p.rides.ids.size(), cash0, p.finance.cash, Time.get_ticks_msec() - t1])
		await f.shot("h_demolished")
	else:
		_p9("no Demolish on the page: %s" % _buttons_now().substr(0, 200))
	await _close_panels_loose()


## Short version for the last question: place the huge coaster, take 6 pieces off the end, lay 3,
## demolish the last piece three times, leave the builder, answer the Connect card, then take the
## whole unfinished ride down with the Demolish tool.
func _t9_hugeq() -> void:
	var p: Park = _park()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var r: Ride = await _ready_named(_huge_word, true)
	if r == null:
		return
	_p9("HUGEQ '%s': %d pieces, builder '%s'" % [r.name, r.track.segments.size(), _tools().tool_name()])
	for k: int in 6:
		await _cut_watch(r, "q_end%d" % k)
	await _ctl("s0")
	await _fast(3)
	_p9("drawing: %d pieces, context '%s'" % [r.track.segments.size(), _context_words()])
	await f.shot("q_drawing")
	_seg("demolish last piece three times while drawing")
	for k: int in 3:
		var b4: int = r.track.segments.size()
		await f.tap_button(_panel().controls[&"demolish_last"])
		await f.seconds(0.4)
		await _accept_card()
		await f.seconds(0.4)
		_p9("demolish last %d: %d -> %d" % [k + 1, b4, r.track.segments.size()])
	_seg("")
	await _leave_builder()
	await f.seconds(2.0)
	for n: Node in f.all_nodes():
		var card: UiConfirm = n as UiConfirm
		if card != null and card.accept_button != null and card.accept_button.is_visible_in_tree():
			_p9("card up after leaving the builder: accept '%s', cancel '%s', words %s" % [card.accept_button.label, card.cancel_button.label if card.cancel_button != null else "none", " | ".join(f.all_label_texts()).substr(0, 260)])
			await f.shot("q_card")
			if card.cancel_button != null:
				await f.tap_button(card.cancel_button)
			break
	await f.seconds(0.8)
	await f.shot("q_after_card")
	await _tap("Demolish")
	await f.seconds(0.6)
	var k2: int = r.track.segments.size() / 2
	await _bring_seg(r, k2)
	var n1: int = p.rides.ids.size()
	var cash0: int = p.finance.cash
	_seg("demolish the unfinished huge ride with the Demolish tool")
	var t0: int = Time.get_ticks_msec()
	await f.tap(_seg_screen(r, k2))
	await f.seconds(0.8)
	await f.shot("q_demolish_pick")
	var cb: UiButton = _bar().confirm_button
	_p9("demolish tool picked a piece: confirm '%s' on %s, strip '%s'" % [cb.label if cb != null else "none", str(cb != null and cb.is_visible_in_tree() and not cb.disabled), _strip_text()])
	# The pick may already have put the card up: answer it first, tap the button only when it did not.
	var yes: bool = await _accept_card()
	if not yes and cb != null and cb.is_visible_in_tree() and not cb.disabled:
		await f.tap_button(cb)
		await f.seconds(0.6)
		await f.shot("q_demolish_card")
		yes = await _accept_card()
	await f.seconds(1.5)
	_p9("demolish card answered: %s" % str(yes))
	_seg("")
	_p9("demolish whole ride: rides %d -> %d, cash %d -> %d, %d ms" % [n1, p.rides.ids.size(), cash0, p.finance.cash, Time.get_ticks_msec() - t0])
	await f.shot("q_demolished")
	await _turn("q_demolished", func() -> String: return "rides %d, tool '%s'" % [p.rides.ids.size(), _tools().tool_name()])
	await _close_tool()


## Prints, for every frame over 60 ms, the timers the instrumented copy of the game keeps in
## OpenProfile (only a scratch copy has them): name, count, ms. Last in the frame, so it sees all.
class PtWatch:
	extends Node
	const OP = preload("res://src/render/open_profile.gd")
	var _last: int = 0
	var _frame: int = 0
	var _marks: PackedStringArray = PackedStringArray()
	var _acc: Dictionary = {}
	var _frame_n: Dictionary = {}

	func _init() -> void:
		process_priority = 100000
		OP.on = true

	## False: no line per slow frame (printing costs milliseconds a line and slows the frames after it); only the totals at each mark.
	var verbose: bool = true
	var buffered: bool = false
	var _buf: PackedStringArray = PackedStringArray()
	var slow_ms: float = 60.0
	var _t_pre: int = 0
	var _t_post: int = 0
	var _t_watch: int = 0
	var _gap: String = ""

	func _on_pre() -> void:
		_t_pre = Time.get_ticks_usec()

	func _on_post() -> void:
		_t_post = Time.get_ticks_usec()

	func _ready() -> void:
		RenderingServer.frame_pre_draw.connect(_on_pre)
		RenderingServer.frame_post_draw.connect(_on_post)
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

	var _proc_end: int = 0
	var _late_n: int = 0

	## Runs in the flush of deferred calls at the end of the frame, after every call queued before it.
	func _late() -> void:
		var late: float = float(Time.get_ticks_usec() - _proc_end) / 1000.0
		if late > 20.0:
			print("PT|   deferred calls after the watch, same frame: %.0f ms (frame %d)" % [late, _frame])
		_late_n += 1

	func _out(text: String) -> void:
		if buffered:
			_buf.append(text)
		else:
			print(text)

	func mark(text: String) -> void:
		for line: String in _buf:
			print(line)
		_buf = PackedStringArray()
		_marks.append(text)
		_flush_acc(text)

	## The totals of every timer since the last mark: name, count, total ms, mean ms.
	func _flush_acc(text: String) -> void:
		var keys: Array = _acc.keys()
		keys.sort()
		var any: bool = false
		for k: String in keys:
			if float(_acc[k]) >= 15.0 and _frame_n.get(k, 0) > 0:
				if not any:
					print("PT| TOTALS before mark '%s'" % text)
					any = true
				print("PT|   SUM %-70s n=%-4d total %8.1f ms mean %7.2f" % [k, int(_frame_n[k]), float(_acc[k]), float(_acc[k]) / float(_frame_n[k])])
		_acc.clear()
		_frame_n.clear()

	func _process(_delta: float) -> void:
		var now: int = Time.get_ticks_usec()
		var dt: float = float(now - _last) / 1000.0 if _last != 0 else 0.0
		_last = now
		_frame += 1
		# What came between the last watch call and this one, in the frame before: the deferred calls and
		# freed nodes (watch to pre draw), the draw (pre to post draw), and the rest (post draw to here).
		if _t_watch != 0 and _t_pre >= _t_watch and _t_post >= _t_pre:
			_gap = "after the watch: deferred and freed %.0f ms, draw %.0f ms, then %.0f ms until the next frame" % [float(_t_pre - _t_watch) / 1000.0, float(_t_post - _t_pre) / 1000.0, float(now - _t_post) / 1000.0]
		else:
			_gap = ""
		for m: String in _marks:
			print("PT| ---- %s (frame %d)" % [m, _frame])
		_marks = PackedStringArray()
		var opv: Variant = OP
		var opn: Dictionary = opv.n
		for k: String in OP.ms.keys():
			_acc[k] = float(_acc.get(k, 0.0)) + OP.ms[k]
			_frame_n[k] = int(_frame_n.get(k, 0)) + int(opn.get(k, 1))
		if verbose and dt > slow_ms and not OP.ms.is_empty():
			var rid: RID = get_viewport().get_viewport_rid()
			var cpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
			var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
			if _gap != "":
				_out("PT|   (frame before) %s" % _gap)
			_out("PT| FRAME %d wall %.0f ms (render of the frame before: cpu %.0f ms, gpu %.0f ms; engine process time %.0f ms)" % [_frame, dt, cpu_ms, gpu_ms, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
			var keys: Array = OP.ms.keys()
			keys.sort()
			for k: String in keys:
				if OP.ms[k] >= 0.5:
					_out("PT|   %-72s n=%-4d %8.1f ms" % [k, int(opn.get(k, 0)), OP.ms[k]])
		OP.clear()
		_proc_end = Time.get_ticks_usec()
		_t_watch = _proc_end
		call_deferred("_late")


var _pt: PtWatch = null


func _t9_place() -> void:
	var p: Park = _park()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	_pt = PtWatch.new()
	_pt.verbose = not _pt_quiet
	root.add_child(_pt)
	for word: String in _place_words:
		_seg("place %s" % word)
		var r: Ride = await _ready_named(word, _place_edit)
		_seg("")
		if r == null:
			_p9("PLACE no ride for %s" % word)
			continue
		_p9("PLACE %s: %d pieces, state %d, tool %s" % [r.name, r.track.segments.size(), r.state, _tools().tool_name()])
		await f.seconds(2.0)
		await _close_panels_loose()
		await _close_tool()
		var gone: CommandResult = p.execute(RideArea.ride_demolish(r.id, false))
		await f.until(func() -> bool: return p.rides.ride(r.id) == null, 30.0)
		_p9("PLACE demolished %s: %s, gone %s" % [r.name, str(gone.ok), str(p.rides.ride(r.id) == null)])
		await f.seconds(2.0)
