# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Edge pieces as drawn (DESIGN 18.1a): sheared along a rising edge with
## upright posts, the same for every level of a stack; drawn as their own
## item type with custom data for seeing inside. Seeing inside is a switch on
## the park view. The view only reads the park.

const SceneryViewScript = preload("res://src/render/scenery_view.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


## The two ends of a piece on a rising edge sit on the edge's end corners,
## its posts stay upright, and a piece stacked on it has the same shear.
func test_an_edge_piece_follows_the_rise_of_its_edge() -> void:
	var w: World = park.world
	var base: int = w.corner(10, 10)
	# The north edge of tile (10, 10) runs from corner (10, 10) to (11, 10).
	w.set_corner(11, 10, base + 2)
	for level: int in 2:
		var xf: Transform3D = SceneryViewScript.edge_transform(w, Vector2i(10, 10), 0, level)
		assert_eq(xf.basis.y, Vector3.UP, "posts upright")
		var ends: Array[float] = []
		for s: float in [-2.0, 2.0]:
			var p: Vector3 = xf * Vector3(s, 0.0, 0.0)
			var corner: int = w.corner(roundi(p.x / World.TILE), roundi(p.z / World.TILE))
			assert_near(p.y, float(corner + 3 * level), 0.001, "end on its corner, level %d" % level)
			ends.append(p.y)
		assert_near(absf(ends[1] - ends[0]), 2.0, 0.001, "the whole rise")
	var flat: Transform3D = SceneryViewScript.edge_transform(w, Vector2i(20, 20), 1, 0)
	assert_near(flat.basis.x.y, 0.0, 0.0001, "flat edge, no shear")
	assert_near(flat.basis.x.length(), 1.0, 0.0001)


## Edge pieces are their own item type, drawn with custom data (their level
## and height), apart from the same wall placed as a whole tile item by an
## older save. Seeing inside switches on and off on the park view and starts
## off.
func test_edge_pieces_draw_as_their_own_type_and_see_inside_switches() -> void:
	var w: World = park.world
	for x: int in range(8, 12):
		w.add_edge_scenery("castle_wall_battlement", Vector2i(x, 8), 0, 0, 0, 0, 0, true)
	w.add_edge_scenery("castle_wall_battlement", Vector2i(8, 8), 0, 1, 0, 0, 0, true)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.scenery.cull = false
	view.scenery.call("_gather", true)
	var found: bool = false
	for key: String in view.scenery.drawn_counts():
		if key.ends_with("|edge"):
			found = true
			assert_eq(view.scenery.drawn_counts()[key], 5, "every piece drawn")
	assert_true(found, "an edge item type")
	assert_false(view.see_inside_on())
	view.set_see_inside(true)
	assert_true(view.see_inside_on())
	view.set_see_inside(false)
	assert_false(view.see_inside_on())
	assert_eq(view.scenery.cut_amount(), 0.0, "no cut without a camera")


## A roof on walls and the same roof on posts in one park are drawn as two
## item types: the one on walls asks for its model with posts false.
func test_a_roof_on_walls_and_one_on_posts_are_two_types() -> void:
	park.finance.cash = 10000000
	var roof: String = "castle_roof_tile"
	for side: int in [0, 2]:
		var placed: CommandResult = park.execute(WorldArea.scenery_place_edge("castle_wall_timber", 10, 10, side))
		assert_true(placed.ok, placed.error)
	assert_true(park.execute(WorldArea.scenery_place(roof, 10, 10, 0)).ok, "the roof on walls")
	assert_true(park.execute(WorldArea.scenery_place(roof, 14, 10, 0)).ok, "the roof on posts")
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.scenery.cull = false
	view.scenery.call("_gather", true)
	var with_posts: int = 0
	var without: int = 0
	var model: String = park.defs.scenery_item(roof).model
	for key: String in view.scenery.drawn_counts():
		if not key.begins_with(model + "|"):
			continue
		if key.contains("\"posts\":false"):
			without += int(view.scenery.drawn_counts()[key])
		else:
			with_posts += int(view.scenery.drawn_counts()[key])
	assert_eq(without, 1, "one roof without posts")
	assert_eq(with_posts, 1, "one roof with posts")


## The outline of a house of these tiles: one piece on every edge between a
## house tile and an outside tile, standing on the outside tile and facing
## out (fronts out, as the wall tool builds), or on the house tile facing in.
## Returns [tile, side] for each piece.
func _house(tiles: Array[Vector2i], def_id: String, out: bool = true) -> Array:
	var w: World = park.world
	var pieces: Array = []
	for t: Vector2i in tiles:
		for side: int in 4:
			var n: Vector2i = t + World.DIRS[side]
			if tiles.has(n):
				continue
			if out:
				# On the outside tile n, on its side facing t.
				var back: int = (side + 2) % 4
				w.add_edge_scenery(def_id, n, back, 0, 0, 0, 0, true)
				pieces.append([n, back])
			else:
				w.add_edge_scenery(def_id, t, side, 0, 0, 0, 0, true)
				pieces.append([t, side])
	return pieces


func _rect(x0: int, y0: int, wide: int, deep: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(y0, y0 + deep):
		for x: int in range(x0, x0 + wide):
			out.append(Vector2i(x, y))
	return out


## Whether the shader cuts a piece for a camera looking along way (on the
## ground): the same test as in shaders/solid.gdshaderinc.
func _cut(tile: Vector2i, side: int, way: Vector2) -> bool:
	var rs: float = SceneryViewScript.room_side(park, tile, side)
	var f: Vector3 = SceneryViewScript.edge_transform(park.world, tile, side, 0).basis.z
	return rs == 0.0 or Vector2(f.x, f.z).normalized().dot(way) * rs > 0.1


## The four ways the camera looks, one per turn of the view.
const WAYS: Array[Vector2] = [Vector2(-0.7071, -0.7071), Vector2(0.7071, -0.7071), Vector2(0.7071, 0.7071), Vector2(-0.7071, 0.7071)]


## Houses with fronts out, 3 by 3, 12 by 12 and an L: every wall finds its
## room behind it, and in each of the four turns exactly the walls whose
## fronts face the camera drop, the far ones stay.
func test_rooms_are_found_by_looking_across() -> void:
	var l_shape: Array[Vector2i] = _rect(4, 20, 6, 2)
	l_shape.append_array(_rect(4, 22, 2, 4))
	var houses: Dictionary = {"3 by 3": _rect(4, 4, 3, 3), "12 by 12": _rect(12, 4, 12, 12), "L": l_shape}
	for name: String in houses:
		var pieces: Array = _house(houses[name], "castle_wall_timber")
		for pc: Array in pieces:
			assert_eq(SceneryViewScript.room_side(park, pc[0], pc[1]), -1.0, "%s: room behind the piece at %s side %d" % [name, pc[0], pc[1]])
		for way: Vector2 in WAYS:
			var cut: int = 0
			for pc: Array in pieces:
				var f: Vector3 = SceneryViewScript.edge_transform(park.world, pc[0], pc[1], 0).basis.z
				var facing: bool = Vector2(f.x, f.z).dot(way) < 0.0
				assert_eq(_cut(pc[0], pc[1], way), facing, "%s, way %s: a piece drops only when its front faces the camera" % [name, way])
				if facing:
					cut += 1
			assert_true(cut > 0 and cut < pieces.size(), "%s, way %s: some drop, some stay" % [name, way])


## Older houses with fronts in read the same; an inner wall between two rooms
## always drops; a lone fence has no room on either side.
func test_fronts_in_an_inner_wall_and_a_lone_fence() -> void:
	var w: World = park.world
	for pc: Array in _house(_rect(4, 4, 3, 3), "castle_wall_timber", false):
		assert_eq(SceneryViewScript.room_side(park, pc[0], pc[1]), 1.0, "fronts in: the room is in front")
	_house(_rect(22, 4, 6, 3), "castle_wall_timber")
	# The inner wall between x 24 and x 25.
	for y: int in range(4, 7):
		w.add_edge_scenery("castle_wall_timber", Vector2i(25, y), 3, 0, 0, 0, 0, true)
		assert_eq(SceneryViewScript.room_side(park, Vector2i(25, y), 3), 0.0, "an inner wall has rooms on both sides")
		for way: Vector2 in WAYS:
			assert_true(_cut(Vector2i(25, y), 3, way), "an inner wall drops in every turn")
	for x: int in range(4, 10):
		w.add_edge_scenery("fence_picket", Vector2i(x, 20), 0, 0, 0, 0, 0, true)
	assert_eq(SceneryViewScript.room_side(park, Vector2i(6, 20), 0), -1.0, "a lone fence: no room, the back")


## Two houses across a street 4 tiles wide: the walls facing the street are
## not inner walls, their rooms are behind them. With roofs on, the same.
func test_a_street_between_two_houses() -> void:
	park.finance.cash = 10000000
	var a: Array = _house(_rect(4, 4, 3, 3), "castle_wall_timber")
	var b: Array = _house(_rect(11, 4, 3, 3), "castle_wall_timber")
	for pc: Array in a + b:
		assert_eq(SceneryViewScript.room_side(park, pc[0], pc[1]), -1.0, "room behind %s side %d" % [pc[0], pc[1]])
	for t: Vector2i in _rect(4, 4, 3, 3):
		park.execute(WorldArea.scenery_place("castle_roof_tile", t.x, t.y, 0))
	for pc: Array in a:
		assert_eq(SceneryViewScript.room_side(park, pc[0], pc[1]), -1.0, "roofed: room behind %s side %d" % [pc[0], pc[1]])


## Only pieces over 2 m drop (a fence hides nothing): the drawn height of a
## fence is under that, a wall's over it.
func test_a_fence_is_too_low_to_drop() -> void:
	var w: World = park.world
	w.add_edge_scenery("fence_picket", Vector2i(4, 20), 0, 0, 0, 0, 0, true)
	w.add_edge_scenery("castle_wall_timber", Vector2i(8, 20), 0, 0, 0, 0, 0, true)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	var groups: Dictionary = view.scenery.get("_groups")
	var seen: int = 0
	for key: String in groups:
		if not key.ends_with("|edge"):
			continue
		var h: float = float(groups[key].get("height"))
		if key.contains("fence"):
			assert_true(h < 2.0, "fence %.2f m" % h)
			seen += 1
		else:
			assert_true(h > 2.0, "wall %.2f m: %s" % [h, key])
			seen += 1
	assert_eq(seen, 2)


## A tile is inside a room between walls met straight across both ways (12
## tiles at most wall to wall) or under a roof; not beside a lone wall.
func test_in_room() -> void:
	park.finance.cash = 10000000
	var l_shape: Array[Vector2i] = _rect(4, 20, 6, 2)
	l_shape.append_array(_rect(4, 22, 2, 4))
	_house(_rect(4, 4, 3, 3), "castle_wall_timber")
	_house(l_shape, "castle_wall_timber")
	assert_true(SceneryViewScript.in_room(park, Vector2i(5, 5)), "in a 3 by 3 house")
	assert_true(SceneryViewScript.in_room(park, Vector2i(4, 24)), "in the foot of an L")
	assert_true(SceneryViewScript.in_room(park, Vector2i(8, 21)), "in the arm of an L")
	assert_false(SceneryViewScript.in_room(park, Vector2i(9, 5)), "outside, beside a house")
	assert_false(SceneryViewScript.in_room(park, Vector2i(8, 24)), "in the bend outside an L")
	park.world.add_edge_scenery("castle_wall_timber", Vector2i(20, 12), 0, 0, 0, 0, 0, true)
	assert_false(SceneryViewScript.in_room(park, Vector2i(20, 12)), "beside a lone wall")
	assert_true(park.execute(WorldArea.scenery_place("castle_roof_tile", 24, 24, 0)).ok, "a roof on posts")
	assert_true(SceneryViewScript.in_room(park, Vector2i(24, 24)), "under a roof")


## A dragged row's ghost: every piece shown, refused ones marked by a crossed
## circle each, and one more piece adds no node, it only moves instances.
func test_a_ghost_row_of_edge_pieces() -> void:
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	var pieces: Array = []
	for i: int in 48:
		pieces.append({"def": "fence_picket", "tile": Vector2i(2 + i % 24, 6 + i / 24), "edge": 0, "level": 0, "ok": i % 12 != 5})
	view.show_ghost_edges(pieces, true)
	var ghosts: Node = view.ghosts
	var sets: Dictionary = ghosts.get("_sets")
	var shown: int = 0
	var crosses: int = 0
	for key: String in sets:
		var node: MultiMeshInstance3D = sets[key]
		if not node.visible:
			continue
		if key.begins_with("e|g|"):
			shown += node.multimesh.visible_instance_count
		elif key == "e|mark|bad":
			crosses = node.multimesh.visible_instance_count
	assert_eq(shown, 48, "every piece")
	assert_eq(crosses, 4, "a cross over each refused piece")
	var children: int = ghosts.get_child_count()
	pieces.append({"def": "fence_picket", "tile": Vector2i(2, 9), "edge": 0, "level": 0})
	view.show_ghost_edges(pieces, true)
	assert_eq(ghosts.get_child_count(), children, "no new node for one more piece")
	view.clear_ghost()
	for key: String in sets:
		assert_false((sets[key] as MultiMeshInstance3D).visible, "cleared: " + key)
	# Roofs on walls and on posts at once.
	view.show_ghost_roofs([{"def": "castle_roof_tile", "tile": Vector2i(4, 12), "y": 3.0, "posts": false}, {"def": "castle_roof_tile", "tile": Vector2i(5, 12), "y": 3.0}], true)
	var roof_sets: int = 0
	for key: String in sets:
		if key.begins_with("r|g|") and (sets[key] as MultiMeshInstance3D).visible:
			roof_sets += 1
	assert_eq(roof_sets, 2, "a roof without posts and one with")
