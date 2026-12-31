# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of a ready made coaster after a tap on a spot where it does not fit:
## the card says it looks, then says it moved. Needs a window:
##     bash scripts/gpu.sh 200 --path . --script res://tests/ui/shots_near.gd -- --out="<dir>"

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
}
var _out: String = "user://shots_near/"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in DEVICES:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = 100
		UiSettings.apply_scale()
		await _try(device, spec["size"])
	quit(0)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _try(device: String, size: Vector2i) -> void:
	var sub: SubViewport = SubViewport.new()
	sub.size = size
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sub)
	await _frames(1)
	var shell: UiAppShell = UiAppShell.new()
	shell.make_audio = false
	sub.add_child(shell)
	await _frames(4)
	shell._begin_new("sandbox_meadow")
	await _frames(8)
	var screen: UiParkScreen = shell.park_screen
	screen.set_speed(0)
	screen.open_ready_coasters()
	await _frames(10)
	var sheet: UiBuildSheet = screen.layers.back() as UiBuildSheet
	var strip: Node = sheet.find_child("ReadyStrip", true, false)
	var place: UiButton = null
	for button: Node in strip.find_children("*", "UiButton", true, false):
		if (button as UiButton).label == "Place" and place == null:
			place = button as UiButton
	place.pressed.emit()
	await _frames(4)
	var tool: DesignTool = screen.tools.designing
	for i: int in 400:
		if not tool.searching:
			break
		await process_frame
	await _frames(8)
	var cam: CameraRig = screen.tools.camera()
	var here: Vector2i = tool._tile
	var shown: int = 0
	for d: Vector2i in [Vector2i(3, 0), Vector2i(0, 4), Vector2i(-4, 0), Vector2i(0, -5), Vector2i(6, 3), Vector2i(-6, -3), Vector2i(2, 7)]:
		var tile: Vector2i = here + d
		tool.tap(cam.to_screen(tool.tile_center(tile)))
		if not tool.searching:
			continue
		await _frames(2)
		print("shots near: %s looking: '%s'" % [device, str(tool.info()["text"])])
		sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_looking.png" % [_out, device]))
		for i: int in 400:
			if not tool.searching:
				break
			await process_frame
		await _frames(8)
		print("shots near: %s after: '%s' (can place %s)" % [device, str(tool.info()["text"]), str(tool.info()["can_confirm"])])
		sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_moved.png" % [_out, device]))
		shown += 1
		break
	print("shots near: %s %d searches" % [device, shown])
	sub.queue_free()
	await process_frame
