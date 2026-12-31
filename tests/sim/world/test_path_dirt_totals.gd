# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## World keeps the count of path and queue pieces and their dirt for the park
## rating, and GuestStore keeps its guests in id order for loops over all of
## them. Both are checked here against a full count after hundreds of random
## edits, undo, saves and loads.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## [pieces, dirt] counted over every path piece, as the rating once did.
func _full_dirt(park: Park) -> Vector2i:
	var pieces: int = 0
	var dirt: int = 0
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_ROAD:
			continue
		pieces += 1
		dirt += n.litter + 3 * n.vomit
	return Vector2i(pieces, dirt)


func _same(park: Park, what: String) -> bool:
	var full: Vector2i = _full_dirt(park)
	var kept: Vector2i = Vector2i(park.world.path_pieces, park.world.path_dirt)
	var ok: bool = kept == full
	var guests: Array[Guest] = park.guests.in_order()
	var in_order: bool = guests.size() == park.guests.ids.size()
	for i: int in mini(guests.size(), park.guests.ids.size()):
		if guests[i] != park.guests.by_id[park.guests.ids[i]]:
			in_order = false
	assert_eq(kept, full, "kept path pieces and dirt: %s" % what)
	assert_true(in_order, "the guests in id order: %s" % what)
	return ok and in_order


func _reload(park: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q != null:
		assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park), "the load is the same park")
	return q


func test_the_kept_counts_match_a_full_count_through_random_edits() -> void:
	var park: Park = Fixture.make_park()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261224
	var undo: Array = []
	var loads: int = 0
	var dirt_seen: int = 0
	for step: int in 400:
		var roll: int = rng.randi_range(0, 99)
		var ids: PackedInt32Array = park.world.paths.ids
		var some: int = ids[rng.randi_range(0, ids.size() - 1)]
		var done: CommandResult = null
		if roll < 15:
			var t: Vector2i = Vector2i(rng.randi_range(1, 22), rng.randi_range(1, 20))
			done = park.execute(WorldArea.path_place([[t.x, t.y, 0, -1]], PathNode.KIND_PATH, "paved"))
		elif roll < 25:
			done = park.execute(WorldArea.path_remove([some]))
		elif roll < 35:
			if not undo.is_empty():
				var inverse: Array = undo.pop_back()
				for command: Dictionary in inverse:
					park.execute(command)
		elif roll < 60:
			# Litter on roads too: the road is left out of the counts.
			park.world.add_litter(some, rng.randi_range(1, 6))
		elif roll < 72:
			park.world.add_litter(some, -rng.randi_range(1, 6))
		elif roll < 80:
			park.world.add_vomit(some, rng.randi_range(-1, 2))
		elif roll < 85:
			park.guests._spawn(park, park.clock.tick)
		elif roll < 89:
			var guests: Array[Guest] = park.guests.in_order()
			if not guests.is_empty():
				var g: Guest = guests[rng.randi_range(0, guests.size() - 1)]
				if g.state != Guest.State.GONE and g.leave_reason == "":
					park.guests.leave(park, g, "test", "")
		elif roll < 94:
			for i: int in 60:
				park.tick()
		else:
			var q: Park = _reload(park)
			if q == null:
				return
			park = q
			loads += 1
		if done != null and done.ok:
			undo.append(done.inverse)
		dirt_seen = maxi(dirt_seen, park.world.path_dirt)
		if not _same(park, "step %d" % step):
			return
	assert_true(loads >= 5, "the run covered loads: %d" % loads)
	assert_true(dirt_seen > 20, "there was dirt to count: %d" % dirt_seen)
	assert_true(park.guests.ids.size() > 5, "there were guests: %d" % park.guests.ids.size())
	assert_true(park.guests.next_id - 1 > park.guests.ids.size(), "and some went home and left the lists")


## The rating's cleanliness part reads the kept counts.
func test_the_rating_reads_the_kept_counts() -> void:
	var park: Park = Fixture.make_park()
	var n: int = park.world.paths.ids[park.world.paths.ids.size() - 1]
	park.world.add_litter(n, 4)
	park.world.add_vomit(n, 1)
	var counted: Array = [0, 0]
	ParkRating._dirt(park, counted)
	assert_eq(Vector2i(int(counted[0]), int(counted[1])), _full_dirt(park))
	assert_eq(int(counted[1]), 7, "4 litter and one vomit counted 3")
