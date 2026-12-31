# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Real broken coasters for the park engineer's cards (not a test file): a lift
## with no chain, a train too fast into the station, trims too slow, a large
## loop after a 7 m hill (the engineer swaps it for plain track) and a half loop
## after a small hill (no plan). Built on the track fixtures' flat park. Each
## returns [park, ride, design id] with the last test failed, or [].

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## The kinds of break, as in tests/track/engineer_eval.gd.
const KINDS: Array = ["no_chain", "no_trims", "slow_trims"]


static func _break(p: Park, r: Ride, kind: String) -> bool:
	var t: TrackRide = r.track
	var cmds: Array[Dictionary] = []
	for i: int in range(1, t.segments.size()):
		var flags: int = t.segments[i].flags
		match kind:
			"no_chain":
				if flags & TrackSegment.FLAG_LIFT != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "", 0))
			"no_trims":
				if flags & TrackSegment.FLAG_BRAKE != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "", 0))
			"slow_trims":
				if flags & TrackSegment.FLAG_BRAKE != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "brake", 10))
	if cmds.is_empty():
		return false
	for c: Dictionary in cmds:
		if not p.execute(c).ok:
			return false
	return true


## The first design that, broken this way, fails its test with words that
## contain `words` (any failure when empty). `skip` designs are passed over.
static func design_case(kind: String, words: String = "", skip: int = 0) -> Array:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.designs.keys()
	ids.sort()
	var seen: int = 0
	for id: Variant in ids:
		var doc: Dictionary = (lib.designs[id] as TrackDesign).to_dict()
		var p: Park = Fx.park(128, 12)
		p.finance.add(p, "L01", 100000000)
		var placed: CommandResult = p.execute(DesignArea.design_place(doc, 64, 64, 12, 0))
		if not placed.ok:
			continue
		var r: Ride = p.rides.ride(int(placed.data["id"]))
		if not _break(p, r, kind):
			continue
		Fx.run_test(p, r.id)
		if r.track.test_state != TrackRide.TestState.FAILED:
			continue
		if not words.is_empty() and not r.test_fail.contains(words):
			continue
		if seen < skip:
			seen += 1
			continue
		return [p, r, str(id)]
	return []


## A 7 m hill and then a loop (large) or a half loop: the train cannot get over
## it. The large loop gets a plan, the half loop none.
static func loop_case(half: bool) -> Array:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(1)
	ids.append("half_loop_up_r" if half else "loop_large_r")
	if not half:
		ids.append("straight")
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	if r == null:
		return []
	Fx.run_test(p, r.id)
	if r.track.test_state != TrackRide.TestState.FAILED:
		return []
	return [p, r, "half_loop" if half else "loop"]


## The looping coaster with a flat medium curve at the foot of an 11 m drop and
## the chain taken off: the engineer puts the chain back and leans the curve.
static func curve_case() -> Array:
	var p: Park = Fx.park(96)
	p.finance.add(p, "L01", 100000000)
	var ids: Array = ["straight"] + Fx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
	var r: Ride = Fx.layout(p, 30, 40, 0, ids, true, true, "looping_coaster")
	if r == null or not _break(p, r, "no_chain"):
		return []
	Fx.run_test(p, r.id)
	if r.track.test_state != TrackRide.TestState.FAILED:
		return []
	return [p, r, "curve"]


## A wild mouse, which cannot lean: the engineer puts trims before the curve and
## the chain on the climb they slow the train for.
static func mouse_case() -> Array:
	var p: Park = Fx.park(96)
	p.finance.add(p, "L01", 100000000)
	var ids: Array = ["straight"] + Fx.hill(2) + ["straight", "straight", "straight", "curve_small_r", "straight", "straight"]
	var r: Ride = Fx.layout(p, 30, 40, 0, ids, true, true, "wild_mouse")
	if r == null or not _break(p, r, "no_chain"):
		return []
	Fx.run_test(p, r.id)
	if r.track.test_state != TrackRide.TestState.FAILED:
		return []
	return [p, r, "mouse"]
