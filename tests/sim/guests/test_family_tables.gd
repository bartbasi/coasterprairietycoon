# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A family at one table (FEATURES F23): a group that comes back together with
## food walks to a table where all of it fits, up to four at one table or two
## tables next to each other, and everyone stands up together.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND
const START: Vector2i = Vector2i(12, 14)


func _park() -> Park:
	var park: Park = Fixture.make_park()
	var def: ScenarioDef = ScenarioDef.new()
	def.groups = true
	park.scenario.def = def
	return park


func _table(park: Park, tile: Vector2i, edge: int) -> int:
	var node: int = Fixture.node_at(park, tile)
	assert_true(park.execute(WorldArea.item_place(node, edge, "picnic_table")).ok, "table at %s" % tile)
	park.services.refresh(park)
	return node * 4 + edge


## A group walking together at START, everyone with a burger just bought.
func _family(park: Park, size: int) -> Array[Guest]:
	var out: Array[Guest] = []
	var list: PackedInt32Array = PackedInt32Array()
	for i: int in size:
		var g: Guest = Fixture.guest_on(park, START)
		g.max_visit_s = 100000
		g.hunger = 0
		g.thirst = 0
		g.energy = 1000000
		g.holding = "burger_stall"
		g.eat_end_tick = park.clock.tick + (20 + i) * SECOND
		out.append(g)
		list.append(g.id)
	for g: Guest in out:
		g.group_id = list[0]
		if g != out[0]:
			g.follow = list[0]
			g.wake_tick = -1
	park.guests.groups.members[list[0]] = list
	park.guests.groups.sync(park.guests, park, out[0], park.clock.tick)
	return out


func _list(guests: Array[Guest]) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for g: Guest in guests:
		out.append(g.id)
	return out


func _all_seated(guests: Array[Guest]) -> bool:
	for g: Guest in guests:
		if g.state != Guest.State.SITTING or g.goal != Guest.Goal.BENCH:
			return false
	return true


func _litter(park: Park) -> int:
	var total: int = 0
	for id: int in park.world.paths.ids:
		total += park.world.paths.node(id).litter
	return total


func test_a_family_of_four_sits_at_one_table_and_stands_up_together() -> void:
	var park: Park = _park()
	var key: int = _table(park, Vector2i(14, 14), 0)
	var fam: Array[Guest] = _family(park, 4)
	assert_true(park.guests.family_to_table(park, fam[0], _list(fam), park.clock.tick), "they head for the table")
	park.guests.groups.sync(park.guests, park, fam[0], park.clock.tick)
	var seated: bool = false
	for i: int in 20 * SECOND:
		park.tick()
		if _all_seated(fam):
			seated = true
			break
	assert_true(seated, "all four sit")
	for g: Guest in fam:
		assert_eq(g.goal_id, key, "at the one table")
	assert_eq(park.guests._bench_users(key), 4)
	var stood: int = -1
	for i: int in 40 * SECOND:
		park.tick()
		var sitting: int = 0
		for g: Guest in fam:
			if g.state == Guest.State.SITTING:
				sitting += 1
		if sitting == 0:
			stood = park.clock.tick
			break
		assert_true(sitting == 4, "nobody gets up alone (%d sitting)" % sitting)
		if sitting != 4:
			return
	assert_true(stood > 0, "they got up")
	assert_true(stood >= fam[3].eat_end_tick, "not before the last one is done")
	assert_eq(park.guests._bench_users(key), 0, "the seats are free again")
	for g: Guest in fam:
		assert_eq(g.holding, "")
		assert_false(g.container, "wrapper in the table's bin")
	assert_eq(_litter(park), 0)


func test_five_take_two_tables_next_to_each_other() -> void:
	var park: Park = _park()
	var a: int = _table(park, Vector2i(14, 14), 0)
	var b: int = _table(park, Vector2i(15, 14), 0)
	var fam: Array[Guest] = _family(park, 5)
	assert_true(park.guests.family_to_table(park, fam[0], _list(fam), park.clock.tick))
	park.guests.groups.sync(park.guests, park, fam[0], park.clock.tick)
	for i: int in 20 * SECOND:
		park.tick()
		if _all_seated(fam):
			break
	assert_true(_all_seated(fam), "all five sit")
	assert_eq(park.guests._bench_users(a) + park.guests._bench_users(b), 5)
	assert_eq(park.guests._bench_users(a), 4)


func test_five_do_not_squeeze_round_one_table() -> void:
	var park: Park = _park()
	_table(park, Vector2i(14, 14), 0)
	var fam: Array[Guest] = _family(park, 5)
	assert_false(park.guests.family_to_table(park, fam[0], _list(fam), park.clock.tick))


func test_a_family_without_food_does_not_look_for_a_table() -> void:
	var park: Park = _park()
	_table(park, Vector2i(14, 14), 0)
	var fam: Array[Guest] = _family(park, 3)
	for g: Guest in fam:
		g.holding = ""
	assert_false(park.guests.family_to_table(park, fam[0], _list(fam), park.clock.tick))


func test_a_seated_family_survives_a_save() -> void:
	var park: Park = _park()
	var key: int = _table(park, Vector2i(14, 14), 0)
	var fam: Array[Guest] = _family(park, 3)
	assert_true(park.guests.family_to_table(park, fam[0], _list(fam), park.clock.tick))
	park.guests.groups.sync(park.guests, park, fam[0], park.clock.tick)
	for i: int in 20 * SECOND:
		park.tick()
		if _all_seated(fam):
			break
	assert_true(_all_seated(fam))
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var back: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(back, SaveStore.last_error)
	if back == null:
		return
	# The test park's scenario is made by hand and has no file to load from.
	back.scenario.def = park.scenario.def
	assert_eq(back.guests._bench_users(key), 3, "seats counted again on load")
	assert_eq(JSON.stringify(SaveStore.park_to_dict(back), "", true, true), text, "the same after loading")
	for i: int in 30 * SECOND:
		park.tick()
		back.tick()
	assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(park), "the same after 30 s")
