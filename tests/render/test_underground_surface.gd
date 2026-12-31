# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Nothing of a piece under the ground shows on the ground above it: a track
## of every coaster type run 6 m under a hill leaves the hill's terrain as it
## was, lays no bed or post on it, and lights nothing on it at night.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## The hill: tiles HILL_X0 to HILL_X1 across, every row, 6 m high on top.
const HILL_X0: int = 26
const HILL_X1: int = 46
const HIGH: int = 6
## The inside of the hill, well away from the mouths, in meters along x.
const IN_X0: float = (HILL_X0 + 4) * 4.0
const IN_X1: float = (HILL_X1 - 4) * 4.0

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park(96)
	park.world.underground = true
	var w: World = park.world
	for cy: int in range(0, w.height + 1):
		for cx: int in range(HILL_X0, HILL_X1 + 1):
			var edge: int = mini(cx - HILL_X0, HILL_X1 - cx)
			w.set_corner(cx, cy, mini(HIGH, edge * 2))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


func _update() -> void:
	for f: int in 3:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		view.terrain.finish_pending()
		view.tracks.finish_prepared()


func _coaster_types() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at("res://data/coasters"):
		if f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out


## Every coaster type that can, one row each: a station west of the hill
## and straight track through it. Returns the ride ids that reached the
## far side of the hill's inside.
func _tunnels() -> Array[int]:
	var ids: Array[int] = []
	var row: int = 3
	for type: String in _coaster_types():
		if row > park.world.height - 4:
			break
		var id: int = Fx.start(park, 8, row, 0, 1, 3, type)
		if id == 0:
			continue
		var ride: Ride = park.rides.ride(id)
		for i: int in 60:
			if ride.track.end_position(true).x > IN_X1 + 8.0:
				break
			if not park.execute(TrackArea.track_build(id, true, "straight")).ok:
				break
		if ride.track.end_position(true).x > IN_X1:
			ids.append(id)
		row += 4
	# And a footpath through the hill on the last row.
	var tiles: Array = []
	for x: int in range(HILL_X0 - 4, HILL_X1 + 5):
		tiles.append([x, park.world.height - 2, 0, -1])
	var r: CommandResult = park.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, "a path through the hill: %s" % r.error)
	return ids


## Every mesh vertex under a node, in world space.
func _verts(node: Node, out: PackedVector3Array) -> void:
	# Hidden nodes count too: the near, middle and far meshes of the track
	# take turns with the zoom.
	if node.is_queued_for_deletion():
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi: MeshInstance3D = node
		var xf: Transform3D = _world_xf(mi)
		for s: int in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				out.append(xf * v)
	for c: Node in node.get_children():
		_verts(c, out)


## The node's transform up to the view (the tests run before the tree is
## ready, so no global_transform).
func _world_xf(n: Node3D) -> Transform3D:
	var xf: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != null and p != view and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func _inside(p: Vector3) -> bool:
	return p.x > IN_X0 and p.x < IN_X1


## Terrain vertices over the hill's inside: position to color.
func _hilltop() -> Dictionary[Vector3i, Color]:
	var out: Dictionary[Vector3i, Color] = {}
	var stack: Array[Node] = [view.terrain]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_queued_for_deletion() or (n is Node3D and not (n as Node3D).visible):
			continue
		stack.append_array(n.get_children())
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
			continue
		var mi: MeshInstance3D = n
		for s: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			for i: int in vs.size():
				var p: Vector3 = _world_xf(mi) * vs[i]
				if _inside(p) and p.y > HIGH - 0.5:
					out[Vector3i(roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0))] = cs[i] if i < cs.size() else Color.WHITE
	return out


func test_a_track_under_a_hill_leaves_the_ground_above_unchanged() -> void:
	_update()
	var before: Dictionary[Vector3i, Color] = _hilltop()
	assert_true(before.size() > 100, "the hill top is drawn")
	var ids: Array[int] = _tunnels()
	assert_true(ids.size() >= 5, "tunnels of several coaster types: %d" % ids.size())
	_update()
	var after: Dictionary[Vector3i, Color] = _hilltop()
	var changed: int = 0
	for k: Vector3i in before.keys():
		if not after.has(k) or not after[k].is_equal_approx(before[k]):
			changed += 1
	assert_eq(changed, 0, "the terrain over the tunnels is as it was")
	assert_eq(after.size(), before.size(), "no terrain added or taken over the tunnels")


func test_nothing_of_the_track_comes_up_through_the_hill() -> void:
	var ids: Array[int] = _tunnels()
	assert_true(ids.size() >= 5, "tunnels of several coaster types: %d" % ids.size())
	_update()
	var verts: PackedVector3Array = PackedVector3Array()
	_verts(view.tracks, verts)
	# The tunnel walls and roofs (the underground view's own) too.
	_verts(view.underground, verts)
	var w: World = park.world
	var up: int = 0
	var below: int = 0
	var first: Vector3 = Vector3.INF
	for v: Vector3 in verts:
		if _inside(v) and v.y < 1.5:
			below += 1
		if _inside(v) and v.y > w.ground_at(v.x, v.z) - 0.05:
			up += 1
			if first == Vector3.INF:
				first = v
	assert_true(below > 1000, "the rails in the tunnels are drawn: %d" % below)
	assert_eq(up, 0, "no bed, post, booth, path or tunnel roof on the hill (first at %s)" % str(first))
	var paths: PackedVector3Array = PackedVector3Array()
	_verts(view.paths, paths)
	var path_up: int = 0
	for v: Vector3 in paths:
		if _inside(v) and v.y > w.ground_at(v.x, v.z) - 0.05:
			path_up += 1
	assert_eq(path_up, 0, "nothing of the path on the hill")


func test_lights_under_the_hill_light_nothing_on_it() -> void:
	var ids: Array[int] = _tunnels()
	assert_true(ids.size() >= 5)
	view.set_night(1.0, 0)
	_update()
	var img: Image = view.lighting.light_image
	assert_not_null(img, "the light map is made")
	var w: World = park.world
	var lit: int = 0
	var size: Vector2 = Vector2(w.width, w.height) * World.TILE
	for y: int in img.get_height():
		for x: int in img.get_width():
			var mx: float = (float(x) + 0.5) / float(img.get_width()) * size.x
			if mx > IN_X0 + 10.0 and mx < IN_X1 - 10.0:
				var c: Color = img.get_pixel(x, y)
				if c.r + c.g + c.b > 0.0:
					lit += 1
	assert_eq(lit, 0, "no light pools on the hill from the tunnels")
