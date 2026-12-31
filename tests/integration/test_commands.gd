# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Commands are untrusted input (ARCHITECTURE 5.4). Two rules are checked on a
## park with a bot built in it: check() never changes the park, and hostile
## fields never raise a script error (the runner counts those as failures).

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const SharedRun: GDScript = preload("res://tools/bot/shared_run.gd")
const Replay: GDScript = preload("res://tools/bot/replay.gd")

const HOSTILE: Array = [null, "", "x", true, false, -1, 0, 1, 2, 3, 7, 24, 30, 100, 99999, -99999, 2147483647, -2147483648,
		9223372036854775807, 0.5, -0.5, 1e300, -1e300, INF, -INF, NAN, [], [1, 2], {}, {"a": 1}, [[1, 2, 3, 4]], [[24, 30, 12, -1]]]


func _park() -> Park:
	var run: SharedRun.Run = SharedRun.get_run()
	if not run.problems.is_empty():
		print("SKIP commands: %s" % run.problems[0])
		return null
	var park: Park = ParkSetup.new_park(SharedRun.SEED)
	Replay.play(park, run.bot.log, 2400)
	return park


## Every command the game knows, with plausible fields, to hit with junk.
func _templates(park: Park) -> Array[Dictionary]:
	var ride_id: int = park.rides.ids[0] if not park.rides.ids.is_empty() else 1
	var stall_id: int = park.stalls.ids[0] if not park.stalls.ids.is_empty() else 1
	var node_id: int = park.world.paths.ids[0] if not park.world.paths.ids.is_empty() else 1
	return [
		WorldArea.path_place([[30, 31, 12, -1]], PathNode.KIND_PATH, "paved"),
		WorldArea.path_remove([node_id]),
		WorldArea.item_place(node_id, 0, "bench"),
		WorldArea.item_remove(node_id, 0),
		WorldArea.scenery_place("bush_round", 20, 20, 0),
		WorldArea.scenery_remove(1),
		RideArea.ride_place("carousel", 10, 10, 0),
		RideArea.ride_gate(ride_id, "entrance", 19, 27, 2),
		RideArea.ride_gate_remove(ride_id, "exit"),
		RideArea.ride_open(ride_id),
		RideArea.ride_close(ride_id),
		RideArea.ride_test(ride_id, false),
		RideArea.ride_set(ride_id, "price", 100),
		RideArea.ride_rename(ride_id, "Fuzzy"),
		RideArea.ride_demolish(ride_id),
		RideArea.stall_place("burger_stall", 12, 12, 0),
		RideArea.stall_price(stall_id, 100),
		RideArea.stall_open(stall_id, true),
		RideArea.stall_demolish(stall_id),
		StaffArea.staff_hire("handyman"),
		StaffArea.staff_fire(1),
		ParkArea.park_open(true),
		ParkArea.park_rename("Name"),
		ParkArea.entrance_fee(100),
		TrackArea.track_start("looping_coaster", 12, 10, 12, 1, 6),
		TrackArea.track_build(ride_id, true, "straight"),
		TrackArea.track_remove_last(ride_id, true),
		TrackArea.track_modify(ride_id, 1, "lift", 0),
		TrackArea.track_trains(ride_id, 1, 6),
		TrackArea.track_batch(ride_id, []),
	]


func test_check_never_changes_the_park() -> void:
	var park: Park = _park()
	if park == null:
		return
	var before: String = SaveStore.state_hash(park)
	var ticks_before: int = park.clock.tick
	var checked: int = 0
	for template: Dictionary in _templates(park):
		var result: CommandResult = park.check(template)
		checked += 1
		assert_not_null(result)
	# The same with one field at a time replaced by something hostile.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for round: int in 120:
		var templates: Array[Dictionary] = _templates(park)
		var command: Dictionary = templates[rng.randi_range(0, templates.size() - 1)].duplicate(true)
		var keys: Array = command.keys()
		var key: String = keys[rng.randi_range(0, keys.size() - 1)]
		if key == "type":
			continue
		command[key] = HOSTILE[rng.randi_range(0, HOSTILE.size() - 1)]
		var result: CommandResult = park.check(command)
		assert_not_null(result, "check returned null for %s" % str(command))
		checked += 1
	assert_eq(park.clock.tick, ticks_before)
	assert_eq(SaveStore.state_hash(park), before, "check() changed the park after %d checks" % checked)


func test_hostile_commands_do_not_crash_and_keep_the_books() -> void:
	var park: Park = _park()
	if park == null:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 78
	var applied: int = 0
	for round: int in 400:
		var templates: Array[Dictionary] = _templates(park)
		var command: Dictionary = templates[rng.randi_range(0, templates.size() - 1)].duplicate(true)
		var keys: Array = command.keys()
		for k: int in rng.randi_range(1, 2):
			var key: String = keys[rng.randi_range(0, keys.size() - 1)]
			if key != "type":
				command[key] = HOSTILE[rng.randi_range(0, HOSTILE.size() - 1)]
		var result: CommandResult = park.execute(command)
		if result.ok:
			applied += 1
		if round % 40 == 39:
			ParkSetup.run_ticks(park, 100)
	assert_true(park.finance.ledger_matches(), "the ledger broke under hostile commands")
	assert_true(park.guests.in_park >= 0)
	# A park that went through all this still saves and loads.
	var hash_before: String = SaveStore.state_hash(park)
	assert_eq(SaveStore.save_park(park, "qa_hostile"), "")
	var loaded: Park = SaveStore.load_park("qa_hostile", ParkSetup.library())
	SaveStore.delete_park("qa_hostile")
	assert_not_null(loaded, "a park that took hostile commands will not load: " + SaveStore.last_error)
	if loaded != null:
		assert_eq(SaveStore.state_hash(loaded), hash_before)
	print("hostile commands applied: %d of 400" % applied)


func test_cash_never_goes_below_zero_by_building() -> void:
	var park: Park = _park()
	if park == null:
		return
	var tries: int = 0
	while park.finance.cash > 0 and tries < 200:
		tries += 1
		var x: int = 7 + (tries * 4) % 30
		var y: int = 12 + (tries / 8) * 4
		park.execute(RideArea.ride_place("swinging_ship", x, y, 0))
		assert_true(park.finance.cash >= 0, "cash went to %d after building" % park.finance.cash)
		if park.finance.cash < 0:
			break
	assert_true(park.finance.ledger_matches())
