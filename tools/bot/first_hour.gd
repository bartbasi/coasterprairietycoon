# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The first hour of a new player, by finger. It starts the real game (the main
## scene, the front door, the shell) in a real window at the size of the Fold5
## inner screen and plays with InputEventScreenTouch and InputEventScreenDrag
## only (tools/bot/finger.gd). It never runs a game command. It reads the game
## to know where things are (where a tile is on the screen, what the tutorial
## card says) and to check what happened, and it writes down every place where
## a new player would be stuck, confused or made to tap too much.
##
## Run it windowed, one at a time, with a user folder of its own so the real
## saves and settings stay alone (a fresh install each time):
##
##   APPDATA=<empty folder> bash scripts/gpu.sh 1700 --path . --resolution 1088x906 \
##       --script res://tools/bot/first_hour.gd -- --phase=gates
##
## Options after "--": --phase=gates (First Gates to the win), --phase=park
## (the second part: Clover Meadow with the other systems), --phase=all,
## --out=<folder> for the pictures (default res://docs/soak/first-hour-<date>/),
## --density=2.316 (logical pixels per dp; 2.316 is the Fold5 inner screen).
## Headless works for the flow but takes no pictures.
##
## Lines that start with FINDING| are findings, FH| are notes, STEP| are steps.
## tools/bot/first_hour_report.sh turns the log into the report body.

const Finger: GDScript = preload("res://tools/bot/finger.gd")

var f: RefCounted
var _phase: String = "gates"
var _out: String = "res://docs/soak/first-hour/"
var _density: float = 2.316
var _size: Vector2i = Vector2i(1088, 906)
var _shell: Control = null
var _t0: int = 0
var _fails: int = 0
var _cur_step: String = ""
var _next_opened: bool = false
var _campaign_open: bool = false
var _cur_since: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):
			_phase = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--size="):
			var text: String = arg.get_slice("=", 1)
			_size = Vector2i(int(text.get_slice("x", 0)), int(text.get_slice("x", 1)))
		elif arg.begins_with("--density="):
			_density = float(arg.get_slice("=", 1))
	_t0 = Time.get_ticks_msec()
	Engine.max_fps = 60
	root.size = _size
	UiScale.density_override = _density
	UiScale.touch_override = 1
	var wrap: SubViewport = null
	if DisplayServer.get_name() == "headless":
		# No window to size: the game gets a viewport of the logical size.
		wrap = SubViewport.new()
		wrap.size = Vector2i(1920, roundi(1920.0 * float(_size.y) / float(_size.x)))
		wrap.own_world_3d = true
		wrap.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(wrap)
	f = Finger.new(self, ProjectSettings.globalize_path(_out), wrap)
	_run.call_deferred()


func _run() -> void:
	await f.frames(2)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	f.game_root.add_child(main)
	await f.frames(2)
	print("FH| window %s, logical %s, dp scale %.3f" % [root.size, f.visible_size(), UiScale.k])
	var up: bool = await f.until(func() -> bool: return main.get_node_or_null("AppShell") != null, 60.0)
	if not up:
		f.finding("Critical", "lead", "The app shell never loaded", "After 60 s the front door is still the only screen.")
		_finish(2)
		return
	_shell = main.get_node("AppShell")
	await f.seconds(1.0)
	if _phase == "park":
		await _to_campaign()
		await _park_phase()
	else:
		await _front_door()
		if _phase == "gates" or _phase == "all":
			await _first_gates()
		if _phase == "all":
			await _park_phase()
	_finish(0)


func _finish(code: int) -> void:
	for key: String in f.covered_log:
		f.finding("Medium", "ui-dev", "A tap on '%s' hit something else" % key, str(f.covered_log[key]))
	print("FH| done in %d s, %d taps, %d drags, %d findings" % [(Time.get_ticks_msec() - _t0) / 1000, f.taps, f.drags, f.findings.size()])
	quit(code)


func _step(name_text: String) -> void:
	print("STEP| %s at %d s, taps so far %d" % [name_text, (Time.get_ticks_msec() - _t0) / 1000, f.taps])
	f.reset_count()


func _screen() -> Control:
	return _shell.get("current") as Control


func _park_screen() -> Control:
	return _shell.get("park_screen") as Control


# The front door to the first card -------------------------------------------------

func _front_door() -> void:
	_step("front door")
	await f.shot("front_door")
	print("FH| front door shows: ", ", ".join(f.words_on_screen()))
	var why: String = await f.tap_text("Play")
	if why != "":
		f.finding("High", "ui-dev", "Play on the front door did not take the tap", why)
	await f.seconds(1.0)
	await f.shot("play_screen")
	print("FH| play screen shows: ", ", ".join(f.words_on_screen()))
	var start: String = await f.tap_text("New here? Start with First Gates")
	if start != "":
		f.finding("High", "ui-dev", "No First Gates offer on the first start", start)
		return
	await f.seconds(2.0)
	await f.shot("first_gates_start")
	print("FH| after First Gates: ", ", ".join(f.words_on_screen()))


## After the last card: speed up and wait for the win.
func _win() -> void:
	_step("the win")
	var p: Park = _park()
	await _close_tool()
	if f.button("Back") != null:
		await _tap("Back")
	if f.button("4x") != null and f.covered_by(f.button("4x")) != null:
		print("FH| a panel sits on the speed buttons: closing it")
		await _dump("panel_over_speed")
		var x: UiButton = f.icon_button("close")
		if x != null:
			await f.tap_button(x)
			await f.seconds(0.6)
	if f.button("Play on") != null:
		await _tap("Play on")
	await _tap("4x")
	var won: bool = await f.until(func() -> bool: return p.scenario.outcome != ScenarioState.Outcome.PLAYING, 900.0)
	print("FH| outcome %d, guests %d, cash %d, month %d" % [p.scenario.outcome, p.guests.in_park, p.finance.cash, p.clock.month()])
	await f.seconds(1.5)
	await _dump("win")
	if won:
		# The win shows a "Tap to go on" scene first, then the banner.
		await f.tap(Vector2(960, 800))
		await f.seconds(1.5)
		await _dump("win_banner")
		print("FH| the banner shows: ", ", ".join(f.words_on_screen()))
		print("FH| labels: ", " | ".join(f.all_label_texts()))
		if f.button("Next scenario") != null:
			await _tap("Next scenario")
			_next_opened = true
		elif f.button("Go to the menu") != null or f.button("Back to the campaign") != null:
			f.finding("Medium", "ui-dev", "The win banner of First Gates has no way to the next park", "After winning the tutorial park the banner offers only: " + ", ".join(f.words_on_screen()) + ". The player must go to the menu and find the next park.", f.last_shot)
			await _tap("Go to the menu")
			if f.button("Back to the campaign") != null:
				await _tap("Back to the campaign")
			await f.seconds(1.5)
			await _dump("campaign_after_win")
			print("FH| labels: ", " | ".join(f.all_label_texts()))
			_campaign_open = f.label_like("Campaign") != null
	if not won:
		f.finding("Medium", "game-designer", "First Gates was not won 15 minutes after the last card", "At 4x the park had %d guests (goal 100)." % p.guests.in_park, await f.shot("no_win"))


func _first_gates() -> void:
	_step("first gates")
	var ps: Control = _park_screen()
	if ps == null:
		f.finding("Critical", "ui-dev", "First Gates did not open a park", "The shell has no park screen after the tap.")
		return
	await f.seconds(2.0)
	var last: String = ""
	var same: int = 0
	var rounds: int = 0
	while rounds < 60:
		rounds += 1
		var step_name: String = _step_id()
		if step_name != _cur_step:
			if _cur_step != "":
				print("TAPS| %s | %d touches | %d s" % [_cur_step, f.counted, (Time.get_ticks_msec() - _cur_since) / 1000])
			_cur_step = step_name
			_cur_since = Time.get_ticks_msec()
			f.reset_count()
		var id: String = step_name + "|" + _signature()
		if id == last:
			same += 1
		else:
			same = 0
			last = id
		if step_name == "" or step_name == "done":
			print("FH| the tutorial has no more steps (step id '%s')" % step_name)
			await _win()
			break
		if same >= 3:
			f.finding("High", "ui-dev", "Stuck on the step %s" % step_name, "Four tries did not move the tutorial on. Card: %s" % _card_text(), await f.shot("stuck_" + step_name))
			break
		await _dump(step_name)
		var done: bool = true
		if same == 2:
			print("FH| two tries did not move step %s on: doing what the finger on the screen shows" % step_name)
			await _follow_hint()
		else:
			done = await _do_step(step_name)
		if not done:
			break
		await f.seconds(0.5)


## The words on the tutorial card, as the player reads them.
func _card_text() -> String:
	var ps: Control = _park_screen()
	if ps == null or ps.get("tutorial") == null:
		return "(no tutorial)"
	var ui: Object = ps.get("tutorial")
	var card: Node = ui.get("card") as Node
	if card == null:
		return "(no card)"
	var bits: PackedStringArray = PackedStringArray()
	for n: Node in f.all_nodes(card):
		var l: Label = n as Label
		if l != null and l.is_visible_in_tree() and l.text != "":
			bits.append(l.text)
		var b: UiButton = n as UiButton
		if b != null and b.is_visible_in_tree():
			bits.append("[" + b.label + "]")
	return " | ".join(bits)


func _step_id() -> String:
	var ps: Control = _park_screen()
	if ps == null or ps.get("tutorial") == null:
		return ""
	var ui: Object = ps.get("tutorial")
	var t: Object = ui.get("tutorial")
	if t == null:
		return ""
	var step: Dictionary = t.call("step")
	return str(step.get("id", ""))


## Checks a screen against the rules: touch targets under 48 dp, and the
## tutorial card sitting on the control it points at.
var _audited: Dictionary = {}


func _audit(tag: String, shot_file: String) -> void:
	var small: PackedStringArray = PackedStringArray()
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b == null or not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var r: Rect2 = b.get_global_rect()
		var dp_min: float = minf(r.size.x, r.size.y) / UiScale.k
		if dp_min < 47.5 and r.size.x > 4.0 and f.visible_size().x >= r.end.x:
			var key: String = "small:%s:%s" % [b.label if b.label != "" else b.tooltip_text, String(b.icon)]
			if not _audited.has(key):
				_audited[key] = true
				small.append("'%s' %.0f x %.0f dp" % [b.label if b.label != "" else (b.tooltip_text if b.tooltip_text != "" else String(b.icon)), r.size.x / UiScale.k, r.size.y / UiScale.k])
	if not small.is_empty():
		f.finding("Medium", "ui-dev", "Touch target under 48 dp (%s)" % tag, "; ".join(small), shot_file)
	var ps: Control = _park_screen()
	if ps != null and ps.get("tutorial") != null:
		var ui: Object = ps.get("tutorial")
		var target: Dictionary = ui.get("target")
		var card: Control = ui.get("card") as Control
		if not target.is_empty() and card != null and card.is_visible_in_tree() and target.has("rect"):
			var tr: Rect2 = target["rect"]
			if tr.size.x > 1.0 and card.get_global_rect().intersects(tr):
				var key2: String = "cardover:%s:%s" % [_step_id(), str(ui.get("target_word"))]
				if not _audited.has(key2):
					_audited[key2] = true
					f.finding("Medium", "ui-dev", "The tutorial card covers what it points at (%s)" % tag, "Card %s, target %s (%s)" % [card.get_global_rect(), tr, str(ui.get("target_word"))], shot_file)


func _dump(tag: String) -> void:
	var shot_file: String = await f.shot("step_" + tag)
	_audit(tag, shot_file)
	print("FH| [%s] card: %s" % [tag, _card_text()])
	print("FH| [%s] screen: %s" % [tag, ", ".join(f.words_on_screen())])


## True when the screen pixel is bare park (no control takes the touch).
func _bare(point: Vector2) -> bool:
	var c: Control = f.control_at(point)
	return c == null or c == _park_screen() or c.get_class() == "Control" and c.mouse_filter == Control.MOUSE_FILTER_PASS


func _middle() -> Vector2:
	return f.visible_size() * 0.5


## What changed in the park, so a step that did a part but is not done is not
## taken for stuck.
func _signature() -> String:
	var p: Park = _park()
	if p == null:
		return ""
	var bits: PackedStringArray = PackedStringArray()
	bits.append(str(p.command_log.size()))
	bits.append(str(p.rides.ids.size()))
	bits.append(str(p.stalls.ids.size()))
	bits.append(str(p.staff.ids.size()))
	bits.append(str(p.world.paths.ids.size()))
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		bits.append("%d:%d:%d" % [r.state, 1 if r.entrance.x >= 0 else 0, 1 if r.exit.x >= 0 else 0])
	return ",".join(bits)


func _park() -> Park:
	var ps: Control = _park_screen()
	return ps.get("park") as Park if ps != null else null


func _view() -> ParkView:
	return _park_screen().get("view") as ParkView


func _tools() -> ToolHost:
	return _park_screen().get("tools") as ToolHost


func _bar() -> UiToolBar:
	return _park_screen().get("tool_bar") as UiToolBar


func _tile_screen(t: Vector2i, along_x_m: float = 0.0) -> Vector2:
	var x: float = t.x * World.TILE + World.TILE * 0.5 + along_x_m
	var z: float = t.y * World.TILE + World.TILE * 0.5
	var y: float = _park().world.ground_at(x, z)
	return _view().camera().to_screen(Vector3(x, y, z))


func _free_has(t: Vector2i) -> bool:
	return _tools().free_view().grow(-UiScale.dp(24.0)).has_point(_tile_screen(t))


## Pans the view with one finger until the tile is inside the free part of the
## screen. Returns false if it never got there.
func _bring(t: Vector2i) -> bool:
	for i: int in 6:
		if _free_has(t):
			return true
		var s: Vector2 = _tile_screen(t)
		var free: Rect2 = _tools().free_view().grow(-UiScale.dp(48.0))
		var c: Vector2 = free.get_center()
		var d: Vector2 = (c - s).limit_length(minf(free.size.x, free.size.y) * 0.8)
		await f.drag([c - d * 0.5, c + d * 0.5])
		await f.seconds(0.4)
	return _free_has(t)


func _tap_tile(t: Vector2i, along_x_m: float = 0.0) -> void:
	await _bring(t)
	await f.tap(_tile_screen(t, along_x_m))
	await f.seconds(0.4)


func _tap(text: String, contains: bool = false) -> String:
	var why: String = await f.tap_text(text, contains)
	if why != "":
		print("FH| tap '%s': %s" % [text, why])
	await f.seconds(0.9)
	return why


func _words(text: String, contains: bool = false) -> String:
	var why: String = await f.tap_words(text, contains)
	if why != "":
		print("FH| tap words '%s': %s" % [text, why])
	await f.seconds(0.5)
	return why


## Taps the main button of the card with this name in the Build sheet.
func _card(title: String) -> String:
	var b: UiButton = f.card_button(title, PackedStringArray(["Place", "New track", "Build"]))
	if b == null:
		print("FH| no card for '%s'" % title)
		return "no card"
	var why: String = await f.tap_button(b)
	if why != "":
		print("FH| card '%s' button '%s': %s" % [title, b.label, why])
	await f.seconds(0.6)
	return why


func _confirm() -> void:
	var b: UiButton = _bar().confirm_button
	var why: String = await f.tap_button(b)
	print("FH| confirm '%s'%s" % [b.label, (" (" + why + ")") if why != "" else ""])
	await f.seconds(0.6)


## Does what the card for this step asks. false ends the run.
func _do_step(id: String) -> bool:
	var p: Park = _park()
	if _view().is_riding():
		print("FH| riding: looking around for 10 s, then Leave")
		await f.seconds(5.0)
		await _dump("riding")
		await f.drag([Vector2(900, 800), Vector2(1100, 800)])
		await f.seconds(5.0)
		await _tap("Leave")
		await f.seconds(1.0)
		return true
	match id:
		"look":
			var c: Vector2 = _middle()
			await f.drag([c, c + Vector2(-260, 120)])
			await f.pinch(c, 200.0, 420.0)
			await f.pinch(c, 420.0, 260.0)
		"ride":
			if p.rides.ids.is_empty():
				await _tap("Build")
				await _dump("build_open")
				await _tap("Gentle")
				await _card("Carousel")
				await _dump("carousel_ghost")
				await _tap_tile(Vector2i(9, 23))
				await _dump("carousel_moved")
			await _confirm()
		"connect":
			var why: String = await _tap("Connect for me")
			if why != "":
				print("FH| the card says Connect for me, no button has those words: taking Connect and open")
				why = await _tap("Connect and open")
			if why != "":
				await _dump("no_connect_card")
		"open":
			var why: String = await _tap("Open it")
			if why != "":
				await _tap("Open")
		"rider":
			await _tap("2x")
			await f.until(func() -> bool: return _step_id() != "rider", 120.0)
		"thoughts":
			await _tap_a_guest()
		"stalls":
			var has_food: bool = false
			for sid: int in p.stalls.ids:
				if p.stalls.stall(sid).def.id == "burger_stall":
					has_food = true
			if not has_food:
				await _stall_or_item("Food and drink", "Burgers", Vector2i(15, 24), 0.0)
			else:
				await _stall_or_item("Food and drink", "Soft Drinks", Vector2i(15, 25), 0.0)
		"tidy":
			await _close_tool()
			await _tap("Scenery")
			await _tap("Path items")
			await _dump("path_items")
			await _card("Litter Bin")
			await _tap_tile(Vector2i(14, 22), 1.45)
			await _dump("bin_ghost")
			await _confirm()
			await _close_tool()
			await _tap("Scenery")
			await _tap("Path items")
			await _card("Bench")
			await _tap_tile(Vector2i(14, 23), 1.45)
			await _confirm()
		"staff":
			await _close_tool()
			if f.button("Staff") == null:
				await f.tap_button((_park_screen().get("hud") as UiHud).guests_button)
				await f.seconds(0.8)
				await _dump("manage_open")
			await _tap("Staff")
			await _dump("manage_staff")
			if p.staff.count_of("handyman") == 0:
				await _tap("Handyman")
			if p.staff.count_of("mechanic") == 0:
				await _tap("Mechanic")
			await _dump("staff_hired")
		"path":
			if f.button("Back") != null:
				print("FH| the money and staff screen is still open: tapping Back")
				await _tap("Back")
			await _close_tool()
			await _tap("Paths")
			await _tap("Path")
			await _dump("path_tool")
			await _follow_hint()
			await _dump("path_dragged")
			await _confirm()
		"lift":
			var ride: Ride = _coaster()
			await _ctl("s1")
			await _dump("lift_up")
			for i: int in 24:
				ride = _coaster()
				if ride != null and ride.track != null and ride.track.top() - float(ride.track.station_z) >= 9.0:
					break
				if not await _build_one():
					break
			await _ctl("s0")
			await _build_one()
			await _dump("lift_done")
		"drop":
			var ride: Ride = _coaster()
			await _ctl("t1")
			for i: int in 14:
				ride = _coaster()
				if ride != null and ride.track != null and Tutorial.turned_back(ride):
					break
				if not await _build_one():
					break
			await _dump("turned")
			await _ctl("t0")
			await _ctl("s-1")
			for i: int in 24:
				ride = _coaster()
				if ride != null and ride.track != null and int(ride.track.end_state(true)["z"]) <= ride.track.station_z + Tutorial.GROUND_M + 1:
					break
				if not await _build_one():
					break
			await _ctl("s0")
			await _build_one()
			await _dump("dropped")
		"close":
			var panel_c: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
			var context: UiButton = panel_c.controls[&"context"]
			print("FH| context button says '%s'" % context.label)
			await f.tap_button(context)
			await f.seconds(2.0)
			await _dump("closing")
			await _ctl("build")
			await f.seconds(1.0)
			await _dump("closed")
		"test":
			var panel_t: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
			var ctx: UiButton = panel_t.controls[&"context"]
			print("FH| context button says '%s'" % ctx.label)
			await f.tap_button(ctx)
			await _tap("2x")
			var ride_t: Ride = _coaster()
			await f.until(func() -> bool: return _step_id() != "test", 150.0)
			await _dump("tested")
		"open_coaster":
			await _hint_loop(id, 6)
			await _dump("open_coaster_after")
		"money":
			await f.tap_button((_park_screen().get("hud") as UiHud).cash_button)
			await f.seconds(0.8)
			await _dump("money_page")
		"goal":
			if f.button("Back") != null:
				await _tap("Back")
			await f.tap_button((_park_screen().get("hud") as UiHud).goal_button)
			await f.seconds(0.8)
			await _dump("goal_page")
		"station":
			var panel: Control = _park_screen().get("track_panel") as Control
			if panel == null or not panel.is_visible_in_tree():
				await _close_tool()
				await _tap("Build")
				await _tap("Coasters")
				await _dump("coasters_list")
				await _card("Junior Coaster")
				await f.seconds(0.8)
				await _dump("station_ghost")
			await _hint_loop(id, 8)
		_:
			print("FH| no handler for step %s: following the hint" % id)
			await _hint_loop(id, 8)
	return true


## The newest ride that has a track.
func _coaster() -> Ride:
	var p: Park = _park()
	var best: Ride = null
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		if r.track != null:
			best = r
	return best


## Taps one of the track builder's buttons by its id (s1, s0, s-1, t1, t0, lift,
## build, context, ...).
func _ctl(id: String) -> bool:
	var panel: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	if panel == null or not panel.controls.has(StringName(id)):
		print("FH| no track button '%s'" % id)
		return false
	var b: UiButton = panel.controls[StringName(id)]
	var why: String = await f.tap_button(b)
	if why != "":
		print("FH| track button %s: %s" % [id, why])
	if b.disabled:
		print("FH| track button %s is off: %s" % [id, b.reason])
	await f.seconds(0.35)
	return not b.disabled


## One tap on Build. False when Build is off (the reason is printed).
func _build_one() -> bool:
	var panel: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	var b: UiButton = panel.controls[&"build"]
	if b.disabled:
		print("FH| Build is off: %s | strip: %s" % [b.reason, _strip_text()])
		return false
	await f.tap_button(b)
	await f.seconds(0.3)
	return true


func _strip_text() -> String:
	var panel: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	var strip: UiButton = panel.controls.get(&"strip") as UiButton
	return strip.label if strip != null else ""


## Follows the pointing finger again and again until the step changes.
func _hint_loop(id: String, most: int) -> void:
	for i: int in most:
		if _step_id() != id:
			return
		await _follow_hint()
		await f.seconds(0.4)
		if i == 2 or i == 5:
			await _dump(id + "_hint_%d" % i)


## Does what the pointing finger of the tutorial shows, where it shows it.
func _follow_hint() -> void:
	var ui: Object = _park_screen().get("tutorial")
	if ui == null:
		return
	var target: Dictionary = ui.get("target")
	if target.is_empty():
		print("FH| the tutorial points at nothing")
		return
	var from: Vector2 = target["from"]
	var to: Vector2 = target["to"]
	var how: String = str(target.get("gesture", "tap"))
	print("FH| hint: %s %s at %s to %s" % [str(target.get("kind", "")), how, from, to])
	match how:
		"tap":
			await f.tap(from)
		"hold":
			await f.hold(from, 1.5)
		"drag":
			await f.drag([from, to])
		_:
			var c: Vector2 = _middle()
			await f.drag([c, c + Vector2(-200, 100)])
			await f.pinch(c, 200.0, 420.0)
	await f.seconds(0.5)


func _tap_a_guest() -> void:
	var p: Park = _park()
	var v: ParkView = _view()
	for id: int in p.guests.ids:
		var at: Variant = v.crowd.guest_position(id, 0.0)
		if at == null:
			continue
		var s: Vector2 = v.camera().to_screen(at as Vector3)
		if _tools().free_view().has_point(s):
			await f.tap(s)
			await f.seconds(0.6)
			return
	print("FH| no guest in view to tap")


## Closes the tool bar (Cancel) when a tool is still active: after Place the same
## thing stays in hand, and the HUD buttons are hidden until it is put away.
func _close_tool() -> void:
	var bar: UiToolBar = _bar()
	if bar != null and bar.cancel_button != null and bar.cancel_button.is_visible_in_tree():
		print("FH| a tool is still in hand: tapping Cancel")
		await f.tap_button(bar.cancel_button)
		await f.seconds(0.5)


func _stall_or_item(chip: String, card_words: String, tile: Vector2i, along_x_m: float) -> void:
	await _close_tool()
	await _tap("Build")
	await _tap(chip)
	await _card(card_words)
	await _dump("stall_ghost")
	await _tap_tile(tile, along_x_m)
	await _confirm()


# The second part: a campaign park ------------------------------------------------

## From the front door to the campaign list.
func _to_campaign() -> void:
	_step("to the campaign")
	await f.tap_text("Play")
	await f.seconds(1.0)
	print("FH| play screen shows: ", ", ".join(f.words_on_screen()))
	await f.shot("play_screen")
	print("FH| labels: ", " | ".join(f.all_label_texts()))
	var why: String = await f.tap_words("Campaign")
	await f.seconds(1.0)
	await f.shot("campaign_list")
	print("FH| campaign shows: ", ", ".join(f.words_on_screen()))
	print("FH| labels: ", " | ".join(f.all_label_texts()))


func _do_lift() -> void:
	var ride: Ride = _coaster()
	await _ctl("s1")
	await _dump("lift_up")
	for i: int in 24:
		ride = _coaster()
		if ride != null and ride.track != null and ride.track.top() - float(ride.track.station_z) >= 9.0:
			break
		if not await _build_one():
			break
	await _ctl("s0")
	await _build_one()
	await _dump("lift_done")


func _do_drop() -> void:
	var ride: Ride = _coaster()
	await _ctl("t1")
	for i: int in 14:
		ride = _coaster()
		if ride != null and ride.track != null and Tutorial.turned_back(ride):
			break
		if not await _build_one():
			break
	await _dump("turned")
	await _ctl("t0")
	await _ctl("s-1")
	for i: int in 24:
		ride = _coaster()
		if ride != null and ride.track != null and int(ride.track.end_state(true)["z"]) <= ride.track.station_z + Tutorial.GROUND_M + 1:
			break
		if not await _build_one():
			break
	await _ctl("s0")
	await _build_one()
	await _dump("dropped")


func _ctl_reason(id: String) -> String:
	var panel_r: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	if panel_r == null or not panel_r.controls.has(StringName(id)):
		return "no such control"
	var b: UiButton = panel_r.controls[StringName(id)]
	return b.reason if b.disabled else "on"


func _do_close() -> void:
	var panel_c: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	var context: UiButton = panel_c.controls[&"context"]
	print("FH| context button says '%s'" % context.label)
	var why_c: String = await f.tap_button(context)
	print("FH| tap on the context button: '%s'" % why_c)
	await f.seconds(1.0)
	await _dump("closing_1s")
	await f.seconds(6.0)
	await _dump("closing_7s")
	print("FH| context button after 7 s says '%s', build %s" % [context.label, "off: " + (_ctl_reason("build"))])
	await _ctl("build")
	await f.seconds(1.0)
	await _dump("closed")


func _do_test() -> void:
	var panel_t: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	var ctx: UiButton = panel_t.controls[&"context"]
	print("FH| context button says '%s'" % ctx.label)
	await f.tap_button(ctx)
	var ride_t: Ride = _coaster()
	await f.until(func() -> bool: return ride_t != null and ride_t.excitement >= 0, 150.0)
	await _dump("tested")


func _park_phase() -> void:
	_step("park phase")
	await f.seconds(1.0)
	if true:
		var why: String = ""
		if not _next_opened:
			if _phase != "park" and not _campaign_open:
				await _leave_to_front()
				await _to_campaign()
			why = await f.tap_words("Clover Meadow", true)
			print("FH| Clover Meadow card: ", why)
			await f.seconds(1.5)
		await _dump("clover_sheet")
		print("FH| labels: ", " | ".join(f.all_label_texts()))
		why = await _tap("Start")
		if why != "":
			why = await _tap("Play")
		await f.seconds(3.0)
		await _dump("clover_start")
	if _park_screen() == null:
		f.finding("Critical", "ui-dev", "Clover Meadow did not open", "No park screen after the Play tap.", await f.shot("no_clover"))
		return
	var p: Park = _park()
	print("FH| clover: %d rides, %d paths, %d stalls, cash %d, %d guests" % [p.rides.ids.size(), p.world.paths.ids.size(), p.stalls.ids.size(), p.finance.cash, p.guests.in_park])
	print("FH| screen: ", ", ".join(f.words_on_screen()))
	await _run_tasks()


## Back to the front door from a park, through the menu, the way a player does.
func _leave_to_front() -> void:
	await _close_tool()
	if _park_screen() == null:
		return
	await _tap("Menu")
	await _dump("menu")
	await _tap("Save and leave")
	await f.seconds(2.0)


# The tasks of the second part -----------------------------------------------------

func _task(name_text: String, work: Callable) -> void:
	_step("task: " + name_text)
	f.reset_count()
	var t0: int = Time.get_ticks_msec()
	await work.call()
	print("TASK| %s | %d touches | %d s" % [name_text, f.counted, (Time.get_ticks_msec() - t0) / 1000])
	await _clear()


## Dismisses what a task may have left open: a dialog, a tool in hand, a panel.
func _clear() -> void:
	for i: int in 3:
		if f.button("Not yet") != null:
			await _tap("Not yet")
		if f.button("Draw it myself") != null:
			await _tap("Draw it myself")
		await _close_tool()
		var x: UiButton = f.icon_button("close")
		if x != null and f.covered_by(x) == null:
			await f.tap_button(x)
			await f.seconds(0.5)
		if f.button("Back") != null and f.covered_by(f.button("Back")) == null:
			await _tap("Back")
	await f.seconds(0.3)


## Taps a card's button, scrolling the list with a finger first. Says what it did.
func _press(b: UiButton) -> String:
	var up: Node = b.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	var before: String = ""
	if up != null:
		var box: ScrollContainer = up as ScrollContainer
		before = "button %s, box %s, scroll %d of %d" % [b.get_global_rect(), box.get_global_rect(), box.scroll_vertical, int(box.get_v_scroll_bar().max_value)]
	var named: String = b.label
	var why: String = await f.tap_button(b)
	print("FH| press '%s': %s%s" % [named, "ok" if why == "" else why, (" (" + before + ")") if before != "" else ""])
	return why


func _first_card_button() -> UiButton:
	var best: UiButton = null
	for n: Node in f.all_nodes():
		var b: UiButton = n as UiButton
		if b == null or not b.is_visible_in_tree() or b.disabled or b == _bar().confirm_button:
			continue
		if not (b.label.begins_with("Place") or b.label == "New track"):
			continue
		var r: Rect2 = b.get_global_rect()
		if best == null or r.position.x < best.get_global_rect().position.x - 4.0:
			best = b
	return best


func _run_tasks() -> void:
	await _task("a flat ride, queue and exit path drawn by hand", _t_flat_ride)
	await _task("a stall", _t_stall)
	await _task("hire staff", _t_staff)
	await _task("a ride price", _t_prices)
	await _task("a coaster from a saved design", _t_design)
	await _task("a coaster piece by piece", _t_coaster)
	await _task("marketing", _t_marketing)
	await _task("scenery by painting", _t_paint)
	await _task("a wall row", _t_wall)
	await _task("save, leave, continue", _t_save_leave)
	await _task("start the second park, Brookside Commons", _t_second_park)
	await _task("a loan", _t_loan)
	await _task("research", _t_research)


func _nearest_path(from: Vector2i) -> Vector2i:
	var p: Park = _park()
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = 1 << 30
	for id: int in p.world.paths.ids:
		var n: PathNode = p.world.paths.node(id)
		if n.kind != PathNode.KIND_PATH:
			continue
		var d: int = absi(n.tile.x - from.x) + absi(n.tile.y - from.y)
		if d < best_d:
			best_d = d
			best = n.tile
	return best


func _t_flat_ride() -> void:
	var p: Park = _park()
	var before: int = p.rides.ids.size()
	await _tap("Build")
	await f.seconds(0.6)
	await _tap("Gentle")
	await f.seconds(0.6)
	var go: UiButton = _first_card_button()
	await _dump("flat_list")
	if go == null:
		f.finding("High", "ui-dev", "No ride card to place in the Gentle list", "The Build sheet showed no Place button on the Gentle tab.", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.6)
	await _dump("flat_ghost")
	await _confirm()
	await _dump("flat_entrance")
	await _confirm()
	await _dump("flat_exit")
	await _confirm()
	await f.seconds(0.8)
	await _dump("flat_offer")
	if p.rides.ids.size() <= before:
		f.finding("High", "ui-dev", "The flat ride was not placed", "Place, entrance and exit taps left the ride count at %d." % before, f.last_shot)
		return
	var ride: Ride = p.rides.ride(p.rides.ids[p.rides.ids.size() - 1])
	var why: String = await _tap("Draw it myself")
	if why != "":
		print("FH| no 'Draw it myself' card: %s" % why)
		return
	var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
	var goal: Vector2i = _nearest_path(front)
	print("FH| drawing the queue from %s to the path at %s" % [front, goal])
	await _bring(front)
	await f.drag([_tile_screen(ride.entrance), _tile_screen(goal)], 16)
	await f.seconds(0.8)
	await _dump("flat_queue_drawn")
	await _confirm()
	await f.seconds(0.8)
	await _dump("flat_exit_path")
	await _confirm()
	await _dump("flat_connected")
	var problem: String = RideLink.problem(p, ride)
	print("FH| ride link problem after drawing: '%s'" % problem)
	if problem != "":
		f.finding("High", "ui-dev", "Drawing the queue and exit by hand did not connect the ride", "RideLink.problem says '%s'." % problem, f.last_shot)
	if f.button("Open it") != null:
		await _tap("Open it")
		await _dump("flat_opened")


func _t_stall() -> void:
	var p: Park = _park()
	var before: int = p.stalls.ids.size()
	var near: Vector2i = _nearest_path(Vector2i(10, 10))
	var tries: Array[Vector2i] = []
	for id: int in p.world.paths.ids:
		var n: PathNode = p.world.paths.node(id)
		if n.kind != PathNode.KIND_PATH:
			continue
		for d: int in 4:
			var t: Vector2i = n.tile + World.DIRS[d]
			if p.world.paths.nodes_at(t).is_empty() and tries.size() < 3 and (tries.is_empty() or absi(tries[tries.size() - 1].x - t.x) + absi(tries[tries.size() - 1].y - t.y) > 3):
				tries.append(t)
	for t: Vector2i in tries:
		if p.stalls.ids.size() > before:
			break
		await _close_tool()
		await _tap("Build")
		await f.seconds(0.6)
		await _tap("Food and drink")
		await f.seconds(0.6)
		var go: UiButton = _first_card_button()
		if go == null:
			f.finding("High", "ui-dev", "No stall card in Food and drink", "No Place button on the chip.", f.last_shot)
			return
		await _press(go)
		await f.seconds(0.6)
		await _tap_tile(t)
		await _dump("stall_ghost")
		await _confirm()
	await _dump("stall_placed")
	print("FH| stalls %d -> %d" % [before, p.stalls.ids.size()])
	if p.stalls.ids.size() <= before:
		f.finding("Medium", "ui-dev", "A stall beside the path could not be placed by tapping", "Tried %d tiles beside the path. See the picture." % tries.size(), f.last_shot)


func _t_staff() -> void:
	var hud: UiHud = _park_screen().get("hud") as UiHud
	await f.tap_button(hud.guests_button)
	await f.seconds(0.8)
	await _tap("Staff")
	await _dump("staff_page")
	await _tap("Handyman")
	await _tap("Mechanic")
	await _dump("staff_hired")


func _t_prices() -> void:
	var p: Park = _park()
	if p.rides.ids.is_empty():
		return
	var ride: Ride = p.rides.ride(p.rides.ids[p.rides.ids.size() - 1])
	await _bring(ride.tile)
	await f.tap(_tile_screen(ride.tile))
	await f.seconds(0.8)
	await _dump("ride_panel")
	await _tap("Suggest", true)
	await _tap("[Plus]")
	await _dump("ride_price_changed")


func _t_design() -> void:
	var p: Park = _park()
	var before: int = p.rides.ids.size()
	await _tap("Build")
	await f.seconds(0.6)
	await _tap("Designs")
	await f.seconds(0.6)
	await _dump("designs_list")
	print("FH| labels: ", " | ".join(f.all_label_texts()).substr(0, 600))
	var go: UiButton = _first_card_button()
	if go == null:
		f.finding("Medium", "ui-dev", "The Designs tab shows nothing to place", "No Place button on the Designs tab of the Build sheet.", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	await _dump("design_ghost")
	await _confirm()
	await f.seconds(0.8)
	await _dump("design_placed")
	if p.rides.ids.size() <= before:
		f.finding("High", "ui-dev", "The saved design was not placed", "Place left the ride count at %d." % before, f.last_shot)
		return
	var ride: Ride = p.rides.ride(p.rides.ids[p.rides.ids.size() - 1])
	if f.button("Connect for me") != null:
		await _tap("Connect for me")
		await f.seconds(1.0)
		await _dump("design_connected")
	var problem: String = RideLink.problem(p, ride)
	print("FH| design link problem: '%s'" % problem)
	await _tap("Test")
	await _tap("4x")
	await f.until(func() -> bool: return ride.excitement >= 0, 120.0)
	await _dump("design_tested")
	await _tap("1x")
	var op: String = await _tap("Open")
	await f.seconds(1.0)
	await _dump("design_opened")
	print("FH| design ride state %d, problem '%s'" % [ride.state, RideLink.problem(p, ride)])


func _t_coaster() -> void:
	await _tap("Build")
	await f.seconds(0.6)
	await _tap("Coasters")
	await f.seconds(0.6)
	var go: UiButton = _first_card_button()
	if go == null:
		f.finding("High", "ui-dev", "No coaster card on the Coasters chip", "No New track button.", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.8)
	await _dump("coaster_station_ghost")
	await _confirm()
	await f.seconds(0.5)
	var ride: Ride = _coaster()
	if ride == null or ride.track == null:
		f.finding("High", "ui-dev", "The station was not built", "Place in the coaster builder did not make a track.", f.last_shot)
		return
	await _do_lift()
	await _do_drop()
	await _do_close()
	await _do_test()
	await _dump("coaster_done")
	var panel_x: UiTrackPanel = _park_screen().get("track_panel") as UiTrackPanel
	if panel_x != null and panel_x.controls.has(&"close"):
		await _ctl("close")
		await f.seconds(1.0)
		await _dump("coaster_left")


func _t_second_park() -> void:
	await _leave_to_front()
	await _to_campaign()
	var why: String = await f.tap_words("Brookside Commons", true)
	await f.seconds(1.5)
	await _dump("brookside_sheet")
	await _tap("Start")
	await f.seconds(3.0)
	await _dump("brookside_start")
	if _park_screen() == null:
		f.finding("High", "ui-dev", "Brookside Commons did not open", why, f.last_shot)


func _t_loan() -> void:
	if _park_screen() == null:
		return
	await f.tap_button((_park_screen().get("hud") as UiHud).cash_button)
	await f.seconds(0.8)
	await _dump("finance_page")
	print("FH| finance labels: ", " | ".join(f.all_label_texts()))
	var cash0: int = _park().finance.cash
	var why: String = await _tap("Borrow", true)
	await _dump("loan_card")
	print("FH| loan: %s, cash %d -> %d, loan owed %d" % ["tapped" if why == "" else why, cash0, _park().finance.cash, _park().finance.loan])
	if why != "":
		f.finding("Medium", "ui-dev", "No Borrow button on the Finance page of Brookside Commons", why, f.last_shot)


func _t_research() -> void:
	if _park_screen() == null:
		return
	await _manage_tab("Research")
	await _dump("research_page")
	print("FH| labels: ", " | ".join(f.all_label_texts()).substr(0, 900))


func _t_marketing() -> void:
	await _manage_tab("Marketing")
	await _dump("marketing_page")
	print("FH| labels: ", " | ".join(f.all_label_texts()).substr(0, 900))
	await _tap("Start")
	await f.seconds(0.8)
	await _dump("marketing_started")


func _manage_tab(tab: String) -> void:
	if f.button("Staff") == null:
		await f.tap_button((_park_screen().get("hud") as UiHud).guests_button)
		await f.seconds(0.8)
	var why: String = await _tap(tab)
	if why != "":
		f.finding("Medium", "ui-dev", "No %s tab on the manage page" % tab, why, f.last_shot)


func _t_paint() -> void:
	await _tap("Scenery")
	await f.seconds(0.6)
	await _dump("scenery_sheet")
	print("FH| labels: ", " | ".join(f.all_label_texts()).substr(0, 600))
	var go: UiButton = _first_card_button()
	if go == null:
		f.finding("Medium", "ui-dev", "No scenery card to place", "No Place button on the Scenery sheet.", f.last_shot)
		return
	await _press(go)
	await f.seconds(0.6)
	await _dump("scenery_ghost")
	if _bar().paint_button != null and _bar().paint_button.is_visible_in_tree():
		await f.tap_button(_bar().paint_button)
	else:
		f.finding("Low", "ui-dev", "No Paint switch for the first tree", "The tool bar shows no Paint switch.", f.last_shot)
	var c: Vector2 = _tools().free_view().get_center()
	await f.drag([c + Vector2(-300, 100), c + Vector2(100, 250), c + Vector2(300, 100)], 16)
	await f.seconds(0.6)
	await _dump("scenery_painted")
	await _confirm()


func _t_wall() -> void:
	await _tap("Scenery")
	await f.seconds(0.6)
	var why: String = await _tap("Wall", true)
	if why != "":
		why = await _tap("Fence", true)
	await f.seconds(0.6)
	await _dump("wall_list")
	var go: UiButton = _first_card_button()
	if go == null:
		f.finding("Medium", "ui-dev", "No wall chip or card in the Scenery sheet", why, f.last_shot)
		return
	await _press(go)
	await f.seconds(0.6)
	var c: Vector2 = _tools().free_view().get_center()
	await f.drag([c + Vector2(-300, 0), c + Vector2(300, 0)], 16)
	await f.seconds(0.6)
	await _dump("wall_row")
	await _confirm()


func _t_save_leave() -> void:
	await _tap("Menu")
	await f.seconds(0.6)
	await _dump("pause_menu")
	print("FH| labels: ", " | ".join(f.all_label_texts()).substr(0, 600))
	await _tap("Save")
	await f.seconds(1.0)
	await _dump("saved")
	await _tap("Save and leave")
	await f.seconds(2.0)
	await _dump("after_leave")
	await _tap("Play")
	await f.seconds(1.0)
	await _dump("continue_screen")
	var why: String = await _tap("Continue", true)
	await f.seconds(2.5)
	await _dump("continued")
	if why != "" or _park_screen() == null:
		f.finding("High", "ui-dev", "Continue did not bring the park back", why, f.last_shot)
