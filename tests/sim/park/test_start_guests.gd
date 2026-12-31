# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guests already in the park when a player's scenario starts (DESIGN 4.3
## step 2): a count and the share that start lost, from the scenario's seed.

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _start(crowd: Variant, seed_value: int = 5) -> Park:
	var d: ScenarioDef = _defs().scenario("clover_meadow_slice").copy()
	d.existing = d.existing.duplicate(true)
	if crowd != null:
		d.existing["guests"] = crowd
	var p: Park = Park.new(_defs(), seed_value)
	p.scenario.start(p, d)
	return p


func test_guests_start_inside_on_paths_and_the_share_starts_lost() -> void:
	var p: Park = _start({"count": 40, "lost": 25, "seed": 9})
	assert_eq(p.guests.ids.size(), 40)
	assert_eq(p.guests.in_park, 40)
	var lost: int = 0
	for i: int in p.guests.ids.size():
		var g: Guest = p.guests.guest(p.guests.ids[i])
		assert_true(g.inside)
		assert_eq(g.state, Guest.State.WANDERING)
		var n: PathNode = p.world.paths.node(g.node)
		assert_true(n != null and n.kind == PathNode.KIND_PATH, "on a park path")
		assert_true(g.arrived_tick <= 0 and g.arrived_tick >= -(g.max_visit_s / 2) * SimClock.TICKS_PER_SECOND, "time in park up to half its visit")
		if g.lost_s > 0:
			lost += 1
			assert_true(i < 10, "the lowest ids are lost")
	assert_eq(lost, 10, "25% of 40")
	var lost_count: int = 0
	for id: int in p.guests.ids:
		if p.guests.guest(id).lost_s > 0:
			lost_count += 1
	assert_eq(lost_count, 10)


func test_the_scenario_seed_decides_the_guests_not_the_park_seed() -> void:
	var a: Park = _start({"count": 20, "lost": 0, "seed": 3}, 1)
	var b: Park = _start({"count": 20, "lost": 0, "seed": 3}, 2)
	var c: Park = _start({"count": 20, "lost": 0, "seed": 4}, 1)
	var same: bool = true
	var differs: bool = false
	for i: int in 20:
		var ga: Guest = a.guests.guest(a.guests.ids[i])
		var gb: Guest = b.guests.guest(b.guests.ids[i])
		var gc: Guest = c.guests.guest(c.guests.ids[i])
		same = same and ga.name == gb.name and ga.node == gb.node and ga.cash == gb.cash and ga.arrived_tick == gb.arrived_tick
		differs = differs or ga.name != gc.name or ga.node != gc.node
	assert_true(same, "same scenario seed, same guests")
	assert_true(differs, "another seed, other guests")


func test_they_play_save_and_load() -> void:
	var p: Park = _start({"count": 30, "lost": 50, "seed": 2})
	assert_eq(p.scenario.start_errors.size(), 0, str(p.scenario.start_errors))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var q: Park = SaveStore.park_from_dict(data, _defs())
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "below zero arrival ticks load as they were")
	for i: int in 600:
		p.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_true(p.guests.in_park > 0)


func test_none_bad_or_over_the_limit() -> void:
	assert_eq(_start(null).guests.ids.size(), 0, "no block, no guests")
	assert_eq(_start({"count": 0}).guests.ids.size(), 0)
	var d: ScenarioDef = _defs().scenario("clover_meadow_slice").copy()
	d.existing = {"guests": {"count": 50}}
	d.guest_limit = 12
	var p: Park = Park.new(_defs(), 1)
	p.scenario.start(p, d)
	assert_eq(p.guests.in_park, 12, "never over the guest limit")
	assert_true(StartingPark.problems({"guests": {"count": 5000}}).size() > 0, "a file over the ceiling is refused")
	assert_true(StartingPark.problems({"guests": {"count": 5, "lost": 101}}).size() > 0)
	assert_true(StartingPark.problems({"guests": "lots"}).size() > 0)
	assert_eq(StartingPark.problems({"guests": {"count": 5, "lost": 20, "seed": 7}}).size(), 0)


func test_the_editor_sets_and_writes_them() -> void:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	var r: CommandResult = p.execute(ScenarioEditArea.guests(25, 40, 6))
	assert_true(r.ok, r.error)
	assert_eq(p.scenario.draft.guest_count, 25)
	var made: Dictionary = ScenarioEditor._existing_data(p)
	assert_eq(made.get("guests"), {"count": 25, "lost": 40, "seed": 6})
	assert_true(p.execute(r.inverse[0]).ok)
	assert_false(ScenarioEditor._existing_data(p).has("guests"), "undone")
	assert_eq(p.check(ScenarioEditArea.guests(3000, 0, 1)).error, "bad_value")
	assert_false(p.scenario.draft.to_dict().has("guests"), "a draft without guests saves as before")
	assert_true(p.execute(ScenarioEditArea.guests(7, 10, 3)).ok)
	var back: ScenarioDraft = ScenarioDraft.from_dict(JSON.parse_string(JSON.stringify(p.scenario.draft.to_dict())), 48, 48)
	assert_eq([back.guest_count, back.guest_lost, back.guest_seed], [7, 10, 3])
