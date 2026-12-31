# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Placed scenery: one MultiMesh per item type for the whole park. Items are
## kept by cull cell (CELL tiles square); each frame the cells the camera can
## see (and the ones whose shadows reach into the view) are gathered into the
## MultiMeshes, only when that set changes. So the cost follows what is on
## screen, at one draw per item type. A cell is rebuilt only when the world
## marks its chunk dirty.
##
## Edge pieces (DESIGN 18.1a) follow their edge's rise: the instance basis
## shears them, so a fence or wall up a slope runs along the ground while its
## posts stay upright (edge_transform()). Seeing inside (set_cut()): edge
## pieces whose room (room_side()) lies beyond them, seen from the camera, drop to a
## stub 0.6 m high with a darker top, and roofs shrink away, near a point or
## everywhere on screen. All of it is done in the vertex shader
## (shaders/solid.gdshaderinc, cut_kind), so shadows follow and nothing is
## rebuilt.

const ModelCache = preload("res://src/render/model_cache.gd")
const TerrainView = preload("res://src/render/terrain_view.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const GardenView = preload("res://src/render/garden_view.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const LighthouseBeams = preload("res://src/render/lighthouse_beams.gd")
## Roofs on walls that join into one roof per house (roof_shapes.gd).
const RoofShapes = preload("res://src/render/roof_shapes.gd")
## Under this zoom (dp per tile, as the track view) small bits like flowers
## draw as little pyramids (mesh_far.gd). The starting zoom is under it.
const FAR_ZOOM: float = 28.0
## Under this zoom every item draws as a rough small copy (mesh_far.gd tiny).
const TINY_ZOOM: float = 13.0
## Corner merge sizes for the lighter copies (mesh_far.gd), meters: the
## middle zoom copy (a few pixels at the start zoom on a phone), its shadow,
## the far out copy and its shadow (soft blobs that far out).
const MID_CELL: float = 0.2
## The near shadow copy: still finer than a shadow map texel there.
const NEAR_SHADOW_CELL: float = 0.25
const SHADOW_CELL: float = 0.5
const TINY_CELL: float = 0.75
const BLOB_CELL: float = 1.5
## Items lower than this (meters) cast no shadow at middle and far zoom: a
## flower bed's shadow is a pixel or two there.
const LOW_ITEM: float = 1.2
## Models whose builder makes its own shadow only copy (params "shadow"):
## the same outline with fewer sides and none of the small bits. It casts at
## the near zoom, and at the middle zoom where it is lighter than the rough
## copy.
const LEAN_SHADOW: Array[String] = ["flower_bed", "rose_bed", "fair_tree_ball", "fair_tree_cone"]
## Off: those models cast from the merged copies like the rest (pictures).
static var lean_shadows: bool = true
## Tiles per cull cell side.
const CELL: int = 8
## Meters a cell's box grows along the sun's light for the shadows it may
## throw into view.
const SHADOW_REACH: float = 18.0
## Scenery pieces that sway a little in the wind.
const SWAYS: Array[String] = ["tree", "plant", "garden"]
## Trees drawn in three shapes (model params "v"), each a little turned and
## sized by its tile, so a row of one kind is not a row of copies.
const TREE_SHAPES: Array[String] = ["tree_oak", "tree_maple", "tree_birch", "tree_blossom", "tree_pine"]
## Scenery with moving parts: model_params "anim" names the kind the vertex
## shader runs (shaders/scenery_anim.gdshaderinc). Item types without it cost
## nothing here.
const ANIMS: Dictionary[String, int] = {"windmill": 1, "lighthouse": 2, "balloon": 3, "clock": 4, "fountain": 5, "bunting": 6}
## The windmill and the rest run on the park's own clock: this many seconds
## behind the tick, so frames between ticks run smoothly.
const ANIM_LAG: float = 0.15
## Seeing inside: seconds the cut takes to go in or out (at once with
## reduce motion).
const CUT_S: float = 0.15
## Floats per instance in a MultiMesh buffer: a 3 by 4 transform, and for
## edge pieces and painted items 4 more (custom data: level, model height,
## room side, paint code).
const STRIDE: int = 12
const STRIDE_CUSTOM: int = 16
## Seeing inside: the widest room, wall to wall, in tiles (DESIGN 18.1b).
const ROOM_SPAN: int = 12

var park: Park
## Blossom trees in flower (set_bloom()): pink in spring, leafy green after.
var bloom: bool = true
## Bushes in flower (set_bloom()): spring and summer.
var flowers: bool = true
## Render chunks that hold a blossom tree or a flowering bush, so a change of
## season redraws only those.
var _blossom_rcs: Dictionary[Vector2i, bool] = {}
var style: ModelStyle
var models: ModelCache
## Lamp points from scenery lamps, for the night glow.
var lamp_points: PackedVector3Array = PackedVector3Array()
var _lamps_by_chunk: Dictionary[Vector2i, PackedVector3Array] = {}
## The lens of each lighthouse, by chunk, and the one draw for all their beams.
var _beams_by_chunk: Dictionary[Vector2i, PackedVector3Array] = {}
## Signs with the player's words (FEATURES F12), per render chunk.
var _words_by_chunk: Dictionary[Vector2i, Array] = {}
var _beams: LighthouseBeams
## Each placed item's position, for picking: id -> [pos, def id].
var placed: Dictionary[int, Array] = {}
var _placed_by_chunk: Dictionary[Vector2i, PackedInt32Array] = {}
## Turns the cheaper far meshes off, for "before" pictures.
var zoom_levels: bool = true
## Turns the cull by cell off (everything is gathered), for checks.
var cull: bool = true
## 0 near, 1 middle (FAR_ZOOM), 2 far out (TINY_ZOOM).
var _level: int = 0
## Model key -> its group (meshes and the two drawn instances).
var _groups: Dictionary[String, _Group] = {}
## Cull cell -> model key -> transforms, 12 floats each (MultiMesh layout).
var _cells: Dictionary[Vector2i, Dictionary] = {}
## The item ids in each cell, per type, in the order of _cells (for taps).
var _cell_ids: Dictionary[Vector2i, Dictionary] = {}
## Each item's type and cell: id -> [key, cell].
var _id_key: Dictionary[int, Array] = {}
## Scenery reacting to a tap now (FEATURES F11).
var _pokes: Array[_Poke] = []
## Cull cell -> the box its items fill.
var _boxes: Dictionary[Vector2i, AABB] = {}
## Cells gathered last, sorted, and whether something changed since.
var _shown: Array[Vector2i] = []
var _dirty: bool = true
## The headless runner keeps no MultiMesh buffers.
var _bulk: bool = DisplayServer.get_name() != "headless"
## Far out copies (far_copy()) take long to make, so opening a park never
## waits for them: each item type shows MeshFar.tiny() far out until its far
## copy is made, one type at a time on a worker thread, and kept for the
## session. Model key -> the far copy chosen.
static var _far_made: Dictionary[String, ArrayMesh] = {}
## Model key -> [near shadow copy, far out shadow copy], kept for the session.
static var _shadows_made: Dictionary[String, Array] = {}
## Thirsty and withered bed meshes made for this view (GardenView.vary()).
var _garden_made: Dictionary[String, ArrayMesh] = {}
var _shadow_queue: Array[String] = []
## Keys waiting for their far copy, and the one being made.
var _far_queue: Array[String] = []
var _far_job: _FarJob
## Item types with moving parts, and the clock they follow (seconds).
var _animated: Array[_Group] = []
var _anim_t: float = 0.0
var _anim_hour_sent: float = -1.0
var _anim_t_sent: float = -1.0
## Seeing inside: wanted on or off, where and how wide, how far in now, and
## what was last sent to the shaders.
var _cut_want: bool = false
var _cut_center: Vector3 = Vector3.ZERO
var _cut_radius: float = 0.0
var _cut_amt: float = 0.0
var _cut_sent: Array = []


## A far copy being made on a worker thread: plain arrays in, plain arrays
## out, nothing shared.
class _FarJob:
	var key: String
	var input: Array = []
	var out: Array = []
	var task: int = -1
	var cell: float = TINY_CELL

	func run() -> void:
		out = MeshFar.far_arrays(input[0], input[1], input[2], cell)


## One item type: its meshes by level and the drawn instances.
class _Group:
	var model_id: String = ""
	var size: Vector3 = Vector3.ONE
	var near: ArrayMesh
	var mid: ArrayMesh
	var tiny: ArrayMesh
	var rough: ArrayMesh
	var blob: ArrayMesh
	var fine: ArrayMesh
	## Height of the model, meters.
	var height: float = 0.0
	var params: Dictionary = {}
	var mmi: MultiMeshInstance3D
	## Casts the shadow from the rough copy at middle and far zoom.
	var shadow: MultiMeshInstance3D
	## Shader animation kind, 0 for a still item type.
	var anim: int = 0
	## Seeing inside: 0 untouched, 1 an edge piece, 2 a roof.
	var cut: int = 0
	## Its MultiMeshes carry custom data (edge pieces: level and height).
	var custom: bool = false


func setup(shown: Park, used_style: ModelStyle, cache: ModelCache) -> void:
	park = shown
	style = used_style
	models = cache
	_far_wait()
	_far_queue.clear()
	_shadow_queue.clear()
	for child: Node in get_children():
		child.queue_free()
	_groups.clear()
	_animated.clear()
	_anim_t = float(park.clock.tick) / float(SimClock.TICKS_PER_SECOND) - ANIM_LAG
	_anim_t_sent = -1.0
	_cut_sent = []
	_cells.clear()
	_boxes.clear()
	_shown.clear()
	_dirty = true
	placed.clear()
	_placed_by_chunk.clear()
	_blossom_rcs.clear()
	_lamps_by_chunk.clear()
	_beams_by_chunk.clear()
	_beams = LighthouseBeams.new()
	add_child(_beams)
	var w: World = park.world
	var memo: Dictionary = {}
	for cy: int in ceili(float(w.height) / TerrainView.RENDER_CHUNK):
		for cx: int in ceili(float(w.width) / TerrainView.RENDER_CHUNK):
			_build(Vector2i(cx, cy), memo)
	_collect_lamps()
	_level = _level_wanted()
	_apply_level()
	_gather(true)


## Blossom trees and bushes flower or not (the park view passes the
## terrain's season). Only the render chunks that hold one are drawn again, a
## few times a game year.
func set_bloom(on: bool, bushes: bool = true) -> void:
	if on == bloom and bushes == flowers:
		return
	bloom = on
	flowers = bushes
	if park == null or _blossom_rcs.is_empty():
		return
	var memo: Dictionary = {}
	var list: Array[Vector2i] = []
	for rc: Vector2i in _blossom_rcs:
		list.append(rc)
	list.sort()
	for rc: Vector2i in list:
		_build(rc, memo)
	_collect_lamps()
	_gather(true)


func rebuild_world_chunks(list: Array[Vector2i]) -> void:
	var done: Array[Vector2i] = []
	var walls: bool = park.world.has_edge_pieces()
	var memo: Dictionary = {}
	for c: Vector2i in list:
		var near: Array[Vector2i] = [TerrainView.render_chunk_of(c)]
		if walls:
			# A wall here may close a room whose other walls stand in the
			# render chunk next door (room_side() looks 12 tiles across).
			for d: Vector2i in World.DIRS:
				near.append(TerrainView.render_chunk_of(c + d))
			# A house whose roof is drawn as one may reach into other
			# chunks: all of it is drawn again.
			for t: Vector2i in RoofShapes.houses_near(park, _chunk_ring(c), memo):
				@warning_ignore("integer_division")
				near.append(TerrainView.render_chunk_of(Vector2i(t.x / World.CHUNK, t.y / World.CHUNK)))
		for rc: Vector2i in near:
			if done.has(rc) or rc.x < 0 or rc.y < 0 or rc.x * TerrainView.RENDER_CHUNK >= park.world.width or rc.y * TerrainView.RENDER_CHUNK >= park.world.height:
				continue
			done.append(rc)
			_build(rc, memo)
	if not done.is_empty():
		_collect_lamps()
		_gather(true)
	_refresh_cover(list)


## The tiles along the inside of a world chunk's border: a house that
## reaches past the chunk crosses one of them (or one beside them).
func _chunk_ring(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var o: Vector2i = c * World.CHUNK
	var n: int = World.CHUNK
	for i: int in n:
		out.append(o + Vector2i(i, 0))
		out.append(o + Vector2i(i, n - 1))
		if i > 0 and i < n - 1:
			out.append(o + Vector2i(0, i))
			out.append(o + Vector2i(n - 1, i))
	return out


## Rides, stalls and scenery changed here: the path view redraws where a
## ride door came or went (a queue stays open at a ride entrance), and the
## ground cover regrows.
func _refresh_cover(list: Array[Vector2i]) -> void:
	var paths: Node = get_parent().get_node_or_null("Paths") if get_parent() != null else null
	if paths != null and paths.has_method("scenery_changed"):
		paths.call("scenery_changed", list)
	elif paths != null and paths.has_method("rebuild_world_chunks"):
		paths.call("rebuild_world_chunks", list)


func _collect_lamps() -> void:
	lamp_points = PackedVector3Array()
	for rc: Vector2i in _lamps_by_chunk:
		lamp_points.append_array(_lamps_by_chunk[rc])
	var lenses: PackedVector3Array = PackedVector3Array()
	for rc: Vector2i in _beams_by_chunk:
		lenses.append_array(_beams_by_chunk[rc])
	if _beams != null:
		_beams.set_lamps(lenses)


## Rebuilds the cull cells of one render chunk from the world. memo keeps
## the houses of roofs that join, worked out once per rebuild.
func _build(rc: Vector2i, memo: Dictionary = {}) -> void:
	if _placed_by_chunk.has(rc):
		for id: int in _placed_by_chunk[rc]:
			placed.erase(id)
		_placed_by_chunk.erase(rc)
	_lamps_by_chunk.erase(rc)
	_beams_by_chunk.erase(rc)
	for n: Variant in _words_by_chunk.get(rc, []):
		remove_child(n as Node)
		(n as Node).queue_free()
	_words_by_chunk.erase(rc)
	var words: Array[Node3D] = []
	@warning_ignore("integer_division")
	var cells_per: int = TerrainView.RENDER_CHUNK / CELL
	for dy: int in cells_per:
		for dx: int in cells_per:
			var cell: Vector2i = Vector2i(rc.x * cells_per + dx, rc.y * cells_per + dy)
			_cells.erase(cell)
			_cell_ids.erase(cell)
			_boxes.erase(cell)
	@warning_ignore("integer_division")
	var per: int = TerrainView.RENDER_CHUNK / World.CHUNK
	var ids: PackedInt32Array = PackedInt32Array()
	var lamps: PackedVector3Array = PackedVector3Array()
	var lenses: PackedVector3Array = PackedVector3Array()
	for dy: int in per:
		for dx: int in per:
			for item: Dictionary in park.world.scenery_in_chunk(Vector2i(rc.x * per + dx, rc.y * per + dy)):
				var def_id: String = str(item.get("def", ""))
				var def: SceneryDef = park.defs.scenery_item(def_id) if park.defs != null else null
				if def != null and def.kind == "path_item":
					continue
				var model_id: String = def.model if def != null else def_id
				var params: Dictionary = def.model_params if def != null else {}
				var edge: bool = item.has("edge")
				# A roof on walls (DESIGN 18.1b) is drawn without its posts.
				if item.has("posts") and not bool(item["posts"]):
					params = params.duplicate()
					params["posts"] = false
				# Roofs on walls of a house join into one roof: each tile
				# takes its part's shape (roof_shapes.gd), turned and lifted.
				var joined: Dictionary = {}
				if not edge and item.has("roof"):
					joined = RoofShapes.tile_info(park, int(item.get("id", 0)), memo)
					if not joined.is_empty():
						params = params.duplicate()
						params["posts"] = false
						params["join"] = joined["join"]
				var tree_hash: int = -1
				if not edge and TREE_SHAPES.has(model_id):
					var tt: Vector2i = item.get("tile", Vector2i.ZERO)
					tree_hash = absi(tt.x * 73856093 ^ tt.y * 19349663)
					params = params.duplicate()
					params["v"] = tree_hash % 3
					if model_id == "tree_blossom":
						params["bloom"] = bloom
						_blossom_rcs[rc] = true
					elif model_id == "tree_maple":
						# Two maples in five are copper, two gold: red and gold
						# in leaf all summer, the warm spots of a green park
						# (about one tree in six on the maps of today).
						# The gold tree is lime gold while bushes flower (spring
						# and summer) and amber after: a lime crown would stay
						# green-yellow in autumn.
						# The copper tree wears rose and white blossom while
						# blossom trees flower (March to May), so a new park
						# does not open in autumn colors.
						var tone: int = (tree_hash >> 20) % 5
						if tone < 2:
							params["tone"] = "blossom" if bloom else "copper"
							_blossom_rcs[rc] = true
						elif tone < 4:
							params["tone"] = "gold" if flowers else "amber"
							_blossom_rcs[rc] = true
				elif not edge and model_id == "bush_round" and bool(params.get("blossom", false)):
					# Two bushes in three flower in spring and summer, each in
					# one of four colors by tile.
					var bt: Vector2i = item.get("tile", Vector2i.ZERO)
					var bh: int = absi(bt.x * 83492791 ^ bt.y * 2654435761)
					params = params.duplicate()
					params["blossom"] = flowers and bh % 3 != 0
					# The color only on a bush in flower: a plain bush is one
					# look, one group and one far copy.
					if bool(params["blossom"]):
						params["fc"] = (bh >> 4) % 4
					_blossom_rcs[rc] = true
				var key: String = model_id + "|" + JSON.stringify(params, "", true)
				# An older save keeps whole tile walls: they stay apart from
				# edge pieces, which carry custom data.
				if edge:
					key += "|edge"
				# Painted items (player colors) are their own type, with the
				# paint code in each instance's custom data w. One type for
				# every color, so 300 painted fences are still one draw.
				var code: float = paint_code_of(item)
				if code == 0.0 and not item.has("paint"):
					# The chunk list leaves paint out: it is on the record.
					code = paint_code_of(park.world.scenery_item(int(item.get("id", -1))))
				if code > 0.0:
					key += "|paint"
				# A thirsty or withered garden bed is its own model (gardens on only).
				key = GardenView.keyed(key, park, item)
				var group: _Group = _groups.get(key)
				if group == null:
					var h: float = float(def.clearance) if def != null else 2.0
					var cut: int = (3 if item.has("face") else 1) if edge else (2 if (def != null and def.over_path) or str(params.get("piece", "")) == "roof" else 0)
					group = _make_group(key, model_id, params, Vector3(3.0, maxf(h * 0.8, 1.0), 3.0), SWAYS.has(str(params.get("piece", ""))), cut, code > 0.0)
				var pos: Vector3 = item.get("pos", Vector3.ZERO)
				var rot: int = int(item.get("rot", 0))
				var b: Basis = Basis(Vector3.UP, rot_yaw(rot))
				if tree_hash >= 0:
					var turn: float = float((tree_hash >> 3) % 360) * PI / 180.0
					var size_f: float = 0.88 + 0.24 * float((tree_hash >> 12) % 100) / 99.0
					b = Basis(Vector3.UP, rot_yaw(rot) + turn).scaled(Vector3(size_f, size_f, size_f))
				var tile: Vector2i = item.get("tile", Vector2i.ZERO)
				var at: Vector3 = pos
				if not joined.is_empty():
					b = Basis(Vector3.UP, rot_yaw(int(joined["rot"])))
					at = pos + Vector3(0.0, float(joined["lift"]), 0.0)
					for d: Variant in joined["decos"]:
						_put_deco(model_id, d as Array, pos.y, tile)
				if edge:
					var xf: Transform3D = edge_transform(park.world, tile, int(item["edge"]), int(item.get("level", 0)), int(item.get("face", 0)))
					b = xf.basis
					pos = xf.origin
					at = pos
					if item.has("face"):
						# Picking and the lit-tile test find a face piece out on its face,
						# at the middle of its height.
						pos = xf.origin + xf.basis.z.normalized() * 0.4 + Vector3(0.0, 1.5, 0.0)
				@warning_ignore("integer_division")
				var cell: Vector2i = Vector2i(tile.x / CELL, tile.y / CELL)
				if not _cells.has(cell):
					_cells[cell] = {}
				var per_key: Dictionary = _cells[cell]
				var data: PackedFloat32Array = per_key.get(key, PackedFloat32Array())
				data.append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z])
				if group.custom:
					data.append_array([float(item.get("level", 0)), maxf(group.height, 3.0) if item.has("face") else group.height, _room_of(park, tile, item) if edge else 0.0, code])
				per_key[key] = data
				var id_now: int = int(item.get("id", 0))
				if not _cell_ids.has(cell):
					_cell_ids[cell] = {}
				var ids_of: Dictionary = _cell_ids[cell]
				var list: PackedInt32Array = ids_of.get(key, PackedInt32Array())
				list.append(id_now)
				ids_of[key] = list
				_id_key[id_now] = [key, cell]
				var box: AABB = AABB(at - Vector3(3.0, 0.5, 3.0), Vector3(6.0, group.height + 1.0, 6.0))
				_boxes[cell] = _boxes[cell].merge(box) if _boxes.has(cell) else box
				var id: int = int(item.get("id", 0))
				placed[id] = [pos, def_id]
				ids.append(id)
				if def != null and def.role == "lamp":
					lamps.append(pos + Vector3(0, 3.1, 0))
				if str(params.get("anim", "")) == "lighthouse":
					lenses.append(pos + Vector3(0.0, 7.98, 0.0))
				if params.has("board") or def_id == "text_sign":
					words.append(_word_sign(id, params, Transform3D(b, pos), code))
	_placed_by_chunk[rc] = ids
	_words_by_chunk[rc] = words
	_lamps_by_chunk[rc] = lamps
	_beams_by_chunk[rc] = lenses
	_dirty = true


## One decoration of a house whose roof joins (a chimney, a flag, a
## gumdrop): [key, (x, height over the eave, z), yaw, scale] from
## RoofShapes, base_y the roofs' own height. It is kept in the cull cell of
## home, the tile whose item brings it. Never painted, never tapped.
func _put_deco(model_id: String, d: Array, base_y: float, home: Vector2i) -> void:
	var params: Dictionary = {"piece": "roof", "posts": false, "join": str(d[0])}
	var key: String = model_id + "|" + JSON.stringify(params, "", true)
	var group: _Group = _groups.get(key)
	if group == null:
		group = _make_group(key, model_id, params, Vector3(2.0, 2.0, 2.0), false, 2, false)
	var p3: Vector3 = d[1]
	var at: Vector3 = Vector3(p3.x, base_y + 3.0 + p3.y, p3.z)
	var b: Basis = Basis(Vector3.UP, float(d[2])).scaled(Vector3.ONE * float(d[3]))
	@warning_ignore("integer_division")
	var cell: Vector2i = Vector2i(home.x / CELL, home.y / CELL)
	if not _cells.has(cell):
		_cells[cell] = {}
	var per_key: Dictionary = _cells[cell]
	var data: PackedFloat32Array = per_key.get(key, PackedFloat32Array())
	data.append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z])
	per_key[key] = data
	var box: AABB = AABB(at - Vector3(2.5, 1.5, 2.5), Vector3(5.0, group.height + 2.0, 5.0))
	_boxes[cell] = _boxes[cell].merge(box) if _boxes.has(cell) else box


## A sign item's board with the player's words (the record's "text"). Its
## model is the posts; the board comes from "board" in the model params,
## [width, height, height of its bottom], in meters, and takes the item's
## first paint slot (else "board_color", else royal blue).
func _word_sign(id: int, params: Dictionary, xf: Transform3D, code: float) -> Node3D:
	var size: Vector3 = Vector3(3.2, 1.1, 1.5)
	var given: Variant = params.get("board")
	if given is Array and (given as Array).size() >= 3:
		var a: Array = given
		if (a[0] is float or a[0] is int) and (a[1] is float or a[1] is int) and (a[2] is float or a[2] is int):
			size = Vector3(clampf(float(a[0]), 0.4, 12.0), clampf(float(a[1]), 0.2, 4.0), clampf(float(a[2]), 0.0, 12.0))
	var record: Dictionary = park.world.scenery_item(id)
	var color: Color = ModelStyle.hex_lin(str(params.get("board_color", "#2B5BE3")))
	var first: int = -1
	if code > 0.0:
		first = (int(code) - 1) % 25 - 1
	if first >= 0:
		color = PaintPalette.color_of(first).srgb_to_linear()
	var text: Variant = record.get("text", "")
	var board: WordBoard = WordBoard.make(str(text) if text is String else "", size.x, size.y, color)
	board.name = "Words_%d" % id
	board.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0.0, size.z, 0.0))
	board.visible = _level < 2
	add_child(board)
	return board


## The board of a sign item, or null (for checks).
func word_sign(id: int) -> WordBoard:
	return get_node_or_null("Words_%d" % id) as WordBoard


## The paint code (ModelStyle.paint_code()) of a scenery record's "paint",
## 0 when it has none. A bad value reads as no paint.
static func paint_code_of(item: Dictionary) -> float:
	var v: Variant = item.get("paint")
	if not (v is Array or v is PackedInt32Array):
		return 0.0
	var paint: PackedInt32Array = PackedInt32Array()
	for x: Variant in v:
		paint.append(int(x) if (x is int or x is float) else -1)
	return ModelStyle.paint_code(paint)


func _make_group(key: String, model_id: String, params: Dictionary, size: Vector3, sways: bool, cut: int = 0, painted: bool = false) -> _Group:
	var t: int = Time.get_ticks_usec()
	var m: ModelResult = models.get_model(model_id, params, size)
	t = OpenProfile.lap("scenery models", t)
	var mesh: ArrayMesh = GardenView.vary(m.mesh, GardenView.look_of_key(key), _garden_made)
	t = OpenProfile.lap("scenery garden colors", t)
	var g: _Group = _Group.new()
	g.model_id = model_id
	g.size = size
	g.near = mesh
	g.mid = copy_of(mesh, "mid", params)
	t = OpenProfile.lap("scenery middle copies", t)
	g.rough = copy_of(mesh, "rough", params)
	# The near and far out shadow copies are not needed at the start zoom:
	# made over the next frames (_process), the middle one stands in.
	if _shadows_made.has(key):
		g.fine = _shadows_made[key][0]
		g.blob = _shadows_made[key][1]
	else:
		g.fine = g.rough
		g.blob = g.rough
		_shadow_queue.append(key)
	t = OpenProfile.lap("scenery shadow copies", t)
	g.params = params
	if _far_made.has(key):
		g.tiny = _far_made[key]
	else:
		g.tiny = copy_of(mesh, "tiny", params)
		_far_queue.append(key)
	t = OpenProfile.lap("scenery far copies", t)
	g.height = mesh.get_aabb().end.y if mesh != null else 1.0
	var mat: Material = ModelStyle.shared("evergreen" if evergreen(model_id) else "foliage") if sways else style.material()
	g.cut = cut
	g.custom = cut == 1 or cut == 3 or painted
	g.mmi = _instance(key, g.near, mat, g.custom)
	g.shadow = _instance(key + " shadow", g.rough, mat, g.custom)
	if painted:
		for node: MultiMeshInstance3D in [g.mmi, g.shadow]:
			node.set_instance_shader_parameter("paint_custom", 1.0)
			node.set_instance_shader_parameter("paint_lum", m.paint_lum)
	if cut > 0:
		for node: MultiMeshInstance3D in [g.mmi, g.shadow]:
			node.set_instance_shader_parameter("cut_kind", float(cut))
		_cut_sent = []
	g.shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	g.anim = ANIMS.get(str(params.get("anim", "")), 0)
	# Every fountain's jets move and change pattern (FEATURES F11).
	if g.anim == 0 and str(params.get("piece", "")) == "fountain":
		g.anim = ANIMS["fountain"]
	if g.anim > 0:
		_animated.append(g)
		_anim_t_sent = -1.0
		var kind: float = float(g.anim) if _level < 2 else 0.0
		g.mmi.set_instance_shader_parameter("anim_kind", kind)
		g.shadow.set_instance_shader_parameter("anim_kind", kind)
	_groups[key] = g
	return g


## The middle ("mid"), shadow ("rough") or first far ("tiny") copy of an
## item's mesh. Made once per mesh and kept on it, so a park opened again (or
## a model built while the save was read, ModelWarm) has them ready. Pure but
## for that note on the mesh; safe on a worker before the mesh is shared.
static func copy_of(mesh: ArrayMesh, kind: String, params: Dictionary) -> ArrayMesh:
	if mesh == null:
		return null
	var cell: float = MID_CELL if kind == "mid" else (SHADOW_CELL if kind == "rough" else far_cell(params))
	var tag: StringName = StringName("copy_%s_%d" % [kind, roundi(cell * 1000.0)])
	if mesh.has_meta(tag):
		return mesh.get_meta(tag) as ArrayMesh
	var out: ArrayMesh = MeshFar.cluster(mesh, cell) if kind == "rough" else MeshFar.tiny(mesh, cell)
	mesh.set_meta(tag, out)
	return out


func _instance(label: String, mesh: ArrayMesh, mat: Material, custom: bool = false) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = label.validate_node_name().left(60)
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visible = false
	add_child(mmi)
	return mmi


func _process(_delta: float) -> void:
	if _far_job != null or not _far_queue.is_empty():
		_far_step()
	if not _shadow_queue.is_empty():
		_shadow_step()
	var level: int = _level_wanted()
	if level != _level:
		_level = level
		_apply_level()
		_dirty = true
	if not _animated.is_empty():
		_animate(_delta)
	if not _pokes.is_empty():
		_step_pokes(_delta)
	if _beams != null:
		_beams.set_state(ModelStyle.night(), _anim_t)
	_cut_step(_delta)
	_gather(false)


## Moving parts: sends the park's clock to the item types that have them.
## The clock follows the sim tick, so a paused park stands still, and it
## stops with reduce motion.
func _animate(delta: float) -> void:
	var target: float = float(park.clock.tick) / float(SimClock.TICKS_PER_SECOND) - ANIM_LAG
	if ModelStyle.motion() > 0.5:
		var gap: float = target - _anim_t
		if gap < 0.0 or gap > 5.0:
			_anim_t = target
		elif gap > 0.0:
			_anim_t += minf(gap, delta * (1.0 + gap * 4.0))
	# The park's hour: the cycle starts at 6 in the morning, so dusk is about
	# seven in the evening.
	var hour: float = 6.0 + 24.0 * float(DayNight.position_at(park.clock.tick)) / float(DayNight.CYCLE_TICKS)
	if _anim_t == _anim_t_sent and hour == _anim_hour_sent:
		return
	_anim_t_sent = _anim_t
	_anim_hour_sent = hour
	for g: _Group in _animated:
		for node: MultiMeshInstance3D in [g.mmi, g.shadow]:
			node.set_instance_shader_parameter("anim_t", _anim_t)
			node.set_instance_shader_parameter("anim_hour", hour)


## True while far copies are still being made.
func has_pending() -> bool:
	return _far_job != null or not _far_queue.is_empty() or not _shadow_queue.is_empty()


## Makes every far copy still waiting, at once (benches and pictures).
func finish_pending() -> void:
	while not _shadow_queue.is_empty():
		_shadow_step()
	_far_wait()
	while not _far_queue.is_empty():
		var key: String = _far_queue.pop_front()
		var g: _Group = _groups.get(key)
		if g != null and not _far_made.has(key):
			_far_use(key, far_pick(MeshFar.far(g.near, far_cell(g.params)), g.tiny, g.params))


## The shadow only copy a LEAN_SHADOW model's builder makes, or null.
func _lean_copy(g: _Group) -> ArrayMesh:
	if not lean_shadows or not LEAN_SHADOW.has(g.model_id):
		return null
	var params: Dictionary = g.params.duplicate()
	params["shadow"] = true
	var m: ModelResult = models.get_model(g.model_id, params, g.size)
	if m == null or m.mesh == null or models.is_missing(g.model_id):
		return null
	return m.mesh


## Makes one item type's near and far out shadow copies.
func _shadow_step() -> void:
	var key: String = _shadow_queue.pop_front()
	var g: _Group = _groups.get(key)
	if g == null:
		return
	if not _shadows_made.has(key):
		var fine: ArrayMesh = _lean_copy(g)
		if fine == null:
			fine = MeshFar.cluster(g.near, NEAR_SHADOW_CELL)
		_shadows_made[key] = [fine, MeshFar.cluster(g.near, BLOB_CELL)]
	g.fine = _shadows_made[key][0]
	g.blob = _shadows_made[key][1]
	var lighter: bool = g.fine != g.near and MeshFar.triangles(g.fine) < MeshFar.triangles(g.rough)
	if lighter:
		g.rough = g.fine
	if _level != 1 or lighter:
		_apply_level()


## Collects a finished far copy and starts the next.
func _far_step() -> void:
	if _far_job != null:
		if not WorkerThreadPool.is_task_completed(_far_job.task):
			return
		var job: _FarJob = _far_job
		_far_job = null
		WorkerThreadPool.wait_for_task_completion(job.task)
		var g: _Group = _groups.get(job.key)
		if g != null:
			_far_use(job.key, far_pick(MeshFar.far_mesh(g.near, job.out), g.tiny, g.params))
	while _far_job == null and not _far_queue.is_empty():
		var key: String = _far_queue.pop_front()
		var g: _Group = _groups.get(key)
		if g == null or _far_made.has(key):
			if g != null:
				_far_use(key, _far_made[key])
			continue
		var input: Array = MeshFar.far_input(g.near)
		if input.is_empty():
			_far_use(key, g.tiny)
			continue
		var job: _FarJob = _FarJob.new()
		job.key = key
		job.input = input
		job.cell = far_cell(g.params)
		job.task = WorkerThreadPool.add_task(job.run, false, "Far copy")
		_far_job = job


## Puts a made far copy in use and keeps it for the session.
func _far_use(key: String, mesh: ArrayMesh) -> void:
	_far_made[key] = mesh
	var g: _Group = _groups.get(key)
	if g == null:
		return
	g.tiny = mesh
	if _level == 2:
		g.mmi.multimesh.mesh = mesh


## Waits for the far copy being made and puts it in use, so no task
## outlives the view.
func _far_wait() -> void:
	if _far_job == null:
		return
	var job: _FarJob = _far_job
	_far_job = null
	ModelCache.wait_task(job.task)
	var g: _Group = _groups.get(job.key)
	if g != null:
		_far_use(job.key, far_pick(MeshFar.far_mesh(g.near, job.out), g.tiny, g.params))


func _exit_tree() -> void:
	_far_wait()


## Meshes and shadow casting for the zoom level.
func _apply_level() -> void:
	for rc: Vector2i in _words_by_chunk:
		for n: Variant in _words_by_chunk[rc]:
			(n as Node3D).visible = _level < 2
	for key: String in _groups:
		var g: _Group = _groups[key]
		var mesh: ArrayMesh = g.near if _level == 0 else (g.mid if _level == 1 else g.tiny)
		g.mmi.multimesh.mesh = mesh
		var low: bool = g.height < LOW_ITEM and _level > 0
		var cast: ArrayMesh = g.fine if _level == 0 else (g.rough if _level == 1 else g.blob)
		var own: bool = cast == g.near and not low
		g.mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if own else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.shadow.multimesh.mesh = cast
		g.shadow.set_meta("casts", not own and not low)
		# Far out the merged copies stay still.
		var kind: float = float(g.anim) if _level < 2 else 0.0
		if g.anim > 0:
			g.mmi.set_instance_shader_parameter("anim_kind", kind)
			g.shadow.set_instance_shader_parameter("anim_kind", kind)


## Fills the MultiMeshes from the cells in view, when that set changed.
func _gather(force: bool) -> void:
	var planes: Array[Plane] = []
	if cull:
		planes = CameraRig.view_planes(self)
	var toward: Vector3 = _shadow_way() * SHADOW_REACH
	var cells: Array[Vector2i] = []
	for cell: Vector2i in _boxes:
		if planes.is_empty() or _box_seen(planes, _boxes[cell], toward):
			cells.append(cell)
	cells.sort()
	if not force and not _dirty and cells == _shown:
		return
	_shown = cells
	_dirty = false
	for key: String in _groups:
		var g: _Group = _groups[key]
		var data: PackedFloat32Array = PackedFloat32Array()
		for cell: Vector2i in cells:
			var per_key: Dictionary = _cells[cell]
			if per_key.has(key):
				data.append_array(per_key[key] as PackedFloat32Array)
		var stride: int = STRIDE_CUSTOM if g.custom else STRIDE
		@warning_ignore("integer_division")
		var n: int = data.size() / stride
		var casts: bool = bool(g.shadow.get_meta("casts", false))
		for mmi: MultiMeshInstance3D in [g.mmi, g.shadow]:
			var mm: MultiMesh = mmi.multimesh
			var want: bool = n > 0 and (mmi == g.mmi or casts)
			mmi.visible = want
			if not want:
				if mm.instance_count != 0:
					mm.instance_count = 0
				continue
			mm.instance_count = n
			if _bulk:
				mm.buffer = data
			else:
				for i: int in n:
					var k: int = i * stride
					mm.set_instance_transform(i, Transform3D(Vector3(data[k], data[k + 4], data[k + 8]), Vector3(data[k + 1], data[k + 5], data[k + 9]), Vector3(data[k + 2], data[k + 6], data[k + 10]), Vector3(data[k + 3], data[k + 7], data[k + 11])))
					if g.custom:
						mm.set_instance_custom_data(i, Color(data[k + 12], data[k + 13], data[k + 14], data[k + 15]))
	# Items standing in for a tap stay hidden in their MultiMesh.
	for pk: _Poke in _pokes:
		_hide_instance(pk, true)


## Which way shadows fall along the ground (unit, flat), from the sun.
func _shadow_way() -> Vector3:
	var pv: Node = get_parent()
	var lighting: Node = pv.get("lighting") as Node if pv != null else null
	var sun: DirectionalLight3D = lighting.get("sun") as DirectionalLight3D if lighting != null else null
	if sun == null:
		return Vector3.ZERO
	var d: Vector3 = -(sun.global_transform if sun.is_inside_tree() else sun.transform).basis.z
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.ZERO


## True when a box, stretched by toward (where its shadows fall), is at least
## partly inside the planes (Godot's frustum planes face outward).
static func _box_seen(planes: Array[Plane], box: AABB, toward: Vector3) -> bool:
	var lo: Vector3 = box.position.min(box.position + toward)
	var hi: Vector3 = box.end.max(box.end + toward)
	for p: Plane in planes:
		# The corner deepest inside this plane.
		var c: Vector3 = Vector3(lo.x if p.normal.x > 0.0 else hi.x, lo.y if p.normal.y > 0.0 else hi.y, lo.z if p.normal.z > 0.0 else hi.z)
		if p.distance_to(c) > 0.0:
			return false
	return true


## How many items of each type are drawn now, for checks: key -> count.
func drawn_counts() -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for key: String in _groups:
		var g: _Group = _groups[key]
		out[key] = g.mmi.multimesh.instance_count if g.mmi.visible else 0
	return out


## The mesh level for the park camera's zoom. Riding (a perspective camera)
## and views without a park camera keep the full meshes.
func _level_wanted() -> int:
	if not zoom_levels or not is_inside_tree():
		return 0
	var pv: Node = get_parent()
	if pv == null or not pv.has_method("camera"):
		return 0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return 0
	var rig: Variant = pv.call("camera")
	if not rig is CameraRig:
		return 0
	var zoom: float = (rig as CameraRig).zoom_dp
	return 2 if zoom < TINY_ZOOM else (1 if zoom < FAR_ZOOM else 0)


## True for plants that keep their green through autumn, by model id. Pure.
## The far out copy. MeshFar.far() keeps colors and outlines best, so it is
## used where it costs at most a quarter more than the plain merge
## (MeshFar.tiny()), and always for garden beds, planters and potted trees
## (quarter tile trees), whose bright flowers and pots the plain merge turns
## to mud.
static func far_copy(mesh: ArrayMesh, params: Dictionary) -> ArrayMesh:
	var cell: float = far_cell(params)
	return far_pick(MeshFar.far(mesh, cell), MeshFar.tiny(mesh, cell), params)


## The far copy's cell in meters: TINY_CELL, or the item's own "far_cell"
## in its model params (thin items such as lamp posts and railings ask for
## less so they do not melt away far out), 0.1 to 2.
static func far_cell(params: Dictionary) -> float:
	var v: Variant = params.get("far_cell", TINY_CELL)
	if not (v is float or v is int):
		return TINY_CELL
	return clampf(float(v), 0.1, 2.0)


## far_copy()'s choice between the two copies.
static func far_pick(fine: ArrayMesh, plain: ArrayMesh, params: Dictionary) -> ArrayMesh:
	var piece: String = str(params.get("piece", ""))
	if piece == "garden" or (piece == "tree" and str(params.get("size", "")) == "Q"):
		return fine
	return fine if MeshFar.triangles(fine) * 4 <= MeshFar.triangles(plain) * 5 else plain


static func evergreen(model_id: String) -> bool:
	for word: String in ["pine", "palm", "cactus", "fern", "conifer", "spruce", "fir_", "cypress", "poplar"]:
		if model_id.contains(word):
			return true
	return false


## The transform an edge piece is drawn with (DESIGN 18.1a): on the middle
## of its edge at its level, turned to face its inside tile, and sheared
## along the edge so it follows the rise from one end corner to the other.
## The shear moves points up by how far along the edge they are, so posts and
## the faces of a wall stay upright, and every level of a stack gets the same
## shear, so a stack stays one piece. The tools' ghost uses it too. Pure.
static func edge_transform(w: World, tile: Vector2i, side: int, level: int, face: int = 0) -> Transform3D:
	var pos: Vector3 = w.edge_pos(tile, side, level)
	var b: Basis = Basis(Vector3.UP, rot_yaw(World.edge_rot(side)))
	var half: Vector3 = b.x * (World.TILE * 0.5)
	var a: Vector3 = pos + half
	var c: Vector3 = pos - half
	var ha: int = w.corner(roundi(a.x / World.TILE), roundi(a.z / World.TILE))
	var hc: int = w.corner(roundi(c.x / World.TILE), roundi(c.z / World.TILE))
	b.x = Vector3(b.x.x, float(ha - hc) / World.TILE, b.x.z)
	# A face piece (FEATURES F26) on face 1 hangs on the side away from its tile:
	# turned half a turn about the vertical, so its back stays on the wall.
	if face == 1:
		b = b * Basis(Vector3.UP, PI)
	return Transform3D(b, pos)


## Which side of an edge piece its room is on, for seeing inside: 1.0 the
## side the piece faces (its front), -1.0 the side behind it, 0.0 both (an
## inner wall between two rooms: it stands in front of a room whichever way
## the camera looks).
## A roof on the tile beside the piece marks a room. Without one, look
## straight across from the edge both ways for another piece at most
## ROOM_SPAN tiles from wall to wall (as roofs are carried, DESIGN 18.1b);
## the side where one is met is a room. Met on both sides, it is a house
## wall on a street when the piece met in front faces back at this one and
## the one met behind faces away (fronts face out of houses, as the wall tool
## builds): then the room is behind. Met on neither side, the back. Pure.
static func room_side(p: Park, tile: Vector2i, side: int) -> float:
	var w: World = p.world
	var d: Vector2i = World.DIRS[side]
	var back: int = (side + 2) % 4
	var other: Vector2i = tile + d
	var roof_front: bool = _has_roof(p, tile)
	var roof_back: bool = _has_roof(p, other)
	if roof_front or roof_back:
		if roof_front and roof_back:
			return 0.0
		return 1.0 if roof_front else -1.0
	# The piece met across on each side, and whether it faces the space
	# between (it faces the tile it stands on).
	var front_met: int = 0
	var front_faces_in: bool = false
	var back_met: int = 0
	var back_faces_in: bool = false
	for k: int in ROOM_SPAN:
		if front_met == 0:
			var t: Vector2i = tile - d * k
			front_met = w.edge_piece(t, back, 0)
			if front_met != 0:
				front_faces_in = w.scenery_item(front_met).get("tile", Vector2i(-1, -1)) == t
		if back_met == 0:
			var t: Vector2i = other + d * k
			back_met = w.edge_piece(t, side, 0)
			if back_met != 0:
				back_faces_in = w.scenery_item(back_met).get("tile", Vector2i(-1, -1)) == t
	if front_met != 0 and back_met != 0:
		return -1.0 if front_faces_in and not back_faces_in else 0.0
	return 1.0 if front_met != 0 else -1.0


## True when a roof stands on this tile. Pure.
static func _has_roof(p: Park, tile: Vector2i) -> bool:
	var w: World = p.world
	for e: Dictionary in w.elements_at(tile):
		if int(e["kind"]) != World.EL_SCENERY:
			continue
		var def: SceneryDef = p.defs.scenery_item(str(w.scenery_item(int(e["id"])).get("def", "")))
		if def != null and (def.over_path or str(def.model_params.get("piece", "")) == "roof"):
			return true
	return false


## True when a tile lies inside a room: a roof stands on it, or going
## straight from it both ways along its row or its column a piece is met on
## each side at most ROOM_SPAN tiles from wall to wall. Pure.
static func in_room(p: Park, tile: Vector2i) -> bool:
	var w: World = p.world
	if not w.in_map(tile):
		return false
	if w.has_edge_pieces():
		for axis: int in 2:
			# Sides: west and east, or north and south.
			var lo_side: int = 3 if axis == 0 else 0
			var hi_side: int = 1 if axis == 0 else 2
			var step: Vector2i = World.DIRS[hi_side]
			var lo: int = -1
			var hi: int = -1
			for k: int in ROOM_SPAN:
				if lo < 0 and w.edge_piece(tile - step * k, lo_side, 0) != 0:
					lo = k
				if hi < 0 and w.edge_piece(tile + step * k, hi_side, 0) != 0:
					hi = k
			if lo >= 0 and hi >= 0 and lo + hi + 1 <= ROOM_SPAN:
				return true
	return _has_roof(p, tile)


## Seeing inside. on: edge pieces whose room lies beyond them, seen
## from the camera, drop to a stub 0.6 m high with a darker top, and roofs
## shrink away, within radius meters of center (a huge radius means the
## whole screen). The cut goes in or out over CUT_S seconds, at once with
## reduce motion, and never while riding. Call it as often as you like.
func set_cut(on: bool, center: Vector3, radius: float) -> void:
	_cut_want = on
	if on:
		_cut_center = center
		_cut_radius = radius


## How far the cut is in, 0 to 1 (for checks).
func cut_amount() -> float:
	return _cut_amt


## Moves the cut toward what is wanted and sends it to the item types that
## take it, only when something changed.
func _cut_step(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var riding: bool = cam == null or cam.projection != Camera3D.PROJECTION_ORTHOGONAL
	var target: float = 1.0 if _cut_want and not riding else 0.0
	if ModelStyle.motion() < 0.5:
		_cut_amt = target
	else:
		_cut_amt = move_toward(_cut_amt, target, delta / CUT_S)
	var way: Vector2 = Vector2.ZERO
	if cam != null:
		var f: Vector3 = -cam.global_transform.basis.z
		way = Vector2(f.x, f.z).normalized() if Vector2(f.x, f.z).length_squared() > 0.0001 else Vector2.ZERO
	var at: Vector4 = Vector4(_cut_center.x, _cut_center.y, _cut_center.z, _cut_radius)
	var now: Array = [at, way, _cut_amt]
	if now == _cut_sent:
		return
	_cut_sent = now
	var w3: Vector3 = Vector3(way.x, way.y, _cut_amt)
	for key: String in _groups:
		var g: _Group = _groups[key]
		if g.cut == 0:
			continue
		for node: MultiMeshInstance3D in [g.mmi, g.shadow]:
			node.set_instance_shader_parameter("cut_at", at)
			node.set_instance_shader_parameter("cut_way", w3)


## Yaw for a quarter turn count. Rotation 0 faces +Z (south); each step turns
## a quarter to the east (counterclockwise seen from above).
static func rot_yaw(rot: int) -> float:
	return float(posmod(rot, 4)) * PI * 0.5


# Taps (FEATURES F11) ---------------------------------------------------------

## A tapped item: while it reacts, a copy of it moves in its place and its
## own instance is hidden. Looks only: real time, never the park's.
class _Poke:
	extends RefCounted
	var id: int = 0
	var kind: String = ""
	var key: String = ""
	var age: float = 0.0
	var length: float = 1.0
	var xf: Transform3D = Transform3D.IDENTITY
	var copy: MeshInstance3D
	var fx: MeshInstance3D
	var fx_mat: ShaderMaterial


const BurstShader: Shader = preload("res://shaders/burst.gdshader")
const POKE_HIDDEN: Transform3D = Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0.0, -1000.0, 0.0))


## What a tapped item does: "burst" (fountains), "spin" (windmill sails),
## "flash" (lighthouse, three flashes), "flicker" (lamps), "shake" (trees
## and plants, a few leaves fall), "hop" (anything else that stands on its
## own), or "" (walls, roofs, path things: nothing).
static func reaction_of(def: SceneryDef, params: Dictionary, edge: bool) -> String:
	if edge or params.has("posts") or str(params.get("piece", "")) == "roof":
		return ""
	var anim: String = str(params.get("anim", ""))
	var piece: String = str(params.get("piece", ""))
	if anim == "fountain" or piece == "fountain":
		return "burst"
	if anim == "windmill":
		return "spin"
	if anim == "lighthouse":
		return "flash"
	if def != null and def.role == "lamp":
		return "flicker"
	if SWAYS.has(piece):
		return "shake"
	if def != null and def.kind == "path_item":
		return ""
	return "hop"


## Seconds each reaction lasts.
static func reaction_length(kind: String) -> float:
	match kind:
		"burst":
			return 2.2
		"spin":
			return 3.0
		"flash":
			return 1.5
		"flicker":
			return 0.6
		"shake":
			return 1.4
	return 0.7


## Makes a placed item react to a tap. Returns the reaction ("" for none,
## and for an item already reacting). Never changes the park.
func poke(id: int) -> String:
	if not _id_key.has(id) or not placed.has(id):
		return ""
	for other: _Poke in _pokes:
		if other.id == id:
			return ""
	var record: Dictionary = park.world.scenery_item(id)
	if record.is_empty():
		return ""
	var def: SceneryDef = park.defs.scenery_item(str(record.get("def", ""))) if park.defs != null else null
	var key: String = str(_id_key[id][0])
	var g: _Group = _groups.get(key)
	if g == null:
		return ""
	var kind: String = reaction_of(def, g.params, key.ends_with("|edge"))
	if kind.is_empty():
		return ""
	var k: int = _index_in_cell(id)
	if k < 0:
		return ""
	var pk: _Poke = _Poke.new()
	pk.id = id
	pk.kind = kind
	pk.key = key
	pk.length = reaction_length(kind)
	var stride: int = STRIDE_CUSTOM if g.custom else STRIDE
	var data: PackedFloat32Array = (_cells[_id_key[id][1]] as Dictionary)[key]
	k *= stride
	pk.xf = Transform3D(Vector3(data[k], data[k + 4], data[k + 8]), Vector3(data[k + 1], data[k + 5], data[k + 9]), Vector3(data[k + 2], data[k + 6], data[k + 10]), Vector3(data[k + 3], data[k + 7], data[k + 11]))
	if kind != "flash" and kind != "flicker":
		pk.copy = MeshInstance3D.new()
		pk.copy.mesh = g.mmi.multimesh.mesh
		pk.copy.material_override = g.mmi.material_override
		pk.copy.transform = pk.xf
		pk.copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g.anim > 0:
			pk.copy.set_instance_shader_parameter("anim_kind", float(g.anim))
			pk.copy.set_instance_shader_parameter("anim_t", _anim_t)
			pk.copy.set_instance_shader_parameter("anim_hour", _anim_hour_sent)
		var code: float = paint_code_of(record)
		if code > 0.0:
			pk.copy.set_instance_shader_parameter("paint_code", code)
			pk.copy.set_instance_shader_parameter("paint_lum", _group_lum(g))
		add_child(pk.copy)
	_add_fx(pk, g)
	_pokes.append(pk)
	_hide_instance(pk, true)
	return kind


## The paint luminance a group's instances were given (painted groups).
func _group_lum(g: _Group) -> Vector4:
	var v: Variant = g.mmi.get_instance_shader_parameter("paint_lum")
	return v as Vector4 if v is Vector4 else Vector4.ONE


## The reacting items now (for checks): id -> reaction.
func pokes() -> Dictionary[int, String]:
	var out: Dictionary[int, String] = {}
	for pk: _Poke in _pokes:
		out[pk.id] = pk.kind
	return out


## Where an item is in its cell's list of its type, or -1.
func _index_in_cell(id: int) -> int:
	var key: String = str(_id_key[id][0])
	var cell: Vector2i = _id_key[id][1]
	var ids: PackedInt32Array = (_cell_ids.get(cell, {}) as Dictionary).get(key, PackedInt32Array())
	return ids.find(id)


## Where an item is in its type's MultiMesh as filled now, or -1.
func _instance_index(id: int) -> int:
	var key: String = str(_id_key[id][0])
	var cell: Vector2i = _id_key[id][1]
	var at: int = 0
	for c: Vector2i in _shown:
		var ids: PackedInt32Array = (_cell_ids.get(c, {}) as Dictionary).get(key, PackedInt32Array())
		if c == cell:
			var i: int = ids.find(id)
			return at + i if i >= 0 else -1
		at += ids.size()
	return -1


func _hide_instance(pk: _Poke, hide: bool) -> void:
	if pk.copy == null or not _groups.has(pk.key) or not _id_key.has(pk.id):
		return
	var at: int = _instance_index(pk.id)
	var mm: MultiMesh = _groups[pk.key].mmi.multimesh
	if at < 0 or at >= mm.instance_count:
		return
	mm.set_instance_transform(at, POKE_HIDDEN if hide else pk.xf)


## The drops, leaves or flash of a reaction.
func _add_fx(pk: _Poke, g: _Group) -> void:
	var h: float = g.height
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = BurstShader
	var mesh: ArrayMesh = null
	var at: Vector3 = Vector3(0.0, h * 0.6, 0.0)
	match pk.kind:
		"burst":
			mesh = burst_mesh(22, 0.3)
			mat.set_shader_parameter("rise", maxf(h, 1.5) * 1.1)
			mat.set_shader_parameter("spread", 2.4)
			at = Vector3(0.0, maxf(h * 0.5, 0.6), 0.0)
		"shake":
			mesh = burst_mesh(10, h * 0.25)
			mat.set_shader_parameter("rise", -h * 0.6)
			mat.set_shader_parameter("arc", 0.0)
			mat.set_shader_parameter("spread", 1.6)
			mat.set_shader_parameter("size0", 0.12)
			mat.set_shader_parameter("grow", 0.02)
			mat.set_shader_parameter("alpha_k", 0.95)
			mat.set_shader_parameter("tint", Vector3(0.36, 0.62, 0.16))
			at = Vector3(0.0, h * 0.7, 0.0)
		"flash", "flicker":
			mesh = burst_mesh(1, 0.0)
			mat.set_shader_parameter("rise", 0.0)
			mat.set_shader_parameter("spread", 0.0)
			mat.set_shader_parameter("size0", 1.4 if pk.kind == "flash" else 0.7)
			mat.set_shader_parameter("grow", 0.0)
			mat.set_shader_parameter("tint", Vector3(1.0, 0.93, 0.7))
			at = Vector3(0.0, 7.98, 0.0) if pk.kind == "flash" else Vector3(0.0, 3.1, 0.0)
	if mesh == null:
		return
	pk.fx_mat = mat
	pk.fx = MeshInstance3D.new()
	pk.fx.mesh = mesh
	pk.fx.material_override = mat
	pk.fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pk.fx.transform = Transform3D(Basis.IDENTITY, pk.xf * at)
	add_child(pk.fx)


## n puffs around a point, within r: a quad each at the point, with its way
## out and start delay in the color (shaders/burst.gdshader).
static func burst_mesh(n: int, r: float) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for k: int in n:
		var a: float = TAU * fposmod(float(k) * 0.618034, 1.0)
		var d: float = r * fposmod(float(k) * 0.41, 1.0)
		var way: Color = Color(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a), 0.0, fposmod(float(k) * 0.29, 1.0) if n > 1 else 0.0)
		for c: Vector2 in corners:
			v.append(Vector3(cos(a) * d, 0.0, sin(a) * d))
			uv.append(c)
			col.append(way)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-4, -6, -4), Vector3(8, 12, 8))
	return mesh


func _step_pokes(delta: float) -> void:
	var keep: Array[_Poke] = []
	for pk: _Poke in _pokes:
		pk.age += delta
		var u: float = clampf(pk.age / pk.length, 0.0, 1.0)
		if pk.fx_mat != null:
			pk.fx_mat.set_shader_parameter("progress", u)
			if pk.kind == "flash":
				# Three quick flashes.
				pk.fx_mat.set_shader_parameter("alpha_k", 0.9 if fposmod(u * 3.0, 1.0) < 0.45 else 0.0)
			elif pk.kind == "flicker":
				pk.fx_mat.set_shader_parameter("alpha_k", 0.8 if (u < 0.2 or (u > 0.45 and u < 0.7)) else 0.0)
		if pk.copy != null:
			var xf: Transform3D = pk.xf
			match pk.kind:
				"hop":
					var up: float = sin(PI * u)
					var squash: float = 1.0 - 0.12 * sin(TAU * u)
					xf = pk.xf * Transform3D(Basis.from_scale(Vector3(2.0 - squash, squash, 2.0 - squash)), Vector3(0.0, 0.45 * up, 0.0))
				"shake":
					var a: float = sin(pk.age * 22.0) * 0.07 * (1.0 - u)
					xf = pk.xf * Transform3D(Basis(Vector3(0, 0, 1), a), Vector3.ZERO)
				"spin":
					pk.copy.set_instance_shader_parameter("anim_t", _anim_t + pk.age * 9.0 * (1.0 - u * 0.4))
				"burst":
					pk.copy.set_instance_shader_parameter("anim_t", _anim_t + pk.age * 3.0)
			pk.copy.transform = xf
		if pk.age < pk.length:
			keep.append(pk)
			continue
		_hide_instance(pk, false)
		for n: Node in [pk.copy, pk.fx]:
			if n != null:
				n.queue_free()
	_pokes = keep


## room_side() of the wall an edge piece stands on, turned round for a face
## piece on face 1: its front looks away from the room the wall's front looks at.
static func _room_of(p: Park, tile: Vector2i, item: Dictionary) -> float:
	var r: float = room_side(p, tile, int(item["edge"]))
	return -r if int(item.get("face", 0)) == 1 else r
