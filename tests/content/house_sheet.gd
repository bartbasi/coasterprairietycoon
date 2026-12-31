# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A small two level house per theme, built from the wall, door, window and
## trim pieces and a postless roof, seen as the player sees it, from the four
## turns. Needs a window. From the repo root:
##   bash scripts/gpu.sh 600 --path . --resolution 2200x1300 -s res://tests/content/house_sheet.gd -- themes=fair,west,castle zoom=40 night=0 tag=a
## Writes docs/art/beta/content/house_<tag>_q0.png to _q3.png. The pieces are put
## in the view by hand (the simulation does not place roofs on walls yet), so
## this checks the shapes and how they meet, not the placing rules.

# theme: [door, window, plain, trim, roof]
const SETS: Dictionary = {
	"fair": ["fair_wall_door", "fair_wall_window", "fair_wall_canvas", "fair_edge_valance", "fair_roof_canopy"],
	"west": ["west_wall_door", "west_wall_window_plank", "west_wall_plank", "west_edge_false_front", "west_roof_shingle"],
	"castle": ["castle_wall_gate", "castle_wall_slit", "castle_wall_timber", "castle_edge_eave", "castle_roof_tile"],
	"pirate": ["pirate_wall_door", "pirate_wall_window", "pirate_wall_hull", "pirate_edge_rail", "pirate_roof_thatch"],
	"space": ["space_wall_door", "space_wall_glass", "space_wall_panel", "space_edge_trim", "space_roof_dome"],
	"jungle": ["jungle_wall_door", "jungle_wall_window", "jungle_wall_carved", "jungle_edge_lintel", "jungle_roof_leaf"],
	"spooky": ["spooky_wall_door", "spooky_wall_brick", "spooky_wall_crooked", "spooky_edge_gutter", "spooky_roof_slate"],
	"candy": ["candy_wall_door", "candy_wall_window", "candy_wall_frosting", "candy_edge_icing", "candy_roof_gumdrop"],
}
const ORIGIN_Y: float = 0.0

var park: Park
var view: ParkView
var args: Dictionary = {}
var _models: Dictionary = {}
var _mat: Material


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _mesh(id: String) -> ArrayMesh:
	if _models.has(id):
		return _models[id]
	var style: ModelStyle = ModelStyle.new()
	if _mat == null:
		_mat = style.material()
	var params: Dictionary = {"posts": false} if id.contains("_roof_") else {}
	var m: ModelResult = SceneryModels.build(id, params, style)
	if m == null:
		print("HOUSE no model ", id)
		_models[id] = null
		return null
	print("HOUSE ", id, " triangles ", m.triangles)
	_models[id] = m.mesh
	return m.mesh


func _put(parent: Node3D, id: String, pos: Vector3, yaw: float) -> void:
	var mesh: ArrayMesh = _mesh(id)
	if mesh == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)


## One edge piece from the outside tile (tx, ty), on its side, at a level.
func _edge(parent: Node3D, id: String, tx: int, ty: int, side: int, level: int) -> void:
	var p: Vector3 = park.world.edge_pos(Vector2i(tx, ty), side, level)
	_put(parent, id, p, float(posmod(World.edge_rot(side), 4)) * PI * 0.5)


## A house of two tiles by one, two levels high, built with the real commands:
## walls and trims by scenery_place_edge, roofs by scenery_place, and a path that
## runs through a door in the front wall and a door in the back wall. Prints
## every refusal.
func _house(_parent: Node3D, set_id: String, x0: int, y0: int) -> void:
	var s: Array = SETS[set_id]
	var door: String = s[0]
	var window: String = s[1]
	var plain: String = s[2]
	var trim: String = s[3]
	var roof: String = s[4]
	var path: Array = []
	for y: int in range(y0 - 2, y0 + 3):
		path.append([x0, y, park.world.tile_low(Vector2i(x0, y)), -1])
	_cmd(WorldArea.path_place(path, PathNode.KIND_PATH, "paved"), "path " + set_id)
	for i: int in 2:
		var x: int = x0 + i
		# Front (south): outside tiles at y0 + 1, edge on their north side. The
		# path runs through the door at the first tile.
		_cmd(WorldArea.scenery_place_edge(door if i == 0 else window, x, y0 + 1, 0, 0), "front " + set_id)
		_cmd(WorldArea.scenery_place_edge(window, x, y0 + 1, 0, 1), "front up " + set_id)
		# Back (north): outside tiles at y0 - 1, edge on their south side.
		_cmd(WorldArea.scenery_place_edge(door if i == 0 else plain, x, y0 - 1, 2, 0), "back " + set_id)
		_cmd(WorldArea.scenery_place_edge(window if i == 0 else plain, x, y0 - 1, 2, 1), "back up " + set_id)
	# The two ends.
	_cmd(WorldArea.scenery_place_edge(window, x0 + 2, y0, 3, 0), "east " + set_id)
	_cmd(WorldArea.scenery_place_edge(plain, x0 + 2, y0, 3, 1), "east up " + set_id)
	_cmd(WorldArea.scenery_place_edge(plain, x0 - 1, y0, 1, 0), "west " + set_id)
	_cmd(WorldArea.scenery_place_edge(window, x0 - 1, y0, 1, 1), "west up " + set_id)
	for i2: int in 2:
		_cmd(WorldArea.scenery_place(roof, x0 + i2, y0, 0), "roof " + set_id)
	if str(args.get("trim", "1")) == "1":
		for i3: int in 2:
			var tx: int = x0 + i3
			_cmd(WorldArea.scenery_place_edge(trim, tx, y0 + 1, 0, 2), "trim front " + set_id)
			_cmd(WorldArea.scenery_place_edge(trim, tx, y0 - 1, 2, 2), "trim back " + set_id)
		_cmd(WorldArea.scenery_place_edge(trim, x0 + 2, y0, 3, 2), "trim east " + set_id)
		_cmd(WorldArea.scenery_place_edge(trim, x0 - 1, y0, 1, 2), "trim west " + set_id)


func _cmd(command: Dictionary, what: String) -> void:
	var res: CommandResult = park.execute(command)
	if not res.ok:
		print("HOUSE refused ", what, " ", res.error, " ", str(res.data))


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.world.setup(100, 70, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 100, 70), true)
	park.finance.add(park, "L01", 1000000000)
	var sets: PackedStringArray = str(args.get("themes", "fair,west,castle")).split(",")
	var per_row: int = int(args.get("per_row", "8"))
	var doors: bool = str(args.get("doors", "0")) == "1"
	if not doors:
		for i: int in sets.size():
			_house(null, sets[i], 20 + (i % per_row) * 7, 20 + (i / per_row) * 8)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	var holder: Node3D = Node3D.new()
	view.add_child(holder)
	if doors:
		for i2: int in sets.size():
			_edge(holder, SETS[sets[i2]][0], 20 + i2 * 2, 21, 0, 0)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(float(args.get("zoom", "40")))
	var cols: int = mini(sets.size(), per_row)
	var cx: float = (20.0 + float(cols - 1) * (1.0 if doors else 3.5) + 1.0) * World.TILE + 2.0
	var cz: float = (21.0 if doors else 22.0) + (0.0 if doors else float((sets.size() - 1) / per_row) * 4.0 - 1.0)
	var f: Vector3 = Vector3(cx, 0.0, cz * World.TILE)
	f.y = park.world.ground_at(f.x, f.z)
	rig.focus_on(f, true)
	rig.rotate_quarter(int(args.get("rot", "0")))
	var night: float = float(args.get("night", "0"))
	view.set_night(night, 0)
	for i: int in 120:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		if i == 3:
			view.set_night(night, 0)
		await process_frame
	await RenderingServer.frame_post_draw
	var tag: String = str(args.get("tag", "a"))
	if str(args.get("full", "0")) == "1":
		var one: Image = root.get_viewport().get_texture().get_image()
		one.save_png(ProjectSettings.globalize_path("res://docs/art/beta/content/house_%s.png" % tag))
		print("HOUSE saved ", tag)
		quit(0)
		return
	var cs: PackedStringArray = str(args.get("crop", "1100,650")).split(",")
	var cw: int = int(cs[0])
	var ch: int = int(cs[1])
	var sheet: Image = Image.create(cw * 2, ch * 2, false, Image.FORMAT_RGBA8)
	for q: int in 4:
		if q > 0:
			rig.rotate_quarter(1)
			for i: int in 90:
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
				await process_frame
			await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var x0: int = maxi(0, img.get_width() / 2 - cw / 2)
		var y0: int = maxi(0, img.get_height() / 2 - ch / 2)
		sheet.blit_rect(img, Rect2i(x0, y0, cw, ch), Vector2i((q % 2) * cw, (q / 2) * ch))
	var path: String = "res://docs/art/beta/content/house_%s.png" % tag
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("HOUSE saved ", path)
	quit(0)
