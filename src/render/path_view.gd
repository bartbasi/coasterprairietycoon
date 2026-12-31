# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Paths, queues, the public road, slopes, raised paths with supports, path
## items, the park gate and litter. Meshed per render chunk; a chunk is
## rebuilt only when the world marks it dirty.

const ModelCache = preload("res://src/render/model_cache.gd")
const TerrainView = preload("res://src/render/terrain_view.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const ShadowKit = preload("res://src/models/kit/shadow_kit.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")

const HALF: float = 1.7
const EDGE: float = 2.0
const DECK: float = 0.14
## A deck this far above the ground gets supports.
const RAISED: float = 0.7

## Litter pieces drawn per path piece, at most.
const LITTER_SLOTS: int = 6
const HIDDEN: Transform3D = Transform3D(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001), Vector3(0, -1000, 0))

var park: Park
## False builds the chunks at once on the main thread (ParkView.load_on_threads).
var threaded: bool = true
var style: ModelStyle
var models: ModelCache
## Lamp head points, for the night glow.
var lamp_points: PackedVector3Array = PackedVector3Array()
## The gate's own lamps, kept apart so a path rebuild keeps them lit.
var _gate_lamps: PackedVector3Array = PackedVector3Array()
var _chunks: Dictionary[Vector2i, Node3D] = {}
## Lamps, benches and bins draw lighter copies at middle zoom and rough small
## ones with no shadow far out (set_level()). Render chunk -> [near, middle,
## far] things.
var _things: Dictionary[Vector2i, Array] = {}
var _level: int = 0
## Model key -> [middle copy, far copy, shadow only copy], as kits (see
## _lighter_of()).
var _lighter: Dictionary[String, Array] = {}
## The things cast through a shadow only copy (lean_things): the same
## supports and items built with a ShadowKit, about a third of the
## triangles. Render chunk -> its copy, shown near and at middle zoom (far
## out nothing casts).
var _thing_shades: Dictionary[Vector2i, MeshInstance3D] = {}
## False: the things cast their own shadow, as before the copies (tests and
## before and after pictures).
static var lean_things: bool = true
var _lamps_by_chunk: Dictionary[Vector2i, PackedVector3Array] = {}
## Misters on queue edges (FEATURES F10) that work, per render chunk: where
## each stands, as path items stand. mist_version changes when any does.
var _mist_by_chunk: Dictionary[Vector2i, Array] = {}
var mist_version: int = 0
var _gate: MeshInstance3D
var _litter: MultiMeshInstance3D
var _litter_tick: int = -1000
## node id -> [block, drawn key, pass stamp].
var _litter_held: Dictionary[int, PackedInt32Array] = {}
var _litter_free: PackedInt32Array = PackedInt32Array()
var _litter_blocks: int = 0
var _litter_stamp: int = 0
var _litter_pal: PackedColorArray = PackedColorArray()


func setup(shown: Park, used_style: ModelStyle, cache: ModelCache) -> void:
	park = shown
	style = used_style
	models = cache
	for child: Node in get_children():
		child.queue_free()
	_drop_jobs()
	_chunks.clear()
	_things.clear()
	_thing_shades.clear()
	_merged.clear()
	_lamps_by_chunk.clear()
	_mist_by_chunk.clear()
	mist_version += 1
	_piece_cache.clear()
	_chunk_ids.clear()
	_bin_keys = PackedInt32Array()
	_bin_items_version = -1
	_bin_next = 0
	_bin_redo.clear()
	var w: World = park.world
	var all: Array[Vector2i] = []
	for cy: int in ceili(float(w.height) / TerrainView.RENDER_CHUNK):
		for cx: int in ceili(float(w.width) / TerrainView.RENDER_CHUNK):
			all.append(Vector2i(cx, cy))
	if threaded:
		_start_jobs(all)
	else:
		_rebuild_render_chunks(all)
	_doors_known = _doors.duplicate()
	_build_gate()
	_litter = MultiMeshInstance3D.new()
	_litter.name = "Litter"
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _litter_mesh()
	_litter.multimesh = mm
	_litter.material_override = style.material_plain()
	_litter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_litter)
	_litter_tick = -1000
	_litter_held.clear()
	_litter_free = PackedInt32Array()
	_litter_blocks = 0
	_litter_pal = PackedColorArray([style.color("cream"), style.color("red"), style.color("mustard"), style.color("white_paper")])
	_litter.custom_aabb = AABB(Vector3(0, -64, 0), Vector3(w.width * World.TILE, 256, w.height * World.TILE))


## World chunks changed in the path layer.
func rebuild_world_chunks(list: Array[Vector2i]) -> void:
	var rcs: Array[Vector2i] = []
	# Only pieces in the changed world chunks, and one tile round them, can
	# have changed: the world marks the chunk of every tile it changes, and
	# of the tiles beside a path it links or unlinks.
	var near: Array[Rect2i] = []
	for c: Vector2i in list:
		var rc: Vector2i = TerrainView.render_chunk_of(c)
		if not rcs.has(rc):
			rcs.append(rc)
		near.append(Rect2i(c * World.CHUNK - Vector2i.ONE, Vector2i(World.CHUNK + 2, World.CHUNK + 2)))
	_rebuild_render_chunks(rcs, near)
	var t: int = Time.get_ticks_usec()
	var terrain: Node = get_parent().get_node_or_null("Terrain") if get_parent() != null else null
	if terrain != null and terrain.has_method("refresh_cover"):
		terrain.call("refresh_cover", list)
	OpenProfile.lap("paths edit: ground cover", t)


## Rides, stalls or scenery changed in these world chunks. Of that layer the
## paths draw only the ride doors (a queue side stays open at one), so the
## path chunks rebuild only when a door came or went. The ground cover always
## regrows. A tree used to rebuild a whole path chunk.
func scenery_changed(list: Array[Vector2i]) -> void:
	_collect_doors()
	var same: bool = _doors_known.size() == _doors.size()
	if same:
		for k: Vector3i in _doors_known:
			if not _doors.has(k):
				same = false
				break
	_doors_known = _doors.duplicate()
	if not same:
		rebuild_world_chunks(list)
		return
	var terrain: Node = get_parent().get_node_or_null("Terrain") if get_parent() != null else null
	if terrain != null and terrain.has_method("refresh_cover"):
		terrain.call("refresh_cover", list)


## The doors as scenery_changed() last saw them. Its own copy, because a path
## rebuild between two calls also collects the doors.
var _doors_known: Dictionary[Vector3i, bool] = {}


## Called every frame. About once a game second it compares each path piece's
## litter with what is drawn, and rewrites only the pieces that changed. Each
## piece with litter owns a block of LITTER_SLOTS instances; unused slots are
## scaled to nothing. The instance buffer only grows, by doubling.
func update_litter() -> void:
	if park == null or _litter == null:
		return
	_merge_step()
	_bins_step()
	var tick: int = park.clock.tick
	if absi(tick - _litter_tick) < SimClock.TICKS_PER_SECOND:
		return
	_litter_tick = tick
	_litter_stamp += 1
	_check_signs()
	var seen: int = 0
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		var held: PackedInt32Array = _litter_held.get(id, PackedInt32Array())
		if n.litter + n.vomit <= 0:
			if not held.is_empty():
				_litter_free_block(id, held[0])
			continue
		var key: int = _litter_key(n)
		if held.is_empty():
			held = PackedInt32Array([_litter_take_block(), -1, 0])
		held[2] = _litter_stamp
		seen += 1
		if held[1] != key:
			held[1] = key
			_litter_write(n, held[0])
		_litter_held[id] = held
	# Pieces that were removed since the last pass.
	if _litter_held.size() > seen:
		var gone: Array[int] = []
		for id: int in _litter_held:
			if _litter_held[id][2] != _litter_stamp:
				gone.append(id)
		for id: int in gone:
			_litter_free_block(id, _litter_held[id][0])


static func _litter_key(n: PathNode) -> int:
	return ((n.z + 4096) << 12) | ((n.slope + 2) << 8) | (mini(n.vomit, 15) << 4) | mini(n.litter, 15)


func _litter_take_block() -> int:
	if not _litter_free.is_empty():
		var b: int = _litter_free[_litter_free.size() - 1]
		_litter_free.remove_at(_litter_free.size() - 1)
		return b
	var b2: int = _litter_blocks
	_litter_blocks += 1
	var mm: MultiMesh = _litter.multimesh
	var need: int = _litter_blocks * LITTER_SLOTS
	if need > mm.instance_count:
		# Growing resets the buffer: every slot is hidden again and the pieces
		# already drawn are written back from the park. Only per instance
		# calls: reading or setting the whole buffer makes the next instance
		# call wait for the graphics card (25 ms seen in a busy park).
		var old_count: int = mm.instance_count
		mm.instance_count = maxi(need, maxi(64, old_count * 2))
		for i: int in mm.instance_count:
			mm.set_instance_transform(i, HIDDEN)
		for id: int in _litter_held:
			var n: PathNode = park.world.paths.node(id)
			if n != null:
				_litter_write(n, _litter_held[id][0])
	mm.visible_instance_count = _litter_blocks * LITTER_SLOTS
	return b2


func _litter_free_block(id: int, block: int) -> void:
	var mm: MultiMesh = _litter.multimesh
	for k: int in LITTER_SLOTS:
		mm.set_instance_transform(block * LITTER_SLOTS + k, HIDDEN)
	_litter_free.append(block)
	_litter_held.erase(id)


func _litter_write(n: PathNode, block: int) -> void:
	var mm: MultiMesh = _litter.multimesh
	var count: int = mini(n.litter + n.vomit, LITTER_SLOTS)
	var c: Vector3 = n.center()
	for k: int in LITTER_SLOTS:
		var slot: int = block * LITTER_SLOTS + k
		if k >= count:
			mm.set_instance_transform(slot, HIDDEN)
			continue
		var h: int = hash(n.id * 31 + k)
		var off: Vector3 = Vector3(float(h & 255) / 255.0 - 0.5, 0.0, float((h >> 8) & 255) / 255.0 - 0.5) * 2.6
		var p: Vector3 = c + off
		p.y = _deck_height(n, off.x, off.z) + DECK + 0.02
		mm.set_instance_transform(slot, Transform3D(Basis(Vector3.UP, float((h >> 16) & 255) * 0.0246), p))
		var is_vomit: bool = k >= n.litter
		mm.set_instance_color(slot, style.color("sage_dark") if is_vomit else _litter_pal[(h >> 4) % _litter_pal.size()])


## near: when given, only pieces whose tile lies in one of these rectangles
## are looked at again; the others keep what they were.
func _rebuild_render_chunks(rcs: Array[Vector2i], near: Array[Rect2i] = []) -> void:
	if rcs.is_empty():
		return
	# Each step timed when a bench turns OpenProfile on.
	var t: int = Time.get_ticks_usec()
	# A signpost whose arrows changed is made again too, wherever it stands:
	# _check_signs() compares with _signs, so it would never see the change.
	var old_signs: Dictionary[Vector2i, Array] = _signs
	_signs = _scan_signs()
	var moved: Array[Vector2i] = []
	for at: Vector2i in _signs:
		if _sign_sig(_signs[at]) != _sign_sig(old_signs.get(at, [])):
			moved.append(at)
	for at: Vector2i in old_signs:
		if not _signs.has(at):
			moved.append(at)
	if not moved.is_empty():
		rcs = rcs.duplicate()
		near = near.duplicate()
		for at: Vector2i in moved:
			@warning_ignore("integer_division")
			var src: Vector2i = Vector2i(at.x / TerrainView.RENDER_CHUNK, at.y / TerrainView.RENDER_CHUNK)
			if not rcs.has(src):
				rcs.append(src)
			if not near.is_empty():
				near.append(Rect2i(at, Vector2i.ONE))
	var buckets: Dictionary[Vector2i, Array] = {}
	_collect_doors()
	for rc: Vector2i in rcs:
		buckets[rc] = []
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		@warning_ignore("integer_division")
		var rc: Vector2i = Vector2i(n.tile.x / TerrainView.RENDER_CHUNK, n.tile.y / TerrainView.RENDER_CHUNK)
		if buckets.has(rc):
			buckets[rc].append(n)
	t = OpenProfile.lap("paths edit: signs, doors, sorting", t)
	for rc: Vector2i in rcs:
		_scan_mist(rc, buckets[rc])
		var pieces: Array = []
		t = OpenProfile.lap("paths edit: signs, doors, sorting", t)
		# The pieces that changed are made together on worker threads.
		var redo: Array[PathNode] = []
		var redo_at: PackedInt32Array = PackedInt32Array()
		for v: Variant in buckets[rc]:
			var n: PathNode = v as PathNode
			var held: Array = _piece_cache.get(n.id, [])
			if not held.is_empty() and not near.is_empty() and not _in_any(n.tile, near):
				pieces.append(held)
				continue
			var key: Array = _piece_key(n)
			if held.is_empty() or held[0] != key:
				redo.append(n)
				redo_at.append(pieces.size())
				_warm_items(n)
			pieces.append(held)
		t = OpenProfile.lap("paths edit: keys", t)
		var made: Array = _make_pieces(redo)
		for i: int in redo.size():
			pieces[redo_at[i]] = made[i]
		t = OpenProfile.lap("paths edit: changed pieces", t)
		_keep_pieces(rc, pieces)
		if not _patch(rc, pieces):
			var kits: Array = _join_pieces(pieces)
			t = OpenProfile.lap("paths edit: joining", t)
			_chunk_put(rc, kits, pieces)
		t = OpenProfile.lap("paths edit: meshes", t)
	lamp_points = _gate_lamps.duplicate()
	for rc: Vector2i in _lamps_by_chunk:
		lamp_points.append_array(_lamps_by_chunk[rc])
	OpenProfile.lap("paths edit: signs, doors, sorting", t)


## Fewer changed pieces than this are made on the main thread: starting
## workers costs more.
const PIECES_ON_WORKERS: int = 8


## _piece_held() of each node, in order. Many at once are made on worker
## threads and waited for here, so the change still shows this frame. Their
## path item models must be made first (_warm_items()).
func _make_pieces(nodes: Array[PathNode]) -> Array:
	var out: Array = []
	out.resize(nodes.size())
	if nodes.size() < PIECES_ON_WORKERS:
		for i: int in nodes.size():
			out[i] = _piece_held(nodes[i])
		return out
	# Each thread fills its own list; the outer list is not written to.
	for i: int in nodes.size():
		out[i] = []
	var make: Callable = func(i: int) -> void:
		(out[i] as Array).append_array(_piece_held(nodes[i]))
	var task: int = WorkerThreadPool.add_group_task(make, nodes.size(), -1, true, "Path pieces")
	while not WorkerThreadPool.is_group_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_usec(50)
	WorkerThreadPool.wait_for_group_task_completion(task)
	return out


static func _in_any(tile: Vector2i, rects: Array[Rect2i]) -> bool:
	for r: Rect2i in rects:
		if r.has_point(tile):
			return true
	return false


## Draws every chunk again from scratch, joined whole (tests and pictures
## that switch lean_things).
func redraw_all() -> void:
	_merged.clear()
	var all: Array[Vector2i] = []
	all.assign(_chunks.keys())
	_rebuild_render_chunks(all)


## A render chunk's path pieces built on a worker thread.
class _PathJob:
	extends RefCounted
	var rc: Vector2i
	var nodes: Array = []
	var make: Callable
	var out: Array = []
	var task: int = -1

	func run() -> void:
		for v: Variant in nodes:
			out.append(make.call(v as PathNode))


## Path chunks still building for the park being opened.
var _jobs: Array[_PathJob] = []


## Starts building these render chunks on worker threads. Every path item
## model is made here first, so the threads only read the caches.
func _start_jobs(rcs: Array[Vector2i]) -> void:
	_drop_jobs()
	_signs = _scan_signs()
	_collect_doors()
	var buckets: Dictionary[Vector2i, Array] = {}
	for rc: Vector2i in rcs:
		buckets[rc] = []
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		@warning_ignore("integer_division")
		var rc: Vector2i = Vector2i(n.tile.x / TerrainView.RENDER_CHUNK, n.tile.y / TerrainView.RENDER_CHUNK)
		if buckets.has(rc):
			buckets[rc].append(n)
		_warm_items(n)
	for rc: Vector2i in rcs:
		_scan_mist(rc, buckets[rc])
		_chunk_put(rc, [])
		if buckets[rc].is_empty():
			continue
		var job: _PathJob = _PathJob.new()
		job.rc = rc
		job.nodes = buckets[rc]
		job.make = _piece_held
		# High priority: the park waits for these, not behind the ride models.
		job.task = WorkerThreadPool.add_task(job.run, true, "Path chunk")
		_jobs.append(job)


## Waits for the path chunks _start_jobs() started and puts them up. ParkView
## calls it at the end of show_park(), before the park moves on.
func finish_prepared() -> void:
	for job: _PathJob in _jobs:
		ModelCache.wait_task(job.task)
		_keep_pieces(job.rc, job.out)
		_chunk_put(job.rc, _join_pieces(job.out), job.out)
	_jobs.clear()
	lamp_points = _gate_lamps.duplicate()
	for rc: Vector2i in _lamps_by_chunk:
		lamp_points.append_array(_lamps_by_chunk[rc])


func _drop_jobs() -> void:
	for job: _PathJob in _jobs:
		ModelCache.wait_task(job.task)
	_jobs.clear()
	if _merge_job != null:
		ModelCache.wait_task(_merge_job.task)
		_merge_job = null


func _exit_tree() -> void:
	_drop_jobs()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_jobs()


## Makes the models a path piece's items use, and their lighter copies, so
## _items() finds them all in the caches.
func _warm_items(n: PathNode) -> void:
	for d: int in mini(4, n.items.size()):
		var item: String = n.items[d]
		if item.is_empty():
			continue
		var def: SceneryDef = park.defs.scenery_item(item) if park.defs != null else null
		var model_id: String = def.model if def != null else item
		var params: Dictionary = def.model_params if def != null else {}
		params = _sign_turned(n, d, def, params)
		if d < n.item_broken.size() and n.item_broken[d] != 0:
			params = params.duplicate()
			params["broken"] = true
		var m: ModelResult = models.get_model(model_id, params, Vector3(1, 1, 1))
		models.arrays_of(model_id, params, Vector3(1, 1, 1))
		if m != null and m.mesh != null and not models.is_missing(model_id):
			_lighter_of(model_id, params, m)
			if def != null and def.role == "bin" and not params.has("broken"):
				# Both fill looks, so a worker never has to build one.
				for f: int in [1, 2]:
					var full: Dictionary = params.duplicate()
					full["fill"] = f
					models.get_model(model_id, full, Vector3(1, 1, 1))
					models.arrays_of(model_id, full, Vector3(1, 1, 1))
			if not params.has("broken"):
				# The broken look starts building on a worker now, so the
				# frame an item breaks does not build it.
				var gone: Dictionary = params.duplicate()
				gone["broken"] = true
				models.request(model_id, gone, Vector3(1, 1, 1))
				gone["shadow"] = true
				models.request(model_id, gone, Vector3(1, 1, 1))


## The middle, far and shadow only copies of a path item's model as kits,
## made once per model. They read meshes back, so the main thread makes them
## (_warm_items() before the setup's threads start). The shadow copy is the
## model built with a ShadowKit (params "shadow"), or the middle copy for a
## model whose builder has none.
func _lighter_of(model_id: String, params: Dictionary, m: ModelResult) -> Array:
	var key: String = model_id + "|" + JSON.stringify(params, "", true)
	if _lighter.has(key):
		return _lighter[key]
	var t: int = Time.get_ticks_usec()
	# The copies keep their triangle lists for _kit_of() just below.
	MeshKit.keep_lists(true)
	var mid: ArrayMesh = MeshFar.tiny(m.mesh, 0.12)
	var far: ArrayMesh = MeshFar.tiny(m.mesh, 0.3)
	MeshKit.keep_lists(false)
	var sp: Dictionary = params.duplicate()
	sp["shadow"] = true
	t = OpenProfile.lap("item looks: middle copy", t)
	var sm: ModelResult = models.get_model(model_id, sp, Vector3(1, 1, 1))
	t = OpenProfile.lap("item looks: shadow model", t)
	var shade: ArrayMesh = mid
	if sm != null and sm.mesh != null and MeshFar.triangles(sm.mesh) < MeshFar.triangles(m.mesh):
		shade = sm.mesh
	_lighter[key] = [_kit_of(mid), _kit_of(far), _kit_of(shade)]
	OpenProfile.lap("item looks: far copy and kits", t)
	return _lighter[key]


## Each path piece's own meshes, kept between rebuilds: node id -> [key,
## pieces] (see _piece_key() and _piece_kits()). A chunk rebuild makes only
## the pieces whose key changed and joins the rest, so building one path
## piece no longer remakes the whole chunk.
var _piece_cache: Dictionary[int, Array] = {}
## Render chunk -> node ids last drawn in it, to drop the cache of pieces
## that are gone.
var _chunk_ids: Dictionary[Vector2i, PackedInt32Array] = {}


## Everything a piece's meshes are made from: the piece itself, which sides
## are joined, how each side of a queue looks (joins, ride doors and paths
## next to it), its items and the ground corners round its tile. Two equal
## keys give the same meshes. Only reads, so the setup's threads call it.
func _piece_key(n: PathNode) -> Array:
	var sides: PackedStringArray = PackedStringArray()
	for d: int in 4:
		sides.append(queue_side_look(n, d) if n.kind == PathNode.KIND_QUEUE else ("1" if n.links[d] != 0 else "0"))
	var ground: PackedInt32Array = PackedInt32Array()
	var w: World = park.world
	for cy: int in range(n.tile.y - 1, n.tile.y + 3):
		for cx: int in range(n.tile.x - 1, n.tile.x + 3):
			ground.append(w.corner(clampi(cx, 0, w.width), clampi(cy, 0, w.height)))
	return [n.id, n.tile, n.z, n.slope, n.kind, n.style, sides, n.items.duplicate(), n.item_broken.duplicate(), ground, _signs.get(n.tile, []), _bin_fills(n)]


## One piece's meshes: [raised, deck, rails, supports, items near, middle,
## far, lamp points, rails' light shadow copy, supports' and items' shadow
## copy]. Only reads, like _chunk_kits().
func _piece_kits(n: PathNode) -> Array:
	var deck: MeshKit = MeshKit.new()
	var rails: MeshKit = MeshKit.new()
	var supports: MeshKit = MeshKit.new()
	var items: MeshKit = MeshKit.new()
	var items_mid: MeshKit = MeshKit.new()
	var items_far: MeshKit = MeshKit.new()
	var lamps: PackedVector3Array = PackedVector3Array()
	_deck(deck, n)
	var rails_shadow: MeshKit = MeshKit.new()
	_rails(rails, n)
	_rails(rails_shadow, n, true)
	_supports(supports, n)
	var shade: MeshKit = ShadowKit.new()
	_supports(shade, n)
	_items(items, n, lamps, items_mid, items_far, shade)
	return [_is_raised(n), deck, rails, supports, items, items_mid, items_far, lamps, rails_shadow, shade]


## [key, pieces] of one piece, for the setup's threads.
func _piece_held(n: PathNode) -> Array:
	return [_piece_key(n), _piece_kits(n)]


## Remembers the pieces now drawn in a chunk and forgets the cache of pieces
## that were there before and are not now.
func _keep_pieces(rc: Vector2i, pieces: Array) -> void:
	var ids: PackedInt32Array = PackedInt32Array()
	for held: Array in pieces:
		var id: int = int((held[0] as Array)[0])
		ids.append(id)
		_piece_cache[id] = held
	for id: int in _chunk_ids.get(rc, PackedInt32Array()):
		if not ids.has(id) and _piece_cache.has(id):
			var key: Array = _piece_cache[id][0]
			# A piece that moved to another chunk keeps its cache there.
			@warning_ignore("integer_division")
			var at: Vector2i = Vector2i((key[1] as Vector2i).x / TerrainView.RENDER_CHUNK, (key[1] as Vector2i).y / TerrainView.RENDER_CHUNK)
			if at == rc:
				_piece_cache.erase(id)
	_chunk_ids[rc] = ids


## The kits _chunk_put() takes, joined from the pieces in their order. The
## same vertices in the same order as _chunk_kits() makes.
static func _join_pieces(pieces: Array) -> Array:
	if pieces.is_empty():
		return []
	var flat: MeshKit = MeshKit.new()
	var casting: MeshKit = MeshKit.new()
	var things: MeshKit = MeshKit.new()
	var things_mid: MeshKit = MeshKit.new()
	var things_far: MeshKit = MeshKit.new()
	var shadow: MeshKit = MeshKit.new()
	var thing_shade: MeshKit = MeshKit.new()
	var lamps: PackedVector3Array = PackedVector3Array()
	var ranges: Dictionary[int, PackedInt32Array] = {}
	# The kits in mesh slot order (SLOTS).
	var slots: Array[MeshKit] = [flat, casting, shadow, things, things_mid, things_far, thing_shade]
	for held: Array in pieces:
		var p: Array = held[1]
		var at: PackedInt32Array = PackedInt32Array()
		for kit: MeshKit in slots:
			at.append(kit.verts.size())
		(casting if bool(p[0]) else flat).append_kit(p[1] as MeshKit)
		if bool(p[0]):
			shadow.append_kit(p[1] as MeshKit)
		casting.append_kit(p[2] as MeshKit)
		shadow.append_kit(p[8] as MeshKit)
		for k: int in 3:
			var into: MeshKit = [things, things_mid, things_far][k]
			into.append_kit(p[3] as MeshKit)
			into.append_kit(p[4 + k] as MeshKit)
		lamps.append_array(p[7] as PackedVector3Array)
		thing_shade.append_kit(p[9] as MeshKit)
		var span: PackedInt32Array = PackedInt32Array()
		for i: int in slots.size():
			span.append(at[i])
			span.append(slots[i].verts.size() - at[i])
		ranges[int((held[0] as Array)[0])] = span
	return [flat, casting, things, things_mid, things_far, lamps, shadow, thing_shade, ranges]


## One render chunk's path pieces as kits: [paving, shadow casting, things
## near, middle, far, lamp points, decks' and rails' shadow copy, things'
## shadow copy], each piece made afresh. Tests compare it
## with the kept pieces (_join_pieces()).
func _chunk_kits(nodes: Array) -> Array:
	var flat: MeshKit = MeshKit.new()
	var casting: MeshKit = MeshKit.new()
	var things: MeshKit = MeshKit.new()
	var things_mid: MeshKit = MeshKit.new()
	var things_far: MeshKit = MeshKit.new()
	var shadow: MeshKit = MeshKit.new()
	var thing_shade: MeshKit = MeshKit.new()
	var lamps: PackedVector3Array = PackedVector3Array()
	for v: Variant in nodes:
		var n: PathNode = v as PathNode
		_deck(casting if _is_raised(n) else flat, n)
		if _is_raised(n):
			_deck(shadow, n)
		_rails(casting, n)
		_rails(shadow, n, true)
		_supports(things, n)
		_supports(things_mid, n)
		_supports(things_far, n)
		var shade: MeshKit = ShadowKit.new()
		_supports(shade, n)
		_items(things, n, lamps, things_mid, things_far, shade)
		thing_shade.append_kit(shade)
	return [flat, casting, things, things_mid, things_far, lamps, shadow, thing_shade]


## The mesh slots of a chunk, in the order _chunk_meshes() makes them:
## paving, shadow casting decks and rails, their shadow copy, things near,
## middle and far, and the things' shadow copy.
const SLOTS: int = 7
## A change of more pieces than this in one chunk draws the whole chunk again
## at once instead of patching it.
const PATCH_MOST: int = 80
## Frames a patched chunk stays unchanged before it is joined again on a
## worker thread.
const MERGE_QUIET: int = 45


## What a render chunk's joined meshes hold, so a change patches them instead
## of joining the whole chunk again (see _patch()).
class _Merged:
	extends RefCounted
	## ArrayMesh or null per slot (SLOTS).
	var meshes: Array = []
	## Node id -> [first vertex, vertex count] per slot, in the joined meshes.
	var ranges: Dictionary[int, PackedInt32Array] = {}
	## Node id -> the piece (held, see _piece_cache) the joined meshes show.
	var held: Dictionary[int, Array] = {}
	## Pieces taken out of the joined meshes (their corners all at one point).
	var hidden: Dictionary[int, bool] = {}
	## The pieces drawn by the patch layers now, and the layer of each.
	var patch_held: Dictionary[int, Array] = {}
	var layer_of: Dictionary[int, _Layer] = {}
	## The patch layers, oldest first, and the newest one's node (null when
	## there is none).
	var layers: Array[_Layer] = []
	var patch: Node3D = null
	## Every piece of the chunk now, in order: what a join would take.
	var pieces: Array = []
	var version: int = 0
	var quiet: int = 0


## One patch of a chunk: the pieces one change drew, joined on their own.
## A later change takes a piece out of it the way pieces leave the joined
## meshes (_zero_span()), so each change draws only its own pieces.
class _Layer:
	extends RefCounted
	var node: Node3D
	var levels: Array = []
	var shade: MeshInstance3D = null
	var meshes: Array = []
	var ranges: Dictionary[int, PackedInt32Array] = {}
	## How many of its pieces it still shows.
	var live: int = 0


## Patch layers a chunk holds at most: one more folds them all into one
## (every patched piece joined again, costly). Bins leave room for edits:
## they wait for the quiet join at BIN_LAYERS.
const PATCH_LAYERS: int = 16


## Render chunk -> its _Merged.
var _merged: Dictionary[Vector2i, _Merged] = {}


## A patched chunk being joined again on a worker thread.
class _MergeJob:
	extends RefCounted
	var rc: Vector2i
	## The chunk record and its version when the join started. A chunk drawn
	## whole since has a new record whose versions count from 0 again, so the
	## record itself must be the same too.
	var record: RefCounted
	var version: int = 0
	var pieces: Array = []
	var join: Callable
	var make: Callable
	var kits: Array = []
	var meshes: Array = []
	var task: int = -1

	func run() -> void:
		kits = join.call(pieces)
		meshes = make.call(kits)


var _merge_job: _MergeJob = null


## The meshes of one chunk's kits, per slot (null where empty). Pure, so a
## worker thread may make them.
static func _chunk_meshes(kits: Array) -> Array:
	var out: Array = []
	out.resize(SLOTS)
	if kits.is_empty():
		return out
	var flat: MeshKit = kits[0]
	var casting: MeshKit = kits[1]
	var shadow: MeshKit = kits[6]
	var thing_shade: MeshKit = kits[7]
	if flat.tri_count() > 0:
		out[0] = flat.build(false)
	if casting.tri_count() > 0:
		out[1] = casting.build(false)
		if shadow.tri_count() > 0:
			out[2] = shadow.build(false)
	if (kits[2] as MeshKit).tri_count() > 0:
		for k: int in 3:
			out[3 + k] = (kits[2 + k] as MeshKit).build()
		if lean_things and thing_shade.tri_count() > 0:
			out[6] = _corners_mesh(thing_shade.verts)
	return out


## Puts a chunk's meshes up under node: the paving, what casts a shadow and
## the things at three levels. Returns [things levels, things' shadow copy
## or null].
func _put_meshes(node: Node3D, meshes: Array) -> Array:
	if meshes[0] != null:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Paving"
		mi.mesh = meshes[0]
		mi.material_override = style.material_plain()
		# Puddles and rain rings lie on the paving only (weather.gdshaderinc).
		mi.set_instance_shader_parameter("w_paving", 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	if meshes[1] != null:
		var ci: MeshInstance3D = MeshInstance3D.new()
		ci.name = "Casting"
		ci.mesh = meshes[1]
		ci.material_override = style.material_plain()
		ci.set_instance_shader_parameter("w_paving", 1.0)
		node.add_child(ci)
		# Raised decks and rails cast through a lighter copy: the same decks,
		# rails with three sides (_rails(low)), the same reach.
		if meshes[2] != null:
			ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var si: MeshInstance3D = MeshInstance3D.new()
			si.name = "CastingShadow"
			si.mesh = meshes[2]
			si.material_override = style.material_plain()
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			node.add_child(si)
	var levels: Array = []
	var shade: MeshInstance3D = null
	if meshes[3] != null:
		for k: int in 3:
			var ti: MeshInstance3D = MeshInstance3D.new()
			ti.name = "Things_%d" % k
			ti.mesh = meshes[3 + k]
			ti.material_override = style.material()
			if k == 2:
				ti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ti.visible = k == _level
			node.add_child(ti)
			levels.append(ti)
		if meshes[6] != null:
			shade = MeshInstance3D.new()
			shade.name = "ThingsShadow"
			shade.mesh = meshes[6]
			shade.material_override = style.material_plain()
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visible = _level < 2
			node.add_child(shade)
			for k: int in 2:
				(levels[k] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [levels, shade]


## Puts up one render chunk from _join_pieces() (or _chunk_kits()) of
## pieces, with its meshes made here unless given (a worker made them).
func _chunk_put(rc: Vector2i, kits: Array, pieces: Array = [], meshes: Array = []) -> void:
	if _chunks.has(rc):
		# Hidden at once: queue_free() takes it away only after this frame's
		# drawing is set up.
		_chunks[rc].visible = false
		_chunks[rc].queue_free()
		_chunks.erase(rc)
	_things.erase(rc)
	_thing_shades.erase(rc)
	_lamps_by_chunk.erase(rc)
	_merged.erase(rc)
	if kits.is_empty():
		return
	if meshes.is_empty():
		meshes = _chunk_meshes(kits)
	var node: Node3D = Node3D.new()
	node.name = "Paths_%d_%d" % [rc.x, rc.y]
	add_child(node)
	_chunks[rc] = node
	_lamps_by_chunk[rc] = kits[5]
	var put: Array = _put_meshes(node, meshes)
	if not (put[0] as Array).is_empty():
		_things[rc] = put[0]
	if put[1] != null:
		_thing_shades[rc] = put[1]
	if kits.size() > 8 and not pieces.is_empty():
		var m: _Merged = _Merged.new()
		m.meshes = meshes
		m.ranges = kits[8]
		m.pieces = pieces
		for held: Array in pieces:
			m.held[int((held[0] as Array)[0])] = held
		_merged[rc] = m


## Shows a chunk's change without joining it all again: the pieces that
## changed or went are taken out of the joined meshes (their corners moved
## to one point, a small upload), and the pieces that changed or came are
## drawn by a new patch layer of their own, in the same frame. A piece drawn
## by an older layer leaves it the same way, so a change costs only its own
## pieces however many came before it. False when the
## chunk has no joined meshes yet or too much changed: then it is joined
## again whole. A quiet chunk is joined again on a worker (_merge_step()).
func _patch(rc: Vector2i, pieces: Array) -> bool:
	var m: _Merged = _merged.get(rc)
	if m == null or not _chunks.has(rc):
		return false
	var now: Dictionary[int, bool] = {}
	var show: Array = []
	var replaced: int = 0
	for held: Array in pieces:
		var id: int = int((held[0] as Array)[0])
		now[id] = true
		if m.patch_held.has(id):
			if is_same(m.patch_held[id], held):
				continue
			replaced += 1
		elif not m.hidden.has(id) and m.held.has(id) and is_same(m.held[id], held):
			continue
		show.append(held)
	var gone: PackedInt32Array = PackedInt32Array()
	for id: int in m.patch_held:
		if not now.has(id):
			gone.append(id)
	for id: int in m.ranges:
		if not now.has(id) and not m.hidden.has(id) and not m.patch_held.has(id):
			gone.append(id)
	# The pieces patched once this change is in.
	var patched: int = m.patch_held.size() - replaced + show.size()
	for id: int in gone:
		if m.patch_held.has(id):
			patched -= 1
	if patched > PATCH_MOST:
		return false
	m.pieces = pieces
	if show.is_empty() and gone.is_empty():
		# Nothing that is drawn changed (litter alone marks a chunk).
		return true
	for held: Array in show:
		_take_out(m, int((held[0] as Array)[0]))
	for id: int in gone:
		_take_out(m, id)
	if not show.is_empty():
		if m.layers.size() >= PATCH_LAYERS:
			# Too many layers: every patched piece into one, in chunk order.
			var all: Array = []
			for held: Array in pieces:
				if m.patch_held.has(int((held[0] as Array)[0])):
					all.append(held)
			all.append_array(show)
			_free_layers(m)
			show = all
		_add_layer(m, rc, show)
	var lamps: PackedVector3Array = PackedVector3Array()
	for held: Array in pieces:
		lamps.append_array((held[1] as Array)[7] as PackedVector3Array)
	_lamps_by_chunk[rc] = lamps
	m.version += 1
	m.quiet = 0
	return true


## Takes a piece out of what draws it now: its patch layer, or the joined
## meshes.
func _take_out(m: _Merged, id: int) -> void:
	if m.layer_of.has(id):
		var layer: _Layer = m.layer_of[id]
		_zero_span(layer.meshes, layer.ranges[id])
		layer.live -= 1
		m.layer_of.erase(id)
		m.patch_held.erase(id)
		if layer.live <= 0:
			layer.node.visible = false
			layer.node.queue_free()
			m.layers.erase(layer)
			m.patch = m.layers.back().node if not m.layers.is_empty() else null
	elif m.ranges.has(id) and not m.hidden.has(id):
		_hide_piece(m, id)


## A new patch layer drawing these pieces.
func _add_layer(m: _Merged, rc: Vector2i, show: Array) -> void:
	var kits: Array = _join_pieces(show)
	var layer: _Layer = _Layer.new()
	layer.node = Node3D.new()
	layer.node.name = "Patch"
	_chunks[rc].add_child(layer.node)
	layer.meshes = _chunk_meshes(kits)
	var put: Array = _put_meshes(layer.node, layer.meshes)
	layer.levels = put[0]
	layer.shade = put[1]
	layer.ranges = kits[8]
	layer.live = show.size()
	for held: Array in show:
		var id: int = int((held[0] as Array)[0])
		m.patch_held[id] = held
		m.layer_of[id] = layer
	m.layers.append(layer)
	m.patch = layer.node


func _free_layers(m: _Merged) -> void:
	for layer: _Layer in m.layers:
		layer.node.visible = false
		layer.node.queue_free()
	m.layers.clear()
	m.layer_of.clear()
	m.patch_held.clear()
	m.patch = null


## Takes a piece out of a chunk's joined meshes: every corner of its
## triangles goes to one point, so they draw nothing.
func _hide_piece(m: _Merged, id: int) -> void:
	m.hidden[id] = true
	_zero_span(m.meshes, m.ranges[id])


## Moves every corner of one piece's triangles (span: first vertex and count
## per slot) in these meshes to one point.
static func _zero_span(meshes: Array, span: PackedInt32Array) -> void:
	for slot: int in SLOTS:
		var count: int = span[slot * 2 + 1]
		var mesh: ArrayMesh = meshes[slot] as ArrayMesh
		if count <= 0 or mesh == null:
			continue
		var format: int = mesh.surface_get_format(0)
		var total: int = mesh.surface_get_array_len(0)
		var stride: int = RenderingServer.mesh_surface_get_format_vertex_stride(format, total)
		var offset: int = RenderingServer.mesh_surface_get_format_offset(format, total, RenderingServer.ARRAY_VERTEX)
		var zeros: PackedByteArray = PackedByteArray()
		zeros.resize(count * stride)
		RenderingServer.mesh_surface_update_vertex_region(mesh.get_rid(), 0, offset + span[slot * 2] * stride, zeros)


## Joins a patched chunk again once it has been quiet for MERGE_QUIET
## frames: on a worker thread, one chunk at a time, swapped in whole in one
## frame, and only if nothing changed meanwhile. Called every frame.
func _merge_step() -> void:
	if _merge_job != null:
		if not WorkerThreadPool.is_task_completed(_merge_job.task):
			return
		ModelCache.wait_task(_merge_job.task)
		var job: _MergeJob = _merge_job
		_merge_job = null
		var m: _Merged = _merged.get(job.rc)
		if m != null and is_same(m, job.record) and m.version == job.version and _chunks.has(job.rc):
			_chunk_put(job.rc, job.kits, job.pieces, job.meshes)
		return
	for rc: Vector2i in _merged:
		var m: _Merged = _merged[rc]
		if m.patch == null and m.hidden.is_empty():
			continue
		m.quiet += 1
		if m.quiet < MERGE_QUIET:
			continue
		var job: _MergeJob = _MergeJob.new()
		job.rc = rc
		job.record = m
		job.version = m.version
		job.pieces = m.pieces.duplicate()
		job.join = _join_pieces
		job.make = _chunk_meshes
		job.task = WorkerThreadPool.add_task(job.run, false, "Path chunk join")
		_merge_job = job
		return


## Waits until the join running on a worker has ended, without taking it
## up: the next _merge_step() does (tests).
func _merge_job_wait() -> void:
	if _merge_job == null:
		return
	while not WorkerThreadPool.is_task_completed(_merge_job.task):
		RenderingServer.force_sync()
		OS.delay_usec(100)


## Joins every patched chunk again at once (tests and benches).
func merge_now() -> void:
	if _merge_job != null:
		ModelCache.wait_task(_merge_job.task)
		_merge_job = null
	for rc: Vector2i in _merged.keys():
		var m: _Merged = _merged[rc]
		if m.patch != null or not m.hidden.is_empty():
			_chunk_put(rc, _join_pieces(m.pieces), m.pieces)


## The pieces each chunk draws now: chunk -> node id -> how many times it is
## drawn (joined and not hidden, plus patched). For tests.
func drawn_pieces() -> Dictionary[Vector2i, Dictionary]:
	var out: Dictionary[Vector2i, Dictionary] = {}
	for rc: Vector2i in _merged:
		var m: _Merged = _merged[rc]
		var counts: Dictionary[int, int] = {}
		for id: int in m.held:
			if not m.hidden.has(id):
				counts[id] = counts.get(id, 0) + 1
		for id: int in m.patch_held:
			counts[id] = counts.get(id, 0) + 1
		out[rc] = counts
	return out


## True when every piece a chunk draws is the piece as it is now (_piece_cache).
func drawn_current() -> bool:
	for rc: Vector2i in _merged:
		var m: _Merged = _merged[rc]
		for id: int in m.held:
			if not m.hidden.has(id) and not is_same(m.held[id], _piece_cache.get(id, [])):
				return false
		for id: int in m.patch_held:
			if not is_same(m.patch_held[id], _piece_cache.get(id, [])):
				return false
	return true


## A mesh of the corners alone: what a shadow only copy needs.
static func _corners_mesh(corners: PackedVector3Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	var mesh: ArrayMesh = MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])
	return mesh


## 0 near, 1 middle zoom, 2 far out (rough copies, no shadow).
func set_level(level: int) -> void:
	if level == _level:
		return
	_level = level
	for rc: Vector2i in _things:
		var levels: Array = _things[rc]
		for k: int in levels.size():
			(levels[k] as MeshInstance3D).visible = k == level
	for rc: Vector2i in _thing_shades:
		_thing_shades[rc].visible = level < 2
	for rc: Vector2i in _merged:
		var m: _Merged = _merged[rc]
		for layer: _Layer in m.layers:
			for k: int in layer.levels.size():
				(layer.levels[k] as MeshInstance3D).visible = k == level
			if layer.shade != null:
				layer.shade.visible = level < 2


## Height of the deck surface at a local offset from the tile center.
static func _deck_height(n: PathNode, lx: float, lz: float) -> float:
	var base: float = float(n.z)
	if n.slope < 0:
		return base
	var d: Vector2i = World.DIRS[n.slope]
	# 0 at the low edge, 1 at the high edge.
	var t: float = ((lx * d.x + lz * d.y) / World.TILE) + 0.5
	return base + 2.0 * clampf(t, 0.0, 1.0)


## Paving look per path style (DESIGN 5.7): pattern, main color, second color
## and joint color. Patterns: grid4, grid3, brick, planks, speckle, checker.
const PATH_LOOKS: Dictionary[String, Array] = {
	"paved": ["grid4", "paving", "paving", "paving_joint"],
	"gravel": ["speckle", "sand", "stone_dark", "stone_dark"],
	"brick": ["brick", "coral", "orange", "warm_white"],
	"boardwalk": ["planks", "wood_light", "wood", "wood"],
	"fair": ["checker", "sun", "warm_white", "gold"],
	"western": ["planks", "earth", "earth_dark", "earth_dark"],
	"pirate": ["planks", "wood", "wood_light", "navy"],
	"space": ["grid3", "slate", "royal", "sky"],
	"jungle": ["grid3", "leaf_d", "leaf_b", "leaf_a"],
	"castle": ["grid3", "stone", "stone_dark", "stone_dark"],
	"spooky": ["grid3", "violet", "plum", "navy"],
	"candy": ["checker", "pink", "white", "magenta"],
}
## The park gate is drawn a little larger than one tile, so it reads as the
## way in from any zoom.
const GATE_SCALE: float = 1.3
## Curb width on the open sides of a path.
const CURB: float = 0.2
const JOINT: float = 0.05


## Deck colors for a node: [main, second, joint, curb, pattern]. A queue in
## the plain "paved" style keeps the sky blue queue deck; in any other style
## it is paved in that style, with sky blue joints and the white curb of a
## queue, and its railings say it is a queue.
func _look(n: PathNode) -> Array:
	match n.kind:
		PathNode.KIND_QUEUE:
			if n.style != "paved" and PATH_LOOKS.has(n.style):
				var ql: Array = PATH_LOOKS[n.style]
				return [style.color(str(ql[1])), style.color(str(ql[2])), style.color("queue"), ModelStyle.gloss(style.color("white")), str(ql[0])]
			# One even carpet color: pale pavers dotted over it read as noise.
			return [style.color("queue"), style.color("queue"), style.color("queue").darkened(0.35), ModelStyle.gloss(style.color("white")), "grid4"]
		PathNode.KIND_ROAD:
			return [style.color("road"), style.color("road"), style.color("road"), style.color("white"), "none"]
	var look: Array = PATH_LOOKS.get(n.style, PATH_LOOKS["paved"])
	var curb: Color = style.color("curb")
	if not PATH_LOOKS.has(n.style) or n.style == "paved":
		# Plain paving is pale, and a white curb on it hardly showed at play
		# zoom: a sandstone curb, a clear step darker, draws the path's edge.
		curb = style.color("paving_joint").darkened(0.14)
	return [style.color(str(look[1])), style.color(str(look[2])), style.color(str(look[3])), curb, str(look[0])]


func _deck(kit: MeshKit, n: PathNode) -> void:
	var look: Array = _look(n)
	var main: Color = look[0]
	var joint: Color = look[2]
	var curb: Color = look[3]
	var pattern: String = look[4]
	# The deck's side a clear step darker than its top, so the path's edge
	# reads against the lawn.
	var side: Color = joint * 0.66
	side.a = 1.0
	var raised: bool = _is_raised(n)
	var under: float = 0.45 if raised else 0.3
	if n.slope >= 0 and not raised and park != null:
		# A ramp on the ground: a grass bank under it down to the ground, so
		# no gap shows under its high end.
		_bank(kit, n, Rect2(-EDGE, -EDGE, 2.0 * EDGE, 2.0 * EDGE).grow(-0.02), -under)
	var outer: float = HALF + CURB
	# The base: joint colored, the size of the paving plus curbs.
	_slab(kit, n, Rect2(-outer, -outer, 2.0 * outer, 2.0 * outer), DECK - 0.01, -under, joint, side)
	for d: int in 4:
		if n.links[d] == 0:
			continue
		_slab(kit, n, _arm(d, outer, outer, EDGE), DECK - 0.01, -under, joint, side)
	# Paving over the middle and the linked arms.
	var lo: Vector2 = Vector2(-HALF, -HALF)
	var hi: Vector2 = Vector2(HALF, HALF)
	for d: int in 4:
		if n.links[d] == 0:
			continue
		var dv: Vector2i = World.DIRS[d]
		if dv.x > 0:
			hi.x = EDGE
		elif dv.x < 0:
			lo.x = -EDGE
		elif dv.y > 0:
			hi.y = EDGE
		else:
			lo.y = -EDGE
	_top(kit, n, Rect2(-HALF, -HALF, 2.0 * HALF, 2.0 * HALF), DECK, main)
	for d: int in 4:
		if n.links[d] != 0:
			_top(kit, n, _arm(d, HALF, HALF, EDGE), DECK, main)
	_pattern(kit, n, pattern, look, lo, hi)
	_curbs(kit, n, curb)
	if n.kind == PathNode.KIND_ROAD:
		# A dashed center line along the road.
		var line: Color = style.color("road_line")
		for d: int in 4:
			if n.links[d] == 0:
				continue
			var r: Rect2 = _arm(d, 0.12, 0.3, 1.5)
			_top(kit, n, r, DECK + 0.012, line)


## A flat top face over a local rect at a height above the deck plane.
func _top(kit: MeshKit, n: PathNode, r: Rect2, h: float, col: Color) -> void:
	var c: Vector3 = Vector3(n.tile.x * World.TILE + 2.0, 0.0, n.tile.y * World.TILE + 2.0)
	var pts: Array[Vector3] = []
	for k: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		pts.append(c + Vector3(k.x, _deck_height(n, k.x, k.y) + h, k.y))
	kit.quad_flat(pts[0], pts[1], pts[2], pts[3], col, Vector3.UP)


## Joints and color patches over the paving, as thin strips just above it.
func _pattern(kit: MeshKit, n: PathNode, pattern: String, look: Array, lo: Vector2, hi: Vector2) -> void:
	var second: Color = look[1]
	var joint: Color = look[2]
	var h: float = DECK + 0.006
	var hw: float = JOINT * 0.5
	match pattern:
		"grid4", "grid3":
			var cells: int = 4 if pattern == "grid4" else 3
			var step: float = 2.0 * HALF / float(cells)
			for i: int in range(1, cells):
				var p: float = -HALF + step * float(i)
				_top(kit, n, Rect2(p - hw, lo.y, JOINT, hi.y - lo.y), h, joint)
				_top(kit, n, Rect2(lo.x, p - hw, hi.x - lo.x, JOINT), h, joint)
			# Joints where the paving meets the next tile.
			if hi.x > HALF:
				_top(kit, n, Rect2(EDGE - hw, -HALF, hw, 2.0 * HALF), h, joint)
			if lo.x < -HALF:
				_top(kit, n, Rect2(-EDGE, -HALF, hw, 2.0 * HALF), h, joint)
			if hi.y > HALF:
				_top(kit, n, Rect2(-HALF, EDGE - hw, 2.0 * HALF, hw), h, joint)
			if lo.y < -HALF:
				_top(kit, n, Rect2(-HALF, -EDGE, 2.0 * HALF, hw), h, joint)
			if second != look[0]:
				# A lighter paver here and there.
				for k: int in 3:
					var hsh: int = hash(n.id * 13 + k)
					var cx: int = hsh % cells
					var cy: int = (hsh >> 4) % cells
					var r: Rect2 = Rect2(-HALF + step * cx + hw, -HALF + step * cy + hw, step - JOINT, step - JOINT)
					_top(kit, n, r, h - 0.002, second)
		"checker":
			var cells: int = 4
			var step: float = 2.0 * HALF / float(cells)
			for y: int in cells:
				for x: int in cells:
					if (x + y + n.tile.x + n.tile.y) % 2 == 0:
						_top(kit, n, Rect2(-HALF + step * x, -HALF + step * y, step, step), h - 0.002, second)
		"brick":
			var rows: int = 6
			var rh: float = 2.0 * HALF / float(rows)
			for r: int in range(1, rows):
				var y: float = -HALF + rh * float(r)
				_top(kit, n, Rect2(lo.x, y - hw * 0.7, hi.x - lo.x, JOINT * 0.7), h, joint)
			for r: int in rows:
				var y0: float = -HALF + rh * float(r)
				var off: float = 0.0 if (r + n.tile.y * rows) % 2 == 0 else 0.45
				var x: float = -HALF + off
				while x < HALF - 0.1:
					_top(kit, n, Rect2(x - hw * 0.7, y0, JOINT * 0.7, rh), h, joint)
					x += 0.9
			for k: int in 4:
				var hsh: int = hash(n.id * 7 + k)
				var r2: int = hsh % rows
				var x2: float = -HALF + float((hsh >> 5) % 4) * 0.9 + (0.0 if r2 % 2 == 0 else 0.45)
				var rr: Rect2 = Rect2(x2 + hw, -HALF + rh * r2 + hw, 0.9 - JOINT, rh - JOINT).intersection(Rect2(-HALF, -HALF, 2.0 * HALF, 2.0 * HALF))
				if rr.size.x > 0.05:
					_top(kit, n, rr, h - 0.002, second)
		"planks":
			var boards: int = 9
			var bw: float = 2.0 * HALF / float(boards)
			for b: int in range(1, boards):
				var x: float = -HALF + bw * float(b)
				_top(kit, n, Rect2(x - hw * 0.6, lo.y, JOINT * 0.6, hi.y - lo.y), h, joint)
			for b: int in boards:
				if hash(n.id * 3 + b) % 3 == 0:
					_top(kit, n, Rect2(-HALF + bw * b + hw, lo.y, bw - JOINT, hi.y - lo.y), h - 0.002, second)
		"speckle":
			for k: int in 14:
				var hsh: int = hash(n.id * 17 + k)
				var px: float = -HALF + float(hsh & 255) / 255.0 * 2.0 * HALF * 0.95
				var py: float = -HALF + float((hsh >> 8) & 255) / 255.0 * 2.0 * HALF * 0.95
				_top(kit, n, Rect2(px, py, 0.12, 0.1), h, second)
		_:
			if n.kind == PathNode.KIND_ROAD:
				# White edge lines along the road.
				for d: int in 4:
					if n.links[d] != 0:
						continue
					_top(kit, n, _edge_strip(d, HALF - 0.25, HALF - 0.12, lo, hi), h, style.color("white"))


## A strip parallel to side d, from distance a to b out from the middle,
## running between lo and hi along the side.
static func _edge_strip(d: int, a: float, b: float, lo: Vector2, hi: Vector2) -> Rect2:
	match d:
		0:
			return Rect2(lo.x, -b, hi.x - lo.x, b - a)
		1:
			return Rect2(a, lo.y, b - a, hi.y - lo.y)
		2:
			return Rect2(lo.x, a, hi.x - lo.x, b - a)
		_:
			return Rect2(-b, lo.y, b - a, hi.y - lo.y)


## A light raised curb on every open side, and at the inside corner where two
## linked sides meet, so the path edge is clear from any angle.
func _curbs(kit: MeshKit, n: PathNode, curb: Color) -> void:
	var outer: float = HALF + CURB
	var top: float = DECK + 0.09
	# A light top and a darker side: the curb shows as a real edge.
	var side: Color = curb.darkened(0.4)
	side.a = curb.a
	for d: int in 4:
		if n.links[d] != 0:
			continue
		var left: int = (d + 3) % 4
		var right: int = (d + 1) % 4
		# Along the side: reach the tile edge where the next side is linked.
		var lo: Vector2 = Vector2(-outer, -outer)
		var hi: Vector2 = Vector2(outer, outer)
		for s: int in [left, right]:
			if n.links[s] == 0:
				continue
			var sv: Vector2i = World.DIRS[s]
			if sv.x > 0:
				hi.x = EDGE
			elif sv.x < 0:
				lo.x = -EDGE
			elif sv.y > 0:
				hi.y = EDGE
			else:
				lo.y = -EDGE
		_slab(kit, n, _edge_strip(d, HALF, outer, lo, hi), top, DECK - 0.02, curb, side)
	for d: int in 4:
		var e: int = (d + 1) % 4
		if n.links[d] == 0 or n.links[e] == 0:
			continue
		var dv: Vector2 = Vector2(World.DIRS[d])
		var ev: Vector2 = Vector2(World.DIRS[e])
		# Corner square between arm d and arm e: curb along both inner edges.
		var a1: Vector2 = dv * HALF + ev * HALF
		var a2: Vector2 = dv * EDGE + ev * outer
		_slab(kit, n, Rect2(a1, Vector2.ZERO).expand(a2).abs(), top, DECK - 0.02, curb, side)
		var b2: Vector2 = dv * outer + ev * EDGE
		_slab(kit, n, Rect2(a1, Vector2.ZERO).expand(b2).abs(), top, DECK - 0.02, curb, side)


## Rect of an arm toward direction d: half width w, from distance a to b.
static func _arm(d: int, w: float, a: float, b: float) -> Rect2:
	match d:
		0:
			return Rect2(-w, -b, 2.0 * w, b - a)
		1:
			return Rect2(a, -w, b - a, 2.0 * w)
		2:
			return Rect2(-w, a, 2.0 * w, b - a)
		_:
			return Rect2(-b, -w, b - a, 2.0 * w)


## A slab over a local rect, following the deck plane, from deck+bottom to deck+top.
func _slab(kit: MeshKit, n: PathNode, r: Rect2, top: float, bottom: float, top_col: Color, side_col: Color) -> void:
	var c: Vector3 = Vector3(n.tile.x * World.TILE + 2.0, 0.0, n.tile.y * World.TILE + 2.0)
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var tops: Array[Vector3] = []
	var bots: Array[Vector3] = []
	for k: Vector2 in corners:
		var h: float = _deck_height(n, k.x, k.y)
		tops.append(c + Vector3(k.x, h + top, k.y))
		bots.append(c + Vector3(k.x, h + bottom, k.y))
	kit.quad_flat(tops[0], tops[1], tops[2], tops[3], top_col, Vector3.UP)
	var outs: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	for i: int in 4:
		var j: int = (i + 1) % 4
		kit.quad_flat(tops[i], tops[j], bots[j], bots[i], side_col, outs[i])


func _is_raised(n: PathNode) -> bool:
	var c: Vector3 = n.center()
	return float(n.z) - park.world.ground_at(c.x, c.z) > RAISED


func _supports(kit: MeshKit, n: PathNode) -> void:
	if not _is_raised(n):
		return
	var c: Vector3 = Vector3(n.tile.x * World.TILE + 2.0, 0.0, n.tile.y * World.TILE + 2.0)
	var col: Color = ModelStyle.gloss(style.color("support"))
	var foot: Color = ModelStyle.gloss(style.color("support_foot"))
	for k: Vector2 in [Vector2(-1.3, -1.3), Vector2(1.3, -1.3), Vector2(1.3, 1.3), Vector2(-1.3, 1.3)]:
		var top: float = _deck_height(n, k.x, k.y) - 0.45
		var g: float = park.world.ground_at(c.x + k.x, c.z + k.y)
		if top - g < 0.2:
			continue
		var p: Vector3 = c + Vector3(k.x, 0.0, k.y)
		kit.block(Vector3(p.x - 0.16, g, p.z - 0.16), Vector3(p.x + 0.16, top, p.z + 0.16), col)
		kit.block(Vector3(p.x - 0.28, g - 0.2, p.z - 0.28), Vector3(p.x + 0.28, g + 0.35, p.z + 0.28), foot)


## Queue lines: a railing across every side that is not joined, lamp posts
## where the queue opens onto a path, and a striped barrier where a path is
## right there but not joined, so an unjoined queue never looks open.
## low: the shadow only copy. Three sided rails a little wider than the
## round ones (the shadow covers the same line), posts with plain tops, lamp
## posts with four sides.
func _rails(kit: MeshKit, n: PathNode, low: bool = false) -> void:
	if n.kind != PathNode.KIND_QUEUE:
		return
	var c: Vector3 = Vector3(n.tile.x * World.TILE + 2.0, 0.0, n.tile.y * World.TILE + 2.0)
	var post: Color = ModelStyle.gloss(style.color("queue_post"))
	var rail: Color = ModelStyle.gloss(style.color("queue_rail"))
	var cap: Color = ModelStyle.metal(style.color("gold"))
	var bulb: Color = ModelStyle.glow(style.color("bulb_warm"))
	var inset: float = HALF + CURB * 0.5
	for d: int in 4:
		var dv: Vector2 = Vector2(World.DIRS[d])
		var side: Vector2 = Vector2(-dv.y, dv.x)
		var look: String = queue_side_look(n, d)
		if look == "open_path":
			# Open onto a path: a lamp post on each side of the way in.
			for s: float in [-1.0, 1.0]:
				var q: Vector2 = dv * (HALF + 0.12) + side * s * inset
				var p: Vector3 = c + Vector3(q.x, _deck_height(n, q.x, q.y) + DECK, q.y)
				if low:
					kit.cylinder(p, p + Vector3(0, 1.7, 0), 0.1, 0.1, 4, post, false)
					kit.sphere(p + Vector3(0, 1.86, 0), 0.21, bulb, 4, 2)
					continue
				kit.cylinder(p, p + Vector3(0, 0.16, 0), 0.17, 0.14, 8, cap)
				kit.cylinder(p, p + Vector3(0, 1.7, 0), 0.07, 0.07, 8, post, false)
				kit.cylinder(p + Vector3(0, 1.6, 0), p + Vector3(0, 1.68, 0), 0.12, 0.12, 8, cap)
				kit.sphere(p + Vector3(0, 1.86, 0), 0.19, bulb, 10, 6)
				kit.cylinder(p + Vector3(0, 2.02, 0), p + Vector3(0, 2.14, 0), 0.17, 0.03, 8, cap)
			continue
		if look == "open_queue" or look == "door":
			continue
		var a2: Vector2 = dv * inset - side * inset
		var b2: Vector2 = dv * inset + side * inset
		var pa: Vector3 = c + Vector3(a2.x, _deck_height(n, a2.x, a2.y) + DECK, a2.y)
		var pb: Vector3 = c + Vector3(b2.x, _deck_height(n, b2.x, b2.y) + DECK, b2.y)
		for k: int in 3:
			var p: Vector3 = pa.lerp(pb, float(k) / 2.0)
			if low:
				kit.block(p + Vector3(-0.07, 0.0, -0.07), p + Vector3(0.07, 1.12, 0.07), post, 0.0)
				continue
			kit.block(p + Vector3(-0.06, 0.0, -0.06), p + Vector3(0.06, 0.95, 0.06), post, 0.0)
			kit.cylinder(p + Vector3(0, 0.95, 0), p + Vector3(0, 1.0, 0), 0.085, 0.07, 6, cap)
			kit.sphere(p + Vector3(0, 1.07, 0), 0.07, bulb, 6, 3)
		var sides: int = 3 if low else 6
		var wide: float = 1.4 if low else 1.0
		kit.cylinder(pa + Vector3(0, 0.86, 0), pb + Vector3(0, 0.86, 0), 0.045 * wide, 0.045 * wide, sides, rail, false)
		kit.cylinder(pa + Vector3(0, 0.48, 0), pb + Vector3(0, 0.48, 0), 0.035 * wide, 0.035 * wide, sides, rail, false)
		if look == "barrier":
			# A path meets this side but is not joined: a red and white barrier.
			var stripes: int = 6
			var red: Color = ModelStyle.gloss(style.color("red"))
			var white: Color = ModelStyle.gloss(style.color("white"))
			var along: Vector3 = pb - pa
			var basis: Basis = Basis.looking_at(along.normalized(), Vector3.UP)
			for k: int in stripes:
				var mid: Vector3 = pa + along * ((float(k) + 0.5) / float(stripes)) + Vector3(0, 0.67, 0)
				kit.box(Transform3D(basis, mid), Vector3(0.03, 0.16, along.length() * 0.5 / float(stripes)), red if k % 2 == 0 else white, 0.0)


## How one side of a queue piece is drawn: "open_path" (joined to a path,
## lamp posts mark the way in), "open_queue" (joined to more queue), "door"
## (faces a ride entrance or exit, left open), "barrier" (a path is right
## there but not joined: railing plus a striped barrier) or "rail" (a plain
## railing). Pure; reads the path graph only.
func queue_side_look(n: PathNode, d: int) -> String:
	if n.links[d] != 0:
		var m: PathNode = park.world.paths.node(n.links[d])
		if m != null and m.kind != PathNode.KIND_QUEUE:
			return "open_path"
		return "open_queue"
	if _doors.has(Vector3i(n.tile.x, n.tile.y, d)):
		return "door"
	if park.world.paths.facing(n, d) != null:
		return "barrier"
	return "rail"


## Path sides that face a ride's entrance or exit, keyed (x, y, side), so the
## queue stays open there.
var _doors: Dictionary[Vector3i, bool] = {}


func _collect_doors() -> void:
	_doors.clear()
	if park == null or park.rides == null:
		return
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		for pair: Array in [[r.entrance, r.entrance_dir], [r.exit, r.exit_dir]]:
			var t: Vector2i = pair[0]
			if t.x < 0:
				continue
			var d: int = int(pair[1])
			var p: Vector2i = t + World.DIRS[d]
			_doors[Vector3i(p.x, p.y, (d + 2) % 4)] = true


## True for a mister path item (FEATURES F10).
static func is_mister(item: String, def: SceneryDef) -> bool:
	return item == "queue_mister" or (def != null and def.role == "mister")


## Keeps where the working misters of a render chunk stand.
func _scan_mist(rc: Vector2i, nodes: Array) -> void:
	var xfs: Array[Transform3D] = []
	for v: Variant in nodes:
		var n: PathNode = v as PathNode
		for d: int in mini(4, n.items.size()):
			var item: String = n.items[d]
			if item.is_empty():
				continue
			var def: SceneryDef = park.defs.scenery_item(item) if park.defs != null else null
			if not is_mister(item, def):
				continue
			if d < n.item_broken.size() and n.item_broken[d] != 0:
				continue
			xfs.append(_item_xf(n, d))
	var old: Array = _mist_by_chunk.get(rc, [])
	if old == xfs:
		return
	if xfs.is_empty():
		_mist_by_chunk.erase(rc)
	else:
		_mist_by_chunk[rc] = xfs
	mist_version += 1


## Where every working mister stands.
func mist_points() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for rc: Vector2i in _mist_by_chunk:
		for xf: Variant in _mist_by_chunk[rc]:
			out.append(xf as Transform3D)
	return out


## Where an item on side d of a path tile stands: on the edge, facing the
## middle (a model's front is +Z).
func _item_xf(n: PathNode, d: int) -> Transform3D:
	var c: Vector3 = Vector3(n.tile.x * World.TILE + 2.0, 0.0, n.tile.y * World.TILE + 2.0)
	var dv: Vector2 = Vector2(World.DIRS[d])
	var off: Vector2 = dv * 1.45
	var h: float = _deck_height(n, off.x, off.y) + DECK
	return Transform3D(Basis(Vector3.UP, atan2(-dv.x, -dv.y)), c + Vector3(off.x, h, off.y))


## Benches, bins and lamps on the edges of a path tile, facing the middle.
## A broken item uses its model's broken look, and a broken lamp gives no
## light.
func _items(kit: MeshKit, n: PathNode, lamps: PackedVector3Array, mid: MeshKit = null, far: MeshKit = null, shade: MeshKit = null) -> void:
	var c: Vector3 = Vector3(n.tile.x * World.TILE + 2.0, 0.0, n.tile.y * World.TILE + 2.0)
	for d: int in 4:
		var item: String = n.items[d] if d < n.items.size() else ""
		if item.is_empty():
			continue
		var dv: Vector2 = Vector2(World.DIRS[d])
		var off: Vector2 = dv * 1.45
		var h: float = _deck_height(n, off.x, off.y) + DECK
		# Model front is +Z; face the middle of the path.
		var yaw: float = atan2(-dv.x, -dv.y)
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw), c + Vector3(off.x, h, off.y))
		var def: SceneryDef = park.defs.scenery_item(item) if park.defs != null else null
		var model_id: String = def.model if def != null else item
		var params: Dictionary = def.model_params if def != null else {}
		params = _sign_turned(n, d, def, params)
		var broken: bool = d < n.item_broken.size() and n.item_broken[d] != 0
		if broken:
			params = params.duplicate()
			params["broken"] = true
		var role: String = def.role if def != null else item
		var t: int = Time.get_ticks_usec()
		var m: ModelResult = models.get_model(model_id, params, Vector3(1, 1, 1))
		models.arrays_of(model_id, params, Vector3(1, 1, 1))
		# A filling bin: only the near look shows it. The middle, far and
		# shadow copies stay those of the plain bin.
		var near: Dictionary = params
		var fill: int = _bin_fill(n, d, def)
		if fill > 0:
			near = params.duplicate()
			near["fill"] = fill
			models.arrays_of(model_id, near, Vector3(1, 1, 1))
		OpenProfile.lap("item looks: model", t)
		if models.is_missing(model_id):
			for k: MeshKit in [kit, mid, far, shade]:
				if k != null:
					_builtin_item(k, role, xf)
		else:
			models.append_to(kit, model_id, near, Vector3(1, 1, 1), xf)
			if mid != null and far != null and m != null and m.mesh != null:
				var lighter: Array = _lighter_of(model_id, params, m)
				mid.append_kit(lighter[0] as MeshKit, xf)
				far.append_kit(lighter[1] as MeshKit, xf)
				if shade != null:
					shade.append_kit(lighter[2] as MeshKit, xf)
		if role == "lamp" and not broken:
			lamps.append(xf * Vector3(0.0, 3.1, 0.0))


## Adds a mesh's triangles to a kit, moved by xf.
static func _append_mesh(kit: MeshKit, mesh: ArrayMesh, xf: Transform3D) -> void:
	kit.append_kit(_kit_of(mesh), xf)


## A mesh's triangles as a kit. It asks the rendering server for the arrays,
## so it runs on the main thread: worker threads get kits made here.
static func _kit_of(mesh: ArrayMesh) -> MeshKit:
	var other: MeshKit = MeshKit.new()
	var kept: Array = MeshKit.kept_lists(mesh)
	if kept.size() == 3 and mesh.get_surface_count() == 1:
		other.verts = kept[0]
		other.norms = kept[1]
		other.cols = kept[2]
		return other
	for s: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		# The server can give nothing usable back (MeshKit.lists_of()).
		if arr.size() != Mesh.ARRAY_MAX or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count: int = idx.size() if not idx.is_empty() else v.size()
		for k: int in count:
			var j: int = idx[k] if not idx.is_empty() else k
			other.verts.append(v[j])
			other.norms.append(nn[j] if j < nn.size() else Vector3.UP)
			other.cols.append(c[j] if j < c.size() else Color.WHITE)
	return other


## Simple stand ins until the content-dev's path item models exist.
func _builtin_item(kit: MeshKit, role: String, xf: Transform3D) -> void:
	match role:
		"bench":
			var wood: Color = style.color("bench_wood")
			var metal: Color = style.color("bench_metal")
			kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), Vector3(0.8, 0.05, 0.22), wood)
			kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.75, -0.2)), Vector3(0.8, 0.18, 0.04), wood)
			for sx: float in [-0.65, 0.65]:
				kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.22, -0.02)), Vector3(0.05, 0.22, 0.2), metal)
		"bin":
			kit.cylinder(xf * Vector3(0, 0, 0), xf * Vector3(0, 0.8, 0), 0.28, 0.3, 6, style.color("bin"))
			kit.cylinder(xf * Vector3(0, 0.8, 0), xf * Vector3(0, 0.92, 0), 0.32, 0.22, 6, style.color("bin_lid"))
		"lamp":
			kit.cylinder(xf * Vector3(0, 0, 0), xf * Vector3(0, 0.25, 0), 0.18, 0.14, 6, style.color("lamp_post"))
			kit.cylinder(xf * Vector3(0, 0.25, 0), xf * Vector3(0, 2.8, 0), 0.07, 0.07, 6, style.color("lamp_post"))
			kit.sphere(xf * Vector3(0, 3.05, 0), 0.26, style.color("lamp_head"), 6, 4)
			kit.cylinder(xf * Vector3(0, 3.25, 0), xf * Vector3(0, 3.4, 0), 0.22, 0.02, 6, style.color("lamp_post"))
		_:
			kit.block(xf * Vector3(-0.3, 0, -0.3), xf * Vector3(0.3, 0.6, 0.3), style.color("cream"))


## The park gate: two striped towers with pennants, a bright arch with a
## string of bulbs, a star sign, and bunting running out to two poles.
func _build_gate() -> void:
	_gate_lamps = PackedVector3Array()
	var w: World = park.world
	if not w.in_map(w.gate_tile):
		return
	var kit: MeshKit = MeshKit.new()
	var red: Color = ModelStyle.gloss(style.color("red"))
	var white: Color = ModelStyle.gloss(style.color("white"))
	var gold: Color = ModelStyle.metal(style.color("gold"))
	var royal: Color = ModelStyle.gloss(style.color("royal"))
	var sun: Color = ModelStyle.gloss(style.color("sun"))
	var candy: PackedColorArray = PackedColorArray()
	for col: Color in style.color_list("candy"):
		candy.append(col)
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * 2.3
		var b: Vector3 = Vector3(x, 0.0, 0.0)
		kit.cylinder(b + Vector3(0, -0.5, 0), b + Vector3(0, 0.35, 0), 0.78, 0.74, 12, gold)
		kit.cylinder(b + Vector3(0, 0.35, 0), b + Vector3(0, 5.0, 0), 0.62, 0.58, 12, red, false)
		for y: float in [1.5, 3.0, 4.5]:
			kit.cylinder(b + Vector3(0, y, 0), b + Vector3(0, y + 0.3, 0), 0.66, 0.66, 12, white)
		kit.cylinder(b + Vector3(0, 5.0, 0), b + Vector3(0, 5.25, 0), 0.82, 0.82, 12, white)
		# Striped cone roof.
		var cone: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0), Vector2(0.0, 1.8)])
		kit.lathe(Transform3D(Basis.IDENTITY, b + Vector3(0, 5.25, 0)), cone, 12, red, true, 0.0, PackedColorArray([red, white]))
		kit.sphere(b + Vector3(0, 7.15, 0), 0.16, gold, 8, 5)
		# Pennant on a thin pole.
		kit.cylinder(b + Vector3(0, 7.0, 0), b + Vector3(0, 8.1, 0), 0.03, 0.03, 4, gold, false)
		var flag: Color = sun if sx < 0.0 else ModelStyle.gloss(style.color("sky"))
		kit.tri_flat(b + Vector3(0, 8.05, 0), b + Vector3(0, 7.6, 0), b + Vector3(sx * 0.8, 7.85, 0.05), flag, Vector3(0, 0, 1))
		kit.tri_flat(b + Vector3(0, 8.05, 0), b + Vector3(0, 7.6, 0), b + Vector3(sx * 0.8, 7.85, 0.05), flag, Vector3(0, 0, -1))
		# Bunting out to a pole beside the gate.
		var pole: Vector3 = Vector3(sx * 6.2, 0.0, 0.0)
		kit.cylinder(pole, pole + Vector3(0, 3.2, 0), 0.07, 0.06, 6, white, false)
		kit.sphere(pole + Vector3(0, 3.3, 0), 0.12, gold, 6, 4)
		kit.bunting(b + Vector3(sx * 0.6, 4.4, 0), pole + Vector3(0, 3.1, 0), 0.35, 7, candy, 0.42)
	# The arch over the way in, with bulbs along its outer edge.
	kit.arch(Transform3D.IDENTITY, 4.0, 6.4, 0.34, 0.4, royal, 14)
	var bulbs: PackedVector3Array = PackedVector3Array()
	for i: int in 25:
		var a: float = PI * float(i) / 24.0
		bulbs.append(Vector3(cos(a) * 2.06, 4.4 + sin(a) * 2.06, 0.22))
	kit.bulb_string(bulbs, 0.34, PackedColorArray([style.color("bulb_warm"), style.color("pink"), style.color("sky")]), 0.075)
	# The sign: a white board with a gold frame and three stars.
	kit.sign_board(Transform3D(Basis.IDENTITY, Vector3(0, 4.35, 0.1)), Vector2(3.0, 0.85), 0.16, white, gold, 0.1)
	for i: int in 3:
		var sx2: float = -0.9 + 0.9 * float(i)
		var s: float = 0.3 if i == 1 else 0.22
		kit.star(Transform3D(Basis.IDENTITY, Vector3(sx2, 4.35, 0.22)), s, 0.06, red if i == 1 else sun)
	var c: Vector3 = Vector3(w.gate_tile.x * World.TILE + 2.0, 0.0, w.gate_tile.y * World.TILE + 2.0)
	c.y = float(w.tile_low(w.gate_tile))
	var gate_nodes: Array[PathNode] = w.paths.nodes_at(w.gate_tile)
	if not gate_nodes.is_empty():
		c.y = float(gate_nodes[0].z) + DECK
	var d: Vector2i = World.DIRS[w.gate_dir]
	# The arch runs across the way out.
	var yaw: float = atan2(float(d.x), float(d.y))
	_gate = MeshInstance3D.new()
	_gate.name = "Gate"
	_gate.mesh = kit.build()
	_gate.material_override = style.material()
	_gate.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * GATE_SCALE), c)
	add_child(_gate)
	# Two lamps for the night glow.
	var gx: Transform3D = _gate.transform
	_gate_lamps = PackedVector3Array([gx * Vector3(-2.3, 5.6, 0.0), gx * Vector3(2.3, 5.6, 0.0), gx * Vector3(0.0, 3.0, 2.5)])
	lamp_points.append_array(_gate_lamps)


func _litter_mesh() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.12, 0.0, -0.08), Vector3(0.12, 0.05, 0.08), Color.WHITE)
	return kit.build(false)


## Side walls from just under the deck down to the ground, over a local rect.
func _bank(kit: MeshKit, n: PathNode, r: Rect2, top: float) -> void:
	var c: Vector3 = Vector3(n.tile.x * World.TILE + 2.0, 0.0, n.tile.y * World.TILE + 2.0)
	var col: Color = style.color("grass_b")
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var tops: Array[Vector3] = []
	var bots: Array[Vector3] = []
	for k: Vector2 in corners:
		var h: float = _deck_height(n, k.x, k.y) + top
		var g: float = park.world.ground_at(c.x + k.x, c.z + k.y) - 0.2
		tops.append(c + Vector3(k.x, h, k.y))
		bots.append(c + Vector3(k.x, minf(g, h), k.y))
	var outs: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	for i: int in 4:
		var j: int = (i + 1) % 4
		if tops[i].y - bots[i].y < 0.05 and tops[j].y - bots[j].y < 0.05:
			continue
		kit.quad_flat(tops[i], tops[j], bots[j], bots[i], col, outs[i])


## How many litter pieces are drawn, from the bookkeeping (MultiMesh data is
## not readable in a headless run).
func litter_shown() -> int:
	var n: int = 0
	for id: int in _litter_held:
		var key: int = _litter_held[id][1]
		n += mini((key & 15) + ((key >> 4) & 15), LITTER_SLOTS)
	return n


## Signposts (FEATURES F24): path tile -> the entries of Signposts.nearest_rides()
## for the open rides, as the last scan found them. Read on the main thread
## only; the workers just read it, because it is never changed while jobs run.
# ---------------------------------------------------------------- bins

## A bin shows how full it is (props.gd, params "fill"): nearly full from
## BIN_NEARLY containers, full at PathNode.BIN_SIZE. The park raises no event
## when a guest fills a bin or a handyman empties one, so the view looks at
## BIN_CHECKS bins a frame in turn, and redraws at most BIN_REDRAWS changed
## bin pieces a frame, patched like any edit (_patch()): one piece costs
## about what a bench costs. A chunk with BIN_LAYERS patch layers keeps its
## bins waiting until it is joined again.
const BIN_NEARLY: int = PathNode.BIN_SIZE * 3 / 4
const BIN_CHECKS: int = 64
const BIN_REDRAWS: int = 1
const BIN_LAYERS: int = 12
## node id * 4 + edge of every bin, made again when the park's items change.
var _bin_keys: PackedInt32Array = PackedInt32Array()
var _bin_items_version: int = -1
var _bin_next: int = 0
## Pieces whose bins show a step that is not the park's, in the order found.
var _bin_redo: Dictionary[int, bool] = {}
## Bin pieces redrawn so far (tests).
var bins_redrawn: int = 0


## 0 for a bin that is not nearly full, 1 nearly full, 2 full. A broken bin
## and any other item: 0. Only reads.
func _bin_fill(n: PathNode, d: int, def: SceneryDef) -> int:
	if def == null or def.role != "bin" or d >= n.item_fill.size():
		return 0
	if d < n.item_broken.size() and n.item_broken[d] != 0:
		return 0
	var fill: int = n.item_fill[d]
	return 2 if fill >= PathNode.BIN_SIZE else (1 if fill >= BIN_NEARLY else 0)


## The fill step of each edge's item, for the piece key.
func _bin_fills(n: PathNode) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray([0, 0, 0, 0])
	if park == null or park.defs == null:
		return out
	for d: int in mini(4, n.items.size()):
		if not n.items[d].is_empty():
			out[d] = _bin_fill(n, d, park.defs.scenery_item(n.items[d]))
	return out


## Every frame: looks at the next few bins, and redraws a few that changed.
func _bins_step() -> void:
	if park == null or park.defs == null:
		return
	var paths: PathGraph = park.world.paths
	if _bin_items_version != park.world.items_version:
		_bin_items_version = park.world.items_version
		_bin_keys = PackedInt32Array()
		for id: int in paths.nodes:
			var n: PathNode = paths.nodes[id]
			for d: int in mini(4, n.items.size()):
				if n.items[d].is_empty():
					continue
				var def: SceneryDef = park.defs.scenery_item(n.items[d])
				if def != null and def.role == "bin":
					_bin_keys.append(id * 4 + d)
		_bin_keys.sort()
		_bin_next = 0
	for k: int in mini(BIN_CHECKS, _bin_keys.size()):
		_bin_next = _bin_next % _bin_keys.size()
		var key: int = _bin_keys[_bin_next]
		_bin_next += 1
		@warning_ignore("integer_division")
		var id: int = key / 4
		var n: PathNode = paths.node(id)
		var held: Array = _piece_cache.get(id, [])
		if n == null or held.is_empty() or _bin_redo.has(id):
			continue
		var drawn: Array = held[0]
		var now: int = _bin_fill(n, key % 4, park.defs.scenery_item(n.items[key % 4]))
		if drawn.size() < 12 or (drawn[11] as PackedByteArray)[key % 4] != now:
			_bin_redo[id] = true
	if not _bin_redo.is_empty() and _jobs.is_empty():
		_redraw_bins()


## Redraws up to BIN_REDRAWS queued bin pieces, in the order found.
func _redraw_bins() -> void:
	var by_chunk: Dictionary[Vector2i, Array] = {}
	var order: Array[Vector2i] = []
	var taken: int = 0
	for id: int in _bin_redo.keys():
		if taken >= BIN_REDRAWS:
			break
		var n: PathNode = park.world.paths.node(id)
		if n == null:
			_bin_redo.erase(id)
			continue
		@warning_ignore("integer_division")
		var rc: Vector2i = Vector2i(n.tile.x / TerrainView.RENDER_CHUNK, n.tile.y / TerrainView.RENDER_CHUNK)
		var m: _Merged = _merged.get(rc)
		if m != null and m.layers.size() >= BIN_LAYERS:
			continue
		_bin_redo.erase(id)
		if not by_chunk.has(rc):
			by_chunk[rc] = []
			order.append(rc)
		by_chunk[rc].append(n)
		taken += 1
	var t: int = Time.get_ticks_usec()
	for rc: Vector2i in order:
		var nodes: Array = by_chunk[rc]
		bins_redrawn += nodes.size()
		var m: _Merged = _merged.get(rc)
		var pieces: Array = m.pieces.duplicate() if m != null and _chunks.has(rc) else []
		var found: int = 0
		for i: int in pieces.size():
			var id: int = int(((pieces[i] as Array)[0] as Array)[0])
			for v: Variant in nodes:
				var n: PathNode = v as PathNode
				if n.id == id:
					var t1: int = Time.get_ticks_usec()
					_warm_items(n)
					t1 = OpenProfile.lap("bins: warm", t1)
					pieces[i] = _piece_held(n)
					OpenProfile.lap("bins: make", t1)
					found += 1
		if found < nodes.size():
			# Not drawn as kept pieces (or moved): this chunk the long way.
			var near: Array[Rect2i] = []
			for v: Variant in nodes:
				near.append(Rect2i((v as PathNode).tile, Vector2i.ONE))
			_rebuild_render_chunks([rc], near)
			continue
		var t2: int = Time.get_ticks_usec()
		_keep_pieces(rc, pieces)
		t2 = OpenProfile.lap("bins: keep", t2)
		if not _patch(rc, pieces):
			_chunk_put(rc, _join_pieces(pieces), pieces)
		OpenProfile.lap("bins: patch", t2)
	OpenProfile.lap("bins: redraw", t)


var _signs: Dictionary[Vector2i, Array] = {}
## How many render chunks signpost changes made again (for checks).
var sign_chunks_rebuilt: int = 0


## The arrows of every signpost on a path tile now: tile -> up to three of
## the nearest open rides ({"ride", "to"}). Main thread.
func _scan_signs() -> Dictionary[Vector2i, Array]:
	var out: Dictionary[Vector2i, Array] = {}
	if park == null or park.defs == null:
		return out
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		if out.has(n.tile):
			continue
		for d: int in mini(4, n.items.size()):
			var item: String = n.items[d]
			if item.is_empty():
				continue
			var def: SceneryDef = park.defs.scenery_item(item)
			if def == null or def.role != "signpost":
				continue
			var near: Array[Dictionary] = Signposts.nearest_rides(park, n.tile, park.rides.ids.size())
			var open: Array = []
			for e: Dictionary in near:
				var ride: Ride = park.rides.ride(int(e["ride"]))
				if ride != null and ride.state == Ride.State.OPEN and open.size() < Signposts.ARROWS:
					open.append({"ride": int(e["ride"]), "to": e["to"]})
			out[n.tile] = open
			break
	return out


## The params of a path item: a signpost gets the angles of its arrows,
## turned for the side it stands on. Any other item keeps its own.
func _sign_turned(n: PathNode, d: int, def: SceneryDef, params: Dictionary) -> Dictionary:
	if def == null or def.role != "signpost":
		return params
	var dv: Vector2 = Vector2(World.DIRS[d])
	var out: Dictionary = params.duplicate()
	out.merge(WallExtras.signpost_params(_signs.get(n.tile, []), atan2(-dv.x, -dv.y)), true)
	return out


## Once a game second: a ride opened, closed, came or went. Only the path
## chunks that hold a signpost whose arrows changed are made again (and in
## them only the pieces whose key changed).
func _check_signs() -> void:
	if not _jobs.is_empty():
		return
	var now: Dictionary[Vector2i, Array] = _scan_signs()
	if now.is_empty() and _signs.is_empty():
		return
	var rcs: Array[Vector2i] = []
	for t: Vector2i in now:
		if _sign_sig(now[t]) != _sign_sig(_signs.get(t, [])):
			@warning_ignore("integer_division")
			var rc: Vector2i = Vector2i(t.x / TerrainView.RENDER_CHUNK, t.y / TerrainView.RENDER_CHUNK)
			if not rcs.has(rc):
				rcs.append(rc)
	if not rcs.is_empty():
		sign_chunks_rebuilt += rcs.size()
		_rebuild_render_chunks(rcs)
	else:
		_signs = now


## What decides how a signpost looks: its arrows' model angles (15 degree steps).
static func _sign_sig(rides: Array) -> Array:
	return WallExtras.signpost_params(rides, 0.0)["angles"]
