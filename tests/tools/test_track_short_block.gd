# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A block brake one tile long, met by a train from a lift hill: the test
## names it too short (TrackRide.short_blocks), the builder's strip says so
## in km/h and can go to the piece, and the ride's page warns when it has
## stopped a train hard (TrackRide.hard_stop_g).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = Fx.park(96)
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


## The station, n block brake pieces behind it, a lift hill and the way home.
static func layout(p: Park, n: int, x: int = 30, y: int = 40, z: int = 0) -> Ride:
	var id: int = Fx.start(p, x, y, z, 1, 6, "looping_coaster")
	if id == 0:
		return null
	for mod: Variant in Fx.times("block", n) + Fx.times("", 6):
		if not p.execute(TrackArea.track_build(id, false, "straight", str(mod))).ok:
			return null
	var r: Ride = Fx.layout_more(p, p.rides.ride(id), Fx.hill(6) + ["straight", "straight"])
	if r == null:
		return null
	var route: Array = []
	for piece: String in TrackBuilder.find_route(p, r, id, false):
		route.append(piece)
	r = Fx.layout_more(p, r, route)
	return r if r != null and r.track.is_circuit_complete() else null


## Runs the ride's test to its end, by ticks.
static func run_test(p: Park, r: Ride) -> void:
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < 20 * 900 and r.state == Ride.State.TESTING:
		p.tick()
		n += 1


func test_the_strip_names_the_short_block_after_the_test() -> void:
	var r: Ride = layout(park, 1)
	assert_not_null(r, "the layout")
	if r == null:
		return
	host.edit_track(r.id)
	var track: TrackTool = host.track
	assert_true(track.short_block().is_empty(), "nothing before a test")
	host.close_tool()
	run_test(park, r)
	assert_eq(r.test_fail, "", "it passes")
	var short: Array[Dictionary] = r.track.short_blocks()
	assert_eq(short.size(), 1, "one short block")
	if short.is_empty():
		return
	host.edit_track(r.id)
	track = host.track
	assert_true(r.track.train_count >= 2 or r.track.max_trains() >= 2, "it can run two trains")
	var words: String = "This block is too short to stop a train at %d km/h. Make it longer or slow the train first." % roundi(float(short[0]["speed"]) * 3.6)
	var line2: String = str(track.readout()["line2"])
	if track.gates != null and track.gates.pending():
		# The entrance and exit come first; the block after them.
		track.build()
		track.build()
		line2 = str(track.readout()["line2"])
	assert_eq(line2, words)
	assert_eq(int(track.readout()["short_block"]), int(short[0]["segment"]))
	assert_true(track.show_short_block())
	assert_eq(track.selected_segment, int(short[0]["segment"]), "it goes to the piece")
	assert_eq(rig.notices[rig.notices.size() - 1], words)


func test_a_long_enough_block_says_nothing() -> void:
	var r: Ride = layout(park, 4)
	assert_not_null(r, "the layout")
	if r == null:
		return
	run_test(park, r)
	assert_true(r.track.short_blocks().is_empty(), "4 tiles stop it")
	host.edit_track(r.id)
	assert_true(host.track.short_block().is_empty())
	assert_false(str(host.track.readout()["line2"]).begins_with("This block"))


func test_the_ride_page_warns_of_a_hard_stop() -> void:
	var r: Ride = layout(park, 1)
	assert_not_null(r, "the layout")
	if r == null:
		return
	assert_eq(UiRidePanel.hard_stop_text(r), "", "no hard stop yet")
	# The run sets it when a held train is stopped on the short block.
	r.track.hard_stop_g = 2.94
	assert_eq(UiRidePanel.hard_stop_text(r), "A block brake stops trains hard (2.9 g). Make it longer.")
