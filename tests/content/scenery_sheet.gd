# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Renders a contact sheet of scenery models from the game's camera angle, on
## grass, with the game's light. Needs a window. From the repo root:
##   bash scripts/gpu.sh 120 --path . --resolution 1600x900 -s res://tests/content/scenery_sheet.gd -- group=fair
## Groups: basics, fair, western, pirate, space, jungle, castle, spooky, candy.
## Or ids=a,b,c for any list. Optional: night=1, zoom=N (meters of view height),
## out=res://docs/art/beta/models/name.png. A themed group also shows a small
## house made of its walls and roof, to check that the pieces line up.

const PITCH_DEG: float = 33.0
const YAW_DEG: float = 45.0
const OUT_DIR: String = "res://docs/art/beta/models/"
const BASICS: Array[String] = [
	"tree_oak", "tree_maple", "tree_birch", "tree_blossom", "tree_pine", "bush_round", "hedge",
	"flower_bed", "rose_bed", "rock_small", "rock_large", "fence_plain", "fence_picket",
	"fountain_small", "fountain_large", "fountain_jets", "lamp", "bench", "litter_bin",
	"planter", "statue_plain", "wall_brick", "roof_flat", "lily_pads", "pier_post",
	"queue_screen", "launch_pad",
]

var args: Dictionary = {}
var style: ModelStyle = ModelStyle.new()
var cam: Camera3D
var _frames: int = 0
var _out: String = ""
var _ids: Array[String] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var group: String = str(args.get("group", "basics"))
	_out = str(args.get("out", OUT_DIR + "sheet_%s.png" % group))
	if args.has("ids"):
		for s: String in str(args["ids"]).split(","):
			_ids.append(s)
	elif group == "basics":
		_ids.append_array(BASICS)
	else:
		_ids = _theme_ids(group)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_build_scene(group)


func _theme_ids(prefix: String) -> Array[String]:
	var order: Array[String] = ["wall", "roof", "prop", "tree"]
	var found: Dictionary = {}
	var dir: DirAccess = DirAccess.open("res://data/scenery")
	for f: String in dir.get_files():
		if f.begins_with(prefix + "_") and f.ends_with(".json"):
			var d: Dictionary = _read(f.get_basename())
			var piece: String = str((d.get("model_params", {}) as Dictionary).get("piece", "prop"))
			if not found.has(piece):
				found[piece] = []
			(found[piece] as Array).append(f.get_basename())
	var out: Array[String] = []
	for piece: String in order:
		if found.has(piece):
			var list: Array = found[piece]
			list.sort()
			for id: Variant in list:
				out.append(str(id))
	return out


func _read(id: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string("res://data/scenery/%s.json" % id)) != OK:
		return {}
	return json.data if typeof(json.data) == TYPE_DICTIONARY else {}


func _params(id: String) -> Dictionary:
	return (_read(id).get("model_params", {}) as Dictionary)


func _place(parent: Node3D, id: String, xf: Transform3D) -> ModelResult:
	var r: ModelResult = ModelRegistry.build(id, _params(id), style)
	if r == null or r.mesh == null:
		push_warning("sheet: no model for " + id)
		return null
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = r.mesh
	mi.material_override = style.material()
	mi.transform = xf
	parent.add_child(mi)
	return r


func _build_scene(group: String) -> void:
	var root_node: Node3D = Node3D.new()
	root.add_child(root_node)
	var light: Node3D = load("res://src/render/lighting_view.gd").new()
	root_node.add_child(light)
	light.call("setup")
	light.call("set_night", float(args.get("night", "0")))
	# Grass.
	var kit: MeshKit = MeshKit.new()
	var grass: Color = ModelStyle.hex_lin("#7FCB4F")
	var grass2: Color = ModelStyle.hex_lin("#6DBD45")
	for i: int in 24:
		kit.block(Vector3(-60.0, -0.2, -40.0 + 4.0 * float(i)), Vector3(60.0, 0.0, -36.0 + 4.0 * float(i)), grass if i % 2 == 0 else grass2)
	var gm: MeshInstance3D = MeshInstance3D.new()
	gm.mesh = kit.build()
	gm.material_override = style.material()
	root_node.add_child(gm)
	# Layout: cells of 5 m, a 2x2 piece takes 2 cells each way.
	var per_row: int = int(args.get("cols", "7" if group == "basics" else "6"))
	var x: float = 0.0
	var z: float = 0.0
	var col: int = 0
	var max_x: float = 0.0
	var tris: PackedStringArray = PackedStringArray()
	var bigs: Array[String] = []
	for id: String in _ids:
		if str(_params(id).get("size", "F")) == "2x2":
			bigs.append(id)
			continue
		if col >= per_row:
			col = 0
			x = 0.0
			z += 6.0
		var r: ModelResult = _place(root_node, id, Transform3D(Basis.IDENTITY, _lay(x + 2.5, z + 3.0)))
		if r != null:
			tris.append("%s=%d" % [id, r.triangles])
		x += 5.0
		col += 1
		max_x = maxf(max_x, x)
	var rows_end: float = z + 6.0
	x = 0.0
	if not bigs.is_empty():
		for id2: String in bigs:
			var r2: ModelResult = _place(root_node, id2, Transform3D(Basis.IDENTITY, _lay(x + 4.5, rows_end + 4.5)))
			if r2 != null:
				tris.append("%s=%d" % [id2, r2.triangles])
			x += 9.0
		rows_end += 9.0
	if group != "basics" and not args.has("ids"):
		var hz: float = rows_end - 4.5 if not bigs.is_empty() else rows_end + 3.0
		_house(root_node, group, x, hz)
		x += 12.0
		if bigs.is_empty():
			rows_end += 6.0
	max_x = maxf(max_x, x)
	print("SHEET ", " ".join(tris))
	var center: Vector3 = _lay(max_x * 0.5, rows_end * 0.5) + Vector3(0.0, 1.0, 0.0)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(args.get("zoom", str(maxf(max_x / 1.75 + 1.0, rows_end * sin(deg_to_rad(PITCH_DEG)) * 1.3 + 8.0))))
	var pitch: float = deg_to_rad(PITCH_DEG)
	var yaw: float = deg_to_rad(YAW_DEG)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	cam.transform = Transform3D(Basis.IDENTITY, center + back * 200.0).looking_at(center, Vector3.UP)
	cam.far = 500.0
	root_node.add_child(cam)
	cam.current = true


## A one tile house: four walls, the first two alternating, and a roof.
## Layout x runs along the screen, z down the screen.
func _lay(x: float, z: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(YAW_DEG)) * Vector3(x, 0.0, z)


func _house(parent: Node3D, _group: String, lx: float, lz: float) -> void:
	var walls: Array[String] = []
	var roofs: Array[String] = []
	for id: String in _ids:
		var piece: String = str(_params(id).get("piece", ""))
		if piece == "wall":
			walls.append(id)
		elif piece == "roof":
			roofs.append(id)
	if walls.is_empty():
		return
	for k: int in roofs.size():
		var o: Vector3 = _lay(lx + 2.5 + float(k) * 6.0, lz)
		var sides: Array = [[Vector3(0.0, 0.0, 2.0), 0], [Vector3(2.0, 0.0, 0.0), 1], [Vector3(0.0, 0.0, -2.0), 2], [Vector3(-2.0, 0.0, 0.0), 3]]
		for s: int in 4:
			var wid: String = walls[(s + k) % walls.size()]
			var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(sides[s][1]) * PI * 0.5), o + (sides[s][0] as Vector3))
			_place(parent, wid, xf)
		_place(parent, roofs[k], Transform3D(Basis.IDENTITY, o))


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 8:
		var img: Image = root.get_texture().get_image()
		var path: String = ProjectSettings.globalize_path(_out)
		var err: int = img.save_png(path)
		print("SHEET saved ", path, " err ", err)
		quit(0)
	return false
