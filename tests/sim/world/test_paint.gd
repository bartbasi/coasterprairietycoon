# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ground paint (DESIGN 5.2, ECONOMY 2.3): owned tiles only, $2 a changed
## tile, one action for undo.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")


func _at(p: Park, x: int, y: int) -> int:
	return p.world.paint[y * p.world.width + x]


func test_paint_changes_the_tiles_and_costs_2_dollars_a_changed_tile() -> void:
	var p: Park = F.park()
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(LandArea.paint(Rect2i(2, 2, 3, 2), 2))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 6 * 200)
	assert_eq(p.finance.cash, cash - 1200)
	assert_eq(p.finance.life_total("L23"), -1200, "landscaping in the ledger")
	assert_eq(_at(p, 2, 2), 2)
	assert_eq(_at(p, 4, 3), 2)
	assert_eq(_at(p, 5, 3), 0, "outside the rectangle")
	# Tiles that already have the paint cost nothing.
	var again: CommandResult = p.execute(LandArea.paint(Rect2i(2, 2, 4, 2), 2))
	assert_true(again.ok, again.error)
	assert_eq(again.cost, 2 * 200, "only the two new tiles")
	assert_eq(p.execute(LandArea.paint(Rect2i(2, 2, 4, 2), 2)).error, "no_change")
	assert_true(p.finance.ledger_matches())


func test_paint_is_one_undo_and_refunds() -> void:
	var p: Park = F.park()
	p.execute(LandArea.paint(Rect2i(0, 0, 2, 2), 3))
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(LandArea.paint(Rect2i(1, 1, 3, 3), 4))
	assert_true(r.ok, r.error)
	assert_eq(r.inverse.size(), 1, "one undo command")
	var back: CommandResult = p.execute(r.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(back.refund, 9 * 200)
	assert_eq(p.finance.cash, cash, "all back")
	assert_eq(_at(p, 1, 1), 3, "the old paint, not grass")
	assert_eq(_at(p, 3, 3), 0)
	assert_eq(p.execute(r.inverse[0]).error, "changed", "an undo only once")
	assert_eq(p.check({"type": "land_unpaint", "tiles": [[0, 0, 3, 0]]}).error, "bad_value", "only as an undo")


func test_only_owned_tiles_are_painted_and_good_values() -> void:
	var p: Park = F.park()
	p.world.set_owned(Vector2i(6, 6), false)
	var cash: int = p.finance.cash
	var seen: CommandResult = p.check(LandArea.paint(Rect2i(5, 5, 3, 3), 1))
	assert_true(seen.ok, seen.error)
	assert_eq(_at(p, 5, 5), 0, "check changes nothing")
	var r: CommandResult = p.execute(LandArea.paint(Rect2i(5, 5, 3, 3), 1))
	assert_true(r.ok, r.error)
	assert_eq(int(r.data["skipped"]), 1)
	assert_eq(r.cost, 8 * 200, "only the owned tiles that changed")
	assert_eq(_at(p, 6, 6), 0, "the tile not owned is left as it was")
	assert_eq(_at(p, 5, 5), 1)
	assert_true(p.execute(r.inverse[0]).ok)
	assert_eq(p.finance.cash, cash, "the undo gives back what it cost")
	assert_eq(_at(p, 5, 5), 0)
	var none: CommandResult = p.check(LandArea.paint(Rect2i(6, 6, 1, 1), 1))
	assert_eq(none.error, "not_owned", "refused when no tile is owned")
	assert_eq(none.data["tile"], Vector2i(6, 6))
	assert_eq(p.check(LandArea.paint(Rect2i(0, 0, 1, 1), 5)).error, "bad_value")
	assert_eq(p.check(LandArea.paint(Rect2i(0, 0, 1, 1), -1)).error, "bad_value")
	assert_eq(p.check(LandArea.paint(Rect2i(19, 19, 2, 2), 1)).error, "off_map")
	p.finance.cash = 100
	assert_eq(p.check(LandArea.paint(Rect2i(0, 0, 1, 1), 1)).error, "no_cash")


func test_paint_saves_and_grass_stops_growing() -> void:
	var p: Park = F.park()
	assert_true(p.execute(LandArea.paint(Rect2i(0, 0, 4, 4), 2)).ok)
	var row: PackedByteArray = PackedByteArray()
	p.world.grass_row(0, row)
	assert_eq(row[0], 0, "sand does not grow")
	assert_eq(row[5], 1)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var q: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	if q != null:
		assert_eq(q.world.paint, p.world.paint)
		assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))


## The views hear about painted tiles; the ride bonuses are not worked out
## again for a lawn's color.
func test_paint_marks_the_ground_chunk_but_not_the_ride_bonuses() -> void:
	var p: Park = F.park()
	p.world.take_dirty_chunks(World.LAYER_TERRAIN)
	p.world.clear_bonus_changes()
	assert_true(p.execute(LandArea.paint(Rect2i(1, 1, 2, 2), 3)).ok)
	var chunks: Array[Vector2i] = p.world.take_dirty_chunks(World.LAYER_TERRAIN)
	assert_true(chunks.has(Vector2i(1 / World.CHUNK, 1 / World.CHUNK)), "the chunk is marked")
	assert_false(p.world.bonus_changed(Rect2i(0, 0, 20, 20)), "no bonus work")
	var r: CommandResult = p.execute(LandArea.paint(Rect2i(1, 1, 2, 2), 0))
	assert_true(p.execute(r.inverse[0]).ok)
	assert_false(p.world.take_dirty_chunks(World.LAYER_TERRAIN).is_empty(), "undo marks it too")


## Review L6: an undo command can not repaint land the park does not own.
func test_unpaint_only_on_owned_land() -> void:
	var p: Park = F.park()
	p.world.set_owned(Vector2i(0, 0), false)
	p.world.paint[0] = 2
	var r: CommandResult = p.check({"type": "land_unpaint", "tiles": [[0, 0, 2, 0]], "undo": true})
	assert_eq(r.error, "not_owned")
