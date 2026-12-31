# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Loads a park a soak run saved and lists every ride with its state, why it
## is not open, its condition and age, and its mechanic. For finding out why a
## busy park has rides that are not open.
##
##   bash scripts/cpu.sh 120 --path . --script res://tools/soak/ride_list.gd -- --folder=qa_timing_src --slot=qa_long_12 [--days=0]
##
## --days=N plays N game days first (without the bot) and lists again.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")


func _init() -> void:
	var folder: String = ""
	var slot: String = ""
	var days: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):
			folder = arg.get_slice("=", 1)
		elif arg.begins_with("--slot="):
			slot = arg.get_slice("=", 1)
		elif arg.begins_with("--days="):
			days = int(arg.get_slice("=", 1))
	SaveStore.use_dev_folder(folder)
	var park: Park = SaveStore.load_park(slot, ParkSetup.library())
	if park == null:
		print("could not load: ", SaveStore.last_error)
		quit(2)
		return
	_list(park)
	if days > 0:
		for i: int in days * SimClock.TICKS_PER_DAY:
			park.tick()
			park.events.drain()
		print("--- after %d days" % days)
		_list(park)
	quit(0)


func _list(park: Park) -> void:
	var counts: Dictionary = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		var state: String = Ride.State.keys()[r.state]
		counts[state] = int(counts.get(state, 0)) + 1
		var why: String = ""
		if r.state == Ride.State.CLOSED:
			why = park.rides.open_problem(park, r)
			if why == "" and r.test_fail != "":
				why = "test failed: " + r.test_fail
		print("ride %3d %-26s %-8s condition %3d, age %3d months, mechanic %d, breakdown '%s', pending demolish %s, %s" % [id, r.def.id, state, r.condition, r.age_months(park.clock.tick), r.mechanic, r.breakdown, str(r.demolish_pending), why])
	print("tick %d: %d guests, %d rides: %s, mechanics %d, handymen %d" % [park.clock.tick, park.guests.in_park, park.rides.ids.size(), counts, park.staff.count_of("mechanic"), park.staff.count_of("handyman")])
