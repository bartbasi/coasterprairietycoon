# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## How long opening a park takes, as the game does it: load the save, build
## the park view, then the first frames until the frame time settles. Prints
## the whole time, the first frame, first_play_ms (the open and the first
## frame: when the park can be played), when frames settle, when the work
## left over from loading is all built, the worst frame after the first and
## how many went over 33 ms, and the most expensive steps
## (src/render/open_profile.gd). Needs a window. From the
## repo root:
##     bash scripts/gpu.sh 600 --path . --resolution 640x400 -s res://tests/render/open_bench.gd -- park=bot
## park=bot is Clover Meadow after six months of the autopilot; any other
## value is a scenario id, opened fresh. in=<save.json> opens that save
## instead. tag=<name> is printed with each line.
## guests=<n> lets guests in until n are in the park before the save.
## budget=<ms>, repeat=<n> and frames=<n> hunt for work that never ends: a
## small budget, many opens, a long wait.
## Saves go to a folder of the bench's own.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const SLOT: String = "open_bench"
## Frames under this many milliseconds, this many in a row, count as settled.
const CALM_MS: float = 25.0
const CALM_FRAMES: int = 30

var args: Dictionary = {}
var tag: String = ""
## budget=<ms>: the terrain's time per frame for work left after loading.
var budget_ms: float = 0.0
## repeat=<n>: open the park this many times, one after another.
var repeat: int = 1
## frames=<n>: the most frames to wait for the work left after loading.
var max_frames: int = 600


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	tag = str(args.get("tag", "run"))
	budget_ms = float(str(args.get("budget", "0")))
	repeat = maxi(1, int(str(args.get("repeat", "1"))))
	max_frames = maxi(1, int(str(args.get("frames", "600"))))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	SaveStore.use_dev_folder("open_bench")
	SaveStore.make_dirs()
	_run.call_deferred()


func _run() -> void:
	var which: String = str(args.get("park", "bot"))
	var t: int = Time.get_ticks_usec()
	var lib: DefLibrary = ParkSetup.library()
	var defs_ms: float = float(Time.get_ticks_usec() - t) / 1000.0
	var park: Park
	if args.has("in"):
		# in=<save.json>: a park saved as a player has it (read only).
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(args["in"])))
		park = SaveStore.park_from_dict(data as Dictionary, lib) if data is Dictionary else null
		which = str(args["in"]).get_file().get_basename()
	elif which == "bot":
		park = ParkSetup.new_park(1, ParkSetup.SLICE)
		var bot: RefCounted = Autopilot.new()
		bot.run(park, SimClock.TICKS_PER_MONTH * 6)
	else:
		park = ParkSetup.new_park(1, which)
	if park == null:
		print("OPEN no park for ", which)
		quit(1)
		return
	# guests=<n>: let guests in at the gate, two a tick, until n are in the
	# park, as a busy park someone saves and opens again.
	var want: int = int(str(args.get("guests", "0")))
	var warm: int = 0
	while want > 0 and park.guests.in_park < want and warm < 12000:
		var coming: int = 0
		for id: int in park.guests.ids:
			if park.guests.by_id[id].state == Guest.State.ARRIVING:
				coming += 1
		for i: int in 2:
			if park.guests.in_park + coming < want:
				park.guests._spawn(park, park.clock.tick)
				coming += 1
		park.tick()
		park.events.drain()
		warm += 1
	if want > 0:
		print("OPEN %s %s guests in the park: %d after %d ticks" % [tag, which, park.guests.in_park, warm])
	park.events.drain()
	var err: String = SaveStore.save_park(park, SLOT)
	if not err.is_empty():
		print("OPEN save failed: ", err)
		quit(1)
		return
	for round_i: int in repeat:
		await _open_once(lib, which, defs_ms, round_i)
	SaveStore.delete_park(SLOT)
	quit(0)


## Opens the saved park once, runs the frames and prints the lines.
func _open_once(lib: DefLibrary, which: String, defs_ms: float, round_i: int) -> void:
	# Let the window and the engine settle before timing.
	for f: int in 10:
		await process_frame
	OpenProfile.on = true
	OpenProfile.clear()
	var start: int = Time.get_ticks_usec()
	var t: int = start
	var loaded: Park = SaveStore.load_park(SLOT, lib)
	var which_round: String = which if repeat <= 1 else "%s#%d" % [which, round_i + 1]
	t = OpenProfile.lap("load the save (simulation)", t)
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(loaded)
	if budget_ms > 0.0:
		view.terrain.set("pending_budget_ms", budget_ms)
	var shown_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	var times: PackedFloat32Array = PackedFloat32Array()
	var calm: int = 0
	var settled_ms: float = -1.0
	var calm_from: int = 0
	var last: int = Time.get_ticks_usec()
	var no_events: Array[Dictionary] = []
	var done_ms: float = -1.0
	var first_update_ms: float = 0.0
	# The frame the meadow outside the map came in on (-1: before the first).
	var meadow_frame: int = -1
	for f: int in max_frames:
		var u: int = Time.get_ticks_usec()
		view.update_view(0.0, no_events, 1.0 / 60.0)
		OpenProfile.lap("view updates, over frames", u)
		if f == 0:
			first_update_ms = float(Time.get_ticks_usec() - u) / 1000.0
		if meadow_frame < 0 and f > 0 and (view.terrain.get("_meadow_job") as Array).is_empty():
			meadow_frame = f - 1
		await process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - last) / 1000.0
		last = now
		times.append(ms)
		if ms < CALM_MS:
			if calm == 0:
				calm_from = u
			calm += 1
		else:
			calm = 0
		if calm >= CALM_FRAMES and settled_ms < 0.0:
			settled_ms = float(calm_from - start) / 1000.0
		# Run on until the work left over from loading is done too.
		var busy: bool = view.terrain.has_pending() or view.scenery.has_pending()
		if not busy and done_ms < 0.0:
			done_ms = float(now - start) / 1000.0
		if settled_ms >= 0.0 and done_ms >= 0.0:
			break
	OpenProfile.on = false
	if done_ms < 0.0:
		var tv: Node = view.terrain
		var sv: Node = view.scenery
		print("OPEN %s %s still pending: cover %d, trees %s, chunks %d, meadow %d, far job %s, far queue %d, shadows %d" % [tag, which_round,
			(tv.get("_cover_queue") as Array).size(), str(tv.get("_trees_rng") != null), (tv.get("_chunk_jobs") as Dictionary).size(), (tv.get("_meadow_job") as Array).size(),
			str(sv.get("_far_job") != null), (sv.get("_far_queue") as Array).size(), (sv.get("_shadow_queue") as Array).size()])
	var worst: float = 0.0
	var over: int = 0
	for i: int in range(1, times.size()):
		worst = maxf(worst, times[i])
		if times[i] > 33.0:
			over += 1
	var spikes: PackedStringArray = PackedStringArray()
	for i: int in range(1, times.size()):
		if times[i] > 33.0:
			spikes.append("%d:%.0f" % [i, times[i]])
	print("OPEN %s %s meadow_frame=%d frames_over_33=[%s]" % [tag, which_round, meadow_frame, ", ".join(spikes)])
	var slow: PackedStringArray = PackedStringArray()
	for i: int in mini(times.size(), 12):
		slow.append("%.0f" % times[i])
	var first: float = times[0] if not times.is_empty() else 0.0
	print("OPEN %s %s defs_ms=%.0f open_ms=%.0f first_frame_ms=%.0f (view update %.0f) first_play_ms=%.0f settled_ms=%.0f all_built_ms=%.0f worst_after_first=%.0f over33=%d frames=%d first12=[%s] scenery=%d rides=%d guests=%d" % [
		tag, which_round, defs_ms, shown_ms, first, first_update_ms, shown_ms + first, settled_ms, done_ms, worst, over, times.size(), ", ".join(slow),
		loaded.world.scenery_ids.size(), loaded.rides.ids.size(), loaded.guests.in_park])
	var steps: Array = []
	for k: String in OpenProfile.ms:
		steps.append([k, OpenProfile.ms[k]])
	steps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	for i: int in mini(steps.size(), 14):
		print("OPEN %s %s step %8.1f ms  %s" % [tag, which_round, float(steps[i][1]), str(steps[i][0])])
	root.remove_child(view)
	view.queue_free()
	await process_frame
