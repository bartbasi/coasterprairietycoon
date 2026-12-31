# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The grounds keep each tile's nearest path piece and the tiles that need a
## handyman up to date, so the day's end builds the job list without visiting
## every path piece. Here the kept list is checked against a full rebuild
## after hundreds of random edits, undo, saves and loads.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _park() -> Park:
	var park: Park = Fixture.make_park()
	var def: ScenarioDef = ScenarioDef.new()
	def.gardens = true
	park.grounds.start(park, def)
	return park


## The job list as the day's end built it before it was kept: every path
## piece in id order, the 3 by 3 tiles around it in map order, each tile to
## the first piece that reaches it.
func _full_jobs(park: Park) -> PackedInt32Array:
	var g: Grounds = park.grounds
	var out: PackedInt32Array = PackedInt32Array()
	var claimed: PackedByteArray = PackedByteArray()
	claimed.resize(g._w * g._h)
	claimed.fill(0)
	var paths: PathGraph = park.world.paths
	for node_id: int in paths.ids:
		var n: PathNode = paths.nodes[node_id]
		if n.kind == PathNode.KIND_ROAD:
			continue
		for y: int in range(maxi(0, n.tile.y - 1), mini(g._h - 1, n.tile.y + 1) + 1):
			for x: int in range(maxi(0, n.tile.x - 1), mini(g._w - 1, n.tile.x + 1) + 1):
				var i: int = y * g._w + x
				if claimed[i] != 0:
					continue
				var kind: int = -1
				if g._bed[i] != 0 and g._dry[i] > Grounds.WATER_DAYS:
					kind = Grounds.JOB_WATER
				elif g._grow[i] >= Grounds.GROW_DAYS:
					kind = Grounds.JOB_MOW
				if kind < 0:
					continue
				claimed[i] = 1
				out.append(node_id)
				out.append(i * 2 + kind)
	return out


## The lowest numbered path piece, not road, within one tile of each tile.
func _full_owner(park: Park) -> PackedInt32Array:
	var g: Grounds = park.grounds
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(g._w * g._h)
	out.fill(0)
	var paths: PathGraph = park.world.paths
	for node_id: int in paths.ids:
		var n: PathNode = paths.nodes[node_id]
		if n.kind == PathNode.KIND_ROAD:
			continue
		for y: int in range(maxi(0, n.tile.y - 1), mini(g._h - 1, n.tile.y + 1) + 1):
			for x: int in range(maxi(0, n.tile.x - 1), mini(g._w - 1, n.tile.x + 1) + 1):
				var i: int = y * g._w + x
				if out[i] == 0 or node_id < out[i]:
					out[i] = node_id
	return out


## After a day's end: the job list, each piece's own list and the kept
## nearest pieces all match a full rebuild.
func _same_as_full(park: Park, what: String) -> bool:
	var g: Grounds = park.grounds
	var full: PackedInt32Array = _full_jobs(park)
	var ok: bool = g.job_list() == full and g._owner == _full_owner(park)
	var per_node: Dictionary[int, PackedInt32Array] = {}
	for k: int in range(0, full.size(), 2):
		var list: PackedInt32Array = per_node.get(full[k], PackedInt32Array())
		list.append(full[k + 1])
		per_node[full[k]] = list
	for node_id: int in park.world.paths.ids:
		if g.jobs_at(node_id) != per_node.get(node_id, PackedInt32Array()):
			ok = false
	assert_true(ok, "the kept job list matches a full rebuild: %s" % what)
	return ok


func _random_tile(rng: RandomNumberGenerator) -> Vector2i:
	return Vector2i(rng.randi_range(1, 22), rng.randi_range(1, 20))


func test_the_kept_job_list_matches_a_full_rebuild_through_random_edits() -> void:
	var park: Park = _park()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261224
	var undo: Array = []
	var days: int = 0
	var loads: int = 0
	var jobs_seen: int = 0
	for step: int in 400:
		var roll: int = rng.randi_range(0, 99)
		var done: CommandResult = null
		if roll < 20:
			var t: Vector2i = _random_tile(rng)
			done = park.execute(WorldArea.path_place([[t.x, t.y, 0, -1]], PathNode.KIND_PATH, "paved"))
		elif roll < 32:
			var ids: PackedInt32Array = park.world.paths.ids
			var id: int = ids[rng.randi_range(0, ids.size() - 1)]
			done = park.execute(WorldArea.path_remove([id]))
		elif roll < 47:
			var t: Vector2i = _random_tile(rng)
			done = park.execute(WorldArea.scenery_place("flower_bed", t.x, t.y, 0))
		elif roll < 55:
			var scenery: PackedInt32Array = park.world.scenery_ids
			if not scenery.is_empty():
				done = park.execute(WorldArea.scenery_remove(scenery[rng.randi_range(0, scenery.size() - 1)]))
		elif roll < 65:
			if not undo.is_empty():
				var inverse: Array = undo.pop_back()
				for command: Dictionary in inverse:
					park.execute(command)
		elif roll < 75:
			park.grounds._set_grow(park, _random_tile(rng), rng.randi_range(0, Grounds.MAX_GROW))
		elif roll < 79:
			park.grounds.mow(park, _random_tile(rng))
		elif roll < 83:
			park.grounds.water(park, _random_tile(rng))
		elif roll < 88:
			for i: int in 3:
				park.tick()
		elif roll < 96:
			park.grounds.end_day(park)
			days += 1
			jobs_seen += park.grounds.job_list().size() / 2
			if not _same_as_full(park, "day %d, step %d" % [days, step]):
				return
		else:
			var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
			var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
			assert_not_null(q, SaveStore.last_error)
			if q == null:
				return
			assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park), "the load is the same park")
			assert_eq(q.grounds.job_list(), park.grounds.job_list(), "the day's list comes back as saved")
			park = q
			loads += 1
		if done != null and done.ok:
			undo.append(done.inverse)
	park.grounds.end_day(park)
	_same_as_full(park, "the last day")
	assert_true(days >= 20 and loads >= 5, "the run covered days and loads: %d days, %d loads" % [days, loads])
	assert_true(jobs_seen > 100, "there were jobs to compare: %d" % jobs_seen)


## The same park played on with and without a load in between keeps the same
## lists: the kept records are built again at the load.
func test_a_loaded_park_keeps_the_same_lists_as_one_never_saved() -> void:
	var park: Park = _park()
	for x: int in range(5, 10):
		assert_true(park.execute(WorldArea.scenery_place("flower_bed", x, 12, 0)).ok)
	for i: int in 9:
		park.grounds.end_day(park)
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	for p: Park in [park, q]:
		assert_true(p.execute(WorldArea.path_place([[7, 13, 0, -1]], PathNode.KIND_PATH, "paved")).ok)
		p.grounds.end_day(p)
	assert_false(park.grounds.job_list().is_empty(), "the dry beds need water")
	assert_eq(q.grounds.job_list(), park.grounds.job_list())
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	_same_as_full(q, "after the load")
