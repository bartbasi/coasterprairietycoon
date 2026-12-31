# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node
## Measures, in one run of under three minutes on a real phone, where the
## graphics chip spends its time, what each change of the view saves, and
## which variant of the solid shader the graphics driver refuses. Debug
## builds only: src/app/main.gd starts it only when OS.is_debug_build() is true
## and the mark file is there. Someone with a cable puts two files in the
## app's own storage, the mark and a saved park (the same park as
## src/app/phone_bench.gd):
##     user://dev/render_probe/go
##     user://dev/render_probe/parks/bench.json
## The mark is deleted first thing, so the next start is a normal one. Saves and
## settings of this run go to user://dev/render_probe/. The run prints lines
## that start with "coaster: probe" and closes the app.
##
## 1. Layers. The park runs at 1x. Frame time and the graphics chip's own time
##    for the 3D view (RenderingServer's measured GPU time) with everything,
##    then with one big layer hidden at a time:
##        coaster: probe layer crowd frame 18.20 ms gpu 12.40 ms cpu 3.10 ms draws 640 prims 1200000
## 2. Cases (src/render/probe_cases.gd), each against the picture as it is,
##    measured again right before it. Shadows (none, the map drawn but not
##    read, each filter, a smaller map), the ground (casting, its shader's
##    detail), anti-aliasing, and the changes of 2026-12-26 put back ("old
##    ..."), so each shows what it saved:
##        coaster: probe case filter hard gpu 15.10 ms against 17.90 ms: saves 2.80 ms
## 3. Shader candidates (src/render/probe_shaders.gd), on one node drawn with
##    the solid shader. Each variant goes on it while it is hidden (the
##    renderer builds its all in one pipelines then), and again once shown
##    (the pipelines made for the node's own case). Errors and pipelines
##    compiled by source, for each step:
##        coaster: probe candidate no light: hidden 0 errors (surface +2), shown 0 errors (specialization +2)
## 4. Low. The player picks Low: the pipeline errors, the longest frame and the
##    time with everything, then back to what it was.
## Every pipeline error is also printed as it comes, with the step it came in:
##        coaster: probe error at 41234 ms during case filter hard: ...

const ViewQuality = preload("res://src/render/view_quality.gd")
const ProbeCases = preload("res://src/render/probe_cases.gd")
const ProbeShaders = preload("res://src/render/probe_shaders.gd")

const MARK: String = "user://dev/render_probe/go"
const SLOT: String = "bench"
## Park view layers hidden one at a time in the first part: the ones that
## cost something on the phone on 2026-12-26.
const LAYERS: Array[String] = ["terrain", "paths", "rides", "crowd"]
## Cases measured, in order (ProbeCases.apply()).
const CASES: Array[String] = [
	"no sun shadows",
	"shadow map only",
	"filter hard",
	"filter very low",
	"atlas 2048",
	"filter hard atlas 2048",
	"ground casts none",
	"terrain plain",
	"ground shader old noise",
	"msaa off",
	"all old",
	"rides tiny",
	"crowd far",
	"rides cast none",
	"models no ground",
	"ground shader flat noise",
]
## Seconds measured per case, after it settled.
const MEASURE_S: float = 2.0
## Frames with no pipeline compiled that count as settled, and the longest
## wait for that, in seconds.
const QUIET_FRAMES: int = 20
const SETTLE_MAX_S: float = 6.0
## Frames a candidate stays on its hidden node.
const HIDDEN_FRAMES: int = 30
## The app closes after this many seconds whatever happens, so a probe that
## went wrong never leaves the phone running it.
const LIMIT_S: int = 300

## Takes the engine's errors from every thread and keeps the pipeline ones.
class Catch extends Logger:
	var guard: Mutex = Mutex.new()
	var step: String = "start"
	var count: int = 0
	var waiting: PackedStringArray = PackedStringArray()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var text: String = "%s %s" % [code, rationale]
		if not text.containsn("pipeline"):
			return
		guard.lock()
		# One failed pipeline logs three lines; count the driver's refusal.
		if text.contains("Couldn't create"):
			count += 1
		waiting.append("error at %d ms during %s: %s (%s:%d)" % [Time.get_ticks_msec(), step, text.strip_edges(), file.get_file(), line])
		guard.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func set_step(value: String) -> void:
		guard.lock()
		step = value
		guard.unlock()

	func errors() -> int:
		guard.lock()
		var n: int = count
		guard.unlock()
		return n

	func take() -> PackedStringArray:
		guard.lock()
		var out: PackedStringArray = waiting
		waiting = PackedStringArray()
		guard.unlock()
		return out


static var _catch: Catch = null

var _screen: Object = null
var _view: ParkView = null
var _vp: RID
var _deadline_ms: int = 0
## The longest the park may take to open, seconds.
const OPEN_LIMIT_S: int = 120


## Before the shell is made: takes the mark away, starts catching errors and
## turns the saves to the probe's folder. False when the mark could not be
## taken away, and then the game starts as always.
static func begin() -> bool:
	if not OS.is_debug_build() or DirAccess.remove_absolute(MARK) != OK:
		return false
	_catch = Catch.new()
	OS.add_logger(_catch)
	return SaveStore.use_bench_folder("render_probe")


## Opens the park in the shell that stands ready (src/ui/ui_app_shell.gd) the
## way the player does, with Continue: behind the card and in steps, so the
## log line "coaster: park opened in" gives the wait the player feels. Then
## runs the probe.
func run(shell: Object) -> void:
	if _catch != null:
		_catch.set_step("open")
	shell.call("continue_park", SLOT)
	var until: int = Time.get_ticks_msec() + OPEN_LIMIT_S * 1000
	while is_instance_valid(shell) and shell.get("_load_card") != null and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	var screen: Object = shell.get("park_screen") as Object if is_instance_valid(shell) else null
	var view: ParkView = screen.get("view") as ParkView if screen != null and is_instance_valid(screen) else null
	if view == null:
		print("coaster: probe could not open the park: %s" % SaveStore.last_error)
		get_tree().quit(2)
		return
	start(view, screen)


## Runs the probe on a park view that is open. screen is the park screen
## (src/ui/ui_park_screen.gd) for the game speed, or null (a test harness).
func start(view: ParkView, screen: Object) -> void:
	_view = view
	_screen = screen
	_deadline_ms = Time.get_ticks_msec() + LIMIT_S * 1000
	_go()


func _process(_delta: float) -> void:
	if _catch != null:
		for line: String in _catch.take():
			print("coaster: probe " + line)
	if _deadline_ms > 0 and Time.get_ticks_msec() > _deadline_ms:
		print("coaster: probe ran out of time")
		_deadline_ms = 0
		get_tree().quit(3)


func _go() -> void:
	var t0: int = Time.get_ticks_msec()
	await _wait_s(6.0)
	print("coaster: probe opened the park, %d pipeline errors so far" % _errors())
	var vpn: Viewport = _view.get_viewport()
	print("coaster: probe view %s msaa %d scale %.2f quality %d low %s weather %d sun shadows %s filter %d atlas %d" % [str(vpn.get_visible_rect().size), int(vpn.msaa_3d), vpn.scaling_3d_scale, _view.quality.level, str(_view.quality.low), _view.park.weather.kind, str(_view.lighting.sun.shadow_enabled), int(ProjectSettings.get_setting_with_override(ProbeCases.FILTER_SETTING)), int(ProjectSettings.get_setting_with_override(ProbeCases.ATLAS_SETTING))])
	_vp = vpn.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	_set_speed(1)
	await _layers()
	await _cases()
	await _candidates()
	await _low()
	await _wait_s(0.5)
	print("coaster: probe done in %.0f s, %d pipeline errors in all" % [float(Time.get_ticks_msec() - t0) / 1000.0, _errors()])
	get_tree().quit()


func _errors() -> int:
	return _catch.errors() if _catch != null else 0


func _step(label: String) -> void:
	if _catch != null:
		_catch.set_step(label)


func _set_speed(speed: int) -> void:
	if _screen == null:
		return
	var runner: Object = _screen.get("runner") as Object
	if runner != null:
		runner.set("speed", speed)


func _wait_s(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# ------------------------------------------------------------- layers, cases


func _layers() -> void:
	_step("layers")
	await _measure("layer all")
	for layer: String in LAYERS:
		var node: Node3D = _view.get(layer) as Node3D
		if node == null or not node.visible:
			continue
		node.visible = false
		await _measure("layer " + layer)
		node.visible = true


func _cases() -> void:
	for case: String in CASES:
		_step("case " + case)
		var base: Array[float] = await _measure("")
		if not ProbeCases.apply(_view, case, true):
			print("coaster: probe case %s could not be made here" % case)
			continue
		var with: Array[float] = await _measure("")
		ProbeCases.apply(_view, case, false)
		print("coaster: probe case %s gpu %.2f ms against %.2f ms: saves %.2f ms (frame %.2f against %.2f ms)" % [case, with[1], base[1], base[1] - with[1], with[0], base[0]])


## Waits until no pipeline was compiled for QUIET_FRAMES frames (at most
## SETTLE_MAX_S), then the means over MEASURE_S: [frame ms, gpu ms]. Prints a
## layer line when label is not empty.
func _measure(label: String) -> Array[float]:
	var settled: bool = await _settle(SETTLE_MAX_S)
	var frames: int = 0
	var gpu: float = 0.0
	var cpu: float = 0.0
	var draws: int = 0
	var prims: int = 0
	var start: int = Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - start) < MEASURE_S * 1.0e6:
		await get_tree().process_frame
		frames += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(_vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(_vp)
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var n: float = float(maxi(frames, 1))
	var frame_ms: float = float(Time.get_ticks_usec() - start) / 1000.0 / n
	if label != "":
		@warning_ignore("integer_division")
		print("coaster: probe %s frame %.2f ms gpu %.2f ms cpu %.2f ms draws %d prims %d%s" % [label, frame_ms, gpu / n, cpu / n, draws / maxi(frames, 1), prims / maxi(frames, 1), "" if settled else " (pipelines still compiling)"])
	elif not settled:
		print("coaster: probe pipelines still compiling after %.0f s" % SETTLE_MAX_S)
	return [frame_ms, gpu / n]


## True once QUIET_FRAMES frames went by with no pipeline compiled.
func _settle(max_s: float) -> bool:
	var was: int = -1
	var quiet: int = 0
	var start: int = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - start) < max_s * 1000.0:
		await get_tree().process_frame
		var c: Array[int] = _compiles()
		var now: int = c[0] + c[1] + c[2]
		quiet = quiet + 1 if now == was else 0
		was = now
		if quiet >= QUIET_FRAMES:
			return true
	return false


## Pipelines compiled so far by source: surface, draw, specialization.
func _compiles() -> Array[int]:
	return [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),
	]


# --------------------------------------------------------- shader candidates


## Each candidate on one node drawn with the solid shader: hidden first,
## then shown, then the node gets its own material back.
func _candidates() -> void:
	var node: MeshInstance3D = _solid_node()
	if node == null:
		print("coaster: probe found no node with the solid shader for the candidates")
		return
	var mesh: ArrayMesh = node.mesh as ArrayMesh
	print("coaster: probe candidates on %s, format 0x%x, shadows %d" % [node.name, mesh.surface_get_format(0) if mesh != null else 0, int(node.cast_shadow)])
	var own: Material = node.material_override
	var holder: ShaderMaterial = own as ShaderMaterial
	for name: String in ProbeShaders.CANDIDATES:
		var shader: Shader = ProbeShaders.make(name)
		if shader == null:
			print("coaster: probe candidate %s could not be made from the shader's text" % name)
			continue
		_step("candidate " + name)
		var m: ShaderMaterial = holder.duplicate() as ShaderMaterial
		m.shader = shader
		node.visible = false
		await get_tree().process_frame
		var e0: int = _errors()
		var c0: Array[int] = _compiles()
		node.material_override = m
		for f: int in HIDDEN_FRAMES:
			await get_tree().process_frame
		await _wait_s(0.3)
		var e1: int = _errors()
		var c1: Array[int] = _compiles()
		node.visible = true
		await _settle(3.0)
		await _wait_s(0.3)
		var e2: int = _errors()
		var c2: Array[int] = _compiles()
		node.material_override = own
		print("coaster: probe candidate %s: hidden %d errors (%s), shown %d errors (%s)" % [name, e1 - e0, _sources(c0, c1), e2 - e1, _sources(c1, c2)])
		await get_tree().process_frame


## A MeshInstance3D drawn now whose whole look is one ShaderMaterial with the
## solid shader, with vertex colors, that casts a shadow.
func _solid_node() -> MeshInstance3D:
	var solid: Shader = ModelStyle.shared("solid").shader
	for found: Node in _view.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = found as MeshInstance3D
		var sm: ShaderMaterial = mi.material_override as ShaderMaterial
		if sm == null or sm.shader != solid or not mi.is_visible_in_tree() or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			continue
		var mesh: ArrayMesh = mi.mesh as ArrayMesh
		if mesh != null and mesh.get_surface_count() == 1 and (mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0:
			return mi
	return null


static func _sources(a: Array[int], b: Array[int]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var names: Array[String] = ["surface", "draw", "specialization"]
	for i: int in 3:
		if b[i] != a[i]:
			parts.append("%s +%d" % [names[i], b[i] - a[i]])
	return ", ".join(parts) if not parts.is_empty() else "no pipelines"


# ----------------------------------------------------------------------- low


## The player picks Low: errors, the longest frame and the time, then back.
func _low() -> void:
	var was: int = _view.quality.level
	_step("picking Low")
	var e0: int = _errors()
	var worst: float = 0.0
	var last: int = Time.get_ticks_usec()
	_view.set_quality(ViewQuality.Level.LOW)
	var start: int = last
	while Time.get_ticks_usec() - start < 3000000:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		worst = maxf(worst, float(now - last) / 1000.0)
		last = now
	print("coaster: probe picked Low: %d pipeline errors, longest frame %.0f ms" % [_errors() - e0, worst])
	await _measure("layer all at Low")
	_step("back from Low")
	_view.set_quality(was)
	await _settle(SETTLE_MAX_S)
