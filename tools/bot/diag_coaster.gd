# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Builds the reference coaster on the slice, runs its test and prints the
## measurements and ratings.
##   timeout 300 godot --headless --path . --script res://tools/bot/diag_coaster.gd

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")


func _init() -> void:
	var park: Park = ParkSetup.new_park(1)
	var bot: RefCounted = Autopilot.new()
	bot._build_reference_coaster(park)
	print("state ", bot.coaster_state, " notes ", bot.notes)
	ParkSetup.run_ticks(park, 1)
	var ride: Ride = park.rides.ride(bot.coaster_id)
	print("test: ", park.execute(RideArea.ride_test(bot.coaster_id, true)).error)
	var ticks: int = 0
	while ride.state == Ride.State.TESTING and ticks < 6000:
		ParkSetup.run_ticks(park, 20)
		ticks += 20
	print("ticks %d state %d fail '%s' E %d I %d N %d" % [ticks, int(ride.state), ride.test_fail, ride.excitement, ride.intensity, ride.nausea])
	var m: RideMeasurements = ride.track.measurements
	print("top %.1f avg %.1f gv+ %.2f gv- %.2f glat %.2f air %.1f drops %d biggest %.1f inv %d length %.0f lap %.1f high %.1f" % [m.top_speed, m.average_speed, m.g_vertical_max, m.g_vertical_min, m.g_lateral, m.airtime, m.drops, m.biggest_drop, m.inversions, m.length, m.lap_time, m.max_height])
	quit(0)
