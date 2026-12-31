# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Runs src/render/render_probe.gd on the PC, the way the phone runs it, to
## check it end to end before a phone run. Needs a window and a saved park:
##     bash scripts/gpu.sh 400 --path . --resolution 1280x500 -s res://tests/render/probe_check.gd -- park=<path to a park .json>
## A made up pipeline error goes into the log after 20 seconds, so the lines
## that name the step it came in can be seen working.

const RenderProbe = preload("res://src/render/render_probe.gd")
const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")

var park: Park
var view: ParkView
var frame: int = 0
var fake_at_ms: int = 0
var probe: Node


func _initialize() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(args.get("park", ""))))
	if not data is Dictionary:
		print("PROBE no park")
		quit(2)
		return
	park = SaveStore.park_from_dict(data as Dictionary, ParkSetup.library())
	if park == null:
		print("PROBE park did not load: ", SaveStore.last_error)
		quit(2)
		return
	RenderProbe._catch = RenderProbe.Catch.new()
	OS.add_logger(RenderProbe._catch)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().camera().make_current()
	view.camera().set_zoom(34.0)
	probe = RenderProbe.new()
	root.add_child(probe)
	process_frame.connect(_frame)


func _frame() -> void:
	frame += 1
	if frame == 3:
		# Inside the tree only once the first frames ran.
		probe.call("start", view, null)
		fake_at_ms = Time.get_ticks_msec() + 20000
	if frame % 3 == 0:
		park.tick()
	view.update_view(float(frame % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
	if fake_at_ms > 0 and Time.get_ticks_msec() > fake_at_ms:
		fake_at_ms = 0
		push_error("Couldn't create Vulkan graphics pipelines (a made up error from probe_check).")
