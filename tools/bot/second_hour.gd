# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/first_hour.gd"
## The second hour of a player, by finger (tools/bot/finger.gd, the same driver
## as first_hour.gd). A park with every ride open (the sandbox, because the
## new rides of packs D, G and I are not open in Clover Meadow; --park=clover
## plays Clover Meadow with what it has):
##
##   part "rides": five new rides of different sizes, one from each of packs A,
##   D, G and I and one tracked ride. Each one gets a queue and an exit path
##   drawn by finger, is opened, and is waited for until guests really ride it.
##   Then one is repainted, one is named, one gets a new price, and the ride
##   pages are looked through.
##   part "join": 30 tries at joining a queue to a path with a finger, from the
##   door to the path and from the path to the door, shaky, slow, by the screen
##   edge, beside a button, on a slope, at three zoom steps. The rate of joined
##   queues is printed and every miss gets a picture.
##   part "coaster": a longer coaster with a loop from the station to the closed
##   circuit, with entrance, queue and exit.
##
## The camera is left as a player has it: moved with two fingers and pinches.
## Run, one at a time, windowed:
##
##   bash tools/bot/second_hour.sh window 2400 --part=all
##
## Lines: JOIN| one try, JOINSUM| the table, RIDE| one ride, plus the FINDING|,
## STEP|, TASK| and FH| lines of first_hour.gd.

const VARIANTS: PackedStringArray = [
	"straight from the door", "shaky from the door", "shaky from the path", "wild from the door",
	"slow, three points", "start at the left or right edge", "ends beside the confirm button", "shaky from the path, again",
]
const SLOPE_KINDS: PackedStringArray = ["shaky from the door", "shaky from the path", "ends beside the confirm button", "start at the left or right edge", "wild from the door", "slow, three points"]
const PICKS: Array[Dictionary] = [
	{"pack": "A", "name": "Lily Pad Leap", "chip": "Thrill"},
	{"pack": "D", "name": "Grand Carousel", "chip": "Thrill"},
	{"pack": "G", "name": "Sky Hook", "chip": "Thrill"},
	{"pack": "I", "name": "Wishing Well Drop", "chip": "Thrill"},
]

var _part: String = "all"
var _park_kind: String = "sandbox"
var _tries: int = 30
var _ground: String = "mixed"
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _opened: Array[int] = []
var _join_rows: Array[Dictionary] = []


func _init() -> void:
	_out = "res://docs/soak/second-hour/"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			_part = arg.get_slice("=", 1)
		elif arg.begins_with("--park="):
			_park_kind = arg.get_slice("=", 1)
		elif arg.begins_with("--ground="):
			_ground = arg.get_slice("=", 1)
		elif arg.begins_with("--tries="):
			_tries = int(arg.get_slice("=", 1))
	_rng.seed = 20261224
	super()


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
	await _tap("4x")
	for part: String in ["rides", "join", "hand", "trains", "coaster", "track", "designs", "designer", "cash", "panels", "special", "resize"]:
		if _part == "all" or _part.split(",").has(part):
			match part:
				"rides":
					await _task("five new rides, queue and exit by finger", _t_rides)
					await _task("wait for riders and use the ride pages", _t_pages)
				"join":
					await _task("30 tries at joining a queue", _t_join)
				"hand":
					await _task("a coaster by hand", _t_hand)
				"trains":
					await _task("two trains and a block brake", _t_trains)
				"coaster":
					await _task("a long coaster with a loop", _t_long_coaster)
				"track":
					await _task("a tracked ride, Dragon Coaster", _t_track)
				"designs":
					await _task("the ready designs", _t_designs)
				"designer":
					await _task("Anvil Top in the Track designer", _t_designer)
				"cash":
					await _task("cash below zero", _t_cash)
				"panels":
					await _task("the panels", _t_panels)
				"special":
					await _task("today's special", _t_special)
				"resize":
					await _task("inner and cover shapes", _t_resize)
	_finish(0)


# Getting into the park ----------------------------------------------------------

func _enter_park() -> void:
	_step("enter the park (%s)" % _park_kind)
	await _dump("door_front")
	print("DOOR| front door words: ", " | ".join(f.all_label_texts()))
	await f.tap_text("Play")
	await f.seconds(1.0)
	await _dump("door_mode")
	print("DOOR| mode screen words: ", " | ".join(f.all_label_texts()))
	if _park_kind == "sandbox128":
		await f.tap_words("Sandbox")
		await f.seconds(1.0)
		await _tap("Huge 128")
		await _tap("Flat")
	elif _park_kind == "clover":
		await f.tap_words("Campaign")
		await f.seconds(1.0)
		await _dump("door_campaign")
		print("DOOR| campaign list words: ", " | ".join(f.all_label_texts()).substr(0, 1200))
		await f.tap_words("Clover Meadow", true)
	else:
		await f.tap_words("Sandbox")
		await f.seconds(1.0)
		# The default is a new random map. The ready-made meadow is the same every run.
		await _tap("Ready-made", true)
	await f.seconds(1.5)
	await _dump("park_sheet")
	print("FH| labels: ", " | ".join(f.all_label_texts()))
	if _park_screen() == null:
		await _tap("Start")
	if _park_screen() == null:
		await _tap("Play")
	await f.until(func() -> bool: return _park_screen() != null, 20.0)
	await f.seconds(2.0)
	await _dump("park_start")
	if _park_screen() != null:
		var p: Park = _park()
		print("FH| park: %d rides, %d path pieces, cash %d, camera zoom %.1f" % [p.rides.ids.size(), p.world.paths.ids.size(), p.finance.cash, _view().camera().zoom_dp])


# Small helpers --------------------------------------------------------------------

func _cam() -> CameraRig:
	return _view().camera()


func _unit() -> float:
	var c: Vector2i = Vector2i(32, 40)
	return _tile_screen(c).distance_to(_tile_screen(c + Vector2i(1, 0)))


func _free_center() -> Vector2:
	return _tools().free_view().get_center()


## A label's words anywhere in the tree, shown or not, even off the screen.
func _label_any(text: String) -> Label:
	for n: Node in f.all_nodes():
		var l: Label = n as Label
		if l != null and l.is_visible_in_tree() and l.text == text:
			return l
	return null


## The Place or New track button on the card of a named thing. The card is the
## smallest box that holds the title and one button, so another card's button
## is never taken.
func _card_button_any(title: String) -> UiButton:
	var l: Label = _label_any(title)
	if l == null:
		return null
	var up: Node = l.get_parent()
	for i: int in 8:
		if up == null:
			break
		var found: Array[UiButton] = []
		for n: Node in f.all_nodes(up):
			var b: UiButton = n as UiButton
			if b != null and b.is_visible_in_tree() and (b.label.begins_with("Place") or b.label == "New track"):
				found.append(b)
		if found.size() == 1:
			return found[0]
		if found.size() > 1:
			print("FH| card of '%s' is not one box: %d buttons in the first box that has one" % [title, found.size()])
			return null
		up = up.get_parent()
	return null


## Opens Build, picks the chip and finds the card, pushing the wheel over the list.
func _find_card(title: String, chips: PackedStringArray) -> UiButton:
	await _tap("Build")
	await f.seconds(0.4)
	if _size.y < 600:
		# The cover screen shows a sideways strip: a player types the name in the search box.
		var box: LineEdit = null
		for n: Node in f.all_nodes():
			var le: LineEdit = n as LineEdit
			if le != null and le.is_visible_in_tree():
				box = le
		if box != null:
			await f.tap(box.get_global_rect().get_center())
			await f.seconds(0.4)
			await f.type_text(title.to_lower())
			await f.seconds(0.8)
			await _dump("search_" + title.replace(" ", "_").to_lower())
			var hit: UiButton = _card_button_any(title)
			if hit != null:
				return hit
			print("FH| search for '%s' found no card" % title)
	for chip: String in chips:
		await _tap(chip)
		await f.seconds(0.5)
		for i: int in 80:
			var b: UiButton = _card_button_any(title)
			if b != null:
				return b
			await f.wheel(Vector2(960.0, 1250.0), true)
		for i: int in 80:
			await f.wheel(Vector2(960.0, 1250.0), false)
	return null


func _toast_or_strip() -> String:
	return _strip_text()


## Closes a connect card or an open card as a player would, leaving the ride as it is.
func _close_cards(open_it: bool = false) -> void:
	for i: int in 3:
		if open_it and f.button("Open it") != null:
			await _tap("Open it")
		elif f.button("Not yet") != null:
			await _tap("Not yet")
		else:
			break


func _joined(ride: Ride) -> bool:
	return RideLink.problem(_park(), ride) in ["", "exit_not_connected"]


func _both(ride: Ride) -> bool:
	return RideLink.problem(_park(), ride) == ""


func _tile_center_of(ride: Ride) -> Vector2i:
	var sum: Vector2i = Vector2i.ZERO
	for t: Vector2i in ride.tiles:
		sum += t
	if ride.tiles.is_empty():
		return ride.tile
	return Vector2i(sum.x / ride.tiles.size(), sum.y / ride.tiles.size())


func _by_id(id: int) -> Ride:
	return _park().rides.ride(id)


func _last_ride() -> Ride:
	var p: Park = _park()
	if p.rides.ids.is_empty():
		return null
	return p.rides.ride(p.rides.ids[p.rides.ids.size() - 1])


# Zoom and pan with fingers --------------------------------------------------------

func _zoom_to(target: float) -> void:
	for i: int in 5:
		var now: float = _cam().zoom_dp
		if absf(now - target) / target < 0.12:
			return
		var ratio: float = clampf(target / now, 0.4, 2.5)
		var gap: float = 360.0
		await f.pinch(_free_center(), gap, gap * ratio)
		await f.seconds(0.3)


## Moves the view with two fingers until the tile shows at the screen point.
func _put(tile: Vector2i, want: Vector2) -> bool:
	for i: int in 5:
		var at: Vector2 = _tile_screen(tile)
		var delta: Vector2 = want - at
		if delta.length() < 12.0:
			return true
		delta = delta.limit_length(minf(_free_center().x, _free_center().y) * 1.4)
		await f.pan2(_free_center(), delta)
		await f.seconds(0.3)
	return _tile_screen(tile).distance_to(want) < 24.0


## Both tiles in the free part of the screen, the pair centered.
func _frame_both(a: Vector2i, b: Vector2i) -> bool:
	var mid: Vector2 = (_tile_screen(a) + _tile_screen(b)) * 0.5
	for i: int in 4:
		var delta: Vector2 = _free_center() - mid
		if delta.length() > 20.0:
			await f.pan2(_free_center(), delta.limit_length(700.0))
			await f.seconds(0.3)
		mid = (_tile_screen(a) + _tile_screen(b)) * 0.5
	var free: Rect2 = _tools().free_view().grow(-8.0)
	return free.has_point(_tile_screen(a)) and free.has_point(_tile_screen(b))


# Placing a ride and its gates ----------------------------------------------------------

## Build, the chip, the card, a tap on the tile, Place. Returns the ride or null.
func _place(title: String, chips: PackedStringArray, spots: Array[Vector2i]) -> Ride:
	var p: Park = _park()
	var before: int = p.rides.ids.size()
	await _close_tool()
	await _clear()
	for t: Vector2i in spots:
		var go: UiButton = await _find_card(title, chips)
		if go == null:
			f.finding("High", "ui-dev", "No card for %s in the Build sheet" % title, "Chips tried: %s" % ", ".join(chips), f.last_shot)
			return null
		await _press(go)
		await f.seconds(0.6)
		await _tap_tile(t)
		await _dump("ghost_" + title.replace(" ", "_").to_lower())
		await _confirm()
		await f.seconds(0.6)
		if p.rides.ids.size() > before:
			var made: Ride = _last_ride()
			if not made.name.begins_with(title):
				f.finding("High", "ui-dev", "The Build card of %s placed %s" % [title, made.name], "The Place button of the card made another ride.", f.last_shot)
			return made
		print("FH| %s did not go to %s: %s" % [title, t, _strip_text()])
		await _close_tool()
	return null


## After Place: the card, "Draw it myself", the two gates as shown. Leaves the
## queue tool in hand with the camera at the door.
func _gates_by_finger(ride: Ride) -> bool:
	if f.button("Draw it myself") == null:
		print("FH| no connect card after placing %s" % ride.name)
		return false
	await _tap("Draw it myself")
	await f.seconds(0.6)
	return await _place_gates(ride)


## Confirms the entrance and the exit as the tool shows them, then starts the queue.
func _place_gates(ride: Ride) -> bool:
	for i: int in 4:
		var b: UiButton = _bar().confirm_button
		if b == null or not b.is_visible_in_tree():
			break
		if not (b.label.begins_with("Place entrance") or b.label.begins_with("Place exit")):
			break
		await _confirm()
		await f.seconds(0.5)
	# The card comes back after the gates. A second tap starts the queue.
	if f.button("Draw it myself") != null:
		print("FH| the connect card came back after the gates: tapping Draw it myself again")
		await _tap("Draw it myself")
		await f.seconds(0.6)
	return ride.entrance.x >= 0 and ride.exit.x >= 0


# One stroke ---------------------------------------------------------------------------

func _stroke_points(a: Vector2, b: Vector2, kind: String) -> Array:
	var unit: float = _unit()
	var dir: Vector2 = (b - a)
	var side: Vector2 = dir.orthogonal().normalized()
	var pts: Array = []
	var count: int = 14
	var amount: float = 0.0
	if kind.begins_with("shaky"):
		amount = 0.35
	elif kind.begins_with("wild"):
		amount = 0.75
	if kind.begins_with("slow"):
		return [a, a.lerp(b, 0.5), b]
	for i: int in count + 1:
		var t: float = float(i) / float(count)
		var at: Vector2 = a.lerp(b, t)
		if i > 0 and i < count:
			at += side * _rng.randf_range(-amount, amount) * unit
		elif i == 0 or i == count:
			at += Vector2(_rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.15, 0.15)) * unit if amount > 0.0 else Vector2.ZERO
		pts.append(at)
	return pts


## Draws from tile a to tile b with a finger. Returns what happened.
func _stroke(a: Vector2i, b: Vector2i, kind: String) -> void:
	var from: Vector2 = _tile_screen(a)
	var to: Vector2 = _tile_screen(b)
	var pts: Array = _stroke_points(from, to, kind)
	var legs: int = 6 if kind.begins_with("slow") else 1
	await f.drag(pts, legs)
	await f.seconds(0.7)


# The five rides -----------------------------------------------------------------------

func _spots_for(index: int) -> Array[Vector2i]:
	# East and west of the path from the gate (x 32), going up the map.
	var out: Array[Vector2i] = []
	var y: int = 56 - index * 12
	for dx: int in [9, -11, 14, -15, 18, -19]:
		out.append(Vector2i(32 + dx, y))
		out.append(Vector2i(32 + dx, y - 3))
	return out


func _t_track() -> void:
	await _tracked_ride("Dragon Coaster", 4)


func _t_rides() -> void:
	var index: int = 0
	for pick: Dictionary in PICKS:
		await _one_ride(str(pick["name"]), PackedStringArray([str(pick["chip"]), "Gentle"]), index, "pack " + str(pick["pack"]))
		index += 1


func _one_ride(title: String, chips: PackedStringArray, index: int, tag: String) -> void:
	_step("ride: %s (%s)" % [title, tag])
	f.reset_count()
	var p: Park = _park()
	var ride: Ride = await _place(title, chips, _spots_for(index))
	if ride == null:
		f.finding("High", "ui-dev", "%s could not be placed" % title, "Tried the spots beside the path. See the picture.", await f.shot("noplace_" + title.replace(" ", "_")))
		return
	await _dump("placed_" + title.replace(" ", "_").to_lower())
	var ok_gates: bool = await _gates_by_finger(ride)
	await _dump("gates_" + title.replace(" ", "_").to_lower())
	if not ok_gates:
		print("RIDE|%s|%s|gates failed" % [title, tag])
		return
	await _queue_and_exit(ride, title)
	var problem: String = RideLink.problem(p, ride)
	await _close_cards(true)
	await f.seconds(0.5)
	await _open_ride(ride)
	print("RIDE|%s|%s|touches %d|link problem '%s'|state %d" % [title, tag, f.counted, problem, ride.state])
	_opened.append(ride.id)


## Draws the queue from the door to the path, then the exit path, by finger.
func _queue_and_exit(ride: Ride, title: String) -> void:
	var p: Park = _park()
	var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
	var goal: Vector2i = _nearest_path(front)
	await _frame_both(front, goal)
	await _dump("queue_before_" + title.replace(" ", "_").to_lower())
	await _stroke(front, goal, "shaky from the door")
	await _dump("queue_after_" + title.replace(" ", "_").to_lower())
	var b: UiButton = _bar().confirm_button
	if not _joined(ride) and b != null and b.is_visible_in_tree() and not b.disabled:
		print("FH| queue not joined yet: confirm is '%s', tapping it" % b.label)
		await _confirm()
	var s: String = RideLink.problem(p, ride)
	print("FH| after the queue stroke: '%s', strip: %s" % [s, _strip_text()])
	if s == "exit_not_connected":
		var ex: Vector2i = ride.exit + World.DIRS[ride.exit_dir]
		var goal2: Vector2i = _nearest_path(ex)
		await _close_tool()
		await _tap("Paths")
		await _tap("Path")
		await _frame_both(ex, goal2)
		await _stroke(ex, goal2, "shaky from the door")
		await _dump("exit_after_" + title.replace(" ", "_").to_lower())
		var b2: UiButton = _bar().confirm_button
		if b2 != null and b2.is_visible_in_tree() and not b2.disabled:
			await _confirm()
		print("FH| after the exit stroke: '%s'" % RideLink.problem(p, ride))
		for k: int in 2:
			if RideLink.problem(p, ride) == "":
				break
			var offered: UiButton = f.button("Connect", true)
			if offered == null:
				break
			print("FH| the stroke left '%s': tapping the offered %s" % [RideLink.problem(p, ride), offered.label])
			await f.tap_button(offered)
			await f.seconds(0.8)
		print("FH| after the offered button: '%s'" % RideLink.problem(p, ride))
		if RideLink.problem(p, ride) != "":
			await _close_tool()
			await _clear()
			var anchor: Vector2i = ride.track.station_tile if ride.track != null else _tile_center_of(ride)
			await _bring(anchor)
			await f.tap(_tile_screen(anchor))
			await f.seconds(0.8)
			var page_connect: UiButton = f.button("Connect and open")
			if page_connect == null:
				page_connect = f.button("Connect", true)
			if page_connect != null:
				print("FH| the page offers '%s': tapping it" % page_connect.label)
				await f.tap_button(page_connect)
				await f.seconds(1.0)
				await _dump("page_connect")
				var sure: UiButton = null
				for n: Node in f.all_nodes(page_connect.get_tree().root):
					var bb: UiButton = n as UiButton
					if bb != null and bb.is_visible_in_tree() and bb != page_connect and bb.label.begins_with("Connect"):
						sure = bb
				if sure != null:
					print("FH| the card asks: tapping '%s'" % sure.label)
					await f.tap_button(sure)
					await f.seconds(1.2)
					await _dump("page_connect_sure")
					print("FH| strip after: %s" % _toast_or_strip())
			print("FH| after the page Connect: '%s'" % RideLink.problem(p, ride))
			await _close_panels_loose()
		if RideLink.problem(p, ride) != "":
			print("FH| DIAG %s links %s problems %s exit door %s dir %d front %s goal was %s" % [ride.name, str(p.rides.find_links(p, ride)), str(RideLink.problems(p, ride)), str(ride.exit), ride.exit_dir, str(ex), str(goal2)])
	await _close_tool()


## Taps the ride, then Open on its page (or "Open it" on a card).
func _open_ride(ride: Ride) -> void:
	if ride.state == Ride.State.OPEN:
		return
	await _close_cards(true)
	if ride.state == Ride.State.OPEN:
		return
	await _close_tool()
	var c: Vector2i = _tile_center_of(ride)
	await _bring(c)
	await f.tap(_tile_screen(c))
	await f.seconds(0.8)
	await _tap("Open")
	await f.seconds(0.6)
	await _dump("open_" + ride.name.replace(" ", "_").to_lower())
	await _clear()


# A tracked ride ------------------------------------------------------------------------

func _tracked_ride(title: String, index: int) -> void:
	_step("tracked ride: %s" % title)
	f.reset_count()
	var p: Park = _park()
	await _close_tool()
	await _clear()
	var go: UiButton = await _find_card(title, PackedStringArray(["Coasters"]))
	if go == null:
		f.finding("Medium", "ui-dev", "No card for %s on the Coasters chip" % title, "The sheet shows no such name.", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	await _tap_tile(Vector2i(46, 38))
	await _dump("station_ghost_" + title.replace(" ", "_").to_lower())
	await _ctl("build")
	await f.seconds(0.6)
	var ride: Ride = _coaster()
	if ride == null or ride.track == null:
		f.finding("High", "ui-dev", "The station of %s was not built" % title, "Place did not make a track ride.", f.last_shot)
		await _close_panels_loose()
		return
	await _lap(ride, 0)
	await _finish_track(ride, title)


## Turns right until the track points back, then asks Close circuit again and
## again (a slice each time) until the button says Test.
func _lap(ride: Ride, rise: int) -> void:
	if rise > 0:
		await _ctl("s1")
		for i: int in rise:
			if not await _build_one():
				break
		await _ctl("s0")
	await _build_one()
	await _build_one()
	await _ctl("t1")
	for i: int in 16:
		ride = _coaster()
		if ride != null and ride.track != null and Tutorial.turned_back(ride):
			break
		if not await _build_one():
			break
	await _ctl("t0")
	await _build_one()


func _context_words() -> String:
	var panel: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	if panel == null or not panel.controls.has(&"context"):
		return ""
	return (panel.controls[&"context"] as UiButton).label


func _close_rounds(limit: int) -> bool:
	for i: int in limit:
		var words: String = _context_words()
		if words == "Test":
			return true
		if not words.begins_with("Close"):
			await _build_one()
			continue
		await _ctl("context")
		await f.seconds(1.5)
		if not await _ctl("build"):
			await _dump("close_round_%d" % i)
			return false
		await f.seconds(0.6)
	return _context_words() == "Test"


func _finish_track(ride: Ride, title: String) -> void:
	var done: bool = await _close_rounds(12)
	await _dump("track_closed_" + title.replace(" ", "_").to_lower())
	print("FH| %s: circuit closed %s, context says '%s'" % [title, str(done), _context_words()])
	if not done:
		f.finding("Medium", "ui-dev", "The circuit of %s did not close in 12 rounds of Close circuit and Build" % title, "The button said '%s' at the end." % _context_words(), f.last_shot)
	await _ctl("context")
	var r: Ride = _coaster()
	await f.until(func() -> bool: return r != null and r.excitement >= 0, 200.0)
	await f.seconds(1.0)
	await _dump("track_tested_" + title.replace(" ", "_").to_lower())
	# The result card has the next step as its big button.
	for i: int in 8:
		if f.button("Place entrance and exit, connect, open") != null:
			await _tap("Place entrance and exit, connect, open")
		elif f.button("Draw it myself") != null:
			await _tap("Draw it myself")
			await f.seconds(0.6)
			await _place_gates(r)
			await _queue_and_exit(r, title)
		elif f.button("Connect and open") != null:
			await _tap("Connect and open")
		elif f.button("Connect for me") != null:
			await _tap("Connect for me")
		elif f.button("Open it") != null:
			await _tap("Open it")
		elif _bar() != null and _bar().confirm_button != null and _bar().confirm_button.is_visible_in_tree() and (_bar().confirm_button.label.begins_with("Place entrance") or _bar().confirm_button.label.begins_with("Place exit")):
			await _confirm()
		else:
			break
		await f.seconds(0.8)
		await _dump("track_next_%d" % i)
	print("RIDE|%s|track|touches %d|link problem '%s'|state %d" % [title, f.counted, RideLink.problem(_park(), r), r.state])
	await _close_panels_loose()
	if r.state == Ride.State.OPEN:
		_opened.append(r.id)


func _close_panels_loose() -> void:
	var panel: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	if panel != null and panel.controls.has(&"close") and (panel.controls[&"close"] as UiButton).is_visible_in_tree():
		await _ctl("close")
		await f.seconds(0.8)
	await _clear()


# The long coaster with a loop ---------------------------------------------------------

func _t_long_coaster() -> void:
	_step("the long coaster")
	f.reset_count()
	await _close_tool()
	await _clear()
	var go: UiButton = await _find_card("Looping Coaster", PackedStringArray(["Coasters"]))
	if go == null:
		f.finding("High", "ui-dev", "No Looping Coaster card on the Coasters chip", "", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	await _tap_tile(Vector2i(14, 40))
	await _dump("long_station_ghost")
	await _ctl("build")
	await f.seconds(0.6)
	var ride: Ride = _coaster()
	if ride == null or ride.track == null:
		f.finding("High", "ui-dev", "The looping coaster station was not built", "", f.last_shot)
		await _close_panels_loose()
		return
	# Up to the top.
	await _ctl("s1")
	for i: int in 30:
		ride = _coaster()
		if ride.track.top() - float(ride.track.station_z) >= 16.0:
			break
		if not await _build_one():
			break
	await _ctl("s0")
	await _build_one()
	await _build_one()
	await _dump("long_top")
	# Down, ending low.
	await _ctl("s-2")
	for i: int in 30:
		ride = _coaster()
		if int(ride.track.end_state(true)["z"]) <= ride.track.station_z + Tutorial.GROUND_M + 2:
			break
		if not await _build_one():
			break
	await _ctl("s0")
	await _build_one()
	await _dump("long_bottom")
	# The loop, from the Elements list.
	await _ctl("elements")
	await f.seconds(0.8)
	await _dump("long_elements")
	print("FH| elements: ", " | ".join(f.all_label_texts()))
	var loop_btn: UiButton = f.button("Loop", true)
	if loop_btn != null:
		await f.tap_button(loop_btn)
		await f.seconds(0.6)
		await _dump("long_loop_chosen")
		await _build_one()
		await _dump("long_loop_built")
	else:
		f.finding("Medium", "ui-dev", "No Loop in the Elements list of the looping coaster", "The list says: " + ", ".join(f.words_on_screen()), f.last_shot)
	await _ctl("s0")
	await _build_one()
	await _lap(_coaster(), 0)
	await _finish_track(_coaster(), "Looping Coaster")


# Joining queues, 30 tries --------------------------------------------------------------

func _t_join() -> void:
	_step("join tests")
	f.reset_count()
	await _close_tool()
	await _clear()
	var ride: Ride = await _place("Lily Pad Leap", PackedStringArray(["Thrill"]), [Vector2i(32 - 9, 56), Vector2i(32 - 9, 59), Vector2i(32 - 12, 56), Vector2i(32 + 7, 59)])
	if ride == null:
		f.finding("High", "ui-dev", "The test ride for joining could not be placed", "", f.last_shot)
		return
	if not await _gates_by_finger(ride):
		f.finding("High", "ui-dev", "The gates of the test ride were not placed", "", f.last_shot)
		return
	await _close_tool()
	await _close_cards(false)
	var hill_ride: Ride = await _setup_slope()
	print("FH| slope ride: %s" % (hill_ride.name if hill_ride != null else "none"))
	var zooms: Array[float] = [CameraRig.ZOOM_MIN * 1.5, CameraRig.ZOOM_START, CameraRig.ZOOM_START * 2.0]
	var n: int = 0
	var per_zoom: int = maxi(1, _tries / 3)
	for zi: int in zooms.size():
		for vi: int in per_zoom:
			n += 1
			var only_slope: bool = _ground == "slope"
			var slope_from: int = per_zoom - 4
			var on_slope: bool = only_slope or vi >= slope_from
			var kind: String = VARIANTS[vi % VARIANTS.size()]
			if only_slope:
				kind = SLOPE_KINDS[vi % SLOPE_KINDS.size()]
			elif on_slope:
				kind = SLOPE_KINDS[(vi - slope_from) % SLOPE_KINDS.size()]
			if on_slope:
				await _try_join(hill_ride if hill_ride != null else ride, n, zooms[zi], zi, kind, "slope" if hill_ride != null else "flat (no slope ride)")
			else:
				await _try_join(ride, n, zooms[zi], zi, kind, "flat")
	await _summary()


## A path built by finger from the park path up onto the side of a hill, and a
## second test ride on flat ground at its foot, with its gates.
func _setup_slope() -> Ride:
	await _close_tool()
	await _clear()
	var legs: Array[Vector2i] = [Vector2i(32, 52), Vector2i(42, 50), Vector2i(51, 47), Vector2i(57, 44)]
	await _tap("Paths")
	await _tap("Path")
	for i: int in legs.size() - 1:
		var from: Vector2i = legs[i] if i == 0 else _nearest_path(legs[i])
		var framed: bool = await _frame_both(from, legs[i + 1])
		await _stroke(from, legs[i + 1], "straight from the door")
		var cb: UiButton = _bar().confirm_button
		if cb != null and cb.is_visible_in_tree() and not cb.disabled:
			await _confirm()
		print("FH| spur leg %d: framed %s, nearest path to the goal %s" % [i, str(framed), str(_nearest_path(legs[i + 1]))])
	await _close_tool()
	await _dump("spur_built")
	var r: Ride = await _place("Lily Pad Leap", PackedStringArray(["Thrill"]), [Vector2i(50, 39), Vector2i(49, 36), Vector2i(52, 36), Vector2i(47, 38)])
	if r == null:
		f.finding("Medium", "ui-dev", "The test ride at the foot of the hill could not be placed", "", f.last_shot)
		return null
	if not await _gates_by_finger(r):
		return null
	await _close_tool()
	await _close_cards(false)
	return r


## A path tile on higher ground than the door front, within reach of one stroke.
func _slope_goal(front: Vector2i) -> Vector2i:
	var p: Park = _park()
	var base: float = p.world.ground_at(front.x * World.TILE + 2.0, front.y * World.TILE + 2.0)
	var best: Vector2i = Vector2i(-1, -1)
	var best_up: float = 0.0
	for id: int in p.world.paths.ids:
		var node: PathNode = p.world.paths.node(id)
		if node.kind != PathNode.KIND_PATH:
			continue
		var d: int = absi(node.tile.x - front.x) + absi(node.tile.y - front.y)
		if d < 3 or d > 14:
			continue
		var up: float = p.world.ground_at(node.tile.x * World.TILE + 2.0, node.tile.y * World.TILE + 2.0) - base
		if up >= 1.0 and up > best_up:
			best_up = up
			best = node.tile
	return best


func _door_and_path(ride: Ride) -> Array[Vector2i]:
	var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
	return [front, _nearest_path(front)]


## The ride panel's Connect, then Draw it myself: the queue tool with the camera at the door.
func _open_queue_tool(ride: Ride) -> bool:
	await _close_tool()
	await _clear()
	var c: Vector2i = _tile_center_of(ride)
	await _bring(c)
	await f.tap(_tile_screen(c))
	await f.seconds(0.8)
	var why: String = await _tap("Connect", true)
	if why != "":
		return false
	await f.seconds(0.6)
	if f.button("Draw it myself") != null:
		await _tap("Draw it myself")
		await f.seconds(0.8)
	return _bar() != null and _bar().cancel_button != null and _bar().cancel_button.is_visible_in_tree()


func _try_join(ride: Ride, n: int, zoom: float, zi: int, kind: String, ground: String) -> void:
	var p: Park = _park()
	var opened: bool = await _open_queue_tool(ride)
	var row: Dictionary = {"n": n, "zoom": roundi(zoom), "kind": kind, "ground": ground, "result": "", "shot": ""}
	if not opened:
		row["result"] = "could not open the queue tool"
		row["shot"] = await f.shot("join_%02d_no_tool" % n)
		_join_rows.append(row)
		_print_row(row)
		await _reset_join(ride)
		return
	if n == 1:
		await f.shot("tool_open_first_try")
	if _joined(ride):
		row["result"] = "skipped: already joined before the stroke"
		_join_rows.append(row)
		_print_row(row)
		await _reset_join(ride)
		return
	var pair: Array[Vector2i] = _door_and_path(ride)
	var front: Vector2i = pair[0]
	var goal: Vector2i = pair[1]
	if ground == "slope":
		goal = _slope_goal(front)
		print("FH| slope goal %s for door front %s" % [str(goal), str(front)])
		if goal.x < 0:
			row["result"] = "skipped: no path on higher ground within 14 tiles"
			_join_rows.append(row)
			_print_row(row)
			await _reset_join(ride)
			return
	await _zoom_to(zoom)
	var framed: bool = await _frame_both(front, goal)
	for k: int in 4:
		if framed:
			break
		await _zoom_to(_cam().zoom_dp * 0.75)
		framed = await _frame_both(front, goal)
	row["zoom"] = roundi(_cam().zoom_dp)
	var a: Vector2i = front
	var b: Vector2i = goal
	if kind.contains("from the path"):
		a = goal
		b = front
	if kind.begins_with("start at the left or right edge"):
		var left: bool = _tile_screen(a).x <= _tile_screen(b).x
		var y_at: float = clampf(_tile_screen(a).y, _tools().free_view().position.y + 40.0, _tools().free_view().end.y - 40.0)
		var want_x: float = 28.0 if left else f.visible_size().x - 28.0
		var other_x: float = f.visible_size().x - 28.0 if left else 28.0
		if not _bare(Vector2(want_x, y_at)) and _bare(Vector2(other_x, y_at)):
			want_x = other_x
		await _put(a, Vector2(want_x, y_at))
	elif kind.begins_with("ends beside"):
		var btn: UiButton = _bar().confirm_button
		if btn == null or not btn.is_visible_in_tree():
			btn = _bar().cancel_button
		var cb: Rect2 = btn.get_global_rect()
		await _put(b, Vector2(cb.get_center().x, cb.position.y - 30.0 * UiScale.k))
	var from_screen: Vector2 = _tile_screen(a)
	var covered: Control = f.control_at(from_screen)
	if covered != null and covered != _shell and not _bare(from_screen):
		row["result"] = "skipped: the start is under %s" % str(covered.name)
		_join_rows.append(row)
		_print_row(row)
		await _reset_join(ride)
		return
	if not framed:
		row["framed"] = false
	var hs: Array = _heights(a, b)
	row["heights"] = str(hs)
	await _stroke(a, b, kind)
	var res: String = ""
	if _joined(ride):
		res = "joined"
	else:
		var cbtn: UiButton = _bar().confirm_button
		if cbtn != null and cbtn.is_visible_in_tree() and not cbtn.disabled:
			var seen: String = cbtn.label
			await _confirm()
			res = ("joined by %s" % seen) if _joined(ride) else "miss: %s did not join (%s)" % [seen, _strip_text()]
		else:
			res = "miss: %s" % _strip_text()
	row["result"] = res
	if res != "joined" or n % 10 == 0:
		row["shot"] = await f.shot("join_%02d_%s" % [n, "ok" if res == "joined" else "miss"])
	_join_rows.append(row)
	_print_row(row)
	await _reset_join(ride)


func _heights(a: Vector2i, b: Vector2i) -> Array:
	var w: World = _park().world
	var out: Array = []
	var steps: int = maxi(absi(a.x - b.x), absi(a.y - b.y))
	for i: int in steps + 1:
		var t: Vector2 = Vector2(a).lerp(Vector2(b), float(i) / float(maxi(steps, 1)))
		out.append(snappedf(w.ground_at(t.x * World.TILE + 2.0, t.y * World.TILE + 2.0), 0.1))
	return out


func _print_row(row: Dictionary) -> void:
	print("JOIN|%d|zoom %s|%s|%s|%s|%s|%s" % [row["n"], row["zoom"], row["kind"], row["ground"], row["result"], row.get("heights", ""), row["shot"]])


## Closes a ride panel with its X, as a player does. The panel sits over the
## Undo button when the ride is on the other side of the screen.
func _close_panel() -> void:
	var x: UiButton = f.icon_button("close")
	if x != null and f.covered_by(x) == null:
		await f.tap_button(x)
		await f.seconds(0.5)


## Takes the queue away again with the Undo button until the entrance is open.
func _reset_join(ride: Ride) -> void:
	await _close_cards(false)
	await _close_tool()
	await _close_panel()
	for i: int in 8:
		if not _joined(ride):
			break
		var ok: String = await _tap("Undo")
		if ok != "":
			break
		await _close_cards(false)
	if _joined(ride):
		print("FH| reset failed: the queue is still joined after Undo")
		f.finding("Medium", "ui-dev", "Undo does not take the queue away", "After the join try the queue stayed joined after 8 taps on Undo.", await f.shot("reset_failed"))


func _summary() -> void:
	var tried: int = 0
	var joined: int = 0
	var by_confirm: int = 0
	var skipped: int = 0
	var misses: Array[Dictionary] = []
	for row: Dictionary in _join_rows:
		var r: String = str(row["result"])
		if r.begins_with("skipped") or r.begins_with("could not"):
			skipped += 1
			continue
		tried += 1
		if r == "joined":
			joined += 1
		elif r.begins_with("joined by"):
			by_confirm += 1
		else:
			misses.append(row)
	print("JOINSUM|tried %d|joined by the stroke %d|joined after a tap on the offered button %d|missed %d|skipped %d" % [tried, joined, by_confirm, misses.size(), skipped])
	for row: Dictionary in misses:
		print("JOINMISS|%d|zoom %s|%s|%s|%s" % [row["n"], row["zoom"], row["kind"], row["result"], row["shot"]])
		f.finding("High", "ui-dev", "A queue stroke did not join (try %d, %s, zoom %s)" % [row["n"], row["kind"], row["zoom"]], str(row["result"]), str(row["shot"]))


# Wait for riders and use the pages ------------------------------------------------------

func _t_pages() -> void:
	_step("wait for riders")
	f.reset_count()
	var p: Park = _park()
	await _close_tool()
	await _clear()
	await _tap("4x")
	var ids: Array[int] = _opened.duplicate()
	var got: bool = await f.until(func() -> bool:
		for id: int in ids:
			var r: Ride = p.rides.ride(id)
			if r != null and r.riders_total <= 0:
				return false
		return true, 240.0)
	for id: int in ids:
		var r: Ride = p.rides.ride(id)
		if r != null:
			print("RIDE|%s|riders %d|state %d|price %d" % [r.name, r.riders_total, r.state, r.price])
			if r.riders_total <= 0:
				f.finding("Medium", "sim-engineer", "%s had no rider after 10 minutes at 4x" % r.name, "State %d, link problem '%s'." % [r.state, RideLink.problem(p, r)], "")
	await _tap("1x")
	if ids.is_empty():
		return
	var first: Ride = p.rides.ride(ids[0])
	await _repaint(first)
	if ids.size() > 1:
		await _rename(p.rides.ride(ids[1]))
	if ids.size() > 2:
		await _price(p.rides.ride(ids[2]))
	if ids.size() > 3:
		await _pages(p.rides.ride(ids[3]))
	await _seats(p.rides.ride(ids[0]))


func _open_page(ride: Ride) -> bool:
	await _close_tool()
	await _clear()
	var c: Vector2i = _tile_center_of(ride)
	await _bring(c)
	await f.tap(_tile_screen(c))
	await f.seconds(0.8)
	return f.button("Status") != null


func _repaint(ride: Ride) -> void:
	if ride == null or not await _open_page(ride):
		f.finding("Medium", "ui-dev", "A tap on the ride did not open its page", ride.name if ride != null else "no ride", f.last_shot)
		return
	var before: PackedInt32Array = ride.paint.duplicate()
	await _tap("Look")
	await _dump("look_page")
	await _tap("Change colors")
	await _dump("picker")
	print("FH| picker: ", ", ".join(f.words_on_screen()))
	await _tap("Surprise me")
	await _dump("picker_surprise")
	await _tap("Done")
	await f.seconds(0.6)
	await _dump("repainted")
	print("FH| repaint %s: %s -> %s" % [ride.name, str(before), str(ride.paint)])
	if ride.paint == before:
		f.finding("Medium", "ui-dev", "Surprise me and Done did not repaint %s" % ride.name, "Paint stayed %s." % str(ride.paint), f.last_shot)


func _rename(ride: Ride) -> void:
	if ride == null or not await _open_page(ride):
		return
	var was: String = ride.name
	await _tap("Rename")
	await _dump("rename_sheet")
	if f.button("Suggest a name") != null:
		await _tap("Suggest a name")
	else:
		await f.type_text("Lily Pad Hop")
	await _dump("rename_suggested")
	await _tap("Done")
	await f.seconds(0.6)
	await _dump("renamed")
	print("FH| rename: '%s' -> '%s'" % [was, ride.name])
	if ride.name == was:
		f.finding("Medium", "ui-dev", "The rename sheet did not rename %s" % was, "Rename, Suggest a name, Done left the name as it was.", f.last_shot)


func _price(ride: Ride) -> void:
	if ride == null or not await _open_page(ride):
		return
	var was: int = ride.price
	await _tap("Plus")
	await _tap("Plus")
	await _dump("price_up")
	print("FH| price of %s: %d -> %d" % [ride.name, was, ride.price])
	if ride.price == was:
		f.finding("Medium", "ui-dev", "The plus button did not raise the price of %s" % ride.name, "Price stayed %d." % was, f.last_shot)


func _pages(ride: Ride) -> void:
	if ride == null or not await _open_page(ride):
		return
	for tab: String in ["Ratings", "Operation", "Upkeep", "Status"]:
		await _tap(tab)
		await _dump("page_" + tab.to_lower())
		print("FH| page %s: %s" % [tab, " | ".join(f.all_label_texts())])


# The third round (2026-12-25): by hand, trains, cash, ready designs ------------------------

## The far end of the park path from the gate, and the direction into the park.
func _anchor() -> Vector2i:
	var p: Park = _park()
	var gate: Vector2i = p.world.gate_tile
	var best: Vector2i = gate
	var best_d: int = -1
	for id: int in p.world.paths.ids:
		var n: PathNode = p.world.paths.node(id)
		if n.kind != PathNode.KIND_PATH:
			continue
		var d: int = absi(n.tile.x - gate.x) + absi(n.tile.y - gate.y)
		if d > best_d:
			best_d = d
			best = n.tile
	return best


func _inward() -> Vector2i:
	var out: Vector2i = World.DIRS[_park().world.gate_dir]
	return Vector2i(-out.x, -out.y)


func _label_starting(text: String) -> Label:
	var best: Label = null
	for n: Node in f.all_nodes():
		var l: Label = n as Label
		if l != null and l.is_visible_in_tree() and l.text.begins_with(text):
			best = l
	return best


## 1. A coaster by hand from nothing: lift, drop, turns, Close circuit, test,
## entrance, exit, queue, open. Then a piece is cut out and closed again.
func _t_hand() -> void:
	_step("a coaster by hand")
	f.reset_count()
	await _close_tool()
	await _clear()
	var go: UiButton = await _find_card("Junior Coaster", PackedStringArray(["Coasters"]))
	if go == null:
		f.finding("High", "ui-dev", "No Junior Coaster card on the Coasters chip", "", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	var a: Vector2i = _anchor()
	var spot: Vector2i = a + Vector2i(-18, -2)
	await _tap_tile(spot)
	await _dump("hand_station_ghost")
	await _ctl("build")
	await f.seconds(0.6)
	var ride: Ride = _coaster()
	if ride == null or ride.track == null:
		f.finding("High", "ui-dev", "The station of the hand built coaster was not built", "Build station did nothing at %s." % str(spot), f.last_shot)
		await _close_panels_loose()
		return
	await _do_lift()
	await _do_drop()
	await _finish_track(ride, "Junior Coaster")
	var r: Ride = _coaster()
	print("HAND| built: state %d, link '%s', excitement %d" % [r.state, RideLink.problem(_park(), r), r.excitement])
	await _cut_piece(r)


## Edit track, tap a piece, Cut out from here to..., tap a second piece, Cut out,
## then Close circuit and test again.
func _cut_piece(r: Ride) -> void:
	_step("cut a piece out")
	await _close_tool()
	await _clear()
	var c: Vector2i = _tile_center_of(r)
	await _bring(c)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(0.8)
	var edit: UiButton = f.button("Edit track")
	if edit == null:
		f.finding("Medium", "ui-dev", "No Edit track button on the ride page of the hand built coaster", "Words: " + " | ".join(f.words_on_screen()), await f.shot("no_edit_track"))
		return
	await f.tap_button(edit)
	await f.seconds(1.0)
	await _dump("edit_track_opened")
	var segs: Array[TrackSegment] = r.track.segments
	print("HAND| %d pieces" % segs.size())
	if segs.size() < 6:
		return
	var low: Array[int] = []
	for k: int in segs.size():
		var sg: TrackSegment = segs[k]
		print("HAND| piece %d %s z_in %d tile %s" % [k, sg.piece, sg.z_in, str(sg.tile_in)])
		if not sg.piece.begins_with("station") and sg.z_in - r.track.station_z <= 2 and k > 2:
			low.append(k)
	if low.size() < 3:
		print("HAND| no low pieces to cut")
		return
	var i: int = low[low.size() / 2 - 1]
	var first_ok: bool = await _tap_piece(r, i)
	await _dump("piece_tapped")
	var cut: UiButton = f.button("Cut out from here", true)
	if cut == null:
		f.finding("Medium", "ui-dev", "Tapping a piece did not offer Cut out", "Words: " + " | ".join(f.words_on_screen()), f.last_shot)
		return
	await f.tap_button(cut)
	await f.seconds(0.6)
	await _dump("cut_started")
	await _tap_piece(r, low[low.size() / 2 + 1])
	await _dump("cut_span")
	var panel_c: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	var done: UiButton = panel_c.controls[&"build"] if panel_c != null and panel_c.controls.has(&"build") else null
	if done != null:
		print("HAND| the Cut out button says '%s' (off %s)" % [done.label, str(done.disabled)])
		await f.tap_button(done)
		await f.seconds(1.0)
	await _dump("cut_done")
	print("HAND| after the cut: %d pieces, context says '%s'" % [r.track.segments.size(), _context_words()])
	var closed: bool = await _close_rounds(10)
	await _dump("cut_closed_again")
	print("HAND| closed again: %s, context '%s'" % [str(closed), _context_words()])
	if closed:
		await _ctl("context")
		await f.until(func() -> bool: return r.excitement >= 0 and r.track.test_state != TrackRide.TestState.NONE, 150.0)
	await _dump("cut_tested_again")
	await _close_panels_loose()


## While building, the Extras tray: read it, pick the block brake if it is there, build it.
func _block_brake(r: Ride) -> void:
	await _ctl("extras")
	await f.seconds(0.6)
	await _dump("extras_tray")
	print("BLOCK| tray words: ", " | ".join(f.all_label_texts()))
	var blk: UiButton = f.button("Block", true)
	if blk == null:
		f.finding("Medium", "ui-dev", "No block brake in the Extras tray of the Junior Coaster while building", "Tray words: " + " | ".join(f.all_label_texts()), f.last_shot)
		await _ctl("extras")
		return
	print("BLOCK| block button: '%s' off %s %s" % [blk.label, str(blk.disabled), blk.reason])
	await f.tap_button(blk)
	await f.seconds(0.6)
	await _dump("block_picked")
	print("BLOCK| after picking: ", " | ".join(f.all_label_texts()))
	var n0: int = r.track.segments.size()
	await _build_one()
	await _dump("block_built")
	print("BLOCK| pieces %d -> %d, strip: %s" % [n0, _coaster().track.segments.size(), _strip_text()])


## The Plus button in the row just under the Trains label.
func _more_trains(r: Ride) -> void:
	var l: Label = _label_any("Trains")
	if l == null:
		f.finding("Medium", "ui-dev", "No Trains row on the Operation tab", "Words: " + " | ".join(f.all_label_texts()), f.last_shot)
		return
	var plus: UiButton = null
	var best: float = 1.0e9
	for n: Node in f.all_nodes(l.get_tree().root):
		var bt: UiButton = n as UiButton
		if bt == null or not bt.is_visible_in_tree() or bt.tooltip_text.to_lower() != "plus":
			continue
		var dy: float = bt.get_global_rect().get_center().y - l.get_global_rect().get_center().y
		if dy > 0.0 and dy < best:
			best = dy
			plus = bt
	if plus == null:
		print("TRAINS| no plus under Trains")
		return
	await f.tap_button(plus)
	await f.seconds(0.8)
	print("TRAINS| trains now %d, plus is off %s %s" % [r.track.train_count, str(plus.disabled), plus.reason])
	await _dump("trains_two")


func _tap_piece(r: Ride, index: int) -> bool:
	var seg: TrackSegment = r.track.segments[index]
	var world_pt: Vector3 = Vector3(seg.tile_in.x * World.TILE + 2.0, float(seg.z_in) + 0.8, seg.tile_in.y * World.TILE + 2.0)
	for k: int in 4:
		var s: Vector2 = _cam().to_screen(world_pt)
		if _tools().free_view().grow(-60.0).has_point(s):
			await f.tap(s)
			await f.seconds(0.8)
			return true
		var d: Vector2 = (_free_center() - s).limit_length(600.0)
		await f.pan2(_free_center(), d)
		await f.seconds(0.3)
	return false


## 2. Two trains and a block brake, following only the words on screen.
func _t_trains() -> void:
	_step("two trains and a block brake")
	f.reset_count()
	var r: Ride = _coaster()
	if r == null or r.track == null:
		print("TRAINS| no coaster")
		return
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(0.8)
	await _tap("Operation")
	await _more_trains(r)
	await _tap("Status")
	await _dump("trains_status")
	print("TRAINS| status words: ", " | ".join(f.all_label_texts()))
	await _tap("Ratings")
	await _dump("trains_ratings")
	print("TRAINS| ratings words: ", " | ".join(f.all_label_texts()))
	var edit: UiButton = f.button("Edit track")
	if edit == null:
		await _tap("Status")
		edit = f.button("Edit track")
	if edit == null:
		f.finding("Medium", "ui-dev", "No Edit track button on the coaster page", "Words: " + " | ".join(f.words_on_screen()), await f.shot("no_edit_track_2"))
		return
	await f.tap_button(edit)
	await f.seconds(1.0)
	# 1. One straight low piece comes out and a block brake goes in its place.
	var low: Array[int] = []
	for k: int in r.track.segments.size():
		var sg: TrackSegment = r.track.segments[k]
		if sg.piece == "straight" and sg.z_in - r.track.station_z <= 1 and k > 2:
			low.append(k)
	print("TRAINS| %d pieces, %d low straights" % [r.track.segments.size(), low.size()])
	if low.is_empty():
		return
	if not await _cut_one(r, low[low.size() / 2], "short"):
		return
	await _block_run(r, 1)
	await _retest(r, "short block")
	# 2. The short block comes out and a longer one goes in.
	await _keep_building()
	var xs: UiButton = f.icon_button("close")
	if xs != null:
		await f.tap_button(xs)
		await f.seconds(0.6)
	var at: int = -1
	for k: int in r.track.segments.size():
		if r.track.segments[k].flags & TrackSegment.FLAG_BLOCK != 0:
			at = k
	print("TRAINS| block piece at %d" % at)
	if at < 0:
		return
	if not await _cut_one(r, at, "long"):
		return
	await _block_run(r, 4)
	await _retest(r, "long block")
	await _keep_building()
	await _second_train(r)
	await _close_panels_loose()


## The pass card comes late. Wait for it, let it settle, then tap Keep building.
func _keep_building() -> void:
	if not await f.until(func() -> bool: return f.button("Keep building") != null, 40.0):
		print("TRAINS| no pass card within 40 s")
		return
	await f.seconds(1.5)
	var kb: UiButton = f.button("Keep building")
	if kb != null:
		await f.tap_button(kb)
		await f.seconds(0.8)
	var leave: UiButton = f.button("Leave")
	if leave != null:
		print("TRAINS| a tap on Keep building started the ride camera")
		await f.tap_button(leave)
		await f.seconds(0.8)


## After the long block brake passes: two trains from the Operation tab, open, run, look.
func _second_train(r: Ride) -> void:
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(0.8)
	await _tap("Operation")
	await _dump("second_train_before")
	print("TRAINS| second: trains %d, words under Trains: %s" % [r.track.train_count, " | ".join(f.all_label_texts()).substr(0, 500)])
	await _more_trains(r)
	print("TRAINS| second: trains now %d" % r.track.train_count)
	await _dump("second_train_after")
	await _tap("Status")
	var tb: UiButton = f.button("Test")
	if tb != null and not tb.disabled:
		await f.tap_button(tb)
		await f.seconds(1.0)
		var ok_t: bool = await f.until(func() -> bool: return r.track.test_state != TrackRide.TestState.NONE and r.track.test_state != TrackRide.TestState.RUNNING, 240.0)
		print("TRAINS| second: test with 2 trains finished %s, state %d, why %s" % [str(ok_t), r.track.test_state, str(r.why)])
		await _dump("second_train_tested")
		await _keep_building()
	var op: UiButton = f.button("Open")
	if op != null and not op.disabled:
		await f.tap_button(op)
		await f.seconds(0.8)
	print("TRAINS| second: ride state %d" % r.state)
	await _dump("second_train_open")
	var t0: int = r.riders_total
	await _tap("4x")
	await f.seconds(100.0)
	print("TRAINS| second: state %d, riders %d -> %d, trains %d, crashed %s" % [r.state, t0, r.riders_total, r.track.train_count, str(r.state == Ride.State.CRASHED)])
	await _dump("second_train_ran")


## Tap piece i, Cut out from here to..., tap the same piece, Cut out.
func _cut_one(r: Ride, i: int, tag: String) -> bool:
	var n0: int = r.track.segments.size()
	await _tap_piece(r, i)
	var cut: UiButton = f.button("Cut out from here", true)
	if cut == null:
		f.finding("Medium", "ui-dev", "Tapping a piece did not offer Cut out (%s)" % tag, "Words: " + " | ".join(f.words_on_screen()), await f.shot("no_cut_" + tag))
		return false
	await f.tap_button(cut)
	await f.seconds(0.6)
	await _tap_piece(r, i)
	await _dump("cut_%s_span" % tag)
	var panel_c: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	var done: UiButton = panel_c.controls[&"build"]
	print("TRAINS| %s: cut button '%s' off %s, strip '%s'" % [tag, done.label, str(done.disabled), _strip_text()])
	if done.disabled:
		return false
	await f.tap_button(done)
	await f.seconds(1.0)
	await _dump("cut_%s_done" % tag)
	print("TRAINS| %s: pieces %d -> %d, context '%s', strip '%s'" % [tag, n0, r.track.segments.size(), _context_words(), _strip_text()])
	return true


## The Extras tray picks the block brake, then n pieces are built at the open end.
func _block_run(r: Ride, n: int) -> void:
	await _ctl("extras")
	await f.seconds(0.5)
	var blk: UiButton = f.button("Block", true)
	if blk == null:
		f.finding("Medium", "ui-dev", "No block brake in the Extras tray", "Words: " + " | ".join(f.all_label_texts()), f.last_shot)
		return
	if not (blk.tick or blk.active):
		await f.tap_button(blk)
		await f.seconds(0.4)
	var n0: int = r.track.segments.size()
	for i: int in n:
		await _build_one()
	await _dump("block_run_%d" % n)
	print("TRAINS| %d block pieces built: pieces %d -> %d, context '%s', strip '%s'" % [n, n0, r.track.segments.size(), _context_words(), _strip_text()])
	await _ctl("extras")
	var off: UiButton = f.button("Block", true)
	if off != null and (off.tick or off.active):
		await f.tap_button(off)


func _retest(r: Ride, tag: String) -> void:
	var closed: bool = await _close_rounds(10)
	print("TRAINS| %s: closed %s, context '%s'" % [tag, str(closed), _context_words()])
	if closed:
		await _ctl("context")
		await f.seconds(2.0)
		await f.until(func() -> bool: return r.track.test_state != TrackRide.TestState.NONE and r.track.test_state != TrackRide.TestState.RUNNING, 200.0)
	await _dump("retest_" + tag.replace(" ", "_"))
	print("TRAINS| %s: test state %d, trains %d, hard stop %.2f, why %s" % [tag, r.track.test_state, r.track.train_count, r.track.hard_stop_g, str(r.why)])
	print("TRAINS| %s: words: %s" % [tag, " | ".join(f.all_label_texts())])


## 4. Cash below zero: spend it, wait, then the chip, the card and each way out.
func _t_cash() -> void:
	_step("cash below zero")
	f.reset_count()
	var p: Park = _park()
	print("CASH| money enabled %s, cash %d, max loan %d" % [str(p.finance.enabled), p.finance.cash, p.finance.max_loan])
	var n: int = 0
	if _park_kind == "sandbox128":
		for k: int in 4:
			await _design("Anvil Top", true)
			n += 1
	while _park_kind != "sandbox128" and p.finance.cash > 9000_00 and n < 8:
		var grid: Array[Vector2i] = []
		var a: Vector2i = _anchor()
		var inward: Vector2i = _inward()
		var side: Vector2i = Vector2i(-inward.y, inward.x)
		for k: int in 12:
			grid.append(a + inward * (10 + ((k + n * 3) / 3) * 12) + side * (((k + n * 3) % 3 - 1) * 15))
		var ride: Ride = await _place("Wishing Well Drop", PackedStringArray(["Thrill"]), grid)
		if ride == null:
			break
		await _close_cards(false)
		n += 1
	await _close_tool()
	await _clear()
	print("CASH| after buying %d rides: cash %d" % [n, p.finance.cash])
	var hud: UiHud = _park_screen().get("hud") as UiHud
	await f.tap_button(hud.guests_button)
	await f.seconds(0.8)
	await _tap("Staff")
	for k: int in 7:
		await _tap("Handyman")
		await _tap("Mechanic")
	await _dump("cash_staff_hired")
	print("CASH| staff now %d, cash %d" % [p.staff.ids.size(), p.finance.cash])
	await _clear()
	await _tap("Back")
	await _tap("4x")
	var neg: bool = await f.until(func() -> bool: return p.finance.cash < 0, 600.0)
	print("CASH| below zero: %s, cash %d" % [str(neg), p.finance.cash])
	await _dump("cash_negative")
	if not neg:
		f.finding("Low", "qa", "Cash did not go below zero in 10 minutes at 4x", "Cash %d." % p.finance.cash, f.last_shot)
		return
	await _tap("1x")
	var chip: UiButton = f.button("warn")
	print("CASH| chip: ", chip.label if chip != null else "none")
	if chip == null:
		f.finding("Medium", "ui-dev", "Below zero and no chip on screen", "Words: " + " | ".join(f.words_on_screen()), f.last_shot)
		return
	var round_n: int = 0
	while round_n < 4:
		chip = f.button("warn")
		if chip == null:
			break
		await f.tap_button(chip)
		await f.seconds(0.6)
		await _dump("cash_card_%d" % round_n)
		print("CASH| card words: ", " | ".join(f.all_label_texts()))
		var steps: Array[Dictionary] = UiCashWatch.steps(p)
		if round_n >= steps.size():
			await _close_cash_card()
			break
		var want: String = str(steps[round_n]["text"])
		var b: UiButton = f.button(want.substr(0, 14), true)
		if b == null:
			print("CASH| no button for step '%s'" % want)
			f.finding("Medium", "ui-dev", "A way out on the cash card has no button", want, f.last_shot)
			await _close_cash_card()
			round_n += 1
			continue
		await f.tap_button(b)
		await f.seconds(1.0)
		await _dump("cash_step_%d" % round_n)
		print("CASH| step %d tapped '%s' -> words: %s" % [round_n, want, " | ".join(f.all_label_texts())])
		await _clear()
		await _tap("Back")
		round_n += 1


func _close_cash_card() -> void:
	for t: String in ["Close", "Back", "Not now", "OK"]:
		if f.button(t) != null:
			await _tap(t)
			return
	var x: UiButton = f.icon_button("close")
	if x != null:
		await f.tap_button(x)


## 5. The ready designs placed and opened, then Anvil Top in the Track designer.
func _t_designs() -> void:
	_step("ready designs")
	f.reset_count()
	for title: String in ["Anvil Top", "Rusty Pick Run"]:
		await _design(title)


func _design(title: String, place_only: bool = false) -> void:
	await _close_tool()
	await _clear()
	var p: Park = _park()
	var before: int = p.rides.ids.size()
	var a: Vector2i = _anchor()
	var inward: Vector2i = _inward()
	var side: Vector2i = Vector2i(-inward.y, inward.x)
	var spots: Array[Vector2i] = []
	for dist: int in [14, 30, 46]:
		for off: int in [0, 22, -22]:
			spots.append(a + inward * dist + side * off)
	for spot: Vector2i in spots:
		await _tap("Build")
		await f.seconds(0.4)
		await _tap("Designs")
		await f.seconds(0.6)
		var btn: UiButton = null
		var l: Label = _label_starting(title)
		if l != null:
			var up: Node = l.get_parent()
			for i: int in 8:
				if up == null:
					break
				var found: Array[UiButton] = []
				for n: Node in f.all_nodes(up):
					var b: UiButton = n as UiButton
					if b != null and b.is_visible_in_tree() and b.label == "Place":
						found.append(b)
				if found.size() == 1:
					btn = found[0]
					break
				up = up.get_parent()
		if btn == null:
			f.finding("High", "ui-dev", "No Place button for %s on the Designs chip" % title, "Words: " + " | ".join(f.all_label_texts()), await f.shot("no_design_" + title.replace(" ", "_")))
			await _close_tool()
			return
		if btn.disabled:
			f.finding("Medium", "ui-dev", "The Place button of %s is off" % title, "Reason: %s" % btn.reason, await f.shot("design_off_" + title.replace(" ", "_")))
			await _clear()
			return
		await _press(btn)
		await f.seconds(0.8)
		await _bring(spot)
		await _tap_tile(spot)
		await _dump("design_ghost_" + title.replace(" ", "_").to_lower())
		var cb: UiButton = _bar().confirm_button
		print("DESIGN| %s at %s: confirm says '%s' %s, strip: %s" % [title, str(spot), cb.label if cb != null else "none", "off" if cb != null and cb.disabled else "on", _strip_text()])
		if cb != null and cb.is_visible_in_tree() and not cb.disabled:
			await _confirm()
		await f.seconds(0.8)
		if p.rides.ids.size() > before:
			break
		await _close_tool()
		await _clear()
	if p.rides.ids.size() <= before:
		f.finding("High", "ui-dev", "%s could not be placed anywhere I tried" % title, "9 spots in a ring round the park path.", await f.shot("design_noplace_" + title.replace(" ", "_")))
		return
	var r: Ride = _last_ride()
	await _dump("design_placed_" + title.replace(" ", "_").to_lower())
	print("DESIGN| %s placed as '%s', cost so far, cash %d" % [title, r.name, p.finance.cash])
	if place_only:
		await _close_panels_loose()
		await _close_tool()
		await _clear()
		return
	for i: int in 6:
		var which: UiButton = null
		for t: String in ["Connect and open", "Connect for me", "Open it"]:
			var all: Array[UiButton] = f.buttons_like(t)
			for cand: UiButton in all:
				if f.covered_by(cand) == null:
					which = cand
			if which != null:
				break
		if which == null:
			break
		print("DESIGN| tapping '%s'" % which.label)
		await f.tap_button(which)
		await f.seconds(1.2)
		await _dump("design_next_%d" % i)
	if r.state != Ride.State.OPEN and r.track != null:
		var test_b: UiButton = f.button("Test")
		if test_b != null:
			print("DESIGN| test button off %s %s" % [str(test_b.disabled), test_b.reason])
			await f.tap_button(test_b)
			await f.seconds(2.0)
			await f.until(func() -> bool: return r.track.test_state != TrackRide.TestState.NONE and r.track.test_state != TrackRide.TestState.RUNNING, 240.0)
			await _dump("design_tested_" + title.replace(" ", "_").to_lower())
			print("DESIGN| %s tested: state %d, words: %s" % [title, r.track.test_state, " | ".join(f.all_label_texts())])
	print("DESIGN| %s: link '%s', state %d, words: %s" % [r.name, RideLink.problem(p, r), r.state, " | ".join(f.all_label_texts())])
	await _open_ride(r)
	print("DESIGN| %s after open: state %d" % [r.name, r.state])
	_opened.append(r.id)
	await _close_tool()
	await _clear()


func _t_designer() -> void:
	_step("Track designer: Anvil Top")
	f.reset_count()
	await _leave_to_front()
	await f.seconds(1.0)
	await f.tap_text("Play")
	await f.seconds(1.0)
	var why: String = await f.tap_words("Track designer")
	print("DESIGNER| tap on the Track designer card: '%s'" % why)
	await f.seconds(1.5)
	await _dump("designer_page")
	print("DESIGNER| page words: ", " | ".join(f.all_label_texts()))
	var l: Label = _label_starting("Anvil Top")
	if l == null:
		f.finding("High", "ui-dev", "Anvil Top is not on the Track designer page", "Words: " + " | ".join(f.all_label_texts()), f.last_shot)
		return
	var edit: UiButton = null
	var up: Node = l.get_parent()
	for i: int in 8:
		if up == null:
			break
		var found: Array[UiButton] = []
		for n: Node in f.all_nodes(up):
			var b: UiButton = n as UiButton
			if b != null and b.is_visible_in_tree() and b.label == "Edit":
				found.append(b)
		if found.size() == 1:
			edit = found[0]
			break
		up = up.get_parent()
	if edit == null:
		f.finding("Medium", "ui-dev", "No Edit button beside Anvil Top in the Track designer", "Words: " + " | ".join(f.all_label_texts()), f.last_shot)
		return
	await f.tap_button(edit)
	await f.seconds(3.0)
	await _dump("designer_open")
	print("DESIGNER| editor words: ", " | ".join(f.all_label_texts()))
	var t0: int = Time.get_ticks_msec()
	await f.seconds(4.0)
	await _dump("designer_open_4s")


## The seats camera: Ride it, a few seconds on board, and the way back.
func _seats(ride: Ride) -> void:
	if ride == null or not await _open_page(ride):
		return
	var b: UiButton = f.button("Ride it")
	if b == null:
		f.finding("Low", "ui-dev", "No Ride it button on the page of %s" % ride.name, "Words: " + " | ".join(f.words_on_screen()), f.last_shot)
		return
	await f.tap_button(b)
	await f.seconds(6.0)
	await _dump("seats_camera")
	print("SEATS| %s riding %s, words: %s" % [ride.name, str(_view().is_riding()), " | ".join(f.all_label_texts())])
	if f.button("Next seat") != null:
		await _tap("Next seat")
		await f.seconds(3.0)
		await _dump("seats_next")
	for i: int in 3:
		if not _view().is_riding():
			break
		var x: UiButton = f.button("Leave")
		if x == null:
			x = f.icon_button("close")
		if x == null:
			x = f.button("Back")
		if x == null:
			x = f.button("Exit", true)
		if x == null:
			break
		await f.tap_button(x)
		await f.seconds(1.5)
	print("SEATS| after the way back, riding %s" % str(_view().is_riding()))
	await _dump("seats_back")
	if _view().is_riding():
		f.finding("High", "ui-dev", "Could not leave the seats camera", "Words: " + " | ".join(f.words_on_screen()), f.last_shot)


# The fourth round: the inner screen, the panels, the shapes ------------------------

const COVER_SIZE: Vector2i = Vector2i(1088, 425)
const INNER_SIZE: Vector2i = Vector2i(1088, 906)
## Logical pixels per dp: inner 2.316 (829 x 690 dp), cover 3.136 (881 x 344 dp): 2.625 px per dp, logical height 1080 on the wide shape.
const INNER_K: float = 2.316
const COVER_K: float = 3.136
const BIG_PANELS: PackedStringArray = ["UiRidePanel", "UiStallPanel", "UiGuestPanel", "UiStaffPanel", "UiPathPanel", "UiTrackPanel", "UiSettingsPanel", "UiInfoPanel", "UiSceneryPanel", "UiManageScreen"]
var _more_seen: Dictionary = {}


## Every shot is also checked for controls off the screen, words cut off, buttons in the hinge band and the size of the big panels.
func _dump(tag: String) -> void:
	await super(tag)
	_audit_more(tag, f.last_shot)


func _under_scroll(c: Control) -> bool:
	var up: Node = c.get_parent()
	while up != null:
		if up is ScrollContainer:
			return true
		up = up.get_parent()
	return false


func _audit_more(tag: String, shot_file: String) -> void:
	var vis: Vector2 = f.visible_size()
	var band: Vector2 = UiScale.hinge_band(vis.y / UiScale.k) * UiScale.k
	var has_band: bool = UiScale.has_hinge_band(vis / UiScale.k)
	var off: PackedStringArray = PackedStringArray()
	var cut: PackedStringArray = PackedStringArray()
	var hinge: PackedStringArray = PackedStringArray()
	for n: Node in f.all_nodes():
		var c: Control = n as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var r: Rect2 = c.get_global_rect()
		if r.size.x < 2.0 or r.size.y < 2.0:
			continue
		var b: UiButton = c as UiButton
		if b != null and b.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			var name_text: String = b.label if b.label != "" else (b.tooltip_text if b.tooltip_text != "" else String(b.icon))
			if not _under_scroll(b) and (r.position.x < -2.0 or r.position.y < -2.0 or r.end.x > vis.x + 2.0 or r.end.y > vis.y + 2.0):
				var k1: String = "off:%s:%s" % [tag.get_slice("_", 0), name_text]
				if not _more_seen.has(k1):
					_more_seen[k1] = true
					off.append("'%s' at %s of %s" % [name_text, r, vis])
			if has_band and not _under_scroll(b) and r.position.y < band.y and r.end.y > band.x and r.size.y < vis.y * 0.3:
				var k3: String = "hinge:%s" % name_text
				if not _more_seen.has(k3):
					_more_seen[k3] = true
					hinge.append("'%s' y %.0f to %.0f dp, band %.0f to %.0f dp" % [name_text, r.position.y / UiScale.k, r.end.y / UiScale.k, band.x / UiScale.k, band.y / UiScale.k])
		var l: Label = c as Label
		if l != null and l.text != "" and not _under_scroll(l) and r.position.y >= -2.0 and r.end.y <= vis.y + 2.0:
			var font: Font = l.get_theme_font("font")
			var fs: int = l.get_theme_font_size("font_size")
			var wide: float = font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
			var clipped: bool = false
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				clipped = wide > r.size.x + 3.0 and (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING)
			else:
				clipped = l.get_line_count() > l.get_visible_line_count() and l.get_visible_line_count() > 0
			if clipped:
				var k2: String = "cut:%s:%s" % [tag.get_slice("_", 0), l.text.substr(0, 30)]
				if not _more_seen.has(k2):
					_more_seen[k2] = true
					cut.append("'%s' (%.0f px wide in a %.0f px box)" % [l.text.substr(0, 60), wide, r.size.x])
	if not off.is_empty():
		f.finding("High", "ui-dev", "Controls off the screen (%s)" % tag, "; ".join(off), shot_file)
	if not cut.is_empty():
		f.finding("Medium", "ui-dev", "Words cut off (%s)" % tag, "; ".join(cut), shot_file)
	if not hinge.is_empty():
		f.finding("Low", "ui-dev", "Buttons in the hinge band (%s)" % tag, "; ".join(hinge), shot_file)
	for cls: String in BIG_PANELS:
		var pc: Control = _node_of(cls)
		if pc != null:
			var rr: Rect2 = pc.get_global_rect()
			print("PANEL| %s | %s | %.0f x %.0f dp at %.0f, %.0f dp | screen %.0f x %.0f dp" % [tag, cls, rr.size.x / UiScale.k, rr.size.y / UiScale.k, rr.position.x / UiScale.k, rr.position.y / UiScale.k, vis.x / UiScale.k, vis.y / UiScale.k])


func _node_of(cls: String) -> Control:
	for n: Node in f.all_nodes():
		var sc: Script = n.get_script() as Script
		if sc != null and sc.get_global_name() == cls:
			var c: Control = n as Control
			if c != null and c.is_visible_in_tree() and c.get_global_rect().size.x > 4.0:
				return c
	return null


func _in_view(c: Control) -> bool:
	if c == null or not c.is_visible_in_tree():
		return false
	var r: Rect2 = c.get_global_rect()
	var v: Vector2 = f.visible_size()
	return r.position.x >= -2.0 and r.position.y >= -2.0 and r.end.x <= v.x + 2.0 and r.end.y <= v.y + 2.0


func _open_stall(s: Stall) -> bool:
	await _close_tool()
	await _clear()
	await _bring(s.tile)
	await f.tap(_tile_screen(s.tile))
	await f.seconds(0.9)
	return _node_of("UiStallPanel") != null


# Panels ------------------------------------------------------------------------------

func _t_panels() -> void:
	_step("the panels")
	f.reset_count()
	var p: Park = _park()
	await _close_tool()
	await _clear()
	if p.stalls.ids.is_empty():
		await _t_stall()
	if not p.stalls.ids.is_empty():
		var s: Stall = p.stalls.stall(p.stalls.ids[0])
		if await _open_stall(s):
			await _dump("panel_stall")
			print("PANELS| stall words: ", " | ".join(f.all_label_texts()))
			for i: int in 3:
				await f.wheel(Vector2(300.0, 900.0), true)
			await _dump("panel_stall_low")
			for tab_name: String in ["Extras", "Look"]:
				if await _tap(tab_name) == "":
					await _dump("panel_stall_" + tab_name.to_lower())
					print("PANELS| stall %s words: %s" % [tab_name, " | ".join(f.all_label_texts()).substr(0, 800)])
		else:
			f.finding("Medium", "ui-dev", "Tapping the stall opened no stall panel", "Tile %s." % str(s.tile), f.last_shot)
		await _clear()
	await _tap_a_guest()
	await _dump("panel_guest")
	print("PANELS| guest words: ", " | ".join(f.all_label_texts()))
	for i: int in 3:
		await f.wheel(Vector2(300.0, 900.0), true)
	await _dump("panel_guest_low")
	await _clear()
	var hud: UiHud = _park_screen().get("hud") as UiHud
	await f.tap_button(hud.guests_button)
	await f.seconds(0.8)
	await _dump("panel_manage")
	print("PANELS| manage words: ", " | ".join(f.all_label_texts()))
	for tab: String in ["Staff", "Finance", "Research", "Rides", "Goal", "Marketing", "Rating"]:
		if f.button("Staff") == null:
			await f.tap_button(hud.guests_button)
			await f.seconds(0.8)
		var why: String = await _tap(tab)
		if why != "":
			print("PANELS| no tab %s: %s" % [tab, why])
			continue
		await _dump("panel_tab_" + tab.to_lower())
		if tab == "Staff":
			await _tap("Handyman")
			await _tap("Mechanic")
			await _staff_card()
		for i: int in 2:
			await f.wheel(Vector2(960.0, 1000.0), true)
		await _dump("panel_tab_%s_low" % tab.to_lower())
		for i: int in 8:
			await f.wheel(Vector2(960.0, 1000.0), false)
	await _tap("Back")
	await _close_tool()
	await _tap("Menu")
	await _dump("panel_menu")
	print("PANELS| menu words: ", " | ".join(f.all_label_texts()))
	var sw: String = await _tap("Settings")
	if sw == "":
		await _dump("panel_settings")
		print("PANELS| settings words: ", " | ".join(f.all_label_texts()).substr(0, 1500))
		for i: int in 4:
			await f.wheel(Vector2(960.0, 1000.0), true)
		await _dump("panel_settings_low")
		await _tap("Done")
	await _tap("Resume")
	await _clear()


## Taps the first name in the staff list: the staff panel with duties, zone and training.
func _staff_card() -> void:
	var head: Label = _label_starting("Your staff")
	if head == null:
		return
	var best: UiButton = null
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b == null or not b.is_visible_in_tree() or b.label == "" or b.label in ["Handyman", "Mechanic", "Guard", "Entertainer", "Back"]:
			continue
		var r: Rect2 = b.get_global_rect()
		if r.position.y > head.get_global_rect().end.y and r.size.y > 40.0 and (best == null or r.position.y < best.get_global_rect().position.y):
			best = b
	if best == null:
		print("PANELS| no staff row to tap")
		return
	await f.tap_button(best)
	await f.seconds(0.9)
	await _dump("panel_staff_member")
	print("PANELS| staff member words: ", " | ".join(f.all_label_texts()).substr(0, 900))
	var staff_panel: Control = _node_of("UiStaffPanel")
	if staff_panel != null:
		for n2: Node in f.all_nodes(staff_panel):
			var cb2: UiButton = n2 as UiButton
			if cb2 != null and cb2.is_visible_in_tree() and cb2.icon == &"close":
				await f.tap_button(cb2)
				await f.seconds(0.6)
				break


# Today's special -----------------------------------------------------------------------

func _t_special() -> void:
	_step("today's special")
	f.reset_count()
	var p: Park = _park()
	await _close_tool()
	await _clear()
	if p.stalls.ids.is_empty():
		await _t_stall()
	if p.stalls.ids.is_empty():
		f.finding("High", "ui-dev", "No stall could be placed for the special", "", f.last_shot)
		return
	var s: Stall = p.stalls.stall(p.stalls.ids[0])
	print("SPECIAL| stall %s %s at %s, month %d, can be special %s" % [s.name, s.def.id, str(s.tile), UiFeatureGate.month_number(p), str(StallStore.can_be_special(s))])
	await _open_stall(s)
	await _tap("Extras")
	await _dump("special_early")
	print("SPECIAL| early (Extras tab): special button %s, words: %s" % [str(f.button("special", true) != null), " | ".join(f.all_label_texts()).substr(0, 900)])
	await _clear()
	await _bring(s.tile)
	await _zoom_to(minf(_cam().zoom_dp * 3.5, 600.0))
	await _put(s.tile, _free_center())
	await _dump("special_stall_before")
	await _zoom_to(_cam().zoom_dp / 2.0)
	await _tap("4x")
	var ok: bool = await f.until(func() -> bool: return UiFeatureGate.shows(p, "special"), 1200.0)
	print("SPECIAL| gate open %s, month %d" % [str(ok), UiFeatureGate.month_number(p)])
	await _tap("1x")
	await f.seconds(1.0)
	await _close_cards(false)
	await _open_stall(s)
	await _tap("Extras")
	var b: UiButton = f.button("today's special", true)
	if b == null:
		f.finding("High", "ui-dev", "No special button in month %d" % UiFeatureGate.month_number(p), "Words: " + " | ".join(f.all_label_texts()).substr(0, 600), await f.shot("special_no_button"))
		return
	await _dump("special_panel")
	print("SPECIAL| Extras words: %s" % " | ".join(f.all_label_texts()).substr(0, 1400))
	print("SPECIAL| button '%s' off %s %s" % [b.label, str(b.disabled), b.reason])
	await f.tap_button(b)
	await f.seconds(0.8)
	await _dump("special_after_tap")
	print("SPECIAL| after tap: is special %s, strip: %s, words: %s" % [str(p.stalls.is_special(s)), _toast_or_strip(), " | ".join(f.all_label_texts()).substr(0, 900)])
	var end_b: UiButton = f.button("End the special")
	if end_b != null:
		print("SPECIAL| End button off %s, reason '%s'" % [str(end_b.disabled), end_b.reason])
		await f.tap_button(end_b)
		await f.seconds(0.6)
		print("SPECIAL| tap on End: strip/toast '%s', still special %s" % [_toast_or_strip(), str(p.stalls.is_special(s))])
		await _dump("special_end_tapped")
	await _clear()
	await _bring(s.tile)
	await _zoom_to(minf(_cam().zoom_dp * 3.5, 600.0))
	await _put(s.tile, _free_center())
	await f.seconds(1.0)
	await _dump("special_chalkboard")
	await _zoom_to(_cam().zoom_dp / 2.0)


# The shapes of the Fold ---------------------------------------------------------------

func _shape(cover: bool) -> void:
	UiScale.density_override = COVER_K if cover else INNER_K
	root.size = COVER_SIZE if cover else INNER_SIZE
	await f.seconds(1.5)
	print("RESIZE| now %s: window %s (os %s), logical %s, k %.3f, dp %.0f x %.0f" % ["cover" if cover else "inner", root.size, DisplayServer.window_get_size(), f.visible_size(), UiScale.k, f.visible_size().x / UiScale.k, f.visible_size().y / UiScale.k])


func _t_resize() -> void:
	_step("inner and cover shapes")
	f.reset_count()
	var p: Park = _park()
	await _close_tool()
	await _clear()
	var ride: Ride = null
	for id: int in _opened:
		var cand: Ride = _by_id(id)
		if cand != null and cand.state == Ride.State.OPEN and not cand.is_tracked():
			ride = cand
	if ride == null:
		ride = _last_ride()
	print("RESIZE| ride used: %s state %d" % [ride.name if ride != null else "none", ride.state if ride != null else -1])
	# b. in the middle of a path stroke
	await _close_tool()
	await _clear()
	var before: int = p.world.paths.ids.size()
	await _tap("Paths")
	await f.seconds(0.6)
	await _dump("shape_b_menu")
	await _tap("Path")
	await f.seconds(0.6)
	await _dump("shape_b_tool")
	var a: Vector2i = Vector2i(11, 40)
	await _bring(Vector2i(15, 40))
	var tiles: Array[Vector2i] = []
	for k: int in range(1, 9):
		tiles.append(a + Vector2i(k, 0))
	var prev: Vector2 = _tile_screen(a)
	f._touch(f.px(prev), true)
	await f.frames(2)
	for k: int in 4:
		var to: Vector2 = _tile_screen(tiles[k])
		f._move(f.px(prev), f.px(to))
		prev = to
		await f.frames(3)
	await _dump("shape_b_half_inner")
	await _shape(true)
	print("RESIZE| b. cover, finger still down: tool bar %s, paths %d" % [str(_bar() != null), p.world.paths.ids.size()])
	await _dump("shape_b_cover")
	var at_k: int = 4
	for k: int in range(4, 8):
		var to2: Vector2 = _tile_screen(tiles[k])
		if not f.visible_size().x > to2.x or to2.y < 0.0 or to2.y > f.visible_size().y:
			break
		f._move(f.px(prev), f.px(to2))
		prev = to2
		at_k = k
		await f.frames(3)
	f._touch(f.px(prev), false)
	await f.seconds(0.8)
	await _dump("shape_b_released_cover")
	await _shape(false)
	await _dump("shape_b_back")
	var cb: UiButton = _bar().confirm_button if _bar() != null else null
	print("RESIZE| b. back inner: confirm %s, strip %s, paths %d (was %d)" % [cb.label if cb != null and cb.is_visible_in_tree() else "none", _strip_text() if _park_screen() != null else "", p.world.paths.ids.size(), before])
	if cb != null and cb.is_visible_in_tree() and not cb.disabled:
		await _confirm()
	await f.seconds(0.8)
	print("RESIZE| b. after confirm: paths %d (was %d), stroke reached tile %d of 8" % [p.world.paths.ids.size(), before, at_k + 1])
	if p.world.paths.ids.size() <= before:
		f.finding("High", "ui-dev", "A path stroke lost when the window changed shape in the middle of it", "Paths %d before, %d after." % [before, p.world.paths.ids.size()], await f.shot("shape_b_lost"))
	await _close_tool()
	await _clear()
	# d. the ride camera
	if ride != null and await _open_page(ride):
		var go: UiButton = f.button("Ride it")
		if go != null:
			await f.tap_button(go)
			await f.seconds(4.0)
			await _dump("shape_d_inner")
			await _shape(true)
			print("RESIZE| d. cover: riding %s, Leave %s in view %s, words: %s" % [str(_view().is_riding()), str(f.button("Leave") != null), str(_in_view(f.button("Leave"))), " | ".join(f.all_label_texts()).substr(0, 300)])
			await _dump("shape_d_cover")
			if not _view().is_riding() or not _in_view(f.button("Leave")):
				f.finding("High", "ui-dev", "The ride camera lost its way out after the window turned to the cover shape", "Riding %s." % str(_view().is_riding()), f.last_shot)
			await _shape(false)
			print("RESIZE| d. inner again: riding %s, Leave in view %s" % [str(_view().is_riding()), str(_in_view(f.button("Leave")))])
			await _dump("shape_d_back")
			var lv: UiButton = f.button("Leave")
			if lv != null:
				await f.tap_button(lv)
				await f.seconds(1.5)
			print("RESIZE| d. after Leave: riding %s" % str(_view().is_riding()))
			if _view().is_riding():
				f.finding("High", "ui-dev", "Stuck in the ride camera after turning the window and back", "", f.last_shot)
		await _clear()
	# c. a half built track
	await _close_tool()
	await _clear()
	var go2: UiButton = await _find_card("Junior Coaster", PackedStringArray(["Coasters"]))
	if go2 == null:
		print("RESIZE| c. no Junior Coaster card")
		await _resize_a(ride)
		return
	await _press(go2)
	await f.seconds(0.8)
	var spot: Vector2i = _anchor() + Vector2i(-18, -2)
	await _tap_tile(spot)
	await _ctl("build")
	await f.seconds(0.6)
	var cr: Ride = _coaster()
	if cr == null or cr.track == null:
		print("RESIZE| c. station not built")
		await _resize_a(ride)
		return
	await _do_lift()
	var n0: int = cr.track.segments.size()
	print("RESIZE| c. half built: %d pieces" % n0)
	await _dump("shape_c_inner")
	await _shape(true)
	var tp: Control = _node_of("UiTrackPanel")
	print("RESIZE| c. cover: track panel %s in view %s, pieces %d" % [str(tp != null), str(_in_view(tp)), cr.track.segments.size()])
	await _dump("shape_c_cover")
	var off_c: PackedStringArray = PackedStringArray()
	var panel_c: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	if panel_c != null:
		for key: StringName in panel_c.controls:
			var cbn: UiButton = panel_c.controls[key]
			if cbn != null and cbn.is_visible_in_tree() and not _in_view(cbn):
				off_c.append(String(key))
	print("RESIZE| c. cover: track controls off the screen: %s" % str(off_c))
	if not off_c.is_empty():
		f.finding("High", "ui-dev", "Track builder controls off the screen in the cover shape", "Off: %s." % ", ".join(off_c), f.last_shot)
	var built: bool = await _build_one()
	print("RESIZE| c. cover: Build tapped %s, pieces %d" % [str(built), cr.track.segments.size()])
	await _shape(false)
	await _dump("shape_c_back")
	print("RESIZE| c. inner again: pieces %d (was %d), track panel in view %s, context '%s'" % [cr.track.segments.size(), n0, str(_in_view(_node_of("UiTrackPanel"))), _context_words()])
	built = await _build_one()
	print("RESIZE| c. inner: Build tapped %s, pieces %d" % [str(built), cr.track.segments.size()])
	if cr.track.segments.size() < n0:
		f.finding("High", "ui-dev", "Track pieces lost when the window changed shape", "Pieces %d before, %d after." % [n0, cr.track.segments.size()], f.last_shot)
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	await _resize_a(ride)


func _resize_a(ride: Ride) -> void:
	# a. a panel open
	if ride != null and await _open_page(ride):
		await _dump("shape_a_inner")
		await _shape(true)
		var pan: Control = _node_of("UiRidePanel")
		print("RESIZE| a. cover: ride panel %s, in view %s" % [str(pan != null), str(_in_view(pan))])
		await _dump("shape_a_cover")
		if pan == null or not _in_view(pan):
			f.finding("High", "ui-dev", "The ride panel is lost or off the screen after the window turned to the cover shape", "Panel %s." % (str(pan.get_global_rect()) if pan != null else "gone"), f.last_shot)
		var x: UiButton = f.icon_button("close")
		print("RESIZE| a. cover: close button %s in view %s" % [str(x != null), str(_in_view(x))])
		await _shape(false)
		pan = _node_of("UiRidePanel")
		print("RESIZE| a. inner again: ride panel %s, in view %s" % [str(pan != null), str(_in_view(pan))])
		await _dump("shape_a_back")
		if pan == null or not _in_view(pan):
			f.finding("High", "ui-dev", "The ride panel is lost or off the screen after the window came back to the inner shape", "", f.last_shot)
		await _clear()
