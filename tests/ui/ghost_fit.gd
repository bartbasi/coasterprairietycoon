# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The first picture of a placed design: on the first pick, and after every
## Turn, every corner of the footprint and the highest point of the track must
## project inside the free view without the bars over it, on the four forms. A drag must not move the
## camera. Needs a window:
##     bash scripts/gpu.sh 200 --path . --script res://tests/ui/ghost_fit.gd
## Options after "--": --device=phone,fold,cover,windows --text=100|200
## Pictures go to user://ghost_fit/. Exit code 0 means every check passed.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "touch": 1, "inset": Vector4(11, 0, 0, 5)},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0, "inset": Vector4(0, 0, 0, 0)},
}
const SLOT: String = "builtin:junior_coaster_meadow_hopper"

var _devices: PackedStringArray = PackedStringArray(["phone", "fold", "cover", "windows"])
var _text: int = 100
var _out: String = "user://ghost_fit/"
var _failed: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_text = int(arg.trim_prefix("--text="))
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _check(device: String, ok: bool, words: String) -> void:
	print("ghost fit: %s %s: %s" % ["ok  " if ok else "FAIL", device, words])
	if not ok:
		_failed += 1


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		await _device(device)
	print("ghost fit: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)


func _device(device: String) -> void:
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	var inset: Vector4 = spec["inset"]
	UiScale.has_inset_override = inset != Vector4.ZERO
	UiScale.inset_override = inset
	UiSettings.text_percent = _text
	UiSettings.apply_scale()
	var sub: SubViewport = SubViewport.new()
	sub.size = spec["size"]
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sub)
	await _frames(2)
	var shell: UiAppShell = UiAppShell.new()
	shell.make_audio = false
	sub.add_child(shell)
	await _frames(4)
	shell._begin_new("sandbox_meadow")
	await _frames(6)
	var screen: UiParkScreen = shell.park_screen
	screen.set_speed(0)
	screen._place_design(SLOT)
	await _frames(4)
	var tool: DesignTool = screen.tools.designing
	if tool != null:
		tool.finish_search()
		await _frames(2)
	if tool == null:
		_check(device, false, "the placing tool opened")
	else:
		await _look(device, screen, tool, sub, "first pick")
		for turn: int in 4:
			tool.rotate()
			await _frames(3)
			await _look(device, screen, tool, sub, "turn %d" % (turn + 1))
		# A drag must not move the camera.
		var cam: CameraRig = screen.tools.camera()
		var focus: Vector3 = cam.focus
		var zoom: float = cam.zoom_dp
		var middle: Vector2 = screen.tools.free_view_center()
		tool.drag_start(middle)
		for step: int in 6:
			tool.drag_move(middle + Vector2(30.0, 20.0) * float(step))
			await _frames(2)
		tool.drag_end(middle)
		_check(device, cam.focus.is_equal_approx(focus) and is_equal_approx(cam.zoom_dp, zoom), "a drag leaves the camera where it was")
	shell.queue_free()
	sub.queue_free()
	await _frames(2)


## Every corner at the ground and at the top of the track must be inside the
## free view. The top comes from the segments, not from the design's number.
func _look(device: String, screen: UiParkScreen, tool: DesignTool, sub: SubViewport, when: String) -> void:
	var host: ToolHost = screen.tools
	var cam3: Camera3D = host.camera().camera()
	var free: Rect2 = tool.view_box()
	var park: Park = screen.park
	var foot: Rect2i = tool.footprint_rect()
	var top: float = 0.0
	for seg: TrackSegment in DesignTool.plan(tool.design, tool.station_tile(), tool.platform_z(), tool.rot):
		top = maxf(top, seg.top)
	var worst: Vector2 = Vector2.ZERO
	var inside: bool = true
	for corner: Vector2i in [foot.position, Vector2i(foot.end.x, foot.position.y), foot.end, Vector2i(foot.position.x, foot.end.y)]:
		var x: float = float(corner.x) * World.TILE
		var z: float = float(corner.y) * World.TILE
		var ground: float = park.world.ground_at(clampf(x, 0.0, park.world.width * World.TILE), clampf(z, 0.0, park.world.height * World.TILE))
		for y: float in [ground, maxf(ground, top)]:
			var at: Vector2 = cam3.unproject_position(Vector3(x, y, z))
			if not free.has_point(at):
				inside = false
				worst = at
	_check(device, inside, "%s: the whole layout is inside the free view %s%s" % [when, str(free), "" if inside else ", a point at %s, footprint %s, zoom %.1f dp, focus %s, map %d by %d" % [str(worst), str(foot), host.camera().zoom_dp, str(host.camera().focus), park.world.width, park.world.height]])
	var image: Image = sub.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("%s%s_%s%s.png" % [_out, device, when.replace(" ", "_"), "" if _text == 100 else "_t%d" % _text]))
