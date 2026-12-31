# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Many random land edits on a busy little park: check() always says what
## apply() then does, the terrain always keeps the 4 m rule, money moves by
## exactly the cost, check() changes nothing, and undoing everything in
## reverse gives back the same land and the same cash.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const EDITS: int = 260


func _world_hash(p: Park) -> String:
	return JSON.stringify(p.world.to_dict(), "", true).sha256_text()


func _legal(w: World) -> bool:
	for y: int in w.height:
		for x: int in w.width:
			var t: Vector2i = Vector2i(x, y)
			if w.tile_top(t) - w.tile_low(t) > LandArea.TILE_RULE:
				return false
	return true


## Hills, a path line, an elevated path, trees, a pond and land for sale.
func _busy_park(seed_value: int) -> Park:
	var p: Park = F.park(seed_value)
	var w: World = p.world
	for y: int in range(0, w.height + 1):
		for x: int in range(0, w.width + 1):
			w.set_corner(x, y, F.GROUND + ScenarioState.hill_height(6, 6, (x - 6) * (x - 6) + (y - 13) * (y - 13)))
	assert_true(_legal(w), "the starting hill keeps the rule")
	p.execute(WorldArea.path_place(F.stroke(F.row(3, 2, 12)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke(F.row(9, 14, 16), F.GROUND + 4), PathNode.KIND_PATH, "paved"))
	w.add_scenery("tree_oak", Vector2i(15, 15), 1, 0, w.tile_low(Vector2i(15, 15)), w.tile_top(Vector2i(15, 15)) + 8, 4, 0, 0, true)
	w.set_owned_rect(Rect2i(17, 0, 3, 20), false)
	w.set_sale_rect(Rect2i(17, 0, 2, 20), 4000)
	return p


func test_random_edits_check_matches_apply_and_undo_restores_everything() -> void:
	var p: Park = _busy_park(31)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var start_hash: String = _world_hash(p)
	var start_cash: int = p.finance.cash
	var undo: Array[Dictionary] = []
	var applied: int = 0
	var refused: Dictionary[String, int] = {}
	for i: int in EDITS:
		var size: Vector2i = Vector2i(rng.randi_range(1, 5), rng.randi_range(1, 5))
		var at: Vector2i = Vector2i(rng.randi_range(-1, p.world.width - size.x + 1), rng.randi_range(-1, p.world.height - size.y + 1))
		var rect: Rect2i = Rect2i(at, size)
		var command: Dictionary
		match rng.randi_range(0, 5):
			0, 1:
				command = LandArea.raise(rect, rng.randi_range(-7, 7))
			2:
				command = LandArea.level(rect, rng.randi_range(F.GROUND - 4, F.GROUND + 8))
			3:
				command = LandArea.smooth(rect)
			4:
				command = LandArea.water(rect, rng.randi_range(0, F.GROUND + 3))
			5:
				var tiles: Array[Vector2i] = []
				for k: int in rng.randi_range(1, 4):
					tiles.append(Vector2i(rng.randi_range(15, 19), rng.randi_range(0, 19)))
				command = LandArea.buy(tiles)
		var before_hash: String = _world_hash(p)
		var before_cash: int = p.finance.cash
		var checked: CommandResult = p.check(command)
		assert_eq(_world_hash(p), before_hash, "check() changed nothing")
		var done: CommandResult = p.execute(command)
		assert_eq(done.ok, checked.ok, "check and apply agree on %s" % str(command))
		assert_eq(done.error, checked.error)
		assert_eq(done.cost, checked.cost)
		assert_true(_legal(p.world), "the 4 m rule holds after %s" % str(command))
		if done.ok:
			applied += 1
			assert_eq(p.finance.cash, before_cash - done.cost, "money moved by the cost exactly")
			undo.append({"inverse": done.inverse, "hash": before_hash, "cash": before_cash})
		else:
			assert_eq(_world_hash(p), before_hash, "a refused edit changes nothing")
			assert_eq(p.finance.cash, before_cash)
			refused[done.error] = int(refused.get(done.error, 0)) + 1
	assert_true(applied > EDITS / 4, "enough edits went through: %d" % applied)
	assert_true(refused.has("ground") or refused.has("cuts"), "some were refused for what stands there")
	for i: int in range(undo.size() - 1, -1, -1):
		var entry: Dictionary = undo[i]
		var inverse: Array[Dictionary] = entry["inverse"]
		assert_eq(inverse.size(), 1)
		var r: CommandResult = p.execute(inverse[0])
		assert_true(r.ok, "undo %d: %s" % [i, r.error])
		assert_eq(_world_hash(p), str(entry["hash"]), "undo %d gives the land back" % i)
		assert_eq(p.finance.cash, int(entry["cash"]), "undo %d gives the money back" % i)
	assert_eq(_world_hash(p), start_hash)
	assert_eq(p.finance.cash, start_cash)
	assert_true(p.finance.ledger_matches())
