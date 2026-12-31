# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/capture/tenth_round.gd"
## The replay of the tenth QA round on the fixed build. By finger only, windowed, one at a time:
##
##   bash tools/capture/tenth_round.sh window 1500 --park=sandbox --part=fold --hands=1 --skip=2 [--textscale=150]
##   bash tools/capture/tenth_round.sh window 1500 --park=sandbox --part=slope
##   bash tools/capture/tenth_round.sh window 900 --park=load --load=<park_y2.json> --part=moveflat
##   bash tools/capture/tenth_round.sh window 900 --park=sandbox --part=mech
##   bash tools/capture/tenth_round.sh window 600 --park=load --load=<park_n6.json> --part=night
##   bash tools/capture/tenth_round.sh window 600 --park=load --load=<park_y2.json> --part=ride
##
## --part= (comma list): fold (the Finish card folded and opened again), slope (two coasters on a hill,
## the Connect card, its price, Undo, the Connect button of the step line), moveflat (a flat ride moved:
## ghost, Nearest place, Connect card, Undo with the card up, Undo with guests aboard), mech (a broken
## ride with no mechanic: the Hire button on the ride page and in the builder), night (the broken sign at
## the farthest zoom), ride (the ride camera at night on the fold and the cover).
## Lines: T10| notes. The script breaks rides itself where it says SETUP.

const SLOPES: Array[Dictionary] = [
	{"title": "Hyper Coaster", "hill": true, "pieces": [["s1", 5], ["s0", 1], ["t-1", 2]], "style": "Wild"},
	{"title": "Mine Train Coaster", "hill": true, "pieces": [["s1", 3], ["s0", 1], ["t1", 2]], "style": "Simple"},
]

var _undo_probe: bool = false
## --k1= and --k2= take the n-th station spot that is free of warnings, nearest the gate first, for the two slope coasters.
var _k1: int = 0
var _k2: int = 1
## --flip turns the bends of both slope coasters the other way (the near hill leaves the map one way).
var _flip: bool = false


func _init() -> void:
	_out = "res://docs/soak/tenth/"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--k1="):
			_k1 = int(arg.get_slice("=", 1))
		elif arg == "--flip":
			_flip = true
		elif arg.begins_with("--k2="):
			_k2 = int(arg.get_slice("=", 1))
	super()


func _run() -> void:
	await f.frames(2)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	f.game_root.add_child(main)
	_main = main
	await f.frames(2)
	print("FH| window %s, logical %s, dp scale %.3f, text %d%%" % [root.size, f.visible_size(), UiScale.k, roundi(UiScale.text_scale * 100.0)])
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
	for part: String in ["fold", "slope", "moveflat", "mech", "night", "ride"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"fold":
					await _task("the Finish card folded and opened", _t10_hands)
				"slope":
					await _task("two coasters on a slope", _t11_slope)
				"moveflat":
					await _task("a flat ride moved", _t11_move)
				"mech":
					await _task("a broken ride with no mechanic", _t11_mech)
				"night":
					await _task("the broken sign at the farthest zoom", _t11_night)
				"ride":
					await _task("the ride camera at night", _t11_ride)
	_finish(0)


func _speed_set(n: int) -> void:
	var ps: Control = _park_screen()
	if ps.has_method("set_speed"):
		ps.call("set_speed", n)
	await f.seconds(0.3)


## The Connect card on the screen, or null.
func _ccard() -> Control:
	return _node_of("UiConnectCard")


func _cstate(card: Control) -> Dictionary:
	return card.get("state") as Dictionary if card != null and is_instance_valid(card) else {}


# 2. Coasters on a slope -----------------------------------------------------------------

func _t11_slope() -> void:
	_after_pass = _connect_probe
	_undo_probe = false
	_skip_extra = -10 + _k1
	await _hand10(_flipped(SLOPES[0]), 2)
	_undo_probe = true
	_skip_extra = -25 + _k2
	await _hand10(_flipped(SLOPES[1]), 5)
	_after_pass = Callable()
	await _speed_set(4)


func _flipped(spec: Dictionary) -> Dictionary:
	if not _flip:
		return spec
	var out: Dictionary = spec.duplicate(true)
	for pc: Array in (out["pieces"] as Array):
		if str(pc[0]).begins_with("t"):
			pc[0] = "t1" if str(pc[0]) == "t-1" else "t-1"
	return out


## After a test passed: the steps of the step line until the Connect card, its words while it looks and
## when it is ready, its price against the cash, Undo, and the Connect button of the step line.
func _connect_probe(r: Ride, title: String) -> void:
	var p: Park = _park()
	await _speed_set(0)
	var tapped: PackedStringArray = PackedStringArray()
	var card: Control = null
	var first_words: String = ""
	for i: int in 12:
		card = _ccard()
		if card == null:
			for t: String in ["Place entrance and exit, connect, open", "Connect and open", "Connect for me", "Connect", "Open it", "Just open"]:
				var b: UiButton = f.button(t)
				if b != null and b.is_visible_in_tree() and not b.disabled and f.covered_by(b) == null:
					tapped.append(t)
					await f.tap_button(b)
					break
			# Look every frame for a few seconds: the first words of the card are short lived.
			for k: int in 90:
				await f.frames(1)
				card = _ccard()
				if card != null:
					break
		if card != null:
			break
		await f.seconds(0.6)
	if card == null:
		_p10("[%s] no Connect card after %s. Buttons: %s" % [title, str(tapped), _buttons_now().substr(0, 200)])
		f.finding("High", "ui-dev", "No Connect card for %s" % title, "Taps: %s. Buttons: %s" % [str(tapped), _buttons_now().substr(0, 160)], f.last_shot)
		await _speed_set(4)
		return
	var st: Dictionary = _cstate(card)
	first_words = str(st.get("words", ""))
	_p10("[%s] Connect card up after %s: looking %s, words '%s', accept '%s' off %s" % [title, str(tapped), str(st.get("looking")), first_words, str(st.get("accept")), str((card.get("accept_button") as UiButton).disabled)])
	await f.shot("s_%s_card_first" % title.left(4).to_lower())
	var t0: int = Time.get_ticks_msec()
	await f.until(func() -> bool: return not is_instance_valid(card) or not bool(_cstate(card).get("looking", false)), 90.0)
	st = _cstate(card)
	_p10("[%s] card ready after %d ms: words '%s', accept '%s', cancel '%s', easy %s, opens %s" % [title, Time.get_ticks_msec() - t0, str(st.get("words")), str(st.get("accept")), str(st.get("cancel")), str(st.get("easy")), str(st.get("opens"))])
	await f.seconds(0.5)
	await f.shot("s_%s_card_ready" % title.left(4).to_lower())
	var made: Dictionary = st.get("made", {}) as Dictionary
	var cost: int = int(made.get("cost", 0))
	var levels: int = int(made.get("levels", 0))
	var cash0: int = p.finance.cash
	var link0: String = RideLink.problem(p, r)
	var acc: UiButton = card.get("accept_button") as UiButton
	if not bool(st.get("easy", false)):
		await _dump_slope(r, title, st)
		_p10("[%s] the card is not an easy one: words '%s'. Not tapped." % [title, str(st.get("words"))])
		f.finding("High", "ui-dev", "The Connect card of %s has no one tap plan" % title, "Words '%s', accept '%s'." % [str(st.get("words")), str(st.get("accept"))], f.last_shot)
		await _speed_set(4)
		return
	var touches0: int = f.counted
	await f.tap_button(acc)
	await f.seconds(1.5)
	var cash1: int = p.finance.cash
	_p10("[%s] accepted: cost on the card %d, levels %d, cash %d -> %d (fell by %d), link '%s' -> '%s', ride state %d, one tap (%d touches), card gone %s" % [title, cost, levels, cash0, cash1, cash0 - cash1, link0, RideLink.problem(p, r), r.state, f.counted - touches0, str(_ccard() == null)])
	await f.shot("s_%s_connected" % title.left(4).to_lower())
	if cash0 - cash1 != cost:
		f.finding("High", "ui-dev", "The cash fell by %d, the card said %d (%s)" % [cash0 - cash1, cost, title], "Paused, so no income in between.", f.last_shot)
	if not _undo_probe:
		await _speed_set(4)
		return
	# One Undo gives it all back.
	var ub: UiButton = f.button("Undo")
	if ub == null:
		_p10("[%s] no Undo button" % title)
	else:
		var touches1: int = f.counted
		await f.tap_button(ub)
		await f.seconds(1.5)
		_p10("[%s] after one Undo (%d touches): cash %d (before the connect %d), link '%s', ride state %d" % [title, f.counted - touches1, p.finance.cash, cash0, RideLink.problem(p, r), r.state])
		await f.shot("s_%s_undone" % title.left(4).to_lower())
		if p.finance.cash != cash0:
			f.finding("High", "ui-dev", "One Undo did not give the whole price of the connect back (%s)" % title, "Cash %d, before %d." % [p.finance.cash, cash0], f.last_shot)
	# The Connect button of the step line only opens the card.
	var cash2: int = p.finance.cash
	var cb: UiButton = f.button("Connect")
	if cb == null:
		cb = f.button("Connect", true)
	_p10("[%s] step line buttons: %s" % [title, _buttons_now().substr(0, 200)])
	if cb != null:
		await f.tap_button(cb)
		await f.seconds(1.2)
		var card2: Control = _ccard()
		_p10("[%s] tapped '%s': card up %s, cash %d (was %d), link '%s'" % [title, cb.label, str(card2 != null), p.finance.cash, cash2, RideLink.problem(p, r)])
		await f.shot("s_%s_connect_button" % title.left(4).to_lower())
		if card2 == null or p.finance.cash != cash2:
			f.finding("High", "ui-dev", "The Connect button of the step line did not only open the card", "Card up %s, cash %d to %d." % [str(card2 != null), cash2, p.finance.cash], f.last_shot)
		if card2 != null:
			var no: UiButton = card2.get("cancel_button") as UiButton
			if no != null:
				await f.tap_button(no)
				await f.seconds(0.6)
	else:
		_p10("[%s] no Connect button on the step line" % title)
	await _speed_set(4)


# 3. A flat ride moved -------------------------------------------------------------------

func _move_tool() -> Object:
	return _tools().get("_tool") as Object


func _ghost_tile() -> Vector2i:
	var t: Object = _move_tool()
	return t.get("_tile") as Vector2i if t != null else Vector2i(-9, -9)


func _t11_move() -> void:
	var p: Park = _park()
	var r: Ride = _open_ride_of(false)
	if r == null:
		_p10("no open flat ride")
		return
	var home: Vector2i = r.tile
	f.reset_count()
	await _speed_set(4)
	for round_i: int in 2:
		await _close_panels_loose()
		await _close_tool()
		await _clear()
		var spots: Array[Vector2i] = [r.tile]
		for t0: Vector2i in r.tiles:
			if spots.size() < 7 and not spots.has(t0):
				spots.append(t0)
		var mb: UiButton = null
		for spot: Vector2i in spots:
			await _close_panels_loose()
			await _bring(spot)
			await f.tap(_tile_screen(spot))
			await f.seconds(0.9)
			mb = f.button("Move")
			if mb != null:
				break
		if mb == null:
			f.finding("High", "ui-dev", "No Move button on the page of %s" % r.name, _buttons_now(), f.last_shot)
			return
		await f.tap_button(mb)
		await f.seconds(1.0)
		var yes: UiButton = f.button("Close and move")
		if yes != null:
			await f.tap_button(yes)
			await f.seconds(1.0)
		await f.until(func() -> bool: return _tools().tool_name().begins_with("move") and not _bar_words().begins_with("Waiting") and not _bar_words().begins_with("Riders"), 120.0)
		var target: Vector2i = Vector2i(-1, -1)
		var tried_near: bool = false
		for c: Vector2i in _cands_for(r):
			await _bring(c)
			await f.tap(_tile_screen(c))
			await f.seconds(1.0)
			target = c
			var fits: bool = _cb().label.begins_with("Move") and not _cb().disabled
			_p10("[move %d] tapped %s: ghost at %s, fits %s, confirm %s, text %s" % [round_i + 1, str(c), str(_ghost_tile()), str(fits), _cb().label, _bar_words()])
			if fits:
				break
			var near: UiButton = f.button("Nearest place")
			if near != null and not near.disabled and not tried_near:
				tried_near = true
				await f.shot("mv%d_not_fit_%s" % [round_i + 1, str(c.x)])
				await f.tap_button(near)
				var tool: Object = _move_tool()
				await f.until(func() -> bool: return tool == null or not bool(tool.get("searching")), 40.0)
				await f.seconds(1.0)
				_p10("[move %d] Nearest place from %s: ghost now %s, text %s, confirm %s off %s" % [round_i + 1, str(c), str(_ghost_tile()), _bar_words(), _cb().label, str(_cb().disabled)])
				await f.shot("mv%d_nearest" % (round_i + 1))
				if _cb().label.begins_with("Move") and not _cb().disabled:
					break
		await f.shot("mv%d_ghost_tapped" % (round_i + 1))
		if _cb().disabled or not _cb().label.begins_with("Move"):
			_p10("[move %d] the ghost does not fit: strip '%s'" % [round_i + 1, _bar_words()])
			await _close_tool()
			continue
		var cash0: int = p.finance.cash
		await f.tap_button(_cb())
		await f.seconds(2.0)
		var card: Control = _ccard()
		_p10("[move %d] moved: ride at %s (home %s), state %d, link '%s', Connect card up %s: words '%s', accept '%s'" % [round_i + 1, str(r.tile), str(home), r.state, RideLink.problem(p, r), str(card != null), str(_cstate(card).get("words", "")), str(_cstate(card).get("accept", ""))])
		await f.shot("mv%d_card" % (round_i + 1))
		if round_i == 0:
			# Undo in one tap with the card up.
			var ub: UiButton = f.button("Undo")
			if ub != null:
				var t1: int = f.counted
				await f.tap_button(ub)
				await f.seconds(1.8)
				_p10("[move 1] Undo with the card up (%d touches): ride at %s (home %s), cash %d (before %d), card up %s, link '%s', state %d" % [f.counted - t1, str(r.tile), str(home), p.finance.cash, cash0, str(_ccard() != null), RideLink.problem(p, r), r.state])
				await f.shot("mv1_undo_with_card")
				if r.tile != home:
					f.finding("High", "ui-dev", "Undo with the Connect card up did not bring %s back" % r.name, "At %s, home %s." % [str(r.tile), str(home)], f.last_shot)
			else:
				_p10("[move 1] no Undo button with the card up: %s" % _buttons_now().substr(0, 200))
		else:
			# Connect, open again, wait for guests aboard, then Undo.
			var accept: UiButton = card.get("accept_button") as UiButton if card != null else null
			if accept != null:
				_p10("[move 2] tapping '%s'" % accept.label)
				await f.tap_button(accept)
				await f.seconds(2.0)
			_p10("[move 2] after the card: state %d, link '%s'" % [r.state, RideLink.problem(p, r)])
			if r.state != Ride.State.OPEN:
				for t: String in ["Open it", "Open and ride", "Just open", "Connect and open"]:
					var ob: UiButton = f.button(t)
					if ob != null and not ob.disabled and f.covered_by(ob) == null:
						await f.tap_button(ob)
						await f.seconds(1.5)
						break
			_p10("[move 2] open again: state %d, buttons %s" % [r.state, _buttons_now().substr(0, 160)])
			await f.shot("mv2_open_again")
			await _speed_set(4)
			var aboard: bool = await f.until(func() -> bool: return r.riders.size() > 0, 240.0)
			await _speed_set(0)
			var tiles0: int = _path_tiles()
			_p10("[move 2] guests aboard %s (%d riders), path tiles %d, link '%s'" % [str(aboard), r.riders.size(), tiles0, RideLink.problem(p, r)])
			var ub2: UiButton = f.button("Undo")
			if ub2 != null:
				await f.tap_button(ub2)
				await f.seconds(1.8)
				_p10("[move 2] Undo with guests aboard: ride at %s (moved to %s), state %d, link '%s', path tiles %d (before %d), words '%s'" % [str(r.tile), str(r.tile), r.state, RideLink.problem(p, r), _path_tiles(), tiles0, " | ".join(f.all_label_texts()).substr(0, 260)])
				await f.shot("mv2_undo_aboard")
			await _speed_set(4)


func _path_tiles() -> int:
	return _park().world.path_pieces


## Dry owned tiles 6 to 24 away from the ride, sampled every third tile, those near 12 away first.
func _cands_for(r: Ride) -> Array[Vector2i]:
	var w: World = _park().world
	var here: Vector2i = r.tile
	var out: Array[Vector2i] = []
	for y: int in range(4, w.height - 4, 3):
		for x: int in range(4, w.width - 4, 3):
			var t: Vector2i = Vector2i(x, y)
			var d: int = absi(x - here.x) + absi(y - here.y)
			if d >= 6 and d <= 24 and w.is_owned(t) and not w.is_water(t):
				out.append(t)
	out.sort_custom(func(l: Vector2i, rr: Vector2i) -> bool: return absi(absi(l.x - here.x) + absi(l.y - here.y) - 12) < absi(absi(rr.x - here.x) + absi(rr.y - here.y) - 12))
	return out.slice(0, 40)


# 4. A broken ride, no mechanic ---------------------------------------------------------------

## SETUP by script: the ride breaks as a roll of the dice would have it.
func _break_now(r: Ride) -> bool:
	var p: Park = _park()
	var kinds: PackedStringArray = p.rides.breakdown_types(r)
	if kinds.is_empty():
		_p10("SETUP: no breakdown type for %s" % r.name)
		return false
	p.rides.call("_break", p, r, kinds[0])
	_p10("SETUP: %s broken by script (%s), state %d" % [r.name, kinds[0], r.state])
	return r.state == Ride.State.BROKEN


func _t11_mech() -> void:
	var p: Park = _park()
	await _speed_set(4)
	await _ready_one(0, false)
	var a: Ride = _coaster()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var b: Ride = await _place_edit10(1)
	if a == null or b == null:
		_p10("no two coasters")
		return
	# B in the builder: test, open.
	await _ctl("context")
	await f.until(func() -> bool: return b.track.test_state == TrackRide.TestState.PASSED or b.track.test_state == TrackRide.TestState.FAILED, 300.0)
	await f.seconds(1.0)
	await _next9(b, "builder ride")
	await f.until(func() -> bool: return b.state == Ride.State.OPEN, 60.0)
	await _speed_set(0)
	_p10("staff now %d, rides %s" % [p.staff.ids.size(), "%s %d, %s %d" % [a.name, a.state, b.name, b.state]])
	var ok_b: bool = _break_now(b)
	var ok_a: bool = _break_now(a)
	await f.seconds(1.0)
	_p10("builder open %s: strip '%s', buttons %s" % [str(_tools().tool_name().begins_with("track")), _strip_text(), _buttons_now().substr(0, 260)])
	await _turn("mech_builder", func() -> String: return "strip '%s' | %s" % [_strip_text(), _buttons_now().substr(0, 200)])
	var hb: UiButton = f.button("Hire a mechanic", true)
	_p10("builder Hire button: %s" % (("'%s' off %s" % [hb.label, str(hb.disabled)]) if hb != null else "missing"))
	if hb == null:
		f.finding("High", "ui-dev", "No Hire a mechanic button in the builder of a broken ride", "Strip '%s'. Buttons: %s" % [_strip_text(), _buttons_now().substr(0, 160)], f.last_shot)
	await _close_panels_loose()
	await _leave_builder()
	await _close_tool()
	await _clear()
	# A on its page.
	await _bring(a.track.station_tile)
	await f.tap(_tile_screen(a.track.station_tile))
	await f.seconds(1.0)
	await _turn("mech_page", func() -> String: return "buttons %s" % _buttons_now().substr(0, 220))
	var hp: UiButton = f.button("Hire a mechanic", true)
	_p10("page Hire button: %s; words %s" % [(("'%s' off %s" % [hp.label, str(hp.disabled)]) if hp != null else "missing"), " | ".join(f.all_label_texts()).substr(0, 300)])
	if hp == null:
		f.finding("High", "ui-dev", "No Hire a mechanic button on the page of a broken ride", "Buttons: %s" % _buttons_now().substr(0, 160), f.last_shot)
		return
	var cash0: int = p.finance.cash
	var staff0: int = p.staff.ids.size()
	await f.tap_button(hp)
	await f.seconds(1.5)
	_p10("hired: cash %d -> %d (fell by %d), staff %d -> %d, toast/words %s" % [cash0, p.finance.cash, cash0 - p.finance.cash, staff0, p.staff.ids.size(), " | ".join(f.all_label_texts()).substr(0, 300)])
	await f.shot("mech_hired")
	await _speed_set(4)
	await f.seconds(40.0)
	_p10("40 s later at 4x: %s %d, %s %d (OPEN is %d)" % [a.name, a.state, b.name, b.state, Ride.State.OPEN])
	if not (ok_a and ok_b):
		_p10("note: a ride did not break by script")


# 5. Night -----------------------------------------------------------------------------------

func _t11_night() -> void:
	var p: Park = _park()
	await _speed_set(0)
	var c: Vector2 = _middle()
	_p10("night: phase %s, rides %d" % [DayNight.phase_name(DayNight.phase_at(p.clock.tick)), p.rides.ids.size()])
	var broken: Array[Ride] = []
	for id: int in p.rides.ids:
		if p.rides.ride(id).state == Ride.State.BROKEN:
			broken.append(p.rides.ride(id))
	_p10("broken rides: %s" % str(broken.map(func(r: Ride) -> String: return "%s at %s" % [r.name, str(_ride_tile(r))])))
	if not broken.is_empty():
		await _bring(_ride_tile(broken[0]))
	var z0: float = _cam().zoom_dp
	for i: int in 8:
		await f.pinch(c, 420.0, 140.0)
		await f.seconds(0.4)
	_p10("zoom %.1f dp (was %.1f)" % [_cam().zoom_dp, z0])
	await f.shot("nt_farthest")
	await _turn("nt_far", func() -> String: return "zoom %.1f" % _cam().zoom_dp)
	# One step in from the farthest, then two.
	await f.pinch(c, 140.0, 280.0)
	await f.seconds(0.6)
	await f.shot("nt_one_in")
	await f.pinch(c, 140.0, 280.0)
	await f.seconds(0.6)
	await f.shot("nt_two_in")
	for r: Ride in broken:
		await _bring(_ride_tile(r))
		await f.seconds(0.6)
		await f.shot("nt_broken_%s" % r.name.left(4).to_lower())


# 6. The ride camera, at night ----------------------------------------------------------------

func _t11_ride() -> void:
	var p: Park = _park()
	var r: Ride = _open_ride_of(true)
	if r == null:
		_p10("no open coaster")
		return
	await _speed_set(1)
	var st: Vector2i = r.track.station_tile
	await _close_panels_loose()
	await _bring(st)
	await _zoom_to(60.0)
	await _bring(st)
	await f.shot("rc_station_close")
	await f.tap(_tile_screen(st))
	await f.seconds(1.0)
	var rb: UiButton = f.button("Ride it")
	if rb == null:
		_p10("no Ride it on the page: %s" % _buttons_now().substr(0, 200))
		f.finding("High", "ui-dev", "No Ride it on the page of %s" % r.name, _buttons_now(), f.last_shot)
		return
	await f.tap_button(rb)
	await f.seconds(3.0)
	_p10("ride camera up: buttons %s" % _buttons_now().substr(0, 200))
	await f.shot("rc_inner_1")
	await f.seconds(3.0)
	await f.shot("rc_inner_2")
	await _shape(true)
	_p10("cover: buttons %s" % _buttons_now().substr(0, 200))
	await f.shot("rc_cover")
	var seat: UiButton = f.button("Next seat")
	if seat != null:
		await f.tap_button(seat)
		await f.seconds(1.5)
		await f.shot("rc_cover_next_seat")
		_p10("Next seat tapped on the cover")
	else:
		_p10("no Next seat button on the cover")
	await _shape(false)
	await f.seconds(1.0)
	await f.shot("rc_back")
	seat = f.button("Next seat")
	if seat != null:
		for k: int in 3:
			await f.tap_button(seat)
			await f.seconds(1.2)
			await f.shot("rc_seat_%d" % (k + 1))
	else:
		_p10("no Next seat button on the open Fold")
	var leave: UiButton = f.button("Leave")
	if leave == null:
		for n: Node in f.all_nodes():
			var ub: UiButton = n as UiButton
			if ub != null and ub.is_visible_in_tree() and ub.icon == &"close" and ub.look == UiButton.Look.PRIMARY:
				leave = ub
	if leave != null:
		await f.tap_button(leave)
		await f.seconds(2.0)
		await f.shot("rc_left")
		_p10("left the ride: park screen back, buttons %s" % _buttons_now().substr(0, 160))
	else:
		f.finding("High", "ui-dev", "No Leave button in the ride camera", _buttons_now(), f.last_shot)


## For the area planner: the park at this moment as JSON, and the distances from the station to the paths.
func _dump_slope(r: Ride, title: String, st: Dictionary) -> void:
	var p: Park = _park()
	var tag: String = title.left(4).to_lower()
	var keys: Array[Vector2i] = [r.track.station_tile, r.entrance, r.exit]
	var names: PackedStringArray = PackedStringArray(["station", "entrance", "exit"])
	var line: String = "[%s] DUMP ride id %d %s tile %s state %d, station %s, entrance %s dir %d, exit %s dir %d, link %s, card words %s" % [title, r.id, r.name, str(r.tile), r.state, str(r.track.station_tile), str(r.entrance), r.entrance_dir, str(r.exit), r.exit_dir, RideLink.problem(p, r), str(st.get("words", ""))]
	_p10(line)
	for i: int in 3:
		var best: int = 1 << 30
		var best_t: Vector2i = Vector2i(-1, -1)
		var best_z: int = 0
		var best_cheb: int = 1 << 30
		for id: int in p.world.paths.ids:
			var n: PathNode = p.world.paths.node(id)
			if n.kind != PathNode.KIND_PATH:
				continue
			var d: int = absi(n.tile.x - keys[i].x) + absi(n.tile.y - keys[i].y)
			if d < best:
				best = d
				best_t = n.tile
				best_z = n.z
				best_cheb = maxi(absi(n.tile.x - keys[i].x), absi(n.tile.y - keys[i].y))
		_p10("[%s] DUMP nearest normal path to the %s %s: tile %s z %d, %d tiles by steps (%d by the longer axis); ground z of the %s %s" % [title, names[i], str(keys[i]), str(best_t), best_z, best, best_cheb, names[i], str(p.world.height_at(keys[i]) if p.world.has_method("height_at") else "?")])
	var gate: Vector2i = p.entrance_tile if "entrance_tile" in p else Vector2i(-1, -1)
	_p10("[%s] DUMP park gate %s, path nodes %d, rides %d" % [title, str(gate), p.world.paths.ids.size(), p.rides.ids.size()])
	var dict: Dictionary = SaveStore.park_to_dict(p)
	dict["qa_ride_id"] = r.id
	dict["qa_station_tile"] = [r.track.station_tile.x, r.track.station_tile.y]
	var path: String = _out.path_join("%s.json" % ("hype" if tag == "hype" else "mine"))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(dict))
		file.close()
		_p10("[%s] DUMP park written to %s" % [title, path])
	else:
		_p10("[%s] DUMP could not write %s" % [title, path])
	# An overview: the station and the path, from far enough. The card goes first.
	var cc: Control = _ccard()
	if cc != null:
		var no: UiButton = cc.get("cancel_button") as UiButton
		if no != null:
			await f.tap_button(no)
			await f.seconds(0.8)
	await _speed_set(0)
	await _bring(r.track.station_tile)
	await _zoom_to(14.0)
	await _bring(r.track.station_tile)
	await f.shot("s_%s_overview" % tag)
	await _zoom_to(7.0)
	await _bring(r.track.station_tile)
	await f.shot("s_%s_overview_far" % tag)
