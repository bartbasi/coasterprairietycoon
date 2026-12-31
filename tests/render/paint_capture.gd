# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of player colors (MeshKit.paint_from(), paint_color()): six
## carousels, six burger stalls and six rows of picket fence in a sandbox,
## one color set each (the first keeps the models' own colors), by day and
## at night, plus the ghost of a painted fence row and the panel preview.
## Needs a window. From the repo root:
##     bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/render/paint_capture.gd -- out=<folder>
##
## Until the builders mark their own slots, this script marks them on the
## built models with MeshKit.paint_color() (the slots below are an example,
## not the content's choice) and sets the paint on the park's records
## directly, so the definitions need no "paint_slots" yet.

const ModelCacheScript = preload("res://src/render/model_cache.gd")
const RideViewScript = preload("res://src/render/ride_view.gd")
const GentleUtil = preload("res://src/models/rides/gentle_util.gd")
const SceneryKit = preload("res://src/models/scenery/scenery_kit.gd")

## Six color sets, slot 1 to 4 by PaintPalette id ("" the own color): the
## models' own colors, then the ready sets Big Top, Candy Stripe, Saloon,
## Canopy and Bubble Gum of FEATURES F1.
const SET_IDS: Array[Array] = [
	["", "", "", ""],
	["cherry", "white", "sunshine", "royal"],
	["magenta", "white", "sky", "navy"],
	["cherry", "cream", "timber", "gold"],
	["forest", "lime", "timber", "orange"],
	["pink", "white", "sky", "lavender"],
]

var SETS: Array[Array] = []
var args: Dictionary = {}
var out_dir: String = "res://docs/art/beta/paint/"


func _initialize() -> void:
	for ids: Array in SET_IDS:
		var set: Array = []
		for id: Variant in ids:
			var found: int = -1
			for i: int in PaintPalette.count():
				if PaintPalette.id_of(i) == str(id):
					found = i
			set.append(found)
		SETS.append(set)
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


## The example slots of the three models: [slot, own color] each.
func _slots(model_id: String) -> Array:
	match model_id:
		"carousel":
			# Main, second, trim, base.
			return [[0, GentleUtil.gl("magenta")], [1, GentleUtil.gl("sky")], [2, GentleUtil.mt("gold")], [3, GentleUtil.gl("warm")]]
		"burger_stall":
			# Body, awning, roof (the sign keeps its own colors).
			var o: Dictionary = StallLooks.look("burger_stall")
			return [[0, o["body"]], [1, o["awn_a"]], [2, o["roof"]]]
		"fence_picket":
			# The pickets (white first, so the warm ones stay warmer), then the rails.
			return [[0, SceneryKit.gl("white")], [0, SceneryKit.gl("warm_white")], [1, SceneryKit.gl("sky")]]
	return []


## A mesh with the slots marked, as a builder would mark them.
func _painted_mesh(mesh: ArrayMesh, slots: Array) -> ArrayMesh:
	if mesh == null or mesh.get_surface_count() == 0:
		return mesh
	var kit: MeshKit = MeshKit.new()
	RideViewScript._append_mesh(kit, mesh, Transform3D.IDENTITY)
	for s: Array in slots:
		kit.paint_color(int(s[0]), s[1] as Color)
	return kit.build(false)


## Builds the model, marks its slots and leaves it in the shared model store
## under the key the park's views will ask for.
func _prime(style: ModelStyle, model_id: String, params: Dictionary, size: Vector3) -> void:
	var cache: RefCounted = ModelCacheScript.new(style)
	var m: ModelResult = ModelRegistry.build(model_id, params, style)
	var slots: Array = _slots(model_id)
	m.mesh = _painted_mesh(m.mesh, slots)
	for part: Dictionary in m.parts:
		part["mesh"] = _painted_mesh(part.get("mesh") as ArrayMesh, slots)
	# Under the views' own size too: the ghost (3.4, 3, 3.4) and the panel
	# preview (3, 3, 3) ask with their own. Once the builders mark their
	# slots, any size gives a painted model and none of this is needed.
	for s: Vector3 in [size, Vector3(3.4, 3.0, 3.4), Vector3(3.0, 3.0, 3.0)]:
		cache.call("put", cache.call("key_of", model_id, params, s), m)
	print("PAINT primed ", model_id, " lum ", m.paint_lum)


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 48, "terrain": "flat", "seed": 3}))
	park.finance.cash = 100000000
	park.weather.climate = ""
	var view: ParkView = ParkView.new()
	var carousel: RideDef = lib.ride("carousel")
	var burger: StallDef = lib.stall("burger_stall")
	var fence: SceneryDef = lib.scenery_item("fence_picket")
	_prime(view.style, carousel.model, carousel.model_params, RideViewScript.ride_size(carousel))
	_prime(view.style, burger.model, burger.model_params, RideViewScript.STALL_SIZE)
	_prime(view.style, fence.model, fence.model_params, Vector3(3.0, maxf(float(fence.clearance) * 0.8, 1.0), 3.0))
	var bad: int = 0
	for i: int in SETS.size():
		var x: int = 8 + (i % 3) * 6
		@warning_ignore("integer_division")
		var y: int = 10 + (i / 3) * 7
		bad += _put(park, RideArea.ride_place("carousel", x, y, 0))
		bad += _put(park, RideArea.stall_place("burger_stall", x + 4, y + 1, 0))
		for k: int in 4:
			bad += _put(park, WorldArea.scenery_place_edge("fence_picket", x + k, y + 4, 0, 0))
	print("PAINT refused ", bad)
	# The colors, set on the records (as a paint command will).
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		r.paint = PackedInt32Array(SETS[_set_at(r.tile)])
	for id: int in park.stalls.by_id:
		var s: Stall = park.stalls.by_id[id]
		s.paint = PackedInt32Array(SETS[_set_at(s.tile)])
	for id: int in park.world.scenery:
		var item: Dictionary = park.world.scenery_item(id)
		item["paint"] = SETS[_set_at(item["tile"] as Vector2i)].duplicate()
	# No money signs over the new builds.
	park.events.drain()
	root.add_child(view)
	view.show_park(park)
	ModelStyle.set_motion(0.0)
	view.terrain.finish_pending()
	view.scenery.finish_pending()
	view.camera().reduce_motion = true
	await process_frame
	var zoom: float = float(args.get("zoom", "64"))
	for when: String in ["day", "night"]:
		await _shot(park, view, "paint_" + when, Vector2i(16, 15), zoom, when == "night")
	# Far out: the far meshes keep the colors.
	await _shot(park, view, "paint_far", Vector2i(16, 15), 14.0, false)
	# The ghost of a painted fence row next to an unpainted one.
	var pieces: Array = []
	for x: int in range(8, 16):
		pieces.append({"def": "fence_picket", "tile": Vector2i(x, 32), "edge": 0, "level": 0})
	view.show_ghost_edges(pieces, true, PackedInt32Array([0, 12, -1, -1]))
	view.show_ghost_model("burger_stall", burger.model_params, Transform3D(Basis.IDENTITY, Vector3(19 * World.TILE, 0.0, 33 * World.TILE)), true, PackedInt32Array([9, 17, 21, -1]))
	await _shot(park, view, "paint_ghost", Vector2i(13, 32), 56.0, false)
	view.clear_ghost()
	view.queue_free()
	await process_frame
	await _previews(carousel, burger, fence)
	quit(0)


func _set_at(tile: Vector2i) -> int:
	@warning_ignore("integer_division")
	var col: int = clampi((tile.x - 8) / 6, 0, 2)
	var row: int = 0 if tile.y < 17 else 1
	return row * 3 + col


func _put(park: Park, command: Dictionary) -> int:
	var r: CommandResult = park.execute(command)
	if r.ok:
		return 0
	print("PAINT refused ", command, " ", r.error)
	return 1


func _shot(park: Park, view: ParkView, name: String, tile: Vector2i, zoom: float, night: bool) -> void:
	var w: World = park.world
	var rig: CameraRig = view.camera()
	var focus: Vector3 = Vector3((tile.x + 0.5) * World.TILE, 0.0, (tile.y + 0.5) * World.TILE)
	focus.y = w.ground_at(focus.x, focus.z)
	var when: int = DayNight.NIGHT_START + 1500 if night else 2000
	park.clock.tick += posmod(when - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
	rig.set_zoom(zoom)
	rig.focus_on(focus, true)
	for f: int in 40:
		park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = out_dir + "%s.png" % name
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("PAINT saved ", path)


## The panel preview: the three models in three color sets side by side.
func _previews(carousel: RideDef, burger: StallDef, fence: SceneryDef) -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	var screen: Vector2 = root.get_visible_rect().size
	grid.size = screen - Vector2(20, 20)
	grid.position = Vector2(10, 10)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.93, 0.9, 0.82)
	bg.size = screen
	root.add_child(bg)
	root.add_child(grid)
	var shown: Array[ModelPreview] = []
	for row: int in 3:
		for m: Array in [[carousel.model, carousel.model_params], [burger.model, burger.model_params], [fence.model, fence.model_params]]:
			var p: ModelPreview = ModelPreview.new()
			p.custom_minimum_size = Vector2((screen.x - 40.0) / 3.0, (screen.y - 40.0) / 3.0)
			grid.add_child(p)
			p.set_model(str(m[0]), m[1] as Dictionary, PackedInt32Array(SETS[row]))
			shown.append(p)
	for f: int in 4:
		await process_frame
	# A swatch tapped: the middle row changes at once.
	for i: int in range(3, 6):
		shown[i].set_paint(PackedInt32Array(SETS[3]))
	for f: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = out_dir + "paint_preview.png"
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("PAINT saved ", path)
