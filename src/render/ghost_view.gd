# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Ghost previews for tools (UX 4.7 to 4.9). An ok ghost is see through in
## its own colors, with a solid tile outline and a check mark. A refused ghost
## is red with bold hatching, a crossed tile outline and a crossed circle. The
## pattern and the mark carry the meaning, not only the color. Ghosts draw over
## everything so built track never hides them.

const ModelCache = preload("res://src/render/model_cache.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const TrackView = preload("res://src/render/track_view.gd")
const PathView = preload("res://src/render/path_view.gd")
const GateMesh = preload("res://src/render/gate_mesh.gd")
const SceneryViewScript = preload("res://src/render/scenery_view.gd")
const RoofShapes = preload("res://src/render/roof_shapes.gd")
const RideViewScript = preload("res://src/render/ride_view.gd")
## How long a model that was building takes to pop in, seconds.
const POP_S: float = 0.3
const Looks = preload("res://src/models/trains/registry.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrackFar = preload("res://src/models/trains/track_far.gd")
## Built track ghosts kept (_track_layers), so turning back is at once.
const TRACK_KEEP: int = 4
## While a track ghost of the same pieces is on show and moving along (a
## drag), a build for the ground at the new place starts only once the ghost
## has stood this long: each build copies every piece on the main thread
## (4 to 7 ms for a big coaster), and most places of a drag are passed by.
const TRACK_SETTLE_MS: int = 120
## Tiles of ground copied round a track ghost for its supports, past
## TrackLooks.REACH.
const GROUND_MARGIN: int = 3
## A corner off the map in the ground signature (_ground_sig()).
const OFF_MAP: int = -2147483647
## Frames the warm up stays drawn.
const WARM_FRAMES: int = 3
const GHOST_TRACK_SHADER: Shader = preload("res://shaders/ghost_track.gdshader")
const GHOST_HALO_SHADER: Shader = preload("res://shaders/ghost_halo.gdshader")
## The track ghost's halo, dp wide.
const HALO_DP: float = 1.25
## Ghost layers kept for reuse.
const CACHE_MAX: int = 48
## Ghost meshes and hidden MultiMesh sets kept for reuse beyond those shown.
const KEEP_MESHES: int = 16
const KEEP_SETS: int = 16

var park: Park
var style: ModelStyle
var models: ModelCache
var track_view: TrackView
var path_view: PathView
var _target: Node3D
var _cache: Dictionary[String, Node3D] = {}
var _order: PackedStringArray = PackedStringArray()
var _active: Array[Node3D] = []
var _overlay: StandardMaterial3D
## Many pieces at once (show_edges(), show_roofs()): one kept MultiMesh per
## model, params and ok, and one each for the check and cross marks, so a
## drag that adds a piece only moves instances. The ghost meshes are kept
## per model and params.
var _sets: Dictionary[String, MultiMeshInstance3D] = {}
var _ghost_meshes: Dictionary[String, ArrayMesh] = {}
var _ghost_tops: Dictionary[String, float] = {}
## Least recently used first, so trying many catalog items keeps only the
## last few meshes and sets (what is shown now is never dropped).
var _mesh_order: PackedStringArray = PackedStringArray()
var _set_order: PackedStringArray = PackedStringArray()
var _mark_mat: StandardMaterial3D
## The height and depth labels' font, made once: a new FontVariation for
## every step of a drag drew its glyphs again, 14 to 19 ms a step
## (finger_move, 2026-12-31).
static var _label_font_v: FontVariation = null
## The track ghost's body and halo (shaders/ghost_track.gdshader,
## ghost_halo.gdshader), ok and refused.
var _track_mats: Dictionary[bool, ShaderMaterial] = {}
## True while the track ghost is drawn faint (set_faint()).
var _faint: bool = false
## The track ghost asked for last: {key, segs, ok, def, level, origin}, and
## the clear() count when it was asked. Empty when none, or once a clear()
## came after it and a frame went by (the tool closed).
var _track_want: Dictionary = {}
var _track_want_gen: int = 0
## When the asked track ghost last changed its key (TRACK_SETTLE_MS).
var _track_want_ms: int = 0
## Counts clear() calls.
var _clear_gen: int = 0
## Built track ghosts by key (look, zoom level, shape), the last TRACK_KEEP,
## each with its own origin; the one that is up; and the marks of the wanted
## ghost (end mark, height line, tile marks) with what they were drawn for.
var _track_layers: Dictionary[String, Node3D] = {}
var _track_order: PackedStringArray = PackedStringArray()
var _track_up: Node3D = null
var _track_marks: Node3D = null
var _marks_key: String = ""
## The asked ghost's tile marks: drawn on a worker (_marks_job), for the
## marks key in _tiles_key and the place _tiles_origin. Until the asked ones
## are drawn, the last ones show, moved along when only the place changed.
var _tiles_mi: MeshInstance3D = null
var _tiles_key: String = ""
var _tiles_shape: String = ""
var _tiles_origin: Vector3 = Vector3.ZERO
var _tiles_want: Dictionary = {}
var _marks_job: _MarksJob = null
var _tiles_mat: StandardMaterial3D = null
## The warm up drawn after setup (_warm_up()), and its frames left.
var _warm: Node3D = null
var _warm_frames: int = 0
## The track ghost build on a worker, or null.
var _track_job: _TrackJob = null
## How many track ghosts were built (for checks).
var track_builds: int = 0
## True builds a track ghost at once, on the main thread (for tests).
var wait_for_tracks: bool = false
## How many model ghost meshes were built (for checks).
var model_builds: int = 0
## The last show_model() of a model still building (ModelCache.request()) or
## whose see through mesh is still being made: [model id, params, xf, ok,
## paint]. A stand-in shape shows meanwhile (_standin), so picking a ride
## never stops a frame; the model pops in when it is ready.
var _waiting: Array = []
var _standin: Node3D = null
## Ride and stall sizes by model id, for the stand-in (zero for other
## models, which are small and build at once).
var _sizes: Dictionary[String, Vector3] = {}
## True builds a ride's model at once, as before the stand-in (for tests
## that count layers).
var wait_for_models: bool = false


## A model's see through mesh made on a worker thread.
class _FlatJob:
	extends RefCounted
	var model: ModelResult
	var flat: Callable
	## The model's triangle lists, read on the main thread when the job
	## starts (RideView.merge_input()): the worker reads no mesh.
	var input: Array = []
	var mesh: ArrayMesh
	var task: int = -1

	func run() -> void:
		mesh = (flat.call(model, input) as MeshKit).build(false)


var _flat_jobs: Dictionary[String, _FlatJob] = {}


## The ground a track ghost's supports stand on, for a worker: the corner
## heights and what stands on the tiles round the track, copied on the main
## thread, so the worker reads nothing the park changes.
class _GroundCopy:
	extends World
	var els: Dictionary[Vector2i, Array] = {}

	func elements_at(tile: Vector2i) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		out.assign(els.get(tile, []))
		return out


## A track ghost built on a worker from copies made on the main thread: the
## track (the bold track of the zoom level where the look has one) and its
## chevrons in the ok and the refused color. Reads only its own fields.
class _TrackJob:
	extends RefCounted
	var key: String = ""
	## The key without the ground (look, level and shape).
	var base: String = ""
	var segs: Array[TrackSegment] = []
	var level: int = 0
	var bold: bool = false
	var origin: Vector3 = Vector3.ZERO
	var look: Dictionary = {}
	var cream: Color = Color.WHITE
	var ink: Color = Color.BLACK
	var world: World
	var task: int = -1
	var mesh: ArrayMesh
	var chev_ok: ArrayMesh
	var chev_bad: ArrayMesh

	func run() -> void:
		var solid: MeshKit = MeshKit.new()
		var plain: MeshKit = MeshKit.new()
		for seg: TrackSegment in segs:
			if bold and seg.flags & TrackSegment.FLAG_STATION == 0:
				solid.append_kit(TrackFar.build(seg, look, world, level))
				continue
			var parts: Array = TrackLooks.build_segment(seg, look, world)
			solid.append_kit(parts[0] as MeshKit)
			plain.append_kit(parts[1] as MeshKit)
		solid.append_kit(plain)
		mesh = solid.build(false)
		chev_ok = _Chevrons.build(segs, cream)
		chev_bad = _Chevrons.build(segs, ink)


## Tile outlines on the ground: a solid frame for an ok tile, a dashed frame
## and a cross for a refused one. Reads only the world's corner heights.
class _TileMarks:
	static func build(tiles: Array[Vector2i], ok: bool, cream: Color, red: Color, ink: Color, w: World) -> MeshKit:
		var kit: MeshKit = MeshKit.new()
		var col: Color = cream if ok else red
		for t: Vector2i in tiles:
			var c: Array[Vector3] = []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				c.append(Vector3((t.x + k.x) * World.TILE, float(w.corner(t.x + k.x, t.y + k.y)) + 0.08, (t.y + k.y) * World.TILE))
			var center: Vector3 = (c[0] + c[1] + c[2] + c[3]) * 0.25
			for i: int in 4:
				var a: Vector3 = c[i]
				var b: Vector3 = c[(i + 1) % 4]
				var ai: Vector3 = a.lerp(center, 0.08)
				var bi: Vector3 = b.lerp(center, 0.08)
				if ok:
					kit.quad_flat(a, b, bi, ai, col, Vector3.UP)
				else:
					# Dashed frame for a refused tile.
					for s: int in 4:
						var f0: float = float(s) / 4.0
						var f1: float = f0 + 0.15
						kit.quad_flat(a.lerp(b, f0), a.lerp(b, f1), ai.lerp(bi, f1), ai.lerp(bi, f0), col, Vector3.UP)
			if not ok:
				for pair: Array in [[0, 2], [1, 3]]:
					var a: Vector3 = c[int(pair[0])].lerp(center, 0.15)
					var b: Vector3 = c[int(pair[1])].lerp(center, 0.15)
					var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * 0.15
					kit.quad_flat(a - side, b - side, b + side, a + side, ink, Vector3.UP)
		return kit


## A track ghost's tile marks built on a worker, from a copy of the corner
## heights.
class _MarksJob:
	extends RefCounted
	var key: String = ""
	var tiles: Array[Vector2i] = []
	var ok: bool = true
	var cream: Color = Color.WHITE
	var red: Color = Color.RED
	var ink: Color = Color.BLACK
	var world: World
	var task: int = -1
	var mesh: ArrayMesh

	func run() -> void:
		mesh = _TileMarks.build(tiles, ok, cream, red, ink, world).build(false)


## Chevrons along a track ghost, pointing the way trains run.
class _Chevrons:
	static func build(segs: Array[TrackSegment], col: Color) -> ArrayMesh:
		var kit: MeshKit = MeshKit.new()
		for seg: TrackSegment in segs:
			var count: int = maxi(1, int(seg.length / 2.5))
			for k: int in count:
				var f: Transform3D = seg.frame_at((float(k) + 0.5) * seg.length / float(count))
				var tip: Vector3 = f * Vector3(0, 0.12, -0.35)
				var l: Vector3 = f * Vector3(-0.32, 0.12, 0.15)
				var r: Vector3 = f * Vector3(0.32, 0.12, 0.15)
				var m: Vector3 = f * Vector3(0, 0.12, -0.05)
				kit.tri_flat(tip, l, m, col, f.basis.y)
				kit.tri_flat(tip, m, r, col, f.basis.y)
		return kit.build(false)


func setup(shown: Park, used_style: ModelStyle, cache: ModelCache, tracks: TrackView, paths: PathView) -> void:
	park = shown
	style = used_style
	models = cache
	track_view = tracks
	path_view = paths
	_target = self
	forget()
	_warm_up()


## Draws the track ghost's materials, the tile marks, both end marks and a
## height label once, too small to see, in front of the camera for a few
## frames, so their shaders and the label's glyphs are ready before the
## first ghost (about 60 ms here the first time otherwise). Not without a
## screen.
func _warm_up() -> void:
	if _warm != null and is_instance_valid(_warm):
		_warm.queue_free()
	_warm = null
	# Nothing compiles without a screen (headless runs and tests).
	if DisplayServer.get_name() == "headless":
		return
	_warm = Node3D.new()
	_warm.name = "Warm"
	add_child(_warm)
	var kit: MeshKit = MeshKit.new()
	kit.tri_flat(Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 0, 1), Color.WHITE, Vector3.UP)
	var mesh: ArrayMesh = kit.build(false)
	# ModelStyle.faint(): the ride being moved (ParkView.set_ride_faint()).
	# _overlay_material(): the depth line's, made and compiled the first time
	# a ghost's end went under the ground, 13 to 25 ms in one drag frame.
	for mat: Material in [_track_material(true), _track_material(false), _tiles_material(), ModelStyle.faint(), _overlay_material()]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_warm.add_child(mi)
	_mark(_warm, Vector3.ZERO, true)
	_mark(_warm, Vector3.ZERO, false)
	var keep: Node3D = _target
	_target = _warm
	_height_line(Vector3(0, 30, 0))
	_target = keep
	# Every glyph the height and depth labels can show: each new one was
	# drawn the first time it came up, 15 to 17 ms in one drag frame.
	for child: Node in _warm.get_children():
		if child is Label3D:
			(child as Label3D).text = "-0123456789 m below ground"
	_warm.scale = Vector3.ONE * 0.001
	_warm_frames = WARM_FRAMES
	set_process(true)


## Moves the warm up in front of the camera; drops it after WARM_FRAMES.
func _warm_tick() -> void:
	if _warm == null:
		return
	_warm_frames -= 1
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if _warm_frames <= 0 or not is_instance_valid(_warm):
		if is_instance_valid(_warm):
			_warm.queue_free()
		_warm = null
		return
	if cam != null:
		_warm.global_position = cam.global_position - cam.global_basis.z * 2.0


## Hides every ghost layer. The built layers stay cached, so a tool that
## clears and shows the same thing every frame while dragging costs nothing.
func clear() -> void:
	_clear_gen += 1
	for node: Node3D in _active:
		if is_instance_valid(node):
			node.visible = false
	_active.clear()


## True when the ghost of this model shows the real model (not the stand-in
## shape while the model builds).
func model_ready(model_id: String, params: Dictionary) -> bool:
	return _ghost_meshes.has("mm|%s|%s" % [model_id, JSON.stringify(params, "", true)])


## Drops the cache, for a new park.
func forget() -> void:
	clear()
	_drop_track_job()
	for key: String in _track_layers:
		if is_instance_valid(_track_layers[key]):
			_track_layers[key].queue_free()
	_track_layers.clear()
	_track_order = PackedStringArray()
	_track_up = null
	if _track_marks != null and is_instance_valid(_track_marks):
		_track_marks.queue_free()
	_track_marks = null
	_marks_key = ""
	if _tiles_mi != null and is_instance_valid(_tiles_mi):
		_tiles_mi.queue_free()
	_tiles_mi = null
	_tiles_key = ""
	_tiles_shape = ""
	for key: String in _cache:
		_cache[key].queue_free()
	_cache.clear()
	_order = PackedStringArray()
	for key: String in _sets:
		_sets[key].queue_free()
	_sets.clear()
	_ghost_meshes.clear()
	_ghost_tops.clear()
	_sizes.clear()
	_waiting = []
	_standin = null
	_mesh_order = PackedStringArray()
	_set_order = PackedStringArray()


## A row of walls, fences or hedges on tile edges at once, for a drag
## (DESIGN 18.1a). pieces: one Dictionary per piece, {"def": scenery id,
## "tile": Vector2i, "edge": 0 north to 3 west, "level": 0 to 3, "face": 0 or 1
## (optional, 0: a face piece, FEATURES F26, hangs on that side of the wall), "ok": bool
## (optional, else ok)}; the piece faces "tile", as in
## WorldArea.scenery_place_edge. Each follows its edge's slope like the built
## piece (SceneryView.edge_transform()). A refused piece is red with bold
## hatching and a crossed circle over it; an ok row has one check mark over
## its last piece. Cheap to call on every finger move: nothing is built
## again when the pieces only change in number or place.
##
## paint: the player's colors for every piece (four PaintPalette indices,
## -1 the own color); empty for the model's own colors.
func show_edges(pieces: Array, ok: bool, paint: PackedInt32Array = PackedInt32Array()) -> void:
	var items: Array = []
	for p: Variant in pieces:
		if not p is Dictionary:
			continue
		var d: Dictionary = p
		if not (d.get("def") is String and d.get("tile") is Vector2i):
			continue
		var edge: int = int(d.get("edge", 0))
		var level: int = int(d.get("level", 0))
		if edge < 0 or edge > 3 or level < 0 or level >= World.EDGE_LEVELS:
			continue
		var xf: Transform3D = SceneryViewScript.edge_transform(park.world, d["tile"], edge, level, int(d.get("face", 0)))
		items.append([str(d["def"]), {}, xf, bool(d.get("ok", ok))])
	_show_many(items, "e|", ModelStyle.paint_code(paint))


## Roofs over a rectangle at once (DESIGN 18.1b). pieces: one Dictionary per
## roof, {"def": scenery id, "tile": Vector2i, "y": height of the model's
## origin in meters (its eave is 3 m above it), "rot": quarter turns
## (optional, 0), "posts": bool (optional, true; false for a roof on walls),
## "ok": bool (optional, else ok)}. Marked and kept like show_edges(), and
## painted the same way.
func show_roofs(pieces: Array, ok: bool, paint: PackedInt32Array = PackedInt32Array()) -> void:
	var items: Array = []
	for p: Variant in pieces:
		if not p is Dictionary:
			continue
		var d: Dictionary = p
		if not (d.get("def") is String and d.get("tile") is Vector2i):
			continue
		var t: Vector2i = d["tile"]
		var at: Vector3 = Vector3((float(t.x) + 0.5) * World.TILE, float(d.get("y", 0.0)), (float(t.y) + 0.5) * World.TILE)
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, SceneryViewScript.rot_yaw(int(d.get("rot", 0)))), at)
		var extra: Dictionary = {}
		if not bool(d.get("posts", true)):
			extra["posts"] = false
		items.append([str(d["def"]), extra, xf, bool(d.get("ok", ok))])
	_join_roofs(items)
	_show_many(items, "r|", ModelStyle.paint_code(paint))


## Dragged roofs on walls of one kind at one height show joined, as they
## will be drawn once built (RoofShapes): each piece takes its tile's shape,
## and the house's chimney or flag shows too. Only the dragged pieces join
## each other here.
func _join_roofs(items: Array) -> void:
	var groups: Dictionary = {}
	for i: int in items.size():
		var it: Array = items[i]
		if not (it[1] as Dictionary).has("posts"):
			continue
		var def: SceneryDef = park.defs.scenery_item(str(it[0])) if park != null and park.defs != null else null
		if def == null or RoofShapes.RoofJoin.family(def.model).is_empty():
			continue
		var y: float = (it[2] as Transform3D).origin.y
		var gk: String = "%s|%.2f" % [str(it[0]), y]
		if not groups.has(gk):
			groups[gk] = [def.model, []]
		(groups[gk][1] as Array).append(i)
	for gk: String in groups:
		var list: Array = groups[gk][1]
		if list.size() < 2:
			continue
		var model: String = groups[gk][0]
		var tiles: Array[Vector2i] = []
		var at: Dictionary = {}
		for i: int in list:
			var o: Vector3 = ((items[i] as Array)[2] as Transform3D).origin
			var t: Vector2i = Vector2i(floori(o.x / World.TILE), floori(o.z / World.TILE))
			if at.has(t):
				continue
			at[t] = i
			tiles.append(t)
		tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		var first: Array = items[at[tiles[0]]]
		var hint: int = posmod(roundi((first[2] as Transform3D).basis.get_euler().y / (PI * 0.5)), 4)
		var shape: Dictionary = RoofShapes.shape_region(model, tiles, hint)
		var per: Dictionary = shape["tiles"]
		var base_y: float = (first[2] as Transform3D).origin.y
		for t: Vector2i in tiles:
			var it: Array = items[at[t]]
			var a: Array = per[t]
			(it[1] as Dictionary)["join"] = str(a[0])
			var o: Vector3 = (it[2] as Transform3D).origin + Vector3(0.0, float(a[2]), 0.0)
			it[2] = Transform3D(Basis(Vector3.UP, SceneryViewScript.rot_yaw(int(a[1]))), o)
		var def_id: String = str(first[0])
		var ok_all: bool = bool(first[3])
		for d: Array in shape["decos"]:
			var p3: Vector3 = d[1]
			var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(d[2])).scaled(Vector3.ONE * float(d[3])), Vector3(p3.x, base_y + 3.0 + p3.y, p3.z))
			items.append([def_id, {"posts": false, "join": str(d[0])}, xf, ok_all])


## items: [def id, params to add, transform, ok] each. family keeps rows
## and roofs apart, so both may show at once.
func _show_many(items: Array, family: String, code: float = 0.0) -> void:
	var groups: Dictionary[String, Array] = {}
	var order: PackedStringArray = PackedStringArray()
	var crosses: Array[Transform3D] = []
	var checks: Array[Transform3D] = []
	var last_ok: Transform3D = Transform3D.IDENTITY
	var any_ok: bool = false
	for it: Array in items:
		var def: SceneryDef = park.defs.scenery_item(str(it[0]))
		if def == null or def.model.is_empty():
			continue
		var params: Dictionary = def.model_params
		var extra: Dictionary = it[1]
		if not extra.is_empty():
			params = params.duplicate()
			params.merge(extra, true)
		var piece_ok: bool = it[3]
		var mkey: String = def.model + "|" + JSON.stringify(params, "", true)
		var key: String = mkey + "|" + str(piece_ok)
		if not groups.has(key):
			groups[key] = [def.model, params, piece_ok, [], mkey]
			order.append(key)
		var xf: Transform3D = it[2]
		(groups[key][3] as Array).append(xf)
		var top: float = _ghost_top(mkey, def.model, params)
		var over: Transform3D = Transform3D(Basis.IDENTITY, xf.origin + Vector3(0.0, top + 1.2, 0.0))
		if piece_ok:
			last_ok = over
			any_ok = true
		else:
			crosses.append(over)
	if any_ok and crosses.is_empty():
		checks.append(last_ok)
	var used: Dictionary[String, bool] = {}
	for key: String in order:
		var g: Array = groups[key]
		var mesh: ArrayMesh = _ghost_mesh(str(g[4]), str(g[0]), g[1])
		_fill_set(family + "g|" + key, mesh, ModelStyle.shared("ghost_ok" if bool(g[2]) else "ghost_bad"), g[3])
		_paint_node(_sets[family + "g|" + key], code, str(g[0]), g[1])
		used[family + "g|" + key] = true
	for k: String in ["mark|bad", "mark|ok"]:
		if not _ghost_meshes.has(k):
			_ghost_meshes[k] = _mark_mesh(k == "mark|ok")
	_fill_set(family + "mark|bad", _ghost_meshes["mark|bad"], _mark_material(), crosses)
	_fill_set(family + "mark|ok", _ghost_meshes["mark|ok"], _mark_material(), checks)
	used[family + "mark|bad"] = true
	used[family + "mark|ok"] = true
	for key: String in _sets:
		if key.begins_with(family) and not used.has(key) and _sets[key].visible:
			_sets[key].visible = false
			_active.erase(_sets[key])
	var shown: Dictionary[String, bool] = {}
	for key: String in order:
		shown[str(groups[key][4])] = true
	_trim(shown)


## Drops the least recently used ghost meshes (keeping those in shown) and
## frees the oldest hidden sets, past the KEEP limits.
func _trim(shown: Dictionary[String, bool]) -> void:
	var guard: int = _mesh_order.size()
	while _mesh_order.size() > KEEP_MESHES and guard > 0:
		guard -= 1
		var old: String = _mesh_order[0]
		_mesh_order.remove_at(0)
		if shown.has(old):
			_mesh_order.append(old)
			continue
		_ghost_meshes.erase(old)
		_ghost_tops.erase(old)
	var hidden: int = 0
	for key: String in _set_order:
		if not _sets[key].visible:
			hidden += 1
	var i: int = 0
	while hidden > KEEP_SETS and i < _set_order.size():
		var key: String = _set_order[i]
		var node: MultiMeshInstance3D = _sets[key]
		if node.visible:
			i += 1
			continue
		_set_order.remove_at(i)
		_sets.erase(key)
		_active.erase(node)
		node.queue_free()
		hidden -= 1


func _used_mesh(mkey: String) -> void:
	var at: int = _mesh_order.find(mkey)
	if at >= 0:
		_mesh_order.remove_at(at)
	_mesh_order.append(mkey)


## Puts these transforms into the kept MultiMesh of a key, growing it only
## when it is too small. An empty list hides it.
func _fill_set(key: String, mesh: ArrayMesh, mat: Material, xfs: Array) -> void:
	var node: MultiMeshInstance3D = _sets.get(key, null)
	if xfs.is_empty():
		if node != null and node.visible:
			node.visible = false
			_active.erase(node)
		return
	if node == null:
		node = MultiMeshInstance3D.new()
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		node.multimesh = mm
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_sets[key] = node
	var at: int = _set_order.find(key)
	if at >= 0:
		_set_order.remove_at(at)
	_set_order.append(key)
	var m: MultiMesh = node.multimesh
	if m.instance_count < xfs.size():
		m.instance_count = maxi(16, nearest_po2(xfs.size()))
	for i: int in xfs.size():
		m.set_instance_transform(i, xfs[i])
	m.visible_instance_count = xfs.size()
	# The pieces are spread over the row: the box covers all of them.
	var box: AABB = AABB((xfs[0] as Transform3D).origin, Vector3.ZERO)
	for xf: Transform3D in xfs:
		box = box.expand(xf.origin)
	node.custom_aabb = AABB(box.position - Vector3(6, 6, 6), box.size + Vector3(12, 12, 12))
	if not node.visible:
		node.visible = true
	if not _active.has(node):
		_active.append(node)


## The see through ghost mesh of a model, in one piece, kept.
func _ghost_mesh(mkey: String, model_id: String, params: Dictionary) -> ArrayMesh:
	_used_mesh(mkey)
	if _ghost_meshes.has(mkey):
		return _ghost_meshes[mkey]
	var kit: MeshKit = _flat_kit(model_id, params)
	var mesh: ArrayMesh = kit.build(false)
	_ghost_meshes[mkey] = mesh
	return mesh


## How high a model reaches above its origin, for the mark over it.
func _ghost_top(mkey: String, model_id: String, params: Dictionary) -> float:
	if not _ghost_tops.has(mkey):
		var m: ModelResult = models.get_model(model_id, params, Vector3(3.4, 3.0, 3.4))
		_ghost_tops[mkey] = m.mesh.get_aabb().end.y if m != null and m.mesh != null else 2.0
	return _ghost_tops[mkey]


## paint: the player's colors (four PaintPalette indices, -1 the own
## color); empty for the model's own colors.
func show_model(model_id: String, params: Dictionary, xf: Transform3D, ok: bool, paint: PackedInt32Array = PackedInt32Array()) -> void:
	var mkey: String = "mm|%s|%s" % [model_id, JSON.stringify(params, "", true)]
	if not wait_for_models and _size_of(model_id) != Vector3.ZERO and not _flat_ready(mkey, model_id, params):
		_show_standin(model_id, params, xf, ok, paint)
		return
	var code: float = ModelStyle.paint_code(paint)
	# Kept per model, params, ok and colors: moving the finger only moves
	# the layer's model and redraws its tile marks (which follow the ground).
	var key: String = "m|%s|%s|%s|%d" % [model_id, JSON.stringify(params, "", true), ok, int(code)]
	if _reuse(key):
		var layer: Node3D = _cache[key]
		if layer.get_meta("xf", Transform3D()) != xf:
			_place_model(layer, model_id, params, xf, ok)
		return
	_begin(key)
	_build_model(model_id, params, xf, ok, code)
	_target.set_meta("xf", xf)
	_end()
	var shown: Dictionary[String, bool] = {}
	shown["mm|%s|%s" % [model_id, JSON.stringify(params, "", true)]] = true
	_trim(shown)


## True when a model's see through mesh is ready. Else starts what is
## missing on worker threads, the model (ModelCache.request()) and then the
## mesh, and returns false; ask again on a later frame.
func _flat_ready(mkey: String, model_id: String, params: Dictionary) -> bool:
	if _ghost_meshes.has(mkey):
		return true
	var job: _FlatJob = _flat_jobs.get(mkey)
	if job != null:
		if not WorkerThreadPool.is_task_completed(job.task):
			return false
		WorkerThreadPool.wait_for_task_completion(job.task)
		_flat_jobs.erase(mkey)
		_ghost_meshes[mkey] = job.mesh
		_used_mesh(mkey)
		model_builds += 1
		return true
	var m: ModelResult = models.request(model_id, params, Vector3(3.4, 3.0, 3.4))
	if m == null:
		return false
	job = _FlatJob.new()
	job.model = m
	job.input = RideViewScript.merge_input(m)
	job.flat = _flat_of
	job.task = WorkerThreadPool.add_task(job.run, false, "Ghost mesh")
	_flat_jobs[mkey] = job
	return false


## A plain see through shape the size of the ride, with its tile outline and
## mark, while the model builds. Moving the finger only moves it.
func _show_standin(model_id: String, params: Dictionary, xf: Transform3D, ok: bool, paint: PackedInt32Array) -> void:
	_waiting = [model_id, params, xf, ok, paint]
	var size: Vector3 = _size_of(model_id)
	var box: AABB = AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size)
	var key: String = "w|%s|%s" % [str(size), ok]
	if _reuse(key):
		_standin = _cache[key]
		if _standin.get_meta("xf", Transform3D()) != xf:
			_standin.set_meta("xf", xf)
			var node: Node3D = _standin.get_node_or_null("Model") as Node3D
			if node != null:
				node.transform = xf
			var old: Node = _standin.get_node_or_null("Tiles")
			if old != null:
				_standin.remove_child(old)
				old.queue_free()
			var keep: Node3D = _target
			_target = _standin
			_box_tiles(box, xf, ok)
			_target = keep
	else:
		_begin(key)
		var node: Node3D = Node3D.new()
		node.name = "Model"
		node.transform = xf
		_target.add_child(node)
		_mesh(node, _standin_mesh(size), ok)
		_mark(node, Vector3(0, size.y * 0.55 + 1.2, 0), ok)
		_box_tiles(box, xf, ok)
		_target.set_meta("xf", xf)
		_standin = _target
		_end()
	set_process(true)


## The stand-in: a low deck the size of the ride and a pointed block on it,
## about half the ride's height.
func _standin_mesh(size: Vector3) -> ArrayMesh:
	var mkey: String = "standin|%s" % str(size)
	if _ghost_meshes.has(mkey):
		return _ghost_meshes[mkey]
	var kit: MeshKit = MeshKit.new()
	var col: Color = style.color("cream")
	var hx: float = size.x * 0.5
	var hz: float = size.z * 0.5
	kit.block(Vector3(-hx, 0.0, -hz), Vector3(hx, 0.35, hz), col)
	var h: float = clampf(size.y * 0.55, 1.2, 8.0)
	var r: float = minf(hx, hz) * 0.55
	kit.block(Vector3(-r, 0.35, -r), Vector3(r, h * 0.7, r), col)
	kit.cylinder(Vector3(0, h * 0.7, 0), Vector3(0, h, 0), r * 1.3, 0.0, 4, col)
	var mesh: ArrayMesh = kit.build(false)
	_ghost_meshes[mkey] = mesh
	return mesh


## The size of a ride or stall by its model id (the first definition that
## uses it), for the stand-in. Zero for any other model.
func _size_of(model_id: String) -> Vector3:
	if _sizes.has(model_id):
		return _sizes[model_id]
	var size: Vector3 = Vector3.ZERO
	if park != null:
		for id: String in park.defs.rides:
			var def: RideDef = park.defs.rides[id]
			if def.model == model_id:
				size = RideViewScript.ride_size(def)
				break
		if size == Vector3.ZERO:
			for id: String in park.defs.stalls:
				if park.defs.stalls[id].model == model_id:
					size = RideViewScript.STALL_SIZE
					break
	_sizes[model_id] = size
	return size


func _exit_tree() -> void:
	_drop_track_job()
	for mkey: String in _flat_jobs:
		ModelCache.wait_task(_flat_jobs[mkey].task)
	_flat_jobs.clear()


## Swaps the stand-in for the model once it is ready, with a soft pop. The
## builds go on when the tool has moved on, so the next pick is quick.
func _process(_delta: float) -> void:
	_warm_tick()
	_track_tick()
	if _waiting.is_empty():
		if _track_want.is_empty() and _track_job == null and _marks_job == null and _warm == null:
			set_process(false)
		return
	if _standin == null or not is_instance_valid(_standin) or not _standin.visible:
		_waiting = []
		_standin = null
		return
	var model_id: String = str(_waiting[0])
	var params: Dictionary = _waiting[1]
	if not _flat_ready("mm|%s|%s" % [model_id, JSON.stringify(params, "", true)], model_id, params):
		return
	var shown: Array = _waiting
	_waiting = []
	_standin.visible = false
	_active.erase(_standin)
	_standin = null
	show_model(model_id, params, shown[2] as Transform3D, bool(shown[3]), shown[4] as PackedInt32Array)
	var code: float = ModelStyle.paint_code(shown[4] as PackedInt32Array)
	var key: String = "m|%s|%s|%s|%d" % [model_id, JSON.stringify(params, "", true), bool(shown[3]), int(code)]
	var layer: Node3D = _cache.get(key)
	var node: Node3D = layer.get_node_or_null("Model") as Node3D if layer != null else null
	if node != null and ModelStyle.motion() > 0.0:
		node.scale = Vector3.ONE * 0.8
		var tw: Tween = create_tween()
		tw.tween_property(node, "scale", Vector3.ONE, POP_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Moves a kept model layer to xf and draws its tile marks there again.
func _place_model(layer: Node3D, model_id: String, params: Dictionary, xf: Transform3D, ok: bool) -> void:
	layer.set_meta("xf", xf)
	var node: Node3D = layer.get_node_or_null("Model") as Node3D
	if node != null:
		node.transform = xf
	var old: Node = layer.get_node_or_null("Tiles")
	if old != null:
		layer.remove_child(old)
		old.queue_free()
	var keep: Node3D = _target
	_target = layer
	_model_tiles(model_id, params, xf, ok)
	_target = keep


## Sets a ghost node's paint, kept on the node (nothing is built again).
func _paint_node(node: GeometryInstance3D, code: float, model_id: String, params: Dictionary) -> void:
	if node == null:
		return
	var lum: Vector4 = Vector4.ZERO
	if code > 0.0:
		lum = models.get_model(model_id, params, Vector3(3.4, 3.0, 3.4)).paint_lum
	node.set_instance_shader_parameter("paint_code", code if lum != Vector4.ZERO else 0.0)
	node.set_instance_shader_parameter("paint_lum", lum)


## def: the coaster it belongs to, so the preview has its track and colors.
## The track is built on a worker and shows when it is ready; the ghost that
## was up stays until then, in the asked state. The marks (end mark, height
## line, tile marks) follow the asked pieces at once. The same pieces moved
## without a turn only move the built ghost.
func show_track(segments: Array[TrackSegment], ok: bool, def: RideDef = null) -> void:
	set_faint(false)
	_show_track(segments, ok, def)


func _show_track(segments: Array[TrackSegment], ok: bool, def: RideDef = null) -> void:
	if segments.is_empty():
		return
	var t: int = Time.get_ticks_usec()
	var level: int = track_view.level() if track_view != null else 0
	var origin: Vector3 = segments[0].frame_at(0.0).origin
	var shape: String = _shape_of(segments, origin)
	t = OpenProfile.lap("ghost track: shape", t)
	var base: String = "%s|%d|%s" % [def.id if def != null else "", level, shape]
	var key: String = base + "|" + _ground_sig(segments, origin)
	t = OpenProfile.lap("ghost track: ground", t)
	if _track_want.is_empty() or str(_track_want["key"]) != key:
		_track_want_ms = Time.get_ticks_msec()
	_track_want = {"key": key, "base": base, "segs": segments, "ok": ok, "def": def, "level": level, "origin": origin}
	_track_want_gen = _clear_gen
	set_process(true)
	_set_marks(segments, ok, origin, shape)
	t = OpenProfile.lap("ghost track: marks", t)
	var built: Node3D = _track_layers.get(key)
	if built != null and is_instance_valid(built):
		_place_track(built, origin, ok)
		return
	if _track_up != null and is_instance_valid(_track_up):
		_track_up.visible = true
		if not _active.has(_track_up):
			_active.append(_track_up)
		_track_ok(_track_up, ok)
		# The same pieces over other ground: the old ghost moves along until
		# the one built for this ground is ready.
		if str(_track_up.get_meta("base", "")) == base:
			_track_up.position = origin - (_track_up.get_meta("origin", Vector3.ZERO) as Vector3)
	if wait_for_tracks:
		_drop_track_job()
		_track_want = {"key": key, "base": base, "segs": segments, "ok": ok, "def": def, "level": level, "origin": origin}
		_track_want_gen = _clear_gen
		var job: _TrackJob = _track_job_for(_track_want)
		track_builds += 1
		job.run()
		_install_track(job)
	elif _track_job == null and not _moving_along(base):
		_start_track_job()


## True while a ghost of the same pieces is on show, moved along to the asked
## place, and the asked place is newer than TRACK_SETTLE_MS: the build waits.
func _moving_along(base: String) -> bool:
	if _track_up == null or not is_instance_valid(_track_up) or not _track_up.visible:
		return false
	if str(_track_up.get_meta("base", "")) != base:
		return false
	return Time.get_ticks_msec() - _track_want_ms < TRACK_SETTLE_MS


## True when the track ghost up now shows these pieces where they are (for
## checks).
func track_shown_for(segments: Array[TrackSegment], def: RideDef = null) -> bool:
	if segments.is_empty() or _track_up == null or not is_instance_valid(_track_up) or not _track_up.visible:
		return false
	var level: int = track_view.level() if track_view != null else 0
	var origin: Vector3 = segments[0].frame_at(0.0).origin
	var key: String = "%s|%d|%s|%s" % [def.id if def != null else "", level, _shape_of(segments, origin), _ground_sig(segments, origin)]
	var at: Vector3 = _track_up.position + (_track_up.get_meta("origin", Vector3.ZERO) as Vector3)
	return str(_track_up.get_meta("key", "")) == key and at.is_equal_approx(origin)


## The pieces' shape but not where they are: piece, flags, length and both
## ends' frames, measured from the first piece's start, to a centimeter,
## hashed.
static func _shape_of(segments: Array[TrackSegment], origin: Vector3) -> String:
	var nums: PackedInt32Array = PackedInt32Array()
	var names: PackedStringArray = PackedStringArray()
	for seg: TrackSegment in segments:
		var a: Transform3D = seg.frame_at(0.0)
		var b: Transform3D = seg.frame_at(seg.length)
		var pa: Vector3 = a.origin - origin
		var pb: Vector3 = b.origin - origin
		names.append(seg.piece)
		nums.append_array(PackedInt32Array([seg.flags, roundi(seg.length * 100.0),
			roundi(pa.x * 100.0), roundi(pa.y * 100.0), roundi(pa.z * 100.0),
			roundi(pb.x * 100.0), roundi(pb.y * 100.0), roundi(pb.z * 100.0),
			roundi(a.basis.z.x * 100.0), roundi(a.basis.z.y * 100.0), roundi(a.basis.z.z * 100.0),
			roundi(b.basis.y.x * 100.0), roundi(b.basis.y.y * 100.0), roundi(b.basis.y.z * 100.0)]))
	return "%d|%d|%d" % [segments.size(), hash(nums), hash(names)]


## The tiles a track ghost's build reads the ground of: the pieces' tiles
## and GROUND_MARGIN round them, not cut to the map.
static func _ground_area(segs: Array[TrackSegment]) -> Rect2i:
	var area: Rect2i = Rect2i()
	for seg: TrackSegment in segs:
		var r: Rect2i = seg.box_rect
		if r.size == Vector2i.ZERO:
			continue
		area = r if area.size == Vector2i.ZERO else area.merge(r)
	return area.grow(GROUND_MARGIN)


## What the build reads of the ground under and round the pieces, hashed:
## the area's place from the first piece's tile, the track's height, every
## corner height, and the kind and heights of what stands on each tile
## (supports keep clear of it). Corners off the map count too. Water is not
## read by the builders. The same pieces at the same height over the same
## ground give the same answer, so on flat empty ground a move is only a
## move. Heights are not taken relative to the track: whole rows are copied
## at once, which keeps this near a millisecond for the biggest designs.
func _ground_sig(segs: Array[TrackSegment], origin: Vector3) -> String:
	if park == null or park.world == null or park.world.width <= 0:
		return "none"
	var w: World = park.world
	var area: Rect2i = _ground_area(segs)
	var oz: int = roundi(origin.y * 100.0)
	# The first piece's own tile, a whole number (the start can lie on a
	# tile's edge).
	var ot: Vector2i = segs[0].tile_in
	var nums: PackedInt32Array = PackedInt32Array([area.position.x - ot.x, area.position.y - ot.y, area.size.x, area.size.y, oz])
	var corners: PackedInt32Array = w.corners
	var row: int = w.width + 1
	var x0: int = clampi(area.position.x, 0, w.width + 1)
	var x1: int = clampi(area.end.x + 1, 0, w.width + 1)
	# Corners off the map: how many on each side of a row, and whole rows.
	nums.append(x0 - area.position.x)
	nums.append(area.end.x + 1 - x1)
	for y: int in range(area.position.y, area.end.y + 1):
		if y < 0 or y > w.height:
			nums.append(OFF_MAP)
		elif x1 > x0:
			nums.append_array(corners.slice(y * row + x0, y * row + x1))
	# Nothing stands off the map: only the tiles on it are looked at.
	var on: Rect2i = area.intersection(Rect2i(0, 0, w.width, w.height))
	for y: int in range(on.position.y, on.end.y):
		for x: int in range(on.position.x, on.end.x):
			var t: Vector2i = Vector2i(x, y)
			if not w.has_elements(t):
				continue
			nums.append(x - ot.x)
			nums.append(y - ot.y)
			for e: Dictionary in w.elements_at(t):
				nums.append(int(e["kind"]))
				nums.append(int(e["from"]))
				nums.append(int(e["to"]))
	return "%d|%d" % [nums.size(), hash(nums)]


## Shows a built track ghost moved to origin, ok or refused, in place of the
## one that was up.
func _place_track(layer: Node3D, origin: Vector3, ok: bool) -> void:
	if _track_up != null and is_instance_valid(_track_up) and _track_up != layer:
		_track_up.visible = false
		_active.erase(_track_up)
	_track_up = layer
	layer.position = origin - (layer.get_meta("origin", Vector3.ZERO) as Vector3)
	layer.visible = true
	if not _active.has(layer):
		_active.append(layer)
	_track_ok(layer, ok)


## Sets a built track ghost ok or refused: its material and its chevrons.
func _track_ok(layer: Node3D, ok: bool) -> void:
	var track: MeshInstance3D = layer.get_node_or_null("Track") as MeshInstance3D
	var good: MeshInstance3D = layer.get_node_or_null("ChevOk") as MeshInstance3D
	var bad: MeshInstance3D = layer.get_node_or_null("ChevBad") as MeshInstance3D
	if track == null or good == null or bad == null:
		return
	var mat: ShaderMaterial = _track_material(ok)
	track.material_override = mat
	good.material_override = mat
	bad.material_override = mat
	good.visible = ok
	bad.visible = not ok


## The marks of the asked track ghost: a mark over its end and the height
## line under it, drawn at once, and its tiles' outlines on the ground, drawn
## on a worker (the last ones show meanwhile, moved along for a move). Drawn
## again only when the pieces, the place or ok change.
func _set_marks(segments: Array[TrackSegment], ok: bool, origin: Vector3, shape: String) -> void:
	var mkey: String = "%s|%s|%s" % [shape, str(origin.snappedf(0.01)), ok]
	if mkey != _marks_key or _track_marks == null or not is_instance_valid(_track_marks):
		if _track_marks != null and is_instance_valid(_track_marks):
			_active.erase(_track_marks)
			_track_marks.queue_free()
		_marks_key = mkey
		_track_marks = Node3D.new()
		add_child(_track_marks)
		var keep: Node3D = _target
		_target = _track_marks
		var last: TrackSegment = segments[segments.size() - 1]
		var end: Vector3 = last.frame_at(last.length).origin
		var lt: int = Time.get_ticks_usec()
		_mark(_target, end + Vector3(0, 1.6, 0), ok)
		lt = OpenProfile.lap("ghost track: marks, end mark", lt)
		_height_line(end)
		lt = OpenProfile.lap("ghost track: marks, height line", lt)
		_target = keep
		if _tiles_key != mkey:
			var seen: Dictionary[Vector2i, bool] = {}
			var tiles: Array[Vector2i] = []
			for seg: TrackSegment in segments:
				for b: Variant in seg.boxes:
					if b is Array and (b as Array).size() >= 2:
						var t: Vector2i = Vector2i(int((b as Array)[0]), int((b as Array)[1]))
						if not seen.has(t):
							seen[t] = true
							tiles.append(t)
			_tiles_want = {"key": mkey, "shape": shape, "tiles": tiles, "ok": ok, "origin": origin}
			if _tiles_mi != null and _tiles_shape == shape:
				_tiles_mi.position = origin - _tiles_origin
			if wait_for_tracks:
				var job: _MarksJob = _marks_job_for(_tiles_want)
				job.run()
				_install_marks(job)
			elif _marks_job == null:
				_start_marks_job()
	_track_marks.visible = true
	if not _active.has(_track_marks):
		_active.append(_track_marks)
	if _tiles_mi != null:
		_tiles_mi.visible = true
		if not _active.has(_tiles_mi):
			_active.append(_tiles_mi)


func _start_marks_job() -> void:
	if _tiles_want.is_empty() or park == null:
		return
	_marks_job = _marks_job_for(_tiles_want)
	_marks_job.task = WorkerThreadPool.add_task(_marks_job.run, false, "Track ghost marks")


func _marks_job_for(want: Dictionary) -> _MarksJob:
	var job: _MarksJob = _MarksJob.new()
	job.key = str(want["key"])
	job.tiles = want["tiles"] as Array[Vector2i]
	job.ok = bool(want["ok"])
	job.cream = style.color("cream")
	job.red = style.color("red")
	job.ink = style.color("ink")
	var copy: World = World.new()
	copy.width = park.world.width
	copy.height = park.world.height
	copy.corners = park.world.corners.duplicate()
	job.world = copy
	return job


## Shows finished tile marks when they are the asked ones.
func _install_marks(job: _MarksJob) -> void:
	if job.mesh == null or _tiles_want.is_empty() or str(_tiles_want["key"]) != job.key:
		return
	if _tiles_mi == null or not is_instance_valid(_tiles_mi):
		_tiles_mi = MeshInstance3D.new()
		_tiles_mi.material_override = _tiles_material()
		_tiles_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_tiles_mi)
	_tiles_mi.mesh = job.mesh
	_tiles_mi.position = Vector3.ZERO
	_tiles_key = job.key
	_tiles_shape = str(_tiles_want["shape"])
	_tiles_origin = _tiles_want["origin"] as Vector3
	_tiles_want = {}
	_tiles_mi.visible = true
	if not _active.has(_tiles_mi):
		_active.append(_tiles_mi)


## Each frame: takes a finished build (kept, and shown when it is the one
## asked for now), draws the asked ghost again at a new zoom level, and
## starts the next build when the asked one is not built. A ghost cleared
## away (the tool closed) and not asked for again by the next frame is
## forgotten, so a build that finishes later shows nothing.
func _track_tick() -> void:
	if not _track_want.is_empty() and _track_want_gen != _clear_gen:
		# The tool closed: the next track ghost starts with nothing up.
		_track_want = {}
		_tiles_want = {}
		_track_up = null
		_marks_key = ""
		if _tiles_mi != null and is_instance_valid(_tiles_mi):
			_active.erase(_tiles_mi)
			_tiles_mi.queue_free()
		_tiles_mi = null
		_tiles_key = ""
		_tiles_shape = ""
	if _marks_job != null and WorkerThreadPool.is_task_completed(_marks_job.task):
		WorkerThreadPool.wait_for_task_completion(_marks_job.task)
		var done: _MarksJob = _marks_job
		_marks_job = null
		_install_marks(done)
	if _marks_job == null and not _tiles_want.is_empty():
		_start_marks_job()
	if _track_job != null:
		if not WorkerThreadPool.is_task_completed(_track_job.task):
			return
		var t: int = Time.get_ticks_usec()
		WorkerThreadPool.wait_for_task_completion(_track_job.task)
		var job: _TrackJob = _track_job
		_track_job = null
		_install_track(job)
		OpenProfile.lap("ghost track: install", t)
	if _track_want.is_empty():
		return
	var level: int = track_view.level() if track_view != null else 0
	if level != int(_track_want["level"]):
		# The same ghost at the new zoom level: faint stays as it was.
		_show_track(_track_want["segs"] as Array[TrackSegment], bool(_track_want["ok"]), _track_want["def"] as RideDef)
	elif not _track_layers.has(str(_track_want["key"])) and _track_job == null and not _moving_along(str(_track_want.get("base", ""))):
		_start_track_job()


## Keeps a finished build as a hidden track ghost layer, and shows it when
## it is the one asked for now.
func _install_track(job: _TrackJob) -> void:
	if job.mesh == null:
		return
	var layer: Node3D = Node3D.new()
	layer.visible = false
	layer.set_meta("key", job.key)
	layer.set_meta("base", job.base)
	layer.set_meta("origin", job.origin)
	add_child(layer)
	for part: Array in [["Track", job.mesh], ["ChevOk", job.chev_ok], ["ChevBad", job.chev_bad]]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = str(part[0])
		mi.mesh = part[1] as ArrayMesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.add_child(mi)
	var old: Node3D = _track_layers.get(job.key)
	if old != null and is_instance_valid(old):
		_drop_track_layer(job.key)
	_track_layers[job.key] = layer
	_track_order.append(job.key)
	while _track_order.size() > TRACK_KEEP:
		_drop_track_layer(_track_order[0])
	if not _track_want.is_empty() and str(_track_want["key"]) == job.key:
		_place_track(layer, _track_want["origin"] as Vector3, bool(_track_want["ok"]))
	elif not _track_want.is_empty() and str(_track_want.get("base", "")) == job.base and (_track_up == null or not is_instance_valid(_track_up) or str(_track_up.get_meta("base", "")) != job.base):
		# The same pieces, built for a place the drag has left, and nothing
		# of them up yet: shown moved along to where the drag is now, so a
		# drag from the start shows a ghost, and the next build waits until
		# the drag stops (_moving_along()).
		_place_track(layer, _track_want["origin"] as Vector3, bool(_track_want["ok"]))


func _drop_track_layer(key: String) -> void:
	var i: int = _track_order.find(key)
	if i >= 0:
		_track_order.remove_at(i)
	var gone: Node3D = _track_layers.get(key)
	_track_layers.erase(key)
	if gone == null or not is_instance_valid(gone):
		return
	if gone == _track_up:
		_track_up = null
	_active.erase(gone)
	gone.queue_free()


## Starts building the asked track ghost on a worker.
func _start_track_job() -> void:
	if _track_want.is_empty():
		return
	var t: int = Time.get_ticks_usec()
	_track_job = _track_job_for(_track_want)
	track_builds += 1
	_track_job.task = WorkerThreadPool.add_task(_track_job.run, false, "Track ghost")
	OpenProfile.lap("ghost track: job copies", t)


## A build of a track ghost, with everything the worker reads copied here on
## the main thread: the pieces, the look, the colors and the ground.
func _track_job_for(want: Dictionary) -> _TrackJob:
	var job: _TrackJob = _TrackJob.new()
	job.key = str(want["key"])
	job.base = str(want.get("base", ""))
	for seg: TrackSegment in want["segs"] as Array[TrackSegment]:
		job.segs.append(seg.copy())
	job.level = int(want["level"])
	job.origin = want["origin"] as Vector3
	job.look = Looks.resolve(want["def"] as RideDef)
	job.bold = job.level != 0 and TrackFar.handles(job.look)
	job.cream = style.color("cream")
	job.ink = style.color("ink")
	job.world = _ground_copy(job.segs)
	return job


## The ground and what stands on it round these pieces, out GROUND_MARGIN
## tiles past them. Null without a park.
func _ground_copy(segs: Array[TrackSegment]) -> World:
	if park == null or park.world == null or park.world.width <= 0:
		return null
	var w: World = park.world
	var copy: _GroundCopy = _GroundCopy.new()
	copy.width = w.width
	copy.height = w.height
	copy.corners = w.corners.duplicate()
	var area: Rect2i = _ground_area(segs).intersection(Rect2i(0, 0, w.width, w.height))
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var t: Vector2i = Vector2i(x, y)
			if w.has_elements(t):
				copy.els[t] = w.elements_at(t)
	return copy


## Waits for a track ghost build still running and drops it, and forgets
## the asked ghost.
func _drop_track_job() -> void:
	if _track_job != null:
		ModelCache.wait_task(_track_job.task)
	if _marks_job != null:
		ModelCache.wait_task(_marks_job.task)
	_track_job = null
	_marks_job = null
	_track_want = {}
	_tiles_want = {}


## tiles: [x, y, z, slope] per piece.
func show_path(tiles: Array, queue: bool, ok: bool) -> void:
	var key: String = "p|%s|%s|%s" % [str(tiles), queue, ok]
	if _reuse(key):
		return
	_begin(key)
	_build_path(tiles, queue, ok)
	_end()


func show_tiles(tiles: Array[Vector2i], ok: bool) -> void:
	var key: String = "s|%s|%s" % [str(tiles), ok]
	if _reuse(key):
		return
	_begin(key)
	_build_tiles(tiles, ok)
	_end()


## Trees and plants that go when the player builds: each tile gets a dashed
## amber frame with diagonal hatching and a small upright chip with a cross
## and a slash. Not the cream outline and check of a good spot, and not the
## red dashes of a refused one.
func show_clears(tiles: Array[Vector2i]) -> void:
	var key: String = "c|%s" % str(tiles)
	if _reuse(key):
		return
	_begin(key)
	_clear_marks(tiles)
	_end()


## A ride entrance or exit ghost on a gate tile. pos is the deck middle; dir
## points away from the ride.
func show_gate(pos: Vector3, dir: int, is_exit: bool, ok: bool, look: String = "") -> void:
	var key: String = "g|%s|%d|%s|%s|%s" % [str(pos), dir, is_exit, ok, look]
	if _reuse(key):
		return
	_begin(key)
	var kit: MeshKit = GateMesh.build(style, is_exit, look)
	var node: Node3D = Node3D.new()
	var d: Vector2i = World.DIRS[posmod(dir, 4)]
	node.transform = Transform3D(Basis(Vector3.UP, atan2(float(d.x), float(d.y))), pos)
	_target.add_child(node)
	_mesh(node, kit.build(false), ok)
	_mark(node, Vector3(0, 4.3, 0), ok)
	var t: Vector2i = Vector2i(floori(pos.x / World.TILE), floori(pos.z / World.TILE))
	_tile_marks([t], ok)
	_end()


## The build point marker: a ring on the ground, with a cross when blocked.
func show_build_ring(pos: Vector3, blocked: bool) -> void:
	var key: String = "r|%s|%s" % [str(pos), blocked]
	if _reuse(key):
		return
	_begin(key)
	var kit: MeshKit = MeshKit.new()
	var col: Color = style.color("red") if blocked else style.color("cream")
	var ink: Color = style.color("ink")
	_ring(kit, 1.9, 1.3, 0.06, ink)
	_ring(kit, 1.8, 1.4, 0.1, col)
	if blocked:
		for ang: float in [PI * 0.25, -PI * 0.25]:
			var b: Basis = Basis(Vector3.UP, ang)
			kit.box(Transform3D(b, Vector3(0, 0.12, 0)), Vector3(0.2, 0.03, 1.3), col)
	else:
		kit.block(Vector3(-0.2, 0.08, -0.2), Vector3(0.2, 0.14, 0.2), col)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = kit.build(false)
	mi.material_override = _overlay_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	_target.add_child(mi)
	_end()


static func _ring(kit: MeshKit, outer: float, inner: float, y: float, col: Color) -> void:
	for i: int in 24:
		var a0: float = TAU * float(i) / 24.0
		var a1: float = TAU * float(i + 1) / 24.0
		var o0: Vector3 = Vector3(cos(a0) * outer, y, sin(a0) * outer)
		var o1: Vector3 = Vector3(cos(a1) * outer, y, sin(a1) * outer)
		var i0: Vector3 = Vector3(cos(a0) * inner, y, sin(a0) * inner)
		var i1: Vector3 = Vector3(cos(a1) * inner, y, sin(a1) * inner)
		kit.quad_flat(o0, o1, i1, i0, col, Vector3.UP)


func _overlay_material() -> StandardMaterial3D:
	if _overlay == null:
		_overlay = StandardMaterial3D.new()
		_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_overlay.vertex_color_use_as_albedo = true
		_overlay.no_depth_test = true
		_overlay.cull_mode = BaseMaterial3D.CULL_DISABLED
		_overlay.render_priority = 1
	return _overlay


func _reuse(key: String) -> bool:
	if not _cache.has(key):
		return false
	var node: Node3D = _cache[key]
	if not node.visible:
		node.visible = true
		_active.append(node)
	return true


func _begin(key: String) -> void:
	_target = Node3D.new()
	add_child(_target)
	_cache[key] = _target
	_order.append(key)
	_active.append(_target)
	# Forget the oldest layers that are not shown.
	while _order.size() > CACHE_MAX:
		var old: String = _order[0]
		_order.remove_at(0)
		if _cache.has(old) and not _active.has(_cache[old]):
			_cache[old].queue_free()
			_cache.erase(old)
		elif _cache.has(old):
			_order.append(old)
			break


func _end() -> void:
	_target = self




func _build_model(model_id: String, params: Dictionary, xf: Transform3D, ok: bool, code: float = 0.0) -> void:
	var m: ModelResult = models.get_model(model_id, params, Vector3(3.4, 3.0, 3.4))
	var node: Node3D = Node3D.new()
	node.name = "Model"
	node.transform = xf
	_target.add_child(node)
	_mesh(node, _model_mesh(model_id, params), ok)
	if code > 0.0:
		_paint_node(node.get_child(node.get_child_count() - 1) as GeometryInstance3D, code, model_id, params)
	var aabb: AABB = m.mesh.get_aabb() if m.mesh != null else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	_mark(node, Vector3(0, aabb.end.y + 1.2, 0), ok)
	_model_tiles(model_id, params, xf, ok)


## The see through mesh of a model and its moving parts, built once per
## model and params (ok and refused only change the material).
func _model_mesh(model_id: String, params: Dictionary) -> ArrayMesh:
	var mkey: String = "mm|%s|%s" % [model_id, JSON.stringify(params, "", true)]
	_used_mesh(mkey)
	if not _ghost_meshes.has(mkey):
		_ghost_meshes[mkey] = _flat_kit(model_id, params).build(false)
		model_builds += 1
	return _ghost_meshes[mkey]


## The footprint outline of a model at xf on the ground, in a child Tiles
## of the layer being built.
func _model_tiles(model_id: String, params: Dictionary, xf: Transform3D, ok: bool) -> void:
	var m: ModelResult = models.get_model(model_id, params, Vector3(3.4, 3.0, 3.4))
	var aabb: AABB = m.mesh.get_aabb() if m.mesh != null else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	_box_tiles(aabb, xf, ok)


## The footprint outline of a box at xf on the ground, in a child Tiles of
## the layer being built.
func _box_tiles(aabb: AABB, xf: Transform3D, ok: bool) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Tiles"
	_target.add_child(holder)
	var keep: Node3D = _target
	_target = holder
	var tiles: Array[Vector2i] = []
	var lo: Vector3 = xf * aabb.position
	var hi: Vector3 = xf * aabb.end
	var t0: Vector2i = Vector2i(floori(minf(lo.x, hi.x) / World.TILE + 0.05), floori(minf(lo.z, hi.z) / World.TILE + 0.05))
	var t1: Vector2i = Vector2i(floori(maxf(lo.x, hi.x) / World.TILE - 0.05), floori(maxf(lo.z, hi.z) / World.TILE - 0.05))
	for ty: int in range(t0.y, t1.y + 1):
		for tx: int in range(t0.x, t1.x + 1):
			tiles.append(Vector2i(tx, ty))
	_tile_marks(tiles, ok)
	_target = keep


## A model and its moving parts at rest in one kit, in the model's own
## frame, from its triangle lists read beforehand (RideView.merge_input():
## the base first, then each part): reads no mesh, safe on a worker thread.
static func _flat_of(m: ModelResult, input: Array) -> MeshKit:
	var kit: MeshKit = MeshKit.new()
	if input.is_empty():
		return kit
	RideViewScript._append_lists(kit, input[0] as Array, Transform3D.IDENTITY)
	for i: int in mini(m.parts.size(), input.size() - 1):
		RideViewScript._append_lists(kit, input[i + 1] as Array, _part_frame(m, i))
	return kit


## A model and its moving parts in one kit, in the model's own frame.
func _flat_kit(model_id: String, params: Dictionary) -> MeshKit:
	var m: ModelResult = models.get_model(model_id, params, Vector3(3.4, 3.0, 3.4))
	var kit: MeshKit = MeshKit.new()
	models.append_to(kit, model_id, params, Vector3(3.4, 3.0, 3.4), Transform3D.IDENTITY)
	for part: Dictionary in m.parts:
		var pm: ArrayMesh = part.get("mesh") as ArrayMesh
		if pm == null or pm.get_surface_count() == 0:
			continue
		# The kept lists when the part was built on a worker: no reading back.
		var lists: Array = MeshKit.lists_of(pm)
		if lists.is_empty():
			continue
		var other: MeshKit = MeshKit.new()
		other.verts = lists[0]
		other.norms = lists[1]
		other.cols = lists[2]
		kit.append_kit(other, _part_frame(m, m.parts.find(part)))
	return kit


static func _part_frame(m: ModelResult, i: int) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var guard: int = 0
	while i >= 0 and i < m.parts.size() and guard < 16:
		xf = (m.parts[i].get("pivot", Transform3D.IDENTITY) as Transform3D) * xf
		i = int(m.parts[i].get("parent", -1))
		guard += 1
	return xf


## tiles: [x, y, z, slope] per piece.
func _build_path(tiles: Array, queue: bool, ok: bool) -> void:
	var kit: MeshKit = MeshKit.new()
	var marks: Array[Vector2i] = []
	var by_tile: Dictionary[Vector2i, bool] = {}
	for v: Variant in tiles:
		if v is Array and (v as Array).size() >= 4:
			var a: Array = v
			by_tile[Vector2i(int(a[0]), int(a[1]))] = true
	for v: Variant in tiles:
		if not (v is Array) or (v as Array).size() < 4:
			continue
		var a: Array = v
		var n: PathNode = PathNode.new()
		n.tile = Vector2i(int(a[0]), int(a[1]))
		n.z = int(a[2])
		n.slope = int(a[3])
		n.kind = PathNode.KIND_QUEUE if queue else PathNode.KIND_PATH
		# Link to ghost neighbors so a run of pieces reads as one path.
		for d: int in 4:
			n.links[d] = 1 if by_tile.has(n.tile + World.DIRS[d]) else 0
		path_view._deck(kit, n)
		marks.append(n.tile)
	if kit.tri_count() == 0:
		return
	_mesh(_target, kit.build(false), ok)
	_path_glow(tiles, queue, ok)
	if not marks.is_empty():
		var last: Vector2i = marks[marks.size() - 1]
		var a: Array = tiles[tiles.size() - 1]
		var top: Vector3 = Vector3(last.x * World.TILE + 2.0, float(int(a[2])) + 2.6, last.y * World.TILE + 2.0)
		_mark(_target, top, ok)
		_height_line(Vector3(top.x, float(int(a[2])), top.z))
	_tile_marks(marks, ok)


## A bright sheet over the pieces with a white rim, so the way stands out on
## grass and on a pale path: blue for a queue, orange for a path, red when
## refused (the marks say so too).
func _path_glow(tiles: Array, queue: bool, ok: bool) -> void:
	var fill: MeshKit = MeshKit.new()
	var rim: MeshKit = MeshKit.new()
	for v: Variant in tiles:
		if not (v is Array) or (v as Array).size() < 4:
			continue
		var a: Array = v
		var slope: int = int(a[3])
		var c: Array[Vector3] = []
		for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var up: bool = slope >= 0 and World.DIRS[slope].x * (k.x * 2 - 1) + World.DIRS[slope].y * (k.y * 2 - 1) > 0
			var h: float = float(int(a[2]) + (PathNode.SLOPE_RISE if up else 0)) + 0.3
			c.append(Vector3((int(a[0]) + k.x) * World.TILE, h, (int(a[1]) + k.y) * World.TILE))
		fill.quad_flat(c[0], c[1], c[2], c[3], Color.WHITE, Vector3.UP)
		var center: Vector3 = (c[0] + c[1] + c[2] + c[3]) * 0.25
		for i: int in 4:
			var b: Vector3 = c[(i + 1) % 4]
			rim.quad_flat(c[i], b, b.lerp(center, 0.12), c[i].lerp(center, 0.12), Color.WHITE, Vector3.UP)
	var tint: Color = Color("ff2e4d")
	if ok:
		tint = Color("1e6bff") if queue else Color("ff8a00")
	for layer: Array in [[fill, Color(tint, 0.62), 1], [rim, Color.WHITE, 2]]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = (layer[0] as MeshKit).build(false)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = layer[1]
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.render_priority = int(layer[2])
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_target.add_child(mi)


func _build_tiles(tiles: Array[Vector2i], ok: bool) -> void:
	_tile_marks(tiles, ok)


func _mesh(parent: Node3D, mesh: ArrayMesh, ok: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = ModelStyle.shared("ghost_ok" if ok else "ghost_bad")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Draws the track ghost faint, or back to normal: an old answer kept up
## while the builder looks for another. Only a shader value on the two kept
## materials, so nothing is built and a ghost still building on a worker
## comes faint too. The next show_track() draws it normal again.
func set_faint(on: bool) -> void:
	if on == _faint:
		return
	_faint = on
	for ok: bool in _track_mats:
		_faint_material(_track_mats[ok])


## True while the track ghost is drawn faint.
func is_faint() -> bool:
	return _faint


func _faint_material(halo: ShaderMaterial) -> void:
	var f: float = 1.0 if _faint else 0.0
	halo.set_shader_parameter("faint", f)
	(halo.next_pass as ShaderMaterial).set_shader_parameter("faint", f)


## The track ghost's material: its halo first, then the body over it.
func _track_material(ok: bool) -> ShaderMaterial:
	if not _track_mats.has(ok):
		var ref: ShaderMaterial = ModelStyle.shared("ghost_ok" if ok else "ghost_bad")
		var body: ShaderMaterial = ShaderMaterial.new()
		body.shader = GHOST_TRACK_SHADER
		for p: String in ["refused", "ok_tint", "bad_tint", "ink"]:
			body.set_shader_parameter(p, ref.get_shader_parameter(p))
		body.render_priority = 2
		var halo: ShaderMaterial = ShaderMaterial.new()
		halo.shader = GHOST_HALO_SHADER
		halo.set_shader_parameter("ink", ref.get_shader_parameter("ink"))
		var cream: Color = ModelStyle.lin("cream")
		halo.set_shader_parameter("cream", Vector3(cream.r, cream.g, cream.b))
		halo.render_priority = 1
		# The halo under the body: drawn as the body's own first pass would be
		# drawn after it, so the body is the halo's next pass.
		halo.next_pass = body
		_track_mats[ok] = halo
		_faint_material(halo)
	var rig: Variant = get_parent().call("camera") if get_parent() != null and get_parent().has_method("camera") else null
	var px: float = (rig as CameraRig).px_per_dp if rig is CameraRig else 1.0
	_track_mats[ok].set_shader_parameter("width_px", maxf(1.0, HALO_DP * px))
	return _track_mats[ok]


## A check mark (ok) or a crossed circle (refused), standing up and facing
## the camera's quarter.
func _mark(parent: Node3D, at: Vector3, ok: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	# Made once each way (as the model ghosts' marks): a new mesh for every
	# step of a drag cost a millisecond or more.
	var k: String = "mark|ok" if ok else "mark|bad"
	if not _ghost_meshes.has(k):
		_ghost_meshes[k] = _mark_mesh(ok)
	mi.mesh = _ghost_meshes[k]
	mi.material_override = _mark_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.scale = Vector3(1.6, 1.6, 1.6)
	parent.add_child(mi)


static func _label_font() -> FontVariation:
	if _label_font_v == null:
		_label_font_v = UiTheme.font(650)
	return _label_font_v


## The material of the marks: flat colors over everything, facing the camera.
func _mark_material() -> StandardMaterial3D:
	if _mark_mat == null:
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mark_mat.vertex_color_use_as_albedo = true
		_mark_mat.no_depth_test = true
		_mark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_mark_mat.render_priority = 2
	return _mark_mat


## A check mark (ok) or a crossed circle (refused) mesh.
func _mark_mesh(ok: bool) -> ArrayMesh:
	# Flat, facing the camera, drawn in order: ink ring, disc, then the glyph.
	var kit: MeshKit = MeshKit.new()
	var ink: Color = style.color("ink")
	var cream: Color = style.color("cream")
	_disc(kit, 0.85, -0.02, ink)
	_disc(kit, 0.7, -0.01, cream if ok else style.color("red"))
	var glyph: Color = style.color("teal") if ok else cream
	if ok:
		_bar(kit, Vector2(-0.38, 0.02), Vector2(-0.1, -0.28), 0.11, glyph)
		_bar(kit, Vector2(-0.1, -0.28), Vector2(0.4, 0.3), 0.11, glyph)
	else:
		_bar(kit, Vector2(-0.38, -0.38), Vector2(0.38, 0.38), 0.11, glyph)
		_bar(kit, Vector2(-0.38, 0.38), Vector2(0.38, -0.38), 0.11, glyph)
	return kit.build(false)


static func _disc(kit: MeshKit, r: float, z: float, col: Color) -> void:
	var n: Vector3 = Vector3(0, 0, 1)
	for i: int in 16:
		var a0: float = TAU * float(i) / 16.0
		var a1: float = TAU * float(i + 1) / 16.0
		kit.tri(Vector3(0, 0, z), Vector3(cos(a0) * r, sin(a0) * r, z), Vector3(cos(a1) * r, sin(a1) * r, z), n, n, n, col, col, col)


static func _bar(kit: MeshKit, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d: Vector2 = (b - a).normalized()
	var s: Vector2 = Vector2(-d.y, d.x) * w
	var p: Array[Vector3] = [Vector3(a.x - s.x, a.y - s.y, 0), Vector3(b.x - s.x, b.y - s.y, 0), Vector3(b.x + s.x, b.y + s.y, 0), Vector3(a.x + s.x, a.y + s.y, 0)]
	kit.quad_flat(p[0], p[1], p[2], p[3], col, Vector3(0, 0, 1))


## A vertical line from a point down to the ground, a tick every 2 m, and the
## height above ground as a label. Under the ground (UX 4.8) it is a dashed
## line up to the surface, labeled "6 m below ground".
func _height_line(top: Vector3) -> void:
	var g: float = park.world.ground_at(top.x, top.z) if park != null and park.world.width > 0 else 0.0
	var h: float = top.y - g
	if h < -0.5:
		_depth_line(top, g)
		return
	if h < 0.5:
		return
	var kit: MeshKit = MeshKit.new()
	var ink: Color = style.color("ink")
	kit.block(Vector3(top.x - 0.05, g, top.z - 0.05), Vector3(top.x + 0.05, top.y, top.z + 0.05), ink)
	var y: float = g + 2.0
	while y < top.y:
		kit.block(Vector3(top.x - 0.3, y - 0.04, top.z - 0.04), Vector3(top.x + 0.3, y + 0.04, top.z + 0.04), ink)
		y += 2.0
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = kit.build(false)
	mi.material_override = style.material_plain()
	_target.add_child(mi)
	var label: Label3D = Label3D.new()
	label.text = "%d m" % int(round(h))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font = _label_font()
	label.font_size = 40
	label.pixel_size = 0.012
	label.outline_size = 10
	label.modulate = UiTheme.INK
	label.outline_modulate = UiTheme.CREAM
	label.position = top + Vector3(0, 0.8, 0)
	_target.add_child(label)


## The dashed line from a point under the ground up to the surface, and its
## depth: meters from the lowest corner of the tile, as the game counts it.
func _depth_line(at: Vector3, g: float) -> void:
	var w: World = park.world
	var tile: Vector2i = Vector2i(floori(at.x / World.TILE), floori(at.z / World.TILE))
	var depth: int = Underground.depth(w, tile, floori(at.y + 0.01))
	if depth < 1:
		depth = int(round(g - at.y))
	var kit: MeshKit = MeshKit.new()
	var ink: Color = style.color("ink")
	var y: float = at.y
	while y < g:
		var y1: float = minf(y + 0.6, g)
		kit.block(Vector3(at.x - 0.06, y, at.z - 0.06), Vector3(at.x + 0.06, y1, at.z + 0.06), ink)
		y += 1.0
	# A ring where the line meets the surface.
	ghost_ring(kit, Vector3(at.x, g + 0.08, at.z), 0.45, 0.3, ink)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = kit.build(false)
	mi.material_override = _overlay_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target.add_child(mi)
	var label: Label3D = Label3D.new()
	label.text = "%d m below ground" % depth
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font = _label_font()
	label.font_size = 40
	# About 20 px tall at the zoom it is made at, so it reads from far out.
	label.pixel_size = 0.012
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and cam.projection == Camera3D.PROJECTION_ORTHOGONAL and get_viewport().get_visible_rect().size.y > 0.0:
		var m_per_px: float = cam.size / get_viewport().get_visible_rect().size.y
		label.pixel_size = maxf(0.012, m_per_px * 20.0 / 40.0)
	label.outline_size = 10
	label.modulate = UiTheme.INK
	label.outline_modulate = UiTheme.CREAM
	label.position = Vector3(at.x, g + 1.2, at.z)
	_target.add_child(label)


static func ghost_ring(kit: MeshKit, at: Vector3, outer: float, inner: float, col: Color) -> void:
	var from: int = kit.size()
	_ring(kit, outer, inner, at.y, col)
	kit.transform_from(from, Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.z)))


## Tile outlines on the terrain: solid frame when ok; frame plus a cross when
## refused.
func _clear_marks(tiles: Array[Vector2i]) -> void:
	if tiles.is_empty() or park == null:
		return
	var kit: MeshKit = MeshKit.new()
	var amber: Color = style.color("mustard")
	var ink: Color = style.color("ink")
	var w: World = park.world
	var chip: MeshKit = MeshKit.new()
	_disc(chip, 0.55, -0.02, ink)
	_disc(chip, 0.45, -0.01, amber)
	_bar(chip, Vector2(-0.24, -0.24), Vector2(0.24, 0.24), 0.07, ink)
	_bar(chip, Vector2(-0.24, 0.24), Vector2(0.24, -0.24), 0.07, ink)
	var chip_mesh: ArrayMesh = chip.build(false)
	var chip_mat: StandardMaterial3D = StandardMaterial3D.new()
	chip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chip_mat.vertex_color_use_as_albedo = true
	chip_mat.no_depth_test = true
	chip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	chip_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	chip_mat.render_priority = 2
	for t: Vector2i in tiles:
		var c: Array[Vector3] = []
		for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			c.append(Vector3((t.x + k.x) * World.TILE, float(w.corner(t.x + k.x, t.y + k.y)) + 0.08, (t.y + k.y) * World.TILE))
		var center: Vector3 = (c[0] + c[1] + c[2] + c[3]) * 0.25
		for i: int in 4:
			var a: Vector3 = c[i]
			var b: Vector3 = c[(i + 1) % 4]
			var ai: Vector3 = a.lerp(center, 0.1)
			var bi: Vector3 = b.lerp(center, 0.1)
			for s: int in 5:
				var f0: float = float(s) / 5.0
				var f1: float = f0 + 0.12
				kit.quad_flat(a.lerp(b, f0), a.lerp(b, f1), ai.lerp(bi, f1), ai.lerp(bi, f0), amber, Vector3.UP)
		# Diagonal hatching across the tile.
		for h: int in 3:
			var f: float = (float(h) + 1.0) / 4.0
			var a2: Vector3 = c[0].lerp(c[1], f)
			var b2: Vector3 = c[0].lerp(c[3], f)
			var side: Vector3 = (b2 - a2).cross(Vector3.UP).normalized() * 0.07
			kit.quad_flat(a2 - side, b2 - side, b2 + side, a2 + side, amber, Vector3.UP)
		var mi_chip: MeshInstance3D = MeshInstance3D.new()
		mi_chip.mesh = chip_mesh
		mi_chip.material_override = chip_mat
		mi_chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi_chip.position = center + Vector3(0.0, 3.4, 0.0)
		mi_chip.scale = Vector3(1.9, 1.9, 1.9)
		_target.add_child(mi_chip)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = kit.build(false)
	mi.material_override = _overlay_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target.add_child(mi)


func _tile_marks(tiles: Array[Vector2i], ok: bool) -> void:
	if tiles.is_empty() or park == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _TileMarks.build(tiles, ok, style.color("cream"), style.color("red"), style.color("ink"), park.world).build(false)
	mi.material_override = _tiles_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target.add_child(mi)


## The tile marks' material: their own colors, over everything.
func _tiles_material() -> StandardMaterial3D:
	if _tiles_mat == null:
		_tiles_mat = StandardMaterial3D.new()
		_tiles_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tiles_mat.vertex_color_use_as_albedo = true
		_tiles_mat.no_depth_test = true
		_tiles_mat.render_priority = 1
	return _tiles_mat
