# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/capture/fifth_round.gd"
## The sixth QA round: a player who has got good. By finger only. Windowed, one at a time:
##
##   bash tools/capture/sixth_round.sh window 900 --park=s02 --part=edit
##
## ## --part= (comma list): edit (place a ready made coaster, open it, then edit it
## three times: pieces off, Finish it for me with Simple, Gentle and Wild, test,
## fix, open again), run (more coasters close to the first, stalls, staff, a loan,
## the goal, game months), save (Undo, save, leave, load, go on).
## Lines: R6| notes, FINDING| findings.

func _init() -> void:
	_out = "res://docs/soak/sixth/"


func _run() -> void:
	await f.frames(2)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	f.game_root.add_child(main)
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
	for part: String in ["edit", "run", "save", "busy"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"edit":
					await _task("place, open and edit a ready made coaster", _t6_edit)
				"run":
					await _task("run the park", _t6_run)
				"save":
					await _task("undo, save, leave, load", _t6_save)
				"busy":
					await _task("edit an open coaster with riders on it", _t6_busy)
	_finish(0)


func _buttons_now() -> String:
	var out: PackedStringArray = PackedStringArray()
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b != null and b.is_visible_in_tree() and b.label != "" and f.covered_by(b) == null:
			out.append(b.label)
	return ",".join(out)


func _sig() -> String:
	var p: Park = _park()
	var bits: PackedStringArray = PackedStringArray()
	bits.append("cash %d" % p.finance.cash)
	bits.append("month %d" % p.clock.month())
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		bits.append("%s:%d:%d:%d" % [r.name, r.state, r.track.segments.size() if r.track != null else -1, r.track.test_state if r.track != null else -1])
	bits.append("stalls %d staff %d" % [p.stalls.ids.size(), p.staff.ids.size()])
	return " | ".join(bits)


# 1. Place, open, edit ---------------------------------------------------------------

func _t6_edit() -> void:
	await _ready_one(0, false)
	var r: Ride = _coaster()
	if r == null:
		f.finding("High", "ui-dev", "No coaster after the ready made placement", "", f.last_shot)
		return
	print("R6| first coaster '%s': state %d, %d pieces, signature %s" % [r.name, r.state, r.track.segments.size(), _sig()])
	for style: String in ["Simple", "Gentle", "Wild"]:
		await _edit_cycle(r, style)


func _open_editor(r: Ride) -> bool:
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(0.9)
	var edit: UiButton = f.button("Edit track")
	if edit == null:
		print("R6| no Edit track on the ride page. Buttons: %s" % _buttons_now())
		f.finding("High", "ui-dev", "No Edit track on the ride page of %s" % r.name, "Buttons: " + _buttons_now(), await f.shot("no_edit"))
		return false
	await f.tap_button(edit)
	await f.seconds(1.2)
	return _tools().tool_name().begins_with("track")


func _edit_cycle(r: Ride, style: String) -> void:
	_step("edit with %s" % style)
	f.reset_count()
	var p: Park = _park()
	var t_start: int = Time.get_ticks_msec()
	var cash0: int = p.finance.cash
	var n0: int = r.track.segments.size()
	if not await _open_editor(r):
		return
	print("R6| [%s] builder open, ride state %d, %d pieces, strip '%s', touches %d" % [style, r.state, r.track.segments.size(), _strip_text(), f.counted])
	await _dump("e_%s_builder" % style.to_lower())
	# Pieces off the end.
	var off: int = 0
	for i: int in 6:
		var before: int = r.track.segments.size()
		var dl: UiButton = _panel().controls[&"demolish_last"]
		if dl.disabled:
			print("R6| Demolish last is off: %s" % dl.reason)
			break
		await f.tap_button(dl)
		await f.seconds(0.5)
		if r.track.segments.size() == before:
			print("R6| a tap on Demolish last did nothing (pieces %d). Strip '%s'. Buttons: %s" % [before, _strip_text(), _buttons_now()])
			await _dump("e_%s_demolish_stuck" % style.to_lower())
			var again: String = ""
			for t: String in ["Continue", "Yes", "OK", "Demolish"]:
				var cb: UiButton = f.button(t)
				if cb != null and f.covered_by(cb) == null:
					again = t
					await f.tap_button(cb)
					await f.seconds(0.5)
					break
			print("R6| tried '%s'; pieces now %d" % [again, r.track.segments.size()])
			if r.track.segments.size() == before:
				await f.tap_button(dl)
				await f.seconds(0.5)
		if r.track.segments.size() < before:
			off += 1
	print("R6| [%s] %d pieces taken off (%d to %d), cash %d -> %d, strip '%s', context '%s'" % [style, off, n0, r.track.segments.size(), cash0, p.finance.cash, _strip_text(), _context_words()])
	await _dump("e_%s_off" % style.to_lower())
	# Finish it for me.
	var ctx: String = _context_words()
	if not ctx.begins_with("Finish") and not ctx.begins_with("Close"):
		print("R6| [%s] context button says '%s' after pieces off. Strip '%s'" % [style, ctx, _strip_text()])
		f.finding("Medium", "ui-dev", "No Finish it for me after taking pieces off (%s)" % style, "Context '%s', strip '%s'." % [ctx, _strip_text()], f.last_shot)
	var t_ask: int = Time.get_ticks_msec()
	await _ctl("context")
	var secs: float = await _finish_wait(90.0)
	print("R6| [%s] first search %.1f s. %s" % [style, secs, _finish_state("simple")])
	if style != "Simple":
		await _chip(style)
		secs = await _finish_wait(90.0)
		print("R6| [%s] %s search %.1f s. %s" % [style, style, secs, _finish_state(style)])
		var st: Dictionary = _fstate()
		if bool(st.get("plain", false)):
			print("R6| [%s] fell back to Simple (%s)" % [style, str(st.get("plain_why"))])
		var an: UiButton = _panel().finish_another
		if an.is_visible_in_tree():
			await f.tap_button(an)
			secs = await _finish_wait(90.0)
			print("R6| [%s] Another one %.1f s. %s" % [style, secs, _finish_state("another")])
	await _dump("e_%s_route" % style.to_lower())
	var build: UiButton = _panel().controls[&"build"]
	print("R6| [%s] Build says '%s' (off %s %s), time since the ask %.1f s" % [style, build.label, str(build.disabled), build.reason, float(Time.get_ticks_msec() - t_ask) / 1000.0])
	if build.disabled:
		return
	await _ctl("build")
	await f.seconds(1.5)
	print("R6| [%s] after Build: %d pieces, cash %d, context '%s', strip '%s'" % [style, r.track.segments.size(), p.finance.cash, _context_words(), _strip_text()])
	await _dump("e_%s_built" % style.to_lower())
	# Test.
	if _context_words() != "Test":
		print("R6| [%s] the circuit is not closed: context '%s'" % [style, _context_words()])
		return
	await _ctl("context")
	await f.seconds(2.0)
	var t_test: int = Time.get_ticks_msec()
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(2.0)
	print("R6| [%s] test took %.0f s: state %d, fail '%s'. Words: %s" % [style, float(Time.get_ticks_msec() - t_test) / 1000.0, r.track.test_state, r.test_fail, " | ".join(f.all_label_texts()).substr(0, 500)])
	print("R6| [%s] buttons on the result: %s" % [style, _buttons_now()])
	await _dump("e_%s_result" % style.to_lower())
	if style == "Wild" and r.track.test_state == TrackRide.TestState.PASSED:
		# Nothing failed by itself. Break it by script (said in the log) so the repair is seen.
		await _keep_building()
		var lifts: int = 0
		for sg: TrackSegment in r.track.segments:
			if sg.flags & TrackSegment.FLAG_LIFT != 0:
				lifts += 1
				sg.flags &= ~TrackSegment.FLAG_LIFT
		print("R6| SETUP by script: %d lift pieces taken off so that the test fails" % lifts)
		await _ctl("context")
		await f.seconds(2.0)
		await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
		await f.seconds(2.0)
		print("R6| [broken] test state %d, fail '%s'. Buttons: %s" % [r.track.test_state, r.test_fail, _buttons_now()])
		await _dump("e_broken_result")
	if r.track.test_state == TrackRide.TestState.FAILED:
		await _repair(r, style)
	await _open_again(r, style)
	print("R6| [%s] DONE in %.0f s, %d touches, ride state %d, cash %d (was %d), pieces %d (was %d)" % [style, float(Time.get_ticks_msec() - t_start) / 1000.0, f.counted, r.state, p.finance.cash, cash0, r.track.segments.size(), n0])


func _repair(r: Ride, style: String) -> void:
	var p: Park = _park()
	var cash0: int = p.finance.cash
	var pick: String = ""
	for t: String in ["Have the engineer", "Make this climb", "Fix it myself"]:
		if f.button(t, true) != null:
			pick = t
			break
	print("R6| repair: buttons %s; choosing '%s'" % [_buttons_now(), pick])
	if pick.is_empty():
		f.finding("High", "ui-dev", "A failed test with no way to fix it", "Buttons: " + _buttons_now(), f.last_shot)
		return
	var b: UiButton = f.button(pick, true)
	print("R6| repair button '%s' (off %s %s)" % [b.label, str(b.disabled), b.reason])
	await f.tap_button(b)
	await f.seconds(1.5)
	await _dump("e_%s_repair_tapped" % style.to_lower())
	if pick == "Fix it myself":
		await _ctl("context")
		await f.seconds(1.0)
		print("R6| after Fix it myself: context '%s', strip '%s'" % [_context_words(), _strip_text()])
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(2.0)
	print("R6| after the repair: test state %d, paid %d, words: %s" % [r.track.test_state, cash0 - p.finance.cash, " | ".join(f.all_label_texts()).substr(0, 400)])
	print("R6| buttons: %s" % _buttons_now())
	await _dump("e_%s_repaired" % style.to_lower())


## After a passed test: the way a player gets the ride open again.
func _open_again(r: Ride, style: String) -> void:
	for i: int in 8:
		if r.state == Ride.State.OPEN:
			break
		var tapped: String = ""
		for t: String in ["Open it", "Just open", "Open and ride", "Connect and open", "Connect for me", "Place entrance and exit, connect, open", "Open"]:
			var b: UiButton = f.button(t)
			if b != null and not b.disabled and f.covered_by(b) == null:
				tapped = t
				await f.tap_button(b)
				await f.seconds(1.2)
				break
		print("R6| [%s] open again, try %d: tapped '%s', ride state %d, buttons %s" % [style, i, tapped, r.state, _buttons_now()])
		if tapped.is_empty():
			break
	await _dump("e_%s_open_again" % style.to_lower())
	if r.state != Ride.State.OPEN:
		f.finding("High", "ui-dev", "After the %s edit the ride would not open again" % style, "State %d, link '%s', test %d. Buttons: %s" % [r.state, RideLink.problem(_park(), r), r.track.test_state, _buttons_now()], f.last_shot)
	await _close_panels_loose()
	await _close_tool()
	await _clear()


# 2. Run the park ---------------------------------------------------------------------

func _t6_run() -> void:
	await _ready_one(0, false)
	var first: Ride = _coaster()
	var p: Park = _park()
	print("R6| first coaster at %s" % str(first.track.station_tile))
	for k: int in 2:
		await _near_ready(first, 1 + k)
	await _t_stall()
	await _t_staff()
	await _close_panels_loose()
	await _prices6(first)
	await _loan6()
	await _close_panels_loose()
	await _t_marketing()
	await _close_panels_loose()
	await _manage_tab("Goal")
	await _dump("goal_page")
	print("R6| goal page: %s" % " | ".join(f.all_label_texts()).substr(0, 500))
	await _close_panels_loose()
	await _tap("4x")
	for m: int in 6:
		await f.seconds(60.0)
		print("R6| month %d, cash %d, guests %d, rides %s" % [p.clock.month(), p.finance.cash, p.guests.in_park, _sig()])
		if m == 2:
			await _dump("run_mid")
	await _dump("run_end")


## A ready made coaster placed near another: the ghost finds a spot, then is dragged beside the first.
func _near_ready(first: Ride, index: int) -> void:
	_step("another ready made coaster near the first")
	f.reset_count()
	await _close_tool()
	await _clear()
	var p: Park = _park()
	var rides0: int = p.rides.ids.size()
	await _tap("Build")
	await _tap("Coasters")
	var cards: Array = _ready_cards()
	if cards.size() <= index:
		print("R6| only %d ready cards on screen" % cards.size())
		return
	var pick: Array = cards[index]
	await f.tap_button(pick[1] as UiButton)
	var cb: UiButton = _bar().confirm_button
	await f.until(func() -> bool: return cb != null and cb.is_visible_in_tree() and not cb.disabled, 40.0)
	print("R6| '%s' ghost found its own spot: strip '%s', confirm '%s'" % [str(pick[0]), _strip_text(), cb.label])
	await _dump("near_auto")
	var offs: Array[Vector2i] = [Vector2i(14, 10), Vector2i(-16, 10), Vector2i(14, -12), Vector2i(-16, -12), Vector2i(26, 4), Vector2i(0, 20), Vector2i(-30, 0), Vector2i(0, -24)]
	var placed: bool = false
	for k: int in offs.size():
		var near: Vector2i = first.track.station_tile + offs[(k + 4 * (index - 1)) % offs.size()]
		near = Vector2i(clampi(near.x, 4, 90), clampi(near.y, 4, 90))
		await _bring(near)
		await f.tap(_tile_screen(near))
		await f.seconds(1.5)
		print("R6| hand pick %d at %s: confirm '%s' off %s %s | strip '%s'" % [k, str(near), cb.label, str(cb.disabled), cb.reason, _strip_text()])
		if k == 0:
			await _dump("near_hand")
		if not cb.disabled:
			await f.tap_button(cb)
			await f.seconds(2.0)
			placed = true
			break
	if not placed:
		print("R6| no hand picked spot was accepted in %d tries; cancelling" % offs.size())
		await _close_tool()
		return
	var r: Ride = _last_ride()
	print("R6| placed '%s' state %d, link '%s'" % [r.name, r.state, RideLink.problem(p, r)])
	for k: int in 14:
		await f.seconds(6.0)
		for t: String in ["Connect and open", "Connect for me", "Open it", "Open and ride", "Just open"]:
			var wb: UiButton = f.button(t)
			if wb != null and not wb.disabled and f.covered_by(wb) == null:
				print("R6| a card offers '%s': tapping it" % t)
				await f.tap_button(wb)
				await f.seconds(1.0)
				break
		if r.state == Ride.State.OPEN:
			break
	print("R6| '%s' after %d tries: state %d, link '%s', rides %d -> %d, touches %d" % [r.name, 14, r.state, RideLink.problem(p, r), rides0, p.rides.ids.size(), f.counted])
	await _dump("near_end")
	await _close_panels_loose()


# 3. Undo, save, leave, load ------------------------------------------------------------

func _t6_save() -> void:
	await _ready_one(0, false)
	var r: Ride = _coaster()
	var p: Park = _park()
	await _open_editor(r)
	var n0: int = r.track.segments.size()
	var sig0: String = _sig()
	for i: int in 3:
		await _demolish_once(r)
	print("R6| after 3 Demolish last: %d pieces (was %d)" % [r.track.segments.size(), n0])
	await _ctl("context")
	await _finish_wait(90.0)
	await _ctl("build")
	await f.seconds(1.5)
	var sig1: String = _sig()
	print("R6| edited: %d pieces, %s" % [r.track.segments.size(), sig1])
	await _dump("s_edited")
	# Undo, a tap at a time.
	for i: int in 8:
		var ub: UiButton = _panel().controls[&"undo"]
		var pieces: int = r.track.segments.size()
		var cash: int = p.finance.cash
		await f.tap_button(ub)
		await f.seconds(0.8)
		print("R6| Undo %d: pieces %d -> %d, cash %d -> %d, state %d, strip '%s', Undo off %s (%s)" % [i + 1, pieces, r.track.segments.size(), cash, p.finance.cash, r.state, _strip_text(), str(ub.disabled), ub.reason])
		if i == 0:
			await _dump("s_undo1")
		if r.track.segments.size() == n0 - 3 or ub.disabled:
			pass
	await _dump("s_undone")
	await _close_tool()
	await _clear()
	print("R6| builder closed, tapping the park Undo. Undo button: %s" % str(f.button("Undo") != null))
	for i: int in 6:
		var hu: UiButton = f.button("Undo")
		if hu == null:
			break
		var pieces2: int = r.track.segments.size()
		var cash2: int = p.finance.cash
		var why2: String = await f.tap_button(hu)
		await f.seconds(0.8)
		print("R6| park Undo %d: '%s' pieces %d -> %d, cash %d -> %d, ride state %d, off %s (%s), toast '%s'" % [i + 1, why2, pieces2, r.track.segments.size(), cash2, p.finance.cash, r.state, str(hu.disabled), hu.reason, _toast_words()])
		if i == 0:
			await _dump("s_park_undo1")
	print("R6| after the undos: %d pieces. Signature %s" % [r.track.segments.size(), _sig()])
	print("R6| a Redo button exists: %s" % str(f.button("Redo") != null))
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var before: String = _sig()
	print("R6| before save: %s" % before)
	await _tap("Menu")
	await _tap("Save")
	await f.seconds(1.0)
	await _dump("s_saved")
	print("R6| after Save: %s" % " | ".join(f.all_label_texts()).substr(0, 300))
	await _tap("Save and leave")
	await f.seconds(2.0)
	await f.tap_text("Play")
	await f.seconds(1.0)
	await f.until(func() -> bool: return f.button("Continue", true) != null, 15.0)
	await _dump("s_continue_screen")
	var why: String = await f.tap_text("Continue", true)
	await f.until(func() -> bool: return _park_screen() != null, 40.0)
	await f.seconds(3.0)
	await _dump("s_continued")
	if _park_screen() == null:
		f.finding("Critical", "ui-dev", "Continue did not bring the park back", why, f.last_shot)
		return
	p = _park()
	var after: String = _sig()
	print("R6| after Continue: %s" % after)
	print("R6| same as before: %s" % str(after.split(" | ").slice(2) == before.split(" | ").slice(2)))
	# The same again through Save and Load.
	await _tap("Menu")
	await _tap("Load")
	await f.seconds(1.0)
	await _dump("s_load_list")
	print("R6| Load list: %s | buttons %s" % [" | ".join(f.all_label_texts()).substr(0, 300), _buttons_now()])
	var loads: Array[UiButton] = f.buttons_like("Open")
	print("R6| %d Open buttons" % loads.size())
	if not loads.is_empty():
		await f.tap_button(loads[loads.size() - 1])
		await f.seconds(1.0)
		await _dump("s_load_tapped")
		print("R6| after tapping Load: %s | buttons %s" % [" | ".join(f.all_label_texts()).substr(0, 300), _buttons_now()])
		for t: String in ["Load", "Yes", "OK", "Continue"]:
			var cb: UiButton = f.button(t)
			if cb != null and f.covered_by(cb) == null and t != "Load":
				await f.tap_button(cb)
				await f.seconds(3.0)
				break
	await f.until(func() -> bool: return _park_screen() != null, 40.0)
	await f.seconds(3.0)
	await _dump("s_loaded")
	if _park_screen() != null:
		print("R6| after Load: %s" % _sig())


## The loan: Finance page, then whatever the player finds there.
func _loan6() -> void:
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var p: Park = _park()
	await f.tap_button((_park_screen().get("hud") as UiHud).cash_button)
	await f.seconds(1.0)
	await _dump("loan_finance")
	print("R6| finance page: %s | buttons %s" % [" | ".join(f.all_label_texts()).substr(0, 700), _buttons_now()])
	var cash0: int = p.finance.cash
	var loan0: int = p.finance.loan
	for t: String in ["Borrow", "Take a loan", "Loan", "Add"]:
		var b: UiButton = f.button(t, true)
		if b != null:
			print("R6| loan button '%s' off %s %s" % [b.label, str(b.disabled), b.reason])
			await f.tap_button(b)
			await f.seconds(1.0)
			await _dump("loan_tapped")
			print("R6| after '%s': cash %d -> %d, loan %d -> %d | %s | buttons %s" % [t, cash0, p.finance.cash, loan0, p.finance.loan, " | ".join(f.all_label_texts()).substr(0, 400), _buttons_now()])
			break
	var rep: UiButton = f.button("Pay back", true)
	if rep == null:
		rep = f.button("Repay", true)
	if rep != null:
		print("R6| repay button '%s' off %s %s" % [rep.label, str(rep.disabled), rep.reason])
		await f.tap_button(rep)
		await f.seconds(1.0)
		print("R6| after repay: cash %d, loan %d" % [p.finance.cash, p.finance.loan])
	await _close_panels_loose()


## The price of the coaster ride: the ride page, then Suggest, then plus a few times.
func _prices6(r: Ride) -> void:
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(1.0)
	await _dump("price_ride_page")
	print("R6| ride page of '%s': %s | buttons %s" % [r.name, " | ".join(f.all_label_texts()).substr(0, 500), _buttons_now()])
	print("R6| price before %d" % r.price)
	var why: String = await _tap("Suggest", true)
	await f.seconds(0.5)
	print("R6| Suggest: '%s', price now %d" % [why, r.price])
	var plus: UiButton = f.button("[Plus]")
	if plus != null:
		await f.tap_button(plus)
		await f.seconds(0.4)
	print("R6| after Plus: price %d" % r.price)
	await _dump("price_changed")
	await _close_panels_loose()


## One tap on Demolish last, then the yes on the card if it comes. Logs what it saw.
func _demolish_once(r: Ride) -> void:
	var dl: UiButton = _panel().controls[&"demolish_last"]
	var before: int = r.track.segments.size()
	var why: String = await f.tap_button(dl)
	await f.seconds(0.9)
	print("R6| tap on Demolish last: '%s', off %s %s, words %s" % [why, str(dl.disabled), dl.reason, " | ".join(f.all_label_texts()).substr(0, 160)])
	var yes: UiButton = null
	for n: Node in f.all_nodes():
		var card: UiConfirm = n as UiConfirm
		if card != null and card.accept_button != null:
			yes = card.accept_button
			print("R6| card button: visible %s, rect %s, modal visible %s" % [str(yes.is_visible_in_tree()), str(yes.get_global_rect()), str(card.is_visible_in_tree())])
	var confirms: int = 0
	for n2: Node in f.all_nodes():
		if n2 is UiConfirm:
			confirms += 1
	print("R6| %d UiConfirm nodes, buttons now: %s" % [confirms, _buttons_now()])
	if yes != null:
		var yw: String = await f.tap_button(yes)
		await f.seconds(0.2)
		await f.shot("demolish_yes_fast")
		await f.seconds(0.3)
		print("R6| tapped the yes: '%s' pieces %d, toast '%s', strip '%s', confirmed %s" % [yw, r.track.segments.size(), _toast_words(), _strip_text(), str(_tools().get("_tool").get("demolish_confirmed"))])
		for front: bool in [false, true]:
			var chk: CommandResult = _park().check(TrackArea.track_remove_last(r.id, front))
			print("R6| probe remove_last front %s: ok %s error '%s' (%s)" % [str(front), str(chk.ok), chk.error, ToolText.reason(_park(), chk)])
		print("R6| tool at_front %s, placing_station %s, ride state %d, opened_tick %d" % [str(_tools().get("_tool").get("at_front")), str(_tools().get("_tool").get("placing_station")), r.state, r.opened_tick])
		await _dump("demolish_after_yes")
		if r.track.segments.size() == before:
			var t0: int = Time.get_ticks_msec()
			var ready: bool = false
			for k: int in 60:
				var c2: CommandResult = _park().check(TrackArea.track_remove_last(r.id, true))
				if c2.ok:
					ready = true
					break
				await f.seconds(2.0)
			print("R6| REFUSED then ok %s after %.0f s (riders on the train: ride state %d, phase %d)" % [str(ready), float(Time.get_ticks_msec() - t0) / 1000.0, r.state, r.phase])
	print("R6| Demolish last: pieces %d -> %d (card %s)" % [before, r.track.segments.size(), str(yes != null)])


## Edit track while the train carries riders: Demolish last, a yes, and then what the player sees.
func _t6_busy() -> void:
	await _ready_one(0, false)
	var r: Ride = _coaster()
	var t0: int = Time.get_ticks_msec()
	var got: bool = await f.until(func() -> bool: return r.state == Ride.State.OPEN and r.phase == Ride.Phase.RUNNING, 150.0)
	print("R6| waited %.0f s for riders on the train: %s (state %d, phase %d, riders total %d)" % [float(Time.get_ticks_msec() - t0) / 1000.0, str(got), r.state, r.phase, r.riders_total])
	if not await _open_editor(r):
		return
	print("R6| builder open: ride state %d, phase %d" % [r.state, r.phase])
	await _dump("busy_builder")
	await _demolish_once(r)
	await _dump("busy_after")
	await _demolish_once(r)
