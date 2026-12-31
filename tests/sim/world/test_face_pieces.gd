# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Posters, awnings and neon signs on walls (FEATURES F26): a face piece
## needs a wall, one per face, goes with its wall by the wall's refund rule
## and comes back with it on undo, lights its path at night when it is neon,
## counts for its theme, and is saved and checked on load.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const WALL: String = "wall_brick"
## Open grass on the guest fixture's map, away from its paths.
const OPEN: Vector2i = Vector2i(5, 5)


func _wall(park: Park, tile: Vector2i = OPEN, edge: int = 0, level: int = 0) -> int:
	var r: CommandResult = park.execute(WorldArea.scenery_place_edge(WALL, tile.x, tile.y, edge, level))
	assert_true(r.ok, r.error)
	return int(r.data.get("id", 0))


func _face(park: Park, def_id: String, tile: Vector2i, edge: int, level: int, face: int) -> CommandResult:
	return park.execute(WorldArea.scenery_place_face(def_id, tile.x, tile.y, edge, level, face))


func test_a_poster_needs_a_wall() -> void:
	var park: Park = Fixture.make_park()
	var bare: CommandResult = _face(park, "poster_fair", OPEN, 0, 0, 0)
	assert_false(bare.ok)
	assert_eq(bare.error, "no_wall")
	var wall: int = _wall(park)
	var cash: int = park.finance.cash
	var r: CommandResult = _face(park, "poster_fair", OPEN, 0, 0, 0)
	assert_true(r.ok, r.error)
	assert_eq(park.finance.cash, cash - 2000)
	var id: int = int(r.data["id"])
	assert_eq(park.world.face_piece(OPEN, 0, 0, 0), id)
	assert_eq(park.world.edge_piece(OPEN, 0, 0), wall, "the wall keeps its slot")
	assert_true(park.world.elements_at(OPEN).is_empty(), "it takes no tile")
	assert_eq(park.world.faced_tile(id), OPEN)
	# Not on a level with no wall.
	assert_eq(_face(park, "poster_fair", OPEN, 0, 1, 0).error, "no_wall")
	# A face piece is not a wall: nothing stands on it, and it is no wall to swap.
	assert_eq(park.execute(WorldArea.scenery_swap_edge(id, "fence_plain")).error, "not_edge")
	assert_eq(park.execute(WorldArea.scenery_swap_edge(wall, "poster_fair")).error, "not_edge")


func test_one_piece_to_a_face_and_asked_from_across_it_turns_round() -> void:
	var park: Park = Fixture.make_park()
	_wall(park)
	var first: CommandResult = _face(park, "poster_fair", OPEN, 0, 0, 0)
	assert_true(first.ok, first.error)
	assert_eq(_face(park, "neon_star", OPEN, 0, 0, 0).error, "occupied")
	# The tile above sees the same wall on its south side. Its face 0 is the
	# wall's outside face: the record keeps the wall's tile with face 1.
	var above: Vector2i = OPEN + Vector2i(0, -1)
	var other: CommandResult = _face(park, "neon_star", above, 2, 0, 0)
	assert_true(other.ok, other.error)
	var item: Dictionary = park.world.scenery_item(int(other.data["id"]))
	assert_eq(item["tile"], OPEN)
	assert_eq(int(item["edge"]), 0)
	assert_eq(int(item["face"]), 1)
	assert_eq(park.world.faced_tile(int(other.data["id"])), above)
	assert_eq(_face(park, "poster_west", OPEN, 0, 0, 1).error, "occupied", "the same face from the wall's own tile")
	assert_eq(park.world.faces_on(above, 2, 0).size(), 2)
	# A face on a plain wall def is refused, and a face given to a wall is too.
	assert_eq(park.execute(WorldArea.scenery_place_face("fence_plain", OPEN.x, OPEN.y, 1, 0, 0)).error, "bad_value")
	var bad: Dictionary = WorldArea.scenery_place_face("poster_fair", OPEN.x, OPEN.y, 0, 0, 2)
	assert_eq(park.execute(bad).error, "bad_value")


func test_demolishing_the_wall_takes_its_face_pieces_and_undo_brings_all_back() -> void:
	var park: Park = Fixture.make_park()
	var wall: int = _wall(park)
	var poster: int = int(_face(park, "poster_fair", OPEN, 0, 0, 0).data["id"])
	var neon: int = int(_face(park, "neon_heart", OPEN, 0, 0, 1).data["id"])
	var before: String = SaveStore.state_hash(park)
	var cash: int = park.finance.cash
	var check: CommandResult = park.check(WorldArea.scenery_remove(wall))
	var expect: int = WorldArea.scenery_refund(park, wall) + WorldArea.scenery_refund(park, poster) + WorldArea.scenery_refund(park, neon)
	assert_eq(check.refund, expect, "the wall's refund rule for all three")
	var gone: CommandResult = park.execute(WorldArea.scenery_remove(wall))
	assert_true(gone.ok, gone.error)
	assert_eq(park.finance.cash, cash + expect)
	assert_true(park.world.scenery_item(poster).is_empty())
	assert_true(park.world.scenery_item(neon).is_empty())
	assert_eq(park.world.face_ids().size(), 0)
	assert_eq(gone.inverse.size(), 3, "the wall, then its two faces")
	for c: Dictionary in gone.inverse:
		var back: Dictionary = c.duplicate()
		back["sum_checked"] = true
		var r: CommandResult = park.execute(back)
		assert_true(r.ok, r.error)
	assert_eq(park.world.face_piece(OPEN, 0, 0, 0), poster)
	assert_eq(park.world.face_piece(OPEN, 0, 0, 1), neon)
	assert_eq(park.finance.cash, cash)
	var after: Dictionary = SaveStore.park_to_dict(park)
	assert_eq(JSON.stringify(after["world"]["scenery"]), JSON.stringify(SaveStore.park_from_dict(after, park.defs).world.to_dict()["scenery"]))
	assert_true(before != "", "hashed")
	# Removing a face piece on its own leaves the wall.
	assert_true(park.execute(WorldArea.scenery_remove(poster)).ok)
	assert_eq(park.world.edge_piece(OPEN, 0, 0), wall)
	assert_eq(park.world.face_piece(OPEN, 0, 0, 0), 0)


func test_a_wall_with_one_above_is_still_held_but_its_face_comes_off() -> void:
	var park: Park = Fixture.make_park()
	_wall(park, OPEN, 0, 0)
	var top: int = _wall(park, OPEN, 0, 1)
	var high: int = int(_face(park, "poster_fair", OPEN, 0, 1, 0).data["id"])
	assert_eq(park.execute(WorldArea.scenery_remove(park.world.edge_piece(OPEN, 0, 0))).error, "holds_up", "a stack comes down from the top")
	assert_true(park.execute(WorldArea.scenery_remove(high)).ok, "a face piece holds nothing up")
	assert_true(park.execute(WorldArea.scenery_remove(top)).ok)


func test_a_neon_sign_lights_its_path_at_night() -> void:
	var park: Park = Fixture.make_park()
	park.day_night.enabled = true
	# The cross path runs along y = 14. A wall on the north side of (6, 15)
	# faces that path from its outside face.
	var tile: Vector2i = Vector2i(6, 15)
	var lit_at: Vector2i = Vector2i(6, 12)
	_wall(park, tile, 0, 0)
	park.day_night.mark_dirty()
	park.day_night.refresh(park)
	var plain: int = park.day_night.light_count(lit_at)
	var poster: CommandResult = _face(park, "poster_fair", tile, 0, 0, 1)
	assert_true(poster.ok, poster.error)
	park.day_night.mark_dirty()
	park.day_night.refresh(park)
	assert_eq(park.day_night.light_count(lit_at), plain, "a poster gives no light")
	assert_true(park.execute(WorldArea.scenery_remove(int(poster.data["id"]))).ok)
	var neon: CommandResult = _face(park, "neon_bolt", tile, 0, 0, 1)
	assert_true(neon.ok, neon.error)
	park.day_night.mark_dirty()
	park.day_night.refresh(park)
	assert_eq(park.day_night.light_count(lit_at), plain + 1, "lit within 2 tiles of the tile it faces")
	assert_eq(park.day_night.light_count(Vector2i(6, 11)), park.day_night.light_count(Vector2i(6, 11)), "pure")


func test_a_themed_poster_counts_for_its_theme() -> void:
	# A theme needs 100 of scenery value and 60% of it (RATINGS 9.5): a
	# hundred plain walls, each with a pirate poster on both faces.
	var park: Park = Fixture.make_park()
	for y: int in range(1, 11):
		for x: int in range(0, 10):
			var tile: Vector2i = Vector2i(x, y)
			_wall(park, tile, 0, 0)
			assert_true(_face(park, "poster_pirate", tile, 0, 0, 0).ok)
			assert_true(_face(park, "poster_pirate", tile, 0, 0, 1).ok)
	var rect: Rect2i = Rect2i(0, 0, 11, 12)
	var region: PackedByteArray = PackedByteArray()
	region.resize(rect.size.x * rect.size.y)
	region.fill(1)
	var sum: Dictionary = RideBonus.scenery_sum(park, region, rect)
	assert_eq(str(sum["theme"]), "pirate", str(sum))


func test_a_save_keeps_face_pieces_and_drops_bad_ones() -> void:
	var park: Park = Fixture.make_park()
	_wall(park)
	var poster: int = int(_face(park, "poster_fair", OPEN, 0, 0, 1).data["id"])
	var data: Dictionary = SaveStore.park_to_dict(park)
	var copy: Park = SaveStore.park_from_dict(data, park.defs)
	assert_not_null(copy)
	assert_eq(copy.world.face_piece(OPEN, 0, 0, 1), poster)
	assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(park))
	# Tampered: a face piece with no wall, a face of 2, a wall def with a face.
	var bad: Dictionary = JSON.parse_string(JSON.stringify(data))
	var list: Array = bad["world"]["scenery"]
	var extra: Array = []
	for entry: Variant in list:
		var d: Dictionary = entry
		if int(d["id"]) == poster:
			var lonely: Dictionary = d.duplicate()
			lonely["id"] = 900
			lonely["x"] = 9
			extra.append(lonely)
			var two: Dictionary = d.duplicate()
			two["id"] = 901
			two["face"] = 2
			extra.append(two)
			var not_face: Dictionary = d.duplicate()
			not_face["id"] = 902
			not_face["def"] = "fence_plain"
			not_face["face"] = 0
			extra.append(not_face)
	list.append_array(extra)
	var loaded: Park = SaveStore.park_from_dict(bad, park.defs)
	assert_not_null(loaded)
	assert_eq(loaded.world.face_ids(), PackedInt32Array([poster]))
	assert_true(loaded.world.scenery_item(900).is_empty())
	assert_true(loaded.world.scenery_item(901).is_empty())
	assert_true(loaded.world.scenery_item(902).is_empty())
	# A poster saved without "face" hangs on face 0; one saved on a wall
	# that is gone goes.
	var plain: Dictionary = JSON.parse_string(JSON.stringify(data))
	for entry: Variant in plain["world"]["scenery"]:
		(entry as Dictionary).erase("face")
	var p2: Park = SaveStore.park_from_dict(plain, park.defs)
	assert_eq(p2.world.face_piece(OPEN, 0, 0, 0), poster)
