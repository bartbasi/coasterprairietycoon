# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Terrain, water, the owned land fence, ground cover (grass tufts, clover and
## flowers) and the wide land that runs on past the map. The map is meshed
## per render chunk and rebuilt only when the world marks a chunk dirty.
##
## Owned grass is a mown lawn with soft stripes. Land the park does not own is
## wild grass with no stripes and taller tufts, behind a white fence. Past the
## map edge the land keeps going as rolling meadow and tree clumps that fade
## into the sky haze.
##
## Slopes stay grass and turn a deeper green as they steepen. Walls of steep
## tiles turn to layered stone: each corner carries a rock amount in the
## ground's vertex alpha, and the ground material draws the stone bands, the
## grassy lip and the clean edge (shaders/solid.gdshader). The stone's colors
## follow the map: see rock_set(). The ground, cover and meadow trees follow
## the climate (ground_set()), and temperate land drifts through the seasons
## on the GPU (season_grade()), so a new month never rebuilds a mesh.
##
## Loading is quick: each chunk reads its corner heights into one packed
## array, works out each corner once, and writes packed vertex arrays. Ground,
## water, fence and meadow land are built at once, so the land never shows a
## hole. Ground cover and the meadow trees are built over the first frames,
## nearest the camera first; finish_pending() builds what is left at once.

const ModelCache = preload("res://src/render/model_cache.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
## Tiles per side of a render chunk: two by two world chunks, to keep draw
## calls low at far zoom.
const RENDER_CHUNK: int = 32
## A tile this steep (meters between its highest and lowest corner) starts to
## turn to rock, and is all rock from ROCK_FULL. The terrain rule caps a tile
## at 4 m.
const ROCK_FROM: float = 2.5
const ROCK_FULL: float = 3.75
## Rock kept at the top corner of a drop, so grass hangs over every cliff.
## Low enough that the lip never flickers to stone.
const LIP_KEEP: float = 0.35
## Kept for older callers: the steepest a tile can be.
const STEEP: int = 4
## How far the meadow runs past the map edge, in meters.
const MEADOW: float = 1300.0
## Tree clumps grow out to this far past the map edge.
const TREES_REACH: float = 300.0
## Meadow trees closer than this to the map cast shadows and use the full
## mesh. Farther ones sit in the haze, so they use a light mesh and no shadow.
const TREES_NEAR: float = 56.0
## Haze over the meadow: starts and is full this far past the map edge.
const HAZE_START: float = 24.0
const HAZE_END: float = 330.0
## Ground cover shows when one meter is at least this many pixels on screen.
const COVER_MIN_PX_PER_M: float = 12.0
## Milliseconds per frame spent building ground cover and meadow trees after
## loading.
const PENDING_BUDGET_MS: float = 4.0
## The budget in use: PENDING_BUDGET_MS, smaller in a bench hunting for work
## that never ends.
var pending_budget_ms: float = PENDING_BUDGET_MS
## Snow on mountain land (snow_line()): none below this rise in meters, and
## the shader's "no snow" height.
const SNOW_RELIEF: float = 24.0
const SNOW_NONE: float = 100000.0
## Kept for older callers; the map edge is no longer a cut slab.
const BASE_DEPTH: float = 4.0
const INK_BAND: float = 0.25
## Cliff stone per kind of land, sRGB: warm band, light band, crack. The
## sandstone set comes from the palette.
const ROCK_SETS: Dictionary[String, Array] = {
	"redrock": ["#D27A4C", "#EDBB8E", "#97472C"],
	"granite": ["#A9A59F", "#D9D5CE", "#6C6A69"],
	"basalt": ["#5E5562", "#8A8290", "#332F39"],
	"coast": ["#DDB27C", "#F3E4C2", "#B48A5A"],
}

## Ground looks per kind of land. Colors (sRGB) replace palette keys; the
## numbers shape the land: soil_amt (soil showing through grass in patches,
## colored soil), shore (sand where grass meets water), tufts (per tile),
## bloom (flowers and clover), trees (meadow tree density) and pines (share
## of pines). "meadow" is the palette as it is.
const GROUND_SETS: Dictionary[String, Dictionary] = {
	"meadow": {},
	"dry": {
		"grass_a": "#C99A55", "grass_b": "#BE8F4E", "grass_wild": "#B88B4C", "short_grass": "#CFA462",
		"leaf_a": "#7A8743", "leaf_b": "#99A157", "leaf_c": "#617039", "leaf_d": "#C7AE66",
		"sand": "#E8C98E", "dirt": "#B0703F", "soil": "#DDB675", "soil_amt": 0.5,
		"tufts": 1.0, "bloom": 0.2, "trees": 0.4, "pines": 0.08, "shore": 0.6,
	},
	"alpine": {
		"grass_a": "#6CBA66", "grass_b": "#5EAC5E", "grass_wild": "#4F9B5B", "short_grass": "#7DC774",
		"leaf_a": "#2F8C55", "leaf_b": "#4FA862", "leaf_c": "#226F4C", "leaf_d": "#8CC97A",
		"tufts": 3.0, "bloom": 0.8, "trees": 1.15, "pines": 0.75, "shore": 0.35,
	},
	"coast": {
		"grass_a": "#86CE58", "grass_b": "#6FBB4E", "grass_wild": "#74BC57", "short_grass": "#8CCC60",
		"leaf_d": "#C2E27A", "sand": "#FBE7B5",
		"soil": "#EAD49A", "soil_amt": 0.32, "beach": 1.0,
		"tufts": 3.5, "bloom": 1.4, "trees": 0.8, "pines": 0.15, "shore": 1.0,
	},
	"volcanic": {
		"grass_a": "#67A946", "grass_b": "#5A9B40", "grass_wild": "#4D8B3F", "short_grass": "#74B451",
		"dirt": "#6E4D41", "sand": "#6B5B4E", "soil": "#4E3A33", "soil_amt": 0.4,
		"tufts": 3.0, "bloom": 0.7, "trees": 0.9, "pines": 0.3, "shore": 0.7,
	},
}
const GROUND_DEFAULTS: Dictionary[String, float] = {
	"soil_amt": 0.0, "shore": 0.5, "beach": 0.0, "tufts": 3.0, "bloom": 1.0, "trees": 1.0, "pines": 0.35,
}
## Temperate seasons, keyed at points in the year (months from the start of
## January, SEASON_AT): grass color and how far grass leans to it, leaf color
## and how far leaves lean to it, and how much leaf colors spread from tree
## to tree. Leaves stay green from spring to late summer; autumn is short and
## warm (orange, red and gold, spread from tree to tree, never beige) and
## winter keeps a deep, quiet green.
const SEASONS: Array[Array] = [
	["#B5BE8E", 0.45, "#3F7F4C", 0.3, 0.0],
	["#A3DC5C", 0.3, "#9BDB62", 0.35, 0.0],
	["#5DAE3E", 0.22, "#3FA34D", 0.15, 0.0],
	["#5DAE3E", 0.22, "#3FA34D", 0.15, 0.0],
	["#A9B44E", 0.35, "#F07A22", 0.8, 1.0],
	["#B5BE8E", 0.4, "#3F7F4C", 0.3, 0.0],
]
const SEASON_AT: Array[float] = [0.5, 3.5, 6.5, 8.3, 9.6, 11.0]

var world: World
var style: ModelStyle
var _ground_set: String = "meadow"
var _gnum: Dictionary[String, float] = {}
var _climate: String = ""
## The last game day the season was worked out for.
var _season_day: int = -1
## True while blossom trees are in flower (spring, or land without seasons).
var in_bloom: bool = true
## True while bushes are in flower and gold maples lime gold (March 1 to
## mid September).
var in_flower: bool = true
var _chunks: Dictionary[Vector2i, Node3D] = {}
## Ground cover is worked out per world chunk (16 tiles) and drawn per block
## of COVER_BLOCK by COVER_BLOCK world chunks: fewer draw calls, and the
## camera still skips blocks off screen.
const COVER_BLOCK: int = 1
## Floats per cover instance in a MultiMesh buffer: a 3x4 transform and a
## color.
const COVER_STRIDE: int = 16
## Block -> its node of MultiMeshes, one per cover kind.
var _cover: Dictionary[Vector2i, Node3D] = {}
## World chunk -> one PackedFloat32Array per cover kind.
var _cover_data: Dictionary[Vector2i, Array] = {}
## Low graphics: every other tuft is left out.
var _cover_low: bool = false
## Far out (set_level()).
var _far: bool = false
var _bulk: bool = DisplayServer.get_name() != "headless"
var _cover_root: Node3D
var _meadow: Node3D
var _cover_meshes: Array[ArrayMesh] = []
var _edge_avg: float = 0.0
# The map edges as running sums per side (north, east, south, west): water
# tiles, their water levels and heights. See _edge_prep().
var _side_wet: Array[PackedFloat32Array] = []
var _side_lvl: Array[PackedFloat32Array] = []
var _side_h: Array[PackedFloat32Array] = []
var _side_sand: Array[PackedFloat32Array] = []
var _side_dirt: Array[PackedFloat32Array] = []
## Per edge, running sums of rock painted tiles (grey stone outside, not dirt).
var _side_rock: Array[PackedFloat32Array] = []
# Per side, running sums of "the water here goes on at least k tiles out
# past the edge", for k 1 to DEEP_CAP, one after another: k * (n + 1) + i.
# See _edge_prep().
var _side_deep: Array[PackedFloat32Array] = []
## How far in (tiles) an edge's water is followed. Water running this far
## in is a sea or a river that crosses the edge.
const DEEP_CAP: int = 16
## How far over its level (m) the water's surface climbs a bank to follow the
## water mask's outline (_water()).
const BANK_RISE: int = 6
var _sea_level: float = 0.0
var _has_sea: bool = false
var _sea_far: bool = false
## Palette, linear, read once.
var _c: Dictionary[String, Color] = {}
var _rock_set: String = "sandstone"

## Work left after loading: world chunks still waiting for cover, and the
## meadow trees, built a row at a time.
var _cover_queue: Array[Vector2i] = []
## The chunk whose cover is being built over frames (NO_CHUNK: none) and the
## next row of it.
const NO_CHUNK: Vector2i = Vector2i(-9999, -9999)
const COVER_SLICE_ROWS: int = 2
var _cover_wc: Vector2i = NO_CHUNK
var _cover_row: int = 0
var _trees_rng: RandomNumberGenerator
var _trees_z: float = 0.0
var _trees_lists: Array[Array] = []
var _trees_cols: Array[PackedColorArray] = []

## Corner heights around the chunk being built, with a margin of two corners,
## so every rule that looks at neighbors reads one packed array.
var _h: PackedInt32Array = PackedInt32Array()
var _hx0: int = 0
var _hy0: int = 0
var _hw: int = 0
## Per corner of the chunk being built, row major, _cw per row: position,
## normal, rock amount, value noise, and whether it touches a lake bed.
var _cw: int = 0
var _cp: PackedVector3Array = PackedVector3Array()
var _cn: PackedVector3Array = PackedVector3Array()
var _cr: PackedFloat32Array = PackedFloat32Array()
## 1 where a corner stands at the top of a drop of 2 m or more.
var _cdrop: PackedByteArray = PackedByteArray()
var _cnz: PackedFloat32Array = PackedFloat32Array()
var _cwet: PackedByteArray = PackedByteArray()
## Corner colors per corner and per (ground kind, owned), filled on first use.
## Alpha below 0 means not yet worked out.
var _ccache: PackedColorArray = PackedColorArray()
## Vertex arrays being written.
var _gv: PackedVector3Array = PackedVector3Array()
var _gn: PackedVector3Array = PackedVector3Array()
var _gc: PackedColorArray = PackedColorArray()
## One fence post and one rail of unit half length, built once.
var _post_v: PackedVector3Array = PackedVector3Array()
var _post_n: PackedVector3Array = PackedVector3Array()
var _post_c: PackedColorArray = PackedColorArray()
var _rail_v: PackedVector3Array = PackedVector3Array()
var _rail_n: PackedVector3Array = PackedVector3Array()
var _rail_c: PackedColorArray = PackedColorArray()
## Ground cover of the chunk being built: COVER_STRIDE floats per tuft, as
## MultiMesh.buffer wants them, and the kind of each (_build_cover()).
var _cover_buf: PackedFloat32Array = PackedFloat32Array()
var _cover_kind: PackedByteArray = PackedByteArray()
## The tile (its index in the chunk, row by row) of each placed tuft, the
## tile being placed now, and each tile's key: -1 where nothing grows, else
## its kind of ground (_cover_key()).
var _cover_tidx: PackedInt32Array = PackedInt32Array()
var _cover_at: int = 0
var _cover_keyrow: PackedInt32Array = PackedInt32Array()
## Kept per world chunk, so a path or a tree regrows only the tiles it
## changed (refresh_cover()): each tile's key, and per kind of cover where
## each tile's tufts start in that kind's buffer (CHUNK * CHUNK + 1 entries,
## the last the end).
var _cover_keys: Dictionary[Vector2i, PackedInt32Array] = {}
var _cover_ends: Dictionary[Vector2i, Array] = {}
## One generator for every tile, seeded per tile, and the corner heights of
## the tile being placed (north west, north east, south west, south east).
var _cover_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _cover_h: Vector4 = Vector4.ZERO
## Ground chunks being built on worker threads while the other views set up:
## render chunk -> [builder, task id]. See _start_chunk() and finish_chunks().
var _chunk_jobs: Dictionary[Vector2i, Array] = {}
## The ground paint last drawn, to find what a paint command changed
## (repaint_changed()).
var _paint_seen: PackedByteArray = PackedByteArray()
## The heights, water and owned land last drawn: when the world marks ground
## chunks dirty and only the paint changed, the chunks are rebuilt on worker
## threads like any repaint, not all at once in the frame.
var _shape_seen: Array = []
## The land masks the shaders read (shaders/land_mask.gdshaderinc), one
## texel per tile: paint (short grass, sand, dirt, rock) and water.
var _paint_tex: ImageTexture
var _water_tex: ImageTexture
var _paint_img: Image
var _water_img: Image
## Stone per tile as the ground mesh draws it (255 where most of the tile is
## cliff stone), filled in by each chunk as it is built (_ground_tile()). The
## ground shader draws stone from it (alpha of water_map) with a rounded,
## slightly ragged edge, not along the mesh's triangles.
var _stone_raw: PackedByteArray = PackedByteArray()
## The water map's bytes (RGBA per tile), kept so the stone alone can change.
var _wb: PackedByteArray = PackedByteArray()
## On a builder: the stone of the chunk being built, row major, _stone_w a row.
var _stone_out: PackedByteArray = PackedByteArray()
var _stone_w: int = 0
## The meadow outside the map being built on a worker thread: [builder, task
## id], or empty. It is put up on the first frame it is ready.
var _meadow_job: Array = []
## What a builder made on its worker thread.
var _job_out: Array = []


func setup(shown: World, used_style: ModelStyle) -> void:
	var t0: int = Time.get_ticks_usec()
	_drop_jobs()
	world = shown
	style = used_style
	_paint_seen = world.paint.duplicate()
	_shape_seen = _shape_now()
	for child: Node in get_children():
		child.queue_free()
	_chunks.clear()
	_cover.clear()
	_cover_data.clear()
	_cover_keys.clear()
	_cover_ends.clear()
	_cover_queue.clear()
	_cover_wc = NO_CHUNK
	_trees_rng = null
	_read_palette()
	_set_strata()
	# A new park's stone comes with its own chunks.
	_stone_raw = PackedByteArray()
	_update_masks()
	_season_day = -1
	apply_season(season_grade("none", 0.0))
	_fence_parts()
	_cover_root = Node3D.new()
	_cover_root.name = "Cover"
	add_child(_cover_root)
	_edge_avg = _border_average()
	_cover_meshes = [_tuft_mesh(false), _tuft_mesh(true), _clover_mesh(), _flower_mesh(_c["blossom_a"]), _flower_mesh(_c["sun"]), _flower_mesh(_c["white"]), _flower_mesh(_c["violet"])]
	var size: Vector2 = Vector2(world.width, world.height) * World.TILE
	ModelStyle.set_haze(Rect2(Vector2.ZERO, size), HAZE_START, HAZE_END)
	var t: int = OpenProfile.lap("terrain colors and cover meshes", t0)
	# The ground chunks build on worker threads while the other views set up;
	# ParkView puts them up with finish_chunks() before the first frame. The
	# meadow outside builds after them and shows on the first frame it is
	# ready. Each builder reads its own snapshot of the world.
	var snap: World = _snapshot()
	var chunks: Array[Vector2i] = []
	for cy: int in ceili(float(world.height) / RENDER_CHUNK):
		for cx: int in ceili(float(world.width) / RENDER_CHUNK):
			chunks.append(Vector2i(cx, cy))
	for rc: Vector2i in chunks:
		_start_chunk(rc, snap)
	_edge_avg = _border_average()
	_edge_prep()
	var mb: Object = _builder(snap)
	# High priority, like the chunks: not behind the ride models.
	_meadow_job = [mb, WorkerThreadPool.add_task(Callable(mb, "_meadow_job_run"), true, "Terrain meadow"), false]
	OpenProfile.lap("terrain chunks and meadow started", t)


## A copy of what the ground builders read from the world, so a change the
## game makes later never reaches a builder at work. The arrays are real
## copies: a packed array assigned in GDScript is the same array, and a
## worker reading it while the game writes a corner read past its end now
## and then (a fraction of a millisecond even on the largest map).
func _snapshot() -> World:
	var s: World = World.new()
	s.width = world.width
	s.height = world.height
	s.corners = world.corners.duplicate()
	s.paint = world.paint.duplicate()
	s.water = world.water.duplicate()
	s.owned = world.owned.duplicate()
	s.gate_tile = world.gate_tile
	s.gate_dir = world.gate_dir
	return s


## A view of this script, outside the tree, set up to build ground on a
## worker thread from a world snapshot: the palette, the ground numbers, the
## fence parts and the edge state are copied, nothing is shared that either
## side writes.
func _builder(snap: World) -> Object:
	var b: Object = (get_script() as GDScript).new()
	b.set("world", snap)
	b.set("style", style)
	b.set("_c", _c.duplicate())
	b.set("_gnum", _gnum.duplicate())
	b.set("_ground_set", _ground_set)
	b.set("_climate", _climate)
	b.set("_rock_set", _rock_set)
	b.set("_edge_avg", _edge_avg)
	b.set("_post_v", _post_v)
	b.set("_post_n", _post_n)
	b.set("_post_c", _post_c)
	b.set("_rail_v", _rail_v)
	b.set("_rail_n", _rail_n)
	b.set("_rail_c", _rail_c)
	b.set("_side_wet", _side_wet.duplicate())
	b.set("_side_lvl", _side_lvl.duplicate())
	b.set("_side_h", _side_h.duplicate())
	b.set("_side_sand", _side_sand.duplicate())
	b.set("_side_dirt", _side_dirt.duplicate())
	b.set("_side_rock", _side_rock.duplicate())
	b.set("_side_deep", _side_deep.duplicate())
	b.set("_sea_level", _sea_level)
	b.set("_has_sea", _has_sea)
	b.set("_sea_far", _sea_far)
	return b


## Finds the render chunks whose ground paint changed since it was last
## drawn, with the chunks next to a changed tile on a chunk edge (paint
## blends across tiles), and rebuilds them on worker threads; each goes up
## when done, the old one standing meanwhile. Returns them, sorted.
func repaint_changed() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if world == null or world.paint == _paint_seen:
		return out
	var w: int = world.width
	var found: Dictionary[Vector2i, bool] = {}
	var same_size: bool = _paint_seen.size() == world.paint.size()
	for y: int in world.height:
		var row: PackedByteArray = world.paint.slice(y * w, y * w + w)
		var was: PackedByteArray = _paint_seen.slice(y * w, y * w + w) if same_size else PackedByteArray()
		if row == was:
			continue
		for x: int in w:
			if was.size() == w and row[x] == was[x]:
				continue
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var t: Vector2i = Vector2i(x + dx, y + dy)
					if world.in_map(t):
						@warning_ignore("integer_division")
						found[Vector2i(t.x / RENDER_CHUNK, t.y / RENDER_CHUNK)] = true
	_paint_seen = world.paint.duplicate()
	_update_masks()
	out = found.keys()
	out.sort()
	var snap: World = _snapshot()
	for rc: Vector2i in out:
		if _chunk_jobs.has(rc):
			var old: Array = _chunk_jobs[rc]
			_chunk_jobs.erase(rc)
			_wait_job(old)
			(old[0] as Object).free()
		_start_chunk(rc, snap)
	return out


## Puts up the ground chunks whose builders are done; the rest wait.
func _take_done_chunks() -> void:
	for rc: Vector2i in _chunk_jobs.keys():
		var job: Array = _chunk_jobs[rc]
		if not WorkerThreadPool.is_task_completed(int(job[1])):
			continue
		_chunk_jobs.erase(rc)
		_wait_job(job)
		var b: Object = job[0]
		_chunk_nodes(rc, b.get("_job_out"), true)
		b.free()


func _start_chunk(rc: Vector2i, snap: World) -> void:
	var b: Object = _builder(snap)
	_chunk_jobs[rc] = [b, WorkerThreadPool.add_task(Callable(b, "_chunk_job").bind(rc), true, "Terrain chunk"), false]


## On a builder, on a worker thread.
func _chunk_job(rc: Vector2i) -> void:
	_job_out = _chunk_arrays(rc)


## On a builder, on a worker thread.
func _meadow_job_run() -> void:
	_job_out = _meadow_arrays()


## Waits for the ground chunks still building and puts them up. ParkView
## calls it at the end of show_park(), so the first frame has all the land.
func finish_chunks() -> void:
	var t: int = Time.get_ticks_usec()
	for rc: Vector2i in _chunk_jobs.keys():
		var job: Array = _chunk_jobs[rc]
		_chunk_jobs.erase(rc)
		_wait_job(job)
		var b: Object = job[0]
		_chunk_nodes(rc, b.get("_job_out"), true)
		b.free()
	OpenProfile.lap("terrain ground chunks, waited for and put up", t)


## Puts up the meadow when its builder is done; with wait, waits for it.
func _take_meadow(wait: bool) -> void:
	if _meadow_job.is_empty():
		return
	if not wait and not bool(_meadow_job[2]) and not WorkerThreadPool.is_task_completed(int(_meadow_job[1])):
		return
	var t: int = Time.get_ticks_usec()
	_wait_job(_meadow_job)
	var b: Object = _meadow_job[0]
	_meadow_job = []
	_meadow_nodes(b.get("_job_out"), true)
	b.free()
	OpenProfile.lap("terrain meadow, put up", t)


func _drop_meadow_job() -> void:
	if _meadow_job.is_empty():
		return
	_wait_job(_meadow_job)
	(_meadow_job[0] as Object).free()
	_meadow_job = []


## Waits for every builder still at work and throws its work away. Every
## task is waited for, so none outlives the view.
func _drop_jobs() -> void:
	for rc: Vector2i in _chunk_jobs.keys():
		var job: Array = _chunk_jobs[rc]
		_wait_job(job)
		(job[0] as Object).free()
	_chunk_jobs.clear()
	_drop_meadow_job()


## Waits for a job's task once (a task id may be waited for only once).
func _wait_job(job: Array) -> void:
	if not bool(job[2]):
		# Keeps the rendering server running while it waits: another view's
		# task ahead in the queue may be waiting on it (ModelCache.wait_task()).
		ModelCache.wait_task(int(job[1]))
		job[2] = true


## Out of the tree no thread is left at work, but the work is kept: a view
## taken out and put back (the editor during a test play) still gets its
## land. Freeing the view throws the work away (_notification()).
func _exit_tree() -> void:
	for rc: Vector2i in _chunk_jobs.keys():
		_wait_job(_chunk_jobs[rc])
	if not _meadow_job.is_empty():
		_wait_job(_meadow_job)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_jobs()


## World chunk (16 tiles) to render chunk.
static func render_chunk_of(world_chunk: Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(world_chunk.x * World.CHUNK / RENDER_CHUNK, world_chunk.y * World.CHUNK / RENDER_CHUNK)


## Rebuilds the render chunks holding these world chunks.
func rebuild_world_chunks(list: Array[Vector2i]) -> void:
	if world != null and world.paint != _paint_seen and _shape_seen == _shape_now():
		repaint_changed()
		return
	_shape_seen = _shape_now()
	_update_masks()
	var done: Dictionary[Vector2i, bool] = {}
	var edge: bool = false
	for c: Vector2i in list:
		var rc: Vector2i = render_chunk_of(c)
		if done.has(rc):
			continue
		done[rc] = true
		rebuild(rc)
		edge = edge or _touches_edge(rc)
	if edge:
		_build_meadow()


## Fills the land masks from the world and hands them to the ground and water
## materials: painted ground and the shore are drawn from them with crisp,
## rounded edges, not from the vertex colors.
func _update_masks() -> void:
	if world == null or world.width <= 0 or world.height <= 0:
		return
	var w: int = world.width
	var n: int = w * world.height
	var pb: PackedByteArray = PackedByteArray()
	pb.resize(n * 4)
	# Water in red, mown lawn in green: owned, flat, unpainted land, where
	# the shader draws its mowing stripes. Blue: old lava (_is_lava()).
	# Alpha: cliff stone (_fill_stone()).
	var wb: PackedByteArray = PackedByteArray()
	wb.resize(n * 4)
	if _stone_raw.size() != n:
		_stone_raw = PackedByteArray()
		_stone_raw.resize(n)
	var volcanic: bool = _rock_set == "basalt"
	for i: int in n:
		var t: Vector2i = Vector2i(i % w, i / w)
		var bed: bool = _is_bed(t)
		var paint: int = world.paint[i] if i < world.paint.size() else 0
		if bed:
			wb[i * 4] = 255
			# Sand, dirt or stone under water goes on under the shallow edge,
			# so a stone ring round a pool reads as one ring and not as stubs
			# at the corners that stand dry.
			if paint >= 2 and paint <= 4:
				pb[i * 4 + paint - 1] = 255
			continue
		if paint == 0 and world.owned[i] == 1:
			var h: int = world.corner(t.x, t.y)
			if world.corner(t.x + 1, t.y) == h and world.corner(t.x, t.y + 1) == h and world.corner(t.x + 1, t.y + 1) == h:
				wb[i * 4 + 1] = 255
		if volcanic and paint == 4 and _is_lava(t):
			wb[i * 4 + 2] = 255
		if paint == 1 and world.owned[i] != 1:
			continue
		if paint >= 1 and paint <= 4:
			pb[i * 4 + paint - 1] = 255
	_wb = wb
	_fill_stone(Rect2i(0, 0, w, world.height))
	var pimg: Image = Image.create_from_data(w, world.height, false, Image.FORMAT_RGBA8, pb)
	var wimg: Image = Image.create_from_data(w, world.height, false, Image.FORMAT_RGBA8, _wb)
	_paint_img = pimg
	_water_img = wimg
	if _paint_tex != null and _paint_tex.get_size() == Vector2(w, world.height):
		_paint_tex.update(pimg)
		_water_tex.update(wimg)
	else:
		_paint_tex = ImageTexture.create_from_image(pimg)
		_water_tex = ImageTexture.create_from_image(wimg)
	var g: ShaderMaterial = ModelStyle.shared("ground")
	g.set_shader_parameter("paint_map", _paint_tex)
	g.set_shader_parameter("water_map", _water_tex)
	g.set_shader_parameter("mask_on", 1.0)
	# Near the lawn's own green, a little fresher: other grass, not a stain.
	g.set_shader_parameter("paint_short", _v3(_c["short_grass"].lerp(_c["grass_a"], 0.45)))
	g.set_shader_parameter("paint_sand", _v3(_c["sand"]))
	g.set_shader_parameter("paint_dirt", _v3(_c["dirt"]))
	g.set_shader_parameter("paint_rock", _v3(_c["rock"].lerp(_c["rock_dark"], 0.35)))
	g.set_shader_parameter("shore_sand", _v3(_c["sand"]))
	g.set_shader_parameter("shore_amt", _gn_of("shore"))
	g.set_shader_parameter("snow_line", snow_line(world) if _ground_set == "alpine" else SNOW_NONE)
	var wat: ShaderMaterial = ModelStyle.shared("water")
	wat.set_shader_parameter("water_map", _water_tex)
	wat.set_shader_parameter("mask_on", 1.0)


## Where snow starts on mountain land, in meters: three quarters of the way
## from the land's average height to its highest corner. SNOW_NONE when the
## land rises less than SNOW_RELIEF above its average. Pure.
static func snow_line(w: World) -> float:
	if w == null or w.corners.is_empty():
		return SNOW_NONE
	var top: int = -1000000
	var sum: float = 0.0
	for h: int in w.corners:
		top = maxi(top, h)
		sum += float(h)
	var mean: float = sum / float(w.corners.size())
	if float(top) - mean < SNOW_RELIEF:
		return SNOW_NONE
	return mean + 0.75 * (float(top) - mean)


## Old lava, on volcanic land: rock paint on flat ground (1 m or less across
## the tile) with no water within two tiles, so a stone rim round a pool or
## the crater lake stays plain stone. The map data has no lava kind of its
## own (yet), so this reads it from the volcano's rock paint.
func _is_lava(t: Vector2i) -> bool:
	if world.tile_top(t) - world.tile_low(t) > 1:
		return false
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var q: Vector2i = t + Vector2i(dx, dy)
			if world.in_map(q) and world.water[q.y * world.width + q.x] > 0:
				return false
	return true


## Writes the stone (alpha) of the water map's bytes for the tiles in rect,
## from _stone_raw. A lone patch (one or two stone tiles touching no other)
## is left out: it would be a stray spot of stone on the grass.
func _fill_stone(rect: Rect2i) -> void:
	var w: int = world.width
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var i: int = y * w + x
			_wb[i * 4 + 3] = 255 if _stone_raw[i] != 0 and not _lone_stone(x, y) else 0


## Stone tiles touching this one (all eight around), and the last one found.
func _stone_near(x: int, y: int) -> Vector3i:
	var count: int = 0
	var last: Vector2i = Vector2i(-1, -1)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var qx: int = x + dx
			var qy: int = y + dy
			if (dx != 0 or dy != 0) and qx >= 0 and qy >= 0 and qx < world.width and qy < world.height and _stone_raw[qy * world.width + qx] != 0:
				count += 1
				last = Vector2i(qx, qy)
	return Vector3i(count, last.x, last.y)


## True for a stone tile in a patch of fewer than three.
func _lone_stone(x: int, y: int) -> bool:
	var near: Vector3i = _stone_near(x, y)
	if near.x == 0:
		return true
	return near.x == 1 and _stone_near(near.y, near.z).x == 1


## A built chunk's stone goes into the water map, with the tiles two around
## it (a lone patch may have grown or gone), and the map is sent again.
func _take_stone(rc: Vector2i, stone: PackedByteArray) -> void:
	if world == null or _wb.size() != world.width * world.height * 4 or _stone_raw.size() != world.width * world.height:
		return
	var w: int = world.width
	var x0: int = rc.x * RENDER_CHUNK
	var y0: int = rc.y * RENDER_CHUNK
	var x1: int = mini(x0 + RENDER_CHUNK, w)
	var y1: int = mini(y0 + RENDER_CHUNK, world.height)
	var cw: int = x1 - x0
	if cw <= 0 or y1 <= y0 or stone.size() != cw * (y1 - y0):
		return
	var changed: bool = false
	for y: int in range(y0, y1):
		for x: int in range(x0, x1):
			var v: int = stone[(y - y0) * cw + (x - x0)]
			if _stone_raw[y * w + x] != v:
				_stone_raw[y * w + x] = v
				changed = true
	if not changed:
		return
	_fill_stone(Rect2i(x0 - 2, y0 - 2, cw + 4, y1 - y0 + 4).intersection(Rect2i(0, 0, w, world.height)))
	_water_img = Image.create_from_data(w, world.height, false, Image.FORMAT_RGBA8, _wb)
	if _water_tex != null and _water_tex.get_size() == Vector2(w, world.height):
		_water_tex.update(_water_img)


func _shape_now() -> Array:
	return [world.corners.duplicate(), world.water.duplicate(), world.owned.duplicate()]


## Regrows the ground cover over these world chunks, after paths, rides or
## scenery changed what stands on the ground: only the tiles whose cover
## changed are placed again, the rest is kept (the land itself did not
## change, or the chunk would have been rebuilt whole).
func refresh_cover(list: Array[Vector2i]) -> void:
	if world == null:
		return
	var done: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in list:
		if done.has(c):
			continue
		done[c] = true
		_regrow_cover(c)


## 0 near, 1 middle zoom, 2 far out (ViewQuality). Far out the ground casts
## no shadow: a hill's shadow is a few pixels there, and on a flat park it
## is all cost.
func set_level(level: int) -> void:
	var far: bool = level >= 2
	if far == _far:
		return
	_far = far
	for rc: Vector2i in _chunks:
		var ground: MeshInstance3D = _chunks[rc].get_node_or_null("Ground") as MeshInstance3D
		if ground != null:
			ground.cast_shadow = _ground_cast()


func _ground_cast() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Low graphics on or off: half the grass tufts.
func set_low(low: bool) -> void:
	if low == _cover_low:
		return
	_cover_low = low
	for block: Vector2i in _cover.keys():
		_assemble_block(block)


## The node holding the ground cover, hidden at far zoom. Other small ground
## detail (the garden view's tall grass) goes under it too.
func cover_root() -> Node3D:
	return _cover_root


## True while ground cover or meadow trees are still being built after
## loading.
func has_pending() -> bool:
	return not _cover_queue.is_empty() or _cover_wc != NO_CHUNK or _trees_rng != null or not _chunk_jobs.is_empty() or not _meadow_job.is_empty()


## Builds all ground cover and meadow trees still waiting, at once.
func finish_pending() -> void:
	finish_chunks()
	_take_meadow(true)
	if _cover_wc != NO_CHUNK:
		_build_cover(_cover_wc)
	while not _cover_queue.is_empty():
		_build_cover(_cover_queue[0])
	while _trees_rng != null:
		_trees_step(1.0e9)


func _process(_delta: float) -> void:
	if _cover_root == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not _chunk_jobs.is_empty():
		_take_done_chunks()
	_take_meadow(false)
	if has_pending():
		var t: int = Time.get_ticks_usec()
		_work_pending(cam)
		OpenProfile.lap("terrain cover and meadow trees, over frames", t)
	if cam == null:
		return
	var want: bool = true
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		var px_per_m: float = get_viewport().get_visible_rect().size.y / maxf(cam.size, 0.001)
		want = px_per_m >= COVER_MIN_PX_PER_M
	if _cover_root.visible != want:
		_cover_root.visible = want


## A few milliseconds of the work left after loading: cover chunks nearest
## the camera's view first, then the meadow trees.
func _work_pending(cam: Camera3D) -> void:
	var start: int = Time.get_ticks_usec()
	var budget: int = int(pending_budget_ms * 1000.0)
	var look: Vector2 = Vector2(world.width, world.height) * World.TILE * 0.5
	if cam != null:
		var fwd: Vector3 = -cam.global_basis.z
		var pos: Vector3 = cam.global_position
		if fwd.y < -0.01:
			var hit: Vector3 = pos + fwd * ((pos.y - _edge_avg) / -fwd.y)
			look = Vector2(hit.x, hit.z)
	while (_cover_wc != NO_CHUNK or not _cover_queue.is_empty()) and Time.get_ticks_usec() - start < budget:
		_cover_slice(look)
	if _cover_wc == NO_CHUNK and _cover_queue.is_empty() and _trees_rng != null and _meadow_job.is_empty():
		var left: int = budget - (Time.get_ticks_usec() - start)
		if left > 0:
			_trees_step(float(left) / 1000.0)


func rebuild(rc: Vector2i, defer_cover: bool = false) -> void:
	if _chunk_jobs.has(rc):
		# Built here and now instead.
		var job: Array = _chunk_jobs[rc]
		_chunk_jobs.erase(rc)
		_wait_job(job)
		(job[0] as Object).free()
	_chunk_nodes(rc, _chunk_arrays(rc), defer_cover)


## The vertex arrays of one render chunk: [ground vertices, normals, colors,
## water vertices, normals, colors, fence vertices, normals, colors, stone
## per tile (_stone_raw)]. Reads
## only the world and this view's own working arrays, so a builder can run it
## on a worker thread (_start_chunk()).
func _chunk_arrays(rc: Vector2i) -> Array:
	var x0: int = rc.x * RENDER_CHUNK
	var y0: int = rc.y * RENDER_CHUNK
	var x1: int = mini(x0 + RENDER_CHUNK, world.width)
	var y1: int = mini(y0 + RENDER_CHUNK, world.height)
	_load_heights(x0, y0, x1, y1)
	_load_corners(x0, y0, x1, y1)
	var out: Array = []
	_gv = PackedVector3Array()
	_gn = PackedVector3Array()
	_gc = PackedColorArray()
	_stone_w = x1 - x0
	_stone_out = PackedByteArray()
	_stone_out.resize(_stone_w * (y1 - y0))
	for ty: int in range(y0, y1):
		for tx: int in range(x0, x1):
			_ground_tile(tx, ty, x0, y0)
	out.append_array([_gv, _gn, _gc])
	_gv = PackedVector3Array()
	_gn = PackedVector3Array()
	_gc = PackedColorArray()
	for ty: int in range(y0, y1):
		for tx: int in range(x0, x1):
			_water(tx, ty)
	out.append_array([_gv, _gn, _gc])
	_gv = PackedVector3Array()
	_gn = PackedVector3Array()
	_gc = PackedColorArray()
	for ty: int in range(y0, y1):
		for tx: int in range(x0, x1):
			_fence(tx, ty)
	out.append_array([_gv, _gn, _gc])
	out.append(_stone_out)
	_stone_out = PackedByteArray()
	_gv = PackedVector3Array()
	_gn = PackedVector3Array()
	_gc = PackedColorArray()
	return out


## Puts up one render chunk from _chunk_arrays(): ground, water and fence,
## and queues or builds its ground cover.
func _chunk_nodes(rc: Vector2i, a: Array, defer_cover: bool) -> void:
	if _chunks.has(rc):
		_chunks[rc].queue_free()
		_chunks.erase(rc)
	var node: Node3D = Node3D.new()
	node.name = "Chunk_%d_%d" % [rc.x, rc.y]
	add_child(node)
	_chunks[rc] = node
	var ground: MeshInstance3D = _add(node, _arrays_mesh(a[0], a[1], a[2]), ModelStyle.shared("ground"), "Ground")
	ground.cast_shadow = _ground_cast()
	if not (a[3] as PackedVector3Array).is_empty():
		var wm: MeshInstance3D = _add(node, _arrays_mesh(a[3], a[4], a[5]), ModelStyle.shared("water"), "Water")
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The water cuts its outline from the water mask: rounded shores.
		wm.set_instance_shader_parameter("shore_on", 1.0)
	if not (a[6] as PackedVector3Array).is_empty():
		_add(node, _arrays_mesh(a[6], a[7], a[8]), style.material(), "Fence")
	if a.size() > 9:
		_take_stone(rc, a[9])
	@warning_ignore("integer_division")
	var per: int = RENDER_CHUNK / World.CHUNK
	for dy: int in per:
		for dx: int in per:
			var wc: Vector2i = Vector2i(rc.x * per + dx, rc.y * per + dy)
			if wc.x * World.CHUNK >= world.width or wc.y * World.CHUNK >= world.height:
				continue
			if defer_cover:
				if not _cover_queue.has(wc):
					_cover_queue.append(wc)
			else:
				_build_cover(wc)


func _add(parent: Node3D, mesh: ArrayMesh, mat: Material, label: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _arrays_mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> ArrayMesh:
	if v.is_empty():
		return MeshKit.serial_mesh([])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	return MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])


static func _indexed_mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	if idx.is_empty():
		return MeshKit.serial_mesh([])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	return MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])


func _read_palette() -> void:
	_c.clear()
	for key: String in ["grass_a", "grass_b", "grass_wild", "short_grass", "leaf_a", "leaf_b", "leaf_c", "leaf_d", "sand", "dirt", "rock", "rock_dark", "earth", "earth_dark", "stone", "slate", "white", "fence", "blossom_a", "blossom_b", "sun", "violet", "trunk", "navy"]:
		_c[key] = style.color(key)
	_c["soil"] = _c["dirt"]
	var gs: Dictionary = GROUND_SETS[_ground_set]
	for key: String in gs:
		if gs[key] is String:
			_c[key] = Color(str(gs[key])).srgb_to_linear()
	_gnum.clear()
	for key: String in GROUND_DEFAULTS:
		_gnum[key] = float(gs[key]) if gs.has(key) else GROUND_DEFAULTS[key]


## A number from the ground set (see GROUND_SETS).
func _gn_of(key: String) -> float:
	return _gnum[key]


# Ground by climate and season -----------------------------------------------

## The kind of ground for a map, from its climate first and then its id.
## Pure. Dry maps get sandy golden ground, highlands a cooler green, warm
## coasts a lighter green with wide sandy shores, volcanic maps darker soil.
static func ground_set(climate: String, scenario_id: String) -> String:
	var id: String = scenario_id.to_lower()
	for word: String in ["caldera", "cinder", "volcan", "lava", "ember"]:
		if id.contains(word):
			return "volcanic"
	match climate:
		"dry_heat":
			return "dry"
		"highland":
			return "alpine"
		"warm_coast":
			return "coast"
		"temperate":
			return "meadow"
	if id.contains("canyon") or id.contains("mesa") or id.contains("desert"):
		return "dry"
	return "meadow"


## Sets the climate, the ground and the rock for the next setup().
func set_land(climate: String, scenario_id: String) -> void:
	_climate = climate
	_ground_set = ground_set(climate, scenario_id)
	_season_day = -1
	set_rock_set(rock_set(climate, scenario_id))


func ground_set_name() -> String:
	return _ground_set


## How grass and leaves lean for a climate at a point in the year (months
## from the start of January, 0 to 12). Pure. Only temperate land has
## seasons; elsewhere the amounts are 0. Returns {"grass": Color (linear),
## "grass_amt": float, "leaf": Color, "leaf_amt": float, "spread": float}.
static func season_grade(climate: String, year_pos: float) -> Dictionary:
	# bloom: how much blossom trees are in flower, 1 where there are no seasons.
	# flower: how much bushes are in flower (spring and summer).
	var out: Dictionary = {"grass": Color.BLACK, "grass_amt": 0.0, "leaf": Color.BLACK, "leaf_amt": 0.0, "spread": 0.0, "bloom": 1.0, "flower": 1.0}
	# Temperate land, and maps with no climate (the Clover Meadow slice),
	# drift through the seasons; the look only, the park is not changed.
	if climate != "temperate" and climate != "":
		return out
	var y: float = fposmod(year_pos, 12.0)
	var n: int = SEASON_AT.size()
	# The key at or before y, wrapping round the new year.
	var i: int = n - 1
	for k: int in n:
		if SEASON_AT[k] <= y:
			i = k
	var j: int = (i + 1) % n
	var from: float = SEASON_AT[i]
	var to: float = SEASON_AT[j]
	if to <= from:
		to += 12.0
	var at: float = y if y >= from else y + 12.0
	var t: float = smoothstep(0.0, 1.0, (at - from) / (to - from))
	var a: Array = SEASONS[i]
	var b: Array = SEASONS[j]
	out["grass"] = Color(str(a[0])).srgb_to_linear().lerp(Color(str(b[0])).srgb_to_linear(), t)
	out["grass_amt"] = lerpf(float(a[1]), float(b[1]), t)
	out["leaf"] = Color(str(a[2])).srgb_to_linear().lerp(Color(str(b[2])).srgb_to_linear(), t)
	out["leaf_amt"] = lerpf(float(a[3]), float(b[3]), t)
	out["spread"] = lerpf(float(a[4]), float(b[4]), t)
	# Blossom trees flower, and copper maples wear blossom, from March 1 (a
	# new park's first day) to the end of May; green or copper the rest of
	# the year.
	out["bloom"] = smoothstep(1.8, 2.0, y) * (1.0 - smoothstep(4.8, 5.0, y))
	# Bushes flower and gold maples are lime gold from March 1 (a new park's
	# first day) to mid September; amber and no flowers from then to the end
	# of February.
	out["flower"] = smoothstep(1.8, 2.0, y) * (1.0 - smoothstep(8.0, 9.0, y))
	return out


## Puts the season for the clock on the ground and foliage materials, once
## per game day.
func update_season(clock: SimClock) -> void:
	var day: int = clock.day_count()
	if day == _season_day:
		return
	_season_day = day
	var year_pos: float = float(clock.start_month) + float(clock.tick) / float(SimClock.TICKS_PER_MONTH)
	var g: Dictionary = season_grade(_climate, year_pos)
	apply_season(g)
	in_bloom = float(g["bloom"]) >= 0.5
	in_flower = float(g["flower"]) >= 0.5


## A green color as the season shader draws it (a copy of the grading in
## shaders/solid.gdshader), for checks. crown is true for tree tops.
static func graded(c: Color, g: Dictionary, crown: bool) -> Color:
	var green: float = smoothstep(0.02, 0.12, c.g - maxf(c.r, c.b))
	var amt: float = float(g["leaf_amt"] if crown else g["grass_amt"])
	if green <= 0.0 or amt <= 0.0:
		return c
	var tc: Color = g["leaf"] if crown else g["grass"]
	var lum: float = c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	var tl: float = maxf(tc.r * 0.2126 + tc.g * 0.7152 + tc.b * 0.0722, 0.002)
	var out: Color = tc.lerp(tc * (lum / tl), 0.25 if crown else 0.6)
	out = c.lerp(out, green * amt)
	out.a = c.a
	return out


## The lawn and wild grass colors of a ground set, linear, before seasons.
static func lawn_colors(set_name: String) -> Array[Color]:
	var gs: Dictionary = GROUND_SETS.get(set_name, {})
	var out: Array[Color] = []
	for key: String in ["grass_a", "grass_b", "grass_wild", "short_grass"]:
		out.append(Color(str(gs[key])).srgb_to_linear() if gs.has(key) else ModelStyle.lin(key))
	return out


static func apply_season(g: Dictionary) -> void:
	var grass: Color = g["grass"]
	var leaf: Color = g["leaf"]
	for kind: String in ["ground", "foliage", "evergreen"]:
		var m: ShaderMaterial = ModelStyle.shared(kind)
		m.set_shader_parameter("season_grass", Vector4(grass.r, grass.g, grass.b, float(g["grass_amt"])))
		m.set_shader_parameter("season_leaf", Vector4(leaf.r, leaf.g, leaf.b, float(g["leaf_amt"])))
		m.set_shader_parameter("season_spread", float(g["spread"]))


# Rock colors ----------------------------------------------------------------

## The kind of cliff stone for a map, from its climate and its id. Pure.
## Volcanic maps get dark basalt, quarries and highlands grey granite, dry
## maps red rock, warm coasts pale sandy stone, and the rest warm sandstone.
static func rock_set(climate: String, scenario_id: String) -> String:
	var id: String = scenario_id.to_lower()
	for word: String in ["caldera", "cinder", "volcan", "lava", "ember"]:
		if id.contains(word):
			return "basalt"
	if id.contains("quarry") or climate == "highland":
		return "granite"
	if id.contains("canyon") or id.contains("mesa") or climate == "dry_heat":
		return "redrock"
	if climate == "warm_coast":
		return "coast"
	return "sandstone"


## Picks the cliff stone colors (see rock_set()).
func set_rock_set(set_name: String) -> void:
	_rock_set = set_name if ROCK_SETS.has(set_name) else "sandstone"
	if not _c.is_empty():
		_set_strata()


func rock_set_name() -> String:
	return _rock_set


## Stone colors for cliffs: warm band, light band and the crack between
## layers.
func _set_strata() -> void:
	var warm: Color = _c["earth"]
	var light: Color = _c["stone"].lerp(_c["sand"], 0.35)
	var dark: Color = _c["earth_dark"]
	if ROCK_SETS.has(_rock_set):
		var hexes: Array = ROCK_SETS[_rock_set]
		warm = Color(str(hexes[0])).srgb_to_linear()
		light = Color(str(hexes[1])).srgb_to_linear()
		dark = Color(str(hexes[2])).srgb_to_linear()
	# Ground painted rock (scenario data) is the same stone as the cliffs.
	_c["rock"] = warm.lerp(light, 0.3)
	_c["rock_dark"] = warm.lerp(dark, 0.45)
	var m: ShaderMaterial = ModelStyle.shared("ground")
	m.set_shader_parameter("strata_warm", _v3(warm))
	m.set_shader_parameter("strata_light", _v3(light))
	m.set_shader_parameter("strata_dark", _v3(dark))


static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _p(cx: int, cy: int) -> Vector3:
	return Vector3(cx * World.TILE, float(world.corner(cx, cy)), cy * World.TILE)


# Ground ---------------------------------------------------------------------

enum Ground { LAWN, SHORT, WILD, SAND, DIRT, ROCK, BED }


func _ground_kind(t: Vector2i) -> int:
	var i: int = t.y * world.width + t.x
	var paint: int = world.paint[i] if i < world.paint.size() else 0
	if _is_bed(t):
		return Ground.BED
	match paint:
		1:
			return Ground.SHORT if world.is_owned(t) else Ground.WILD
		2:
			return Ground.SAND
		3:
			return Ground.DIRT
		4:
			return Ground.ROCK
	return Ground.LAWN if world.is_owned(t) else Ground.WILD


func _is_bed(t: Vector2i) -> bool:
	if not world.in_map(t):
		return false
	var i: int = t.y * world.width + t.x
	return i < world.water.size() and world.water[i] > 0 and world.tile_low(t) < world.water[i]


## Reads the corner heights for corners x0 - 2 .. x1 + 2 and y0 - 2 .. y1 + 2,
## clamped to the map like World.corner().
func _load_heights(x0: int, y0: int, x1: int, y1: int) -> void:
	_hx0 = x0 - 2
	_hy0 = y0 - 2
	_hw = x1 - x0 + 5
	var hh: int = y1 - y0 + 5
	_h.resize(_hw * hh)
	var src: PackedInt32Array = world.corners
	var stride: int = world.width + 1
	for j: int in hh:
		var row: int = clampi(_hy0 + j, 0, world.height) * stride
		for i: int in _hw:
			_h[j * _hw + i] = src[row + clampi(_hx0 + i, 0, world.width)]


## Height of a corner from the loaded grid.
func _hc(cx: int, cy: int) -> int:
	return _h[(cy - _hy0) * _hw + (cx - _hx0)]


## Rock amount per corner for corners x0..x1 and y0..y1, row major with
## x1 - x0 + 1 per row. It is 0.4 times the sum over the four tiles around
## the corner, so one lone steep tile stays grass and a wall of them turns to
## stone. The top corner of a cliff, with plain grass behind it at the same
## height, keeps LIP_KEEP of it, so grass hangs over the lip of every cliff;
## the inner steps of a staircase of walls keep all of it. It also fades with
## the steepest face that meets the corner, so the value is the same on both
## sides of every triangle edge and rock never stops along a triangle's edge
## inside a slope. Also fills _cdrop for the same corners.
func _rock_grid(x0: int, y0: int, x1: int, y1: int) -> PackedFloat32Array:
	_load_heights(x0, y0, x1, y1)
	return _rock_loaded(x0, y0, x1, y1)


## _rock_grid() over heights already loaded for this range.
func _rock_loaded(x0: int, y0: int, x1: int, y1: int) -> PackedFloat32Array:
	# Tiles x0 - 2 .. x1 + 1, so sums are known one corner past the range.
	var tw: int = x1 - x0 + 4
	var th: int = y1 - y0 + 4
	var tiles: PackedFloat32Array = PackedFloat32Array()
	var grades: PackedFloat32Array = PackedFloat32Array()
	tiles.resize(tw * th)
	grades.resize(tw * th)
	var wmax: int = world.width - 1
	var hmax: int = world.height - 1
	var tile: float = World.TILE
	for j: int in th:
		var cy: int = clampi(y0 - 2 + j, 0, hmax)
		for i: int in tw:
			var cx: int = clampi(x0 - 2 + i, 0, wmax)
			var nw: int = _hc(cx, cy)
			var ne: int = _hc(cx + 1, cy)
			var se: int = _hc(cx + 1, cy + 1)
			var sw: int = _hc(cx, cy + 1)
			var top: int = maxi(maxi(nw, ne), maxi(se, sw))
			var low: int = mini(mini(nw, ne), mini(se, sw))
			var ti: int = cy * world.width + cx
			var paint: int = world.paint[ti] if ti < world.paint.size() else 0
			var bed: bool = ti < world.water.size() and world.water[ti] > 0 and low < world.water[ti]
			# Sand and dirt paint keep walls plain; rock paint on a wall is
			# cliff stone like the walls beside it, so a paint edge that
			# wanders along a cliff never cuts it into squares.
			tiles[j * tw + i] = 0.0 if (paint > 1 and paint != 4) or bed else smoothstep(ROCK_FROM, ROCK_FULL, float(top - low))
			# Each triangle is half a square: its grade comes from its two legs.
			var g1: float
			var g2: float
			if absi(nw - se) <= absi(ne - sw):
				g1 = Vector2(ne - nw, se - ne).length() / tile
				g2 = Vector2(se - sw, sw - nw).length() / tile
			else:
				g1 = Vector2(ne - nw, sw - nw).length() / tile
				g2 = Vector2(se - sw, se - ne).length() / tile
			grades[j * tw + i] = maxf(g1, g2)
	# Tile sums per corner, for corners x0 - 1 .. x1 + 1.
	var sw: int = x1 - x0 + 3
	var sums: PackedFloat32Array = PackedFloat32Array()
	sums.resize(sw * (y1 - y0 + 3))
	for j: int in y1 - y0 + 3:
		for i: int in sw:
			var a: int = j * tw + i
			sums[j * sw + i] = tiles[a] + tiles[a + 1] + tiles[a + tw] + tiles[a + tw + 1]
	var cw: int = x1 - x0 + 1
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(cw * (y1 - y0 + 1))
	_cdrop.resize(cw * (y1 - y0 + 1))
	for j: int in y1 - y0 + 1:
		for i: int in cw:
			var cx: int = x0 + i
			var cy: int = y0 + j
			_cdrop[j * cw + i] = 1 if _has_drop(cx, cy) else 0
			var s: float = sums[(j + 1) * sw + i + 1]
			if s <= 0.0:
				out[j * cw + i] = 0.0
				continue
			var r: float = minf(s * 0.4, 1.0)
			if _is_lip(cx, cy):
				# A true cliff top has plain grass behind it at its height.
				var h: int = _hc(cx, cy)
				var plain: bool = false
				for dy: int in range(-1, 2):
					for dx: int in range(-1, 2):
						if _hc(cx + dx, cy + dy) == h and sums[(j + 1 + dy) * sw + i + 1 + dx] <= 0.0:
							plain = true
				if plain:
					r *= LIP_KEEP
			var a: int = (j + 1) * tw + i + 1
			var g: float = maxf(maxf(grades[a], grades[a + 1]), maxf(grades[a + tw], grades[a + tw + 1]))
			out[j * cw + i] = r * smoothstep(0.45, 0.68, g)
	return out


## True for a corner with a neighbor 2 m or more below it.
func _has_drop(cx: int, cy: int) -> bool:
	var h: int = _hc(cx, cy) - 2
	for dy: int in range(-1, 2):
		var row: int = (cy + dy - _hy0) * _hw - _hx0
		for dx: int in range(-1, 2):
			if _h[row + cx + dx] <= h:
				return true
	return false


## True for a corner with nothing higher around it and a drop of 2 m or more
## next to it: the top edge of a cliff. Reads the loaded heights.
func _is_lip(cx: int, cy: int) -> bool:
	var h: int = _hc(cx, cy)
	var drop: bool = false
	for dy: int in range(-1, 2):
		var row: int = (cy + dy - _hy0) * _hw - _hx0
		for dx: int in range(-1, 2):
			var nh: int = _h[row + cx + dx]
			if nh > h:
				return false
			if nh <= h - 2:
				drop = true
	return drop


## Works out every corner of the chunk once: position, smooth normal, rock,
## noise and the lake shore. Heights must be loaded.
func _load_corners(x0: int, y0: int, x1: int, y1: int) -> void:
	_cw = x1 - x0 + 1
	var ch: int = y1 - y0 + 1
	var n: int = _cw * ch
	_cr = _rock_loaded(x0, y0, x1, y1)
	_cp.resize(n)
	_cn.resize(n)
	_cnz.resize(n)
	_cwet.resize(n)
	_ccache.resize(n * 14)
	_ccache.fill(Color(0, 0, 0, -1))
	var tile: float = World.TILE
	# Lake beds around the chunk, two tiles of margin (for wide beaches).
	var bw: int = _cw + 3
	var beds: PackedByteArray = PackedByteArray()
	beds.resize(bw * (ch + 3))
	for j: int in ch + 3:
		var ty: int = y0 - 2 + j
		for i: int in bw:
			var tx: int = x0 - 2 + i
			if tx < 0 or ty < 0 or tx >= world.width or ty >= world.height:
				continue
			var ti: int = ty * world.width + tx
			var level: int = world.water[ti] if ti < world.water.size() else 0
			if level <= 0:
				continue
			var low: int = mini(mini(_hc(tx, ty), _hc(tx + 1, ty)), mini(_hc(tx, ty + 1), _hc(tx + 1, ty + 1)))
			if low < level:
				beds[j * bw + i] = 1
	for j: int in ch:
		var cy: int = y0 + j
		for i: int in _cw:
			var cx: int = x0 + i
			var k: int = j * _cw + i
			_cp[k] = Vector3(cx * tile, float(_hc(cx, cy)), cy * tile)
			_cn[k] = Vector3(float(_hc(cx - 1, cy) - _hc(cx + 1, cy)), 2.0 * tile, float(_hc(cx, cy - 1) - _hc(cx, cy + 1))).normalized()
			_cnz[k] = _noise2(float(cx) * 0.17, float(cy) * 0.17)
			# 2 where the corner touches water, 1 one tile further out.
			var b: int = (j + 1) * bw + i + 1
			var wet: int = 2 if (beds[b] | beds[b + 1] | beds[b + bw] | beds[b + bw + 1]) != 0 else 0
			if wet == 0:
				for dj: int in 4:
					for di: int in 4:
						if beds[(j + dj) * bw + i + di] != 0:
							wet = 1
			_cwet[k] = wet


## The color of corner k (at cx, cy) for a ground kind, worked out once per
## kind and ownership.
func _corner_col(kind: int, owned: bool, k: int, cx: int, cy: int) -> Color:
	var slot: int = k * 14 + kind * 2 + (1 if owned else 0)
	var cached: Color = _ccache[slot]
	if cached.a >= 0.0:
		return cached
	var n: float = _cnz[k]
	var col: Color
	match kind:
		Ground.LAWN:
			# The middle of the two lawn greens plus gentle patches. The
			# ground shader draws the mowing stripes (one set, crisp on the
			# tile lines); a second, softer set here made them beat.
			col = _c["grass_a"].lerp(_c["grass_b"], 0.425)
			col = col.lerp(_c["leaf_d"], clampf(n, 0.0, 1.0) * 0.22)
			col = col * (1.0 + n * 0.05)
		Ground.SHORT:
			col = _c["short_grass"].lerp(_c["leaf_d"], 0.15 + clampf(n, 0.0, 1.0) * 0.2)
		Ground.WILD:
			col = wild_color(float(cx), float(cy))
		Ground.SAND, Ground.BED:
			col = _c["sand"] * (1.0 + n * 0.04)
		Ground.DIRT:
			col = _c["dirt"] * (1.0 + n * 0.06)
		_:
			col = _c["rock"].lerp(_c["rock_dark"], 0.25 + n * 0.25)
	if kind == Ground.LAWN or kind == Ground.SHORT or kind == Ground.WILD:
		# Slopes turn a deeper green, gently, and hilltops a little sunnier,
		# so the shape of the land reads even under a high sun.
		var tilt: float = smoothstep(0.0, 0.25, 1.0 - _cn[k].y)
		col = col.lerp(_c["leaf_a"], tilt * 0.5)
		col = col.lerp(_c["leaf_d"], clampf((_cp[k].y - _edge_avg) / 12.0, 0.0, 1.0) * 0.18)
		col = _soil(col, float(cx), float(cy))
		# Coasts get a wide beach. The sandy band right at the water is drawn
		# by the ground shader from the water mask, on the water's own line.
		if _cwet[k] >= 1:
			col = col.lerp(_c["sand"], _gn_of("beach") * (0.55 + 0.25 * _cnz[k]))
	if kind != Ground.ROCK:
		col = col * relief(_cn[k], float(_hc(cx - 1, cy) + _hc(cx + 1, cy) + _hc(cx, cy - 1) + _hc(cx, cy + 1)) * 0.25 - float(_hc(cx, cy)))
	if not owned and kind != Ground.WILD:
		col = col.lerp(_c["grass_wild"], 0.2) * 0.94
	col.a = 1.0
	_ccache[slot] = col
	return col


## Relief, baked into the ground color so a raised hill or a dug hollow
## reads even under a high sun: faces turned toward the day sun and crests a
## little lighter, faces turned away and the foot of a slope a little darker.
## A plain brightness factor, so grass stays its own green. normal is the
## corner's smooth normal; hollow is how far the corner sits below the mean
## of its four neighbors, in meters (negative on a crest). Pure.
static func relief(normal: Vector3, hollow: float) -> float:
	var el: float = deg_to_rad(ModelStyle.SUN_ELEVATION)
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var sun: Vector3 = Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az))
	var face: float = normal.dot(sun) - sun.y
	return maxf(0.7, 1.0 + clampf(face * 1.6, -0.3, 0.2) + clampf(-hollow * 0.3, -0.12, 0.1))


## Two triangles for one tile, written to the vertex arrays.
func _ground_tile(tx: int, ty: int, x0: int, y0: int) -> void:
	var ti: int = ty * world.width + tx
	var h0: int = _hc(tx, ty)
	var h1: int = _hc(tx + 1, ty)
	var h2: int = _hc(tx + 1, ty + 1)
	var h3: int = _hc(tx, ty + 1)
	var paint: int = world.paint[ti] if ti < world.paint.size() else 0
	var owned: bool = world.owned[ti] == 1
	var level: int = world.water[ti] if ti < world.water.size() else 0
	var kind: int = Ground.LAWN if owned else Ground.WILD
	if level > 0 and mini(mini(h0, h1), mini(h2, h3)) < level:
		kind = Ground.BED
	else:
		match paint:
			1:
				kind = Ground.SHORT if owned else Ground.WILD
			2:
				kind = Ground.SAND
			3:
				kind = Ground.DIRT
			4:
				kind = Ground.ROCK
	var grassy: bool = kind == Ground.LAWN or kind == Ground.SHORT or kind == Ground.WILD
	var k0: int = (ty - y0) * _cw + (tx - x0)
	var k1: int = k0 + 1
	var k2: int = k0 + _cw + 1
	var k3: int = k0 + _cw
	# Paint and the shore are drawn by the ground shader from the land masks,
	# with crisp rounded edges; the vertex colors carry the grass under them
	# (under water too, where a rounded corner of the shore shows the bed).
	var ck: int = Ground.LAWN if owned and kind != Ground.WILD else Ground.WILD
	var c0: Color = _corner_col(ck, owned, k0, tx, ty)
	var c1: Color = _corner_col(ck, owned, k1, tx + 1, ty)
	var c2: Color = _corner_col(ck, owned, k2, tx + 1, ty + 1)
	var c3: Color = _corner_col(ck, owned, k3, tx, ty + 1)
	var walls: bool = grassy or kind == Ground.ROCK
	var r0: float = _cr[k0] if walls else 0.0
	var r1: float = _cr[k1] if walls else 0.0
	var r2: float = _cr[k2] if walls else 0.0
	var r3: float = _cr[k3] if walls else 0.0
	# Split along the flatter diagonal so ridges and valleys follow the corners.
	# Stone is decided for the whole tile (the steeper of its two triangles),
	# so a lone grass triangle can never sit between stone ones.
	var diag: bool = absi(h0 - h2) <= absi(h1 - h3)
	var st: float = 0.0
	if diag:
		st = maxf(_tri_steep(k0, k1, k2, r0, r1, r2), _tri_steep(k0, k2, k3, r0, r2, r3))
	else:
		st = maxf(_tri_steep(k0, k1, k3, r0, r1, r3), _tri_steep(k1, k2, k3, r1, r2, r3))
	if st > 0.0:
		# A wall that meets painted rock is stone right up to it, so no grass
		# wedge is left between them.
		r0 = 1.0 if _touches_rock_paint(tx, ty) else r0
		r1 = 1.0 if _touches_rock_paint(tx + 1, ty) else r1
		r2 = 1.0 if _touches_rock_paint(tx + 1, ty + 1) else r2
		r3 = 1.0 if _touches_rock_paint(tx, ty + 1) else r3
	# The tile counts as stone for the stone mask when the mesh's rock would
	# show stone over a good part of it (_stone_share()).
	if st > 0.0 and not _stone_out.is_empty() and _stone_share(diag, r0 * st, r1 * st, r2 * st, r3 * st) >= 4:
		_stone_out[(ty - y0) * _stone_w + (tx - x0)] = 255
	if diag:
		_ground_tri(k0, k1, k2, c0, c1, c2, r0, r1, r2, st)
		_ground_tri(k0, k2, k3, c0, c2, c3, r0, r2, r3, st)
	else:
		_ground_tri(k0, k1, k3, c0, c1, c3, r0, r1, r3, st)
		_ground_tri(k1, k2, k3, c1, c2, c3, r1, r2, r3, st)


## Of nine points spread over a tile, how many the vertex rock would draw as
## stone (a rock amount of a quarter or more, as the shader did), with the
## tile split along diag like the mesh. a to d are the corners' rock amounts
## (corner 0 to 3). Pure.
static func _stone_share(diag: bool, a: float, b: float, c: float, d: float) -> int:
	var n: int = 0
	for v: float in [1.0 / 6.0, 0.5, 5.0 / 6.0]:
		for u: float in [1.0 / 6.0, 0.5, 5.0 / 6.0]:
			var r: float
			if diag:
				r = a * (1.0 - u) + b * (u - v) + c * v if u >= v else a * (1.0 - v) + d * (v - u) + c * u
			elif u + v <= 1.0:
				r = a * (1.0 - u - v) + b * u + d * v
			else:
				r = b * (1.0 - v) + c * (u + v - 1.0) + d * (1.0 - u)
			if r >= 0.25:
				n += 1
	return n


## One ground triangle. A flat triangle shows no rock, so stone stops at the
## crease where a wall meets flat ground: a clean edge. A lone 2 m step
## stays grass (its corners carry no rock); one beside a cliff turns to stone
## with it. A narrow step inside a staircase of walls (deep rock at all
## three corners and a drop at one of them) turns to stone too, so the wall reads as
## one rock face and not as a checkerboard. A canyon floor has no drop, so it
## stays grass.
## True when a tile around this corner is painted rock.
func _touches_rock_paint(cx: int, cy: int) -> bool:
	for t: Vector2i in [Vector2i(cx - 1, cy - 1), Vector2i(cx, cy - 1), Vector2i(cx - 1, cy), Vector2i(cx, cy)]:
		if t.x >= 0 and t.y >= 0 and t.x < world.width and t.y < world.height and world.paint[t.y * world.width + t.x] == 4:
			return true
	return false


## How much one triangle reads as a stone face, 0 to 1: steep and tall
## enough, or a narrow step inside a staircase of walls.
func _tri_steep(ka: int, kb: int, kc: int, ra: float, rb: float, rc: float) -> float:
	if ra + rb + rc <= 0.0:
		return 0.0
	var a: Vector3 = _cp[ka]
	var b: Vector3 = _cp[kb]
	var c: Vector3 = _cp[kc]
	var fn: Vector3 = (c - a).cross(b - a).normalized()
	# Grade is rise per meter.
	var grade: float = sqrt(maxf(1.0 - fn.y * fn.y, 0.0)) / maxf(fn.y, 0.01)
	# A short face is no cliff on its own: a lone 2 m step has no rock at its
	# corners anyway. Beside a cliff it is part of the rim, so it turns to
	# stone with the wall and leaves no tooth of grass hanging between.
	var span: float = maxf(a.y, maxf(b.y, c.y)) - minf(a.y, minf(b.y, c.y))
	var steep: float = smoothstep(0.18, 0.4, grade) * smoothstep(1.2, 2.0, span)
	if steep < 1.0 and (_cdrop[ka] | _cdrop[kb] | _cdrop[kc]) != 0:
		steep = maxf(steep, smoothstep(0.62, 0.85, minf(ra, minf(rb, rc))))
	return steep


func _ground_tri(ka: int, kb: int, kc: int, ca: Color, cb: Color, cc: Color, ra: float, rb: float, rc: float, steep: float) -> void:
	var a: Vector3 = _cp[ka]
	var b: Vector3 = _cp[kb]
	var c: Vector3 = _cp[kc]
	var na: Vector3 = _cn[ka]
	var nb: Vector3 = _cn[kb]
	var nc: Vector3 = _cn[kc]
	var lean: float = 0.25
	ra = clampf(ra * steep, 0.0, 1.0)
	rb = clampf(rb * steep, 0.0, 1.0)
	rc = clampf(rc * steep, 0.0, 1.0)
	if ra + rb + rc > 0.0:
		var fn: Vector3 = (c - a).cross(b - a).normalized()
		# Rock leans a little toward the face normal, so a wall reads as a
		# stone face and not as a soft bump. Only a little: more shows the
		# seams between the triangles of a curved wall.
		if ra > 0.0:
			na = na.lerp(fn, ra * lean).normalized()
		if rb > 0.0:
			nb = nb.lerp(fn, rb * lean).normalized()
		if rc > 0.0:
			nc = nc.lerp(fn, rc * lean).normalized()
	# The ground material reads alpha as the rock amount.
	ca.a = 1.0 - ra
	cb.a = 1.0 - rb
	cc.a = 1.0 - rc
	_gv.append(a)
	_gv.append(b)
	_gv.append(c)
	_gn.append(na)
	_gn.append(nb)
	_gn.append(nc)
	_gc.append(ca)
	_gc.append(cb)
	_gc.append(cc)


## A smooth normal at a corner, from the heights around it.
func _corner_normal(cx: int, cy: int) -> Vector3:
	var dx: float = float(world.corner(cx + 1, cy) - world.corner(cx - 1, cy))
	var dz: float = float(world.corner(cx, cy + 1) - world.corner(cx, cy - 1))
	return Vector3(-dx, 2.0 * World.TILE, -dz).normalized()


## Wild grass color at a point given in tile units (inside or outside the map),
## so unowned land and the meadow match where they meet.
func wild_color(fx: float, fz: float) -> Color:
	var n: float = _noise2(fx * 0.11, fz * 0.11)
	var m: float = _noise2(fx * 0.031 + 7.0, fz * 0.031 + 3.0)
	var col: Color = _c["grass_wild"].lerp(_c["leaf_a"], clampf(-n, 0.0, 1.0) * 0.35)
	col = col.lerp(_c["leaf_d"], clampf(m, 0.0, 1.0) * 0.3)
	col = _soil(col, fx, fz)
	col.a = 1.0
	return col


## Soil showing through the grass in soft patches, on dry and volcanic land.
func _soil(col: Color, fx: float, fz: float) -> Color:
	var amt: float = _gn_of("soil_amt")
	if amt <= 0.0:
		return col
	var n: float = _noise2(fx * 0.12 + 5.0, fz * 0.12 + 2.0) + _noise2(fx * 0.37 + 1.0, fz * 0.37 + 8.0) * 0.3
	return col.lerp(_c["soil"], smoothstep(0.1, 0.7, n) * amt)


## Smooth value noise in about -1 to 1. Pure function of its inputs.
static func _noise2(x: float, y: float) -> float:
	var ix: int = floori(x)
	var iy: int = floori(y)
	var fx: float = x - ix
	var fy: float = y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a: float = _hash01(ix, iy)
	var b: float = _hash01(ix + 1, iy)
	var c: float = _hash01(ix, iy + 1)
	var d: float = _hash01(ix + 1, iy + 1)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy) * 2.0 - 1.0


static func _hash01(x: int, y: int) -> float:
	var h: int = (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


# Water ----------------------------------------------------------------------

## Water over one tile, written to the vertex arrays. Heights must be loaded.
func _water(tx: int, ty: int) -> void:
	var i: int = ty * world.width + tx
	if i >= world.water.size():
		return
	var level: int = world.water[i]
	var h0: int = _hc(tx, ty)
	var h1: int = _hc(tx + 1, ty)
	var h2: int = _hc(tx + 1, ty + 1)
	var h3: int = _hc(tx, ty + 1)
	var low: int = mini(mini(h0, h1), mini(h2, h3))
	# Water tiles that stand dry (a pond's rim marked with a lower level
	# than the pond) count as dry land here, like the water mask.
	var bed: bool = level > 0 and low < level
	# One surface for one pond: the highest level among this tile and the
	# water tiles round it. A pond whose rim tiles hold a lower level than
	# its middle would otherwise show its surface in steps, with the ground
	# showing through in lines between them.
	var own: int = level if bed else 0
	level = own
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var n: Vector2i = Vector2i(tx + dx, ty + dy)
			if (dx == 0 and dy == 0) or not world.in_map(n) or not _is_bed(n):
				continue
			level = maxi(level, world.water[n.y * world.width + n.x])
	if level <= 0:
		return
	if not bed:
		# A dry tile beside water carries the surface too: the water shader
		# cuts the outline from the water mask, with rounded corners that
		# reach at most a quarter of a tile past the water's own tiles.
		# A bank at the level or up to BANK_RISE over it still carries the
		# surface (just over the ground, see _water_y()), so the rounded
		# outline can bulge onto it where a shore runs in steps. Without
		# it a stepped shore shows a notch at every step.
		if low > level + BANK_RISE:
			return
	var x0: float = tx * World.TILE
	var z0: float = ty * World.TILE
	var x1: float = x0 + World.TILE
	var z1: float = z0 + World.TILE
	# The surface sits a little under the level, but rises just over the
	# ground where a corner is at or above the water's level (a pond's rim or
	# a steep bank, up to BANK_RISE), so the shore is the water mask's rounded
	# line and not the zigzag where the water meets the ground's triangles.
	var p0: Vector3 = Vector3(x0, _water_y(level, h0), z0)
	var p1: Vector3 = Vector3(x1, _water_y(level, h1), z0)
	var p2: Vector3 = Vector3(x1, _water_y(level, h2), z1)
	var p3: Vector3 = Vector3(x0, _water_y(level, h3), z1)
	# Depth in alpha, for the water shader.
	var c0: Color = Color(1, 1, 1, clampf(float(level - h0) / 3.0, 0.0, 1.0))
	var c1: Color = Color(1, 1, 1, clampf(float(level - h1) / 3.0, 0.0, 1.0))
	var c2: Color = Color(1, 1, 1, clampf(float(level - h2) / 3.0, 0.0, 1.0))
	var c3: Color = Color(1, 1, 1, clampf(float(level - h3) / 3.0, 0.0, 1.0))
	var up: Vector3 = Vector3.UP
	_gn.append_array(PackedVector3Array([up, up, up, up, up, up]))
	# Split along the same diagonal as the ground under it (_ground_tile()):
	# where the surface lies just over a bank, the other diagonal would dip
	# under the ground in a notch at every tile.
	if absi(h0 - h2) <= absi(h1 - h3):
		_gv.append_array(PackedVector3Array([p0, p1, p2, p0, p2, p3]))
		_gc.append_array(PackedColorArray([c0, c1, c2, c0, c2, c3]))
	else:
		_gv.append_array(PackedVector3Array([p0, p1, p3, p1, p2, p3]))
		_gc.append_array(PackedColorArray([c0, c1, c3, c1, c2, c3]))


static func _water_y(level: int, h: int) -> float:
	if h < level or h > level + BANK_RISE:
		return float(level) - 0.15
	# A little more lift up a steep bank, so the thin sheet never flickers
	# with the ground under it.
	return float(h) + 0.06 + 0.03 * float(h - level)


# Fence ----------------------------------------------------------------------

## One fence post and one rail, built once and copied along the fence.
func _fence_parts() -> void:
	var post: Color = ModelStyle.gloss(_c["white"])
	var rail: Color = ModelStyle.gloss(_c["fence"])
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.07, -0.1, -0.07), Vector3(0.07, 0.95, 0.07), post, 0.0)
	kit.cylinder(Vector3(0, 0.95, 0), Vector3(0, 1.1, 0), 0.09, 0.0, 4, post, false, false)
	_post_v = kit.verts
	_post_n = kit.norms
	_post_c = kit.cols
	kit = MeshKit.new()
	kit.box(Transform3D.IDENTITY, Vector3(0.035, 0.05, 1.0), rail, 0.0)
	_rail_v = kit.verts
	_rail_n = kit.norms
	_rail_c = kit.cols


## A low white fence on every owned tile edge that borders land the park does
## not own. Written to the vertex arrays. Heights must be loaded.
func _fence(tx: int, ty: int) -> void:
	if world.owned[ty * world.width + tx] != 1:
		return
	for d: int in 4:
		var nb: Vector2i = Vector2i(tx, ty) + World.DIRS[d]
		if nb.x >= 0 and nb.y >= 0 and nb.x < world.width and nb.y < world.height and world.owned[nb.y * world.width + nb.x] == 1:
			continue
		if Vector2i(tx, ty) == world.gate_tile and d == world.gate_dir:
			continue
		var ends: Array[Vector2i] = _edge_corners(Vector2i(tx, ty), d)
		var a: Vector3 = Vector3(ends[0].x * World.TILE, float(_hc(ends[0].x, ends[0].y)), ends[0].y * World.TILE)
		var b: Vector3 = Vector3(ends[1].x * World.TILE, float(_hc(ends[1].x, ends[1].y)), ends[1].y * World.TILE)
		# Pull the fence a little inside the owned tile.
		var inward: Vector3 = -Vector3(World.DIRS[d].x, 0, World.DIRS[d].y) * 0.25
		a += inward
		b += inward
		for k: int in 3:
			_gv.append_array(Transform3D(Basis.IDENTITY, a.lerp(b, float(k) / 2.0)) * _post_v)
			_gn.append_array(_post_n)
			_gc.append_array(_post_c)
		var along: Vector3 = b - a
		var turn: Basis = Basis.looking_at(along.normalized(), Vector3.UP)
		var stretch: Basis = Basis(turn.x, turn.y, turn.z * (along.length() * 0.5))
		var turned_n: PackedVector3Array = Transform3D(turn, Vector3.ZERO) * _rail_n
		for h: float in [0.4, 0.78]:
			_gv.append_array(Transform3D(stretch, (a + b) * 0.5 + Vector3(0, h, 0)) * _rail_v)
			_gn.append_array(turned_n)
			_gc.append_array(_rail_c)


## The two corners of a tile edge, as corner coordinates.
static func _edge_corners(t: Vector2i, d: int) -> Array[Vector2i]:
	match d:
		0:
			return [Vector2i(t.x, t.y), Vector2i(t.x + 1, t.y)]
		1:
			return [Vector2i(t.x + 1, t.y), Vector2i(t.x + 1, t.y + 1)]
		2:
			return [Vector2i(t.x, t.y + 1), Vector2i(t.x + 1, t.y + 1)]
		_:
			return [Vector2i(t.x, t.y), Vector2i(t.x, t.y + 1)]


func _lowest_corner() -> float:
	var low: int = 0
	for h: int in world.corners:
		low = mini(low, h)
	return float(low)


func _touches_edge(rc: Vector2i) -> bool:
	var x0: int = rc.x * RENDER_CHUNK
	var y0: int = rc.y * RENDER_CHUNK
	return x0 == 0 or y0 == 0 or x0 + RENDER_CHUNK >= world.width or y0 + RENDER_CHUNK >= world.height


# Ground cover ---------------------------------------------------------------

## Tufts, clover and flowers on bare grass in one world chunk: one MultiMesh
## per kind. Nothing grows on paths, water, under rides, on steep ground or
## on cliff stone.
## Small chunks let the camera skip what is off screen at close zoom, where
## cover shows.
func _build_cover(wc: Vector2i) -> void:
	_cover_queue.erase(wc)
	if _cover_wc == wc:
		_cover_wc = NO_CHUNK
	elif _cover_wc != NO_CHUNK:
		# A chunk half built over frames starts again later: the buffers are
		# needed here.
		_cover_queue.append(_cover_wc)
		_cover_wc = NO_CHUNK
	_cover_start()
	_cover_rows(wc, 0, World.CHUNK)
	_cover_finish(wc)


## Empties the buffers a chunk's cover is placed into.
func _cover_start() -> void:
	_cover_buf = PackedFloat32Array()
	_cover_kind = PackedByteArray()
	_cover_tidx = PackedInt32Array()
	_cover_keyrow = PackedInt32Array()
	_cover_keyrow.resize(World.CHUNK * World.CHUNK)
	_cover_keyrow.fill(-1)


## A tile's cover key: -1 where nothing grows (not grass, steep, something
## stands there, or cliff stone), else its kind of ground. Equal keys give
## equal cover while the land stays the same.
func _cover_key(t: Vector2i) -> int:
	var kind: int = _ground_kind(t)
	if kind != Ground.LAWN and kind != Ground.SHORT and kind != Ground.WILD:
		return -1
	if world.tile_top(t) - world.tile_low(t) >= 3:
		return -1
	if world.has_elements(t):
		return -1
	# No tufts on the stone of a cliff (the stone mask).
	var si: int = (t.y * world.width + t.x) * 4 + 3
	if si < _wb.size() and _wb[si] != 0:
		return -1
	return kind


## _cover_key() of every tile of a world chunk, row by row (-1 off the map),
## read straight from the world's arrays: the same keys, much faster, for
## regrowing on every build.
func _cover_keys_of(wc: Vector2i) -> PackedInt32Array:
	var keys: PackedInt32Array = PackedInt32Array()
	keys.resize(World.CHUNK * World.CHUNK)
	keys.fill(-1)
	var w: World = world
	var width: int = w.width
	var cw: int = width + 1
	var corners: PackedInt32Array = w.corners
	var water: PackedInt32Array = w.water
	var paint: PackedByteArray = w.paint
	var owned: PackedByteArray = w.owned
	var wb: PackedByteArray = _wb
	var x0: int = wc.x * World.CHUNK
	var y0: int = wc.y * World.CHUNK
	var x1: int = mini(x0 + World.CHUNK, width)
	var y1: int = mini(y0 + World.CHUNK, w.height)
	for ty: int in range(y0, y1):
		for tx: int in range(x0, x1):
			var i: int = ty * width + tx
			var ci: int = ty * cw + tx
			var a: int = corners[ci]
			var b: int = corners[ci + 1]
			var c: int = corners[ci + cw]
			var d: int = corners[ci + cw + 1]
			var low: int = mini(mini(a, b), mini(c, d))
			if i < water.size() and water[i] > 0 and low < water[i]:
				continue
			var p: int = paint[i] if i < paint.size() else 0
			if p >= 2 and p <= 4:
				continue
			if maxi(maxi(a, b), maxi(c, d)) - low >= 3:
				continue
			if i * 4 + 3 < wb.size() and wb[i * 4 + 3] != 0:
				continue
			var mine: bool = owned[i] == 1
			var kind: int = Ground.WILD
			if mine:
				kind = Ground.SHORT if p == 1 else Ground.LAWN
			if w.has_elements(Vector2i(tx, ty)):
				continue
			keys[(ty - y0) * World.CHUNK + (tx - x0)] = kind
	return keys


## Regrows one chunk's cover where its tiles' keys changed, keeping the
## rest. The result equals a fresh _build_cover() of the chunk: tufts are
## kept per kind in tile order, the same order a fresh build places them.
## A chunk never built, or waiting to be built, is built whole.
func _regrow_cover(wc: Vector2i) -> void:
	if not _cover_keys.has(wc) or _cover_wc == wc or _cover_queue.has(wc):
		_build_cover(wc)
		return
	var old_keys: PackedInt32Array = _cover_keys[wc]
	var n_tiles: int = World.CHUNK * World.CHUNK
	var keys: PackedInt32Array = _cover_keys_of(wc)
	var changed: PackedByteArray = PackedByteArray()
	changed.resize(n_tiles)
	var any: bool = false
	var x0: int = wc.x * World.CHUNK
	var y0: int = wc.y * World.CHUNK
	for i: int in n_tiles:
		if keys[i] != old_keys[i]:
			changed[i] = 1
			any = true
	if not any:
		return
	# Keep what a chunk being built over frames has placed so far.
	var keep: Array = [_cover_buf, _cover_kind, _cover_tidx, _cover_keyrow]
	_cover_start()
	for i: int in n_tiles:
		if changed[i] != 0 and keys[i] >= 0:
			_cover_at = i
			@warning_ignore("integer_division")
			_cover_tile(Vector2i(x0 + i % World.CHUNK, y0 + i / World.CHUNK), keys[i])
	var fresh: Array = _cover_split(n_tiles)
	var fresh_data: Array = fresh[0]
	var fresh_ends: Array = fresh[1]
	var old_data: Array = _cover_data.get(wc, [])
	var old_ends: Array = _cover_ends[wc]
	var data: Array = []
	var ends_all: Array = []
	for k: int in _cover_meshes.size():
		var src: PackedFloat32Array = old_data[k] if k < old_data.size() else PackedFloat32Array()
		var oe: PackedInt32Array = old_ends[k]
		var fd: PackedFloat32Array = fresh_data[k]
		var fe: PackedInt32Array = fresh_ends[k]
		var out: PackedFloat32Array = PackedFloat32Array()
		var ends: PackedInt32Array = PackedInt32Array()
		ends.resize(n_tiles + 1)
		var count: int = 0
		var run: int = -1
		for i: int in n_tiles:
			ends[i] = count
			if changed[i] == 0:
				if run < 0:
					run = oe[i]
				count += oe[i + 1] - oe[i]
				continue
			if run >= 0:
				out.append_array(src.slice(run * COVER_STRIDE, oe[i] * COVER_STRIDE))
				run = -1
			var a: int = fe[i]
			var b: int = fe[i + 1]
			if b > a:
				out.append_array(fd.slice(a * COVER_STRIDE, b * COVER_STRIDE))
				count += b - a
		if run >= 0:
			out.append_array(src.slice(run * COVER_STRIDE, oe[n_tiles] * COVER_STRIDE))
		ends[n_tiles] = count
		data.append(out)
		ends_all.append(ends)
	_cover_buf = keep[0]
	_cover_kind = keep[1]
	_cover_tidx = keep[2]
	_cover_keyrow = keep[3]
	_cover_data[wc] = data
	_cover_ends[wc] = ends_all
	_cover_keys[wc] = keys
	@warning_ignore("integer_division")
	_assemble_block(Vector2i(wc.x / COVER_BLOCK, wc.y / COVER_BLOCK))


## Starts or goes on with the chunk being built over frames: a few rows at a
## time, so no frame takes a whole chunk.
func _cover_slice(look: Vector2) -> void:
	if _cover_wc == NO_CHUNK:
		var best: int = 0
		var best_d: float = INF
		for i: int in _cover_queue.size():
			var wc: Vector2i = _cover_queue[i]
			var mid: Vector2 = (Vector2(wc) + Vector2(0.5, 0.5)) * float(World.CHUNK * World.TILE)
			var d: float = mid.distance_squared_to(look)
			if d < best_d:
				best_d = d
				best = i
		_cover_wc = _cover_queue[best]
		_cover_queue.remove_at(best)
		_cover_row = 0
		_cover_start()
	_cover_rows(_cover_wc, _cover_row, _cover_row + COVER_SLICE_ROWS)
	_cover_row += COVER_SLICE_ROWS
	if _cover_row >= World.CHUNK:
		var wc: Vector2i = _cover_wc
		_cover_wc = NO_CHUNK
		_cover_finish(wc)


## Places the cover of rows r0 to r1 (within the chunk) into _cover_buf.
func _cover_rows(wc: Vector2i, r0: int, r1: int) -> void:
	var x0: int = wc.x * World.CHUNK
	var x1: int = mini(x0 + World.CHUNK, world.width)
	var y0: int = mini(wc.y * World.CHUNK + r0, world.height)
	var y1: int = mini(wc.y * World.CHUNK + mini(r1, World.CHUNK), world.height)
	for ty: int in range(y0, y1):
		for tx: int in range(x0, x1):
			var t: Vector2i = Vector2i(tx, ty)
			var kind: int = _cover_key(t)
			_cover_at = (ty - wc.y * World.CHUNK) * World.CHUNK + (tx - x0)
			_cover_keyrow[_cover_at] = kind
			if kind < 0:
				continue
			_cover_tile(t, kind)


## Splits the placed cover by kind (in the order it was placed) and draws
## the chunk's block.
func _cover_finish(wc: Vector2i) -> void:
	var n_tiles: int = World.CHUNK * World.CHUNK
	var split: Array = _cover_split(n_tiles)
	_cover_data[wc] = split[0]
	_cover_ends[wc] = split[1]
	_cover_keys[wc] = _cover_keyrow
	_cover_start()
	@warning_ignore("integer_division")
	_assemble_block(Vector2i(wc.x / COVER_BLOCK, wc.y / COVER_BLOCK))


## The placed tufts split by kind, each kind in the order placed (tile
## order): [one PackedFloat32Array per kind, one PackedInt32Array per kind
## of where each tile's tufts start (n_tiles + 1 entries)].
func _cover_split(n_tiles: int) -> Array:
	var kinds: int = _cover_meshes.size()
	var counts: Array[PackedInt32Array] = []
	for k: int in kinds:
		var c: PackedInt32Array = PackedInt32Array()
		c.resize(n_tiles + 1)
		counts.append(c)
	for i: int in _cover_kind.size():
		var k: int = _cover_kind[i]
		counts[k][_cover_tidx[i] + 1] += 1
	var data: Array = []
	var ends: Array = []
	for k: int in kinds:
		var c: PackedInt32Array = counts[k]
		for i: int in n_tiles:
			c[i + 1] += c[i]
		ends.append(c)
		data.append(PackedFloat32Array())
	for i: int in _cover_kind.size():
		var k: int = _cover_kind[i]
		# Taken out of the list while it grows, so it is not copied each time.
		var buf: PackedFloat32Array = data[k]
		data[k] = PackedFloat32Array()
		buf.append_array(_cover_buf.slice(i * COVER_STRIDE, (i + 1) * COVER_STRIDE))
		data[k] = buf
	return [data, ends]


## Draws one block of ground cover again from its world chunks' data: one
## MultiMesh per kind. On Low every other tuft stays out.
func _assemble_block(block: Vector2i) -> void:
	if _cover.has(block):
		# Out of the tree at once, so the new node keeps the name.
		_cover_root.remove_child(_cover[block])
		_cover[block].queue_free()
		_cover.erase(block)
	var node: Node3D = Node3D.new()
	node.name = "Cover_%d_%d" % [block.x, block.y]
	_cover_root.add_child(node)
	_cover[block] = node
	for k: int in _cover_meshes.size():
		var buf: PackedFloat32Array = PackedFloat32Array()
		for dy: int in COVER_BLOCK:
			for dx: int in COVER_BLOCK:
				var data: Array = _cover_data.get(block * COVER_BLOCK + Vector2i(dx, dy), [])
				if k >= data.size():
					continue
				var part: PackedFloat32Array = data[k]
				if _cover_low and k <= 1:
					@warning_ignore("integer_division")
					for i: int in range(0, part.size() / COVER_STRIDE, 2):
						buf.append_array(part.slice(i * COVER_STRIDE, (i + 1) * COVER_STRIDE))
				else:
					buf.append_array(part)
		@warning_ignore("integer_division")
		var n: int = buf.size() / COVER_STRIDE
		if n == 0:
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _cover_meshes[k]
		mm.instance_count = n
		if _bulk:
			mm.buffer = buf
		else:
			# The headless test renderer takes no buffers.
			for i: int in n:
				var o: int = i * COVER_STRIDE
				mm.set_instance_transform(i, Transform3D(Basis(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10])), Vector3(buf[o + 3], buf[o + 7], buf[o + 11])))
				mm.set_instance_color(i, Color(buf[o + 12], buf[o + 13], buf[o + 14], buf[o + 15]))
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = ModelStyle.shared("foliage")
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mmi)


func _cover_tile(t: Vector2i, kind: int) -> void:
	var seed_value: int = t.x * 92837111 + t.y * 689287499
	var rng: RandomNumberGenerator = _cover_rng
	rng.seed = seed_value
	# The tile's corners, read once for all its tufts (as World.ground_at).
	_cover_h = Vector4(world.corner(t.x, t.y), world.corner(t.x + 1, t.y), world.corner(t.x, t.y + 1), world.corner(t.x + 1, t.y + 1))
	var wild: bool = kind == Ground.WILD
	var tufts: int = int(_gn_of("tufts"))
	var flora: float = _gn_of("bloom")
	var patch: float = _noise2(float(t.x) * 0.23 + 11.0, float(t.y) * 0.23 + 5.0)
	for i: int in tufts:
		_cover_put(t, rng, 1 if wild else 0, 0.8 + rng.randf() * 0.6)
	if not wild and rng.randf() < (0.3 + patch * 0.3) * flora:
		_cover_put(t, rng, 2, 0.8 + rng.randf() * 0.5)
	var bloom: float = ((0.12 if wild else 0.06) + maxf(patch, 0.0) * 0.35) * flora
	var flowers: int = 0
	while flowers < 3 and rng.randf() < bloom:
		var k: int = 3 + rng.randi_range(0, 3)
		_cover_put(t, rng, k, 0.8 + rng.randf() * 0.5)
		flowers += 1


## One tuft or flower of kind k into _cover_buf: a 3 by 4 transform (turned
## about up and sized) and a gray tint.
func _cover_put(t: Vector2i, rng: RandomNumberGenerator, k: int, size: float) -> void:
	var x: float = (float(t.x) + 0.12 + rng.randf() * 0.76) * World.TILE
	var z: float = (float(t.y) + 0.12 + rng.randf() * 0.76) * World.TILE
	# World.ground_at inside this tile, from the corners read once.
	var fx: float = x / World.TILE - float(t.x)
	var top: float = lerpf(_cover_h.x, _cover_h.y, fx)
	var bottom: float = lerpf(_cover_h.z, _cover_h.w, fx)
	var y: float = lerpf(top, bottom, z / World.TILE - float(t.y))
	var b: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size, size))
	var tint: float = 0.9 + rng.randf() * 0.2
	_cover_kind.append(k)
	_cover_tidx.append(_cover_at)
	var o: int = _cover_buf.size()
	_cover_buf.resize(o + COVER_STRIDE)
	_cover_buf[o] = b.x.x
	_cover_buf[o + 1] = b.y.x
	_cover_buf[o + 2] = b.z.x
	_cover_buf[o + 3] = x
	_cover_buf[o + 4] = b.x.y
	_cover_buf[o + 5] = b.y.y
	_cover_buf[o + 6] = b.z.y
	_cover_buf[o + 7] = y
	_cover_buf[o + 8] = b.x.z
	_cover_buf[o + 9] = b.y.z
	_cover_buf[o + 10] = b.z.z
	_cover_buf[o + 11] = z
	_cover_buf[o + 12] = tint
	_cover_buf[o + 13] = tint
	_cover_buf[o + 14] = tint
	_cover_buf[o + 15] = 1.0


## A grass tuft: a few blades, each a three sided spike. Normals lean up so
## the tuft lights like the lawn under it. Lawn tufts have three short, broad
## blades close to the lawn's own green, so they read as texture in the
## grass and not as stray hairs; wild ones have four taller blades.
func _tuft_mesh(wild: bool) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var blades: int = 4 if wild else 3
	var tall: float = 0.7 if wild else 0.3
	var base: Color = _c["leaf_c"] if wild else _c["grass_b"].lerp(_c["leaf_a"], 0.5)
	var tip: Color = _c["leaf_b"].lerp(_c["leaf_d"], 0.6) if wild else _c["grass_a"].lerp(_c["leaf_d"], 0.3)
	for i: int in blades:
		var a: float = TAU * float(i) / float(blades) + float(i) * 0.7
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var root: Vector3 = out * 0.05
		var h: float = tall * (0.7 + 0.3 * float((i * 5) % 3) / 2.0)
		var top: Vector3 = root + out * h * 0.45 + Vector3(0, h, 0)
		var side: Vector3 = out.cross(Vector3.UP).normalized()
		var w: float = 0.06 if wild else 0.085
		var p0: Vector3 = root + side * w
		var p1: Vector3 = root - side * w
		var p2: Vector3 = root - out * w
		var n: Vector3 = (Vector3.UP + out * 0.35).normalized()
		var nb: Vector3 = (Vector3.UP - out * 0.35).normalized()
		kit.tri(p0, p1, top, n, n, Vector3.UP, base * 0.85, base * 0.85, tip)
		kit.tri(p1, p2, top, nb, nb, Vector3.UP, base * 0.8, base * 0.8, tip)
		kit.tri(p2, p0, top, nb, nb, Vector3.UP, base * 0.8, base * 0.8, tip)
	return kit.build()


## Three round clover leaves lying on the grass.
func _clover_mesh() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var leaf: Color = _c["leaf_b"]
	var light: Color = _c["leaf_d"]
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0
		var c: Vector3 = Vector3(cos(a), 0.0, sin(a)) * 0.09 + Vector3(0, 0.04, 0)
		for s: int in 5:
			var a0: float = TAU * float(s) / 5.0
			var a1: float = TAU * float(s + 1) / 5.0
			var p0: Vector3 = c + Vector3(cos(a0), 0.0, sin(a0)) * 0.085
			var p1: Vector3 = c + Vector3(cos(a1), 0.0, sin(a1)) * 0.085
			kit.tri(c + Vector3(0, 0.015, 0), p0, p1, Vector3.UP, Vector3.UP, Vector3.UP, light, leaf, leaf)
	return kit.build()


## A small flower: a stem, five petals and a little raised middle. About 14
## triangles, since there are thousands of them.
func _flower_mesh(petal: Color) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var stem: Color = _c["leaf_a"]
	var h: float = 0.32
	kit.cylinder(Vector3.ZERO, Vector3(0, h, 0), 0.018, 0.012, 3, stem, false)
	var mid: Vector3 = Vector3(0, h, 0)
	var up: Vector3 = Vector3.UP
	for i: int in 5:
		var a0: float = TAU * float(i) / 5.0 - 0.45
		var a1: float = TAU * float(i) / 5.0 + 0.45
		var p0: Vector3 = mid + Vector3(cos(a0), 0.25, sin(a0)) * 0.11
		var p1: Vector3 = mid + Vector3(cos(a1), 0.25, sin(a1)) * 0.11
		kit.tri(mid, p0, p1, up, up, up, petal, petal, petal)
	var center: Color = _c["sun"] if petal != _c["sun"] else _c["white"]
	var cap: Vector3 = mid + Vector3(0, 0.07, 0)
	for i: int in 3:
		var a0: float = TAU * float(i) / 3.0
		var a1: float = TAU * float(i + 1) / 3.0
		var p0: Vector3 = mid + Vector3(cos(a0) * 0.04, 0.03, sin(a0) * 0.04)
		var p1: Vector3 = mid + Vector3(cos(a1) * 0.04, 0.03, sin(a1) * 0.04)
		kit.tri(cap, p0, p1, up, up, up, center, center, center)
	return kit.build()


# Meadow ---------------------------------------------------------------------

## Distances of the meadow grid lines out from the map, in meters.
const _MEADOW_STEPS: PackedFloat32Array = [4.0, 8.0, 14.0, 22.0, 32.0, 46.0, 64.0, 88.0, 120.0, 160.0, 210.0, 270.0, 340.0, 440.0, 600.0, 850.0, MEADOW]


## How many tiles apart the worked out points are along the edge, for a row
## this far out from the map.
static func _meadow_stride(out: float) -> int:
	if out < 40.0:
		return 1
	if out < 100.0:
		return 4
	return 8


## Grid lines for the meadow on one axis, in meters: every tile across the
## map (so the meadow meets every map corner), then wider steps going out.
static func _meadow_lines(length: float) -> PackedFloat32Array:
	var steps: PackedFloat32Array = _MEADOW_STEPS
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(steps.size() - 1, -1, -1):
		out.append(-steps[i])
	var tiles: int = int(round(length / World.TILE))
	for i: int in tiles + 1:
		out.append(float(i) * World.TILE)
	for s: float in steps:
		out.append(length + s)
	return out


## Meadow height at a world point outside the map.
func _meadow_height(x: float, z: float) -> float:
	return _outside(x, z).x


## Reads the map's four edges once: per edge tile, whether it is water, its
## water level and its height, as running sums so any stretch of an edge can
## be averaged at once. Also picks the sea level for the land outside.
func _edge_prep() -> void:
	_side_wet.clear()
	_side_lvl.clear()
	_side_h.clear()
	_side_sand.clear()
	_side_dirt.clear()
	_side_rock.clear()
	_side_deep.clear()
	var levels: Dictionary[int, int] = {}
	var low: int = 1 << 30
	for side: int in 4:
		var n: int = world.width if side % 2 == 0 else world.height
		var wet: PackedFloat32Array = PackedFloat32Array([0.0])
		var lvl: PackedFloat32Array = PackedFloat32Array([0.0])
		var hh: PackedFloat32Array = PackedFloat32Array([0.0])
		var sand: PackedFloat32Array = PackedFloat32Array([0.0])
		var dirt: PackedFloat32Array = PackedFloat32Array([0.0])
		var rock: PackedFloat32Array = PackedFloat32Array([0.0])
		var inward: Vector2i = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)][side]
		var runs: PackedInt32Array = PackedInt32Array()
		runs.resize(n)
		for i: int in n:
			var t: Vector2i
			var a: Vector2i
			var b: Vector2i
			match side:
				0:
					t = Vector2i(i, 0)
					a = Vector2i(i, 0)
					b = Vector2i(i + 1, 0)
				1:
					t = Vector2i(world.width - 1, i)
					a = Vector2i(world.width, i)
					b = Vector2i(world.width, i + 1)
				2:
					t = Vector2i(i, world.height - 1)
					a = Vector2i(i, world.height)
					b = Vector2i(i + 1, world.height)
				_:
					t = Vector2i(0, i)
					a = Vector2i(0, i)
					b = Vector2i(0, i + 1)
			var ha: int = world.corner(a.x, a.y)
			var hb: int = world.corner(b.x, b.y)
			low = mini(low, mini(ha, hb))
			var ti: int = t.y * world.width + t.x
			var level: int = world.water[ti] if ti < world.water.size() else 0
			var is_wet: bool = level > 0 and mini(ha, hb) < level
			if is_wet:
				levels[level] = levels.get(level, 0) + 1
			wet.append(wet[i] + (1.0 if is_wet else 0.0))
			lvl.append(lvl[i] + (float(level) if is_wet else 0.0))
			hh.append(hh[i] + (float(ha) + float(hb)) * 0.5)
			var paint: int = world.paint[ti] if ti < world.paint.size() else 0
			sand.append(sand[i] + (1.0 if paint == 2 else 0.0))
			dirt.append(dirt[i] + (1.0 if paint == 3 else 0.0))
			rock.append(rock[i] + (1.0 if paint == 4 else 0.0))
			# How far the water runs straight in from here.
			if is_wet:
				var run: int = 1
				while run < DEEP_CAP and world.is_water(t + inward * run):
					run += 1
				runs[i] = run
		_side_deep.append(_reach_sums(runs))
		_side_wet.append(wet)
		_side_sand.append(sand)
		_side_dirt.append(dirt)
		_side_rock.append(rock)
		_side_lvl.append(lvl)
		_side_h.append(hh)
	# The sea is the most common water level along the edges. With no water
	# at the edges, a warm coast still gets a sea a little below the land.
	_sea_far = _climate == "warm_coast"
	_has_sea = not levels.is_empty() or _sea_far
	_sea_level = float(low) - 1.0
	var best: int = 0
	var keys: Array[int] = []
	keys.assign(levels.keys())
	keys.sort()
	for level: int in keys:
		if levels[level] > best:
			best = levels[level]
			_sea_level = float(level)


## How far each edge tile's water goes on outside, from runs (how far it
## runs straight in, 0 for dry), as running sums per reach (_side_deep).
## Each stretch of wet edge tiles is judged as a whole. Short for how deep it
## runs, or running DEEP_CAP in, it is a river crossing the edge or a sea,
## and goes on for good; so is a stretch along 24 tiles or half the edge,
## a coast. Otherwise it is water along the edge, a stream or a
## pond, and goes out as far as it runs in on average, the same all along.
static func _reach_sums(runs: PackedInt32Array) -> PackedFloat32Array:
	var n: int = runs.size()
	var reach: PackedInt32Array = PackedInt32Array()
	reach.resize(n)
	var i: int = 0
	while i < n:
		if runs[i] == 0:
			i += 1
			continue
		var j: int = i
		var total: int = 0
		var most: int = 0
		while j < n and runs[j] > 0:
			total += runs[j]
			most = maxi(most, runs[j])
			j += 1
		var avg: float = float(total) / float(j - i)
		var long: bool = j - i >= mini(24, n >> 1)
		var r: int = DEEP_CAP if long or most >= DEEP_CAP or float(j - i) <= avg * 1.5 else clampi(roundi(avg), 1, DEEP_CAP)
		for k: int in range(i, j):
			reach[k] = r
		i = j
	var sums: PackedFloat32Array = PackedFloat32Array()
	sums.resize((DEEP_CAP + 1) * (n + 1))
	for k: int in range(1, DEEP_CAP + 1):
		var off: int = k * (n + 1)
		for t: int in n:
			sums[off + t + 1] = sums[off + t] + (1.0 if reach[t] >= k else 0.0)
	return sums


## A running sum read at a point along an edge, in tiles.
static func _run_at(sums: PackedFloat32Array, pos: float) -> float:
	var n: int = sums.size() - 1
	var i: int = clampi(floori(pos), 0, n - 1)
	return sums[i] + (pos - float(i)) * (sums[i + 1] - sums[i])


## _run_at() on the sums that start at off in a longer array.
static func _run_off(sums: PackedFloat32Array, off: int, n: int, pos: float) -> float:
	var i: int = clampi(floori(pos), 0, n - 1)
	return sums[off + i] + (pos - float(i)) * (sums[off + i + 1] - sums[off + i])


## The average over a stretch of one edge, centered at pos with half width
## r (tiles): water share, water level and height.
## With paint, it is the share of sand, of dirt and of rock painted there.
## With deep over 0, the water share counts only water that runs at least
## deep tiles straight in from the edge.
func _side_avg(side: int, pos: float, r: float, paint: bool = false, deep: int = 0) -> Vector3:
	var n: float = float(_side_wet[side].size() - 1)
	var a: float = clampf(pos - r, 0.0, n)
	var b: float = clampf(pos + r, 0.0, n)
	if b - a < 0.5:
		var c: float = clampf(pos, 0.25, n - 0.25)
		a = c - 0.25
		b = c + 0.25
	if paint:
		var sa: float = _run_at(_side_sand[side], b) - _run_at(_side_sand[side], a)
		var di: float = _run_at(_side_dirt[side], b) - _run_at(_side_dirt[side], a)
		var ro: float = _run_at(_side_rock[side], b) - _run_at(_side_rock[side], a)
		return Vector3(sa, di, ro) / (b - a)
	var wet: float = _run_at(_side_wet[side], b) - _run_at(_side_wet[side], a)
	var level: float = _sea_level
	if wet > 0.0001:
		level = (_run_at(_side_lvl[side], b) - _run_at(_side_lvl[side], a)) / wet
	var h: float = (_run_at(_side_h[side], b) - _run_at(_side_h[side], a)) / (b - a)
	if deep > 0:
		var off: int = mini(deep, DEEP_CAP) * _side_wet[side].size()
		var sums: PackedFloat32Array = _side_deep[side]
		wet = _run_off(sums, off, int(n), b) - _run_off(sums, off, int(n), a)
	return Vector3(wet / (b - a), level, h)


## What the map edge nearest a point outside shows, averaged over r tiles.
## Out past a corner it blends the two edges that meet there, by angle, so
## water and land meet in a smooth curve.
func _edge_at(x: float, z: float, r: float, paint: bool = false, deep: int = 0) -> Vector3:
	var sx: float = world.width * World.TILE
	var sz: float = world.height * World.TILE
	var ox: float = -x if x < 0.0 else maxf(x - sx, 0.0)
	var oz: float = -z if z < 0.0 else maxf(z - sz, 0.0)
	var side_x: int = 3 if x < sx * 0.5 else 1
	var side_z: int = 0 if z < sz * 0.5 else 2
	if ox > 0.0 and oz > 0.0:
		var a: Vector3 = _side_avg(side_x, 0.0 if z < 0.0 else float(world.height), r, paint, deep)
		var b: Vector3 = _side_avg(side_z, 0.0 if x < 0.0 else float(world.width), r, paint, deep)
		return a.lerp(b, oz / (ox + oz))
	if ox > 0.0:
		return _side_avg(side_x, z / World.TILE, r, paint, deep)
	if oz > 0.0:
		return _side_avg(side_z, x / World.TILE, r, paint, deep)
	# On the edge line itself.
	if minf(x, sx - x) <= minf(z, sz - z):
		return _side_avg(side_x, z / World.TILE, r, paint, deep)
	return _side_avg(side_z, x / World.TILE, r, paint, deep)


## The land outside the map at a point: height, water amount (0 dry, 1 open
## water), water level and sand amount. It goes on with what the map edge
## shows: water at the edge runs on as sea to the haze, a river runs on and
## closes, high ground rises into hills. Then the climate: a warm coast gives
## way to open sea, dry land rolls into dunes, other land stays meadow and
## forest. Pure for a given map.
func _outside(x: float, z: float) -> Vector4:
	var sx: float = world.width * World.TILE
	var sz: float = world.height * World.TILE
	var cx: float = clampf(x, 0.0, sx)
	var cz: float = clampf(z, 0.0, sz)
	var d: float = Vector2(x - cx, z - cz).length()
	var edge: float = world.ground_at(cx, cz)
	if d <= 0.001:
		return Vector4(edge, 0.0, _sea_level, 0.0)
	var dt: float = d / World.TILE
	var wide: Vector3 = _edge_at(x, z, 10.0 + dt * 0.1)
	# No water anywhere along the widest window used below: dry land.
	if _edge_at(x, z, maxf(8.0 + dt * 0.5, 0.6 + dt * 0.8) + 6.0 + minf(dt * 0.2, 5.0)).x <= 0.0 and not _sea_far:
		return _outside_land(x, z, d, edge, wide, Vector3(0.0, _sea_level, 0.0))
	# Water at the edge goes out only as far as its stretch reaches
	# (_reach_sums()), so a stream along the edge stays a stream, with a softly
	# wobbling far bank. A sea or a crossing river reaches DEEP_CAP: for good.
	var deep: int = clampi(ceili(dt + _noise2(x * 0.05 + 3.0, z * 0.05 + 9.0) * 0.9), 1, DEEP_CAP)
	# Along a sea the window widens fast: the sea stays open and a spur of
	# land or a sand bar closes within a few tiles.
	var sea: float = smoothstep(0.35, 0.7, _edge_at(x, z, 8.0 + dt * 0.5, false, DEEP_CAP).x)
	var open: Vector3 = Vector3.ZERO
	if sea > 0.0:
		# Three windows, a narrow, a middle and a wide one: one window closes
		# a spur all across at once (a square end), three close it from the
		# sides in (a rounded tip).
		var r_open: float = 0.6 + dt * 0.35
		open = (_edge_at(x, z, r_open * 0.5, false, deep) + _edge_at(x, z, r_open, false, deep) + _edge_at(x, z, r_open * 1.5, false, deep)) / 3.0
		if sea >= 1.0:
			return _outside_land(x, z, d, edge, wide, open)
	# A river that crosses bends away in wide curves, widens and softens
	# its banks as it goes, so it never runs on as a straight canal.
	# It bends gently enough that it never moves sideways by more than its
	# own width between two rows of the meadow grid, so it never breaks into
	# blocks and puddles far out.
	var wind: float = (_noise2(dt * 0.03 + 11.0, (x + z) * 0.001) + 0.5 * _noise2(dt * 0.07 + 5.0, 2.0)) * minf(dt * 0.1, 5.0) * World.TILE
	var wx: float = x
	var wz: float = z
	if x < 0.0 or x > sx:
		wz += wind
	else:
		wx += wind
	# A narrow window, widened a little: the river keeps a steady width,
	# a few tiles wider far out, and never spreads into a lake.
	var stream: Vector3 = _edge_at(wx, wz, 0.6 + dt * 0.03, false, DEEP_CAP)
	stream.x = minf(stream.x * (1.0 + dt * 0.015), 1.0)
	# Water along the edge (not a sea or crossing river): a window that
	# widens tapers its ends.
	var r_along: float = 0.6 + dt * 0.8
	var along: Vector3 = _edge_at(x, z, r_along, false, deep)
	along.x -= _edge_at(x, z, r_along, false, DEEP_CAP).x
	if along.x > stream.x:
		stream = along
	var near: Vector3 = stream.lerp(open, sea)
	return _outside_land(x, z, d, edge, wide, near)


## The rest of _outside() once the water near the point is known (near:
## water share, level, unused).
func _outside_land(x: float, z: float, d: float, edge: float, wide: Vector3, near: Vector3) -> Vector4:
	var wet: float = near.x
	if _sea_far:
		wet = maxf(wet, smoothstep(70.0, 190.0, d + _noise2(x * 0.006 + 4.0, z * 0.006) * 60.0))
	var ws: float = smoothstep(0.3, 0.7, wet)
	var level: float = near.y
	# High ground at the edge keeps rising into hills.
	var rise: float = clampf(wide.z - _edge_avg, 0.0, 40.0)
	var amp: float = (1.5 + d * 0.035) * (1.0 + rise * 0.06)
	var hills: float = (sin(x * 0.019 + 1.3) * sin(z * 0.016 + 0.4) * 0.65 + sin(x * 0.043 - z * 0.031 + 2.0) * 0.35) * amp
	if _ground_set == "dry":
		# Dunes: long soft ridges.
		var ridge: float = 1.0 - absf(sin(x * 0.024 + z * 0.011 + sin(z * 0.013 + x * 0.004) * 1.8))
		hills = hills * 0.5 + ridge * ridge * (2.0 + d * 0.012)
	var base: float = lerpf(wide.z, _edge_avg, smoothstep(60.0, 500.0, d)) + rise * 0.9 * smoothstep(10.0, 300.0, d)
	var land: float = base + hills + d * 0.01
	if _has_sea:
		land = maxf(land, level + 0.6)
	var target: float = lerpf(land, level - 3.0, ws)
	var h: float = lerpf(edge, target, smoothstep(0.0, 44.0, d))
	var sand: float = 0.0
	if _has_sea:
		sand = (1.0 - smoothstep(0.3, 1.8, h - level)) * smoothstep(0.0, 0.25, wet)
	return Vector4(h, ws, level, sand)


## The meadow land around the map, the water that runs on past the edge, and
## buoys along the edge over water. Its trees come over the next frames when
## defer_trees is true, else at once.
func _build_meadow(defer_trees: bool = false) -> void:
	_drop_meadow_job()
	_edge_avg = _border_average()
	_edge_prep()
	_meadow_nodes(_meadow_arrays(), defer_trees)


## The meadow's grid as arrays: [land vertices, normals, colors, indices,
## water vertices, normals, colors, indices]. Reads only the world and the
## edge state (_edge_prep() must have run), so a builder can run it on a
## worker thread.
func _meadow_arrays() -> Array:
	var size: Vector2 = Vector2(world.width, world.height) * World.TILE
	var xs: PackedFloat32Array = _meadow_lines(size.x)
	var zs: PackedFloat32Array = _meadow_lines(size.y)
	var nx: int = xs.size()
	var nz: int = zs.size()
	# Per grid point: height, water amount, water level and color. Points on
	# or inside the map sit on map corners.
	var hs: PackedFloat32Array = PackedFloat32Array()
	var wts: PackedFloat32Array = PackedFloat32Array()
	var lvs: PackedFloat32Array = PackedFloat32Array()
	var cs: PackedColorArray = PackedColorArray()
	hs.resize(nx * nz)
	wts.resize(nx * nz)
	lvs.resize(nx * nz)
	cs.resize(nx * nz)
	# Beside the map, far rows need less detail along the edge: only every
	# 4th or 8th point is worked out and the ones between are blended.
	var x0: int = _MEADOW_STEPS.size()
	var tx_n: int = world.width
	var tz_n: int = world.height
	for pass_no: int in 2:
		for j: int in nz:
			var on_z: bool = zs[j] >= -0.01 and zs[j] <= size.y + 0.01
			var inside_z: bool = zs[j] > 0.01 and zs[j] < size.y - 0.01
			for i: int in nx:
				var k: int = j * nx + i
				var on_x: bool = xs[i] >= -0.01 and xs[i] <= size.x + 0.01
				if on_z and on_x and inside_z and xs[i] > 0.01 and xs[i] < size.x - 0.01:
					# Inside: only the height, for the normals at the edge.
					if pass_no == 0 and (i == x0 + 1 or i == nx - x0 - 2 or j == x0 + 1 or j == nz - x0 - 2):
						hs[k] = float(world.corner(roundi(xs[i] / World.TILE), roundi(zs[j] / World.TILE)))
					continue
				# Which strip beside the map this point is in, if any, and how
				# far out: the stride along the edge for that distance.
				var along: int = -1
				var span: int = 0
				var stride: int = 1
				if on_x and not on_z:
					along = i - x0
					span = tx_n
					stride = _meadow_stride(minf(absf(zs[j]), absf(zs[j] - size.y)))
				elif on_z and not on_x:
					along = j - x0
					span = tz_n
					stride = _meadow_stride(minf(absf(xs[i]), absf(xs[i] - size.x)))
				var key: bool = stride == 1 or along % stride == 0 or along == span
				if not key:
					# Near water at the edge every point is worked out, so a
					# river keeps its shape.
					var side: int = (0 if zs[j] < 0.0 else 2) if on_x else (3 if xs[i] < 0.0 else 1)
					var sums: PackedFloat32Array = _side_wet[side]
					# The river bends up to 5 tiles sideways out there.
					key = sums[mini(along + stride + 8, span)] - sums[maxi(along - stride - 8, 0)] > 0.0
				if pass_no == 1:
					if key:
						continue
					# Blend from the key points on each side.
					var lo: int = along - along % stride
					var hi: int = mini(lo + stride, span)
					var t: float = float(along - lo) / float(hi - lo)
					var ka: int = k - (along - lo) * (1 if on_x else nx)
					var kb: int = k + (hi - along) * (1 if on_x else nx)
					hs[k] = lerpf(hs[ka], hs[kb], t)
					wts[k] = lerpf(wts[ka], wts[kb], t)
					lvs[k] = lerpf(lvs[ka], lvs[kb], t)
					cs[k] = cs[ka].lerp(cs[kb], t)
					continue
				if not key:
					continue
				var sand: float = 0.0
				if on_z and on_x:
					hs[k] = float(world.corner(roundi(xs[i] / World.TILE), roundi(zs[j] / World.TILE)))
					# On the edge line: the water there is the edge's own.
					var e: Vector3 = _edge_at(xs[i], zs[j], 0.5)
					lvs[k] = e.y
					wts[k] = 1.0 if e.x > 0.01 and hs[k] < e.y else 0.0
				else:
					var o: Vector4 = _outside(xs[i], zs[j])
					hs[k] = o.x
					wts[k] = o.y
					lvs[k] = o.z
					sand = o.w
				var dd: float = Vector2(xs[i] - clampf(xs[i], 0.0, size.x), zs[j] - clampf(zs[j], 0.0, size.y)).length()
				if dd > HAZE_END + 20.0:
					# Lost in the haze: the color does not show.
					cs[k] = _c["grass_wild"]
					continue
				if wts[k] > 0.98:
					# Sea floor.
					cs[k] = _c["sand"]
					continue
				var col: Color = wild_color(xs[i] / World.TILE, zs[j] / World.TILE)
				if _ground_set == "dry":
					col = col.lerp(_c["soil"], smoothstep(20.0, 160.0, dd) * 0.6)
				# Sand or bare ground at the edge runs on a few tiles, then the
				# park's plain land outside takes over, whatever is painted
				# at the edge (a painted crag never drags a smear behind it).
				if dd < 40.0:
					# The window widens quickly and the paint fades early, so it
					# never runs out as straight strips or hard shapes at corners.
					var pt: Vector3 = _edge_at(xs[i], zs[j], 1.0 + dd / World.TILE * 0.35, true)
					var keep: float = 1.0 - smoothstep(3.0, 24.0, dd + _noise2(xs[i] * 0.02, zs[j] * 0.02) * 8.0)
					col = col.lerp(_c["sand"], pt.x * keep)
					col = col.lerp(_c["dirt"], pt.y * keep * 0.8)
					col = col.lerp(_c["rock"], pt.z * keep * 0.6)
				col = col.lerp(_c["sand"], maxf(sand, wts[k]))
				col.a = 1.0
				cs[k] = col
	# Normals from the grid, for points outside the map only.
	var ns: PackedVector3Array = PackedVector3Array()
	ns.resize(nx * nz)
	for j: int in nz:
		var jl: int = maxi(j - 1, 0)
		var jh: int = mini(j + 1, nz - 1)
		var inside_z: bool = zs[j] > 0.01 and zs[j] < size.y - 0.01
		for i: int in nx:
			if inside_z and xs[i] > 0.01 and xs[i] < size.x - 0.01:
				continue
			var il: int = maxi(i - 1, 0)
			var ih: int = mini(i + 1, nx - 1)
			var dx: float = (hs[j * nx + ih] - hs[j * nx + il]) / maxf(xs[ih] - xs[il], 0.01)
			var dz: float = (hs[jh * nx + i] - hs[jl * nx + i]) / maxf(zs[jh] - zs[jl], 0.01)
			ns[j * nx + i] = Vector3(-dx, 1.0, -dz).normalized()
	# Shared vertices, one per grid point, and an index list per cell, for the
	# land and for the water over it.
	var verts: PackedVector3Array = PackedVector3Array()
	var wv: PackedVector3Array = PackedVector3Array()
	var wc: PackedColorArray = PackedColorArray()
	var wn: PackedVector3Array = PackedVector3Array()
	verts.resize(nx * nz)
	wv.resize(nx * nz)
	wc.resize(nx * nz)
	wn.resize(nx * nz)
	wn.fill(Vector3.UP)
	for j: int in nz:
		for i: int in nx:
			var k: int = j * nx + i
			verts[k] = Vector3(xs[i], hs[k], zs[j])
			wv[k] = Vector3(xs[i], lvs[k] - 0.15, zs[j])
			# Water depth in alpha, for the water shader: foam at the shore.
			wc[k] = Color(1, 1, 1, clampf((lvs[k] - hs[k]) / 3.0, 0.0, 1.0))
	var idx: PackedInt32Array = PackedInt32Array()
	var widx: PackedInt32Array = PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	widx.resize((nx - 1) * (nz - 1) * 6)
	var n_idx: int = 0
	var n_widx: int = 0
	for j: int in nz - 1:
		var row_in: bool = zs[j] >= -0.01 and zs[j + 1] <= size.y + 0.01
		for i: int in nx - 1:
			# Skip cells inside the map.
			if row_in and xs[i] >= -0.01 and xs[i + 1] <= size.x + 0.01:
				continue
			var k0: int = j * nx + i
			var k1: int = k0 + 1
			var k2: int = k0 + nx + 1
			var k3: int = k0 + nx
			idx[n_idx] = k0
			idx[n_idx + 1] = k1
			idx[n_idx + 2] = k2
			idx[n_idx + 3] = k0
			idx[n_idx + 4] = k2
			idx[n_idx + 5] = k3
			n_idx += 6
			if maxf(maxf(wts[k0], wts[k1]), maxf(wts[k2], wts[k3])) > 0.02:
				widx[n_widx] = k0
				widx[n_widx + 1] = k1
				widx[n_widx + 2] = k2
				widx[n_widx + 3] = k0
				widx[n_widx + 4] = k2
				widx[n_widx + 5] = k3
				n_widx += 6
	idx.resize(n_idx)
	widx.resize(n_widx)
	return [verts, ns, cs, idx, wv, wn, wc, widx]


## Puts up the meadow from _meadow_arrays(): its land, the water over it and
## the buoys, and starts its trees (over the next frames with defer_trees).
func _meadow_nodes(a: Array, defer_trees: bool) -> void:
	if _meadow != null:
		# Out of the tree first, so the new one keeps the name.
		remove_child(_meadow)
		_meadow.queue_free()
	_trees_rng = null
	_meadow = Node3D.new()
	_meadow.name = "Meadow"
	add_child(_meadow)
	var mi: MeshInstance3D = _add(_meadow, _indexed_mesh(a[0], a[1], a[2], a[3]), ModelStyle.shared("ground"), "Ground")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not (a[7] as PackedInt32Array).is_empty():
		var sea: MeshInstance3D = _add(_meadow, _indexed_mesh(a[4], a[5], a[6], a[7]), ModelStyle.shared("water"), "Sea")
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_buoys()
	_trees_begin()
	if not defer_trees:
		_trees_step(1.0e9)


## A row of small buoys just outside the map edge wherever the edge is
## water, so the edge stays clear while building.
func _build_buoys() -> void:
	var list: Array[Transform3D] = []
	var out: float = 0.6
	for side: int in 4:
		var n: int = world.width if side % 2 == 0 else world.height
		for i: int in range(0, n, 2):
			var wet: float = _side_wet[side][i + 1] - _side_wet[side][i]
			if wet < 0.5:
				continue
			var level: float = _side_lvl[side][i + 1] - _side_lvl[side][i]
			var along: float = (float(i) + 0.5) * World.TILE
			var p: Vector3
			match side:
				0:
					p = Vector3(along, 0.0, -out)
				1:
					p = Vector3(world.width * World.TILE + out, 0.0, along)
				2:
					p = Vector3(along, 0.0, world.height * World.TILE + out)
				_:
					p = Vector3(-out, 0.0, along)
			p.y = level - 0.2
			list.append(Transform3D(Basis(Vector3.UP, float(i) * 0.7), p))
	if list.is_empty():
		return
	var kit: MeshKit = MeshKit.new()
	kit.sphere(Vector3(0, 0.15, 0), 0.5, ModelStyle.gloss(_c["white"]), 8, 5, true, Vector3(1.0, 0.7, 1.0))
	kit.cylinder(Vector3(0, 0.3, 0), Vector3(0, 0.95, 0), 0.26, 0.14, 6, ModelStyle.gloss(Color("#E8473B").srgb_to_linear()), true)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = kit.build()
	mm.instance_count = list.size()
	for i: int in list.size():
		mm.set_instance_transform(i, list[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Buoys"
	mmi.multimesh = mm
	mmi.material_override = style.material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meadow.add_child(mmi)


## Mean height of the map's border corners.
func _border_average() -> float:
	var sum: float = 0.0
	var count: int = 0
	for x: int in world.width + 1:
		sum += world.corner(x, 0) + world.corner(x, world.height)
		count += 2
	for y: int in world.height + 1:
		sum += world.corner(0, y) + world.corner(world.width, y)
		count += 2
	return sum / maxf(float(count), 1.0)


func _meadow_normal(x: float, z: float) -> Vector3:
	var e: float = 2.0
	var dx: float = _meadow_height(x + e, z) - _meadow_height(x - e, z)
	var dz: float = _meadow_height(x, z + e) - _meadow_height(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


## Clumps of round trees and pines out on the meadow. They are split by map
## side (north, east, south, west), so the camera can skip the sides it does
## not see, and by distance: trees near the map cast shadows and use the full
## mesh, the ones out in the haze use a light mesh and cast none. Placed a
## row at a time by _trees_step(), so loading does not wait for them.
func _trees_begin() -> void:
	# 16 groups: side * 4 + (far ? 2 : 0) + (pine ? 1 : 0).
	_trees_lists = []
	_trees_cols = []
	for g: int in 16:
		_trees_lists.append([])
		_trees_cols.append(PackedColorArray())
	_trees_rng = RandomNumberGenerator.new()
	_trees_rng.seed = 4242
	_trees_z = -TREES_REACH


## Places tree rows for up to ms milliseconds; makes the layers when done.
func _trees_step(ms: float) -> void:
	if _trees_rng == null:
		return
	var start: int = Time.get_ticks_usec()
	var size: Vector2 = Vector2(world.width, world.height) * World.TILE
	var step: float = 13.0
	var reach: float = TREES_REACH
	var rng: RandomNumberGenerator = _trees_rng
	while _trees_z < size.y + reach:
		var z: float = _trees_z
		var x: float = -reach
		while x < size.x + reach:
			var px: float = x + rng.randf_range(-4.0, 4.0)
			var pz: float = z + rng.randf_range(-4.0, 4.0)
			var cx: float = clampf(px, 0.0, size.x)
			var cz: float = clampf(pz, 0.0, size.y)
			var d: float = Vector2(px - cx, pz - cz).length()
			var clump: float = _noise2(px * 0.022 + 3.0, pz * 0.022 + 9.0)
			var keep: bool = d > 20.0 and clump > 0.3 + (1.0 - _gn_of("trees")) * 0.45 - minf(d, 200.0) * 0.0005
			var r: float = rng.randf()
			var o: Vector4 = Vector4.ZERO
			if keep:
				# No trees in the water or on the beach.
				o = _outside(px, pz)
				keep = o.y < 0.02 and o.w < 0.35
			if keep:
				var s: float = rng.randf_range(0.8, 1.35) * (1.0 + clump * 0.3)
				var y: float = o.x
				var xf: Transform3D = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(px, y - 0.1, pz))
				var tint: float = rng.randf_range(0.88, 1.08)
				var side: int = 0
				if pz > size.y:
					side = 2
				elif px < 0.0 and pz >= 0.0:
					side = 3
				elif px > size.x and pz >= 0.0:
					side = 1
				var g: int = side * 4 + (2 if d > TREES_NEAR else 0) + (1 if r < _gn_of("pines") else 0)
				_trees_lists[g].append(xf)
				_trees_cols[g].append(Color(tint, tint, tint, 1.0))
			x += step
		_trees_z += step
		if float(Time.get_ticks_usec() - start) / 1000.0 >= ms:
			return
	var meshes: Array[ArrayMesh] = [_round_tree_mesh(false), _pine_mesh(false), _round_tree_mesh(true), _pine_mesh(true)]
	var names: PackedStringArray = PackedStringArray(["North", "East", "South", "West"])
	var total: int = 0
	for g: int in 16:
		var kind: int = g % 4
		@warning_ignore("integer_division")
		var label: String = "%s%s%s" % [names[g / 4], "Far" if kind >= 2 else "", "Pines" if kind % 2 == 1 else "Trees"]
		_tree_layer(label, meshes[kind], _trees_lists[g], _trees_cols[g], kind < 2, kind % 2 == 1)
		total += _trees_lists[g].size()
	_trees_rng = null
	_trees_lists = []
	_trees_cols = []
	print_verbose("TerrainView meadow trees: %d" % total)


func _tree_layer(label: String, mesh: ArrayMesh, list: Array, cols: PackedColorArray, shadows: bool, evergreen: bool) -> void:
	if list.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i: int in list.size():
		mm.set_instance_transform(i, list[i] as Transform3D)
		mm.set_instance_color(i, cols[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	mmi.material_override = ModelStyle.shared("evergreen" if evergreen else "foliage")
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_meadow.add_child(mmi)


func _round_tree_mesh(light: bool) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	if light:
		kit.cylinder(Vector3.ZERO, Vector3(0, 2.4, 0), 0.32, 0.22, 3, _c["trunk"], false)
		kit.sphere(Vector3(0, 3.7, 0), 2.1, _c["leaf_a"], 5, 3, true, Vector3(1.0, 0.9, 1.0))
		kit.sphere(Vector3(0.75, 4.6, -0.55), 1.3, _c["leaf_b"].lerp(_c["leaf_d"], 0.5), 4, 2, true)
		return kit.build()
	kit.cylinder(Vector3.ZERO, Vector3(0, 2.2, 0), 0.32, 0.22, 5, _c["trunk"], false)
	# Three greens: a deep body, a fresher lump and a light top on the sun
	# side (the sun stands to +x, -z).
	kit.sphere(Vector3(0, 3.6, 0), 2.0, _c["leaf_a"], 7, 4, true, Vector3(1.0, 0.9, 1.0))
	kit.sphere(Vector3(-0.9, 4.2, 0.6), 1.25, _c["leaf_b"], 6, 3, true)
	kit.sphere(Vector3(0.75, 4.6, -0.55), 1.3, _c["leaf_d"], 6, 3, true)
	return kit.build()


func _pine_mesh(light: bool) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var sides: int = 5 if light else 7
	kit.cylinder(Vector3.ZERO, Vector3(0, 1.4, 0), 0.3, 0.22, 3 if light else 5, _c["trunk"], false)
	kit.cylinder(Vector3(0, 1.2, 0), Vector3(0, 4.2, 0), 2.0, 0.6, sides, _c["leaf_c"], true)
	kit.cylinder(Vector3(0, 3.4, 0), Vector3(0, 6.6, 0), 1.5, 0.0, sides, _c["leaf_a"], true)
	return kit.build()
