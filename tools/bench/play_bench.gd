# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Stutters in normal play. Grows a busy park with the autopilot (Clover
## Meadow, a year), adds rides, stalls and handymen, opens it in the real app
## shell and park screen, and plays it: five minutes at 1x, then one at 4x.
## On the way it brings in what a player meets: day turning to night, rain
## starting, a month end, a news item, a path piece and a tree built through
## the tools, a breakdown, a ride opening and an autosave.
## The bench runs the park screen's frame itself, step by step, the same calls
## UiParkScreen._process makes in the same order (keep _frame() in step with
## it), and times each step from the outside, and the parts of the
## simulation's ticks through Park.probe. Every frame whose script time is
## over the limit prints its steps. At the end a table by step: how many slow
## frames it was big in, its mean there and its worst. Script time runs from
## the tree's own _process (before any node's) to the start of drawing.
## Needs a window. From the repo root:
##     bash scripts/gpu.sh 1500 --path . --resolution 934x778 --audio-driver Dummy -s res://tools/bench/play_bench.gd -- quality=high
## Options after "--": quality=high|low, limit=<ms> (default 12), one_x=<s>
## and four_x=<s> (default 300 and 60), months=<n> (default 12), quiet=1
## (only the table). Saves go to a folder of the bench's own. 934x778 dp is
## the open Fold5.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const ViewQuality = preload("res://src/render/view_quality.gd")

var args: Dictionary = {}
var park: Park
var shell: UiAppShell
var screen: UiParkScreen
var limit_ms: float = 12.0
## step -> [slow frames it took 2 ms or more in, total ms in those, worst ms]
var by_label: Dictionary[String, Array] = {}
var slow_frames: int = 0
var frame_ms: PackedFloat32Array = PackedFloat32Array()
var closed_ride: int = -1
## This frame's times in microseconds by step.
var parts: Dictionary[String, int] = {}
var _proc_start: int = 0
var _proc_prev: int = 0
var _pre_draw: int = 0
var _sim_last: int = 0
var _last_frame: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	limit_ms = float(args.get("limit", "12"))
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre_draw = Time.get_ticks_usec())
	_run.call_deferred()


func _process(_delta: float) -> bool:
	_proc_prev = _proc_start
	_proc_start = Time.get_ticks_usec()
	return false


## For a bench built on this one: runs before the park screen opens.
func _before_open() -> void:
	pass


## For a bench built on this one: adds its own times to parts each frame.
func _more_parts() -> void:
	pass


func _run() -> void:
	SaveStore.use_dev_folder("play_bench")
	SaveStore.make_dirs()
	var t0: int = Time.get_ticks_msec()
	_grow()
	print("PLAY park grown in %d s: guests %d rides %d stalls %d staff %d tick %d" % [(Time.get_ticks_msec() - t0) / 1000,
		park.guests.ids.size(), park.rides.ids.size(), park.stalls.ids.size(), park.staff.ids.size(), park.clock.tick])
	_before_open()
	shell = UiAppShell.new()
	root.add_child(shell)
	for f: int in 3:
		await process_frame
	shell._open_named(park, false)
	screen = shell.park_screen
	if screen == null:
		print("PLAY the park screen did not open")
		quit(2)
		return
	# The bench runs the screen's frame (see _frame()).
	screen.set_process(false)
	screen.view.set_quality(ViewQuality.Level.LOW if str(args.get("quality", "high")) == "low" else ViewQuality.Level.HIGH)
	# A ride to open later on.
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.track == null and r.state == Ride.State.OPEN:
			park.execute(RideArea.ride_close(id))
			closed_ride = id
			break
	park.probe = _sim_part
	_last_frame = Time.get_ticks_usec()
	for f: int in 30:
		await process_frame
		_frame()
	await _play("1x", 1, float(args.get("one_x", "300")), true)
	await _play("4x", 4, float(args.get("four_x", "60")), false)
	_report()
	quit(0)


## Park.probe: part i of a tick has just run, timed from the end of the last.
func _sim_part(i: int) -> void:
	var now: int = Time.get_ticks_usec()
	var key: String = "  sim %s" % Park.PROBE_PARTS[clampi(i, 0, Park.PROBE_PARTS.size() - 1)]
	parts[key] = int(parts.get(key, 0)) + now - _sim_last
	_sim_last = now


func _lap(step: String, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	parts[step] = int(parts.get(step, 0)) + now - since
	return now


## One frame of the park screen: what UiParkScreen._process does, in its
## order, each step timed.
func _frame() -> void:
	var now: int = Time.get_ticks_usec()
	var delta: float = clampf(float(now - _last_frame) / 1000000.0, 0.0, 0.25)
	_last_frame = now
	var s: UiParkScreen = screen
	var t: int = Time.get_ticks_usec()
	_sim_last = t
	var events: Array[Dictionary] = s.runner.advance(delta)
	t = _lap("runner.advance (ticks)", t)
	s.view.update_view(s.runner.fraction(), events, delta)
	t = _lap("view.update_view", t)
	var rig: CameraRig = s.view.camera()
	if s.audio != null and rig != null:
		s.audio.set_ride_view(s.view.is_riding(), s.view.ride_camera().eye().origin, s.view.ride_camera().speed_mps, s.view.ride_camera().ride_id)
		s.audio.update_audio(events, rig.focus, rig.zoom_dp, delta)
	t = _lap("audio.update_audio", t)
	if not events.is_empty():
		s._take_events(events)
	t = _lap("screen._take_events", t)
	s.hud.toast_covered = s.has_layer()
	s.hud.tick_toast(delta)
	s._update_next()
	t = _lap("hud toast and next step", t)
	s._watch_cash()
	s._build_autosave()
	t = _lap("cash and autosave", t)
	s._timer += delta
	if s._timer >= UiParkScreen.REFRESH_S:
		s._timer = 0.0
		s._refresh()
		s._slow_checks()
	t = _lap("screen._refresh and _slow_checks", t)


## The busy park: the autopilot's Clover Meadow, grown so that a month ends
## about 200 s into the 1x part and dusk falls inside it. A month before the
## end more flat rides and stalls go in by the autopilot's own placing, so
## the park has 10 rides or more, and handymen are hired.
func _grow() -> void:
	park = ParkSetup.new_park(1, ParkSetup.SLICE)
	var months: int = int(args.get("months", "12"))
	var t0: int = park.clock.tick
	var run: int = months * SimClock.TICKS_PER_MONTH
	for k: int in range(months, months + 6):
		var end: int = t0 + k * SimClock.TICKS_PER_MONTH
		var start: int = end - 4000
		var dusk: bool = false
		for t: int in range(start + 1200, start + 4800, 100):
			if DayNight.darkness(t) < 0.5 and DayNight.darkness(t + 100) >= 0.5:
				dusk = true
		if dusk:
			run = start - t0
			break
	var bot: RefCounted = Autopilot.new()
	bot.run(park, run - SimClock.TICKS_PER_MONTH)
	_more_rides(bot)
	for k: int in 3:
		park.execute(StaffArea.staff_hire("handyman"))
	bot.run(park, SimClock.TICKS_PER_MONTH)
	park.events.drain()


## Flat rides along the autopilot's ride row, then in a row of the bench's
## own south of the crossbar (gates facing it), and stalls on the crossbar,
## until the park has 12 rides. The bench pays for them.
func _more_rides(bot: RefCounted) -> void:
	park.finance.cash += 100000000
	var consts: Dictionary = Autopilot.get_script_constant_map()
	var cross: int = int(consts.get("CROSSBAR_Y", 30))
	var flats: Array[String] = []
	for id: String in park.defs.rides:
		var d: RideDef = park.defs.rides[id]
		if d.kind == "flat" and d.track.is_empty() and d.mode != "boat_hire":
			flats.append(id)
	flats.sort()
	var k: int = 0
	for x: int in range(28, park.world.width - 6, 6):
		if park.rides.ids.size() >= 12 or flats.is_empty():
			break
		var key: String = "bench_%d" % x
		bot.call("_flat_ride", park, key, flats[k % flats.size()], x)
		k += 1
		var named: Dictionary = bot.get("named_rides")
		if named.has(key):
			park.execute(RideArea.ride_open(int(named[key])))
	var x2: int = 2
	while x2 < park.world.width - 6 and park.rides.ids.size() < 12 and not flats.is_empty():
		var def: RideDef = park.defs.ride(flats[k % flats.size()])
		k += 1
		var w: int = def.footprint.x
		var top: int = cross + 3
		var body: Array = []
		for yy: int in def.footprint.y:
			for xx: int in w:
				body.append(Vector2i(x2 + xx, top + yy))
		bot.call("_clear_tiles", park, body + [Vector2i(x2, cross + 1), Vector2i(x2, cross + 2), Vector2i(x2 + w - 1, cross + 1), Vector2i(x2 + w - 1, cross + 2)], 8)
		var placed: CommandResult = park.execute(RideArea.ride_place(def.id, x2, top, 0))
		if placed.ok:
			var id: int = int(placed.data.get("id", 0))
			park.execute(RideArea.ride_gate(id, "entrance", x2, cross + 2, 0))
			park.execute(RideArea.ride_gate(id, "exit", x2 + w - 1, cross + 2, 0))
			bot.call("_lay_path", park, [Vector2i(x2, cross + 1)], PathNode.KIND_QUEUE)
			bot.call("_lay_path", park, [Vector2i(x2 + w - 1, cross + 1)], PathNode.KIND_PATH)
			park.execute(RideArea.ride_open(id))
			x2 += w + 2
		else:
			x2 += 2
	var stalls: Array = park.defs.stalls.keys()
	stalls.sort()
	var placed_stalls: int = 0
	for x: int in range(28, park.world.width - 4, 4):
		if placed_stalls >= 6:
			break
		var before: int = park.stalls.ids.size()
		bot.call("_stall", park, str(stalls[placed_stalls % stalls.size()]), x, cross + 1, 0)
		if park.stalls.ids.size() > before:
			placed_stalls += 1


func _play(phase: String, speed: int, seconds: float, script_events: bool) -> void:
	screen.set_speed(speed)
	var start: int = Time.get_ticks_msec()
	var done: Dictionary = {}
	var last: int = Time.get_ticks_usec()
	var f: int = 0
	while float(Time.get_ticks_msec() - start) / 1000.0 < seconds:
		var s: float = float(Time.get_ticks_msec() - start) / 1000.0
		await process_frame
		parts = {}
		var t: int = Time.get_ticks_usec()
		if script_events:
			_events_at(s, done)
		_lap("bench events (finding a spot, tools, news, save)", t)
		_frame()
		_more_parts()
		var frame_parts: Dictionary[String, int] = parts
		# The last frame's times, now that it has been drawn.
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		var wall: float = float(now - last) / 1000.0
		last = now
		var script_ms: float = float(_pre_draw - _proc_start) / 1000.0
		frame_ms.append(wall)
		f += 1
		if f < 5 or script_ms <= limit_ms:
			continue
		slow_frames += 1
		var rows: Array[Array] = []
		for step: String in frame_parts:
			var ms: float = float(frame_parts[step]) / 1000.0
			if ms >= 1.0:
				rows.append([ms, step])
			if ms >= 2.0:
				var e: Array = by_label.get(step, [0, 0.0, 0.0])
				e[0] = int(e[0]) + 1
				e[1] = float(e[1]) + ms
				e[2] = maxf(float(e[2]), ms)
				by_label[step] = e
		rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		if not args.has("quiet"):
			var text: String = ""
			for r: Array in rows.slice(0, 10):
				text += "\n      %6.1f  %s" % [float(r[0]), str(r[1])]
			print("PLAY slow %s f=%d at %.1f s tick %d script %.1f ms frame %.1f ms%s" % [phase, f, s, park.clock.tick, script_ms, wall, text])


## The scripted moments of the 1x part, each once, by seconds since its start.
func _events_at(s: float, done: Dictionary) -> void:
	var due: Array = [
		[5.0, "rain"], [15.0, "news"], [30.0, "path"], [45.0, "tree"], [90.0, "breakdown"], [120.0, "open"], [150.0, "autosave"],
	]
	for d: Array in due:
		if s < float(d[0]) or done.has(d[1]):
			continue
		done[d[1]] = true
		print("PLAY event %s at %.1f s tick %d" % [d[1], s, park.clock.tick])
		match str(d[1]):
			"rain":
				# Rain from the next day end on, as the weather would bring it.
				park.weather.next_kind = Weather.Kind.LIGHT_RAIN
			"news":
				screen.add_news("The bench says hello: a test news item.", true)
			"path":
				var cmd: Dictionary = _free_path()
				if not cmd.is_empty():
					var t: int = Time.get_ticks_usec()
					var ok: bool = screen.tools.run(cmd, "Path", -1).ok
					_lap("  of which tools.run (the build itself)", t)
					print("PLAY path built: ", ok)
			"tree":
				var cmd: Dictionary = _free_tree()
				if not cmd.is_empty():
					var t: int = Time.get_ticks_usec()
					var ok: bool = screen.tools.run(cmd, "Tree", -1).ok
					_lap("  of which tools.run (the build itself)", t)
					print("PLAY tree built: ", ok)
			"breakdown":
				for id: int in park.rides.ids:
					var r: Ride = park.rides.ride(id)
					if r.state == Ride.State.OPEN and park.rides.break_now(park, r):
						print("PLAY broke ride ", id)
						break
			"open":
				if closed_ride >= 0:
					print("PLAY opened ride: ", screen.tools.run(RideArea.ride_open(closed_ride), "Open", closed_ride).ok)
			"autosave":
				print("PLAY autosave: ", screen.autosave_now())


## A path piece next to an existing path that the park would build.
func _free_path() -> Dictionary:
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		for d: Vector2i in World.DIRS:
			var t: Vector2i = n.tile + d
			var cmd: Dictionary = WorldArea.path_place([[t.x, t.y, n.z, -1]], PathNode.KIND_PATH, "paved")
			if park.check(cmd).ok:
				return cmd
	return {}


## A tree on a free tile near the middle of the park.
func _free_tree() -> Dictionary:
	var w: World = park.world
	for r: int in range(2, 30):
		for y: int in range(w.height / 2 - r, w.height / 2 + r):
			for x: int in [w.width / 2 - r, w.width / 2 + r]:
				var cmd: Dictionary = WorldArea.scenery_place("tree_maple", x, y, 0)
				if park.check(cmd).ok:
					return cmd
	return {}


func _report() -> void:
	var sorted: PackedFloat32Array = frame_ms.duplicate()
	sorted.sort()
	var mean: float = 0.0
	for v: float in sorted:
		mean += v
	mean /= maxf(1.0, float(sorted.size()))
	print("PLAY frames %d mean %.2f ms p95 %.2f ms p99 %.2f ms worst %.1f ms; slow (script over %.0f ms) %d" % [sorted.size(), mean,
		sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)], sorted[sorted.size() - 1], limit_ms, slow_frames])
	var rows: Array[Array] = []
	for step: String in by_label:
		var e: Array = by_label[step]
		rows.append([int(e[0]), float(e[1]) / float(e[0]), float(e[2]), step])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	print("PLAY by label: slow frames it took 2 ms or more in, mean ms there, worst ms")
	for r: Array in rows.slice(0, 60):
		print("PLAY  %5d  %6.1f  %6.1f  %s" % [r[0], r[1], r[2], r[3]])
