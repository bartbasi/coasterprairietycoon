# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The trapdoor (RIDES_80 T34, piece family "tilt"): a flat piece 12 m long
## hinged where it starts. A train stops on it, it tips nose down with the
## train over tilt_s (3 s), holds tilt_hold_s (1.5 s), lets go, and tips back
## up once the train is off. These tests use the launched coaster with the
## family "tilt" added and at most 4 cars: 4 x 2.5 m = 10 m, which stands on
## the 12 m piece with 0.5 m to spare at both ends (11 m allowed).
##
## Hand working for the fall: let go from rest pointing straight down, the
## train falls the 12 m of the piece with g along the track, less friction
## and drag: v = sqrt(2 x 9.81 x 12) = 15.3 m/s at most where it leaves it.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TYPE: String = "tilt_test"


func before_each() -> void:
	var lib: DefLibrary = Fx.library()
	var base: RideDef = lib.ride("launched_coaster")
	var d: RideDef = RideDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			d.set(str(prop["name"]), base.get(str(prop["name"])))
	d.id = TYPE
	d.track = base.track.duplicate(true)
	(d.track["families"] as Array).append("tilt")
	d.track["cars_min"] = 2
	d.track["cars_max"] = 4
	d.track["cars_default"] = 3
	lib.rides[TYPE] = d


func after_each() -> void:
	Fx.library().rides.erase(TYPE)


func _add(p: Park, id: int, piece: String, modifier: String = "", speed: int = 0) -> bool:
	var res: CommandResult = p.execute(TrackArea.track_build(id, true, piece, modifier, speed))
	if not res.ok:
		print("    %s refused: %s %s" % [piece, res.error, res.data])
	return res.ok


## On a 96 tile field: station at (24, 40) facing east; a chain lift to
## 57 m (3 + 12, four steep pieces of 8, 8 + 2); a U-turn up there on two
## large curves, 60 m of them, which the train leaves at about
## sqrt(4.5^2 - 2 x 0.12 x 60) = 2.4 m/s; a block brake; the trapdoor to
## 45 m, heading back west; vertical to steep down to 29 m (16 m); steep down
## to 21 m; steep to gentle down to 9 m (12 m); gentle down to 3 m, 2 m a
## piece; gentle to flat to the ground (3 m); sixteen brakes; closed by
## Close, whose way home is then one U-turn and a few straights. (Heading
## on east, the way home was 480 m of flat curves after the trim brakes Close
## puts before them, and from 6 m/s friction stops a train in
## 6^2 / (2 x 0.12) = 150 m.) null when a step is refused.
func _ride(p: Park) -> Ride:
	var id: int = Fx.start(p, 24, 40, 0, 1, 6, TYPE)
	if id == 0:
		return null
	var t: TrackRide = p.rides.ride(id).track
	for piece: String in ["straight", "slope_0_1", "slope_1_2"]:
		if not _add(p, id, piece, "lift" if piece != "straight" else ""):
			return null
	while int(t.end_state(true)["z"]) < 44:
		if not _add(p, id, "slope_2_2", "lift"):
			return null
	for piece: String in ["slope_2_1", "slope_1_0"]:
		if not _add(p, id, piece, "lift"):
			return null
	for piece: String in ["curve_large_r", "curve_large_r", "straight"]:
		if not _add(p, id, piece):
			return null
	if not _add(p, id, "straight", "block", 20) or not _add(p, id, "tilt_drop"):
		return null
	if not _add(p, id, "slope_m3_m2"):
		return null
	while int(t.end_state(true)["z"]) - 8 >= 15:
		if not _add(p, id, "slope_m2_m2"):
			return null
	if not _add(p, id, "slope_m2_m1"):
		return null
	while int(t.end_state(true)["z"]) > 3:
		if not _add(p, id, "slope_m1_m1"):
			return null
	if not _add(p, id, "slope_m1_0"):
		return null
	for k: int in 16:
		if not _add(p, id, "straight", "brake", 120):
			return null
	if not _add(p, id, "straight"):
		return null
	var route: Dictionary = TrackBuilder.close_circuit(p, id)
	if route.is_empty():
		print("    no way home from ", t.end_state(true))
		return null
	var res: CommandResult = p.execute(route)
	if not res.ok:
		print("    the way home is refused: %s %s" % [res.error, res.data])
		return null
	return p.rides.ride(id)


func test_the_trapdoor_tips_holds_lets_go_and_tips_back() -> void:
	var p: Park = Fx.park(96, 0)
	var r: Ride = _ride(p)
	assert_not_null(r, "the ride")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete())
	assert_true(t.has_tilt())
	var tilt: int = -1
	for i: int in t.segments.size():
		if t.segments[i].piece == "tilt_drop":
			tilt = i
	var seen: PackedInt32Array = PackedInt32Array()
	var still: bool = true
	var widest: float = 0.0
	p.rides.start_test(p, r, false)
	for n: int in 20 * 400:
		p.tick()
		p.events.drain()
		if seen.is_empty() or seen[seen.size() - 1] != t.tilt_phase:
			seen.append(t.tilt_phase)
		if t.tilt_phase == TrackRide.TILT_TIPPING or t.tilt_phase == TrackRide.TILT_DOWN:
			still = still and absf(t.trains[0].speed) < 0.0001
		widest = maxf(widest, t.tip_angle(tilt))
		if r.state != Ride.State.TESTING:
			break
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "passed: %s" % RideStore.fail_text(t))
	assert_eq(Array(seen), [0, 1, 2, 3, 4, 5, 0], "flat, stopping, tipping, down, letting go, back, flat")
	assert_true(still, "the train stands still while it tips and points down")
	assert_near(widest, PI * 0.5, 0.0001, "straight down at most")
	assert_eq(t.tip_angle(tilt), 0.0, "flat again")
	assert_true(t.measurements != null and t.measurements.biggest_drop >= 12.0, "a drop of the trapdoor at least")


## Turned straight down, the piece's flat end lands where the next piece
## starts; its boxes take the sweep: the tile behind the hinge and the three
## ahead, from below the bottom to above the hinge.
func test_tipped_it_meets_the_track_below_and_its_boxes_take_the_sweep() -> void:
	var p: Park = Fx.park(96, 0)
	var r: Ride = _ride(p)
	if r == null:
		fail("the ride")
		return
	var t: TrackRide = r.track
	var i: int = -1
	for k: int in t.segments.size():
		if t.segments[k].piece == "tilt_drop":
			i = k
	var seg: TrackSegment = t.segments[i]
	t.tilt_phase = TrackRide.TILT_DOWN
	var end: Vector3 = t.tip_transform(i) * seg.frame_at(seg.length).origin
	var below: Vector3 = t.segments[i + 1].frame_at(0.0).origin
	assert_true(end.distance_to(below) < 0.01, "tipped end %s meets %s" % [end, below])
	t.tilt_phase = TrackRide.TILT_FLAT
	assert_eq(seg.boxes.size(), 4, "four tiles")
	for box: Array in seg.boxes:
		assert_true(int(box[2]) <= seg.z_in - 12, "down past the bottom")
		assert_true(int(box[3]) >= seg.z_in + 2, "above the riders")


## A breakdown (set_held, as B3, B4, B5 and B8 stop the line) while the
## train stops on the trapdoor: it stands level at the mark and the trapdoor
## does not tip; once the line runs again it tips, lets go, and the train
## goes home. While tipping or pointing down: the trapdoor finishes, the
## train runs on to the station and waits there. Nobody is left hanging.
func test_a_breakdown_at_any_point_of_the_trapdoor_ends_well() -> void:
	for when: int in [TrackRide.TILT_STOPPING, TrackRide.TILT_TIPPING, TrackRide.TILT_DOWN, TrackRide.TILT_LETGO]:
		var p: Park = Fx.park(96, 0)
		var r: Ride = _ride(p)
		if r == null:
			fail("the ride")
			return
		var t: TrackRide = r.track
		p.rides.start_test(p, r, false)
		for n: int in 20 * 400:
			p.tick()
			p.events.drain()
			if t.tilt_phase == when:
				break
		assert_eq(t.tilt_phase, when, "reached phase %d" % when)
		t.set_held(true)
		if when == TrackRide.TILT_STOPPING:
			for n: int in 20 * 60:
				t.step()
			assert_eq(t.tilt_phase, TrackRide.TILT_STOPPING, "it waits level")
			assert_eq(t.tip_angle(t.segment_at(t.trains[0].front)), 0.0)
			assert_near(t.trains[0].speed, 0.0, 0.0001, "standing")
			assert_near(t.trains[0].front, t.segment_start(t.segment_at(t.trains[0].front) + 1) - TrackRide.TILT_ROOM, 0.01, "at the mark")
			t.set_held(false)
		for n: int in 20 * 300:
			t.step()
			if t.trains[0].phase == TrackTrain.Phase.STATION and t.tilt_phase == TrackRide.TILT_FLAT:
				break
		assert_eq(t.hazard, TrackRide.Hazard.NONE, "no hazard after phase %d: %s" % [when, RideStore.fail_text(t)])
		assert_eq(t.tilt_phase, TrackRide.TILT_FLAT, "flat again after phase %d" % when)
		assert_eq(t.trains[0].phase, TrackTrain.Phase.STATION, "the train is home after phase %d" % when)


## The brake fault (B7) on the block brake before the trapdoor: the train
## comes on without it slowing it, the trapdoor still stops it at its mark
## (its own brakes are not the ones that failed), tips and lets go, and the
## train goes home on the brakes before the station. One train, so the
## block ahead is free: with a train in it the two would meet, as on any
## coaster (DESIGN 9.10).
func test_the_brake_fault_before_the_trapdoor_ends_well() -> void:
	var p: Park = Fx.park(96, 0)
	var r: Ride = _ride(p)
	if r == null:
		fail("the ride")
		return
	var t: TrackRide = r.track
	t.reset_trains()
	t.set_brake_fault(true)
	t.dispatch(0)
	var tipped: bool = false
	var faulted: int = -1
	for n: int in 20 * 400:
		t.step()
		if t.fault_seg >= 0 and faulted < 0:
			faulted = t.fault_seg
		tipped = tipped or t.tilt_phase == TrackRide.TILT_DOWN
		if t.trains[0].phase == TrackTrain.Phase.STATION:
			break
	assert_true(faulted >= 0 and t.segments[faulted].flags & TrackSegment.FLAG_BLOCK != 0, "the block brake failed")
	assert_true(tipped, "the trapdoor stopped it and tipped")
	assert_eq(t.hazard, TrackRide.Hazard.NONE, RideStore.fail_text(t))
	assert_eq(t.trains[0].phase, TrackTrain.Phase.STATION, "home")
	assert_false(t.brake_fault_active(), "the fault is over")


## The save keeps the trapdoor mid tip with its train.
func test_the_save_keeps_the_trapdoor_mid_tip() -> void:
	var p: Park = Fx.park(96, 0)
	var r: Ride = _ride(p)
	if r == null:
		fail("the ride")
		return
	var t: TrackRide = r.track
	p.rides.start_test(p, r, false)
	for n: int in 20 * 400:
		p.tick()
		p.events.drain()
		if t.tilt_phase == TrackRide.TILT_TIPPING and t.tilt_ticks == 10:
			break
	assert_eq(t.tilt_phase, TrackRide.TILT_TIPPING)
	var text: String = JSON.stringify(t.to_dict(), "", true, true)
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	var parsed: Variant = JSON.parse_string(text)
	assert_true(parsed is Dictionary and copy.from_dict(p, parsed), "loads")
	assert_eq([copy.tilt_phase, copy.tilt_ticks, copy.tilt_train], [TrackRide.TILT_TIPPING, 10, 0])
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text, "the same save")


## One trapdoor a ride, only at the front end, no modifier on it, and only
## for a type whose longest train fits on it; every type that lists the
## family has such trains.
func test_the_rules_for_building_it() -> void:
	var p: Park = Fx.park(96, 0)
	var r: Ride = _ride(p)
	if r == null:
		fail("the ride")
		return
	var t: TrackRide = r.track
	assert_false(t.fits(TrackCatalog.piece("tilt_drop"), false), "not from the back end")
	assert_false(TrackBuilder.modifier_fits(t.def, TrackCatalog.piece("tilt_drop"), true, "brake"))
	var long: RideDef = RideDef.new()
	long.track = {"cars_max": 7}
	var lt: TrackRide = TrackRide.new()
	lt.def = long
	assert_false(lt.tilt_fits_train(), "7 cars of 2.5 m do not fit")
	assert_true(t.tilt_fits_train())
	var ids: Array = Fx.library().rides.keys()
	ids.sort()
	for id: String in ids:
		var d: RideDef = Fx.library().ride(id)
		var fam: Variant = d.track.get("families")
		if fam is Array and (fam as Array).has("tilt"):
			assert_true(TrackRide.tilt_fits(d), "%s: its longest train stands on the trapdoor" % id)
			assert_true((fam as Array).has("vertical_slope"), "%s: vertical track below the trapdoor" % id)
	assert_eq(TrackBuilder.family_name("tilt"), "Trapdoor")
