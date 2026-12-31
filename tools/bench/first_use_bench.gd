# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## How fast parks open, and what hitches the first time something appears.
## Needs a window and a user data folder of its own, so that the shader and pipeline cache starts
## cold, like a first install. From the repo root (or a clean imported copy of it), one window at
## a time, through the gpu lock:
##     APPDATA=$TEMP/fu_cold bash scripts/gpu.sh 900 --path . --resolution 934x778 --audio-driver Dummy -s res://tools/bench/first_use_bench.gd -- part=a
## Run it again with the same APPDATA for the warm numbers. tools/bench/first_use.sh does the
## runs and the start of the exported exe, and keeps the logs.
## Options after "--": part=a|b|c|all (default all), parks=<n>, months=<n>, orphans=1.
##   part c: only the tap on Play with the library still to load (a fresh process each time).
##   part a: the door, opening parks, the first uses, the models. part b: parks opened and closed
##   in a row, with the memory after each (parks=<n> of the ten, default 10), orphans=1 ends it
##   with the orphan nodes. gpu.sh takes a lock over after 15 minutes, so part a and part b are
##   run one after the other. months=<n> is how long the autopilot grows the busy park (8).
##
## Lines start with "FU":
##   PARKS   the steps of opening a new park (simulation side, view side, screen, first frame) for
##           a small and two big maps, and of loading a saved busy park; the library load.
##   HITCH   the first time each effect, panel, sheet and view appears, in the park screen with its
##           clock running. Per row: the call itself, the first frame, the worst of the next 9 and
##           of the 30 or more after, the frames over 33 ms, the quiet frame time. HITCH! rows
##           (in the closing list) are the ones over 60 ms.
##   MODELS  how long each model builder takes the first time (rides, stalls, scenery).
##   MEMORY  counters and the process working set at the door, in a busy park, and after each park.
##   CALIB   a fixed bit of work, to compare how busy the PC was between runs.
## It runs from source, so scripts are compiled when first named: the start of the app itself is
## measured on the exported exe (first_use.sh, win_drive.sh), not here.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
## A frame over this is a hitch. The bench PC runs other work and shows a spike of 45 to 52 ms (three
## frames) about once in 25 frames even when nothing happens (the idle rows), so the report lists
## only what goes past 60.
const FLOOR_MS: float = 60.0
const FireworksKinds: GDScript = preload("res://src/render/fireworks_view.gd")
const OverlayKinds: GDScript = preload("res://src/render/overlay_view.gd")

var args: Dictionary = {}
var shell: UiAppShell
var screen: UiParkScreen
var lib: DefLibrary
var park: Park
var _last_post: int = 0
var _recent: PackedFloat32Array = PackedFloat32Array()
var _t0: int = 0
var hitch_rows: Array[Dictionary] = []
var mem_rows: Array[Dictionary] = []
var _pid: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_t0 = Time.get_ticks_msec()
	_pid = OS.get_process_id()
	_run.call_deferred()


## One frame, drawn: the wall time since the last one, in ms. A long piece of work done between
## two calls lands in the first frame after it, which is where a player would feel it.
func _frame() -> float:
	await process_frame
	await RenderingServer.frame_post_draw
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_post) / 1000.0
	_last_post = now
	_recent.append(ms)
	if _recent.size() > 60:
		_recent = _recent.slice(_recent.size() - 60)
	return ms


## A fixed bit of work, to compare how busy the PC was between runs (a quiet PC gives the least).
func _calibrate() -> void:
	var t: int = Time.get_ticks_usec()
	var x: int = 0
	for i: int in 3000000:
		x = (x + i * 7) % 1000003
	print("FU CALIB 3 million loop steps: %.0f ms (check %d)" % [float(Time.get_ticks_usec() - t) / 1000.0, x])


func _frames(n: int) -> void:
	for i: int in n:
		await _frame()


func _quiet() -> float:
	if _recent.is_empty():
		return 16.7
	var copy: PackedFloat32Array = _recent.duplicate()
	copy.sort()
	return copy[copy.size() / 2]


## Runs trigger now, then watches the frames after it.
func _watch(label: String, trigger: Callable, frames: int = 40) -> void:
	var quiet: float = _quiet()
	var t: int = Time.get_ticks_usec()
	trigger.call()
	var call_ms: float = float(Time.get_ticks_usec() - t) / 1000.0
	var f: PackedFloat32Array = PackedFloat32Array()
	for i: int in frames:
		f.append(await _frame())
	var next9: float = 0.0
	var rest: float = 0.0
	var over: int = 0
	for i: int in f.size():
		if i >= 1 and i < 10:
			next9 = maxf(next9, f[i])
		elif i >= 10:
			rest = maxf(rest, f[i])
		if f[i] > 33.0:
			over += 1
	var row: Dictionary = {"label": label, "call": call_ms, "first": f[0], "next9": next9, "rest": rest, "over": over, "quiet": quiet}
	hitch_rows.append(row)
	print("FU HITCH %-44s call %6.1f first %6.1f next9 %6.1f rest %6.1f over33 %2d quiet %5.1f" % [label, call_ms, f[0], next9, rest, over, quiet])


func _run() -> void:
	print("FU start: engine up %d ms, pid %d, windowed %s" % [Time.get_ticks_msec() - _t0, _pid, str(DisplayServer.get_name())])
	_last_post = Time.get_ticks_usec()
	SaveStore.use_dev_folder("first_use_bench")
	SaveStore.make_dirs()
	# ---- The front door ------------------------------------------------------------------------
	_calibrate()
	var t: int = Time.get_ticks_usec()
	shell = UiAppShell.new()
	root.add_child(shell)
	print("FU PARKS shell built and added: %.0f ms" % (float(Time.get_ticks_usec() - t) / 1000.0))
	_last_post = Time.get_ticks_usec()
	var first: float = await _frame()
	print("FU PARKS front door first frame: %.0f ms" % first)
	await _frames(60)
	await _memory("front door")
	if str(args.get("part", "all")) == "c":
		# Tap Play on a door whose library is not loaded yet, as a player does.
		var tc: int = Time.get_ticks_usec()
		shell.show_screen(UiAppShell.Screen.START)
		var made_ms: float = float(Time.get_ticks_usec() - tc) / 1000.0
		_last_post = Time.get_ticks_usec()
		var drawn_ms: float = await _frame()
		print("FU PARKS tap Play, library not loaded yet: the screen is built in %.0f ms, its first frame is drawn %.0f ms after that" % [made_ms, drawn_ms])
		quit(0)
		return
	# ---- Library ---------------------------------------------------------------------------------
	t = Time.get_ticks_usec()
	lib = shell._library()
	_last_post = Time.get_ticks_usec()
	print("FU PARKS definitions (from source, so with the compiling of the scripts it names; data/*.json, %d rides, %d stalls, %d scenery, %d scenarios): %.0f ms" % [lib.rides.size(), lib.stalls.size(), lib.scenery.size(), lib.scenarios.size(), float(Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	var again: DefLibrary = DefLoader.new().load_all()
	print("FU PARKS definitions a second time (the scripts are compiled now, so this is the loading itself): %.0f ms (%d rides)" % [float(Time.get_ticks_usec() - t) / 1000.0, again.rides.size()])
	_last_post = Time.get_ticks_usec()
	# Tap Play: the screen that lists the parks.
	t = Time.get_ticks_usec()
	shell.show_screen(UiAppShell.Screen.START)
	var built_ms: float = float(Time.get_ticks_usec() - t) / 1000.0
	_last_post = Time.get_ticks_usec()
	var start_first: float = await _frame()
	print("FU PARKS tap Play (the park list): built %.0f ms, first frame after it %.0f ms" % [built_ms, start_first])
	await _frames(20)
	var part: String = str(args.get("part", "all"))
	if part == "b":
		await _rounds()
		return
	# ---- Opening new parks, small and large ----------------------------------------------------
	var first_open: bool = true
	for id: String in ["clover_meadow_slice", "s11_redrock_canyon", "s20_starlight_exposition"]:
		await _split_open(id)
		await _open_new(id, true, first_open and shell.saves_of(id).is_empty())
		first_open = false
		await _frames(30)
		await _close_park()
	# ---- The busy park, saved and loaded ----------------------------------------------------------
	var grown: Park = _grow(int(args.get("months", "8")))
	t = Time.get_ticks_usec()
	var problem: String = SaveStore.save_park(grown, "fu_busy")
	var save_ms: float = float(Time.get_ticks_usec() - t) / 1000.0
	print("FU PARKS save of the busy park (%d guests, %d rides, %d stalls, %d staff): %.0f ms %s" % [grown.guests.in_park, grown.rides.ids.size(), grown.stalls.ids.size(), grown.staff.ids.size(), save_ms, problem])
	t = Time.get_ticks_usec()
	var loaded: Park = SaveStore.load_park("fu_busy", lib)
	print("FU PARKS SaveStore.load_park of the busy park: %.0f ms" % (float(Time.get_ticks_usec() - t) / 1000.0))
	if loaded == null:
		print("FU the busy park did not load")
		quit(2)
		return
	await _open_loaded(loaded, "busy park")
	await _frames(40)
	await _memory("busy park open")
	park = loaded
	# ---- First uses -----------------------------------------------------------------------------------
	screen.set_speed(1)
	await _frames(60)
	await _effects()
	await _panels()
	await _models()
	await _memory("busy park after the effects")
	await _close_park()
	await _frames(20)
	await _memory("front door again")
	if part == "a":
		_report()
		quit(0)
		return
	await _rounds()


## Ten parks in a row, opened and closed, with the memory after each.
func _rounds() -> void:
	var ids: Array[String] = ["clover_meadow_slice", "s02_brookside_commons", "s05_old_gristmill_fair", "s12_frostline_lodge", "s16_cinderpeak_caldera", "s13_marigold_isles", "s03_pinecone_hollow", "s18_glassridge_heights", "s09_windmill_ridge", "s20_starlight_exposition"]
	for k: int in mini(int(args.get("parks", "10")), ids.size()):
		await _open_new(ids[k], false)
		await _frames(45)
		await _close_park()
		await _frames(10)
		await _memory("after park %d (%s)" % [k + 1, ids[k]])
	if args.has("orphans"):
		print("FU ORPHANS nodes that belong to no tree now (the list below is from the engine):")
		Node.print_orphan_nodes()
		for id: int in Node.get_orphan_node_ids():
			var n: Node = instance_from_id(id) as Node
			if n != null:
				print("FU ORPHAN %s name %s children %d script %s text %s" % [n.get_class(), n.name, n.get_child_count(), str(n.get_script().resource_path) if n.get_script() != null else "-", _some_text(n)])
	_report()
	quit(0)


# ---- Parks -------------------------------------------------------------------------------------------

## Opens a new park the way the Play path does. The first one of a run goes through
## UiAppShell.new_park (with its "Opening" frame), the rest straight to _begin_new.
func _open_new(id: String, verbose: bool, through_play: bool = false) -> void:
	if not lib.scenarios.has(id):
		print("FU no scenario ", id)
		return
	_last_post = Time.get_ticks_usec()
	var t0: int = Time.get_ticks_usec()
	if through_play:
		shell.new_park(id)
		var guard: int = 0
		while (shell.park_screen == null or not is_instance_valid(shell.park_screen) or shell.park_screen.view == null) and guard < 600:
			await _frame()
			guard += 1
	else:
		shell._begin_new(id)
	var t1: int = Time.get_ticks_usec()
	screen = shell.park_screen
	if screen == null:
		print("FU the park screen did not open for ", id)
		return
	park = screen.park
	_last_post = Time.get_ticks_usec()
	var first: float = await _frame()
	var t2: int = Time.get_ticks_usec()
	if verbose:
		print("FU PARKS open %-26s map %dx%d via %s: park screen built %5.0f ms, first frame drawn %5.0f ms, all %5.0f ms" % [id, park.world.width, park.world.height, "Play (new_park)" if through_play else "_begin_new", float(t1 - t0) / 1000.0, first, float(t2 - t0) / 1000.0])


## The parts of an open that can be told apart from outside: the simulation side (Park.new and
## the scenario start) and the picture of it (a ParkView on its own, no screen around it).
func _split_open(id: String) -> void:
	var def: ScenarioDef = lib.scenarios.get(id)
	if def == null:
		return
	var t0: int = Time.get_ticks_usec()
	var made: Park = Park.new(lib, 1)
	var t1: int = Time.get_ticks_usec()
	made.scenario.start(made, def)
	var t2: int = Time.get_ticks_usec()
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(made)
	var t3: int = Time.get_ticks_usec()
	_last_post = t3
	var first: float = await _frame()
	print("FU PARKS split %-26s map %dx%d: Park.new %4.0f ms, scenario start %4.0f ms, ParkView.show_park %5.0f ms, first frame of it %5.0f ms" % [id, made.world.width, made.world.height, float(t1 - t0) / 1000.0, float(t2 - t1) / 1000.0, float(t3 - t2) / 1000.0, first])
	view.queue_free()
	await _frames(5)


func _open_loaded(loaded: Park, label: String) -> void:
	var t0: int = Time.get_ticks_usec()
	shell._open_named(loaded, false)
	screen = shell.park_screen
	var problem: String = "" if screen != null else "the park screen did not open"
	var t1: int = Time.get_ticks_usec()
	_last_post = t1
	var first: float = await _frame()
	print("FU PARKS open %s (%d x %d, %d guests): screen and view %.0f ms, first frame %.0f ms, in all %.0f ms %s" % [label, loaded.world.width, loaded.world.height, loaded.guests.in_park, float(t1 - t0) / 1000.0, first, float(Time.get_ticks_usec() - t0) / 1000.0, problem])


func _close_park() -> void:
	shell.show_screen(UiAppShell.Screen.FRONT)
	screen = null
	park = null
	await _frame()


## The autopilot's busy Clover Meadow after some months.
func _grow(months: int) -> Park:
	var made: Park = ParkSetup.new_park(1, ParkSetup.SLICE)
	made.finance.cash += 100000000
	var bot: RefCounted = Autopilot.new()
	var t: int = Time.get_ticks_msec()
	bot.run(made, months * SimClock.TICKS_PER_MONTH)
	for k: int in 3:
		made.execute(StaffArea.staff_hire("handyman"))
	made.events.drain()
	print("FU PARKS grown %d months in %d s: %d guests, %d rides, %d stalls" % [months, (Time.get_ticks_msec() - t) / 1000, made.guests.in_park, made.rides.ids.size(), made.stalls.ids.size()])
	return made


# ---- Effects -----------------------------------------------------------------------------------------

func _view() -> ParkView:
	return screen.view


func _effects() -> void:
	var v: ParkView = _view()
	await _watch("idle (nothing new)", func() -> void: pass, 120)
	await _watch("idle (nothing new), again", func() -> void: pass, 120)
	# Night: the clock moves to the middle of the night.
	var night_tick: int = park.clock.tick
	for k: int in range(0, 24 * 60 * 20, 60):
		if DayNight.darkness(park.clock.tick + k) > 0.95:
			night_tick = park.clock.tick + k
			break
	var day_tick: int = park.clock.tick
	await _watch("night falls (lamps, night lights)", func() -> void: park.clock.tick = night_tick, 60)
	await _frames(30)
	await _watch("back to day", func() -> void: park.clock.tick = day_tick + 24 * 60 * 20, 40)
	await _frames(20)
	var climate_before: String = park.weather.climate
	park.weather.climate = "temperate"
	for entry: Array in [["light rain", Weather.Kind.LIGHT_RAIN, 12], ["heavy rain", Weather.Kind.HEAVY_RAIN, 12], ["storm (lightning)", Weather.Kind.STORM, 12], ["snow", Weather.Kind.LIGHT_RAIN, -5], ["heavy snow", Weather.Kind.HEAVY_RAIN, -5]]:
		var kind: int = int(entry[1])
		var temp: int = int(entry[2])
		await _watch("weather: " + str(entry[0]), func() -> void:
			park.weather.kind = kind
			park.weather.temperature = temp, 60)
		await _frames(30)
	park.weather.kind = Weather.Kind.SUNNY
	park.weather.temperature = Weather.PLAIN_TEMPERATURE
	park.weather.climate = climate_before
	await _frames(30)
	# Fireworks: each kind of shell once.
	var center: Vector3 = Vector3(float(park.world.width) * 0.5, 22.0, float(park.world.height) * 0.5)
	var n: int = 0
	for kind: String in FireworksKinds.KINDS:
		var k_name: String = kind
		var seed_n: int = n
		n += 1
		await _watch("fireworks: " + k_name, func() -> void:
			v.preview_launch({"pos": center + Vector3(float(seed_n) * 2.0, 0.0, 0.0), "effect": k_name, "color": "gold", "size": 12.0, "seed": seed_n + 1}), 70)
	await _frames(60)
	await _watch("win confetti (celebrate)", func() -> void: v.celebrate(), 70)
	await _frames(60)
	# The ride camera, on a flat ride and a coaster.
	var flat_id: int = -1
	var coaster_id: int = -1
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.track != null and coaster_id < 0 and v.can_ride(id):
			coaster_id = id
		elif r.track == null and flat_id < 0 and v.can_ride(id):
			flat_id = id
	if flat_id >= 0:
		await _watch("ride camera: flat ride", func() -> void: v.start_ride_view(flat_id), 60)
		await _watch("ride camera: back to the park", func() -> void: v.stop_ride_view(), 40)
	if coaster_id >= 0:
		await _watch("ride camera: coaster", func() -> void: v.start_ride_view(coaster_id), 60)
		await _watch("ride camera: back to the park (2)", func() -> void: v.stop_ride_view(), 40)
	# Views.
	await _watch("see inside", func() -> void: v.set_see_inside(true), 40)
	await _watch("see inside off", func() -> void: v.set_see_inside(false), 20)
	await _watch("underground view", func() -> void: v.set_underground_view(true, center), 50)
	await _watch("underground view off", func() -> void: v.set_underground_view(false), 30)
	for kind: StringName in OverlayKinds.KINDS:
		var k2: StringName = kind
		await _watch("overlay: " + str(k2), func() -> void: v.set_overlay(k2), 30)
	await _watch("overlay off", func() -> void: v.set_overlay(&""), 20)
	await _watch("heights view", func() -> void: v.set_heights_view(true), 30)
	await _watch("heights view off", func() -> void: v.set_heights_view(false), 20)
	await _watch("high contrast", func() -> void: v.set_high_contrast(true), 30)
	await _watch("high contrast off", func() -> void: v.set_high_contrast(false), 20)
	# Ghosts: a model, path tiles, tiles, clears, a gate, the build ring.
	var model_id: String = ""
	for id: String in lib.rides:
		model_id = lib.rides[id].model
		if not model_id.is_empty():
			break
	var cx: float = float(park.world.width) * 0.5
	var cz: float = float(park.world.height) * 0.5
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, cz))
	await _watch("ghost: a ride model", func() -> void: v.show_ghost_model(model_id, {}, xf, true), 40)
	await _watch("ghost: the same, blocked", func() -> void: v.show_ghost_model(model_id, {}, xf, false), 20)
	# The finger drags the ghost: each step is a new tile, so a new position.
	for step: int in 4:
		var moved: Transform3D = Transform3D(Basis.IDENTITY, Vector3(cx + 4.0 * float(step + 1), 0.0, cz))
		await _watch("ghost: the ride model moved to a new tile (%d)" % (step + 1), func() -> void: v.show_ghost_model(model_id, {}, moved, true), 12)
	var tiles: Array = []
	for i: int in 12:
		tiles.append(Vector2i(int(cx) + i, int(cz) + 6))
	await _watch("ghost: path row", func() -> void: v.show_ghost_path(tiles, false, true), 40)
	await _watch("ghost: queue row", func() -> void: v.show_ghost_path(tiles, true, true), 30)
	var tile_list: Array[Vector2i] = []
	for i: int in 12:
		tile_list.append(Vector2i(int(cx) + i, int(cz) + 8))
	await _watch("ghost: tiles", func() -> void: v.show_tiles(tile_list, true), 30)
	await _watch("ghost: clears", func() -> void: v.show_clears(tile_list), 30)
	await _watch("ghost: a gate", func() -> void: v.show_ghost_gate(Vector3(cx, 0.0, cz + 4.0), 0, false, true), 30)
	await _watch("ghost: build ring", func() -> void: v.show_build_ring(Vector3(cx, 0.0, cz), false), 30)
	await _watch("ghosts cleared", func() -> void: v.clear_ghost(), 20)


# ---- Panels ----------------------------------------------------------------------------------------

func _panels() -> void:
	await _frames(20)
	var ride_id: int = park.rides.ids[0] if not park.rides.ids.is_empty() else -1
	var stall_id: int = park.stalls.ids[0] if not park.stalls.ids.is_empty() else -1
	var guest_id: int = park.guests.ids[0] if not park.guests.ids.is_empty() else -1
	var staff_id: int = park.staff.ids[0] if not park.staff.ids.is_empty() else -1
	var items: Array[Array] = []
	if ride_id >= 0:
		items.append(["panel: ride", func() -> void: screen.open_panel("ride", ride_id)])
	if stall_id >= 0:
		items.append(["panel: stall", func() -> void: screen.open_panel("stall", stall_id)])
	if guest_id >= 0:
		items.append(["panel: guest", func() -> void: screen.open_panel("guest", guest_id)])
	if staff_id >= 0:
		items.append(["panel: staff", func() -> void: screen.open_panel("staff", staff_id)])
	items.append(["sheet: build rides and stalls", func() -> void: screen.call(&"_open_build")])
	items.append(["sheet: scenery", func() -> void: screen.call(&"_open_scenery")])
	items.append(["sheet: paths", func() -> void: screen.call(&"_open_paths")])
	items.append(["sheet: views", func() -> void: screen.call(&"_open_views")])
	for tab: Array in UiManageScreen.TABS:
		var key: String = str(tab[0])
		items.append(["manage: " + key, func() -> void: screen.open_manage(key)])
	items.append(["card: news", func() -> void: screen.call(&"_open_news")])
	items.append(["card: park", func() -> void: screen.call(&"_open_park")])
	items.append(["card: pause menu", func() -> void: screen.open_pause_menu()])
	items.append(["card: settings", func() -> void: screen.open_settings()])
	items.append(["editor: fireworks show", func() -> void: screen.open_fireworks(0)])
	items.append(["win moment and end card", func() -> void:
		if screen.has_method(&"_win_moment"):
			screen.call(&"_win_moment")
		else:
			park.scenario.outcome = ScenarioState.Outcome.WON
			screen.call(&"_show_end_card")])
	for item: Array in items:
		var trigger: Callable = item[1]
		await _watch(str(item[0]), trigger, 40)
		await _frames(10)
		# Closes everything that opened.
		for k: int in 4:
			screen.handle_back()
			await _frame()
		for layer: Control in screen.layers.duplicate():
			if is_instance_valid(layer):
				layer.queue_free()
		await _frames(10)


# ---- Models ----------------------------------------------------------------------------------------------

## The first build of each model builder, in ms (the work the view does the first time a ride,
## stall or scenery item is placed). Meshes only; the first draw is in the rows above.
func _models() -> void:
	var style: ModelStyle = ModelStyle.new()
	var out: Array[Array] = []
	var groups: Array[Array] = [["ride", lib.rides], ["stall", lib.stalls], ["scenery", lib.scenery]]
	for g: Array in groups:
		var table: Dictionary = g[1]
		var ids: Array = table.keys()
		ids.sort()
		var total: float = 0.0
		var worst: float = 0.0
		var worst_id: String = ""
		for id: String in ids:
			var d: Variant = table[id]
			var model_id: String = str(d.get("model")) if d != null else ""
			if model_id.is_empty():
				continue
			var t: int = Time.get_ticks_usec()
			ModelRegistry.build(model_id, d.model_params, style)
			var ms: float = float(Time.get_ticks_usec() - t) / 1000.0
			total += ms
			out.append([ms, "%s %s (%s)" % [g[0], id, model_id]])
			if ms > worst:
				worst = ms
				worst_id = id
		print("FU MODELS %-8s %3d models, first build total %7.0f ms, worst %6.1f ms (%s)" % [g[0], ids.size(), total, worst, worst_id])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for r: Array in out.slice(0, 15):
		print("FU MODELS slowest %7.1f ms  %s" % [r[0], r[1]])
	await _frame()


# ---- Memory -------------------------------------------------------------------------------------------

func _working_set_mb() -> int:
	var output: Array = []
	var code: int = OS.execute("powershell.exe", ["-NoProfile", "-Command", "[int]((Get-Process -Id %d).WorkingSet64 / 1MB)" % _pid], output, true)
	if code != 0 or output.is_empty():
		return -1
	return int(str(output[0]).strip_edges())


func _memory(label: String) -> void:
	await _frames(3)
	var row: Dictionary = {
		"label": label,
		"static": int(OS.get_static_memory_usage() / 1048576),
		"vram": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"tex": int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
		"buf": int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"ws": _working_set_mb(),
	}
	mem_rows.append(row)
	_last_post = Time.get_ticks_usec()
	print("FU MEMORY %-34s static %4d MB  video %4d MB (textures %4d, buffers %4d)  objects %6d  resources %5d  nodes %5d  orphans %4d  working set %5d MB" % [label, row["static"], row["vram"], row["tex"], row["buf"], row["objects"], row["resources"], row["nodes"], row["orphans"], row["ws"]])


## The first words found under a node, to tell what an orphan was part of.
func _some_text(n: Node) -> String:
	var words: PackedStringArray = PackedStringArray()
	var todo: Array[Node] = [n]
	while not todo.is_empty() and words.size() < 3:
		var c: Node = todo.pop_front()
		if c is Label and not (c as Label).text.is_empty():
			words.append((c as Label).text.left(24))
		elif c is Button and not (c as Button).text.is_empty():
			words.append((c as Button).text.left(24))
		for k: Node in c.get_children():
			todo.append(k)
	return "|".join(words) if not words.is_empty() else "-"


# ---- Report ----------------------------------------------------------------------------------------------

func _report() -> void:
	print("FU ---- rows over %.0f ms: the call plus the first frame, or any later frame ----" % FLOOR_MS)
	for r: Dictionary in hitch_rows:
		var first_total: float = float(r["call"]) + float(r["first"])
		var worst: float = maxf(first_total, maxf(float(r["next9"]), float(r["rest"])))
		var quiet: float = float(r["quiet"])
		if worst > maxf(FLOOR_MS, quiet * 2.5):
			print("FU HITCH! %-44s worst %6.1f ms (call %5.1f, first %6.1f, next9 %6.1f, rest %6.1f) quiet %.1f" % [r["label"], worst, r["call"], r["first"], r["next9"], r["rest"], quiet])
	print("FU done in %d s" % [(Time.get_ticks_msec() - _t0) / 1000])
