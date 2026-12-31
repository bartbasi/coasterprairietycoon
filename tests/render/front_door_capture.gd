# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the front door in its four forms (the Fold's cover screen, the
## open Fold, a phone and a window), by day and by night, at 100 and 200%
## text, and a sheet of them all. Each form is drawn in its own SubViewport
## at the device's pixel size and density. Needs a window. From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/front_door_capture.gd
## Pictures go to docs/art/front_door/ (not committed), or to FD_OUT. With
## "-- bench" it measures the GPU time of the door in the window instead.

const FORMS: Array[Array] = [
	["cover", Vector2i(2316, 904), 2.625],
	["fold", Vector2i(2176, 1812), 2.4],
	["phone", Vector2i(2340, 1080), 3.0],
	["window", Vector2i(1280, 800), 1.0],
]

var out_dir: String = "res://docs/art/front_door/"
var sheet: Array[Image] = []


func _initialize() -> void:
	var env: String = OS.get_environment("FD_OUT")
	if not env.is_empty():
		out_dir = env if env.ends_with("/") else env + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("bench"):
		await _bench()
		quit(0)
		return
	for form: Array in FORMS:
		for text: float in [1.0, 2.0]:
			for when: Array in [["day", 0.24], ["sunset", 0.56], ["night", 0.8]]:
				if text > 1.0 and when[0] != "day":
					continue
				var img: Image = await _shot(form, text, float(when[1]))
				var label: String = "fd_%s_%s%s" % [form[0], when[0], "_text200" if text > 1.0 else ""]
				img.save_png(ProjectSettings.globalize_path(out_dir + label + ".png"))
				print("FD saved ", label)
				if text == 1.0 and when[0] != "sunset":
					sheet.append(img)
	_sheet()
	# A Fold opened while the door shows: built for the cover screen, then
	# the screen grows to the inner one.
	var grown: Image = await _shot(FORMS[0], 1.0, 0.8, FORMS[1])
	grown.save_png(ProjectSettings.globalize_path(out_dir + "fd_cover_opened_to_fold_night.png"))
	print("FD saved fd_cover_opened_to_fold_night")
	quit(0)


func _shot(form: Array, text: float, day_u: float, then: Array = []) -> Image:
	var px: Vector2i = form[1]
	UiScale.density_override = float(form[2])
	UiScale.k = float(form[2])
	UiScale.text_scale = text
	var vp: SubViewport = SubViewport.new()
	vp.size = px
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var holder: Control = Control.new()
	holder.theme = UiTheme.make()
	holder.size = Vector2(px)
	vp.add_child(holder)
	var side: bool = float(px.y) / float(form[2]) < 560.0
	var door: UiFrontDoor = UiFrontDoor.new(side)
	holder.add_child(door)
	door.size = Vector2(px)
	for f: int in 4:
		await process_frame
	if not then.is_empty():
		UiScale.density_override = float(then[2])
		UiScale.k = float(then[2])
		vp.size = then[1]
		holder.size = Vector2(vp.size)
		door.size = Vector2(vp.size)
		for f: int in 4:
			await process_frame
	# A moment with the train on the drop.
	door.art.advance(26.0)
	door.art.day_u = day_u
	door.art.queue_redraw()
	await process_frame
	await process_frame
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	await process_frame
	return img


func _sheet() -> void:
	var tw: int = 960
	var th: int = 480
	var out: Image = Image.create_empty(tw * 2, th * 4, false, Image.FORMAT_RGBA8)
	out.fill(Color("22305c"))
	for i: int in sheet.size():
		var img: Image = sheet[i].duplicate() as Image
		img.convert(Image.FORMAT_RGBA8)
		var k: float = minf(float(tw) / img.get_width(), float(th) / img.get_height())
		img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		var cell: Vector2i = Vector2i((i % 2) * tw, (i >> 1) * th)
		out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), cell + Vector2i((tw - img.get_width()) >> 1, (th - img.get_height()) >> 1))
	out.save_png(ProjectSettings.globalize_path(out_dir + "fd_sheet.png"))
	print("FD sheet")


## GPU and render CPU time of the door alone in the window, by day and night.
func _bench() -> void:
	UiScale.density_override = 1.0
	UiScale.k = 1.0
	UiScale.text_scale = 1.0
	var holder: Control = Control.new()
	holder.theme = UiTheme.make()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(holder)
	var door: UiFrontDoor = UiFrontDoor.new(false)
	holder.add_child(door)
	var vp: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for when: Array in [["day", 0.24], ["night", 0.8]]:
		door.art.day_u = float(when[1])
		for f: int in 30:
			await process_frame
		var gpu: float = 0.0
		var cpu: float = 0.0
		var n: int = 180
		for f: int in n:
			door.art.queue_redraw()
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("FD BENCH %s %s: gpu %.3f ms, render cpu %.3f ms, draws %d" % [when[0], str(root.size), gpu / n, cpu / n, draws])
	door.visible = false
	for f: int in 10:
		await process_frame
	var gpu2: float = 0.0
	for f: int in 60:
		await process_frame
		gpu2 += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	print("FD BENCH hidden: gpu %.3f ms" % (gpu2 / 60.0))
