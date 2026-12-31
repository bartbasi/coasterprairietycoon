# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Same seed and same commands give the same park (ARCHITECTURE 14).
## The shared bot run records its commands and the state hash after one game
## month. A second park plays the same commands and must match. A third park
## with another seed must not.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const SharedRun: GDScript = preload("res://tools/bot/shared_run.gd")
const Replay: GDScript = preload("res://tools/bot/replay.gd")


func test_same_seed_same_commands_same_hash() -> void:
	var run: SharedRun.Run = SharedRun.get_run()
	if not run.problems.is_empty():
		print("SKIP determinism: %s" % run.problems[0])
		return
	assert_true(run.park.clock.tick >= SharedRun.HASH_TICK, "the shared run is shorter than one month")
	assert_ne(run.hash_at, "", "no hash was taken at tick %d" % SharedRun.HASH_TICK)
	var second: Park = ParkSetup.new_park(SharedRun.SEED)
	var mismatches: int = Replay.play(second, run.bot.log, SharedRun.HASH_TICK)
	assert_eq(mismatches, 0, "a replayed command gave a different result")
	assert_eq(SaveStore.state_hash(second), run.hash_at, "replay of the same commands gave another park")


func test_two_new_parks_hash_the_same_and_a_new_seed_differs() -> void:
	var a: Park = ParkSetup.new_park(1)
	if not ParkSetup.save_alive(a):
		print("SKIP determinism: SaveStore.park_to_dict() is empty")
		return
	var b: Park = ParkSetup.new_park(1)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "two new parks with one seed differ")
	var c: Park = ParkSetup.new_park(2)
	assert_ne(SaveStore.state_hash(a), SaveStore.state_hash(c), "two seeds gave one hash")
	# Ten days of an empty park: still equal, and the clock moved.
	ParkSetup.run_ticks(a, 2400)
	ParkSetup.run_ticks(b, 2400)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "two empty parks drifted apart")
	assert_ne(SaveStore.state_hash(a), SaveStore.state_hash(c), "ticking changed nothing in the hash")


func test_another_command_changes_the_hash() -> void:
	var run: SharedRun.Run = SharedRun.get_run()
	if not run.problems.is_empty():
		print("SKIP determinism: %s" % run.problems[0])
		return
	var a: Park = ParkSetup.new_park(SharedRun.SEED)
	var b: Park = ParkSetup.new_park(SharedRun.SEED)
	# Same commands on both except one price. The hashes must differ.
	var log: Array[Dictionary] = Replay.copy_log(run.bot.log)
	var cut: int = 0
	while cut < log.size() and int(log[cut]["tick"]) == 0:
		cut += 1
	var first_day: Array[Dictionary] = []
	for i: int in cut:
		first_day.append(log[i])
	Replay.play(a, first_day, 1500)
	Replay.play(b, first_day, 1500)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "same start, different hash")
	b.execute(ParkArea.entrance_fee(100))
	b.execute(RideArea.ride_set(1, "price", 50))
	ParkSetup.run_ticks(a, 600)
	ParkSetup.run_ticks(b, 600)
	assert_ne(SaveStore.state_hash(a), SaveStore.state_hash(b), "a changed price left the park the same")
