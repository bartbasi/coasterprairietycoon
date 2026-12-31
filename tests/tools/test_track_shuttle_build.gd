# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A twin spike shuttle built in the builder the way the buttons do it
## (TrackTool.select and build, Switch end), then Finish the track, the
## entrance and exit, a test, Open and one lap with riders (DESIGN 9.5).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Setup: GDScript = preload("res://tools/bot/park_setup.gd")

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	_use(Fx.park())


func _use(p: Park) -> void:
	if rig != null:
		rig.free_all()
	park = p
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


## Holds Build with Steep up until the end climbs steeply, then up to n
## more, stopping where the type's height limit refuses the next one.
func _spike(track: TrackTool, more: int) -> void:
	track.select("modifier", "")
	track.select("slope", 2)
	for i: int in 12:
		var t: TrackRide = track._ride().track
		var steep: bool = t.segments[t.front_count].slope_out >= 2 if track.at_front else (t.back_count >= 1 and t.segments[t.front_count + 1].slope_in <= -2)
		if steep:
			break
		assert_true(track.build(), "spike piece: %s" % track.readout()["line1"])
	for i: int in more:
		if not track.build():
			break


func _twin_spike(center: Vector2i = Vector2i(30, 32), brakes: int = 6) -> TrackTool:
	host.start_track("twin_spike")
	var track: TrackTool = host.track
	track._station_center = center
	track.refresh()
	assert_true(track.build(), "station: %s" % track.readout()["line1"])
	assert_false(track.placing_station)
	assert_eq(track.context_action(), "", "no Close and no Finish on a bare station")
	# Launch straights in front.
	track.select("modifier", "launch")
	for i: int in 4:
		assert_true(track.build(), "launch %d: %s" % [i, track.readout()["line1"]])
	assert_eq(track.context_action(), "finish", "a shuttle offers Finish, never Close")
	assert_eq(track.context_label(), "Finish the track")
	assert_false(track.can_close())
	assert_eq(str(track.readout()["line2"]), "Add a spike at this end: Steep up, then build until it climbs steeply.")
	_spike(track, 6)
	assert_eq(str(track.readout()["line2"]), "Now the other end: tap Switch end and add a spike there.")
	# Finish too early says what is missing and builds nothing.
	var undo: int = (host.get("_undo") as Array).size()
	track.run_context()
	assert_eq((host.get("_undo") as Array).size(), undo, "nothing done")
	assert_eq(rig.notices[rig.notices.size() - 1], "Now the other end: tap Switch end and add a spike there.")
	assert_true(track.can_switch_end())
	track.switch_end()
	assert_false(track.at_front)
	# Brakes behind the station stop the train coming home (Extras, Brakes).
	track.select("slope", 0)
	track.select("modifier", "brake")
	track.select("brake_speed", 30)
	for i: int in brakes:
		assert_true(track.build(), "back brakes: %s" % track.readout()["line1"])
	_spike(track, 6)
	assert_false(track.queries.may_close(park, track.ride_id), "TrackQueries never offers Close for a shuttle")
	# The spike reached the height limit: the next piece is refused.
	assert_eq(str(track.readout()["line1"]), "Ready to finish.")
	if brakes >= 6:
		assert_eq(str(track.readout()["line2"]), "Ready: tap Finish the track.")
	return track


## On the sandbox map, so guests come: the land along row 48 is made flat
## first, beside the path up from the park gate.
func test_a_twin_spike_is_built_finished_tested_and_opened_with_the_buttons() -> void:
	_use(Setup.new_park(5, Setup.SANDBOX))
	park.finance.cash = 50_000_000
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	assert_true(park.execute(LandArea.level(Rect2i(4, 46, 56, 5), gate.z)).ok, "flat land")
	var track: TrackTool = _twin_spike(Vector2i(gate.tile.x, 48))
	var r: Ride = track._ride()
	assert_eq(r.track.shuttle_shape(), "")
	var undo: int = (host.get("_undo") as Array).size()
	track.run_context()
	assert_true(r.track.is_circuit_complete(), "finished: %s" % str(rig.notices))
	assert_eq((host.get("_undo") as Array).size(), undo + 1, "one undo")
	assert_eq(rig.notices[rig.notices.size() - 1], "Track finished. Place the entrance and exit, then Test.")
	assert_true(str(track.readout()["line1"]).begins_with("Track finished."), str(track.readout()))
	# Entrance and exit by Build, then Test.
	track.build()
	track.build()
	assert_true(r.entrance.x >= 0 and r.exit.x >= 0, "entrance and exit: %s" % track.readout()["line1"])
	assert_eq(track.context_action(), "test")
	track.run_context()
	assert_eq(r.state, Ride.State.TESTING)
	var n: int = 0
	while n < 20 * 900 and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	assert_eq(r.test_fail, "", "the test passes: %s" % r.test_fail)
	assert_false(r.needs_test)
	# The queue joined to the gate's path with one tap, then Open.
	assert_eq(host.connect_ride(r.id), "", str(rig.notices))
	var open: CommandResult = park.execute(RideArea.ride_open(r.id))
	assert_true(open.ok, "opens: %s" % open.error)
	assert_eq(r.state, Ride.State.OPEN)
	park.execute(ParkArea.park_open(true))
	# One lap with riders: out, back, home, and they get off.
	n = 0
	while n < 20 * 1200 and r.cycles_total == 0:
		park.tick()
		n += 1
	assert_true(r.cycles_total > 0, "one lap in %d ticks, state %d, riders %d" % [n, r.state, r.riders_total])
	assert_true(r.riders_total > 0, "guests rode it")
	assert_eq(r.track.hazard, TrackRide.Hazard.NONE, "no crash")


func test_undo_after_finish_opens_the_track_again() -> void:
	var track: TrackTool = _twin_spike()
	var r: Ride = track._ride()
	track.run_context()
	assert_true(r.track.is_circuit_complete())
	host.undo()
	assert_false(r.track.is_circuit_complete())
	assert_eq(track.context_action(), "finish")



func test_too_few_brakes_at_the_station_gets_a_hint_but_never_a_block() -> void:
	var track: TrackTool = _twin_spike(Vector2i(30, 32), 2)
	var r: Ride = track._ride()
	assert_eq(track.station_brakes(), 2)
	assert_true(track.shuttle_brakes_short(), "2 brakes for a %.0f m/s launch" % r.track.launch_speed)
	assert_eq(str(track.readout()["line2"]), "Add brakes next to the station so the train comes in slowly.")
	track.run_context()
	assert_true(r.track.is_circuit_complete(), "Finish still works")
	assert_eq(str(track.readout()["line2"]), "Add brakes next to the station so the train comes in slowly.", "still said before the test")
