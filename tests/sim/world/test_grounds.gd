# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Garden beds that dry and wilt, grass that grows long, and handymen who
## water and mow (DESIGN 11.8, 12.2, 18.4), behind the "gardens" switch.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
## Beside the main path (x = 12).
const BED: Vector2i = Vector2i(13, 11)
## Open grass, two tiles from any path.
const LAWN: Vector2i = Vector2i(16, 10)


func _park(on: bool = true) -> Park:
	var park: Park = Fixture.make_park()
	var def: ScenarioDef = ScenarioDef.new()
	def.gardens = on
	park.grounds.start(park, def)
	return park


func _days(park: Park, n: int) -> void:
	for i: int in n:
		park.grounds.end_day(park)


func _bed(park: Park, tile: Vector2i = BED) -> int:
	var placed: CommandResult = park.execute(WorldArea.scenery_place("flower_bed", tile.x, tile.y, 0))
	assert_true(placed.ok, "bed: %s" % placed.error)
	return park.world.scenery_ids[park.world.scenery_ids.size() - 1]


func test_a_bed_dries_over_16_days_and_wilts_below_30() -> void:
	var park: Park = _park()
	var id: int = _bed(park)
	var fresh: int = park.world.scenery_near(BED)
	assert_eq(fresh, 4, "a flower bed is worth 4")
	_days(park, 8)
	assert_eq(park.grounds.water_level(BED), 50)
	assert_false(park.grounds.needs(BED, Grounds.JOB_WATER), "watered under 50 only")
	_days(park, 1)
	assert_true(park.grounds.needs(BED, Grounds.JOB_WATER))
	_days(park, 2)
	assert_eq(park.grounds.water_level(BED), 32)
	assert_false(park.world.is_wilted(id))
	park.world.take_dirty_chunks(World.LAYER_SCENERY)
	_days(park, 1)
	assert_eq(park.grounds.water_level(BED), 25)
	assert_true(park.world.is_wilted(id), "below 30")
	assert_true(park.grounds.wilted_tile(BED))
	assert_eq(park.world.scenery_near(BED), 1, "25% of its value")
	assert_false(park.world.take_dirty_chunks(World.LAYER_SCENERY).is_empty(), "the view hears of it")
	_days(park, 10)
	assert_eq(park.grounds.water_level(BED), 0, "never below 0")
	park.grounds.water(park, BED)
	assert_eq(park.grounds.water_level(BED), 100)
	assert_false(park.world.is_wilted(id))
	assert_eq(park.world.scenery_near(BED), fresh, "full value again")


func test_removing_a_wilted_bed_leaves_no_value_behind() -> void:
	var park: Park = _park()
	var id: int = _bed(park)
	_days(park, 12)
	assert_true(park.world.is_wilted(id))
	assert_true(park.execute(WorldArea.scenery_remove(id)).ok)
	assert_eq(park.world.scenery_near(BED), 0)
	assert_eq(park.world.scenery_total(), 0)


func test_grass_grows_long_and_mowing_cuts_it() -> void:
	var park: Park = _park()
	var near: Vector2i = LAWN + Vector2i(1, 0)
	park.world.add_scenery("flower_bed", near, 1, 0, 0, 1, 4, 0, 0, false)
	# Beside the main path (x = 12), where a handyman can mow its neighbors.
	var by_path: Vector2i = Vector2i(14, 10)
	# A prop, not a bed, so it never wilts.
	park.world.add_scenery("fair_booth", by_path, 1, 0, 0, 1, 4, 0, 0, false)
	var by_path_before: int = park.world.scenery_near(by_path)
	var before: int = park.world.scenery_near(near)
	_days(park, 8)
	assert_eq(park.grounds.grass_length(LAWN), 1, "a step every 8 days")
	assert_true(park.grounds.needs(LAWN, Grounds.JOB_MOW))
	assert_eq(park.grounds.grass_length(near), 0, "nothing grows under a bed")
	assert_eq(park.grounds.grass_length(Vector2i(12, 12)), 0, "nor under a path")
	park.world.take_dirty_chunks(World.LAYER_TERRAIN)
	_days(park, 16)
	assert_eq(park.grounds.grass_length(LAWN), 3)
	assert_true(park.world.take_dirty_chunks(World.LAYER_TERRAIN).is_empty(), "growth rebuilds no terrain chunk: the garden view reads the lengths")
	# Long grass a handyman can reach (x = 13, beside the path) takes a point
	# off the bed's tile for each such tile. Grass out of reach costs nothing.
	assert_eq(park.world.scenery_near(by_path), by_path_before - 3, "three long tiles beside the path at x = 13")
	assert_true(park.world.scenery_near(near) < before, "the bed out on the lawn has dried and wilted (its grass costs nothing)")
	_days(park, 30)
	assert_eq(park.grounds.grass_length(LAWN), 3, "never past 3")
	park.grounds.mow(park, LAWN)
	assert_eq(park.grounds.grass_length(LAWN), 0)
	assert_false(park.grounds.needs(LAWN, Grounds.JOB_MOW))


func test_short_grass_paint_and_unowned_land_do_not_grow() -> void:
	var park: Park = _park()
	var short: Vector2i = Vector2i(3, 3)
	park.world.paint[short.y * park.world.width + short.x] = 1
	park.world.set_owned_rect(Rect2i(0, 20, 4, 4), false)
	_days(park, 30)
	assert_eq(park.grounds.grass_length(short), 0)
	assert_eq(park.grounds.grass_length(Vector2i(1, 21)), 0)
	assert_eq(park.grounds.grass_length(Vector2i(3, 6)), 3)


func test_off_by_default_nothing_dries_or_grows() -> void:
	var park: Park = _park(false)
	var id: int = _bed(park)
	_days(park, 40)
	assert_eq(park.grounds.water_level(BED), 100)
	assert_false(park.world.is_wilted(id))
	assert_eq(park.grounds.grass_length(LAWN), 0)
	assert_true(park.grounds.job_list().is_empty())


func test_jobs_belong_to_a_path_piece_within_one_tile() -> void:
	var park: Park = _park()
	_bed(park)
	_days(park, 9)
	var node: int = Fixture.node_at(park, Vector2i(12, 12))
	var codes: PackedInt32Array = park.grounds.jobs_at(node)
	var bed_code: int = (BED.y * park.world.width + BED.x) * 2 + Grounds.JOB_WATER
	assert_true(codes.has(bed_code), "the lowest numbered piece beside the bed has it")
	assert_eq(park.grounds.tile_of(bed_code), BED)
	var lawn_code: int = (LAWN.y * park.world.width + LAWN.x) * 2 + Grounds.JOB_MOW
	assert_false(park.grounds.job_list().has(lawn_code), "two tiles from a path: no one can reach it")


func test_a_handyman_waters_the_bed_and_mows_the_grass() -> void:
	var park: Park = _park()
	var id: int = _bed(park)
	_days(park, 12)
	assert_true(park.world.is_wilted(id))
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	assert_true(hired.ok, hired.error)
	var m: StaffMember = park.staff.member(int(hired.data["id"]))
	var mown: Vector2i = Vector2i(11, 16)
	assert_true(park.grounds.needs(mown, Grounds.JOB_MOW), "grass beside the path is long")
	for i: int in 20 * 600:
		park.tick()
		if park.grounds.water_level(BED) == 100 and not park.grounds.needs(mown, Grounds.JOB_MOW):
			break
	assert_eq(park.grounds.water_level(BED), 100, "watered")
	assert_false(park.world.is_wilted(id))
	assert_false(park.grounds.needs(mown, Grounds.JOB_MOW), "mown")
	assert_true(m.jobs_done >= 2)


func test_a_handyman_without_the_duty_leaves_the_bed() -> void:
	var park: Park = _park()
	_bed(park)
	_days(park, 12)
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	var staff_id: int = int(hired.data["id"])
	assert_true(park.execute(StaffArea.staff_duty(staff_id, "water_gardens", false)).ok)
	assert_true(park.execute(StaffArea.staff_duty(staff_id, "mow_grass", false)).ok)
	for i: int in 20 * 120:
		park.tick()
	assert_true(park.grounds.water_level(BED) < 100)
	assert_eq(park.staff.member(staff_id).jobs_done, 0)


func test_grounds_survive_a_load() -> void:
	var park: Park = _park()
	var id: int = _bed(park)
	_days(park, 25)
	assert_true(park.world.is_wilted(id))
	var near: int = park.world.scenery_near(BED)
	var total: int = park.world.scenery_total()
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	assert_true(q.grounds.enabled)
	assert_true(q.world.is_wilted(id), "wilting is put back")
	assert_eq(q.world.scenery_near(BED), near)
	assert_eq(q.world.scenery_total(), total, "long grass is put back")
	assert_eq(q.grounds.job_list(), park.grounds.job_list())


func test_a_tampered_grounds_record_falls_back() -> void:
	var park: Park = _park()
	var g: Grounds = Grounds.new()
	assert_true(g.from_dict(park, {"enabled": true, "dry": [99, 576], "grow": "x"}))
	assert_eq(g.water_level(BED), 100, "bad numbers: fresh beds")
	assert_eq(g.grass_length(LAWN), 0)
	assert_true(g.from_dict(park, {"enabled": "yes"}))
	assert_false(g.enabled)


## Review M2: a park loaded in the middle of a day, with grass growing, a bed
## placed during the day and a handyman at work, goes on exactly like the park
## that was never saved.
func test_a_load_in_the_middle_of_a_day_plays_on_the_same() -> void:
	var park: Park = _park()
	_bed(park)
	_days(park, 7)
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	assert_true(hired.ok, hired.error)
	for i: int in SimClock.TICKS_PER_DAY + SimClock.TICKS_PER_DAY / 2:
		park.tick()
	_bed(park, Vector2i(13, 13))
	park.tick()
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	assert_eq(q.grounds.job_list(), park.grounds.job_list(), "the day's list, not a new one")
	assert_eq(q.grounds._bed_tiles, park.grounds._bed_tiles, "the bed placed today is not a bed yet")
	for p: Park in [park, q]:
		for i: int in SimClock.TICKS_PER_DAY:
			p.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park), "the same a day later")
	assert_eq(q.grounds.job_list(), park.grounds.job_list())


## A save from before the bed tiles and the job list were written builds them
## from the numbers, as before.
func test_a_version_1_grounds_record_builds_the_lists() -> void:
	var park: Park = _park()
	var id: int = _bed(park)
	_days(park, 25)
	var data: Dictionary = park.grounds.to_dict()
	data.erase("beds")
	data.erase("jobs")
	data["version"] = 1
	var g: Grounds = Grounds.new()
	park.world.set_wilted(id, false)
	assert_true(g.from_dict(park, data))
	assert_eq(g.job_list(), park.grounds.job_list())
	assert_eq(g._bed_tiles, park.grounds._bed_tiles)
	assert_true(park.world.is_wilted(id), "wilting is worked out again")


## Damaged lists fall back to building them from the numbers.
func test_damaged_bed_and_job_lists_fall_back() -> void:
	var park: Park = _park()
	_bed(park)
	_days(park, 25)
	var good: Dictionary = park.grounds.to_dict()
	for bad: Dictionary in [{"jobs": [1]}, {"jobs": [999999, 0]}, {"jobs": [1, -2]}, {"beds": [1.5]}, {"beds": "x"}]:
		var data: Dictionary = good.duplicate(true)
		for key: String in bad:
			data[key] = bad[key]
		var g: Grounds = Grounds.new()
		assert_true(g.from_dict(park, data))
		assert_eq(g.job_list(), park.grounds.job_list(), "rebuilt for %s" % str(bad))


## The staff panel's switches (DESIGN 12.2): watering and mowing are read
## with has_duty and switched with the staff_duty command, and are offered
## only in a park with the gardens rule.
func test_the_watering_and_mowing_duties_are_read_and_switched() -> void:
	var off: Park = _park(false)
	assert_eq(Array(StaffStore.duties_for(off)), ["empty_bins", "sweep_litter", "sweep_vomit", "repair_items"], "no gardens: no watering or mowing")
	var park: Park = _park()
	assert_eq(Array(StaffStore.duties_for(park)), ["empty_bins", "sweep_litter", "sweep_vomit", "water_gardens", "mow_grass", "repair_items"])
	assert_eq(Array(StaffStore.duties_for(null)), ["empty_bins", "sweep_litter", "sweep_vomit", "repair_items"])
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	var m: StaffMember = park.staff.member(int(hired.data["id"]))
	assert_true(StaffStore.has_duty(m, "water_gardens"), "on by default")
	assert_true(StaffStore.has_duty(m, "mow_grass"), "on by default")
	assert_true(park.execute(StaffArea.staff_duty(m.id, "mow_grass", false)).ok)
	assert_false(StaffStore.has_duty(m, "mow_grass"))
	assert_true(StaffStore.has_duty(m, "water_gardens"), "the other stays")
	assert_true(park.execute(StaffArea.staff_duty(m.id, "mow_grass", true)).ok)
	assert_true(StaffStore.has_duty(m, "mow_grass"))
	assert_false(park.execute(StaffArea.staff_duty(m.id, "mow_lawns", true)).ok, "only the duty names")


## Doing nothing costs nothing: with no scenery, long grass and dry ground
## take no scenery value away, because a tile's value never goes below 0.
func test_a_park_left_alone_loses_no_scenery_value_to_long_grass() -> void:
	var park: Park = _park()
	assert_eq(park.world.scenery_total(), 0)
	_days(park, 40)
	assert_eq(park.grounds.grass_length(LAWN), Grounds.LONG_LENGTH, "the grass is long")
	assert_eq(park.world.scenery_total(), 0, "and nothing went below nothing")


## Long grass costs scenery value only where a handyman can mow it: a path
## piece (not road) within one tile (DESIGN 12.2, 18.4). A path built later
## brings the cost, and taking it away again ends it.
func test_long_grass_costs_value_only_within_a_handyman_s_reach() -> void:
	var park: Park = _park()
	var bed: Vector2i = LAWN + Vector2i(1, 0)
	# A prop, not a bed, so it never wilts.
	park.world.add_scenery("fair_booth", bed, 1, 0, 0, 1, 4, 0, 0, false)
	var fresh: int = park.world.scenery_near(bed)
	_days(park, 30)
	assert_eq(park.grounds.grass_length(LAWN), Grounds.LONG_LENGTH)
	assert_false(park.world.long_grass_counts(LAWN), "two tiles from any path")
	assert_eq(park.world.scenery_near(bed), fresh)
	var before_hash: String = SaveStore.state_hash(park)
	# A path piece two tiles above the lawn: the lawn row y = 9 comes in reach.
	var built: CommandResult = park.execute(WorldArea.path_place([[16, 8, 0, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(built.ok, built.error)
	assert_true(park.world.long_grass_counts(Vector2i(16, 9)))
	assert_false(park.world.long_grass_counts(LAWN), "still two tiles away")
	assert_eq(park.world.scenery_near(bed), fresh - 2, "(16, 9) and (17, 9) touch the bed and can be mown now")
	assert_ne(SaveStore.state_hash(park), before_hash)
	# The value survives a save and load with the path there.
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park))), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q != null:
		assert_eq(q.world.scenery_near(bed), fresh - 2)
		assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	var node: int = Fixture.node_at(park, Vector2i(16, 8))
	assert_true(park.execute(WorldArea.path_remove([node])).ok)
	assert_eq(park.world.scenery_near(bed), fresh, "the path gone, the cost goes too")
	# Road never counts: no handyman works from it.
	park.world.add_path(Vector2i(16, 8), 0, -1, PathNode.KIND_ROAD, "road")
	assert_eq(park.world.scenery_near(bed), fresh)
