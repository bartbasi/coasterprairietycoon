# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A contact sheet of the entertainer costumes, each on a plain stand-in figure
## (legs, torso, arms, a box head, the sizes crowd_view.gd uses), from the
## game's camera angle and light. Needs a window. From the repo root:
##   bash scripts/gpu.sh 120 --path . --resolution 1600x700 -s res://tests/content/costume_sheet.gd -- out=C:/some/file.png
## Optional: zoom=N (meters of view height), night=1.

const Costumes: GDScript = preload("res://src/models/staff/costumes.gd")
const PITCH_DEG: float = 25.0
const YAW_DEG: float = 20.0

var args: Dictionary = {}
var style: ModelStyle = ModelStyle.new()
var _frames: int = 0
var _out: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_out = str(args.get("out", "res://docs/art/beta/models/costumes.png"))
	var root_node: Node3D = Node3D.new()
	root.add_child(root_node)
	var light: Node3D = load("res://src/render/lighting_view.gd").new()
	root_node.add_child(light)
	light.call("setup")
	light.call("set_night", float(args.get("night", "0")))
	var kit: MeshKit = MeshKit.new()
	for i: int in 2:
		kit.block(Vector3(-30.0, -0.2, -4.0 + 4.0 * float(i)), Vector3(30.0, 0.0, 4.0 * float(i)), ModelStyle.hex_lin("#7FCB4F") if i == 0 else ModelStyle.hex_lin("#6DBD45"))
	var gm: MeshInstance3D = MeshInstance3D.new()
	gm.mesh = kit.build()
	gm.material_override = style.material()
	root_node.add_child(gm)
	var n: int = Costumes.IDS.size()
	var tris: PackedStringArray = PackedStringArray()
	for i2: int in n:
		var id: String = Costumes.IDS[i2]
		var r: ModelResult = Costumes.build(id)
		tris.append("%s=%d" % [id, r.triangles])
		var base: MeshInstance3D = MeshInstance3D.new()
		base.mesh = _figure()
		base.material_override = style.material()
		base.position = Vector3(1.6 * (float(i2) - float(n - 1) * 0.5), 0.0, 0.0)
		root_node.add_child(base)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = r.mesh
		mi.material_override = style.material()
		mi.position = base.position
		root_node.add_child(mi)
	print("COSTUMES ", " ".join(tris))
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(args.get("zoom", "4.4"))
	var pitch: float = deg_to_rad(PITCH_DEG)
	var yaw: float = deg_to_rad(YAW_DEG)
	var center: Vector3 = Vector3(0.0, 1.0, 0.0)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	cam.transform = Transform3D(Basis.IDENTITY, center + back * 60.0).looking_at(center, Vector3.UP)
	cam.far = 200.0
	root_node.add_child(cam)
	cam.current = true


## Legs, torso, arms and a head box in plain colors, like a guest.
func _figure() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var pants: Color = ModelStyle.matte(ModelStyle.hex_lin("#3D4A7A"))
	var shirt: Color = ModelStyle.matte(ModelStyle.hex_lin("#4EA8DE"))
	var skin: Color = ModelStyle.matte(ModelStyle.hex_lin("#F2C9A0"))
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.095, 0.33, 0.0)), Vector3(0.08, 0.31, 0.08), pants)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.26, 0.86, 0.0)), Vector3(0.05, 0.22, 0.06), shirt)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.0)), Vector3(0.2, 0.26, 0.11), shirt)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.36, 0.0)), Vector3(0.17, 0.17, 0.17), skin)
	return kit.build()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 8:
		var img: Image = root.get_texture().get_image()
		var path: String = ProjectSettings.globalize_path(_out)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		print("COSTUMES saved ", path, " err ", img.save_png(path))
		quit(0)
	return false
