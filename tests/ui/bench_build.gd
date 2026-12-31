# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree

## A node that runs its _process after the others and says when.
class Probe extends Node:
	var bench: Object = null

	func _process(_delta: float) -> void:
		bench.set(&"_probe_us", Time.get_ticks_usec())

## Times the first taps on Build and its chips, and the ride panel, in a real
## window (not headless):
##     godot --path . --script res://tests/ui/bench_build.gd -- --device=windows
## Options after `--`: --device=windows,fold5,cover5  --text=100
## Each line: the call itself in ms, then the next 12 frame gaps in ms. The
## goal is no frame over 25 ms on the PC. It never writes a save.

const DEVICES: Dictionary = {
	"fold5": {"size": Vector2i(2176, 1812), "density": 2.625, "touch": 1},
	"cover5": {"size": Vector2i(2316, 904), "density": 2.625, "touch": 1},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "touch": 1},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0},
}

var _devices: PackedStringArray = PackedStringArray(["windows"])
var _text: int = 100
var _anatomy: bool = false
var _parts: bool = false
var _rounds: int = 2
var _device_name: String = ""
var _sub: SubViewport
var _shell: UiAppShell
var _gaps: PackedFloat64Array = PackedFloat64Array()
var _last_us: int = 0
var _worst_all: float = 0.0
## The time of the last frame_pre_draw and frame_post_draw, in microseconds.
var _pre_us: int = 0
## When a node last in the tree ran its _process: after every other one.
var _probe_us: int = 0
var _probe: Probe = null
var _post_us: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg == "--anatomy":
			_anatomy = true
		elif arg == "--parts":
			_parts = true
		elif arg.begins_with("--rounds="):
			_rounds = int(arg.trim_prefix("--rounds="))
		elif arg.begins_with("--text="):
			_text = int(arg.trim_prefix("--text="))
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_probe = Probe.new()
	_probe.bench = self
	root.add_child(_probe)
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre_us = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _post_us = Time.get_ticks_usec())
	for device: String in _devices:
		await _device(device)
	print("bench worst frame over all steps: %.1f ms" % _worst_all)
	quit(0)


func _device(device: String) -> void:
	_device_name = device
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	UiScale.has_inset_override = false
	UiSettings.text_percent = _text
	UiSettings.apply_scale()
	_sub = SubViewport.new()
	_sub.size = spec["size"]
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(2)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(4)
	_shell._begin_new("sandbox_meadow")
	await _frames(30)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	await _frames(20)
	if _parts:
		await _parts_run(screen)
	# The part of the first Coasters tap that is data, once: the first
	# availability call of a design takes about 0.5 s, whatever the screen does.
	# The game makes the piece table behind the front door (main.gd, Lazy.take_library).
	# A script without main.gd would pay its 465 ms in the first timed step.
	TrackCatalog.ids()
	await _step(device, "first design rows (data)", func() -> void: UiDesignWords.rows(screen.park, screen.defs))
	await _frames(20)
	for round: int in _rounds:
		var tag: String = " r%d" % (round + 1)
		await _step(device, "Build open" + tag, func() -> void: screen._open_build())
		await _frames(60)
		var sheet: UiBuildSheet = _sheet(screen)
		await _step(device, "Coasters chip" + tag, func() -> void: sheet._pick_group("Coasters"))
		await _frames(60)
		await _step(device, "Retire column only" + tag, func() -> void: sheet._retire())
		await _frames(30)
		await _step(device, "Coasters chip (after retire)" + tag, func() -> void: sheet._pick_group("Coasters"))
		await _frames(60)
		await _step(device, "Gentle chip" + tag, func() -> void: sheet._pick_group("Gentle"))
		await _frames(60)
		await _step(device, "Coasters chip again" + tag, func() -> void: sheet._pick_group("Coasters"))
		await _frames(60)
		await _step(device, "Ready made chip" + tag, func() -> void: sheet._pick_group(UiBuildSheet.READY))
		await _frames(60)
		await _step(device, "X chips refill" + tag, func() -> void: sheet._fill_chips())
		await _frames(30)
		var holder: VBoxContainer = VBoxContainer.new()
		sheet._card.add_child(holder)
		await _frames(10)
		var rows: Array[Dictionary] = UiReadyCards.buildable(UiReadyCards.ready_rows(sheet._design_rows()))
		await _step(device, "X 2 ready cards built only" + tag, func() -> void:
			for r: int in 2:
				UiReadyCards.card(rows[r], Callable(), false).free())
		await _step(device, "X 2 ready cards added" + tag, func() -> void:
			for r2: int in 2:
				holder.add_child(UiReadyCards.card(rows[r2], Callable(), false)))
		await _frames(20)
		await _step(device, "X 6 labels added" + tag, func() -> void:
			for r3: int in 6:
				holder.add_child(UiKit.label("Pick a coaster type, then lay the track piece by piece.", 12.0, UiPal.SOFT)))
		await _frames(20)
		await _step(device, "X free holder" + tag, func() -> void: holder.queue_free())
		await _frames(20)
		await _step(device, "Thrill chip" + tag, func() -> void: sheet._pick_group("Thrill"))
		await _frames(60)
		sheet.close()
		await _frames(30)
	# The ride panel.
	var park: Park = screen.park
	if park.rides.ids.is_empty():
		park.execute(RideArea.ride_place("carousel", 19, 27, 0))
		for i: int in 200:
			park.tick()
	var ride_id: int = park.rides.ids[0]
	await _step(device, "Ride panel first open", func() -> void: screen.open_panel("ride", ride_id))
	await _frames(40)
	for panel: UiInfoPanel in screen.panels.duplicate():
		screen.close_panel(panel)
	await _frames(20)
	await _step(device, "Ride panel again", func() -> void: screen.open_panel("ride", ride_id))
	await _frames(40)
	var made_panel: Array = [null]
	await _step(device, "Y UiRidePanel.new only", func() -> void: made_panel[0] = UiRidePanel.new(ride_id, screen.park, screen.tools))
	await _step(device, "Y add to dock + layout_dock", func() -> void:
		screen.dock.add_child(made_panel[0])
		screen._layout_dock())
	await _frames(10)
	await _step(device, "Y panel.refresh", func() -> void: (made_panel[0] as UiInfoPanel).refresh())
	await _step(device, "Y show_cash_in_panels", func() -> void: screen._show_cash_in_panels())
	await _step(device, "Y keep_in_view", func() -> void: screen.tools.keep_in_view((made_panel[0] as UiInfoPanel).position_in_world()))
	(made_panel[0] as Node).queue_free()
	await _frames(10)
	if _anatomy:
		await _anatomy_run(screen)
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


## What each part costs to put on screen, one part at a time, in a column of
## its own. Each part is added three times (the best of three counts).
func _anatomy_run(screen: UiParkScreen) -> void:
	var holder: Control = Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(holder)
	var scroll: ScrollContainer = UiKit.scroll()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(scroll)
	var column: VBoxContainer = UiKit.vbox(10.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	await _frames(10)
	var entries: Array[Dictionary] = UiCatalog.build_entries(screen.park, screen.defs)
	var coasters: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if str(entry["group"]) == "Coasters" and entry.has("cgroup"):
			coasters.append(entry)
	var rows: Array[Dictionary] = UiDesignWords.rows(screen.park, screen.defs)
	var ready: Array[Dictionary] = UiReadyCards.ready_rows(rows)
	var noop: Callable = func(_a: Variant = null) -> void: pass
	var parts: Array = [
		["20 labels", func() -> Control:
			var box: VBoxContainer = UiKit.vbox(2.0)
			for i: int in 20:
				box.add_child(UiKit.label("Sample words that are some length long.", 13.0, UiPal.INK))
			return box],
		["20 labels wrapped", func() -> Control:
			var box: VBoxContainer = UiKit.vbox(2.0)
			for i: int in 20:
				var l: Label = UiKit.label("Sample words that are some length long, long enough to wrap on a narrow card.", 13.0, UiPal.INK)
				l.custom_minimum_size.x = 200.0
				box.add_child(l)
			return box],
		["20 buttons", func() -> Control:
			var box: VBoxContainer = UiKit.vbox(2.0)
			for i: int in 20:
				box.add_child(UiKit.button("New track", UiButton.Look.PRIMARY, &"", 120.0, 48.0))
			return box],
		["20 icon views", func() -> Control:
			var box: VBoxContainer = UiKit.vbox(2.0)
			for i: int in 20:
				box.add_child(UiIconView.new(&"gentle", 18.0))
			return box],
		["4 coaster cards", func() -> Control:
			var box: VBoxContainer = UiKit.vbox(10.0)
			for i: int in 4:
				box.add_child(UiCoasterCards.card(coasters[i], noop, 2, noop))
			return box],
		["4 ready cards", func() -> Control:
			var box: VBoxContainer = UiKit.vbox(10.0)
			for i: int in 4:
				box.add_child(UiReadyCards.card(ready[i], noop, false))
			return box],
	]
	for part: Array in parts:
		for round: int in 3:
			var made: Array[Control] = []
			await _step(_device_name, "%s #%d" % [part[0], round + 1], func() -> void:
				var node: Control = (part[1] as Callable).call()
				made.append(node)
				column.add_child(node))
			await _frames(8)
			for node2: Control in made:
				column.remove_child(node2)
				node2.queue_free()
			await _frames(6)
	holder.queue_free()


## The costs under the Build sheet, one at a time.
func _parts_run(screen: UiParkScreen) -> void:
	var device: String = _device_name
	await _step(device, "entries (catalog)", func() -> void: UiCatalog.build_entries(screen.park, screen.defs))
	await _step(device, "first design availability", func() -> void:
		for id: String in screen.defs.design_ids():
			(screen.defs.designs[id] as TrackDesign).availability(screen.park))
	await _step(device, "list_designs", func() -> void: DesignStore.list_designs(screen.defs))
	await _step(device, "listed (kept)", func() -> void: UiDesignWords.listed(screen.defs))
	await _step(device, "design rows", func() -> void: UiDesignWords.rows(screen.park, screen.defs))


func _sheet(screen: UiParkScreen) -> UiBuildSheet:
	for layer: Control in screen.layers:
		if layer is UiBuildSheet:
			return layer as UiBuildSheet
	return null


## Runs the call, then watches the next 12 frames.
func _step(device: String, name_text: String, action: Callable) -> void:
	await _frames(2)
	UiBuildSheet.building_us = 0
	var begin: int = Time.get_ticks_usec()
	action.call()
	var call_ms: float = float(Time.get_ticks_usec() - begin) / 1000.0
	var gaps: PackedStringArray = PackedStringArray()
	var worst: float = 0.0
	var mark: int = Time.get_ticks_usec()
	var first_split: String = ""
	for i: int in 12:
		await process_frame
		var now: int = Time.get_ticks_usec()
		var gap: float = float(now - mark) / 1000.0
		if i == 0:
			# The frame the call ran in: after the call its layout and its drawing.
			first_split = "first frame: logic %.1f ms (before probe %.1f, after probe %.1f), draw %.1f ms, cards in _process %.1f ms" % [float(_pre_us - mark) / 1000.0, float(_probe_us - mark) / 1000.0, float(_pre_us - _probe_us) / 1000.0, float(_post_us - _pre_us) / 1000.0, float(UiBuildSheet.building_us) / 1000.0]
		mark = now
		worst = maxf(worst, gap)
		gaps.append("%.0f" % gap)
	_worst_all = maxf(_worst_all, worst)
	print("BENCH %-8s %-24s call %5.1f ms | worst frame %5.1f | %s | next 12: %s" % [device, name_text, call_ms, worst, first_split, ", ".join(gaps)])
