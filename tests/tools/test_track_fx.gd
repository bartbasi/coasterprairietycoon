# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The effects card's buttons for a built piece of coaster track (UX 4.22).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var rig: Variant
var host: ToolHost
var id: int = 0


func before_each() -> void:
	park = Fx.park()
	rig = Rig.new(park)
	host = rig.host
	id = Fx.start(park, 40, 30, 0, 0)
	for i: int in 6:
		assert_eq(Fx.build(park, id, 0, 0, 0), "straight")


func after_each() -> void:
	rig.free_all()


func _option(list: Array[Dictionary], kind: int) -> Dictionary:
	for o: Dictionary in list:
		if int(o["kind"]) == kind:
			return o
	return {}


func test_five_buttons_with_prices_and_none_on() -> void:
	var seg: int = park.rides.ride(id).track.segments.size() - 1
	var list: Array[Dictionary] = TrackFx.options(park, id, seg)
	assert_eq(list.size(), 5)
	for o: Dictionary in list:
		assert_false(bool(o["on"]))
		assert_eq(str(o["why"]), "", "a straight above ground takes every kind: %s" % str(o))
		assert_true(int(o["cost"]) > 0, str(o))
	assert_eq(TrackFx.count_line(park, id), "Effects: 0 of 4 on this ride.")


func test_the_station_greys_every_button() -> void:
	var list: Array[Dictionary] = TrackFx.options(park, id, 0)
	assert_eq(str(_option(list, TrackSegment.FX_FOG)["why"]), "Not on the station.")


func test_a_tap_sets_it_a_second_tap_takes_it_off_and_one_undo_each() -> void:
	var seg: int = park.rides.ride(id).track.segments.size() - 1
	var cmd: Dictionary = TrackFx.command(park, id, seg, TrackSegment.FX_FOG)
	assert_true(host.run(cmd, TrackFx.label(park, id, seg, TrackSegment.FX_FOG), id).ok)
	assert_eq(park.rides.ride(id).track.segments[seg].fx, TrackSegment.FX_FOG)
	assert_true(bool(_option(TrackFx.options(park, id, seg), TrackSegment.FX_FOG)["on"]))
	assert_eq(TrackFx.count_line(park, id), "Effects: 1 of 4 on this ride.")
	cmd = TrackFx.command(park, id, seg, TrackSegment.FX_FOG)
	assert_true(host.run(cmd, TrackFx.label(park, id, seg, TrackSegment.FX_FOG), id).ok)
	assert_eq(park.rides.ride(id).track.segments[seg].fx, TrackSegment.FX_NONE)


func test_a_second_tap_on_a_sound_picks_the_next_sound() -> void:
	var seg: int = park.rides.ride(id).track.segments.size() - 1
	assert_true(host.run(TrackFx.command(park, id, seg, TrackSegment.FX_SOUND), "x", id).ok)
	var first: int = park.rides.ride(id).track.segments[seg].fx_sound
	assert_eq(TrackFx.label(park, id, seg, TrackSegment.FX_SOUND).ends_with("sound: %s" % TrackFx.SOUNDS[(first + 1) % 4].to_lower()), true)
	assert_true(host.run(TrackFx.command(park, id, seg, TrackSegment.FX_SOUND), "x", id).ok)
	assert_eq(park.rides.ride(id).track.segments[seg].fx, TrackSegment.FX_SOUND)
	assert_eq(park.rides.ride(id).track.segments[seg].fx_sound, (first + 1) % 4)


func test_after_four_effects_the_fifth_piece_says_take_one_off() -> void:
	var t: TrackRide = park.rides.ride(id).track
	var n: int = t.segments.size()
	for i: int in 4:
		assert_true(host.run(TrackFx.command(park, id, n - 1 - i, TrackSegment.FX_SOUND), "x", id).ok, "effect %d" % i)
	var list: Array[Dictionary] = TrackFx.options(park, id, n - 5)
	assert_eq(str(_option(list, TrackSegment.FX_FOG)["why"]), "Four effects already. Take one off first.")
