# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## One contact sheet of rides or stalls, side by side on grass, from the game
## camera, by day or night, at rest or in a running pose. Needs a window.
##   bash scripts/gpu.sh 200 --path . --resolution 1700x1000 -s res://tests/content/review_sheet.gd -- ids=carousel,big_wheel cols=4 kind=rides out=C:/some/file.png
## Options: kind=rides|stalls, cols=N, night=1, pose=0.8 (running pose, 0 for
## rest), step=meters between items, size=meters of view height.

var args: Dictionary = {}
var style: ModelStyle = ModelStyle.new()
var _frames: int = 0
var _out: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_out = str(args.get("out", "res://docs/art/beta/models/review.png"))
	var kind: String = str(args.get("kind", "rides"))
	var root_node: Node3D = Node3D.new()
	root.add_child(root_node)
	var light: Node3D = load("res://src/render/lighting_view.gd").new()
	root_node.add_child(light)
	light.call("setup")
	light.call("set_night", float(args.get("night", "0")))
	var ids: PackedStringArray = str(args.get("ids", "")).split(",")
	var cols: int = int(args.get("cols", "4"))
	var step: float = float(args.get("step", "22" if kind == "rides" else "9"))
	var pose: float = float(args.get("pose", "0"))
	var rows: int = ceili(float(ids.size()) / float(cols))
	var half_w: float = step * float(cols) * 0.5
	var half_d: float = step * float(rows) * 0.5
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-half_w - 20.0, -0.2, -half_d - 20.0), Vector3(half_w + 20.0, 0.0, half_d + 20.0), ModelStyle.hex_lin("#7FCB4F"), 0.0)
	var gm: MeshInstance3D = MeshInstance3D.new()
	gm.mesh = kit.build()
	gm.material_override = style.material()
	root_node.add_child(gm)
	var tris: PackedStringArray = PackedStringArray()
	for i: int in ids.size():
		var def: Dictionary = _def(kind, ids[i])
		var model: String = str(def.get("model", ids[i]))
		var params: Dictionary = def.get("model_params", {})
		var res: ModelResult
		if kind == "rides":
			res = RideModels.build(model, params, style)
		else:
			res = StallModels.build(model, params, style)
		if res == null:
			print("no model ", ids[i])
			continue
		tris.append("%s=%d" % [ids[i], res.triangles])
		var at: Vector3 = Vector3(-half_w + step * (float(i % cols) + 0.5), 0.0, -half_d + step * (float(i / cols) + 0.5))
		var holder: Node3D = Node3D.new()
		holder.position = at
		root_node.add_child(holder)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = res.mesh
		mi.material_override = style.material()
		holder.add_child(mi)
		var world: Array[Transform3D] = []
		for p: int in res.parts.size():
			var part: Dictionary = res.parts[p]
			var xf: Transform3D = part["pivot"]
			if pose != 0.0:
				var amt: float = float(part["amount"])
				var axis: Vector3 = part["axis"]
				match str(part["anim"]):
					"spin":
						xf = xf * Transform3D(Basis(axis, pose * 2.0), Vector3.ZERO)
					"swing":
						xf = xf * Transform3D(Basis(axis, amt * pose), Vector3.ZERO)
					"bob", "slide":
						xf = xf.translated_local(axis * amt * pose)
					"lift":
						xf = xf.translated_local(axis * amt * absf(pose))
			var parent: int = int(part["parent"])
			if parent >= 0:
				xf = world[parent] * xf
			world.append(xf)
			var pm: MeshInstance3D = MeshInstance3D.new()
			pm.mesh = part["mesh"]
			pm.transform = xf
			pm.material_override = style.material()
			holder.add_child(pm)
	print("REVIEW ", " ".join(tris))
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(args.get("size", str(float(cols + rows) * step * 0.5)))
	var pitch: float = deg_to_rad(33.0)
	var yaw: float = deg_to_rad(45.0)
	var center: Vector3 = Vector3(0.0, 1.0, 0.0)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	cam.transform = Transform3D(Basis.IDENTITY, center + back * 120.0).looking_at(center, Vector3.UP)
	cam.far = 400.0
	root_node.add_child(cam)
	cam.current = true


func _def(kind: String, id: String) -> Dictionary:
	var p: String = "res://data/%s/%s.json" % ["rides" if kind == "rides" else "stalls", id]
	if not FileAccess.file_exists(p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed if parsed is Dictionary else {}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		var img: Image = root.get_texture().get_image()
		var path: String = ProjectSettings.globalize_path(_out)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		print("REVIEW saved ", path, " err ", img.save_png(path))
		quit(0)
	return false
