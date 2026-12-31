# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Every hair style and hat on seated riders, seen from behind as from the
## seat behind, and from behind at an angle: the top row the fine figure of
## the car ahead (CrowdView RIDER_NEAR), the bottom row the plain one. Needs
## a window:
##     bash scripts/gpu.sh 300 --path . --resolution 1200x700 -s res://tests/render/heads_sheet.gd -- out=<folder>

const CrowdView = preload("res://src/render/crowd_view.gd")
## Each figure: label, hair style (0 short, 1 long, 2 bun, 3 cap), extra bits.
const LOOKS: Array = [["short", 0, 0], ["long", 1, 0], ["bun", 2, 0], ["cap", 3, 0], ["hat", 0, CrowdView.BIT_HAT], ["long+hat", 1, CrowdView.BIT_HAT], ["vip", 0, CrowdView.BIT_VIP]]
const STEP: float = 0.9

var park: Park
var view: ParkView
var out_dir: String = "user://"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4).trim_suffix("/") + "/"
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 11)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	park.weather.kind = Weather.Kind.SUNNY
	park.clock.tick += posmod(2500 - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


func _run() -> void:
	var w: World = park.world
	var base: Vector3 = Vector3(w.width * World.TILE * 0.5, 0.0, w.height * World.TILE * 0.5)
	base.y = w.ground_height_at(base) if w.has_method("ground_height_at") else 0.0
	base.y += 3.0
	var xfs: Array[Transform3D] = []
	var looks: PackedInt32Array = PackedInt32Array()
	for row: int in 2:
		for i: int in LOOKS.size():
			var l: Array = LOOKS[i]
			# Brown hair (1), mid skin (2), shirt i.
			var bits: int = (i % 8) | (2 << 5) | (1 << 7) | (int(l[1]) << 9) | int(l[2])
			var code: int = bits | CrowdView.RIDER_CODED
			if row == 0:
				code |= CrowdView.RIDER_NEAR
			xfs.append(Transform3D(Basis.IDENTITY, base + Vector3((float(i) - 3.0) * STEP, 0.0, float(row) * 3.0)))
			looks.append(code)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.make_current()
	var plain_mmi: MultiMeshInstance3D = view.crowd.get("_riders")
	var meshes: Dictionary = {"plain": view.crowd.get("rider_mesh"), "mid": view.crowd.get("rider_mid_mesh"), "tiny": CrowdView.make_tiny_mesh(false)}
	for shot: Array in [["behind", 0.0], ["angle", 40.0], ["side", 90.0], ["front", 180.0]]:
		for kind: String in ["fine", "plain", "mid", "tiny"]:
			var row: int = 0 if kind == "fine" else 1
			if row == 1:
				plain_mmi.multimesh.mesh = meshes[kind]
			view.crowd.call("set_riders", xfs, looks)
			var target: Vector3 = base + Vector3(0.0, 0.74, float(row) * 3.0)
			var dir: Vector3 = Vector3(sin(deg_to_rad(float(shot[1]))), 0.0, cos(deg_to_rad(float(shot[1]))))
			cam.global_position = target + dir * 4.6 + Vector3(0.0, 0.6, 0.0)
			cam.look_at(target, Vector3.UP)
			for f: int in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			var file: String = "%sheads_%s_%s.png" % [out_dir, shot[0], kind]
			img.save_png(file)
			print("HEADS saved %s" % file)
	quit()
