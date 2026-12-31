# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree

## Times a Build tap and a Demolish tap in the track builder on a coaster of
## about 100 pieces, in a real window (not headless):
##     godot --path . --script res://tests/ui/bench_track_tap.gd -- --device=windows
## Options after `--`: --device=windows,fold5  --taps=20
## Each line: the tap call in ms, how many times the track panel and the park
## screen refreshed in the tap and the three frames after it, what the panel's
## refreshes cost together, and the worst frame gap of those frames.
## It never writes a save.

const DEVICES: Dictionary = {
	"fold5": {"size": Vector2i(2176, 1812), "density": 2.625, "touch": 1},
	"cover5": {"size": Vector2i(2316, 904), "density": 2.625, "touch": 1},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0},
}
## The longest built-in design: its pieces are laid, then the last ones taken off.
const DESIGN: String = "super_hybrid_leaning_larch"

var _devices: PackedStringArray = PackedStringArray(["windows"])
var _taps: int = 20
var _sub: SubViewport
var _shell: UiAppShell
var _gaps: PackedFloat64Array = PackedFloat64Array()
var _last_us: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--taps="):
			_taps = int(arg.trim_prefix("--taps="))
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
		var now: int = Time.get_ticks_usec()
		if _last_us > 0:
			_gaps.append(float(now - _last_us) / 1000.0)
		_last_us = now


func _run() -> void:
	for device: String in _devices:
		await _one(device)
	quit(0)


func _one(device: String) -> void:
	var spec: Dictionary = DEVICES[device]
	UiScale.touch_override = int(spec["touch"])
	UiScale.has_inset_override = false
	UiSettings.text_percent = 100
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
	var park: Park = screen.park
	park.finance.cash = 50000000
	TrackCatalog.ids()
	var design: TrackDesign = park.defs.designs.get(DESIGN) as TrackDesign
	if design == null:
		print("BENCH no design %s" % DESIGN)
		return
	var field: Vector2i = Vector2i(park.world.width / 2, park.world.height / 2)
	var placed: CommandResult = park.execute(DesignArea.design_place(design.to_dict(), field.x - design.box.position.x - design.box.size.x / 2, field.y - design.box.position.y - design.box.size.y / 2, park.world.tile_top(field), 0))
	if not placed.ok:
		print("BENCH %s: design does not place: %s" % [device, placed.error])
		return
	var ride_id: int = int(placed.data["id"])
	await _frames(10)
	screen.tools.edit_track(ride_id, false)
	await _frames(30)
	var panel: UiTrackPanel = screen.track_panel
	var ride: Ride = park.rides.ride(ride_id)
	print("BENCH %s: %d pieces" % [device, ride.track.segments.size()])
	var demolish: UiButton = panel.controls[&"demolish_last"]
	var build: UiButton = panel.controls[&"build"]
	for round: int in 2:
		for kind: String in ["Demolish", "Build"]:
			var button: UiButton = demolish if kind == "Demolish" else build
			var times: PackedFloat64Array = PackedFloat64Array()
			var panel_calls: int = 0
			var park_calls: int = 0
			var panel_ms: float = 0.0
			var worst: float = 0.0
			for i: int in _taps:
				if button.disabled:
					break
				var p0: int = UiTrackPanel.stat_refreshes
				var s0: int = UiParkScreen.stat_refreshes
				var us0: int = UiTrackPanel.stat_us
				var t0: int = Time.get_ticks_usec()
				button.pressed.emit()
				times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
				_gaps.clear()
				await _frames(4)
				panel_calls += UiTrackPanel.stat_refreshes - p0
				park_calls += UiParkScreen.stat_refreshes - s0
				panel_ms += float(UiTrackPanel.stat_us - us0) / 1000.0
				for g: float in _gaps:
					worst = maxf(worst, g)
			times.sort()
			var n: int = maxi(1, times.size())
			var mean: float = 0.0
			for t: float in times:
				mean += t
			print("BENCH %s %s r%d: %d taps, call mean %.1f ms worst %.1f ms, panel refreshes %.1f a tap (%.1f ms a tap), park refreshes %.1f a tap, worst frame %.1f ms, pieces %d" % [device, kind, round + 1, times.size(), mean / float(n), times[times.size() - 1] if not times.is_empty() else 0.0, float(panel_calls) / float(n), panel_ms / float(n), float(park_calls) / float(n), worst, ride.track.segments.size()])
	# What the park screen's own refresh is made of, one call each, mean of 20.
	var parts: Dictionary = {
		"_refresh (all)": func() -> void: screen._refresh(),
		"undo state": func() -> void: screen._undo_state.state(screen.tools, park),
		"closable_for_undo": func() -> void: screen.ready_way.closable_for_undo(screen),
		"_show_cash_in_panels": func() -> void: screen._show_cash_in_panels(),
		"_watch_engineered": func() -> void: screen._watch_engineered(),
		"weather_data": func() -> void: UiHud.weather_data(park),
		"goal chip": func() -> void:
			if park.scenario.has_objective():
				UiText.goal_chip_line(park, park.scenario.objective(park)),
		"_update_cash_chip": func() -> void: screen._update_cash_chip(),
		"track panel refresh": func() -> void: panel.refresh(),
	}
	for name: String in parts:
		var call: Callable = parts[name]
		var total: int = 0
		for i: int in 20:
			var t1: int = Time.get_ticks_usec()
			call.call()
			total += Time.get_ticks_usec() - t1
		print("BENCH %s part %s: %.2f ms" % [device, name, float(total) / 20000.0])
	_sub.queue_free()
	await _frames(3)
