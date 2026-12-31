# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/tools/finger_house.gd"
## Moving a ride with real touches (UX 5.11), on the real park screen of the
## sandbox map, at each device's size and at 100% and 150% text.
## 1. The longest built-in coaster's ghost dragged a tile a frame: the frame
##    times while it drags, and pictures at a place that fits and one that
##    does not.
## 2. Half a coaster: Extras, Move, a drag, Move; back in the builder, Finish
##    it for me, gates, Connect for me, the test, Open; guests ride; Move on
##    its page asks Close and move; the wait; a drag, Move; then Undo.
## 3. A flat ride turned with its gates.
##     BATCH_OFF=1 bash scripts/gpu.sh 900 --path . --script res://tests/tools/finger_move.gd -- --device=fold,cover --text=100,150
## Exit code 0 means every check passed.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const HALF: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift",
	"curve_medium_r", "curve_medium_r", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]
const LIMIT_MS: float = 25.0

var _texts: PackedInt32Array = PackedInt32Array([100, 150])
var _text: int = 100
## The worst frame of the tool's own work while a finger dragged, and of the
## whole frame's process time, in ms, over every run.
var _worst_tool_ms: float = 0.0
var _worst_frame_ms: float = 0.0
## --only=long runs part 1 alone.
var _only_long: bool = false
## --skip=long leaves part 1 out.
var _skip_long: bool = false
## Drags whose ghost station lay under something (the message line).
var _covered: int = 0


func _initialize() -> void:
	_guard = FingerGuard.new("finger move")
	_out = "user://finger_move/"
	_devices = PackedStringArray(["fold", "cover"])
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--only=long":
			_only_long = true
		if arg == "--skip=long":
			_skip_long = true
		if arg.begins_with("--text="):
			_texts = PackedInt32Array()
			for v: String in arg.trim_prefix("--text=").split(","):
				_texts.append(int(v))
	super._initialize()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		for t: int in _texts:
			var spec: Dictionary = DEVICES[device]
			UiScale.density_override = float(spec["density"])
			UiScale.touch_override = 1
			UiSettings.text_percent = t
			_text = t
			UiSettings.apply_scale()
			await _device(device, spec["size"])
	for line: String in _report:
		print("finger move: %s" % line)
	print("finger move: worst tool work in a drag frame %.1f ms, worst frame process %.1f ms" % [_worst_tool_ms, _worst_frame_ms])
	print("finger move: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * _texts.size()))


func _site(_screen: UiParkScreen) -> bool:
	return true


func _house(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var tag: String = "%s%d" % [device, _text]
	var park: Park = screen.park
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var flat: bool = park.execute(LandArea.level(Rect2i(2, 18, 60, 32), gate.z)).ok
	# Paused: the park runs only by the ticks below, so the money and the
	# riders change only where a step says so.
	screen.set_speed(0)
	_say(tag, "land", flat, "the land made flat")
	if not _skip_long:
		await _long_coaster(screen, cam, tag, gate.z)
	if _only_long:
		return
	await _half_coaster(screen, cam, tag, gate.z)
	await _flat_ride(screen, cam, tag)
	await _placed_undo(screen, tag)


## Placed, the Connect card up: one tap on Undo takes the ride and the card.
func _placed_undo(screen: UiParkScreen, tag: String) -> void:
	var park: Park = screen.park
	var id: int = 0
	for y: int in range(44, 20, -4):
		for x: int in [8, 16, 40, 48]:
			if id == 0 and park.check(RideArea.ride_place("carousel", x, y, 0)).ok:
				var res: CommandResult = screen.tools.run(RideArea.ride_place("carousel", x, y, 0), "Place Carousel")
				id = int(res.data.get("id", 0)) if res.ok else 0
	if id == 0:
		_say(tag, "placed undo", false, "no place for a carousel")
		return
	screen._on_queue_offered(id)
	await _frames(6)
	var up: PackedStringArray = _cards(screen)
	await _snap("%s_12_placed_card" % tag)
	await _tap_hud(screen, &"undo")
	await _frames(6)
	_say(tag, "placed undo", not up.is_empty() and _cards(screen).is_empty() and park.rides.ride(id) == null,
		"card %s before, %s after one tap on Undo, ride %s, \"%s\"" % [up, _cards(screen), "gone" if park.rides.ride(id) == null else "still there", rig_last(screen)])


# 1. The long coaster ---------------------------------------------------------------

func _long_coaster(screen: UiParkScreen, cam: CameraRig, tag: String, z: int) -> void:
	var park: Park = screen.park
	var lib: DefLibrary = park.defs
	var longest: String = ""
	var most: int = 0
	for id: String in lib.designs.keys():
		var d0: TrackDesign = lib.designs[id]
		if d0.piece_count() > most:
			most = d0.piece_count()
			longest = id
	# The longest that fits the sandbox map (some are longer than its 64 tiles).
	longest = ""
	most = 0
	for id2: String in lib.designs.keys():
		var d1: TrackDesign = lib.designs[id2]
		var foot: Rect2i = d1.footprint(Vector2i.ZERO, 0)
		if d1.piece_count() > most and maxi(foot.size.x, foot.size.y) <= 44 and mini(foot.size.x, foot.size.y) <= 28:
			most = d1.piece_count()
			longest = id2
	var d: TrackDesign = lib.designs[longest]
	var r: Ride = null
	var why: String = ""
	for rot: int in 4:
		for y: int in range(8, 56, 2):
			for x: int in range(4, 60, 2):
				if r == null:
					var res: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), x, y, z, rot))
					if res.ok:
						r = park.rides.ride(int(res.data["id"]))
					elif why.is_empty():
						why = "%s %s" % [res.error, res.data]
	if r == null:
		print("finger move: the long one does not fit: %s; footprint %s" % [why, d.footprint(Vector2i.ZERO, 0)])
	_say(tag, "long placed", r != null, "%s (%d pieces)" % [longest, most])
	if r == null:
		return
	screen.tools.start_move(r.id)
	await _frames(8)
	var tool: MoveTool = screen.tools.designing as MoveTool
	_say(tag, "long tool", tool != null and not tool.waiting, "the move tool opens on it")
	if tool == null:
		return
	# A drag a tile a frame, 16 tiles along x and back.
	var from: Vector2i = tool._tile
	_touches += 1
	_touch(0, _screen_of(screen, from), true)
	await _frames(2)
	var worst_frame: float = 0.0
	tool.worst_drag_us = 0
	tool.worst_check_us = 0
	tool.worst_rest_us = 0
	tool.worst_show_us = 0
	tool.show_parts = {}
	tool.drag_frames = 0
	tool.drag_frames_over = 0
	var last_us: int = Time.get_ticks_usec()
	var good: Vector2i = Vector2i(-1, -1)
	var bad: Vector2i = Vector2i(-1, -1)
	for k: int in range(1, 33):
		var step: int = k if k <= 16 else 32 - k
		var t: Vector2i = from + Vector2i(-step, 0)
		_drag_to(_screen_of(screen, t))
		await process_frame
		# The whole frame, from one to the next, the drawing too.
		var now_us: int = Time.get_ticks_usec()
		worst_frame = maxf(worst_frame, (now_us - last_us) / 1000.0)
		last_us = now_us
		if tool.result() != null and tool._tile == t:
			if tool.result().ok and good.x < 0 and step >= 4:
				good = t
			elif not tool.result().ok and tool.result().error != "no_change" and bad.x < 0:
				bad = t
	_touch(0, _screen_of(screen, from), false)
	await _frames(4)
	var tool_ms: float = tool.worst_drag_us / 1000.0
	_worst_tool_ms = maxf(_worst_tool_ms, tool_ms)
	_worst_frame_ms = maxf(_worst_frame_ms, worst_frame)
	_say(tag, "long drag", tool_ms <= LIMIT_MS, "%d of %d working frames over 25 ms; worst tool work in a frame %.1f ms (check %.1f, ghost %.1f, of it %s us), worst whole frame %.1f ms, %d checks" % [tool.drag_frames_over, tool.drag_frames, tool_ms, tool.worst_check_us / 1000.0, tool.worst_show_us / 1000.0, tool.show_parts, worst_frame, tool.checks_run])
	# Pictures: a place that fits, and one that does not (a bit of land not
	# owned, or the park's path, when the drag met none).
	if good.x < 0:
		good = from + Vector2i(-8, 0)
	tool.tap(_screen_of(screen, good))
	await _frames(10)
	_say(tag, "long good", bool(tool.info().get("ok", false)), "\"%s\"" % str(tool.info()["text"]))
	await _snap("%s_1_long_good" % tag)
	if bad.x < 0:
		bad = from + Vector2i(0, 14)
	tool.near_search = false
	tool.tap(_screen_of(screen, bad))
	await _frames(10)
	_say(tag, "long bad", not bool(tool.info().get("ok", false)) and not str(tool.info()["text"]).is_empty(), "\"%s\"" % str(tool.info()["text"]))
	await _snap("%s_2_long_bad" % tag)
	await _close(screen)
	park.execute(RideArea.ride_demolish(r.id))
	await _frames(4)


# 2. Half a coaster, moved, finished, opened, moved again, undone -------------------

func _half_coaster(screen: UiParkScreen, cam: CameraRig, tag: String, z: int) -> void:
	var park: Park = screen.park
	var r: Ride = null
	for y: int in range(24, 40, 3):
		for x: int in [30, 24, 36]:
			if r == null:
				r = Fx.layout(park, x, y, z, HALF, false, true, "junior_coaster")
				if r == null:
					for id: int in park.rides.ids.duplicate():
						park.execute(RideArea.ride_demolish(id))
	_say(tag, "half built", r != null and not r.track.is_circuit_complete(), "half a coaster")
	if r == null:
		return
	screen.tools.edit_track(r.id)
	await _frames(6)
	var panel: UiTrackPanel = screen.track_panel
	await _press(panel, &"extras")
	await _frames(4)
	var move: UiButton = _find(screen, func(b: UiButton) -> bool: return b.name == &"MoveRide")
	_say(tag, "extras move", move != null, "Move is in Extras")
	if move == null:
		return
	await _tap(move)
	await _frames(6)
	var tool: MoveTool = screen.tools.designing as MoveTool
	_say(tag, "half tool", tool != null and tool.from_builder, "the move tool, from the builder")
	if tool == null:
		return
	var place0: Array[int] = RideMove.place_of(r)
	var target: Vector2i = _fitting(tool, [Vector2i(0, 8), Vector2i(-8, 6), Vector2i(8, 6), Vector2i(0, -8), Vector2i(-10, 0)])
	await _drag_ghost(screen, tool, target)
	_say(tag, "half fits", bool(tool.info().get("ok", false)) and str(tool.info()["text"]).begins_with("Free to move."), "\"%s\"" % str(tool.info()["text"]))
	await _snap("%s_3_half_ghost" % tag)
	await _tap(screen.tool_bar.confirm_button)
	await _frames(8)
	_say(tag, "half moved", RideMove.place_of(r) != place0 and screen.tools.track != null, "moved, and back in the builder")
	# Finish it for me, then Build lays the route.
	var track: TrackTool = screen.tools.track
	if track == null:
		return
	panel = screen.track_panel
	await _press(panel, &"context")
	var build: UiButton = panel.controls.get(&"build") as UiButton
	var waited: int = 0
	while waited < 900:
		await process_frame
		waited += 1
		if waited > 2 and not bool(track.get("_searching")) and build != null and not build.disabled and str(track.readout()["line1"]).begins_with("Route"):
			break
	if build != null and not build.disabled:
		await _tap(build)
	waited = 0
	while waited < 300 and not r.track.is_circuit_complete():
		await process_frame
		waited += 1
	await _frames(4)
	_say(tag, "finished", r.track.is_circuit_complete(), "Finish it for me closes it where it stands now")
	if not r.track.is_circuit_complete():
		return
	if track.gates != null and track.gates.pending():
		await _press(panel, &"build")
		await _press(panel, &"build")
		await _frames(4)
	_say(tag, "gates", r.entrance.x >= 0 and r.exit.x >= 0, "the entrance and the exit")
	var for_me: UiButton = _find(screen, func(b: UiButton) -> bool: return b.label == "Connect for me")
	if for_me != null:
		await _frames(10)
		await _tap(for_me)
		await _frames(6)
	_say(tag, "joined", RideLink.problem(park, r).is_empty(), "Connect for me: \"%s\"" % RideLink.problem(park, r))
	await _press(panel, &"context")
	var n: int = 0
	var started: bool = false
	while n < 20 * 900:
		park.tick()
		n += 1
		started = started or r.state == Ride.State.TESTING
		if started and r.state != Ride.State.TESTING or not started and n > 2000:
			break
	await _frames(8)
	_say(tag, "tested", r.test_fail.is_empty() and not r.needs_test, "the test: \"%s\"" % r.test_fail)
	var open_button: UiButton = _find(screen, func(b: UiButton) -> bool: return b.name == &"open_button")
	if open_button != null:
		await _reach(open_button)
		await _tap(open_button)
		await _frames(6)
	else:
		print("finger move: no open button on the test card")
		_dump(screen)
	_say(tag, "open", r.state == Ride.State.OPEN, "the test card opens it")
	await _close_builder(screen)
	park.execute(ParkArea.park_open(true))
	n = 0
	while n < 20 * 1500 and r.riders_total == 0:
		park.tick()
		n += 1
	_say(tag, "ridden", r.riders_total > 0, "%d riders in %d ticks" % [r.riders_total, n])
	# Move on its page: the question first.
	screen.open_panel("ride", r.id)
	await _frames(8)
	var page_move: UiButton = _find(screen, func(b: UiButton) -> bool: return b.name == &"MoveRide")
	if page_move == null:
		_dump(screen)
	_say(tag, "page move", page_move != null, "Move on the ride page")
	if page_move == null:
		return
	await _reach(page_move)
	await _tap(page_move)
	await _frames(6)
	var close_and_move: UiButton = _find(screen, func(b: UiButton) -> bool: return b.label == "Close and move")
	var not_now: UiButton = _find(screen, func(b: UiButton) -> bool: return b.label == "Not now")
	_say(tag, "question", close_and_move != null and not_now != null, "Close and move, Not now")
	await _snap("%s_4_question" % tag)
	if close_and_move == null:
		return
	await _tap(close_and_move)
	await _frames(6)
	tool = screen.tools.designing as MoveTool
	_say(tag, "closed", r.state != Ride.State.OPEN and tool != null, "the ride closed and the tool opened")
	if tool == null:
		return
	if tool.waiting:
		await _snap("%s_5_wait" % tag)
	n = 0
	while n < 20 * 600 and tool.waiting:
		park.tick()
		n += 1
		if n % 20 == 0:
			await process_frame
	await _frames(4)
	_say(tag, "empty", not tool.waiting, "the ghost came by itself after %d ticks" % n)
	var riders: int = r.riders_total
	var place1: Array[int] = RideMove.place_of(r)
	var cash: int = park.finance.cash
	target = _fitting(tool, [Vector2i(-8, 0), Vector2i(8, 0), Vector2i(0, 8), Vector2i(0, -8), Vector2i(-6, 6)])
	await _drag_ghost(screen, tool, target)
	var said: String = str(tool.info()["text"])
	var label: String = str(tool.info()["label"])
	_say(tag, "costs", bool(tool.info().get("ok", false)) and said.begins_with("Moving it costs"), "\"%s\" on \"%s\"" % [said, label])
	_say(tag, "notice clear", _covered == 0, "the ghost started clear of the message line")
	var lines: int = screen.hud.toast_label.get_visible_line_count() if screen.hud.toast_panel.visible else 0
	_say(tag, "notice one line", lines <= 1, "%d line(s) while the ghost is up" % lines)
	await _snap("%s_6_opened_ghost" % tag)
	await _tap(screen.tool_bar.confirm_button)
	await _frames(8)
	if RideMove.place_of(r) == place1 and not tool._done:
		# The join cost more than the look thought: nothing moved, the button
		# shows the true price, and a second tap moves it.
		print("finger move: taken back: \"%s\"; now \"%s\"" % [rig_last(screen), tool.info()["label"]])
		label = str(tool.info()["label"])
		await _tap(screen.tool_bar.confirm_button)
		await _frames(8)
	var paid: int = cash - park.finance.cash
	_say(tag, "moved again", RideMove.place_of(r) != place1 and r.riders_total == riders and paid > 0 and paid <= _cents(label), "moved for %s, the button said \"%s\"" % [ToolText.money(paid), label])
	_say(tag, "no new test", not r.needs_test, "it keeps its test")
	await _snap("%s_7_moved" % tag)
	# Not joined from here: the Connect card comes, as after placing. One tap
	# on Undo puts it away and undoes.
	if not RideLink.problem(park, r).is_empty():
		await _frames(4)
		_say(tag, "connect card", not _cards(screen).is_empty() and rig_last(screen).begins_with("Moved"), "cards %s, \"%s\"" % [_cards(screen), rig_last(screen)])
	await _tap_hud(screen, &"undo")
	await _frames(6)
	_say(tag, "card gone", _cards(screen).is_empty(), "cards %s after one tap on Undo" % _cards(screen))
	_say(tag, "undone", RideMove.place_of(r) == place1 and park.finance.cash == cash, "one Undo puts it back, money too: at %s (was %s), cash %d (was %d), state %d, cards %s, \"%s\"" % [RideMove.place_of(r), place1, park.finance.cash, cash, r.state, _cards(screen), rig_last(screen)])
	_report.append("%s: half a coaster moved, finished, opened, moved again and undone in %d touches" % [tag, _touches])
	park.execute(ParkArea.park_open(false))
	for id: int in park.rides.ids.duplicate():
		park.execute(RideArea.ride_close(id))


# 3. A flat ride turned with its gates -----------------------------------------------

func _flat_ride(screen: UiParkScreen, cam: CameraRig, tag: String) -> void:
	var park: Park = screen.park
	var r: Ride = null
	for y: int in range(42, 26, -3):
		for x: int in [12, 20, 44, 50]:
			if r == null:
				var res: CommandResult = park.execute(RideArea.ride_place("big_wheel", x, y, 0))
				if res.ok:
					r = park.rides.ride(int(res.data["id"]))
					park.execute(RideArea.ride_gate(r.id, "entrance", x + 1, y + 2, 2))
					park.execute(RideArea.ride_gate(r.id, "exit", x + 3, y + 2, 2))
	_say(tag, "flat placed", r != null and r.entrance.x >= 0 and r.exit.x >= 0, "a big wheel with its gates")
	if r == null:
		return
	screen.open_panel("ride", r.id)
	await _frames(8)
	var page_move: UiButton = _find(screen, func(b: UiButton) -> bool: return b.name == &"MoveRide")
	if page_move == null:
		_say(tag, "flat move", false, "no Move on its page")
		return
	await _reach(page_move)
	await _tap(page_move)
	await _frames(6)
	var tool: MoveTool = screen.tools.designing as MoveTool
	if tool == null:
		_say(tag, "flat tool", false, "the tool did not open")
		return
	await _frames(4)
	# A tap where it does not fit (on the park gate): the ghost goes exactly
	# there, red, and the button offers the nearest place, a few tiles at most.
	var blocked: Vector2i = park.world.gate_tile
	tool.tap(_screen_of(screen, blocked))
	await _frames(6)
	_say(tag, "flat tap exact", tool._tile == blocked and not bool(tool.info().get("ok", false)) and screen.tool_bar.confirm_button.label == MoveTool.NEAREST,
		"at %s, button \"%s\", \"%s\"" % [tool._tile, screen.tool_bar.confirm_button.label, tool.info()["text"]])
	await _snap("%s_7_flat_refused" % tag)
	await _tap(screen.tool_bar.confirm_button)
	var waited: int = 0
	while tool.searching and waited < 240:
		await _frames(1)
		waited += 1
	var far: int = maxi(absi(tool._tile.x - blocked.x), absi(tool._tile.y - blocked.y))
	_say(tag, "flat nearest", not tool.searching and far <= MoveTool.MOVE_NEAR and (bool(tool.info().get("ok", false)) or str(tool.info()["text"]).begins_with("No place within")),
		"%d tiles from the tap after %d frames, button \"%s\", \"%s\"" % [far, waited, screen.tool_bar.confirm_button.label, tool.info()["text"]])
	await _snap("%s_7_flat_nearest" % tag)
	tool.tap(_screen_of(screen, tool._start))
	await _frames(4)
	await _tap(screen.tool_bar.rotate_button)
	await _frames(4)
	var target: Vector2i = _fitting(tool, [Vector2i(0, -6), Vector2i(6, 0), Vector2i(-6, 0), Vector2i(0, 6)])
	await _drag_ghost(screen, tool, target)
	_say(tag, "flat turned", bool(tool.info().get("ok", false)) and tool.rot != r.rot, "\"%s\"" % str(tool.info()["text"]))
	await _snap("%s_8_flat_turned" % tag)
	var rot_now: int = tool.rot
	await _tap(screen.tool_bar.confirm_button)
	await _frames(6)
	_say(tag, "flat moved", r.rot == rot_now and r.entrance.x >= 0 and r.exit.x >= 0, "turned, gates along")
	await _snap("%s_9_flat_moved" % tag)
	# Not joined to the paths: the line says what Connect for me does and its
	# price, and the Connect card comes; its first button joins it.
	var line: String = rig_last(screen)
	if RideLink.problem(park, r).is_empty():
		_say(tag, "flat line", line.begins_with("Moved"), "\"%s\"" % line)
		return
	await _frames(4)
	var card: UiConfirm = null
	for c: Node in screen.find_children("*", "", true, false):
		if c is UiConfirm and (c as UiConfirm).is_visible_in_tree():
			card = c as UiConfirm
	_say(tag, "flat connect offer", card != null and line.begins_with("Moved") and line.contains("Connect for me"), "\"%s\", card %s" % [line, card != null])
	await _snap("%s_10_flat_connect" % tag)
	if card == null:
		return
	await _reach(card.accept_button)
	await _tap(card.accept_button)
	await _frames(6)
	_say(tag, "flat joined", RideLink.problem(park, r).is_empty(), "link '%s', state %d, \"%s\"" % [RideLink.problem(park, r), r.state, rig_last(screen)])
	await _snap("%s_11_flat_joined" % tag)


# Helpers --------------------------------------------------------------------------

## The titles of the cards up now.
func _cards(screen: UiParkScreen) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for c: Node in screen.find_children("*", "", true, false):
		if c is UiConfirm and (c as UiConfirm).is_visible_in_tree():
			out.append(str((c as UiConfirm).name))
	return out


## The builder's own Close button.
func _close_builder(screen: UiParkScreen) -> void:
	for i: int in 3:
		if screen.tools.track == null:
			return
		var close: UiButton = _find(screen.track_panel, func(b: UiButton) -> bool: return b.label == "Close")
		if close == null:
			screen.tools.close_tool()
		else:
			await _tap(close)
		await _frames(4)


func _dump(screen: UiParkScreen) -> void:
	var names: PackedStringArray = PackedStringArray()
	for c: Node in screen.find_children("*", "UiButton", true, false):
		var b: UiButton = c as UiButton
		if b.name == &"MoveRide" or b.is_visible_in_tree():
			names.append("%s/%s%s%s" % [b.name, b.label, "" if b.is_visible_in_tree() else " (hidden)", " (off)" if b.disabled else ""])
	print("finger move: buttons: %s" % ", ".join(names))


## The first of the offsets from the ghost where it fits, else the first.
func _fitting(tool: MoveTool, offsets: Array) -> Vector2i:
	for off: Vector2i in offsets:
		var t: Vector2i = tool._tile + off
		var keep: Vector2i = tool._tile
		tool._tile = t
		var res: CommandResult = tool._check_at(tool.park(), tool.station_tile(), tool.platform_z(), tool.rot)
		tool._tile = keep
		if res.ok:
			return t
	return tool._tile + (offsets[0] as Vector2i)


## A finger on the ghost's middle, moved a tile a frame to target, and lifted.
func _drag_ghost(screen: UiParkScreen, tool: MoveTool, target: Vector2i) -> void:
	var from: Vector2i = tool._tile
	var at: Vector2 = _screen_of(screen, from)
	var over: String = _who_at(screen, at)
	if over != "":
		_covered += 1
	if over == "":
		await _drag_from(screen, tool, at, from, target)
		return
	# Something covers the ghost's station (on the short cover screen at 150%,
	# the notice band), so a finger can't start a drag on it; a drag on open
	# ground pans the map. The player taps the new place instead: the ghost
	# jumps there.
	print("finger move: the ghost's station at %s is under %s; a tap on the new place moves it" % [at, over])
	_touches += 1
	await _click(_screen_of(screen, target))
	await _frames(10)
	tool.finish_look()
	await _frames(2)


func _drag_from(screen: UiParkScreen, tool: MoveTool, at: Vector2, from: Vector2i, target: Vector2i) -> void:
	_touches += 1
	_touch(0, at, true)
	await _frames(2)
	var steps: int = maxi(1, maxi(absi(target.x - from.x), absi(target.y - from.y)))
	for k: int in range(1, steps + 1):
		var t: Vector2i = from + Vector2i(roundi(float(target.x - from.x) * k / steps), roundi(float(target.y - from.y) * k / steps))
		_drag_to(_screen_of(screen, t))
		await process_frame
	_touch(0, _screen_of(screen, target), false)
	await _frames(10)
	tool.finish_look()
	await _frames(2)


func _drag_to(at: Vector2) -> void:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = 0
	e.position = at
	_sub.push_input(e, true)


func _screen_of(screen: UiParkScreen, t: Vector2i) -> Vector2:
	var w: World = screen.park.world
	var x: float = (t.x + 0.5) * World.TILE
	var y: float = (t.y + 0.5) * World.TILE
	return screen.view.camera().to_screen(Vector3(x, w.ground_at(x, y), y))


func _press(panel: UiTrackPanel, id: StringName) -> void:
	var b: UiButton = panel.controls.get(id) as UiButton
	if b == null or not b.is_visible_in_tree():
		print("finger move: no %s button" % id)
		return
	await _tap(b)
	await _frames(2)


## The number on a Move button, in cents ("free" is 0).
static func _cents(label: String) -> int:
	var at: int = label.find("$")
	if at < 0:
		return 0
	var digits: String = ""
	for ch: String in label.substr(at + 1):
		if ch == " ":
			break
		if ch != ",":
			digits += ch
	return roundi(digits.to_float() * 100.0)


func rig_last(screen: UiParkScreen) -> String:
	return screen.hud.toast_label.text if screen.hud.toast_panel.visible else ""


## The deepest control that takes a touch at a screen point.
func _who_at(root: Node, at: Vector2) -> String:
	var found: String = ""
	for child: Node in root.get_children():
		var c: Control = child as Control
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(at) and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			found = "%s(%s)" % [c.name, c.get_class()]
		var deeper: String = _who_at(child, at)
		if deeper != "":
			found = deeper
	return found


## Scrolls the page until the button is on screen, as a finger would on the
## short cover screen.
func _reach(b: Control) -> void:
	var up: Node = b.get_parent()
	while up != null and not up is ScrollContainer:
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(b)
		await _frames(4)
	var seen: Rect2 = b.get_viewport().get_visible_rect()
	if not seen.has_point(b.get_global_rect().get_center()):
		print("finger move: %s is off the screen at %s" % [b.name, b.get_global_rect()])


func _find(root: Node, want: Callable) -> UiButton:
	for child: Node in root.get_children():
		var b: UiButton = child as UiButton
		if b != null and b.is_visible_in_tree() and not b.disabled and bool(want.call(b)):
			return b
		var deeper: UiButton = _find(child, want)
		if deeper != null:
			return deeper
	return null


func _say(device: String, what: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger move: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, what, text])
	if not ok:
		_failed += 1
