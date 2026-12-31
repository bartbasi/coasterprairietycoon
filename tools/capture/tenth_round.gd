# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/capture/ninth_round.gd"
## The tenth QA round. By finger only, as a player who builds coasters and gets stuck. Windowed, one at a
## time, through tools/capture/tenth_round.sh:
##
##   bash tools/capture/tenth_round.sh window 1500 --park=sandbox --part=hands,ready
##   bash tools/capture/tenth_round.sh window 900 --park=load --load=<park_y2.json> --part=move,graphs
##   bash tools/capture/tenth_round.sh window 600 --park=load --load=<park_n6.json> --part=night
##
## --part= (comma list): hands (three coasters of three types stopped half way, Finish it for me, one
## style each, tested, opened, riders watched), ready (a ready made coaster with Place, then one with
## Place and edit, two changes, closed again with the default style), move (an open coaster and a flat
## ride moved, undone, moved to a place where it does not fit), night (a park at night, looked at in the
## open and cover shapes), graphs (the Graphs page with Arrivals).
## --load=<file> puts a park saved by tools/soak/tenth_park.gd in as the saved park, and --park=load
## opens it with Continue. Lines: T10| notes, FINDING| findings. Touches are counted by the finger.

const PS10: GDScript = preload("res://tools/bot/park_setup.gd")
## What a beginner builds before asking for help, by type: [control, count] pairs, then the style to pick.
const HANDS: Array[Dictionary] = [
	{"title": "Wild Mouse", "hill": false, "pieces": [["s0", 3], ["t1", 2], ["s1", 2]], "style": "Simple"},
	{"title": "Looping Coaster", "hill": true, "pieces": [["s1", 4], ["s0", 2], ["t1", 2]], "style": "Gentle"},
	{"title": "Hyper Coaster", "hill": true, "pieces": [["s1", 5], ["s0", 1], ["t-1", 2]], "style": "Wild"},
]

var _load_path: String = ""
## Called with (ride, title) when a hand built coaster passed its test, instead of the usual next steps.
var _after_pass: Callable = Callable()
## --textscale=150 sets the text size setting.
var _text_percent: int = 0
## --hands=<indices> picks some of HANDS, --skip=<n> takes the station place n further on.
var _hands_pick: PackedStringArray = PackedStringArray()
var _skip_extra: int = 0


func _init() -> void:
	_out = "res://docs/soak/tenth/"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--load="):
			_load_path = arg.get_slice("=", 1)
		elif arg.begins_with("--hands="):
			_hands_pick = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("--textscale="):
			_text_percent = int(arg.get_slice("=", 1))
		elif arg.begins_with("--skip="):
			_skip_extra = int(arg.get_slice("=", 1))
	if _load_path != "":
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_load_path))
		var saved: Park = SaveStore.park_from_dict(data as Dictionary, PS10.library()) if data is Dictionary else null
		if saved == null:
			print("T10| could not read %s" % _load_path)
		else:
			SaveStore.make_dirs()
			var err: String = SaveStore.autosave(saved, "tenth_park")
			print("T10| saved park put in: %d rides, month %d, error '%s'" % [saved.rides.ids.size(), saved.clock.month_count(), err])
	if _text_percent > 0:
		UiSettings.text_percent = _text_percent
		UiSettings.apply_scale()
	super()


func _p10(text: String) -> void:
	print("T10| %s" % text)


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
	for part: String in ["hands", "fail", "ready", "move", "night", "graphs"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"hands":
					await _task("three coasters by hand, finished for me", _t10_hands)
				"fail":
					await _task("a coaster that fails its test", _t10_fail)
				"ready":
					await _task("ready made coasters, one tap and edited", _t10_ready)
				"move":
					await _task("move a coaster and a flat ride", _t10_move)
				"night":
					await _task("a park at night", _t10_night)
				"graphs":
					await _task("the Graphs page", _t10_graphs)
	_finish(0)


## Play, then the Continue card, for a park put in with --load.
func _enter_park() -> void:
	if _park_kind != "load":
		await super()
		return
	_step("continue the saved park")
	await f.tap_text("Play")
	await f.seconds(1.2)
	await f.shot("door_mode")
	_p10("mode screen: %s" % " | ".join(f.all_label_texts()).substr(0, 500))
	var why: String = await f.tap_text("Continue", true)
	if why != "":
		why = await f.tap_words("Continue", true)
	if why != "":
		_p10("no Continue card (%s)" % why)
		f.finding("High", "ui-dev", "No Continue card for a saved park", "Words: " + " | ".join(f.all_label_texts()).substr(0, 300), f.last_shot)
		return
	await f.until(func() -> bool: return _park_screen() != null, 60.0)
	var t_open: int = Time.get_ticks_msec()
	# A big saved park shows Opening... over the screen for a while.
	await f.until(func() -> bool:
		var b4: UiButton = f.button("4x")
		return b4 != null and f.covered_by(b4) == null, 240.0)
	_p10("the park opened in %d ms" % (Time.get_ticks_msec() - t_open))
	await f.seconds(2.0)
	await f.shot("park_start")


# 1. Three coasters by hand ----------------------------------------------------------------

func _t10_hands() -> void:
	for i: int in HANDS.size():
		if _hands_pick.is_empty() or _hands_pick.has(str(i)):
			await _hand10(HANDS[i], i)
	_p10("rides now %d, cash %d" % [_park().rides.ids.size(), _park().finance.cash])


## A Mine Train on a hill with the lifts taken off, so the test fails: the card, and what each button says.
func _t10_fail() -> void:
	await _hand9("Mine Train Coaster", true, 5, "Wild", true)
	_p10("fail card done: words now %s" % " | ".join(f.all_label_texts()).substr(0, 400))


## The chips of Finish it for me as the player sees them: label, off or on, the reason a grey one gives.
func _chips10() -> String:
	var out: PackedStringArray = PackedStringArray()
	for c: UiButton in _panel().finish_chips:
		if c.is_visible_in_tree():
			out.append("%s[%s%s%s%s]" % [c.label, "OFF " if c.disabled else "on ", "active " if c.active else "", "barred(" + str(c.badge) + ") " if c.barred else "", ("reason: " + c.reason) if c.disabled else ""])
	return ", ".join(out)


func _hand10(spec: Dictionary, idx: int) -> Ride:
	var p: Park = _park()
	var title: String = str(spec["title"])
	var tag: String = "h%d" % idx
	_step("hand coaster %d: %s" % [idx, title])
	f.reset_count()
	var t0: int = Time.get_ticks_msec()
	var marks: PackedStringArray = PackedStringArray()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var go: UiButton = await _new_track(title)
	if go == null:
		_p10("[%s] no New track card" % title)
		f.finding("Medium", "ui-dev", "No New track card for %s" % title, "Words: " + " | ".join(f.all_label_texts()).substr(0, 300), f.last_shot)
		return null
	await _press(go)
	await f.seconds(0.6)
	var r: Ride = await _station9(bool(spec["hill"]), idx * 5 + _skip_extra)
	if r == null:
		f.finding("High", "ui-dev", "No station spot for %s" % title, "40 tries with no warning and Build on.", f.last_shot)
		await _leave_builder()
		return null
	marks.append("station %d" % f.counted)
	var pieces: Array = spec["pieces"] as Array
	for group: Variant in pieces:
		var g: Array = group as Array
		await _ctl(str(g[0]))
		for i: int in int(g[1]):
			await _build_one()
	await _ctl("s0")
	await _ctl("t0")
	marks.append("half %d (%d pieces)" % [f.counted, r.track.segments.size()])
	_p10("[%s] half: %d pieces, context '%s', strip '%s', chips %s" % [title, r.track.segments.size(), _context_words(), _strip_text(), _chips10()])
	if idx == 0:
		await _turn("%s_half" % tag, func() -> String: return "pieces %d, context '%s', strip '%s'" % [r.track.segments.size(), _context_words(), _strip_text()])
	else:
		await f.shot("%s_half" % tag)
	if _context_words() != "Finish it for me":
		_p10("[%s] no Finish button: context '%s', buttons %s" % [title, _context_words(), _buttons_now().substr(0, 200)])
		f.finding("High", "ui-dev", "No Finish it for me on a half built %s" % title, "Context '%s'." % _context_words(), f.last_shot)
		await _leave_builder()
		return r
	await _ctl("context")
	var secs: float = await _finish_wait(90.0)
	_p10("[%s] default style after %.1f s: %s" % [title, secs, _finish_state("default")])
	_p10("[%s] screen words: %s" % [title, " | ".join(f.all_label_texts()).substr(0, 600)])
	if idx == 0:
		await _turn("%s_finish_default" % tag, func() -> String: return _chips10() + " | " + _finish_words())
	else:
		await f.shot("%s_finish_default" % tag)
	marks.append("finish card %d" % f.counted)
	if idx == 1:
		# The fold in the middle of Finish it for me: do the chips and words stay?
		_p10("[fold probe] before: chips %s | words %s | card %s" % [_chips10(), _finish_words(), _finish_texts()])
		await _shape(true)
		_p10("[fold probe] on the cover: chips %s | words %s | context %s | build %s | card %s" % [_chips10(), _finish_words(), _context_words(), (_panel().controls[&"build"] as UiButton).label, _finish_texts()])
		await f.shot("fold_cover")
		await _shape(false)
		_p10("[fold probe] open again: chips %s | words %s | context %s | card %s" % [_chips10(), _finish_words(), _context_words(), _finish_texts()])
		await f.shot("fold_back")
		if _chips10().is_empty():
			await _ctl("context")
			await f.seconds(0.8)
			_p10("[fold probe] after a tap on %s: chips %s | context %s" % ["the context button", _chips10(), _context_words()])
			if _context_words() == "Finish it for me":
				await _ctl("context")
				await _finish_wait(90.0)
				_p10("[fold probe] after Finish again: chips %s | words %s" % [_chips10(), _finish_words()])
	# A grey chip: what does a tap on it say?
	for c: UiButton in _panel().finish_chips:
		if c.is_visible_in_tree() and c.disabled:
			var before: String = " | ".join(f.all_label_texts())
			await f.tap_button(c)
			await f.seconds(0.5)
			var after: PackedStringArray = f.all_label_texts()
			var fresh: PackedStringArray = PackedStringArray()
			for w: String in after:
				if not before.contains(w):
					fresh.append(w)
			_p10("[%s] tapped the grey chip '%s' (reason '%s'): new words '%s', strip '%s'" % [title, c.label, c.reason, " | ".join(fresh).substr(0, 200), _strip_text()])
			await f.shot("%s_grey_%s" % [tag, c.label.to_lower()])
	for st: String in ["Gentle", "Wild", "Simple"]:
		if not await _chip(st):
			continue
		secs = await _finish_wait(90.0)
		_p10("[%s] %s after %.1f s: %s | chips %s | words '%s'" % [title, st, secs, _finish_state(st), _chips10(), _finish_words()])
		await f.shot("%s_%s" % [tag, st.to_lower()])
	var pick: String = str(spec["style"])
	await _chip(pick)
	await _finish_wait(90.0)
	marks.append("style %s %d" % [pick, f.counted])
	var bd: UiButton = _panel().controls[&"build"]
	_p10("[%s] picked %s: Build '%s' off %s, chips %s, words '%s'" % [title, pick, bd.label, str(bd.disabled), _chips10(), _finish_words()])
	if not bd.disabled:
		await _ctl("build")
		await f.seconds(1.5)
	var closed: bool = await _close_rounds(12)
	marks.append("closed %s %d" % [str(closed), f.counted])
	_p10("[%s] after Build: %d pieces, closed %s, context '%s', strip '%s'" % [title, r.track.segments.size(), str(closed), _context_words(), _strip_text()])
	await f.shot("%s_closed" % tag)
	if not closed:
		f.finding("Medium", "ui-dev", "%s did not close in 12 rounds" % title, "Context '%s', style %s." % [_context_words(), pick], f.last_shot)
		await _leave_builder()
		return r
	await _ctl("context")
	await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 300.0)
	await f.seconds(1.5)
	marks.append("tested %d" % f.counted)
	_p10("[%s] test state %d, fail '%s', excitement %d, intensity %d, nausea %d, words: %s" % [title, r.track.test_state, r.test_fail, r.excitement, r.intensity, r.nausea, " | ".join(f.all_label_texts()).substr(0, 500)])
	if idx == 0:
		await _turn("%s_test" % tag, func() -> String: return "cards %s | %s" % [_card_words(), _buttons_now().substr(0, 160)])
	else:
		await f.shot("%s_test" % tag)
	var rb: UiButton = _panel().rough_button
	if rb != null and rb.is_visible_in_tree():
		_p10("[%s] rough spots button: '%s' off %s" % [title, rb.label, str(rb.disabled)])
		await f.tap_button(rb)
		await f.seconds(1.0)
		_p10("[%s] after the rough spots button: strip '%s', buttons %s, words %s" % [title, _strip_text(), _buttons_now().substr(0, 200), " | ".join(f.all_label_texts()).substr(0, 400)])
		await f.shot("%s_rough" % tag)
	if r.track.test_state == TrackRide.TestState.FAILED:
		_p10("[%s] FAILED: card words '%s' | %s" % [title, _card_words(), _buttons_now().substr(0, 200)])
		var eng: UiButton = f.button("Have the engineer", true)
		if eng != null:
			await f.tap_button(eng)
			await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED or r.track.test_state == TrackRide.TestState.FAILED, 300.0)
			await f.seconds(1.5)
			_p10("[%s] engineer: state %d, excitement %d" % [title, r.track.test_state, r.excitement])
	if r.track.test_state == TrackRide.TestState.PASSED:
		if _after_pass.is_valid():
			await _after_pass.call(r, title)
		else:
			await _next9(r, title)
		marks.append("opened %d" % f.counted)
		var rode: bool = await f.until(func() -> bool: return r.riders_total > 0, 200.0)
		marks.append("first rider %d" % f.counted)
		await f.seconds(20.0)
		_p10("[%s] open: state %d, riders %d (first rider %s), in the park %d, link '%s'" % [title, r.state, r.riders_total, str(rode), p.guests.in_park, RideLink.problem(p, r)])
		if not rode:
			f.finding("High", "ui-dev", "Nobody rode %s in 200 s after it opened" % title, "State %d, link '%s', style %s." % [r.state, RideLink.problem(p, r), pick], f.last_shot)
	await f.shot("%s_end" % tag)
	_p10("[%s] done in %d s, touches by step: %s" % [title, (Time.get_ticks_msec() - t0) / 1000, "; ".join(marks)])
	await _leave_builder()
	return r


## The labels on screen that talk about the finish: prices, pieces, the style lines.
func _finish_texts() -> String:
	var out: PackedStringArray = PackedStringArray()
	for t: String in f.all_label_texts():
		if t.contains("$") or t.contains("piece") or t.contains("goes") or t.contains("Passes") or t.contains("Another"):
			out.append(t)
	return " / ".join(out).substr(0, 400)


func _finish_words() -> String:
	var panel: UiTrackPanel = _panel()
	return panel.finish_words.text if panel.finish_words.is_visible_in_tree() else ""


# 2. Ready made coasters ---------------------------------------------------------------------

func _t10_ready() -> void:
	var p: Park = _park()
	f.reset_count()
	await _ready_one(0, false)
	var r: Ride = _coaster()
	if r == null or r.track == null:
		f.finding("High", "ui-dev", "No coaster after Place", "", f.last_shot)
		return
	_p10("Place: '%s' %d pieces, state %d after %d touches, cash %d" % [r.name, r.track.segments.size(), r.state, f.counted, p.finance.cash])
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	f.reset_count()
	var r2: Ride = await _place_edit10(1)
	if r2 == null or r2.track == null or r2 == r:
		f.finding("High", "ui-dev", "No second coaster after Place and edit", "", f.last_shot)
		return
	var touches_placed: int = f.counted
	var n0: int = r2.track.segments.size()
	_p10("Place and edit: '%s' %d pieces, state %d, builder %s, %d touches so far, context '%s'" % [r2.name, n0, r2.state, str(_tools().tool_name().begins_with("track")), touches_placed, _context_words()])
	await f.shot("r_edit_open")
	var cam: UiButton = null
	for n: Node in f.all_nodes():
		var ub: UiButton = n as UiButton
		if ub != null and ub.is_visible_in_tree() and ub.icon == &"close" and ub.look == UiButton.Look.PRIMARY:
			cam = ub
	if cam != null:
		_p10("the ride camera is up after Place and edit")
		await f.tap_button(cam)
		await f.seconds(1.0)
	if not _tools().tool_name().begins_with("track"):
		if not await _open_editor(r2):
			return
	# Change 1: two pieces off the end. Change 2: two left turns.
	for k: int in 2:
		var before: int = r2.track.segments.size()
		await _cut_watch(r2, "r_cut%d" % k)
		_p10("cut %d: %d -> %d pieces, strip '%s'" % [k + 1, before, r2.track.segments.size(), _strip_text()])
	await _ctl("t-1")
	for i: int in 2:
		await _build_one()
	await _ctl("t0")
	_p10("two left turns laid: %d pieces, context '%s', strip '%s'" % [r2.track.segments.size(), _context_words(), _strip_text()])
	await _turn("r_changed", func() -> String: return "pieces %d, context '%s', strip '%s'" % [r2.track.segments.size(), _context_words(), _strip_text()])
	f.reset_count()
	if _context_words() != "Finish it for me":
		_p10("no Finish button after the changes: context '%s', buttons %s" % [_context_words(), _buttons_now().substr(0, 200)])
		f.finding("High", "ui-dev", "No Finish it for me after two changes to a ready made coaster", "Context '%s'." % _context_words(), f.last_shot)
		return
	await _ctl("context")
	var secs: float = await _finish_wait(90.0)
	_p10("close with the default style after %.1f s: %s | chips %s | words '%s'" % [secs, _finish_state("default"), _chips10(), _finish_words()])
	await _turn("r_finish", func() -> String: return _chips10() + " | " + _finish_words())
	await _ctl("build")
	await f.seconds(1.5)
	var closed: bool = await _close_rounds(12)
	_p10("closed %s, %d pieces, context '%s', %d touches since the changes" % [str(closed), r2.track.segments.size(), _context_words(), f.counted])
	if closed:
		await _ctl("context")
		await f.until(func() -> bool: return r2.track.test_state == TrackRide.TestState.PASSED or r2.track.test_state == TrackRide.TestState.FAILED, 300.0)
		await f.seconds(1.5)
		_p10("retest: state %d, fail '%s', excitement %d, words %s" % [r2.track.test_state, r2.test_fail, r2.excitement, " | ".join(f.all_label_texts()).substr(0, 400)])
		await f.shot("r_retest")
		if r2.track.test_state == TrackRide.TestState.FAILED and f.button("Have the engineer", true) != null:
			await f.tap_button(f.button("Have the engineer", true))
			await f.until(func() -> bool: return r2.track.test_state == TrackRide.TestState.PASSED, 300.0)
			await f.seconds(1.5)
		await _next9(r2, "edited ready made")
		var rode: bool = await f.until(func() -> bool: return r2.riders_total > 0, 200.0)
		_p10("edited coaster open: state %d, riders %d (rode %s), %d touches since the changes" % [r2.state, r2.riders_total, str(rode), f.counted])
	await _leave_builder()


## Build, Coasters, a card, Place and edit: the builder is open on the new coaster and nothing else is done.
func _place_edit10(index: int) -> Ride:
	var p: Park = _park()
	var rides0: int = p.rides.ids.size()
	await _close_tool()
	await _clear()
	await _tap("Build")
	await _tap("Coasters")
	await f.seconds(0.6)
	var cards: Array = _ready_cards()
	if cards.is_empty():
		f.finding("High", "ui-dev", "No Ready to ride card on the Coasters chip", "Words: " + " | ".join(f.all_label_texts()).substr(0, 300), f.last_shot)
		return null
	var pick: Array = cards[mini(index, cards.size() - 1)]
	await f.tap_button(pick[1] as UiButton)
	await f.until(func() -> bool: return _bar().confirm_button != null and _bar().confirm_button.is_visible_in_tree() and not _bar().confirm_button.disabled, 40.0)
	var ex: UiButton = _bar().extra_button
	if ex == null or not ex.is_visible_in_tree() or ex.disabled:
		f.finding("High", "ui-dev", "No Place and edit button on the ghost", "Words: " + " | ".join(f.all_label_texts()).substr(0, 300), f.last_shot)
		return null
	_p10("Place and edit on %s: extra button %s, confirm %s (touch %d)" % [str(pick[0]), ex.label, _bar().confirm_button.label, f.counted])
	await f.tap_button(ex)
	await f.seconds(2.0)
	if p.rides.ids.size() <= rides0:
		return null
	return _last_ride()


# 3. Move ----------------------------------------------------------------------------------

## The first ride that has track (a coaster), or the first without (a flat ride), that is open.
func _open_ride_of(coaster: bool) -> Ride:
	var p: Park = _park()
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		if r.state == Ride.State.OPEN and ((r.track != null) == coaster):
			return r
	return null


func _ride_tile(r: Ride) -> Vector2i:
	return r.track.station_tile if r.track != null else r.tile


func _t10_move() -> void:
	var p: Park = _park()
	var coaster: Ride = _open_ride_of(true)
	var flat: Ride = _open_ride_of(false)
	if coaster == null or flat == null:
		_p10("no open coaster (%s) or flat ride (%s) to move" % [str(coaster), str(flat)])
		return
	await _move_one(coaster, "coaster", 0)
	await _move_one(flat, "flat", 1)


## A tile 6 to 14 tiles from the ride, owned, dry, with nothing on it.
func _target_for(r: Ride) -> Vector2i:
	var w: World = _park().world
	var here: Vector2i = _ride_tile(r)
	var best: Vector2i = here
	var best_d: int = 1000
	for y: int in range(4, w.height - 4):
		for x: int in range(4, w.width - 4):
			var t: Vector2i = Vector2i(x, y)
			var d: int = absi(x - here.x) + absi(y - here.y)
			if d < 8 or d > 16 or not w.is_owned(t) or w.is_water(t):
				continue
			if absi(d - 10) < best_d:
				best_d = absi(d - 10)
				best = t
	return best


## The ride, moved with a tap on a far tile, undone, then aimed at a tile where it cannot go.
func _move_one(r: Ride, kind: String, idx: int) -> void:
	var p: Park = _park()
	var tag: String = "m%d" % idx
	_step("move the %s '%s'" % [kind, r.name])
	f.reset_count()
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	var home: Vector2i = _ride_tile(r)
	var spots: Array[Vector2i] = [home]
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
		_p10("[%s] tapped tile %s: buttons %s" % [r.name, str(spot), _buttons_now().substr(0, 160)])
		if mb != null:
			break
	await f.shot("%s_page" % tag)
	if mb == null:
		_p10("[%s] no Move button on the page" % r.name)
		f.finding("High", "ui-dev", "No Move button on the page of %s" % r.name, "Buttons: " + _buttons_now(), f.last_shot)
		return
	await f.tap_button(mb)
	await f.seconds(1.0)
	_p10("[%s] after Move (touch %d): tool '%s', cards '%s', buttons %s" % [r.name, f.counted, _tools().tool_name(), _card_words(), _buttons_now().substr(0, 220)])
	await f.shot("%s_after_move_tap" % tag)
	# An open ride asks one question first.
	var yes: UiButton = f.button("Close and move")
	if yes != null:
		await f.tap_button(yes)
		await f.seconds(1.0)
	# The ghost may wait for the riders to get off.
	var ready: bool = await f.until(func() -> bool: return _tools().tool_name().begins_with("move") and not _bar_words().begins_with("Waiting") and not _bar_words().begins_with("Riders"), 90.0)
	_p10("[%s] ghost ready %s, tool '%s', strip '%s', confirm '%s' off %s (touch %d)" % [r.name, str(ready), _tools().tool_name(), _bar_words(), _cb().label if _cb() != null else "none", str(_cb().disabled) if _cb() != null else "-", f.counted])
	await _turn("%s_ghost" % tag, func() -> String: return "tool '%s', text '%s', confirm '%s'" % [_tools().tool_name(), _bar_words(), _cb().label if _cb() != null else "none"])
	if not ready:
		f.finding("High", "ui-dev", "The move ghost of %s was not ready after 90 s" % r.name, "Strip '%s'." % _bar_words(), f.last_shot)
		await _close_tool()
		return
	# Where it stands is where the finger tapped, or the nearest place that fits.
	var target: Vector2i = _target_for(r)
	await _bring(target)
	await f.tap(_tile_screen(target))
	var found: bool = await f.until(func() -> bool: return _cb().is_visible_in_tree() and not _cb().disabled, 30.0)
	await f.seconds(1.0)
	_p10("[%s] tapped a far tile %s: ready %s, text '%s', confirm '%s' off %s '%s'" % [r.name, str(target), str(found), _bar_words(), _cb().label, str(_cb().disabled), _cb().reason])
	await f.shot("%s_far" % tag)
	if not found:
		f.finding("Medium", "ui-dev", "No place found for %s near %s" % [r.name, str(target)], "Text '%s'." % _bar_words(), f.last_shot)
		await _close_tool()
		return
	var cash0: int = p.finance.cash
	await f.tap_button(_cb())
	await f.seconds(2.0)
	var now: Vector2i = _ride_tile(r)
	_p10("[%s] moved: %s -> %s, cash %d -> %d, state %d, link '%s', tool '%s', strip '%s', words %s (touch %d)" % [r.name, str(home), str(now), cash0, p.finance.cash, r.state, RideLink.problem(p, r), _tools().tool_name(), _bar_words(), " | ".join(f.all_label_texts()).substr(0, 300), f.counted])
	await _turn("%s_moved" % tag, func() -> String: return "at %s, link '%s'" % [str(_ride_tile(r)), RideLink.problem(p, r)])
	if now == home:
		f.finding("High", "ui-dev", "%s did not move" % r.name, "Still at %s after the Move button." % str(home), f.last_shot)
	# Undo.
	var ub: UiButton = f.button("Undo")
	if ub == null:
		_p10("[%s] no Undo button on screen: buttons %s" % [r.name, _buttons_now().substr(0, 200)])
	else:
		await f.tap_button(ub)
		await f.seconds(2.0)
		var back: Vector2i = _ride_tile(r)
		_p10("[%s] after Undo: %s (home %s), cash %d, state %d, link '%s' (touch %d)" % [r.name, str(back), str(home), p.finance.cash, r.state, RideLink.problem(p, r), f.counted])
		await f.shot("%s_undone" % tag)
		if back != home:
			f.finding("High", "ui-dev", "Undo did not bring %s back" % r.name, "At %s, was at %s." % [str(back), str(home)], f.last_shot)
	# A place where it does not fit: on top of another ride, and a tile of water or far outside.
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	await _bring(home)
	await f.tap(_tile_screen(_ride_tile(r)))
	await f.seconds(0.9)
	mb = f.button("Move")
	if mb != null:
		await f.tap_button(mb)
		await f.seconds(1.0)
		yes = f.button("Close and move")
		if yes != null:
			await f.tap_button(yes)
			await f.seconds(1.0)
		await f.until(func() -> bool: return _tools().tool_name().begins_with("move") and not _bar_words().begins_with("Waiting") and not _bar_words().begins_with("Riders"), 90.0)
		var bad: Vector2i = _bad_tile(r)
		await _bring(bad)
		await f.tap(_tile_screen(bad))
		await f.seconds(2.5)
		_p10("[%s] aimed at %s (%s): text '%s', confirm '%s' off %s '%s', tool '%s' (touch %d)" % [r.name, str(bad), _why_bad(bad), _bar_words(), _cb().label, str(_cb().disabled), _cb().reason, _tools().tool_name(), f.counted])
		await _turn("%s_nofit" % tag, func() -> String: return "text '%s', confirm '%s' off %s" % [_bar_words(), _cb().label, str(_cb().disabled)])
		# Tap Move anyway, as a player might.
		if _cb().is_visible_in_tree():
			await f.tap_button(_cb())
			await f.seconds(1.2)
			_p10("[%s] tapped the confirm button anyway: ride at %s (home %s), text '%s', words %s" % [r.name, str(_ride_tile(r)), str(home), _bar_words(), " | ".join(f.all_label_texts()).substr(0, 300)])
			await f.shot("%s_nofit_tapped" % tag)
	await _close_tool()
	await _clear()
	_p10("[%s] done, %d touches in all" % [r.name, f.counted])


## The tile of another ride, so it cannot fit.
func _bad_tile(r: Ride) -> Vector2i:
	var p: Park = _park()
	for id: int in p.rides.ids:
		var o: Ride = p.rides.ride(id)
		if o != r and o.state == Ride.State.OPEN and not o.tiles.is_empty():
			var c: Vector2i = o.tiles[o.tiles.size() / 2]
			return c
	return _ride_tile(r) + Vector2i(2, 2)


func _why_bad(t: Vector2i) -> String:
	var w: World = _park().world
	return "owned %s, water %s" % [str(w.is_owned(t)), str(w.is_water(t))]


## The confirm button of the tool bar, fetched again each time: a change of shape builds a new one.
func _cb() -> UiButton:
	return _bar().confirm_button


## The words on the bar of a placing tool.
func _bar_words() -> String:
	var l: Label = _bar().strip_text
	return l.text if l != null else ""


# 4. A park at night ----------------------------------------------------------------------

func _t10_night() -> void:
	var p: Park = _park()
	var ps: Control = _park_screen()
	if ps.has_method("set_speed"):
		ps.call("set_speed", 0)
	await f.seconds(1.0)
	_p10("night: phase %s, tick %d, rides %d, open %d, guests %d" % [DayNight.phase_name(DayNight.phase_at(p.clock.tick)), p.clock.tick, p.rides.ids.size(), _open_count(), p.guests.in_park])
	await _turn("n_start", func() -> String: return "words: " + " | ".join(f.all_label_texts()).substr(0, 300))
	# Three zooms, as a player pinches in.
	var c: Vector2 = _middle()
	await f.pinch(c, 200.0, 420.0)
	await f.seconds(1.0)
	await f.shot("n_zoom_in")
	await f.pinch(c, 200.0, 420.0)
	await f.seconds(1.0)
	await f.shot("n_zoom_closer")
	await f.pinch(c, 420.0, 140.0)
	await f.pinch(c, 420.0, 140.0)
	await f.seconds(1.0)
	await f.shot("n_zoom_out")
	await f.pinch(c, 420.0, 140.0)
	await f.seconds(1.0)
	await f.shot("n_zoom_far")
	# Rides one by one, close: the broken ones first, then the open ones, as lit.
	var order: Array[Ride] = []
	for id: int in p.rides.ids:
		if p.rides.ride(id).state == Ride.State.BROKEN:
			order.append(p.rides.ride(id))
	for id: int in p.rides.ids:
		if p.rides.ride(id).state != Ride.State.BROKEN:
			order.append(p.rides.ride(id))
	var seen: int = 0
	for r: Ride in order:
		if seen >= 5:
			break
		seen += 1
		var t: Vector2i = _ride_tile(r)
		await _bring(t)
		await f.pinch(c, 200.0, 420.0)
		await f.pinch(c, 200.0, 420.0)
		await _bring(t)
		await f.seconds(0.8)
		await f.shot("n_ride%d_%s" % [seen, "broken" if r.state == Ride.State.BROKEN else "open"])
		_p10("ride %d %s at %s state %d" % [seen, r.name, str(t), r.state])
		await f.pinch(c, 420.0, 140.0)
		await f.pinch(c, 420.0, 140.0)
	# Rotate the view, as a player twists.
	await f.twist(c, 200.0, 90.0)
	await f.seconds(1.0)
	await f.shot("n_rotated")
	# Where is the path dark: the words on screen at night.
	_p10("night words: %s" % " | ".join(f.all_label_texts()).substr(0, 500))


# 5. The Graphs page ----------------------------------------------------------------------

func _t10_graphs() -> void:
	var p: Park = _park()
	var ps: Control = _park_screen()
	if ps.has_method("set_speed"):
		ps.call("set_speed", 0)
	f.reset_count()
	await _manage_tab("Graphs")
	await f.seconds(1.0)
	var page: Control = _node_of("UiGraphPage")
	_p10("graphs page: %s (touches %d)" % [str(page), f.counted])
	if page == null:
		f.finding("High", "ui-dev", "The Graphs tab did not open the Graphs page", "Words: " + " | ".join(f.all_label_texts()).substr(0, 300), f.last_shot)
		return
	await _turn("g_first", func() -> String: return _gw())
	_p10("first view words: %s" % _gw())
	var why: String = await f.tap_text("Arrivals", true)
	_p10("tap Arrivals: '%s' (touches %d)" % [why, f.counted])
	await f.seconds(1.0)
	_p10("Arrivals words: %s" % _gw())
	await _turn("g_arrivals", func() -> String: return _gw())
	# Read a point of the chart: a tap on its middle and its right part.
	var chart: Control = null
	for n: Node in f.all_nodes():
		var lc: UiLineChart = n as UiLineChart
		if lc != null and lc.is_visible_in_tree():
			chart = lc
	if chart != null:
		var rect: Rect2 = chart.get_global_rect()
		for fr: float in [0.5, 0.85]:
			await f.tap(rect.position + Vector2(rect.size.x * fr, rect.size.y * 0.5))
			await f.seconds(0.8)
			_p10("tapped the chart at %.2f: words %s" % [fr, _gw()])
			await f.shot("g_read_%d" % roundi(fr * 100.0))
	for rng: String in ["Last 96 days", "By month"]:
		var wh: String = await f.tap_text(rng, true)
		await f.seconds(0.8)
		_p10("range '%s' (%s): words %s" % [rng, wh, _gw()])
		await f.shot("g_range_%s" % rng.substr(0, 4).to_lower())
		if rng == "Last 96 days":
			# The greyed chips: what does a tap on one say?
			var ab: UiButton = f.button("Arrivals")
			if ab != null:
				_p10("Arrivals chip in the 96 day range: off %s, barred %s, reason %s, tip %s" % [str(ab.disabled), str(ab.barred), ab.reason, ab.tooltip_text])
				var before_words: String = _gw()
				await f.tap_button(ab)
				await f.frames(6)
				await f.shot("g_grey_tap_fast")
				var hint: Control = f.label_like("kept by month only", true)
				if hint != null:
					_p10("the hint label: rect %s, covered by %s, alpha %.2f, window %s" % [str(hint.get_global_rect()), str(f.covered_by(hint)), hint.get_parent_control().modulate.a if hint.get_parent_control() != null else -1.0, str(f.visible_size())])
				await f.seconds(0.6)
				_p10("after a tap on the greyed Arrivals chip: words %s (before %s)" % [_gw(), before_words])
				await f.shot("g_grey_tap")
	for s: String in ["Cash", "Guests", "Rating"]:
		var wh2: String = await f.tap_text(s, true)
		await f.seconds(0.6)
		_p10("series '%s' (%s): %s" % [s, wh2, _gw()])
	await f.shot("g_end")
	_p10("graphs done: %d touches, in the park %d, month %d" % [f.counted, p.guests.in_park, p.clock.month_count()])


## The words of the Graphs page without the axis dates.
func _gw() -> String:
	var out: PackedStringArray = PackedStringArray()
	for t: String in f.all_label_texts():
		if not (t.length() <= 7 and (t.contains(" Y") or t.begins_with("$"))):
			out.append(t)
	return " | ".join(out).substr(0, 500)
