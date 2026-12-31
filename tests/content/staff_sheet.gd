# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The nine entertainer costumes drawn by the real CrowdView, standing in a
## row on a lawn, at three zoom levels (near, middle, far) and by night.
## Also the other three staff jobs. Needs a window. From the repo root:
##   bash scripts/gpu.sh 200 --path . --resolution 1600x500 -s res://tests/content/staff_sheet.gd -- out=C:/some/folder
## Optional: zoom=N (dp per tile; 66 is normal), night=1.

const CrowdView: GDScript = preload("res://src/render/crowd_view.gd")

var args: Dictionary = {}
var park: Park
var crowd: Node3D
var cam: Camera3D
var out_dir: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out_dir = str(args.get("out", "res://docs/art/beta/content")).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.world.setup(16, 16, 10)
	var root_node: Node3D = Node3D.new()
	root.add_child(root_node)
	var light: Node3D = load("res://src/render/lighting_view.gd").new()
	root_node.add_child(light)
	light.call("setup")
	light.call("set_night", float(args.get("night", "0")))
	var style: ModelStyle = ModelStyle.new()
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-4.0, -0.2, -2.0), Vector3(40.0, 0.0, 6.0), ModelStyle.hex_lin("#7FCB4F"))
	var gm: MeshInstance3D = MeshInstance3D.new()
	gm.mesh = kit.build()
	gm.material_override = style.material()
	root_node.add_child(gm)
	# One staff member per costume (look bits 9 to 12), then the three jobs.
	var found: Dictionary = {}
	var ids: Array[int] = []
	var probe: int = 1
	while found.size() < 9 and probe < 5000:
		var s: StaffMember = StaffMember.new()
		s.id = probe
		s.kind = "entertainer"
		var c: int = (int(CrowdView.call("staff_bits", s)) >> 9) & 15
		if not found.has(c):
			found[c] = probe
		probe += 1
	for c2: int in 9:
		ids.append(int(found[c2]))
	var kinds: Array[String] = ["entertainer", "entertainer", "entertainer", "entertainer", "entertainer", "entertainer", "entertainer", "entertainer", "entertainer", "handyman", "mechanic", "security"]
	var i: int = 0
	for k: String in kinds:
		var m: StaffMember = StaffMember.new()
		m.id = ids[i] if i < 9 else 7000 + i
		m.kind = k
		m.seg_a = Vector3(1.4 * float(i) + 1.0, 0.0, 1.0)
		m.seg_b = m.seg_a
		park.staff.by_id[m.id] = m
		park.staff.ids.append(m.id)
		i += 1
	crowd = CrowdView.new() as Node3D
	root_node.add_child(crowd)
	crowd.call("setup", park, style)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 200.0
	root_node.add_child(cam)
	cam.current = true
	_run.call_deferred()


func _run() -> void:
	var shots: Array = [["near", 4.5, 100.0], ["mid", 8.0, 40.0], ["far", 16.0, 10.0]]
	for shot: Array in shots:
		var size: float = float(shot[1])
		cam.size = size
		var pitch: float = deg_to_rad(30.0)
		var yaw: float = deg_to_rad(20.0)
		var center: Vector3 = Vector3(9.3, 1.0, 1.0)
		var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
		cam.transform = Transform3D(Basis.IDENTITY, center + back * 60.0).looking_at(center, Vector3.UP)
		for f: int in 20:
			crowd.call("update_view", 0.5, float(shot[2]))
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		print("STAFF ", shot[0], " ", img.save_png(ProjectSettings.globalize_path(out_dir + "staff_" + str(shot[0]) + ".png")))
	quit(0)
