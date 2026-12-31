# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Times the build menu pictures of models (UiThumbs.texture()): a set of
## flat rides, stalls and scenery items, one after another, asked every frame
## like a card in view. Prints the slowest frame, the frames over 25 ms and
## the longest picture, and saves each picture as a PNG so two runs can be
## compared pixel by pixel, and checks each against get_image() of the same
## frame. Needs a window:
##     bash scripts/gpu.sh 200 --path . --resolution 960x600 -s res://tests/render/model_pictures_timing.gd -- out=<folder> [count=36]

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")

var out: String = "user://model_pictures/"
var count: int = 36


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			if not out.ends_with("/"):
				out += "/"
		if a.begins_with("count="):
			count = int(a.substr(6))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = ParkSetup.library()
	var holder: Node = Node.new()
	root.add_child(holder)
	# A third each of rides, stalls and scenery, in a fixed order.
	var asks: Array = []
	for group: Dictionary in [lib.rides, lib.stalls, lib.scenery]:
		var ids: Array = group.keys()
		ids.sort()
		var n: int = 0
		for id: Variant in ids:
			var def: Variant = group[id]
			var model: String = str(def.model)
			if model.is_empty() or n >= count / 3:
				continue
			asks.append([model, def.model_params as Dictionary])
			n += 1
	# The model shader is made once, apart (the park has made it already).
	UiThumbs.day_material()
	for f: int in 5:
		await process_frame
	var slowest: int = 0
	var over: int = 0
	var frames: int = 0
	var longest: int = 0
	var each: Array = []
	var phases: Dictionary = {}
	var same: int = 0
	for i: int in asks.size():
		var model: String = asks[i][0]
		var params: Dictionary = asks[i][1]
		var key: String = UiThumbs.key_of(model, params)
		var start: int = Time.get_ticks_usec()
		var worst: int = 0
		var tex: Texture2D = null
		for f: int in 600:
			tex = UiThumbs.texture(holder, model, params, Vector3(4.0, 6.0, 4.0))
			if tex != null or UiThumbs.failed.has(key):
				break
			var sv: UiThumbs = UiThumbs._instance
			var phase: String = "none" if sv == null else ("build" if sv._task != -1 else ("busy" if sv._busy else "idle"))
			var t: int = Time.get_ticks_usec()
			await process_frame
			var dt: int = Time.get_ticks_usec() - t
			worst = maxi(worst, dt)
			frames += 1
			if dt > 25000:
				over += 1
				phases[phase] = int(phases.get(phase, 0)) + 1
		slowest = maxi(slowest, worst)
		longest = maxi(longest, Time.get_ticks_usec() - start)
		each.append(snappedf(worst / 1000.0, 0.1))
		if tex != null:
			var img: Image = tex.get_image()
			# The viewport still holds the frame: read it the old way too, and
			# compare byte for byte with the picture that came back.
			var old: Image = UiThumbs._instance._vp.get_texture().get_image()
			old.convert(img.get_format())
			if old.get_data() == img.get_data():
				same += 1
			else:
				print("MODELS read back differs: ", model)
			img.convert(Image.FORMAT_RGBA8)
			img.save_png(ProjectSettings.globalize_path(out + "%02d_%s.png" % [i, model]))
		else:
			print("MODELS no picture: ", model)
	print("MODELS %d pictures, slowest frame %.1f ms, %d of %d frames over 25 ms, longest picture %.0f ms" % [asks.size(), slowest / 1000.0, over, frames, longest / 1000.0])
	print("MODELS slowest frame of each picture, ms: ", each)
	print("MODELS frames over 25 ms by the phase before them: ", phases)
	print("MODELS pictures the same as get_image(), byte for byte: %d" % same)
	quit(0)
