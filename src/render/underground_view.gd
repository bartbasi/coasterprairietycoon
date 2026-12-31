# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Underground building (DESIGN 5.9 and 22.1, UX 4.8 and 7.6). Only in a park
## whose scenario allows it; anywhere else it builds nothing and costs
## nothing.
##
## - Tunnel mouths: where a path, a queue, a track or a dug in ride gate
##   crosses the surface (Underground PORTAL tiles), the ground opens. A
##   cutting with stone walls leads to a stone arch with a keystone, two
##   lanterns and a small sign. Behind the arch the tunnel fades to dark.
## - Tunnels: walls and a roof around every path and track under the ground,
##   with lamps, so the ride camera rides through a real tunnel.
## - The underground view: the ground is cut away in a circle 8 tiles across
##   around a point, with layered earth walls on the cut, and what is under
##   the ground shows. Things on the surface over the circle fade.
## - The shaders read two textures from here: the corner heights, to tell
##   what is under the ground, and the tunnel mouth tiles, where the ground
##   opens (shaders/underground.gdshaderinc).
##
## It reads the park and never changes it.

const OpenProfile = preload("res://src/render/open_profile.gd")

## The underground view's radius: 8 tiles (UX 228).
const RADIUS: float = 8.0 * World.TILE
## Pieces of the cut's wall around the circle. At 64 the wall stands at most
## 4 cm outside the round hole in the ground, and the cut costs half of 128.
const CUT_SIDES: int = 64
## How many cuts are kept, so a Build tap and its Undo (the center goes back
## and forth) find the meshes made already.
const CUT_KEEP: int = 4
## Meters between tunnel lamps along a track.
const LAMP_GAP: float = 6.0
## Shader marks in UV.y (shaders/solid.gdshaderinc).
const MARK_LOW: float = 10.0
const MARK_ROOF: float = 20.0
const MARK_KEEP: float = 30.0
## How far the view's center moves before the cut is made again.
const CUT_STEP: float = 0.75
## A path tunnel's room: deck to roof, and the deck's thickness.
const PATH_ROOM: float = 2.9
## Tunnel roofs stay at least this far under the ground over them.
const ROOF_UNDER: float = 0.12
const DECK_UNDER: float = 0.25

var park: Park
var style: ModelStyle
## True in a park with underground building.
var active: bool = false
## The Low quality level: plainer tunnels.
var low: bool = false
## Tunnel lamp positions, for tests and the night.
var lamp_points: PackedVector3Array = PackedVector3Array()

var _mouths: MeshInstance3D
var _tunnels: MeshInstance3D
var _cut_wall: MeshInstance3D
var _cut_floor: MeshInstance3D
var _heights: Image
var _heights_tex: ImageTexture
var _holes: Image
var _holes_tex: ImageTexture
var _ground_v: int = -1
var _sig: int = -1
## Tunnel mouth tiles: tile -> {"floor": PackedFloat32Array of the four
## corners nw, ne, se, sw, "track": bool}.
var _hole: Dictionary[Vector2i, Dictionary] = {}
## Arches: one {"tile", "dir", "u", "bottom", "crown", "half"} per mouth.
var _arches: Array[Dictionary] = []
var _view_on: bool = false
var _view_center: Vector3 = Vector3.INF
var _cut_at: Vector3 = Vector3.INF
var _cut_floor_y: float = 0.0
## The last cuts made, newest last: [key, wall mesh, floor mesh]. The key is
## what a cut is built from: its middle, floor, wall tops, the low setting and
## the ground version. A Build or Undo tap that gives a key made before takes
## those meshes (making one cost 38 to 148 ms a tap on a long coaster).
var _cuts: Array[Array] = []
var _stone: Color
var _stone_dark: Color
var _stone_wall: Color
var _tunnel_wall: Color
var _tunnel_dark: Color
var _lamps_by_cell: Dictionary[Vector2i, PackedVector3Array] = {}
## Tiles with a stall or facility dug in beside a tunnel: the tunnel
## leaves its wall open towards them.
var _stall_tiles: Dictionary[Vector2i, bool] = {}
## True while anything is under the ground or in a mouth.
var _has_below: bool = false
## World chunk -> a key of what its paths hold under the ground (and one tile
## round it), as at the last refresh (see _chunk_key()). A chunk not in it
## held nothing.
var _chunk_keys: Dictionary[Vector2i, int] = {}
## Tiles where the land decides something under it, as at the last refresh:
## mouths, tunnels, every tile a ride's track, gate or a stall stands on.
var _touched: Dictionary[Vector2i, bool] = {}
## The path and ground versions world_changed() has looked at. A change it
## was not told about makes everything again.
var _told_paths: int = -1
var _told_ground: int = -1
## Something under the ground changed: make it again this frame.
var _due: bool = false
## Times the tunnels were made, for tests.
var refreshes: int = 0
## A key of the ride gates and stalls (placed, moved, dug in), made again
## when the world's shape version moves.
var _others: int = 0
## Per ride: [track version, what it adds to _signature()] (_track_part()).
var _track_parts: Dictionary[int, Vector2i] = {}
var _others_shape: int = -1
## Scratch for _refresh(): chunk -> the entries of its key.
var _by_chunk: Dictionary[Vector2i, Array] = {}
var _shader_change: bool = false
## The tunnels being finished on a worker (_TunnelJob), or null, and the
## job made for a later change while it runs, or null.
var _tun_job: _TunnelJob = null
var _tun_next: _TunnelJob = null
## Finished tunnel meshes put on show, for tests.
var tunnel_answers: int = 0
## Tests only: makes every tunnel job this slow, in ms.
var tunnel_delay_ms: int = 0
## Times the main thread waited for a tunnel job that was not done yet,
## for tests: only opening, leaving and tests should ever wait.
var tunnel_waits: int = 0


## The last part of making the tunnels, on a worker: walls and roofs pressed
## under the ground, the lamps' light, the mesh. 20 to 35 ms on this PC for a
## long coaster in the ground, so a piece laid in a digging park no longer
## waits for it. Reads only its own copies.
class _TunnelJob:
	extends RefCounted
	var kit: MeshKit
	var marks: PackedFloat32Array
	var world: World
	var hole: Dictionary[Vector2i, Dictionary] = {}
	var lamps: Dictionary[Vector2i, PackedVector3Array] = {}
	var low: bool = false
	var task: int = -1
	var mesh: ArrayMesh
	## Tests only: a slow job, in ms.
	var delay_ms: int = 0

	func run() -> void:
		if delay_ms > 0:
			OS.delay_msec(delay_ms)
		_KeepUnder.run(kit, world, hole)
		mesh = _KeepUnder.build(kit, marks, low, lamps)


## The pure parts of _keep_under() and _build(), for the main thread and the
## worker alike.
class _KeepUnder:
	static func run(kit: MeshKit, w: World, hole: Dictionary[Vector2i, Dictionary]) -> void:
		var row: int = w.width + 1
		for i: int in kit.verts.size():
			var v: Vector3 = kit.verts[i]
			var tx: int = clampi(floori(v.x / World.TILE), 0, w.width - 1)
			var ty: int = clampi(floori(v.z / World.TILE), 0, w.height - 1)
			# The ground over a tile is nowhere lower than its lowest corner: a
			# point under that needs no look (most of them, and the look is dear).
			var k: int = ty * row + tx
			if k + row + 1 < w.corners.size():
				var low_c: int = mini(mini(w.corners[k], w.corners[k + 1]), mini(w.corners[k + row], w.corners[k + row + 1]))
				if v.y <= float(low_c) - ROOF_UNDER:
					continue
			if hole.has(Vector2i(floori(v.x / World.TILE), floori(v.z / World.TILE))):
				continue
			var top: float = ground(w, v.x, v.z) - ROOF_UNDER
			if v.y > top:
				kit.verts[i] = Vector3(v.x, top, v.z)

	## The ground height at a world point, on the same two triangles per
	## tile the terrain view draws. Pure.
	static func ground(w: World, x: float, z: float) -> float:
		var fx: float = clampf(x / World.TILE, 0.0, w.width)
		var fy: float = clampf(z / World.TILE, 0.0, w.height)
		var tx: int = mini(int(fx), w.width - 1)
		var ty: int = mini(int(fy), w.height - 1)
		var u: float = fx - tx
		var v: float = fy - ty
		var h0: float = w.corner(tx, ty)
		var h1: float = w.corner(tx + 1, ty)
		var h2: float = w.corner(tx + 1, ty + 1)
		var h3: float = w.corner(tx, ty + 1)
		if absf(h0 - h2) <= absf(h1 - h3):
			if u >= v:
				return h0 + (h1 - h0) * u + (h2 - h1) * v
			return h0 + (h2 - h3) * u + (h3 - h0) * v
		if u + v <= 1.0:
			return h0 + (h1 - h0) * u + (h3 - h0) * v
		return h2 + (h3 - h2) * (1.0 - u) + (h1 - h2) * (1.0 - v)

	static func build(kit: MeshKit, marks: PackedFloat32Array, low: bool, lamps: Dictionary[Vector2i, PackedVector3Array]) -> ArrayMesh:
		var mesh: ArrayMesh = ArrayMesh.new()
		if kit.verts.is_empty():
			return mesh
		var from: int = marks.size()
		marks.resize(kit.size())
		for i: int in range(from, marks.size()):
			marks[i] = 0.0
		var uvs: PackedVector2Array = PackedVector2Array()
		uvs.resize(kit.verts.size())
		var near: Dictionary[Vector2i, PackedVector3Array] = {}
		for i: int in kit.verts.size():
			var m: float = marks[i]
			var lit: float = 0.0
			if m > 5.0 and m < 25.0 and not low:
				lit = lamp_light(kit.verts[i], near, lamps)
			uvs[i] = Vector2(lit, m)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = kit.verts
		arrays[Mesh.ARRAY_NORMAL] = kit.norms
		arrays[Mesh.ARRAY_COLOR] = kit.cols
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

	## Warm light from the tunnel lamps near a point, 0 to about 1. near keeps
	## the lamps of each cell and the eight round it, gathered once a build.
	static func lamp_light(p: Vector3, near: Dictionary[Vector2i, PackedVector3Array], lamps: Dictionary[Vector2i, PackedVector3Array]) -> float:
		var cell: Vector2i = Vector2i(floori(p.x / World.TILE), floori(p.z / World.TILE))
		if not near.has(cell):
			var got: PackedVector3Array = PackedVector3Array()
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var key: Vector2i = cell + Vector2i(dx, dy)
					if lamps.has(key):
						for l: Vector3 in lamps[key]:
							got.append(l)
			near[cell] = got
		var sum: float = 0.0
		for l: Vector3 in near[cell]:
			var d2: float = p.distance_squared_to(l)
			if d2 < 12.0:
				var k: float = 1.0 - d2 / 12.0
				sum += k * k
		return minf(sum, 1.0)


func setup(shown: Park, used_style: ModelStyle) -> void:
	_drop_tunnels()
	park = shown
	style = used_style
	active = park != null and park.world != null and park.world.underground
	for child: Node in get_children():
		child.queue_free()
	_mouths = null
	_tunnels = null
	_cut_wall = null
	_cut_floor = null
	_view_on = false
	_cut_at = Vector3.INF
	_ground_v = -1
	_sig = -1
	_others_shape = -1
	_track_parts.clear()
	_chunk_keys.clear()
	_touched.clear()
	lamp_points = PackedVector3Array()
	_has_below = false
	# Plain shaders until this park has something under the ground.
	ModelStyle.set_underground(false)
	if not active:
		return
	# While the park opens, not in the frame the first tunnel appears.
	ModelStyle.warm_underground()
	var w: World = park.world
	_heights = Image.create_empty(w.width + 1, w.height + 1, false, Image.FORMAT_RH)
	_heights_tex = ImageTexture.create_from_image(_heights)
	_holes = Image.create_empty(maxi(1, w.width), maxi(1, w.height), false, Image.FORMAT_R8)
	_holes_tex = ImageTexture.create_from_image(_holes)
	_mouths = _mesh_node("Mouths", ModelStyle.shared("solid"))
	# The cutting walls cast shadows both ways, so the light never leaks in
	# streaks where the ground meets the top of a wall.
	_mouths.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_tunnels = _mesh_node("Tunnels", ModelStyle.shared("solid"))
	_cut_wall = _mesh_node("CutWall", ModelStyle.shared("solid"))
	_cut_floor = _mesh_node("CutFloor", ModelStyle.shared("solid"))
	_cut_wall.visible = false
	_cut_floor.visible = false
	_colors()
	_refresh()
	# The park opens with its tunnels whole.
	finish_tunnels()


func _exit_tree() -> void:
	_drop_tunnels()
	# Only when the shaders still read this park's textures: a new park view
	# may have set its own already.
	if active and ModelStyle.underground_heights() == _heights_tex:
		ModelStyle.set_underground(false)


## Called every frame by the park view. focus is the middle of the screen,
## eye the ride camera's eye while riding. Returns true while the ride
## camera is inside a tunnel, so the weather keeps its drops out.
func update_view(focus: Vector3, riding: bool, eye: Vector3, low_quality: bool) -> bool:
	if not active:
		return false
	if low_quality != low:
		low = low_quality
		_sig = -1
	var w: World = park.world
	if w.ground_version != _ground_v:
		_update_heights()
	if w.paths.version != _told_paths or w.ground_version != _told_ground:
		_due = true
	if _due or _signature() != _sig:
		_refresh()
		_cut_at = Vector3.INF
	finish_tunnels(false)
	if _view_on:
		var c: Vector3 = _view_center if _view_center.is_finite() else focus
		if not _cut_at.is_finite() or Vector2(c.x - _cut_at.x, c.z - _cut_at.z).length() > CUT_STEP or absf(c.y - _cut_at.y) > CUT_STEP:
			_build_cut(c)
	return riding and is_below_ground(eye)


## The underground view on or off. center is the point to cut around (the
## build point or the selection); Vector3.INF follows the middle of the
## screen. Calling it again with a new center moves the cut.
func set_view(on: bool, center: Vector3 = Vector3.INF) -> void:
	var was: bool = _view_on
	_view_on = on and active
	_view_center = center
	if not _view_on:
		if was:
			ModelStyle.set_underground_cut(Vector4.ZERO)
		if _cut_wall != null:
			_cut_wall.visible = false
			_cut_floor.visible = false
		_cut_at = Vector3.INF
		_apply_shaders()
		return
	if not was:
		_apply_shaders()
	if center.is_finite() and _cut_at.is_finite() and Vector2(center.x - _cut_at.x, center.z - _cut_at.z).length() > CUT_STEP:
		_build_cut(center)


func view_on() -> bool:
	return _view_on


## True once after the shared materials switched between the plain and the
## underground shaders, so the park view can hand the figures the new values.
func take_shader_change() -> bool:
	var out: bool = _shader_change
	_shader_change = false
	return out


## The underground shaders only while something is under the ground or the
## view is on: a park that allows it but has no tunnel yet pays nothing.
func _apply_shaders() -> void:
	var want: bool = active and (_has_below or _view_on)
	var now: bool = _heights_tex != null and ModelStyle.underground_heights() == _heights_tex
	if want == now:
		return
	if want:
		ModelStyle.set_underground(true, _heights_tex, _holes_tex, Vector2(park.world.width, park.world.height))
		if _view_on and _cut_at.is_finite():
			ModelStyle.set_underground_cut(Vector4(_cut_at.x, _cut_at.z, RADIUS, 1.0))
	else:
		ModelStyle.set_underground(false)
	_shader_change = true


## True when a world point is under the ground and not in a tunnel mouth.
func is_below_ground(p: Vector3) -> bool:
	if not active or not p.is_finite():
		return false
	var w: World = park.world
	var t: Vector2i = Vector2i(floori(p.x / World.TILE), floori(p.z / World.TILE))
	if not w.in_map(t) or _hole.has(t):
		return false
	return p.y < ground(p.x, p.z) - 0.5


## The ground height at a world point, on the same two triangles per tile the
## terrain view draws. Pure.
func ground(x: float, z: float) -> float:
	return ground_on(park.world, x, z)


static func ground_on(w: World, x: float, z: float) -> float:
	return _KeepUnder.ground(w, x, z)


## Tunnel mouth tiles, for tests.
func mouth_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_hole.keys())
	return out


func arch_count() -> int:
	return _arches.size()


## Triangles drawn by this view now, for the cost notes.
func triangles() -> int:
	finish_tunnels()
	var n: int = 0
	for mi: MeshInstance3D in [_mouths, _tunnels, _cut_wall, _cut_floor]:
		if mi != null and mi.visible and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			n += int(mi.mesh.surface_get_array_len(0) / 3.0)
	return n


func _mesh_node(label: String, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _colors() -> void:
	var g: ShaderMaterial = ModelStyle.shared("ground")
	var warm: Color = _col(g.get_shader_parameter("strata_warm"), ModelStyle.lin("earth"))
	var light: Color = _col(g.get_shader_parameter("strata_light"), ModelStyle.lin("stone"))
	var dark: Color = _col(g.get_shader_parameter("strata_dark"), ModelStyle.lin("earth_dark"))
	# Dressed stone in the land's own rock, a little paler than the cliffs.
	_stone = light.lerp(ModelStyle.lin("white"), 0.18)
	_stone_dark = light.lerp(warm, 0.45)
	_stone_wall = light.lerp(warm, 0.25)
	_tunnel_wall = dark.lerp(ModelStyle.lin("slate"), 0.35) * 0.75
	_tunnel_dark = dark.lerp(ModelStyle.lin("navy"), 0.5) * 0.7
	_tunnel_wall.a = 1.0
	_tunnel_dark.a = 1.0


## One of four earth layers for the cut, from the land's rock colors.
func _layer(i: int) -> Color:
	var g: ShaderMaterial = ModelStyle.shared("ground")
	var warm: Color = _col(g.get_shader_parameter("strata_warm"), ModelStyle.lin("earth"))
	var light: Color = _col(g.get_shader_parameter("strata_light"), ModelStyle.lin("stone"))
	var dark: Color = _col(g.get_shader_parameter("strata_dark"), ModelStyle.lin("earth_dark"))
	match i:
		0:
			return warm
		1:
			return warm.lerp(light, 0.55)
		2:
			return warm.lerp(dark, 0.35)
	return light.lerp(warm, 0.25)


static func _col(v: Variant, fallback: Color) -> Color:
	if v is Vector3:
		var p: Vector3 = v
		return Color(p.x, p.y, p.z)
	return fallback


# What is under the ground ---------------------------------------------------

## Changes when a ride's track, a ride gate or a stall changes. Paths and
## the land come in through world_changed().
func _signature() -> int:
	var w: World = park.world
	if w.shape_version != _others_shape:
		_others_shape = w.shape_version
		_others = _gates_and_stalls()
	var h: int = hash([low, _others])
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.track != null:
			h = hash([h, id, _track_part(id, r)])
	return h


## What a ride's track adds to _signature(): its version while any of it is
## in the ground, else nothing, so a piece laid on the surface leaves the
## tunnels as they are. Worked out once per track version (land that moves
## makes the tunnels again on its own).
func _track_part(id: int, r: Ride) -> int:
	var got: Vector2i = _track_parts.get(id, Vector2i(-1, 0))
	if got.x != r.track.version:
		got = Vector2i(r.track.version, 0 if Underground.track_tiles(park, r).is_empty() else r.track.version + 1)
		_track_parts[id] = got
	return got.y


## Where every ride's gates and every stall stand, and which stalls are dug in.
func _gates_and_stalls() -> int:
	var w: World = park.world
	var parts: Array = []
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		parts.append([id, r.base_z, Underground.gate_tiles_below(park, r)])
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st != null:
			parts.append([id, st.tile, Underground.stall_below(w, st)])
	return hash(parts)


## The paths or the land changed in these world chunks (the park view passes
## them on every frame they change). The tunnels are made again only when
## something under the ground or a mouth changed: a path piece that is (or
## was) not on the surface, or the land at a tile where it decides something
## under it.
func world_changed(chunks: Array[Vector2i]) -> void:
	if not active or chunks.is_empty():
		return
	var w: World = park.world
	var ground_moved: bool = w.ground_version != _told_ground
	if w.paths.version != _told_paths or ground_moved:
		for c: Vector2i in chunks:
			if _due:
				break
			if _chunk_key(c) != _chunk_keys.get(c, EMPTY_KEY):
				_due = true
			elif ground_moved and _touches(c):
				_due = true
	_told_paths = w.paths.version
	_told_ground = w.ground_version


## The key of a chunk with nothing under the ground.
const EMPTY_KEY: int = 0


## A key of the path pieces under the ground or in a mouth on a chunk's tiles
## and one tile round them: each piece, its state, its links and the land at
## its corners. EMPTY_KEY when there are none.
func _chunk_key(c: Vector2i) -> int:
	var w: World = park.world
	var r: Rect2i = Rect2i(c * World.CHUNK - Vector2i.ONE, Vector2i(World.CHUNK + 2, World.CHUNK + 2)).intersection(Rect2i(0, 0, w.width, w.height))
	var entries: Array = []
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			for id: int in w.paths.ids_at(Vector2i(x, y)):
				var n: PathNode = w.paths.node(id)
				var state: int = Underground.path_state(w, n)
				if state != Underground.SURFACE:
					entries.append(_entry(n, state))
	return _key_of(entries)


func _entry(n: PathNode, state: int) -> Array:
	var w: World = park.world
	var t: Vector2i = n.tile
	return [t.y, t.x, n.id, n.z, n.slope, n.kind, n.links, state, w.corner(t.x, t.y), w.corner(t.x + 1, t.y), w.corner(t.x + 1, t.y + 1), w.corner(t.x, t.y + 1)]


static func _key_of(entries: Array) -> int:
	if entries.is_empty():
		return EMPTY_KEY
	entries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]))))
	return hash(entries)


## True when the land of a chunk (and two tiles round it) holds a tile where
## it decides something under the ground.
func _touches(c: Vector2i) -> bool:
	if _touched.is_empty():
		return false
	var lo: Vector2i = c * World.CHUNK - Vector2i(2, 2)
	for y: int in range(lo.y, lo.y + World.CHUNK + 4):
		for x: int in range(lo.x, lo.x + World.CHUNK + 4):
			if _touched.has(Vector2i(x, y)):
				return true
	return false


## The land heights texture the underground shaders read.
func _update_heights() -> void:
	var w: World = park.world
	_ground_v = w.ground_version
	var vals: PackedFloat32Array = PackedFloat32Array()
	vals.resize((w.width + 1) * (w.height + 1))
	for i: int in vals.size():
		vals[i] = float(w.corners[i]) if i < w.corners.size() else 0.0
	var img: Image = Image.create_from_data(w.width + 1, w.height + 1, false, Image.FORMAT_RF, vals.to_byte_array())
	img.convert(Image.FORMAT_RH)
	_heights = img
	_heights_tex.update(_heights)


## What the tunnels are made from, for tests: equal after a partial update
## and a whole one.
func snapshot() -> Array:
	finish_tunnels()
	var holes: Array = []
	for t: Vector2i in _hole:
		holes.append([t, _hole[t]])
	holes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var meshes: Array = []
	for mi: MeshInstance3D in [_mouths, _tunnels]:
		meshes.append(mi.mesh.surface_get_arrays(0) if mi != null and mi.mesh != null and mi.mesh.get_surface_count() > 0 else [])
	return [holes, _arches, lamp_points, meshes, _has_below, _heights.get_data(), _holes.get_data(), _stall_tiles.keys()]


func _refresh() -> void:
	var t0: int = Time.get_ticks_usec()
	refreshes += 1
	_sig = _signature()
	_due = false
	var w: World = park.world
	_told_paths = w.paths.version
	_told_ground = w.ground_version
	if w.ground_version != _ground_v:
		_update_heights()
	_touched.clear()
	_hole.clear()
	_arches.clear()
	lamp_points = PackedVector3Array()
	_lamps_by_cell.clear()
	var mouths: MeshKit = MeshKit.new()
	var mouth_marks: PackedFloat32Array = PackedFloat32Array()
	var tunnels: MeshKit = MeshKit.new()
	var tunnel_marks: PackedFloat32Array = PackedFloat32Array()
	_stall_tiles.clear()
	for id: int in Underground.stalls_below(park, Rect2i(0, 0, park.world.width, park.world.height)):
		_stall_tiles[park.stalls.stall(id).tile] = true
	var t: int = OpenProfile.lap("ug start", t0)
	_collect_paths(tunnels, tunnel_marks)
	t = OpenProfile.lap("ug paths", t)
	_chunk_keys.clear()
	for c: Vector2i in _by_chunk:
		_chunk_keys[c] = _key_of(_by_chunk[c])
	_by_chunk.clear()
	t = OpenProfile.lap("ug chunk keys", t)
	_collect_rides(tunnels, tunnel_marks)
	t = OpenProfile.lap("ug rides", t)
	_collect_gates()
	_touch_the_rest()
	t = OpenProfile.lap("ug gates and touched", t)
	# The hole texture: 1 on every mouth tile.
	_holes.fill(Color(0, 0, 0))
	for h: Vector2i in _hole:
		_holes.set_pixel(h.x, h.y, Color(1, 0, 0))
	_holes_tex.update(_holes)
	for h: Vector2i in _hole:
		_cutting(mouths, mouth_marks, h)
	t = OpenProfile.lap("ug cuttings", t)
	for a: Dictionary in _arches:
		_arch(mouths, mouth_marks, a)
	t = OpenProfile.lap("ug arches", t)
	_mouths.mesh = _build(mouths, mouth_marks)
	t = OpenProfile.lap("ug mouths mesh", t)
	# Read before the worker has the kit.
	_has_below = not _hole.is_empty() or tunnels.size() > 0
	_start_tunnels(tunnels, tunnel_marks)
	t = OpenProfile.lap("ug tunnels started", t)
	_apply_shaders()
	OpenProfile.lap("ug shaders", t)


## The tiles where the land decides something under it (see _touched),
## besides the path pieces _collect_paths() marks: mouths, every tile a ride's
## track or gate stands on and every stall's tile, under the ground or not
## (raised land may bury them).
func _touch_the_rest() -> void:
	for t: Vector2i in _hole:
		_touched[t] = true
	for t: Vector2i in _stall_tiles:
		_touched[t] = true
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st != null:
			_touched[st.tile] = true
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		for st: int in park.rides.station_count(r):
			for which: String in ["entrance", "exit"]:
				_touched[RideArea._gate(r, which, st)] = true
		if r.track == null:
			continue
		for seg: TrackSegment in r.track.segments:
			for box: Array in seg.boxes:
				_touched[Vector2i(int(box[0]), int(box[1]))] = true


## Path tunnels: mouths on PORTAL pieces, a tunnel on every BELOW piece.
func _collect_paths(kit: MeshKit, marks: PackedFloat32Array) -> void:
	var w: World = park.world
	var by_chunk: Dictionary[Vector2i, Array] = _by_chunk
	by_chunk.clear()
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n == null:
			continue
		var state: int = Underground.path_state(w, n)
		if state == Underground.SURFACE:
			continue
		_touched[n.tile] = true
		# The chunk keys (_chunk_key()) read each chunk and one tile round it.
		var entry: Array = _entry(n, state)
		var seen: Dictionary[Vector2i, bool] = {}
		for d: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			var c: Vector2i = Vector2i(floori(float(n.tile.x + d.x) / World.CHUNK), floori(float(n.tile.y + d.y) / World.CHUNK))
			if seen.has(c):
				continue
			seen[c] = true
			if not by_chunk.has(c):
				by_chunk[c] = []
			by_chunk[c].append(entry)
		if state == Underground.BELOW:
			_path_tunnel(kit, marks, n)
			continue
		var fl: PackedFloat32Array = PackedFloat32Array()
		for k: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)]:
			fl.append(_deck(n, k.x, k.y) - DECK_UNDER)
		_add_hole(n.tile, fl, false)
		for d: int in 4:
			var m: PathNode = w.paths.node(n.links[d])
			if m != null and Underground.path_state(w, m) == Underground.BELOW:
				var e: Vector2 = _edge_mid(d)
				var at_edge: float = _deck(n, e.x, e.y)
				_arches.append({"tile": n.tile, "dir": d, "u": 0.0, "bottom": at_edge - DECK_UNDER, "crown": at_edge + PATH_ROOM - 0.1, "half": 1.5})


## The deck height at a point of a path piece, lx and lz from the tile middle.
static func _deck(n: PathNode, lx: float, lz: float) -> float:
	if n.slope < 0:
		return float(n.z)
	var d: Vector2i = World.DIRS[n.slope]
	var t: float = (lx * d.x + lz * d.y) / World.TILE + 0.5
	return float(n.z) + float(PathNode.SLOPE_RISE) * clampf(t, 0.0, 1.0)


## The middle of a tile edge, from the tile middle.
static func _edge_mid(d: int) -> Vector2:
	return Vector2(World.DIRS[d]) * World.TILE * 0.5


func _add_hole(t: Vector2i, fl: PackedFloat32Array, track: bool) -> void:
	var w: World = park.world
	# The floor never stands above the ground at a corner.
	var c: Array[Vector2i] = [Vector2i(t.x, t.y), Vector2i(t.x + 1, t.y), Vector2i(t.x + 1, t.y + 1), Vector2i(t.x, t.y + 1)]
	for i: int in 4:
		fl[i] = minf(fl[i], float(w.corner(c[i].x, c[i].y)))
	if _hole.has(t):
		var old: PackedFloat32Array = _hole[t]["floor"]
		for i: int in 4:
			fl[i] = minf(fl[i], old[i])
		track = track or bool(_hole[t]["track"])
	_hole[t] = {"floor": fl, "track": track}


## Track tunnels. The track is walked in train order: tiles where the ride
## is wholly under the ground get a tunnel, its mouth tiles a cutting, and
## an arch stands where the track passes from one to the other.
func _collect_rides(kit: MeshKit, marks: PackedFloat32Array) -> void:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.track == null or r.track.segments.is_empty():
			continue
		var tiles: Array[Dictionary] = Underground.track_tiles(park, r)
		if tiles.is_empty():
			continue
		var below: Dictionary[Vector2i, bool] = {}
		var portal: Dictionary[Vector2i, float] = {}
		for t: Dictionary in tiles:
			var tile: Vector2i = Vector2i(int(t["x"]), int(t["y"]))
			if int(t["state"]) == Underground.BELOW:
				below[tile] = true
			else:
				portal[tile] = minf(float(portal.get(tile, 1.0e6)), _box_rail(r, tile))
		var under: float = maxf(0.7, r.track.clearance_below() - 0.3) if not r.track.hangs() else r.track.clearance_below() - 0.2
		var above: float = maxf(2.2, r.track.clearance_above() - 0.15)
		# Samples along the whole track, about a meter apart.
		var pts: PackedVector3Array = PackedVector3Array()
		var fws: PackedVector3Array = PackedVector3Array()
		for seg: TrackSegment in r.track.segments:
			var n: int = maxi(2, ceili(seg.length / (2.0 if low else 1.0)))
			for k: int in n + 1:
				if k == 0 and not pts.is_empty():
					continue
				var f: Transform3D = seg.frame_at(seg.length * float(k) / float(n))
				pts.append(f.origin)
				fws.append(-f.basis.z)
		# Mouth tiles: the floor follows the rail at each corner.
		for tile: Vector2i in portal:
			if below.has(tile):
				continue
			var fl: PackedFloat32Array = PackedFloat32Array([1.0e6, 1.0e6, 1.0e6, 1.0e6])
			var corners: Array[Vector2] = [Vector2(tile.x, tile.y), Vector2(tile.x + 1, tile.y), Vector2(tile.x + 1, tile.y + 1), Vector2(tile.x, tile.y + 1)]
			var best: PackedFloat32Array = PackedFloat32Array([1.0e9, 1.0e9, 1.0e9, 1.0e9])
			for p: Vector3 in pts:
				if floori(p.x / World.TILE) != tile.x or floori(p.z / World.TILE) != tile.y:
					continue
				for i: int in 4:
					var d2: float = Vector2(p.x, p.z).distance_squared_to(corners[i] * World.TILE)
					if d2 < best[i]:
						best[i] = d2
						fl[i] = p.y - under
			for i: int in 4:
				if fl[i] > 1.0e5:
					fl[i] = float(portal[tile]) - under
			_add_hole(tile, fl, true)
		_track_tunnel(kit, marks, pts, fws, below, under, above)


## The lowest rail of a ride over a tile.
func _box_rail(r: Ride, tile: Vector2i) -> float:
	var out: float = 1.0e6
	for seg: TrackSegment in r.track.segments:
		for box: Array in seg.boxes:
			if int(box[0]) == tile.x and int(box[1]) == tile.y:
				out = minf(out, float(box[4]))
	return out


## Ride gates dug into the ground: a cutting when they reach the surface.
func _collect_gates() -> void:
	var w: World = park.world
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		for gate: Vector2i in Underground.gate_tiles_below(park, r):
			var level: float = float(r.base_z)
			if level + float(PathNode.CLEARANCE) <= float(w.tile_low(gate)):
				continue
			_add_hole(gate, PackedFloat32Array([level - 0.05, level - 0.05, level - 0.05, level - 0.05]), false)
			for d: int in 4:
				for nid: int in w.paths.ids_at(gate + World.DIRS[d]):
					var m: PathNode = w.paths.node(nid)
					if m != null and absi(m.z - int(level)) <= 2 and Underground.path_state(w, m) == Underground.BELOW:
						_arches.append({"tile": gate, "dir": d, "u": 0.0, "bottom": level - 0.05, "crown": level + PATH_ROOM - 0.1, "half": 1.5})
						break


# Mouths -----------------------------------------------------------------------

## One mouth tile: a floor, and stone walls up to the ground on every side
## that does not open onto the next mouth tile or into the tunnel.
func _cutting(kit: MeshKit, marks: PackedFloat32Array, t: Vector2i) -> void:
	var w: World = park.world
	var info: Dictionary = _hole[t]
	var fl: PackedFloat32Array = info["floor"]
	var x0: float = t.x * World.TILE
	var z0: float = t.y * World.TILE
	var x1: float = x0 + World.TILE
	var z1: float = z0 + World.TILE
	var p: Array[Vector3] = [Vector3(x0, fl[0], z0), Vector3(x1, fl[1], z0), Vector3(x1, fl[2], z1), Vector3(x0, fl[3], z1)]
	var floor_col: Color = ModelStyle.matte(_stone_dark.lerp(ModelStyle.lin("slate"), 0.3) if bool(info["track"]) else _stone_dark)
	kit.quad_flat(p[0], p[1], p[2], p[3], floor_col, Vector3.UP)
	# Corner indexes along each edge, in World.edge_corners order.
	var edge_ix: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(3, 2), Vector2i(0, 3)]
	for d: int in 4:
		var n: Vector2i = t + World.DIRS[d]
		var ia: int = edge_ix[d].x
		var ib: int = edge_ix[d].y
		var a: Vector3 = p[ia]
		var b: Vector3 = p[ib]
		var inward: Vector3 = -Vector3(World.DIRS[d].x, 0.0, World.DIRS[d].y)
		if _hole.has(n):
			# A step down to the next mouth tile where its floor is lower.
			var nf: PackedFloat32Array = _hole[n]["floor"]
			var nix: Vector2i = edge_ix[(d + 2) % 4]
			var na: float = nf[nix.x]
			var nb: float = nf[nix.y]
			if a.y > na + 0.05 or b.y > nb + 0.05:
				kit.quad_flat(Vector3(a.x, minf(na, a.y), a.z), Vector3(b.x, minf(nb, b.y), b.z), b, a, floor_col, -inward)
			continue
		if _arch_at(t, d):
			continue
		var c: Vector2i = w.edge_corners(t, d)
		var ta: float = float(c.x)
		var tb: float = float(c.y)
		if ta <= a.y + 0.05 and tb <= b.y + 0.05:
			continue
		var at: Vector3 = Vector3(a.x, maxf(ta, a.y), a.z) + inward * 0.02
		var bt: Vector3 = Vector3(b.x, maxf(tb, b.y), b.z) + inward * 0.02
		var ab: Vector3 = a + inward * 0.02
		var bb: Vector3 = b + inward * 0.02
		_courses(kit, ab, bb, at.y, bt.y, inward)
		# A darker foot, so the wall sits on the floor.
		kit.quad_flat(ab + inward * 0.01, bb + inward * 0.01, bb + inward * 0.01 + Vector3.UP * minf(0.35, bt.y - bb.y), ab + inward * 0.01 + Vector3.UP * minf(0.35, at.y - ab.y), ModelStyle.matte(_stone_dark), inward)
		# A pale coping along the top, a little proud of the ground.
		if not low:
			_coping(kit, at, bt, inward, 0.28, 0.12)
	_mark(kit, marks, MARK_KEEP)


## A stone wall face from a and b (its foot) up to heights ta and tb, in
## courses of dressed stone about 0.7 m high.
func _courses(kit: MeshKit, a: Vector3, b: Vector3, ta: float, tb: float, inward: Vector3) -> void:
	var tone: Array[Color] = [ModelStyle.matte(_stone_wall), ModelStyle.matte(_stone_wall.lerp(_stone_dark, 0.3)), ModelStyle.matte(_stone_wall.lerp(_stone, 0.35))]
	var step: float = 1.4 if low else 0.7
	# The wall in (s, y): s runs 0 at a to 1 at b. Each course is this shape
	# clipped to a band, so no course pokes above the sloped top line.
	var wall: PackedVector2Array = PackedVector2Array([Vector2(0.0, a.y), Vector2(1.0, b.y), Vector2(1.0, tb), Vector2(0.0, ta)])
	var y0: float = floorf(minf(a.y, b.y) / step) * step
	var k: int = 0
	while y0 < maxf(ta, tb) and k < 60:
		var band: PackedVector2Array = _clip_y(_clip_y(wall, y0, true), y0 + step, false)
		if band.size() >= 3:
			var col: Color = tone[posmod(int(roundf(y0 / step)) * 2 + k % 2, 3)]
			var pts: Array[Vector3] = []
			for q: Vector2 in band:
				pts.append(Vector3(lerpf(a.x, b.x, q.x), q.y, lerpf(a.z, b.z, q.x)))
			for i: int in range(1, pts.size() - 1):
				kit.tri_flat(pts[0], pts[i], pts[i + 1], col, inward)
		y0 += step
		k += 1


## Keeps the part of a polygon above y (keep_above) or below it.
static func _clip_y(poly: PackedVector2Array, y: float, keep_above: bool) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = poly.size()
	for i: int in n:
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % n]
		var p_in: bool = p.y >= y if keep_above else p.y <= y
		var q_in: bool = q.y >= y if keep_above else q.y <= y
		if p_in:
			out.append(p)
		if p_in != q_in and absf(q.y - p.y) > 0.00001:
			var f: float = (y - p.y) / (q.y - p.y)
			out.append(p.lerp(q, f))
	return out


func _arch_at(t: Vector2i, d: int) -> bool:
	for a: Dictionary in _arches:
		if a["tile"] == t and int(a["dir"]) == d:
			return true
	return false


## A stone strip on top of a wall from a to b, reaching width into the
## mouth and rising up above the line.
func _coping(kit: MeshKit, a: Vector3, b: Vector3, inward: Vector3, width: float, up: float) -> void:
	var col: Color = ModelStyle.matte(_stone)
	var a2: Vector3 = a + inward * width
	var b2: Vector3 = b + inward * width
	var lift: Vector3 = Vector3.UP * up
	kit.quad_flat(a + lift - inward * 0.02, b + lift - inward * 0.02, b2 + lift, a2 + lift, col, Vector3.UP)
	kit.quad_flat(a2, b2, b2 + lift, a2 + lift, col, inward)
	kit.quad_flat(a2 - lift * 0.5, b2 - lift * 0.5, b2, a2, ModelStyle.matte(_stone_dark), inward)


## A stone arch on one edge of a mouth tile, facing the open cutting.
## a: {"tile", "dir", "u", "bottom", "crown", "half"}.
func _arch(kit: MeshKit, marks: PackedFloat32Array, a: Dictionary) -> void:
	var w: World = park.world
	var t: Vector2i = a["tile"]
	var d: int = int(a["dir"])
	var dv: Vector2i = World.DIRS[d]
	var out: Vector3 = -Vector3(dv.x, 0.0, dv.y)
	# Along the edge, in World.edge_corners order (x for north and south).
	var along: Vector3 = Vector3(1, 0, 0) if d == 0 or d == 2 else Vector3(0, 0, 1)
	var mid2: Vector2 = Vector2(t.x * World.TILE + 2.0, t.y * World.TILE + 2.0) + _edge_mid(d)
	var mid: Vector3 = Vector3(mid2.x, 0.0, mid2.y)
	var c: Vector2i = w.edge_corners(t, d)
	var hw: float = float(a["half"])
	var u0: float = clampf(float(a["u"]), -2.0 + hw + 0.25, 2.0 - hw - 0.25)
	var yb: float = float(a["bottom"])
	var top_a: float = float(c.x)
	var top_b: float = float(c.y)
	var crown: float = minf(float(a["crown"]), lerpf(top_a, top_b, (u0 + 2.0) / 4.0) - 0.2)
	crown = maxf(crown, yb + hw + 0.6)
	var spring: float = crown - hw
	var face: float = 0.04
	var pt: Callable = func(u: float, y: float, o: float) -> Vector3: return mid + along * u + Vector3(0.0, y, 0.0) + out * o
	# The face line: the ground at the edge, and never lower than the arch.
	var top: Callable = func(u: float) -> float:
		var arch_y: float = spring + sqrt(maxf(hw * hw - (u - u0) * (u - u0), 0.0)) if absf(u - u0) < hw else yb
		return maxf(lerpf(top_a, top_b, (u + 2.0) / 4.0), arch_y + 0.45)
	# A warmer, darker face, so the pale ring round the opening stands out.
	var stone: Color = ModelStyle.matte(_stone_wall.lerp(_stone_dark, 0.55))
	var deep: Color = ModelStyle.matte(_stone_dark * 0.7)
	# Piers each side of the opening.
	for side: Vector2 in [Vector2(-2.0, u0 - hw), Vector2(u0 + hw, 2.0)]:
		var ua: float = side.x
		var ub: float = side.y
		if low:
			kit.quad_flat(pt.call(ua, yb, face), pt.call(ub, yb, face), pt.call(ub, top.call(ub), face), pt.call(ua, top.call(ua), face), stone, out)
		else:
			# Laid in courses, like the cutting's walls.
			_courses(kit, pt.call(ua, yb, face), pt.call(ub, yb, face), top.call(ua), top.call(ub), out)
	# Over the opening, in strips down to the arch.
	var steps: int = 6 if low else 12
	for i: int in steps:
		var a0: float = PI * float(i) / float(steps)
		var a1: float = PI * float(i + 1) / float(steps)
		var ua0: float = u0 + hw * cos(a0)
		var ua1: float = u0 + hw * cos(a1)
		var ya0: float = spring + hw * sin(a0)
		var ya1: float = spring + hw * sin(a1)
		kit.quad_flat(pt.call(ua0, ya0, face), pt.call(ua1, ya1, face), pt.call(ua1, top.call(ua1), face), pt.call(ua0, top.call(ua0), face), stone, out)
		# The inside of the arch, back into the hill.
		kit.quad_flat(pt.call(ua0, ya0, face), pt.call(ua1, ya1, face), pt.call(ua1, ya1, -0.6), pt.call(ua0, ya0, -0.6), deep, -Vector3(0.0, 1.0, 0.0) * 0.5 + along * -cos((a0 + a1) * 0.5))
	for s: float in [-1.0, 1.0]:
		var uj: float = u0 + hw * s
		kit.quad_flat(pt.call(uj, yb, face), pt.call(uj, spring, face), pt.call(uj, spring, -0.6), pt.call(uj, yb, -0.6), deep, along * -s)
	# The arch ring: wedge stones, a keystone in park gold, square stones
	# down the sides.
	var ring: int = 7 if low else 9
	var pale: Color = ModelStyle.matte(_stone)
	var shade: Color = ModelStyle.matte(_stone.lerp(_stone_dark, 0.35))
	for i: int in ring:
		var gap: float = 0.035
		var a0: float = PI * float(i) / float(ring) + gap
		var a1: float = PI * float(i + 1) / float(ring) - gap
		var key: bool = i == (ring >> 1)
		var r_out: float = hw + (0.72 if key else 0.5)
		var col: Color = ModelStyle.gloss(ModelStyle.lin("gold")) if key else (pale if i % 2 == 0 else shade)
		# Deep enough to frame the mouth as a train runs in.
		var o1: float = face + ((0.26 if key else 0.16) if low else (0.5 if key else 0.38))
		var q: Array[Vector3] = []
		for pr: Vector2 in [Vector2(a0, hw), Vector2(a1, hw), Vector2(a1, r_out), Vector2(a0, r_out)]:
			q.append(Vector3(u0 + pr.y * cos(pr.x), spring + pr.y * sin(pr.x), 0.0))
		_block(kit, pt, q, face, o1, col, out)
	if not low:
		var y: float = yb
		var k: int = 0
		while y < spring - 0.2:
			var h: float = minf(0.55, spring - y)
			var wide: float = 0.5 if k % 2 == 0 else 0.34
			for s: float in [-1.0, 1.0]:
				var ui: float = u0 + hw * s
				var uo: float = u0 + (hw + wide) * s
				var q: Array[Vector3] = [Vector3(minf(ui, uo), y + 0.02, 0.0), Vector3(maxf(ui, uo), y + 0.02, 0.0), Vector3(maxf(ui, uo), y + h - 0.02, 0.0), Vector3(minf(ui, uo), y + h - 0.02, 0.0)]
				_block(kit, pt, q, face, face + 0.3, pale if k % 2 == 0 else shade, out)
			y += h
			k += 1
	# Coping along the top of the face.
	var ca: Vector3 = pt.call(-2.0, top.call(-2.0), face)
	var cb: Vector3 = pt.call(2.0, top.call(2.0), face)
	_coping(kit, ca, cb, out, 0.3, 0.16)
	# Two lanterns on brackets, and a little round sign over the keystone.
	var lamp_y: float = minf(spring + 0.1, yb + 2.3)
	for s: float in [-1.0, 1.0]:
		var ul: float = clampf(u0 + (hw + 0.3) * s, -1.78, 1.78)
		var base: Vector3 = pt.call(ul, lamp_y, face + (0.0 if low else 0.3))
		kit.box(Transform3D(_basis(along, out), base + out * 0.14 + Vector3(0, -0.05, 0)), Vector3(0.04, 0.04, 0.14), ModelStyle.metal(ModelStyle.lin("navy")), 0.0)
		var lc: Vector3 = base + out * 0.3 + Vector3(0, -0.12, 0)
		kit.box(Transform3D(_basis(along, out), lc + Vector3(0, 0.2, 0)), Vector3(0.13, 0.04, 0.13), ModelStyle.metal(ModelStyle.lin("navy")), 0.0)
		kit.box(Transform3D(_basis(along, out), lc), Vector3(0.1, 0.16, 0.1), ModelStyle.glow(ModelStyle.lin("bulb_warm")), 0.0)
		kit.box(Transform3D(_basis(along, out), lc + Vector3(0, -0.19, 0)), Vector3(0.08, 0.03, 0.08), ModelStyle.metal(ModelStyle.lin("navy")), 0.0)
	var room: float = top.call(u0) - (crown + 0.72)
	if room > 0.75 and not low:
		var sc: Vector3 = pt.call(u0, crown + 0.72 + minf(room, 1.1) * 0.5, face + 0.1)
		kit.pictogram(Transform3D(_basis(along, out), sc), 0.3, ModelStyle.gloss(ModelStyle.lin("navy")), ModelStyle.gloss(ModelStyle.lin("sun")), "star", ModelStyle.metal(ModelStyle.lin("gold")))
	_mark(kit, marks, MARK_KEEP)


## A basis with x along the edge and z facing out of the face.
static func _basis(along: Vector3, out: Vector3) -> Basis:
	return Basis(along, Vector3.UP, out).orthonormalized()


## A stone block on the face: q is four corners (u, y) on the face, from o0
## to o1 out of it.
func _block(kit: MeshKit, pt: Callable, q: Array[Vector3], o0: float, o1: float, col: Color, out: Vector3) -> void:
	var f: Array[Vector3] = []
	var b: Array[Vector3] = []
	for v: Vector3 in q:
		f.append(pt.call(v.x, v.y, o1))
		b.append(pt.call(v.x, v.y, o0))
	kit.quad_flat(f[0], f[1], f[2], f[3], col, out)
	var mid: Vector3 = (f[0] + f[1] + f[2] + f[3]) * 0.25
	for i: int in 4:
		var j: int = (i + 1) % 4
		var side_mid: Vector3 = (f[i] + f[j]) * 0.5
		kit.quad_flat(b[i], b[j], f[j], f[i], col, side_mid - mid)


# Tunnels ------------------------------------------------------------------------

## A path piece wholly under the ground: tiled walls on the sides with no
## tunnel beyond, a roof, a floor under the deck and a lamp.
func _path_tunnel(kit: MeshKit, marks: PackedFloat32Array, n: PathNode) -> void:
	var w: World = park.world
	var x0: float = n.tile.x * World.TILE
	var z0: float = n.tile.y * World.TILE
	var ks: Array[Vector2] = [Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)]
	var deck: PackedFloat32Array = PackedFloat32Array()
	for k: Vector2 in ks:
		deck.append(_deck(n, k.x, k.y))
	var cp: Array[Vector3] = []
	for i: int in 4:
		cp.append(Vector3(x0 + 2.0 + ks[i].x, deck[i], z0 + 2.0 + ks[i].y))
	var queue: bool = n.kind == PathNode.KIND_QUEUE
	var tile_col: Color = ModelStyle.matte(ModelStyle.lin("cream"))
	var band: Color = ModelStyle.gloss(ModelStyle.lin("queue" if queue else "teal"))
	var low_col: Color = ModelStyle.matte(ModelStyle.lin("warm_white").lerp(ModelStyle.lin("teal"), 0.12))
	var roof: Color = ModelStyle.matte(_tunnel_wall.lerp(ModelStyle.lin("cream"), 0.45))
	var under: Vector3 = Vector3(0, -DECK_UNDER, 0)
	kit.quad_flat(cp[0] + under, cp[1] + under, cp[2] + under, cp[3] + under, ModelStyle.matte(_tunnel_dark), Vector3.UP)
	_mark(kit, marks, MARK_LOW)
	var edge_ix: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(3, 2), Vector2i(0, 3)]
	var lamp_done: bool = false
	for d: int in 4:
		var m: PathNode = w.paths.node(n.links[d])
		if m != null and Underground.path_state(w, m) != Underground.SURFACE:
			continue
		if _stall_tiles.has(n.tile + World.DIRS[d]):
			continue
		var inward: Vector3 = -Vector3(World.DIRS[d].x, 0.0, World.DIRS[d].y)
		var a: Vector3 = cp[edge_ix[d].x] + inward * 0.08
		var b: Vector3 = cp[edge_ix[d].y] + inward * 0.08
		var cols: int = 2 if low else 4
		for i: int in cols:
			var pa: Vector3 = a.lerp(b, float(i) / float(cols))
			var pb: Vector3 = a.lerp(b, float(i + 1) / float(cols))
			kit.quad_flat(pa + under, pb + under, pb + Vector3(0, 0.85, 0), pa + Vector3(0, 0.85, 0), low_col, inward)
			kit.quad_flat(pa + Vector3(0, 0.85, 0), pb + Vector3(0, 0.85, 0), pb + Vector3(0, 1.05, 0), pa + Vector3(0, 1.05, 0), band, inward)
			_mark(kit, marks, MARK_LOW)
			kit.quad_flat(pa + Vector3(0, 1.05, 0), pb + Vector3(0, 1.05, 0), pb + Vector3(0, PATH_ROOM, 0), pa + Vector3(0, PATH_ROOM, 0), tile_col, inward)
			_mark(kit, marks, MARK_ROOF)
		if not lamp_done:
			lamp_done = true
			var lp: Vector3 = (a + b) * 0.5 + Vector3(0, 2.1, 0) + inward * 0.06
			_lamp(kit, lp, inward, along_of(d))
			_mark(kit, marks, MARK_ROOF)
	var top: Vector3 = Vector3(0, PATH_ROOM, 0)
	kit.quad_flat(cp[0] + top, cp[1] + top, cp[2] + top, cp[3] + top, roof, Vector3.DOWN)
	if not lamp_done:
		var mid: Vector3 = (cp[0] + cp[2]) * 0.5 + Vector3(0, PATH_ROOM - 0.1, 0)
		kit.box(Transform3D(Basis.IDENTITY, mid), Vector3(0.35, 0.06, 0.12), ModelStyle.glow(ModelStyle.lin("bulb_warm")), 0.0)
		_add_lamp(mid)
	_mark(kit, marks, MARK_ROOF)


static func along_of(d: int) -> Vector3:
	return Vector3(1, 0, 0) if d == 0 or d == 2 else Vector3(0, 0, 1)


## A wall lamp: a dark plate with a warm glowing pane, facing inward.
func _lamp(kit: MeshKit, at: Vector3, inward: Vector3, along: Vector3) -> void:
	var b: Basis = Basis(along, Vector3.UP, inward).orthonormalized()
	var navy: Color = ModelStyle.metal(ModelStyle.lin("navy"))
	if low:
		kit.box(Transform3D(b, at), Vector3(0.22, 0.13, 0.03), navy, 0.0)
		kit.box(Transform3D(b, at + inward * 0.05), Vector3(0.17, 0.08, 0.04), ModelStyle.glow(ModelStyle.lin("bulb_warm")), 0.0)
	else:
		# A bulkhead lamp: a plate, a round glass and two bars over it.
		kit.box(Transform3D(b, at), Vector3(0.3, 0.2, 0.03), navy, 0.01)
		kit.cylinder(at + inward * 0.02, at + inward * 0.13, 0.11, 0.1, 8, ModelStyle.glow(ModelStyle.lin("bulb_warm")), true, true)
		for s: float in [-0.05, 0.05]:
			kit.box(Transform3D(b, at + inward * 0.14 + Vector3.UP * s), Vector3(0.13, 0.015, 0.015), navy, 0.0)
	_add_lamp(at + inward * 0.3)


func _add_lamp(p: Vector3) -> void:
	lamp_points.append(p)
	var cell: Vector2i = Vector2i(floori(p.x / World.TILE), floori(p.z / World.TILE))
	if not _lamps_by_cell.has(cell):
		_lamps_by_cell[cell] = PackedVector3Array()
	_lamps_by_cell[cell].append(p)


## A tunnel around the track on its tiles wholly under the ground: a
## level floor, straight walls and a round roof, sized to the ride's room,
## with ribs every few meters and lamps on alternate sides. Each stretch ends
## exactly on the tile edge where an arch stands.
func _track_tunnel(kit: MeshKit, marks: PackedFloat32Array, pts: PackedVector3Array, fws: PackedVector3Array, below: Dictionary[Vector2i, bool], under: float, above: float) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var inside: PackedByteArray = PackedByteArray()
	inside.resize(n)
	for i: int in n:
		var t: Vector2i = Vector2i(floori(pts[i].x / World.TILE), floori(pts[i].z / World.TILE))
		inside[i] = 1 if below.has(t) and not _hole.has(t) else 0
	var i: int = 0
	while i < n:
		if inside[i] == 0:
			i += 1
			continue
		var run_p: PackedVector3Array = PackedVector3Array()
		var run_f: PackedVector3Array = PackedVector3Array()
		if i > 0:
			var e: Vector3 = _cross(pts[i - 1], pts[i])
			run_p.append(e)
			run_f.append(fws[i])
			_track_arch(pts[i - 1], pts[i], e, under, above)
		var j: int = i
		while j < n and inside[j] == 1:
			run_p.append(pts[j])
			run_f.append(fws[j])
			j += 1
		if j < n:
			var e2: Vector3 = _cross(pts[j - 1], pts[j])
			run_p.append(e2)
			run_f.append(fws[j - 1])
			_track_arch(pts[j], pts[j - 1], e2, under, above)
		_tube(kit, marks, run_p, run_f, under, above)
		i = j


## An arch where the track passes from the mouth tile at outside into the
## tunnel tile at inside, crossing the edge at e.
func _track_arch(outside: Vector3, inside: Vector3, e: Vector3, under: float, above: float) -> void:
	var a: Vector2i = Vector2i(floori(outside.x / World.TILE), floori(outside.z / World.TILE))
	var b: Vector2i = Vector2i(floori(inside.x / World.TILE), floori(inside.z / World.TILE))
	var d: int = World.DIRS.find(b - a)
	if d < 0 or not _hole.has(a) or _arch_at(a, d):
		return
	var mid: Vector2 = Vector2(a.x * World.TILE + 2.0, a.y * World.TILE + 2.0) + _edge_mid(d)
	var u: float = e.x - mid.x if d == 0 or d == 2 else e.z - mid.y
	_arches.append({"tile": a, "dir": d, "u": u, "bottom": e.y - under, "crown": e.y + above - 0.2, "half": 1.55})


## Where the line from a to b leaves a's tile.
static func _cross(a: Vector3, b: Vector3) -> Vector3:
	var best: float = 1.0
	for axis: int in [0, 2]:
		var pa: float = a[axis] / World.TILE
		var pb: float = b[axis] / World.TILE
		if floori(pa) == floori(pb) or is_equal_approx(pa, pb):
			continue
		var edge: float = float(maxi(floori(pa), floori(pb)))
		var t: float = (edge - pa) / (pb - pa)
		best = minf(best, clampf(t, 0.0, 1.0))
	return a.lerp(b, best)


func _tube(kit: MeshKit, marks: PackedFloat32Array, p: PackedVector3Array, fw: PackedVector3Array, under: float, above: float) -> void:
	if p.size() < 2:
		return
	var hw: float = 1.75
	var spring: float = maxf(0.4, above - hw)
	var rise: float = above - spring
	# The cross section, x across and y up from the rail. High quality has
	# more rows on the walls, so a lamp lights a round pool on its wall.
	var rows: Array[float] = []
	if not low:
		rows = [0.8, 1.3]
	var prof: Array[Vector2] = [Vector2(-hw, -under), Vector2(hw, -under), Vector2(hw, 0.3)]
	for y: float in rows:
		if y < spring - 0.2:
			prof.append(Vector2(hw, y))
	prof.append(Vector2(hw, spring))
	var arch_steps: int = 4 if low else 8
	for k: int in range(1, arch_steps):
		var a: float = PI * float(k) / float(arch_steps)
		prof.append(Vector2(hw * cos(a), spring + rise * sin(a)))
	prof.append(Vector2(-hw, spring))
	for k: int in range(rows.size() - 1, -1, -1):
		if rows[k] < spring - 0.2:
			prof.append(Vector2(-hw, rows[k]))
	prof.append(Vector2(-hw, 0.3))
	prof.append(Vector2(-hw, -under))
	var center: Vector2 = Vector2(0.0, spring * 0.6)
	# Each corner's way into the tunnel, across and up.
	var ins: Array[Vector2] = []
	for k: int in prof.size():
		var s0: Vector2 = prof[k]
		if s0.y <= -under + 0.01:
			ins.append(Vector2(0.0, 1.0))
		elif absf(s0.x) >= hw - 0.01 and s0.y <= spring + 0.01:
			ins.append(Vector2(-signf(s0.x), 0.0))
		else:
			ins.append((center - s0).normalized())
	var dist: float = 0.0
	var next_lamp: float = LAMP_GAP * 0.5
	var next_ring: float = RING_GAP * 0.5
	var lamp_side: float = 1.0
	for i: int in p.size() - 1:
		var fa: Vector3 = Vector3(fw[i].x, 0.0, fw[i].z)
		var fb: Vector3 = Vector3(fw[i + 1].x, 0.0, fw[i + 1].z)
		if fa.length_squared() < 0.01 or fb.length_squared() < 0.01:
			continue
		var ra: Vector3 = fa.normalized().cross(Vector3.UP).normalized()
		var rb: Vector3 = fb.normalized().cross(Vector3.UP).normalized()
		var step: float = p[i].distance_to(p[i + 1])
		var d0: float = dist
		dist += step
		for k: int in prof.size() - 1:
			var s0: Vector2 = prof[k]
			var s1: Vector2 = prof[k + 1]
			var floor_part: bool = k == 0
			var a0: Vector3 = _wall_at(p[i], ra, s0, ins[k], under)
			var a1: Vector3 = _wall_at(p[i], ra, s1, ins[k + 1], under)
			var b0: Vector3 = _wall_at(p[i + 1], rb, s0, ins[k], under)
			var b1: Vector3 = _wall_at(p[i + 1], rb, s1, ins[k + 1], under)
			var m: float = MARK_LOW if maxf(s0.y, s1.y) <= 0.31 else MARK_ROOF
			if floor_part:
				var fc: Color = ModelStyle.matte(_tunnel_dark)
				var up: Vector3 = Vector3.UP
				kit.quad(a0, b0, b1, a1, up, up, up, up, fc, fc, fc, fc)
			elif low:
				var wc: Color = ModelStyle.matte(_tunnel_wall)
				var na: Vector3 = ra * ins[k].x + Vector3.UP * ins[k].y
				var nb: Vector3 = rb * ins[k].x + Vector3.UP * ins[k].y
				var na1: Vector3 = ra * ins[k + 1].x + Vector3.UP * ins[k + 1].y
				var nb1: Vector3 = rb * ins[k + 1].x + Vector3.UP * ins[k + 1].y
				kit.quad(a0, b0, b1, a1, na, nb, nb1, na1, wc, wc, wc, wc)
			else:
				# Rough rock: corners pushed in and out a little, flat faces,
				# each a slightly different stone.
				var h: float = _rough((a0 + b1) * 0.5 + Vector3(0.37, 0.0, 0.0))
				var wc2: Color = _tunnel_wall * (0.84 + 0.3 * h)
				if h > 0.82:
					wc2 = wc2.lerp(_stone_dark, 0.45)
				wc2.a = 1.0
				var hint: Vector3 = (ra * (ins[k].x + ins[k + 1].x) + Vector3.UP * (ins[k].y + ins[k + 1].y))
				kit.quad_flat(a0, b0, b1, a1, ModelStyle.matte(wc2), hint)
			_mark(kit, marks, m)
		if not low:
			while dist >= next_ring:
				var t: float = clampf((next_ring - d0) / maxf(step, 0.001), 0.0, 1.0)
				var r: Vector3 = ra.lerp(rb, t).normalized()
				_ring(kit, marks, p[i].lerp(p[i + 1], t), r, prof, ins, under)
				next_ring += RING_GAP
		while dist >= next_lamp:
			var t: float = clampf((next_lamp - d0) / maxf(step, 0.001), 0.0, 1.0)
			var at: Vector3 = p[i].lerp(p[i + 1], t)
			var r: Vector3 = ra.lerp(rb, t).normalized()
			var lp: Vector3 = at + r * (hw - 0.03) * lamp_side + Vector3.UP * 1.25
			_lamp(kit, lp, -r * lamp_side, Vector3.UP.cross(-r * lamp_side).normalized())
			_mark(kit, marks, MARK_ROOF)
			lamp_side = -lamp_side
			next_lamp += LAMP_GAP


## Meters between the rings that frame a ride's tunnel, and how deep and
## how far in from the wall each is.
const RING_GAP: float = 3.2
const RING_DEEP: float = 0.34
const RING_IN: float = 0.17
## How far the rock of a tunnel wall pushes in and out.
const ROUGH_M: float = 0.08


## A corner of the tunnel wall: on the cross section at c with right r,
## pushed in or out along its way in (rougher on High). The floor stays flat.
func _wall_at(c: Vector3, r: Vector3, s: Vector2, inward: Vector2, under: float) -> Vector3:
	var at: Vector3 = c + r * s.x + Vector3.UP * s.y
	if low or s.y <= -under + 0.01:
		return at
	var push: float = (_rough(at) - 0.5) * 2.0 * ROUGH_M
	return at + (r * inward.x + Vector3.UP * inward.y) * push


## A number from 0 to 1 that only depends on the point (the same corner of
## two neighbouring faces gets the same).
static func _rough(v: Vector3) -> float:
	var h: float = sin(snappedf(v.x, 0.01) * 12.9898 + snappedf(v.y, 0.01) * 78.233 + snappedf(v.z, 0.01) * 37.719) * 43758.5453
	return h - floorf(h)


## A ring of pale stone standing in from the wall and roof, RING_DEEP long
## along the track, so the tunnel rushes by.
func _ring(kit: MeshKit, marks: PackedFloat32Array, c: Vector3, r: Vector3, prof: Array[Vector2], ins: Array[Vector2], under: float) -> void:
	var f: Vector3 = Vector3.UP.cross(r).normalized() * RING_DEEP * 0.5
	var face: Color = ModelStyle.matte(_stone.lerp(_tunnel_wall, 0.35))
	var side: Color = ModelStyle.matte(_stone.lerp(_stone_dark, 0.45).lerp(_tunnel_wall, 0.3))
	for k: int in range(1, prof.size() - 1):
		var s0: Vector2 = prof[k]
		var s1: Vector2 = prof[k + 1]
		var w0: Vector3 = c + r * s0.x + Vector3.UP * s0.y
		var w1: Vector3 = c + r * s1.x + Vector3.UP * s1.y
		var n0: Vector3 = r * ins[k].x + Vector3.UP * ins[k].y
		var n1: Vector3 = r * ins[k + 1].x + Vector3.UP * ins[k + 1].y
		var i0: Vector3 = w0 + n0 * RING_IN
		var i1: Vector3 = w1 + n1 * RING_IN
		kit.quad_flat(i0 - f, i0 + f, i1 + f, i1 - f, face, n0 + n1)
		kit.quad_flat(w0 - f, i0 - f, i1 - f, w1 - f, side, -f)
		kit.quad_flat(w0 + f, i0 + f, i1 + f, w1 + f, side, f)
		_mark(kit, marks, MARK_LOW if maxf(s0.y, s1.y) <= 0.31 else MARK_ROOF)


# The underground view -------------------------------------------------------

## Cuts the ground away in a circle round c: an earth floor below the
## lowest thing under the ground there, and a wall of layered earth round
## the edge. The far half of the wall shows; the near half faces away.
func _build_cut(c: Vector3) -> void:
	_cut_at = c
	var w: World = park.world
	var r_wall: float = RADIUS / cos(PI / float(CUT_SIDES))
	var rect: Rect2i = Rect2i(floori((c.x - RADIUS) / World.TILE), floori((c.z - RADIUS) / World.TILE), ceili(RADIUS * 2.0 / World.TILE) + 1, ceili(RADIUS * 2.0 / World.TILE) + 1)
	var floor_y: float = 1.0e6
	for id: int in Underground.paths_below(w, rect):
		var n: PathNode = w.paths.node(id)
		if n != null and Vector2(n.tile.x * World.TILE + 2.0 - c.x, n.tile.y * World.TILE + 2.0 - c.z).length() < RADIUS + 3.0:
			floor_y = minf(floor_y, float(n.z) - 0.6)
	for rid: int in Underground.rides_below(park, rect):
		var r: Ride = park.rides.ride(rid)
		for seg: TrackSegment in r.track.segments:
			for box: Array in seg.boxes:
				var t: Vector2i = Vector2i(int(box[0]), int(box[1]))
				if rect.has_point(t) and Underground.box_state(w, box) != Underground.SURFACE:
					floor_y = minf(floor_y, float(box[2]) - 0.4)
	if is_below_ground(c):
		floor_y = minf(floor_y, c.y - 1.5)
	var lowest: float = 1.0e6
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		lowest = minf(lowest, ground(c.x + cos(a) * RADIUS * 0.7, c.z + sin(a) * RADIUS * 0.7))
	lowest = minf(lowest, ground(c.x, c.z))
	floor_y = minf(floor_y, lowest - 2.5)
	floor_y = maxf(floor_y, -2.0)
	_cut_floor_y = floor_y
	var wall: MeshKit = MeshKit.new()
	var wall_marks: PackedFloat32Array = PackedFloat32Array()
	var tops: PackedVector3Array = PackedVector3Array()
	var bots: PackedFloat32Array = PackedFloat32Array()
	var top_max: float = -1.0e6
	for k: int in CUT_SIDES:
		var a: float = TAU * float(k) / float(CUT_SIDES)
		var x: float = c.x + cos(a) * r_wall
		var z: float = c.z + sin(a) * r_wall
		var g: float = ground(x, z)
		tops.append(Vector3(x, g + 0.06, z))
		bots.append(minf(floor_y, g - 0.1))
		top_max = maxf(top_max, g)
	# Layers of earth by height: dark soil under the grass, then bands of
	# the land's own rock, a little darker with depth.
	var key: Array = [c, floor_y, tops, bots, low, w.ground_version]
	for i: int in _cuts.size():
		if _cuts[i][0] == key:
			var hit: Array = _cuts[i]
			_cuts.remove_at(i)
			_cuts.append(hit)
			_show_cut(c, hit[1], hit[2])
			return
	var layers: Array[Color] = [_layer(0), _layer(1), _layer(2), _layer(3)]
	var soil: Color = ModelStyle.matte(ModelStyle.lin("earth_dark").lerp(ModelStyle.lin("wood"), 0.5) * 0.75)
	for k: int in CUT_SIDES:
		var j: int = (k + 1) % CUT_SIDES
		var ta: Vector3 = tops[k]
		var tb: Vector3 = tops[j]
		var na: Vector3 = Vector3(c.x - ta.x, 0.0, c.z - ta.z).normalized()
		var nb: Vector3 = Vector3(c.x - tb.x, 0.0, c.z - tb.z).normalized()
		var ya: float = ta.y
		var yb: float = tb.y
		# Soil: the top 0.6 m.
		var sa: float = maxf(bots[k], ya - 0.6)
		var sb: float = maxf(bots[j], yb - 0.6)
		wall.quad(ta, tb, Vector3(tb.x, sb, tb.z), Vector3(ta.x, sa, ta.z), na, nb, nb, na, soil, soil, soil, soil)
		# Then 1.2 m bands down to the floor, counted from a fixed height so
		# they line up all round.
		var band_top: float = floorf((top_max - 0.6) / 1.2) * 1.2 + 1.2
		var y: float = band_top
		var li: int = 0
		while y > floor_y - 1.2 and li < 40:
			var y0: float = y - 1.2
			var a_hi: float = minf(sa, y)
			var b_hi: float = minf(sb, y)
			var a_lo: float = maxf(bots[k], y0)
			var b_lo: float = maxf(bots[j], y0)
			if a_hi > a_lo + 0.01 or b_hi > b_lo + 0.01:
				var col: Color = layers[posmod(int(roundf(y0 / 1.2)), 4)]
				col = ModelStyle.matte(col * clampf(1.0 - (top_max - y0) * 0.03, 0.6, 1.0))
				wall.quad(Vector3(ta.x, maxf(a_hi, a_lo), ta.z), Vector3(tb.x, maxf(b_hi, b_lo), tb.z), Vector3(tb.x, b_lo, tb.z), Vector3(ta.x, a_lo, ta.z), na, nb, nb, na, col, col, col, col)
			y = y0
			li += 1
	_mark(wall, wall_marks, MARK_KEEP)
	var wall_mesh: ArrayMesh = _build(wall, wall_marks)
	# The floor: rings of the same pieces, never above the ground, darker
	# toward the wall so it reads as the bottom of a pit.
	var fl: MeshKit = MeshKit.new()
	var fl_marks: PackedFloat32Array = PackedFloat32Array()
	var rings: int = 4 if low else 7
	var earth: Color = ModelStyle.lin("earth_dark").lerp(ModelStyle.lin("navy"), 0.28)
	var prev: PackedVector3Array = PackedVector3Array()
	var prev_c: Color = earth
	for ring: int in rings + 1:
		var f: float = float(ring) / float(rings)
		var rr: float = r_wall * f
		var cur: PackedVector3Array = PackedVector3Array()
		for k: int in CUT_SIDES:
			var a: float = TAU * float(k) / float(CUT_SIDES)
			var x: float = c.x + cos(a) * rr
			var z: float = c.z + sin(a) * rr
			cur.append(Vector3(x, minf(floor_y, ground(x, z) - 0.1), z))
		var cur_c: Color = ModelStyle.matte(earth * (1.0 - 0.45 * f * f))
		if ring > 0:
			for k: int in CUT_SIDES:
				var j: int = (k + 1) % CUT_SIDES
				fl.quad(prev[k], prev[j], cur[j], cur[k], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, prev_c, prev_c, cur_c, cur_c)
		prev = cur
		prev_c = cur_c
	_mark(fl, fl_marks, MARK_KEEP)
	var made: Array = [key, wall_mesh, _build(fl, fl_marks)]
	_cuts.append(made)
	if _cuts.size() > CUT_KEEP:
		_cuts.pop_front()
	_show_cut(c, made[1], made[2])


func _show_cut(c: Vector3, wall: ArrayMesh, floor_mesh: ArrayMesh) -> void:
	_cut_wall.mesh = wall
	_cut_floor.mesh = floor_mesh
	_cut_wall.visible = true
	_cut_floor.visible = true
	ModelStyle.set_underground_cut(Vector4(c.x, c.z, RADIUS, 1.0))


# Mesh helpers -------------------------------------------------------------------

## Gives every vertex added since the last call the mark m.
static func _mark(kit: MeshKit, marks: PackedFloat32Array, m: float) -> void:
	var from: int = marks.size()
	marks.resize(kit.size())
	for i: int in range(from, marks.size()):
		marks[i] = m


## Keeps tunnel walls and roofs under the ground they run in: a roof that
## would come up through a low hill is pressed down to just under its
## surface. Mouth tiles keep theirs (the ground opens there).
func _keep_under(kit: MeshKit) -> void:
	_KeepUnder.run(kit, park.world, _hole)


## The mesh with the marks in UV.y and the tunnel lamps' light in UV.x.
func _build(kit: MeshKit, marks: PackedFloat32Array) -> ArrayMesh:
	return _KeepUnder.build(kit, marks, low, _lamps_by_cell)


## Finishes the tunnels on a worker (_TunnelJob); the ones on show stay
## until it is done. One job runs at a time and nothing waits for it: a
## change while it runs is kept as the next job (a newer one replaces it),
## started when the running one is done. A land drag thus shows each
## finished answer and ends on the last state (R43-L1).
func _start_tunnels(kit: MeshKit, marks: PackedFloat32Array) -> void:
	var job: _TunnelJob = _TunnelJob.new()
	job.kit = kit
	job.marks = marks
	var w: World = World.new()
	w.width = park.world.width
	w.height = park.world.height
	w.corners = park.world.corners.duplicate()
	job.world = w
	job.hole = _hole.duplicate()
	job.lamps = _lamps_by_cell.duplicate()
	job.low = low
	job.delay_ms = tunnel_delay_ms
	if _tun_job != null:
		_tun_next = job
		return
	_run_tunnels(job)


func _run_tunnels(job: _TunnelJob) -> void:
	job.task = WorkerThreadPool.add_task(job.run, false, "Tunnels")
	_tun_job = job


## Waits for a running tunnel job and lets its answer and the next go
## (the view goes, or shows another park).
func _drop_tunnels() -> void:
	_tun_next = null
	if _tun_job != null:
		_wait_tunnels(_tun_job)
		_tun_job = null


func _wait_tunnels(job: _TunnelJob) -> void:
	if not WorkerThreadPool.is_task_completed(job.task):
		tunnel_waits += 1
	WorkerThreadPool.wait_for_task_completion(job.task)


## Puts finished tunnels on show and starts the next job. now: waits for
## them, the next job included (opening, tests, pictures).
func finish_tunnels(now: bool = true) -> void:
	while _tun_job != null:
		if not now and not WorkerThreadPool.is_task_completed(_tun_job.task):
			return
		_wait_tunnels(_tun_job)
		# A job that made no mesh leaves the tunnels on show as they are.
		if _tunnels != null and _tun_job.mesh != null:
			_tunnels.mesh = _tun_job.mesh
		tunnel_answers += 1
		_tun_job = null
		if _tun_next != null:
			var next: _TunnelJob = _tun_next
			_tun_next = null
			_run_tunnels(next)
		if not now:
			return
