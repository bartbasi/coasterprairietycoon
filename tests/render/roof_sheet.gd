# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Houses with roofs that join, built with the real commands: one row per
## roof kind, in five sizes (1x1, 3x1, 2x2, 3x3, 4x3) and an L, walls one
## level high all round. A sheet of day and night from two turns. Needs a
## window. From the repo root:
##   bash scripts/gpu.sh 300 --path . --resolution 1600x900 -s res://tests/render/roof_sheet.gd -- roofs=castle_roof_tile,west_roof_tin out=<png> zoom=34
## before=1 draws every roof tile alone, as before roofs joined.
## sizes=6x10,5x5: draw only these sizes (the first one is in focus).

const RoofShapes = preload("res://src/render/roof_shapes.gd")
const WALLS: Dictionary = {
	"fair": "fair_wall_plank", "west": "west_wall_plank", "pirate": "pirate_wall_hull", "space": "space_wall_panel",
	"jungle": "jungle_wall_carved", "castle": "castle_wall_timber", "spooky": "spooky_wall_brick", "candy": "candy_wall_wafer",
}
const SIZES: Array = [[1, 1], [3, 1], [2, 2], [3, 3], [4, 3], [0, 0]]

var park: Park
var view: ParkView
var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var i: int = a.find("=")
		args[a.substr(0, i) if i >= 0 else a] = a.substr(i + 1) if i >= 0 else "1"
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _cmd(command: Dictionary, what: String) -> void:
	var res: CommandResult = park.execute(command)
	if not res.ok:
		print("ROOFS refused ", what, " ", res.error)


## The tiles of a house at (x0, y0): a w by h rectangle, or for [0, 0] an L.
static func _tiles(x0: int, y0: int, size: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if int(size[0]) == 0:
		for y: int in 2:
			for x: int in 4:
				out.append(Vector2i(x0 + x, y0 + y))
		for y2: int in range(2, 4):
			for x2: int in 2:
				out.append(Vector2i(x0 + x2, y0 + y2))
		return out
	for y3: int in int(size[1]):
		for x3: int in int(size[0]):
			out.append(Vector2i(x0 + x3, y0 + y3))
	return out


func _house(roof: String, wall: String, tiles: Array[Vector2i], posts: bool, paint: int = -1) -> void:
	var set: Dictionary = {}
	for t: Vector2i in tiles:
		set[t] = true
	if not posts:
		for t: Vector2i in tiles:
			for side: int in 4:
				if not set.has(t + World.DIRS[side]):
					_cmd(WorldArea.scenery_place_edge(wall, t.x, t.y, side, 0), "wall")
	for t2: Vector2i in tiles:
		_cmd(WorldArea.scenery_place(roof, t2.x, t2.y, 0, [paint, -1, -1, -1] if paint >= 0 else []), "roof " + roof)


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.world.setup(120, 90, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 120, 90), true)
	park.finance.add(park, "L01", 1000000000)
	var roofs: PackedStringArray = str(args.get("roofs", "castle_roof_tile")).split(",")
	var posts: bool = false
	RoofShapes.enabled = str(args.get("before", "0")) != "1"
	var row_h: int = 6
	# paint=<color index>: a second row of each kind in that color.
	var paint: int = int(args.get("paint", "-1"))
	var rows: int = roofs.size() * (2 if paint >= 0 else 1)
	var sizes: Array = SIZES
	if args.has("sizes"):
		sizes = []
		for wh: String in str(args["sizes"]).split(","):
			sizes.append([int(wh.get_slice("x", 0)), int(wh.get_slice("x", 1))])
			row_h = maxi(row_h, int(wh.get_slice("x", 1)) + 2)
	for r: int in rows:
		var k: int = r % roofs.size()

		var def: SceneryDef = lib.scenery_item(roofs[k])
		var theme: String = roofs[k].split("_")[0]
		var wall: String = str(WALLS.get(theme, "castle_wall_timber"))
		if def == null:
			print("ROOFS no def ", roofs[k])
			continue
		var x: int = 20
		for size: Array in sizes:
			var w: int = 4 if int(size[0]) == 0 else int(size[0])
			_house(roofs[k], wall, _tiles(x, 20 + r * row_h, size), posts, paint if r >= roofs.size() else -1)
			x += w + 2
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	# inside=1: see inside, so the roofs shrink away.
	view.set_see_inside(str(args.get("inside", "0")) == "1")
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(float(args.get("zoom", "34")))
	var cx: float = (20.0 + 15.0) * World.TILE
	var cz: float = (20.0 + float(rows * row_h) * 0.5 - 1.0) * World.TILE
	if args.has("sizes"):
		cx = (20.0 + float(sizes[0][0]) * 0.5) * World.TILE
		cz = (20.0 + float(sizes[0][1]) * 0.5) * World.TILE
	var f: Vector3 = Vector3(cx, park.world.ground_at(cx, cz) + 3.0, cz)
	rig.focus_on(f, true)
	var shots: Array[Image] = []
	for turn: int in [0, 1]:
		if turn == 1:
			rig.rotate_quarter(int(args.get("turn", "1")))
		# day=1: day only, the two turns side by side.
		for night: float in ([0.0] if str(args.get("day", "0")) == "1" else [0.0, 1.0]):
			view.set_night(night, 0)
			for i: int in 60:
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
				if i == 3:
					view.set_night(night, 0)
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			shots.append(img)
	var w0: int = shots[0].get_width()
	var h0: int = shots[0].get_height()
	var sheet: Image = Image.create(w0 * 2, h0 * (shots.size() / 2), false, Image.FORMAT_RGBA8)
	for q: int in shots.size():
		var cell: Vector2i = Vector2i(q, 0) if shots.size() == 2 else Vector2i(q % 2, q / 2)
		sheet.blit_rect(shots[q], Rect2i(0, 0, w0, h0), Vector2i(cell.x * w0, cell.y * h0))
	var scale: float = float(args.get("scale", "0.5"))
	sheet.resize(int(sheet.get_width() * scale), int(sheet.get_height() * scale), Image.INTERPOLATE_LANCZOS)
	var out: String = str(args.get("out", "user://roof_sheet.png"))
	sheet.save_png(out)
	print("ROOFS saved ", out)
	quit(0)
