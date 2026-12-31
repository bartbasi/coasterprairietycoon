# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/second_hour.gd"
## The fifth QA round: a new player who does not read much, by finger only
## (tools/bot/finger.gd). Runs on a copy of one commit, windowed, one at a time:
##
##   bash tools/capture/fifth_round.sh window 900 --park=s00 --part=tutorial
##
## --park=s00 | clover | s08 | s13 picks the park from the front door by touch.
## --part= (comma list): tutorial (First Gates with wrong turns), ready (ready
## made coasters, two taps, and Place and edit), half (half built coasters and
## Finish it for me), fail (a failed test, by hand and by the park engineer),
## quick (a tap, a drag, Turn and Cancel in a row at each screen).
## --density=2.316 and --size=1088x906 are the inner screen. The cover screen is
## --size=1088x425 --density=3.136.
##
## Lines: R5| notes, FINDING| findings, plus the STEP| and FH| lines of the bots
## it builds on.

const NAMES: Dictionary[String, String] = {
	"clover": "Clover Meadow",
	"s02": "Brookside Commons",
	"s03": "Pinecone Hollow",
	"s08": "Twin Ponds Estate",
	"s13": "Marigold Isles",
}

var _disrupt_on: bool = false
var _disrupt_n: int = 0
var _last_id: String = ""
var _left_once: bool = false
var _skipped_once: bool = false
var _kept_once: bool = false


func _init() -> void:
	_out = "res://docs/soak/fifth/"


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
		f.finding("Critical", "ui-dev", "The park did not open", "No park screen after the Start tap (%s)." % _park_kind)
		_finish(2)
		return
	if _part != "tutorial":
		await _tap("4x")
	for part: String in ["tutorial", "ready", "half", "fail", "quick"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"tutorial":
					await _task("the tutorial with wrong turns", _t_tutorial)
				"ready":
					await _task("ready made coasters", _t_ready)
				"half":
					await _task("half built coasters", _t_half)
				"fail":
					await _task("a coaster that fails", _t_fail)
				"quick":
					await _task("quick taps", _t_quick)
	_finish(0)


# Getting into a park ----------------------------------------------------------

func _enter_park() -> void:
	_step("enter the park (%s)" % _park_kind)
	await _dump("door_front")
	await f.tap_text("Play")
	await f.seconds(1.0)
	await _dump("door_mode")
	print("R5| mode screen: ", " | ".join(f.all_label_texts()))
	if _park_kind == "s00":
		var why: String = await f.tap_text("New here? Start with First Gates")
		if why != "":
			await f.tap_words("First Gates", true)
		await f.seconds(2.0)
		return
	if _park_kind == "sandbox":
		await f.tap_words("Sandbox")
		await f.seconds(1.0)
		await _tap("Ready-made", true)
		await f.seconds(1.5)
		if _park_screen() == null:
			await _tap("Start")
		if _park_screen() == null:
			await _tap("Play")
		await f.until(func() -> bool: return _park_screen() != null, 40.0)
		await f.seconds(3.0)
		await _dump("park_start")
		return
	await f.tap_words("Campaign")
	await f.seconds(1.0)
	var name_text: String = NAMES.get(_park_kind, "Clover Meadow")
	var found: bool = false
	for i: int in 14:
		var why2: String = await f.tap_words(name_text, true)
		if why2 == "":
			found = true
			break
		await f.wheel(Vector2(960.0, 1000.0), true)
		await f.seconds(0.3)
	if not found:
		f.finding("High", "ui-dev", "%s is not on the campaign list" % name_text, "No park card with that name after scrolling.", f.last_shot)
		return
	await f.seconds(1.2)
	await _dump("park_sheet")
	print("R5| park sheet: ", " | ".join(f.all_label_texts()).substr(0, 900))
	await _tap("Start")
	await f.until(func() -> bool: return _park_screen() != null, 40.0)
	await f.seconds(3.0)
	await _dump("park_start")


# The tutorial with wrong turns ---------------------------------------------------

func _t_tutorial() -> void:
	_disrupt_on = true
	await _first_gates()
	_disrupt_on = false


func _do_step(id: String) -> bool:
	if _disrupt_on and id != _last_id:
		_last_id = id
		await _wrong_turn(id)
	if _disrupt_on and id == "connect" and f.button("Connect and open") == null and f.button("Connect for me") == null:
		await _recover_connect()
	if _disrupt_on and id == "test" and _park_screen() != null and not _tools().tool_name().begins_with("track") and f.button("Test") == null:
		await _recover_test()
	return await super(id)


## The track builder was closed by a wrong turn. The card says Test is the wide
## button above the arrows. Is there a way back that a player can find?
func _recover_test() -> void:
	print("R5| the builder is closed on the Test step. Card: %s" % _card_text())
	f.finding("High", "ui-dev", "The Test step points at a button of the track builder after the builder was closed", "A tap on the guests chip in the middle of the builder closed it. The card still says 'Test is the wide button above the arrows' and nothing says how to get the builder back.", f.last_shot)
	var r: Ride = _coaster()
	if r == null:
		return
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(0.9)
	await _dump("recover_test_tap_station")
	print("R5| after a tap on the station: ", " | ".join(f.all_label_texts()).substr(0, 500))
	var t: UiButton = f.button("Test")
	if t != null:
		print("R5| the ride page has a Test button (off %s %s)" % [str(t.disabled), t.reason])
		await f.tap_button(t)
		await f.seconds(1.0)


func _card_state() -> String:
	return "card: %s | tool: %s | riding %s" % [_card_text().substr(0, 160), _tools().tool_name(), str(_view().is_riding())]


## One thing a hurried new player might do on the way, then a look at what is left.
func _wrong_turn(id: String) -> void:
	var kind: int = _disrupt_n % 8
	_disrupt_n += 1
	var mid: Vector2 = f.visible_size() * 0.5
	var size: Vector2 = f.visible_size()
	print("R5| wrong turn %d (%d) before step %s" % [_disrupt_n, kind, id])
	if kind == 0 and _disrupt_n >= 8 and not _skipped_once:
		kind = 7
	match kind:
		0:
			await f.tap(mid)
			await f.seconds(0.3)
			await f.tap(Vector2(size.x * 0.15, size.y * 0.3))
			await f.seconds(0.3)
			await f.tap(Vector2(size.x * 0.85, size.y * 0.5))
		1:
			await _tap("Menu")
			await _dump("wt_menu")
			await _tap("Resume")
		2:
			await _tap("Build")
			await _dump("wt_build")
			await _close_tool()
		3:
			await f.pinch(mid, 300.0, 140.0)
			await f.seconds(0.4)
			await f.drag([mid, mid + Vector2(-300.0, 120.0)])
			await f.pinch(mid, 140.0, 300.0)
			await f.pinch(mid, 200.0, 200.0, 0.8)
		4:
			await _quick_mix()
		5:
			var hud: UiHud = _park_screen().get("hud") as UiHud
			if hud != null and hud.guests_button != null:
				await f.tap_button(hud.guests_button)
				await f.seconds(0.6)
				await _dump("wt_guests_chip")
			await _clear()
			await _close_panels_loose()
		6:
			if _left_once or id.is_empty() or _disrupt_n < 6:
				await f.tap(Vector2(size.x * 0.5, size.y * 0.15))
			else:
				_left_once = true
				await _leave_and_return()
		7:
			var skip: UiButton = f.button("Skip")
			if skip != null and not _skipped_once:
				await f.tap_button(skip)
				await f.seconds(0.6)
				await _dump("wt_skip_ask")
				if not _kept_once:
					_kept_once = true
					await _tap("Keep going")
				else:
					_skipped_once = true
					await _tap("Skip this step")
				await _dump("wt_skip_done")
	await f.seconds(0.4)
	if f.button("Back") != null and _park_screen() != null:
		print("R5| a full page is open after the wrong turn (words: %s): tapping Back" % " | ".join(f.all_label_texts()).substr(0, 120))
		await _tap("Back")
	await _dump("after_wt")
	print("R5| after wrong turn %d: %s" % [_disrupt_n, _card_state()])
	if _park_screen() == null:
		f.finding("High", "ui-dev", "No park screen after wrong turn %d" % _disrupt_n, "Step %s." % id, f.last_shot)


## The Connect card went away (a tap outside closed it). What can a player do?
func _recover_connect() -> void:
	print("R5| the Connect card is gone. Card says: %s" % _card_text())
	f.finding("High", "ui-dev", "A tap outside the Connect card closes it for good in the tutorial", "The tutorial card still says 'Tap Connect for me', but no such button is on the screen.", f.last_shot)
	var r: Ride = _last_ride()
	if r == null:
		return
	await f.tap(_tile_screen(_tile_center_of(r)))
	await f.seconds(0.8)
	await _dump("recover_tap_ride")
	print("R5| after a tap on the ride: ", " | ".join(f.all_label_texts()).substr(0, 600))
	var hint: UiButton = f.button("Connect", true)
	if hint != null:
		print("R5| a button '%s' is there now" % hint.label)
		await f.tap_button(hint)
		await f.seconds(1.0)
		await _dump("recover_connect_tapped")
		print("R5| after it: ", " | ".join(f.all_label_texts()).substr(0, 600))
	else:
		print("R5| no Connect button anywhere: skipping the step by the Skip button")
		var skip: UiButton = f.button("Skip")
		if skip != null:
			await f.tap_button(skip)
			await f.seconds(0.6)
			await _tap("Skip this step")
			await _dump("recover_skipped")
		print("R5| now: %s" % _card_state())


## A tap, a drag, Turn and Cancel in a row with no waiting.
func _quick_mix() -> void:
	var size: Vector2 = f.visible_size()
	var mid: Vector2 = size * 0.5
	for round_i: int in 3:
		await f.tap(mid + Vector2(40.0 * round_i, 0.0))
		var rot: UiButton = _bar().rotate_button
		if rot != null and rot.is_visible_in_tree():
			await f.tap_button(rot)
		await f.drag([mid, mid + Vector2(90.0, 40.0)], 3, 0)
		var can: UiButton = _bar().cancel_button
		if can != null and can.is_visible_in_tree():
			await f.tap_button(can)
	await f.seconds(0.3)


func _leave_and_return() -> void:
	print("R5| leaving to the front door and coming back")
	await _leave_to_front()
	await _dump("lr_front")
	print("R5| front door: ", " | ".join(f.all_label_texts()))
	await f.tap_text("Play")
	await f.seconds(1.0)
	await _dump("lr_play")
	print("R5| play screen: ", " | ".join(f.all_label_texts()).substr(0, 700))
	var t_card: int = Time.get_ticks_msec()
	var shown: bool = await f.until(func() -> bool: return f.button("Continue", true) != null, 15.0)
	print("R5| Continue card shown %s after %d ms on the Play screen" % [str(shown), Time.get_ticks_msec() - t_card])
	var why: String = await f.tap_text("Continue", true)
	if why != "":
		f.finding("High", "ui-dev", "No Continue card after Save and leave in the tutorial", why + " Words: " + " | ".join(f.all_label_texts()).substr(0, 500), f.last_shot)
		return
	await f.until(func() -> bool: return _park_screen() != null, 40.0)
	await f.seconds(3.0)
	await _dump("lr_back")
	print("R5| back in the park: %s" % _card_state())


## The ready made cards that are on the screen now: [name, Place button].
func _ready_cards() -> Array:
	var out: Array = []
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b == null or b.name != &"ReadyPlace" or not b.is_visible_in_tree():
			continue
		var up: Node = b.get_parent()
		var title: String = "?"
		for i: int in 5:
			if up == null:
				break
			var l: Node = up.find_child("ReadyName", true, false)
			if l != null:
				title = (l as Label).text
				break
			up = up.get_parent()
		out.append([title, b])
	return out


func _t_ready() -> void:
	await _close_tool()
	await _clear()
	await _ready_one(0, false)
	await _ready_one(2, true)


## Build, Coasters, Place on the card at this index of the strip, wait for the
## ghost to find its spot, tap Place (or Place and edit). Then watch the ride
## for two game minutes and say where it got to.
func _ready_one(index: int, edit: bool) -> void:
	_step("a ready made coaster, %s" % ("Place and edit" if edit else "two taps"))
	f.reset_count()
	await _close_tool()
	await _clear()
	var p: Park = _park()
	var rides0: int = p.rides.ids.size()
	var cash0: int = p.finance.cash
	await _tap("Build")
	await _tap("Coasters")
	await f.seconds(0.6)
	await _dump("ready_strip")
	var cards: Array = _ready_cards()
	print("R5| ready cards on screen: %s" % str(cards.map(func(c: Array) -> String: return str(c[0]))))
	if cards.is_empty():
		f.finding("High", "ui-dev", "No Ready to ride card on the Coasters chip", "Words: " + " | ".join(f.all_label_texts()).substr(0, 400), f.last_shot)
		return
	var pick: Array = cards[mini(index, cards.size() - 1)]
	var t0: int = Time.get_ticks_msec()
	await f.tap_button(pick[1] as UiButton)
	print("R5| tapped Place on '%s' (tap 1)" % str(pick[0]))
	await f.seconds(1.0)
	await _dump("ready_ghost_start")
	var cb: UiButton = _bar().confirm_button
	var ready: bool = await f.until(func() -> bool: return cb != null and cb.is_visible_in_tree() and not cb.disabled, 40.0)
	print("R5| ghost: confirm '%s' on %s after %d ms, strip '%s', tool %s" % [cb.label if cb != null else "none", str(ready), Time.get_ticks_msec() - t0, _strip_text(), _tools().tool_name()])
	await _dump("ready_ghost_found")
	if not ready:
		f.finding("High", "ui-dev", "The ready made coaster '%s' found no spot to stand" % str(pick[0]), "Strip: %s" % _strip_text(), f.last_shot)
		await _close_tool()
		return
	var cost_words: String = cb.label
	if edit:
		var ex: UiButton = _bar().extra_button
		print("R5| extra button: %s" % (("'%s' off %s %s" % [ex.label, str(ex.disabled), ex.reason]) if ex != null and ex.is_visible_in_tree() else "not shown"))
		if ex == null or not ex.is_visible_in_tree() or ex.disabled:
			f.finding("High", "ui-dev", "No Place and edit button on the ghost", "Words: " + " | ".join(f.all_label_texts()).substr(0, 300), f.last_shot)
			await _close_tool()
			return
		await f.tap_button(ex)
	else:
		await f.tap_button(cb)
	print("R5| tapped the second button (tap 2): %d touches so far" % f.counted)
	await f.seconds(1.5)
	await _dump("ready_placed")
	var r: Ride = _last_ride()
	if p.rides.ids.size() <= rides0 or r == null:
		f.finding("High", "ui-dev", "The second tap on '%s' placed nothing" % str(pick[0]), "Strip: %s, cost line %s" % [_strip_text(), cost_words], f.last_shot)
		return
	print("R5| placed '%s': cost %d, state %d, pieces %d, tool %s, words: %s" % [r.name, cash0 - p.finance.cash, r.state, r.track.segments.size() if r.track != null else -1, _tools().tool_name(), " | ".join(f.all_label_texts()).substr(0, 300)])
	if edit:
		await _dump("ready_edit_open")
		var in_builder: bool = _tools().tool_name().begins_with("track")
		print("R5| Place and edit opened the builder: %s" % str(in_builder))
		if not in_builder:
			f.finding("High", "ui-dev", "Place and edit did not open the track builder", "Tool: '%s'." % _tools().tool_name(), f.last_shot)
		await _ctl("context")
		await f.seconds(2.0)
		await _dump("ready_edit_context")
		print("R5| after the context button in the builder: %s | %s" % [_context_words(), _strip_text()])
	for k: int in 16:
		await f.seconds(8.0)
		var link: String = RideLink.problem(p, r)
		print("R5| %d s: state %d, test %d, riders %d, link '%s', context '%s'" % [(k + 1) * 8, r.state, r.track.test_state if r.track != null else -1, r.riders_total, link, _context_words()])
		if k == 1:
			await _dump("ready_wait_16s")
		for t: String in ["Connect and open", "Connect for me", "Open it", "Open and ride", "Just open"]:
			var wb: UiButton = f.button(t)
			if wb != null and not wb.disabled and f.covered_by(wb) == null:
				print("R5| a card offers '%s': tapping it" % t)
				await f.tap_button(wb)
				await f.seconds(1.0)
				await _dump("ready_card_" + t.replace(" ", "_").to_lower())
				break
		if r.state == Ride.State.OPEN and r.riders_total > 0:
			break
	await _dump("ready_end")
	print("R5| END '%s': state %d, riders %d, touches %d, link '%s'" % [r.name, r.state, r.riders_total, f.counted, RideLink.problem(p, r)])
	if r.state != Ride.State.OPEN:
		f.finding("High", "ui-dev", "A ready made coaster was not open after two game minutes (%s)" % r.name, "State %d, link '%s', test %d. Words: %s" % [r.state, RideLink.problem(p, r), r.track.test_state if r.track != null else -1, " | ".join(f.all_label_texts()).substr(0, 300)], f.last_shot)
	await _close_panels_loose()
	await _close_tool()
	await _clear()


## What a beginner builds before asking for help: [title, pieces as [control, count]],
## and what they then do with Finish it for me.
const HALF: Array[Dictionary] = [
	{"title": "Junior Coaster", "pieces": [["s1", 3], ["s0", 2]], "plan": "simple"},
	{"title": "Wooden Coaster", "pieces": [["s1", 5], ["s0", 1], ["t1", 3]], "plan": "gentle_another_undo"},
	{"title": "Wild Mouse", "pieces": [["s0", 3], ["t1", 2], ["s1", 2]], "plan": "wild_another"},
	{"title": "Looping Coaster", "pieces": [["s1", 8], ["s0", 2], ["s-1", 2]], "plan": "change_of_mind"},
	{"title": "Mine Train Coaster", "pieces": [["t1", 4], ["s1", 3]], "plan": "back_and_return"},
	{"title": "Hyper Coaster", "pieces": [["s1", 4], ["s0", 3], ["t-1", 2]], "plan": "wild_cancel"},
]


## Build, Coasters, then the wheel down the list to the New track button of the
## card with this title. The ready made cards also say the type, so the button
## is picked by its own label.
func _new_track(title: String) -> UiButton:
	await _tap("Build")
	await _tap("Coasters")
	for i: int in 60:
		for n: Node in f.all_nodes():
			var b: UiButton = n as UiButton
			if b == null or b.label != "New track" or not b.is_visible_in_tree():
				continue
			var up: Node = b.get_parent()
			for k: int in 6:
				if up == null:
					break
				var hit: bool = false
				for m: Node in f.all_nodes(up):
					var l: Label = m as Label
					if l != null and l.text == title:
						hit = true
				if hit:
					return b
				up = up.get_parent()
		await f.wheel(Vector2(960.0, 1250.0), true)
	return null


func _panel() -> UiTrackPanel:
	return _park_screen().get("track_panel") as UiTrackPanel


func _t_half() -> void:
	var p: Park = _park()
	var a: Vector2i = _anchor()
	var inward: Vector2i = _inward()
	var side: Vector2i = Vector2i(-inward.y, inward.x)
	var n: int = 0
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--types="):
			only = arg.get_slice("=", 1)
	for spec: Dictionary in HALF:
		var title: String = str(spec["title"])
		if not only.is_empty() and not only.split(",").has(str(HALF.find(spec))):
			n += 1
			continue
		_step("half built %s (%s)" % [title, str(spec["plan"])])
		f.reset_count()
		await _close_panels_loose()
		await _close_tool()
		await _clear()
		var go: UiButton = await _new_track(title)
		if go == null:
			f.finding("Medium", "ui-dev", "No card for %s on the Coasters chip" % title, "", f.last_shot)
			continue
		await _press(go)
		await f.seconds(0.8)
		var spot: Vector2i = Vector2i(18 + (n % 3) * ((p.world.width - 70) / 2), 18 + (n / 3) * (p.world.height - 70))
		n += 1
		await _bring(spot)
		await _tap_tile(spot)
		await f.seconds(0.6)
		await _ctl("build")
		await f.seconds(0.6)
		var r: Ride = _coaster()
		if r == null or r.track == null:
			f.finding("High", "ui-dev", "The station of %s was not built" % title, "Spot %s, strip '%s'." % [str(spot), _strip_text()], await f.shot("no_station"))
			continue
		var built: int = 0
		for piece: Array in spec["pieces"]:
			await _ctl(str(piece[0]))
			for i: int in int(piece[1]):
				if await _build_one():
					built += 1
		print("R5| %s: station placed, %d pieces by hand, %d on the track, context '%s', strip '%s'" % [title, built, r.track.segments.size(), _context_words(), _strip_text()])
		await _dump("half_%d_built" % n)
		await _half_plan(r, title, str(spec["plan"]), n)
		await _close_panels_loose()


## The words under the finish chips and the button labels, for the log.
func _finish_state(tag: String) -> String:
	var panel: UiTrackPanel = _panel()
	var chips: PackedStringArray = PackedStringArray()
	for c: UiButton in panel.finish_chips:
		if c.is_visible_in_tree():
			chips.append("%s%s" % [c.label, "*" if (c.active or c.tick and c.get("selected") == true) else ""])
	var another: String = "another" if panel.finish_another.is_visible_in_tree() else ""
	var words: String = panel.finish_words.text if panel.finish_words.is_visible_in_tree() else ""
	var build_label: String = (panel.controls[&"build"] as UiButton).label
	var st: Dictionary = _fstate()
	tag += " [style %s v%s searching %s found %s pieces %s plain %s/%s more %s]" % [str(st.get("style")), str(st.get("variant")), str(st.get("searching")), str(st.get("found")), str(st.get("pieces")), str(st.get("plain")), str(st.get("plain_why")), str(st.get("another"))]
	return "%s: context '%s', build '%s', chips [%s] %s, words '%s', strip '%s', toast '%s'" % [tag, _context_words(), build_label, ",".join(chips), another, words, _strip_text(), _toast_words()]


## Waits while Finish it for me is looking: the button says Cancel.
func _finish_wait(limit: float) -> float:
	var t0: int = Time.get_ticks_msec()
	await f.seconds(0.4)
	await f.until(func() -> bool: return not bool(_fstate().get("searching", false)), limit)
	return float(Time.get_ticks_msec() - t0) / 1000.0


## What the track tool says about Finish it for me (TrackTool.finish_state).
func _fstate() -> Dictionary:
	var t: Object = _tools().get("_tool") as Object
	if t == null or not t.has_method("finish_state"):
		return {}
	return t.call("finish_state") as Dictionary


## The lines of the card at the top that talk about the route or the test.
func _toast_words() -> String:
	var bits: PackedStringArray = PackedStringArray()
	for t: String in f.all_label_texts():
		if t.contains("piece") or t.contains("Passes") or t.contains("Fails") or t.contains("No way") or t.contains("found") or t.contains("Wild") or t.contains("Gentle"):
			bits.append(t)
	return " / ".join(bits).substr(0, 300)


func _chip(name_text: String) -> bool:
	for c: UiButton in _panel().finish_chips:
		if c.label == name_text and c.is_visible_in_tree():
			await f.tap_button(c)
			await f.seconds(0.4)
			return true
	print("R5| no chip '%s' on the screen" % name_text)
	return false


func _half_plan(r: Ride, title: String, plan: String, n: int) -> void:
	var p: Park = _park()
	var pieces0: int = r.track.segments.size()
	var cash0: int = p.finance.cash
	var ctx: String = _context_words()
	if not (ctx.begins_with("Finish") or ctx.begins_with("Close")):
		print("R5| %s: the context button says '%s', not Finish it for me" % [title, ctx])
		await _dump("half_%d_noctx" % n)
		f.finding("Medium", "ui-dev", "No Finish it for me on a half built %s" % title, "The button says '%s'; the strip says '%s'." % [ctx, _strip_text()], f.last_shot)
		return
	await _ctl("context")
	var secs: float = await _finish_wait(90.0)
	print("R5| %s: Simple took %.1f s. %s" % [title, secs, _finish_state("after Simple")])
	await _dump("half_%d_simple" % n)
	match plan:
		"simple":
			pass
		"gentle_another_undo":
			if await _chip("Gentle"):
				print("R5| Gentle took %.1f s. %s" % [await _finish_wait(90.0), _finish_state("Gentle")])
				await _dump("half_%d_gentle" % n)
			for k: int in 2:
				var an: UiButton = _panel().finish_another
				if an.is_visible_in_tree():
					await f.tap_button(an)
					print("R5| Another one %d took %.1f s. %s" % [k + 1, await _finish_wait(90.0), _finish_state("another")])
					await _dump("half_%d_another%d" % [n, k + 1])
				else:
					print("R5| no Another one button after Gentle (%d)" % k)
		"wild_another":
			if await _chip("Wild"):
				print("R5| Wild took %.1f s. %s" % [await _finish_wait(90.0), _finish_state("Wild")])
				await _dump("half_%d_wild" % n)
			var an2: UiButton = _panel().finish_another
			if an2.is_visible_in_tree():
				await f.tap_button(an2)
				print("R5| Another one took %.1f s. %s" % [await _finish_wait(90.0), _finish_state("another")])
				await _dump("half_%d_wild_another" % n)
		"change_of_mind":
			# Wild, then Gentle, then Simple again before each search is over, then Cancel.
			await _chip("Wild")
			await f.seconds(0.3)
			await _chip("Gentle")
			await f.seconds(0.2)
			await _chip("Wild")
			print("R5| changed my mind three times: %s" % _finish_state("mid"))
			await _dump("half_%d_mind" % n)
			if _context_words() == "Cancel":
				await _ctl("context")
				await f.seconds(0.6)
				print("R5| after Cancel: %s" % _finish_state("cancelled"))
				await _dump("half_%d_cancelled" % n)
			else:
				await _finish_wait(90.0)
			await _ctl("context")
			print("R5| asked again took %.1f s. %s" % [await _finish_wait(90.0), _finish_state("again")])
			await _dump("half_%d_again" % n)
		"back_and_return":
			await _ctl("close")
			await f.seconds(0.8)
			await _dump("half_%d_back" % n)
			print("R5| after Close: tool '%s', words %s" % [_tools().tool_name(), " | ".join(f.all_label_texts()).substr(0, 300)])
			await f.tap(_tile_screen(r.track.station_tile))
			await f.seconds(0.8)
			await _dump("half_%d_page_after_close" % n)
			var page_buttons: PackedStringArray = PackedStringArray()
			for nb: Node in f.all_nodes():
				var pb: UiButton = nb as UiButton
				if pb != null and pb.is_visible_in_tree():
					page_buttons.append(pb.label if pb.label != "" else pb.tooltip_text)
			print("R5| buttons on that ride page: %s" % ",".join(page_buttons))
			var edit: UiButton = f.button("Edit track")
			if edit == null:
				edit = f.button("Keep building", true)
			if edit == null:
				edit = f.button("Build", true)
			print("R5| ride page after Close: Edit track %s, state %d, words %s" % [str(edit != null), r.state, " | ".join(f.all_label_texts()).substr(0, 300)])
			if edit != null:
				await f.tap_button(edit)
				await f.seconds(1.0)
				print("R5| builder again: %s, pieces %d (was %d)" % [_finish_state("reopen"), r.track.segments.size(), pieces0])
				await _dump("half_%d_reopened" % n)
		"wild_cancel":
			await _chip("Wild")
			await f.seconds(0.5)
			if _context_words() == "Cancel":
				await _ctl("context")
			await f.seconds(0.6)
			print("R5| Wild then Cancel: %s" % _finish_state("wild_cancel"))
			await _dump("half_%d_wildcancel" % n)
			var back_b: UiButton = f.button("Back")
			if back_b != null:
				await f.tap_button(back_b)
				await f.seconds(0.5)
				print("R5| after Back: %s" % _finish_state("back"))
	# Lay the route and look at what it cost and what happened.
	var build: UiButton = _panel().controls[&"build"]
	if _context_words() == "Cancel" or build.disabled:
		print("R5| %s: Build is %s (%s), context '%s'" % [title, "off" if build.disabled else "on", build.reason, _context_words()])
	if not build.disabled:
		print("R5| Build says '%s'" % build.label)
		await _ctl("build")
		await f.seconds(1.5)
		var added: int = r.track.segments.size() - pieces0
		print("R5| %s: after Build %d pieces (+%d), paid cents %d, context '%s', strip '%s'" % [title, r.track.segments.size(), added, cash0 - p.finance.cash, _context_words(), _strip_text()])
		await _dump("half_%d_laid" % n)
		if plan == "gentle_another_undo":
			await _ctl("undo")
			await f.seconds(1.0)
			print("R5| Undo after Build: %d pieces (was %d), cash before the finish %d, after Undo %d, context '%s', strip '%s'" % [r.track.segments.size(), pieces0, cash0, p.finance.cash, _context_words(), _strip_text()])
			await _dump("half_%d_undone" % n)
			if r.track.segments.size() != pieces0:
				f.finding("Medium", "sim-engineer", "Undo after Build did not take back the whole finish (%s)" % title, "Pieces before %d, after Undo %d." % [pieces0, r.track.segments.size()], f.last_shot)
			await _ctl("build")
			await f.seconds(1.0)
	var guard: int = 0
	while _context_words() != "Test" and guard < 6:
		guard += 1
		if _context_words().begins_with("Finish") or _context_words().begins_with("Close"):
			await _ctl("context")
			await _finish_wait(90.0)
			await _ctl("build")
			await f.seconds(1.0)
		else:
			break
	print("R5| %s: closed? context '%s', %d pieces" % [title, _context_words(), r.track.segments.size()])


## A coaster a beginner would draw: a lift, a small dip, then a bigger hill with no lift.
const FAIL_SHAPE: Array = [["s1", 3], ["s0", 1], ["s-1", 2], ["s0", 2], ["loop", 1], ["s0", 1]]


func _t_fail() -> void:
	var a: Vector2i = _anchor()
	var inward: Vector2i = _inward()
	var side: Vector2i = Vector2i(-inward.y, inward.x)
	var how: Array[String] = ["hand", "engineer"]
	var types: Array[String] = ["Looping Coaster", "Looping Coaster"]
	for k: int in 2:
		_step("a failing coaster, fixed %s" % how[k])
		f.reset_count()
		await _close_panels_loose()
		await _close_tool()
		await _clear()
		var go: UiButton = await _new_track(types[k])
		if go == null:
			continue
		await _press(go)
		await f.seconds(0.8)
		var spot: Vector2i = a + inward * (14 + k * 6) + side * (k * 30 - 15)
		await _bring(spot)
		await _tap_tile(spot)
		await _ctl("build")
		await f.seconds(0.6)
		var r: Ride = _coaster()
		if r == null or r.track == null:
			f.finding("High", "ui-dev", "No station for the failing coaster", "Spot %s." % str(spot), await f.shot("fail_nostation"))
			continue
		await _ctl("s1")
		var lb: UiButton = _panel().controls[&"lift"]
		print("R5| fail %d: Lift button after Up: tick %s active %s off %s reason '%s'" % [k, str(lb.tick), str(lb.active), str(lb.disabled), lb.reason])
		if k == 0 and (lb.tick or lb.active):
			await f.tap_button(lb)
			await f.seconds(0.3)
			print("R5| fail %d: Lift button after my tap: tick %s active %s" % [k, str(lb.tick), str(lb.active)])
		for piece: Array in FAIL_SHAPE:
			if str(piece[0]) == "loop":
				await _ctl("elements")
				await f.seconds(0.8)
				var loop_btn: UiButton = f.button("Loop", true)
				await _dump("fail_%d_elements" % k)
				if loop_btn == null:
					print("R5| fail %d: no Loop in the elements list: %s" % [k, " | ".join(f.words_on_screen()).substr(0, 1500)])
					continue
				await f.tap_button(loop_btn)
				await f.seconds(0.5)
				await _build_one()
				continue
			await _ctl(str(piece[0]))
			for i: int in int(piece[1]):
				await _build_one()
		var lifted: int = 0
		for sg: TrackSegment in r.track.segments:
			if sg.flags & TrackSegment.FLAG_LIFT != 0:
				lifted += 1
		print("R5| fail %d: hand built %d pieces, %d of them lift pieces" % [k, r.track.segments.size(), lifted])
		print("R5| fail %d: %d pieces, context '%s', top %.1f over station z %d" % [k, r.track.segments.size(), _context_words(), r.track.top(), r.track.station_z])
		await _ctl("context")
		await _finish_wait(90.0)
		await _ctl("build")
		await f.seconds(1.0)
		print("R5| fail %d: after the finish: context '%s', %d pieces" % [k, _context_words(), r.track.segments.size()])
		await _dump("fail_%d_closed" % k)
		var lifts: Array[int] = []
		for si: int in r.track.segments.size():
			if r.track.segments[si].flags & TrackSegment.FLAG_LIFT != 0:
				lifts.append(si)
		var lift_top: int = 0
		for si2: int in lifts:
			lift_top = maxi(lift_top, r.track.segments[si2].z_out)
		print("R5| fail %d: %d lift pieces, lift ends at z %d, highest point z %.1f" % [k, lifts.size(), lift_top, r.track.top()])
		# Setup by script, not by finger: the game never let a beginner shape fail, so
		# the chains are taken off the hills here. Everything after this is by finger.
		for sg2: TrackSegment in r.track.segments:
			sg2.flags &= ~TrackSegment.FLAG_LIFT
		print("R5| SETUP by script: %d lift pieces taken off" % lifts.size())
		if _context_words() == "Test":
			await _ctl("context")
			await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
			await f.seconds(2.0)
		print("R5| fail %d: test state %d, fail '%s', why %s" % [k, r.track.test_state, r.test_fail, str(r.why)])
		await _dump("fail_%d_result" % k)
		print("R5| fail %d: words %s" % [k, " | ".join(f.all_label_texts()).substr(0, 700)])
		if r.track.test_state != TrackRide.TestState.FAILED:
			print("R5| fail %d: the test passed, nothing to fix (top %.1f, lift top z %d)" % [k, r.track.top(), lift_top])
			if r.track.test_state == TrackRide.TestState.PASSED and lift_top < int(r.track.top()) - 1:
				f.finding("Medium", "coaster-engineer", "A passed coaster whose lift stops below its highest point", "Lift ends at z %d, the top is %.1f. Ride: %s." % [lift_top, r.track.top(), r.name], f.last_shot)
			await _keep_building()
			continue
		await _fail_fix(r, how[k], k)


func _fail_fix(r: Ride, how: String, k: int) -> void:
	var p: Park = _park()
	var cash0: int = p.finance.cash
	var pieces0: int = r.track.segments.size()
	for t: String in ["Have the engineer", "Fix it myself", "Make this climb"]:
		print("R5| fail %d: button '%s' %s" % [k, t, "there" if f.button(t, true) != null else "not there"])
	if how == "hand":
		var mine: UiButton = f.button("Fix it myself", true)
		if mine == null:
			f.finding("High", "ui-dev", "No Fix it myself after a failed test", "Words: " + " | ".join(f.all_label_texts()).substr(0, 400), f.last_shot)
			return
		await f.tap_button(mine)
		await f.seconds(1.2)
		await _dump("fail_%d_mine" % k)
		print("R5| fail %d: Fix it myself: %s | words %s" % [k, _finish_state("mine"), " | ".join(f.all_label_texts()).substr(0, 500)])
		# What the card says to do, then the quickest honest try: finish again and test.
		await _ctl("context")
		await _finish_wait(90.0)
		await _ctl("build")
		await f.seconds(1.0)
		print("R5| fail %d: by hand: context '%s', pieces %d (was %d), paid %d" % [k, _context_words(), r.track.segments.size(), pieces0, cash0 - p.finance.cash])
		if _context_words() == "Test":
			await _ctl("context")
			await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
			await f.seconds(2.0)
		print("R5| fail %d: after my fix: test state %d, fail '%s'" % [k, r.track.test_state, r.test_fail])
		await _dump("fail_%d_after_mine" % k)
		return
	var eng: UiButton = f.button("Have the engineer", true)
	if eng == null:
		f.finding("High", "ui-dev", "No Park engineer button after a failed test", "Words: " + " | ".join(f.all_label_texts()).substr(0, 400), f.last_shot)
		return
	await f.tap_button(eng)
	await f.seconds(1.0)
	await _dump("fail_%d_engineer_offer" % k)
	var t_wait: int = Time.get_ticks_msec()
	await f.until(func() -> bool: return f.button("$", true) != null or f.button("Cancel") != null and f.button("Cancel") != null and f.button("Cancel").is_visible_in_tree() and Time.get_ticks_msec() - t_wait > 4000, 60.0)
	await f.seconds(1.0)
	await _dump("fail_%d_engineer_offer2" % k)
	var buttons: PackedStringArray = PackedStringArray()
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b != null and b.is_visible_in_tree():
			buttons.append(b.label)
	print("R5| fail %d: engineer card after %d ms: buttons %s | words %s" % [k, Time.get_ticks_msec() - t_wait, ",".join(buttons), " | ".join(f.all_label_texts()).substr(0, 800)])
	var pay: UiButton = null
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b != null and b.is_visible_in_tree() and not b.disabled and b.label.contains("$") and f.covered_by(b) == null:
			pay = b
	if pay == null:
		print("R5| fail %d: no button with a price on the engineer card" % k)
		return
	print("R5| fail %d: paying with '%s'" % [k, pay.label])
	await f.tap_button(pay)
	await f.seconds(1.5)
	await _dump("fail_%d_engineer_paid" % k)
	print("R5| fail %d: engineer paid %d (button said '%s'), pieces %d -> %d, state %d, words %s" % [k, cash0 - p.finance.cash, pay.label, pieces0, r.track.segments.size(), r.track.test_state, " | ".join(f.all_label_texts()).substr(0, 500)])
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(2.0)
	var lift_top2: int = 0
	for si: int in r.track.segments.size():
		if r.track.segments[si].flags & TrackSegment.FLAG_LIFT != 0:
			lift_top2 = maxi(lift_top2, r.track.segments[si].z_out)
	print("R5| fail %d: after the engineer: test %d, lift ends z %d, top %.1f, words %s" % [k, r.track.test_state, lift_top2, r.track.top(), " | ".join(f.all_label_texts()).substr(0, 400)])
	await _dump("fail_%d_after_engineer" % k)


const QUICK_SCREENS: PackedStringArray = ["build_sheet", "ready_ghost", "flat_ghost", "paths", "scenery", "land", "demolish", "ride_page", "station_ghost", "builder", "manage", "menu"]


func _t_quick() -> void:
	for name_text: String in QUICK_SCREENS:
		_step("quick taps at %s" % name_text)
		await _close_panels_loose()
		await _close_tool()
		await _clear()
		var ok: bool = await _quick_open(name_text)
		if not ok:
			print("R5| quick: could not open %s" % name_text)
			continue
		await _dump("quick_%s_open" % name_text)
		for rep_i: int in 3:
			await _quick_burst()
		await _quick_probe(name_text)
		await _dump("quick_%s_after" % name_text)
		await _close_panels_loose()
		await _close_tool()
		await _clear()
		if f.button("Build") == null or f.button("Paths") == null:
			f.finding("High", "ui-dev", "After quick taps on %s the tool bar is not back" % name_text, "Words: " + " | ".join(f.words_on_screen()), f.last_shot)


## Opens one screen the way a player does, and waits until it is quiet.
func _quick_open(name_text: String) -> bool:
	var p: Park = _park()
	match name_text:
		"build_sheet":
			await _tap("Build")
			return true
		"ready_ghost":
			await _tap("Build")
			await _tap("Coasters")
			var cards: Array = _ready_cards()
			if cards.is_empty():
				return false
			await f.tap_button((cards[0] as Array)[1] as UiButton)
			var cb: UiButton = _bar().confirm_button
			await f.until(func() -> bool: return cb != null and cb.is_visible_in_tree() and not cb.disabled, 40.0)
			return true
		"flat_ghost":
			var go: UiButton = await _find_card("Lily Pad Leap", PackedStringArray(["Thrill"]))
			if go == null:
				go = await _find_card("Carousel", PackedStringArray(["Gentle"]))
			if go == null:
				return false
			await _press(go)
			await f.seconds(1.0)
			await _tap_tile(_anchor() + _inward() * 12)
			await f.seconds(1.5)
			return true
		"paths":
			await _tap("Paths")
			await _tap("Path")
			return true
		"scenery":
			await _tap("Scenery")
			return true
		"land":
			await _tap("Land")
			return true
		"demolish":
			await _tap("Demolish")
			return true
		"ride_page":
			var r: Ride = _last_ride()
			if r == null:
				return false
			await f.tap(_tile_screen(_tile_center_of(r)))
			await f.seconds(0.8)
			return true
		"station_ghost":
			var go2: UiButton = await _new_track("Junior Coaster")
			if go2 == null:
				return false
			await _press(go2)
			await f.seconds(0.8)
			await _tap_tile(_anchor() + _inward() * 10)
			await f.seconds(0.6)
			return true
		"builder":
			await _tap_tile(_anchor() + _inward() * 10)
			await _ctl("build")
			await f.seconds(0.6)
			return _coaster() != null
		"manage":
			var hud: UiHud = _park_screen().get("hud") as UiHud
			await f.tap_button(hud.guests_button)
			await f.seconds(0.8)
			return true
		"menu":
			await _tap("Menu")
			return true
	return false


## A tap, a drag, Turn and Cancel with one frame between, in a row.
func _quick_burst() -> void:
	var size: Vector2 = f.visible_size()
	var rng: RandomNumberGenerator = _rng
	for k: int in 4:
		var at: Vector2 = Vector2(rng.randf_range(0.2, 0.8) * size.x, rng.randf_range(0.25, 0.7) * size.y)
		await f.tap(at)
		await f.frames(1)
		await f.drag([at, at + Vector2(rng.randf_range(-120.0, 120.0), rng.randf_range(-90.0, 90.0))], 2, 0)
		var bar: UiToolBar = _bar()
		if bar != null:
			if bar.rotate_button != null and bar.rotate_button.is_visible_in_tree():
				await f.tap_button(bar.rotate_button)
			if k % 2 == 1 and bar.cancel_button != null and bar.cancel_button.is_visible_in_tree():
				await f.tap_button(bar.cancel_button)
		var pn: UiTrackPanel = _panel()
		if pn != null and pn.visible and k == 2:
			for key: String in ["s1", "t1", "build", "undo"]:
				if pn.controls.has(StringName(key)) and (pn.controls[StringName(key)] as UiButton).is_visible_in_tree():
					await f.tap_button(pn.controls[StringName(key)] as UiButton)
					await f.frames(1)


## Is the screen alive: frames keep coming and a tap still works.
func _quick_probe(name_text: String) -> void:
	var t0: int = Time.get_ticks_msec()
	await f.frames(30)
	var took: int = Time.get_ticks_msec() - t0
	print("R5| quick %s: 30 frames took %d ms, tool '%s', context '%s', strip '%s'" % [name_text, took, _tools().tool_name(), _context_words(), _strip_text()])
	if took > 2500:
		f.finding("High", "ui-dev", "The game froze for %d ms after quick taps on %s" % [took, name_text], "30 frames took that long.", f.last_shot)
