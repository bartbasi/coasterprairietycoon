# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Caps on top of walls, and roofs that stand on walls (DESIGN 18.1a and
## 18.1b): the carry rule, the height, no posts, a wall under a roof stays,
## undo and saves.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const WALL: String = "wall_brick"
const ROOF: String = "candy_roof_gumdrop"
const CAP: String = "test_edge_cap"
## Open grass on the guest fixture's map, away from its paths.
const OPEN: Vector2i = Vector2i(5, 5)


func _wall(park: Park, side: int, def_id: String = WALL) -> int:
	var placed: CommandResult = park.execute(WorldArea.scenery_place_edge(def_id, OPEN.x, OPEN.y, side))
	assert_true(placed.ok, placed.error)
	return int(placed.data.get("id", 0))


func _roof(level: int = -1) -> Dictionary:
	var command: Dictionary = WorldArea.scenery_place(ROOF, OPEN.x, OPEN.y, 0)
	if level >= 0:
		command["level"] = level
	return command


func _add_cap(park: Park) -> void:
	var cap: SceneryDef = SceneryDef.new()
	cap.id = CAP
	cap.name = "Test cap"
	cap.build_cost = 300
	cap.clearance = 3
	cap.cap = true
	cap.model_params = {"size": "E"}
	park.defs.scenery[cap.id] = cap


func _listed(park: Park, id: int) -> Dictionary:
	for d: Dictionary in park.world.scenery_in_chunk(Vector2i(0, 0)):
		if int(d["id"]) == id:
			return d
	return {}


func test_nothing_stands_on_a_cap() -> void:
	var park: Park = Fixture.make_park()
	_add_cap(park)
	_wall(park, 0)
	var cap: int = _wall(park, 0, CAP)
	assert_eq(int(park.world.scenery_item(cap)["level"]), 1, "a cap tops a wall")
	var refused: CommandResult = park.check(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, 0))
	assert_eq(refused.error, "on_cap")
	assert_eq(int((refused.data.get("blocker", {}) as Dictionary).get("id", 0)), cap, "the cap is named")
	assert_eq(park.check(WorldArea.scenery_place_edge(CAP, OPEN.x, OPEN.y, 0)).error, "on_cap", "not even a second cap")
	park.defs.scenery.erase(CAP)


func test_a_cap_loads_from_a_def_file_as_a_bool() -> void:
	var loader: DefLoader = DefLoader.new()
	var library: DefLibrary = DefLibrary.new()
	var data: Dictionary = {"id": "trim_test", "name": "Trim", "kind": "scenery", "cap": true, "model_params": {"size": "E"}}
	loader._add(library, "scenery", "scenery", "trim_test.json", data)
	var def: SceneryDef = library.scenery.get("trim_test")
	assert_not_null(def)
	if def != null:
		assert_true(def.cap)
	var bad: Dictionary = {"id": "trim_bad", "name": "Trim", "kind": "scenery", "cap": "yes"}
	loader._add(library, "scenery", "scenery", "trim_bad.json", bad)
	var bad_def: SceneryDef = library.scenery.get("trim_bad")
	assert_true(bad_def == null or not bad_def.cap, "a cap that is not a bool is not taken")
	assert_false(loader.errors.is_empty(), "and it is reported")


func test_walls_on_two_opposite_sides_carry_a_roof_with_no_posts() -> void:
	var park: Park = Fixture.make_park()
	var north: int = _wall(park, 0)
	_wall(park, 2)
	var check: CommandResult = park.check(_roof())
	assert_true(check.ok, check.error)
	assert_eq(int(check.data["level"]), 1, "no level given: the height of the walls")
	assert_false(bool(check.data["posts"]))
	var placed: CommandResult = park.execute(_roof())
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_eq(park.world.roof_level(id), 1)
	assert_eq(int(park.world.scenery_item(id)["z"]), World.EDGE_LEVEL_M, "on top of one wall level")
	var shown: Dictionary = _listed(park, id)
	assert_false(bool(shown["posts"]), "the view draws no posts")
	assert_eq(int(shown["roof"]), 1)
	assert_near(float((shown["pos"] as Vector3).y), 0.0, 0.001, "a model 3 m above pos sits on the walls")
	assert_false(WorldArea.on_posts(park, {"kind": World.EL_SCENERY, "id": id}))
	# The wall under it stays while the roof is there.
	var refused: CommandResult = park.check(WorldArea.scenery_remove(north))
	assert_eq(refused.error, "holds_up")
	assert_eq(int(refused.data.get("above", 0)), id)
	assert_true(park.execute(WorldArea.scenery_remove(id)).ok)
	assert_true(park.execute(WorldArea.scenery_remove(north)).ok, "free once the roof is gone")


func test_three_sides_carry_and_two_beside_each_other_do_not() -> void:
	var park: Park = Fixture.make_park()
	_wall(park, 0)
	_wall(park, 1)
	assert_true(bool(park.check(_roof()).data.get("posts", false)), "two sides at a corner: on posts as today")
	assert_eq(park.check(_roof(1)).error, "no_support", "level 1 asks for walls that carry it")
	_wall(park, 3)
	var three: CommandResult = park.check(_roof())
	assert_true(three.ok, three.error)
	assert_eq(int(three.data["level"]), 1)
	assert_false(bool(three.data["posts"]))


func test_a_roof_stands_on_the_level_asked_and_level_zero_keeps_posts() -> void:
	var park: Park = Fixture.make_park()
	for side: int in [0, 2]:
		_wall(park, side)
		_wall(park, side)
	var low: CommandResult = park.execute(_roof(1))
	assert_true(low.ok, low.error)
	var high: CommandResult = park.execute(_roof())
	assert_true(high.ok, "a second roof higher up: " + high.error)
	assert_eq(park.world.roof_level(int(high.data["id"])), 2, "no level: as high as the walls go")
	assert_eq(int(park.world.scenery_item(int(high.data["id"]))["z"]), 2 * World.EDGE_LEVEL_M)
	assert_eq(park.check(_roof(2)).error, "blocked", "one roof per tile and height")
	assert_eq(park.check(_roof(3)).error, "no_support")
	assert_eq(park.check(_roof(5)).error, "bad_value")
	var fence: Dictionary = WorldArea.scenery_place("fair_booth", 8, 8, 0)
	fence["level"] = 1
	assert_eq(park.check(fence).error, "bad_value", "level is for roofs and edge pieces")
	# Level 0 is a roof on posts, as before walls.
	var other: Park = Fixture.make_park()
	_wall(other, 0)
	_wall(other, 2)
	var posts: CommandResult = other.execute(_roof(0))
	assert_true(posts.ok, posts.error)
	assert_eq(other.world.roof_level(int(posts.data["id"])), 0)
	assert_true(bool(_listed(other, int(posts.data["id"]))["posts"]))
	assert_true(other.check(WorldArea.scenery_remove(other.world.edge_piece(OPEN, 0, 0))).ok, "a roof on posts holds no wall")


func test_a_cap_carries_no_roof() -> void:
	var park: Park = Fixture.make_park()
	_add_cap(park)
	_wall(park, 0)
	_wall(park, 2)
	_wall(park, 0, CAP)
	_wall(park, 2, CAP)
	assert_eq(int(park.check(_roof()).data.get("level", -1)), 1, "the walls under the caps carry it")
	assert_eq(park.check(_roof(2)).error, "no_support")
	park.defs.scenery.erase(CAP)


func test_a_trim_on_a_two_level_wall_leaves_the_roof_at_level_two_in_either_order() -> void:
	var park: Park = Fixture.make_park()
	_add_cap(park)
	for side: int in [1, 3]:
		_wall(park, side)
		_wall(park, side)
	# Trim on the east side first, then the roof.
	var east_cap: int = _wall(park, 1, CAP)
	var placed: CommandResult = park.execute(_roof())
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_eq(park.world.roof_level(id), 2, "the trim does not lift the roof")
	assert_eq(int(park.world.scenery_item(id)["z"]), 2 * World.EDGE_LEVEL_M, "the eave on the wall top")
	assert_near(float((_listed(park, id)["pos"] as Vector3).y), float(World.EDGE_LEVEL_M), 0.001, "origin 3 m up on two levels")
	# Then a trim on the west side, with the roof already there.
	var west_cap: CommandResult = park.execute(WorldArea.scenery_place_edge(CAP, OPEN.x, OPEN.y, 3))
	assert_true(west_cap.ok, west_cap.error)
	assert_eq(int(park.world.scenery_item(int(west_cap.data["id"]))["level"]), 2)
	# Removing a trim never touches the roof.
	assert_true(park.execute(WorldArea.scenery_remove(east_cap)).ok)
	assert_true(park.execute(WorldArea.scenery_remove(int(west_cap.data["id"]))).ok)
	assert_eq(park.world.roof_level(id), 2)
	assert_eq(park.check(WorldArea.scenery_remove(park.world.edge_piece(OPEN, 1, 1))).error, "holds_up", "the wall under it still carries it")
	park.defs.scenery.erase(CAP)


func test_undo_puts_a_roof_back_on_its_walls() -> void:
	var park: Park = Fixture.make_park()
	_wall(park, 1)
	_wall(park, 3)
	var id: int = int(park.execute(_roof()).data["id"])
	var before: String = JSON.stringify(park.world.to_dict())
	var removed: CommandResult = park.execute(WorldArea.scenery_remove(id))
	assert_true(removed.ok, removed.error)
	var back: CommandResult = park.execute(removed.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(park.world.roof_level(id), 1)
	assert_eq(JSON.stringify(park.world.to_dict()), before)
	# A roof put on posts between walls comes back on posts.
	assert_true(park.execute(WorldArea.scenery_remove(id)).ok)
	var posts: int = int(park.execute(_roof(0)).data.get("id", 0))
	assert_eq(park.world.roof_level(posts), 0)
	var lifted: CommandResult = park.execute(WorldArea.scenery_remove(posts))
	assert_true(lifted.ok, lifted.error)
	var again: CommandResult = park.execute(lifted.inverse[0])
	assert_true(again.ok, again.error)
	assert_eq(park.world.roof_level(posts), 0, "still on posts")


func test_roofs_on_walls_survive_a_load_and_a_tampered_one_goes_on_posts() -> void:
	var park: Park = Fixture.make_park()
	_wall(park, 0)
	_wall(park, 2)
	var id: int = int(park.execute(_roof()).data["id"])
	var posts: int = int(park.execute(WorldArea.scenery_place(ROOF, 9, 5, 0)).data.get("id", 0))
	assert_ne(posts, 0)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))
	var q: Park = SaveStore.park_from_dict(data.duplicate(true), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	assert_eq(q.world.roof_level(id), 1)
	assert_eq(q.world.roof_level(posts), 0)
	# Saves without the field, and tampered ones, fall back to posts.
	var items: Array = (data["world"] as Dictionary)["scenery"]
	for entry: Variant in items:
		var d: Dictionary = entry
		if int(d["id"]) == posts:
			assert_false(d.has("roof"), "a roof on posts saves as before")
			d["roof"] = 2
		if int(d["id"]) == id:
			d["roof"] = 3
	var r: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(r, SaveStore.last_error)
	if r != null:
		assert_eq(r.world.roof_level(posts), 0, "no walls there: on posts")
		assert_eq(r.world.roof_level(id), 0, "walls not that high: on posts")
		assert_eq(int(r.world.scenery_item(id)["z"]), World.EDGE_LEVEL_M, "at the height it was saved")


## Walls round a set of tiles: one on every side whose neighbor is outside.
func _house(park: Park, tiles: Array[Vector2i]) -> void:
	for t: Vector2i in tiles:
		for side: int in 4:
			if not tiles.has(t + World.DIRS[side]):
				var placed: CommandResult = park.execute(WorldArea.scenery_place_edge(WALL, t.x, t.y, side))
				assert_true(placed.ok, "wall at %s side %d: %s" % [t, side, placed.error])


func _rect(x: int, y: int, w: int, h: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for ty: int in range(y, y + h):
		for tx: int in range(x, x + w):
			out.append(Vector2i(tx, ty))
	return out


func _roof_at(park: Park, t: Vector2i, level: int = -1) -> CommandResult:
	var command: Dictionary = WorldArea.scenery_place(ROOF, t.x, t.y, 0)
	if level >= 0:
		command["level"] = level
	return park.execute(command)


func test_houses_of_any_shape_are_roofed_all_over() -> void:
	var shapes: Array = [_rect(5, 5, 2, 2), _rect(5, 5, 3, 2)]
	var ell: Array[Vector2i] = [Vector2i(5, 5), Vector2i(6, 5), Vector2i(5, 6)]
	shapes.append(ell)
	for shape: Array[Vector2i] in shapes:
		var park: Park = Fixture.make_park()
		_house(park, shape)
		# In reverse order too: roofs never carry each other.
		var ids: Array[int] = []
		for i: int in range(shape.size() - 1, -1, -1):
			var placed: CommandResult = _roof_at(park, shape[i])
			assert_true(placed.ok, "%d tiles, %s: %s" % [shape.size(), shape[i], placed.error])
			if placed.ok:
				assert_eq(park.world.roof_level(int(placed.data["id"])), 1, "on the walls at %s" % shape[i])
				ids.append(int(placed.data["id"]))
		# Undo of the whole house in reverse order: roofs, then walls.
		for id: int in ids:
			assert_true(park.execute(WorldArea.scenery_remove(id)).ok)
		for side: int in 4:
			var wall: int = park.world.edge_piece(shape[0], side, 0)
			if wall != 0:
				assert_true(park.execute(WorldArea.scenery_remove(wall)).ok, "a wall with no roof left comes down")


func test_twelve_tiles_from_wall_to_wall_carry_and_thirteen_do_not() -> void:
	var park: Park = Fixture.make_park()
	# Only two walls, across a column: 12 tiles apart (y 2 to 13).
	assert_true(park.execute(WorldArea.scenery_place_edge(WALL, 10, 2, 0)).ok)
	assert_true(park.execute(WorldArea.scenery_place_edge(WALL, 10, 13, 2)).ok)
	for y: int in [2, 7, 13]:
		assert_eq(WorldArea.roof_walls(park, Vector2i(10, y)), 1, "12 deep, tile y %d" % y)
	# 13 tiles apart (y 1 to 13).
	assert_true(park.execute(WorldArea.scenery_place_edge(WALL, 9, 1, 0)).ok)
	assert_true(park.execute(WorldArea.scenery_place_edge(WALL, 9, 13, 2)).ok)
	assert_eq(WorldArea.roof_walls(park, Vector2i(9, 7)), 0, "13 deep")
	assert_eq(park.check(WorldArea.scenery_place(ROOF, 9, 7, 0).merged({"level": 1})).error, "no_support")
	assert_true(bool(park.check(WorldArea.scenery_place(ROOF, 9, 7, 0)).data.get("posts", false)), "on posts as before")


func test_a_wall_in_the_middle_of_a_long_side_holds_its_roofs() -> void:
	var park: Park = Fixture.make_park()
	# 13 long: the row is too long, so the short way carries.
	_house(park, _rect(3, 3, 13, 2))
	var north: int = int(_roof_at(park, Vector2i(9, 3)).data.get("id", 0))
	var south: int = int(_roof_at(park, Vector2i(9, 4)).data.get("id", 0))
	assert_ne(north, 0)
	assert_ne(south, 0)
	var wall: int = park.world.edge_piece(Vector2i(9, 3), 0, 0)
	var refused: CommandResult = park.check(WorldArea.scenery_remove(wall))
	assert_eq(refused.error, "holds_up")
	assert_true(int(refused.data.get("above", 0)) in [north, south], "names a roof it carries")
	# A wall farther along with no roof in its line comes down.
	assert_true(park.check(WorldArea.scenery_remove(park.world.edge_piece(Vector2i(5, 3), 0, 0))).ok)
	assert_true(park.execute(WorldArea.scenery_remove(north)).ok)
	assert_eq(park.check(WorldArea.scenery_remove(wall)).error, "holds_up", "the far roof in its column still stands on it")
	assert_true(park.execute(WorldArea.scenery_remove(south)).ok)
	assert_true(park.check(WorldArea.scenery_remove(wall)).ok)


func test_an_inner_wall_shortens_the_span() -> void:
	var park: Park = Fixture.make_park()
	# One row of 13 tiles (x 1 to 13), walls only at its ends.
	assert_true(park.execute(WorldArea.scenery_place_edge(WALL, 1, 2, 3)).ok)
	assert_true(park.execute(WorldArea.scenery_place_edge(WALL, 13, 2, 1)).ok)
	assert_eq(WorldArea.roof_walls(park, Vector2i(7, 2)), 0, "13 wide")
	var inner: CommandResult = park.execute(WorldArea.scenery_place_edge(WALL, 6, 2, 1))
	assert_true(inner.ok, inner.error)
	for x: int in [1, 6, 7, 13]:
		assert_eq(WorldArea.roof_walls(park, Vector2i(x, 2)), 1, "x %d between two walls" % x)
	var roof: int = int(_roof_at(park, Vector2i(10, 2)).data.get("id", 0))
	assert_ne(roof, 0)
	assert_eq(park.check(WorldArea.scenery_remove(int(inner.data["id"]))).error, "holds_up", "the inner wall carries it")


func test_land_under_a_roof_on_walls_stays_put_in_the_middle_of_a_house() -> void:
	var park: Park = Fixture.make_park()
	var middle: Vector2i = Vector2i(6, 6)
	assert_true(park.execute(LandArea.raise(Rect2i(middle, Vector2i(1, 1)), 1)).ok, "the middle a little higher, so it can go down later")
	_house(park, _rect(5, 5, 3, 3))
	var roof: CommandResult = _roof_at(park, middle)
	assert_true(roof.ok, roof.error)
	var id: int = int(roof.data.get("id", 0))
	for steps: int in [1, -1]:
		var moved: CommandResult = park.check(LandArea.raise(Rect2i(middle, Vector2i(1, 1)), steps))
		assert_eq(moved.error, "ground", "steps %d" % steps)
		assert_eq(int(moved.data.get("id", 0)) if moved.data.has("id") else int((moved.data.get("blocker", {}) as Dictionary).get("id", 0)), id, "the roof is named")
	assert_true(park.execute(WorldArea.scenery_remove(id)).ok)
	assert_true(park.check(LandArea.raise(Rect2i(middle, Vector2i(1, 1)), 1)).ok, "free once the roof is gone")


func test_every_roof_the_old_rule_carried_the_new_one_carries() -> void:
	# The old rule: walls on two opposite sides, or three, of the tile itself.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261224
	for round: int in 30:
		var park: Park = Fixture.make_park()
		var sides: Array[int] = []
		for side: int in 4:
			if rng.randi_range(0, 1) == 1:
				sides.append(side)
				assert_true(park.execute(WorldArea.scenery_place_edge(WALL, OPEN.x, OPEN.y, side)).ok)
		var old: bool = sides.size() >= 3 or (sides.has(0) and sides.has(2)) or (sides.has(1) and sides.has(3))
		if old:
			assert_true(WorldArea.roof_carried(park, OPEN, 1), "sides %s" % [sides])
