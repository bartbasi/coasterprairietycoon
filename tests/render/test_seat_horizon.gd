# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride camera on a type whose seats turn head over heels follows only
## part of the seat's turn (TrackExtras.CAM_SEAT, at most CAM_SEAT_MAX, none with Reduce motion),
## so after the pull out at the foot of a trapdoor drop the horizon is back
## in view within a second. Same test type and layout as
## tests/track/test_track_tilt.gd, with "seat_spin" on.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackExtras = preload("res://src/render/track_extras.gd")
const TYPE: String = "seat_horizon_test"
## Half the vertical view of the ride camera, less a margin: the horizon is
## in view while the eye looks no more than this far up or down.
const IN_VIEW_DEG: float = 24.0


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
	d.track["seat_spin"] = true
	d.breakdowns = PackedStringArray()
	lib.rides[TYPE] = d


func after_each() -> void:
	Fx.library().rides.erase(TYPE)


func _add(p: Park, id: int, piece: String, modifier: String = "", speed: int = 0) -> bool:
	return p.execute(TrackArea.track_build(id, true, piece, modifier, speed)).ok


func _ride(p: Park) -> Ride:
	var id: int = Fx.start(p, 6, 40, 0, 1, 6, TYPE)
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
	if not _add(p, id, "straight") or not _add(p, id, "straight", "block", 20) or not _add(p, id, "tilt_drop"):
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
	if route.is_empty() or not p.execute(route).ok:
		return null
	return p.rides.ride(id)


static func _pitch_deg(xf: Transform3D) -> float:
	return rad_to_deg(asin(clampf(-xf.basis.z.normalized().y, -1.0, 1.0)))


func test_the_horizon_comes_back_soon_after_the_pull_out() -> void:
	var p: Park = Fx.park(96, 0)
	var r: Ride = _ride(p)
	assert_not_null(r, "the ride")
	if r == null:
		return
	p.rides.start_test(p, r, false)
	var t: TrackRide = r.track
	var let_go: bool = false
	var level_at: int = -1
	var worst_full: float = 0.0
	var worst_cam: float = 0.0
	for n: int in 60000:
		p.tick()
		p.events.drain()
		if t.trains.is_empty():
			continue
		if t.tilt_phase == TrackRide.TILT_LETGO:
			let_go = true
		if not let_go:
			continue
		var car: Transform3D = t.car_transform(0, 0)
		if level_at < 0:
			# The pull out is over once the car is back within 10 degrees of level.
			if absf(_pitch_deg(car)) < 10.0 and t.trains[0].speed > 5.0:
				level_at = n
			continue
		var since: int = n - level_at
		if since < SimClock.TICKS_PER_SECOND:
			continue
		if since > 3 * SimClock.TICKS_PER_SECOND:
			break
		worst_full = maxf(worst_full, absf(_pitch_deg(TrackExtras.seat_turn(car, t, 0, 0, 0.0))))
		worst_cam = maxf(worst_cam, absf(_pitch_deg(TrackExtras.seat_turn(car, t, 0, 0, 0.0, TrackExtras.CAM_SEAT))))
		assert_near(_pitch_deg(TrackExtras.seat_turn(car, t, 0, 0, 0.0, 0.0)), _pitch_deg(car), 0.01, "Reduce motion: the car's own view")
	assert_true(level_at >= 0, "the train pulls out of the drop")
	print("    seats turn up to %.1f deg, the ride camera %.1f deg, from 1 to 3 s after the pull out" % [worst_full, worst_cam])
	assert_true(worst_cam < IN_VIEW_DEG, "the horizon is in view: %.1f deg" % worst_cam)
