# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of the Land tool's preview: new ground, a pit, levelling, new
## water and a refused change, each the way the tool shows it, at the size a
## phone shows it. Needs a window. From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 2176x1812 -s res://tests/render/land_capture.gd -- dp=2.33
## Optional after "--": dp=<pixels per dp>, zoom=<dp per tile>.
## PNGs go to docs/art/land/.

const OUT: String = "res://docs/art/land/"
const LandGhost = preload("res://src/render/land_ghost.gd")

var park: Park
var view: ParkView
var ghost: LandGhost
var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 3)
	park.world.setup(40, 40, 2)
	park.world.set_owned_rect(Rect2i(0, 0, 36, 40), true)
	park.finance.add(park, "L01", 100000000)
	# A small hill to work next to.
	park.execute(LandArea.raise(Rect2i(24, 10, 3, 3), 3))
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	park.clock.tick = 3000
	view.set_night(0.0, 0)
	ghost = LandGhost.new()
	view.add_child(ghost)
	ghost.setup(park.world, view.style)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.px_per_dp = float(args.get("dp", "1"))
	rig.set_zoom(float(args.get("zoom", "24")))
	var shots: Array = [
		["raise", LandArea.raise(Rect2i(14, 14, 3, 3), 2), Rect2i(14, 14, 3, 3), "Raise 2 m  $120"],
		["lower", LandArea.raise(Rect2i(14, 14, 3, 3), -2), Rect2i(14, 14, 3, 3), "Lower 2 m  $120"],
		["level", LandArea.level(Rect2i(22, 9, 4, 4), 2), Rect2i(22, 9, 4, 4), "Level  $300"],
		["water", LandArea.water(Rect2i(14, 14, 4, 3), 2), Rect2i(14, 14, 4, 3), "Water  $200"],
		["refused", LandArea.raise(Rect2i(34, 14, 3, 3), 2), Rect2i(34, 14, 3, 3), "Not our land"],
	]
	for s: Array in shots:
		var command: Dictionary = s[1]
		var sel: Rect2i = s[2]
		if str(s[0]) == "water":
			# Dig a pit first so the water has somewhere to go.
			park.execute(LandArea.raise(Rect2i(14, 14, 4, 3), -2))
		var res: CommandResult = park.check(command)
		var corners: Array = res.data.get("corners", [])
		var waters: Array = res.data.get("water", [])
		var bad: Array = res.data.get("bad", [])
		var marked: Array[Vector2i] = []
		print("CAP %s ok %s %s corners %d water %d" % [s[0], str(res.ok), res.error, corners.size(), waters.size()])
		ghost.show_preview(sel, corners, waters, res.ok or res.error == "no_change", bad, marked, false, str(s[3]))
		rig.focus_on(Vector3((sel.position.x + sel.size.x * 0.5) * World.TILE, 2.0, (sel.position.y + sel.size.y * 0.5) * World.TILE), true)
		for f: int in 4:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(OUT + "land_%s.png" % s[0]))
		print("CAP saved ", s[0])
	quit(0)
