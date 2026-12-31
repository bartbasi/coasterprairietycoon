# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A soak of saving. A busy park (tests/sim/busy_park.gd: a coaster, boats,
## night, fireworks, a VIP visit, garden beds, lamps) is saved to a file and
## loaded at many moments, and each loaded copy runs 2,000 ticks next to the
## park that was never saved. Both must have the same state hash at the
## moment of loading and 2,000 ticks later.
##
## The short run takes 10 moments: fixed ones on the edges that matter (the
## end of a day and of a month, dusk, night, the start of the show) and
## random ones, plus the first tick a boat is out, the show is running and
## the VIP is in the park. The long run takes 60 moments over two light
## cycles:
##   godot --headless --path . --script res://tests/run_tests.gd -- --only=save --soak-long

const Busy: GDScript = preload("res://tests/sim/busy_park.gd")
const SLOT: String = "soak_scratch"
const RUN_ON: int = 2000
const START: int = 4000


func _long() -> bool:
	return OS.get_cmdline_user_args().has("--soak-long")


func after_each() -> void:
	SaveStore.delete_park(SLOT)


func test_a_park_saved_at_any_moment_goes_on_like_the_unbroken_one() -> void:
	var made: Dictionary = Busy.make(11, START)
	var p: Park = made["park"]
	assert_eq(made["problems"], PackedStringArray(), "the busy park was built")
	var tracked: int = 0
	for id: int in p.rides.ids:
		tracked += 1 if p.rides.ride(id).is_tracked() else 0
	assert_true(tracked >= 1, "the bot built its coaster")
	var long: bool = _long()
	var span: int = 2 * DayNight.CYCLE_TICKS if long else 10000
	var wanted: int = 60 if long else 10
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242
	# Fixed moments, then random ones; the online ones (boats, show, VIP)
	# are added when they first happen.
	var moments: Dictionary[int, String] = {}
	for pair: Array in [[SimClock.TICKS_PER_DAY * 5 - 1, "end of a day"], [DayNight.DUSK_START, "dusk"],
			[DayNight.NIGHT_START - 1, "last tick of dusk"], [DayNight.NIGHT_START + 300, "start of the show"],
			[SimClock.TICKS_PER_MONTH - 1, "end of the month"]]:
		moments[int(pair[0])] = str(pair[1])
	var online: int = 3
	while moments.size() < wanted - online:
		var t: int = START + rng.randi_range(0, span - 1)
		if not moments.has(t):
			moments[t] = "random"
	var seen_boat: bool = false
	var seen_show: bool = false
	var seen_vip: bool = false
	var taken: PackedStringArray = PackedStringArray()
	# Copies still running: [park, tick to compare at, why].
	var running: Array[Array] = []
	var compared: int = 0
	var end: int = START + span
	while p.clock.tick < end or not running.is_empty():
		var now: int = p.clock.tick
		var why: String = str(moments.get(now, "")) if now < end else ""
		if now < end:
			if not seen_boat and _boat_out(p, int(made["boats"])):
				seen_boat = true
				why = "a boat out"
			if not seen_show and p.day_night.fireworks.run_slot != 0:
				seen_show = true
				why = "the show running"
			if not seen_vip and p.vip.phase == VipVisit.Phase.VISITING:
				seen_vip = true
				why = "the VIP in the park"
		if why != "":
			var copy: Park = _save_and_load(p)
			assert_not_null(copy, "load at %d (%s): %s" % [now, why, SaveStore.last_error])
			if copy == null:
				return
			assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(p), "just loaded at %d (%s)" % [now, why])
			running.append([copy, now + RUN_ON, why])
			taken.append("%d %s" % [now, why])
		p.tick()
		p.events.drain()
		for entry: Array in running:
			var q: Park = entry[0]
			q.tick()
			q.events.drain()
		var still: Array[Array] = []
		for entry: Array in running:
			var q: Park = entry[0]
			if q.clock.tick >= int(entry[1]):
				assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p),
					"saved at %d (%s), %d ticks on" % [int(entry[1]) - RUN_ON, str(entry[2]), RUN_ON])
				compared += 1
			else:
				still.append(entry)
		running = still
	assert_true(seen_boat, "a boat went out")
	assert_true(seen_show, "the show ran")
	assert_true(compared >= wanted - online, "compared %d copies" % compared)
	assert_true(p.finance.ledger_matches(), "the ledger holds")
	if long:
		assert_true(seen_vip, "the VIP came")
	print("  save soak: %d moments, %d guests at the end, show %s, VIP %s: %s" % [compared, p.guests.in_park,
		str(seen_show), str(seen_vip), ", ".join(taken)])


func _boat_out(p: Park, boats_id: int) -> bool:
	var r: Ride = p.rides.ride(boats_id)
	if r == null or r.boats == null:
		return false
	for b: int in r.boats.count():
		if r.boats.state[b] == BoatHire.Boat.OUT:
			return true
	return false


## Through the real file: the JSON text, the atomic write and the loader.
func _save_and_load(p: Park) -> Park:
	var problem: String = SaveStore.save_park(p, SLOT)
	if problem != "":
		return null
	return SaveStore.load_park(SLOT, p.defs)
