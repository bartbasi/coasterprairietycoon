# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A cut in the middle of a track (UX 4.18, TrackArea.track_cut): the span
## goes and the rest stays standing, with the pieces past it as one loose
## stretch beyond the gap. A piece that meets the stretch joins it, Close
## circuit aims at it, a save keeps it, and Undo puts every piece back with
## its track effect.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const U_TURN: Array = ["curve_small_r", "curve_small_r"]


## A station of 3 heading east at (20, 30), the back pieces, then the front
## pieces. The ride, or null when a piece is refused or it does not close.
func _ride(p: Park, back: Array, front: Array) -> Ride:
	var id: int = Fx.start(p, 20, 30, 0, 1, 3, "looping_coaster")
	assert_ne(id, 0, "station")
	if id == 0:
		return null
	for piece: String in back:
		var res: CommandResult = p.execute(TrackArea.track_build(id, false, piece))
		assert_true(res.ok, "back %s: %s" % [piece, res.error])
		if not res.ok:
			return null
	for piece: String in front:
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, piece))
		assert_true(res.ok, "%s: %s" % [piece, res.error])
		if not res.ok:
			return null
	var r: Ride = p.rides.ride(id)
	assert_true(r.track.is_circuit_complete(), "closed")
	return r if r.track.is_circuit_complete() else null


## The plain loop: 4 straights out, a U-turn of two small right curves, 7
## straights back and a U-turn into the station's back end. A U-turn ends
## level with where it began, so the way back is the station's 3 tiles
## longer than the way out. Pieces 1 to 15, all built forward.
func _loop(p: Park) -> Ride:
	return _ride(p, [], Fx.times("straight", 4) + U_TURN + Fx.times("straight", 7) + U_TURN)


## The same loop closed onto two straights built backward behind the
## station, so the way back is 2 longer: front pieces 1 to 17, then the
## back pieces 18 (the newest, which the front closed onto) and 19.
func _loop_with_back(p: Park) -> Ride:
	return _ride(p, ["straight", "straight"], Fx.times("straight", 4) + U_TURN + Fx.times("straight", 9) + U_TURN)


## The save text, less the version, which every change counts up.
func _text(t: TrackRide) -> String:
	var d: Dictionary = t.to_dict()
	d.erase("version")
	return JSON.stringify(d, "", true, true)


func _counts(t: TrackRide) -> Array:
	return [t.front_count, t.loose_count, t.back_count]


func _undo(p: Park, res: CommandResult, what: String) -> void:
	for inv: Dictionary in res.inverse:
		var back: CommandResult = p.execute(inv)
		assert_true(back.ok, "undo %s: %s %s" % [what, back.error, back.data])


## Pieces 6 to 10 of the plain loop are the second curve of the first U-turn
## and four straights back. Taking them out leaves 1 to 5 at the front and
## 11 to 15 as one loose stretch, each piece where it stood, refunded at the
## demolish rate (all of it, as the ride never opened).
func test_a_cut_leaves_the_rest_standing() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	var t: TrackRide = r.track
	var where: Array = []
	for k: int in range(11, 16):
		where.append([t.segments[k].piece, t.segments[k].tile_in, t.segments[k].dir_in, t.segments[k].z_in])
	var refund: int = 0
	var worth: int = 0
	for k: int in range(6, 11):
		refund += TrackArea.refund_of(r, t.segments[k].cost, false)
		worth += t.segments[k].cost
	assert_eq(refund, worth, "never opened: all back")
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var check: CommandResult = p.check(TrackArea.track_cut(r.id, 6, 10))
	assert_true(check.ok, check.error)
	assert_eq(int(check.data.get("pieces", 0)), 5, "for the strip")
	assert_eq(check.refund, refund, "priced before")
	var res: CommandResult = p.execute(TrackArea.track_cut(r.id, 6, 10))
	assert_true(res.ok, res.error)
	if not res.ok:
		return
	assert_eq(res.refund, refund)
	assert_eq(p.finance.cash, cash + refund)
	assert_eq(r.paid, paid - worth)
	assert_eq(p.finance.source_total("L16", r.id, 0), refund, "a demolish refund")
	assert_eq(_counts(t), [5, 5, 5])
	assert_eq(t.segments.size(), 11)
	assert_false(t.is_circuit_complete(), "open")
	assert_true(t.has_gap(), "a gap")
	assert_eq(r.state, Ride.State.BUILDING)
	for k: int in 5:
		var s: TrackSegment = t.segments[6 + k]
		assert_eq([s.piece, s.tile_in, s.dir_in, s.z_in], where[k], "loose piece %d where it stood" % k)
		assert_false(s.reversed, "built forward")
	assert_eq(t.end_position(false), t.segments[6].frame_at(0.0).origin, "the join mark: the loose stretch's start")
	assert_true(p.finance.ledger_matches(), "the ledger adds up")


## Undo puts every piece back: the same save text, cash and paid as before
## the cut, the circuit closed. Spans of every kind on the loop with back
## pieces: inside the front, from the front to the back, the newest back
## piece, the last front piece and both back ones, and everything.
func test_undoing_a_cut_puts_every_piece_back() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_with_back(p)
	if r == null:
		return
	var t: TrackRide = r.track
	var before: String = _text(t)
	var cash: int = p.finance.cash
	var paid: int = r.paid
	for span: Array in [[6, 10], [3, 17], [10, 18], [18, 18], [17, 19], [1, 19]]:
		var what: String = "%d to %d" % [span[0], span[1]]
		var res: CommandResult = p.execute(TrackArea.track_cut(r.id, int(span[0]), int(span[1])))
		assert_true(res.ok, "cut %s: %s" % [what, res.error])
		if not res.ok:
			continue
		assert_false(t.is_circuit_complete(), "open after " + what)
		_undo(p, res, what)
		assert_true(t.is_circuit_complete(), "closed again after " + what)
		assert_eq(_text(t), before, "every piece back after " + what)
		assert_eq(p.finance.cash, cash, "every cent back after " + what)
		assert_eq(r.paid, paid, "paid after " + what)
		assert_eq(r.state, Ride.State.CLOSED)
	assert_true(p.finance.ledger_matches(), "the ledger adds up")


## Building the five pieces again at the near end: only the last one meets
## the loose stretch, and it closes the circuit and joins the stretch to the
## front. Its undo opens the same gap again.
func test_a_piece_that_meets_the_loose_stretch_joins_it() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	var t: TrackRide = r.track
	var before: String = _text(t)
	var ids: PackedStringArray = PackedStringArray()
	for k: int in range(6, 11):
		ids.append(t.segments[k].piece)
	assert_true(p.execute(TrackArea.track_cut(r.id, 6, 10)).ok)
	var last: CommandResult = null
	for k: int in ids.size():
		var c: CommandResult = p.check(TrackArea.track_build(r.id, true, ids[k]))
		assert_eq(bool(c.data.get("closes", false)), k == ids.size() - 1, "only the last one joins (%d)" % k)
		last = p.execute(TrackArea.track_build(r.id, true, ids[k]))
		assert_true(last.ok, last.error)
	assert_true(t.is_circuit_complete(), "joined")
	assert_eq(_counts(t), [15, 0, 0], "one stretch")
	assert_eq(_text(t), before, "as it was")
	assert_eq(int(last.inverse[0].get("gap", 0)), 5, "its undo knows the stretch")
	assert_true(p.execute(last.inverse[0]).ok, "undo")
	assert_eq(_counts(t), [9, 5, 5], "the same gap")
	assert_true(t.has_gap())
	assert_eq(r.state, Ride.State.BUILDING)


## Close circuit aims at the start of the loose stretch (the join mark):
## its way joins it, and the undo of the way opens the gap again.
func test_close_circuit_joins_a_gap() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(p.execute(TrackArea.track_cut(r.id, 3, 7)).ok)
	assert_eq(_counts(t), [2, 8, 8])
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	assert_false(route.is_empty(), "a way across the gap")
	if route.is_empty():
		return
	var res: CommandResult = p.execute(route)
	assert_true(res.ok, res.error)
	assert_true(t.is_circuit_complete(), "joined")
	assert_eq([t.loose_count, t.back_count], [0, 0], "one stretch")
	_undo(p, res, "the way")
	assert_eq(_counts(t), [2, 8, 8], "the gap again")


## Nothing is built beyond the gap: the near end is the only one. Taking
## away the loose stretch's first piece is a removal at that end, and its
## undo puts it back where it stood.
func test_no_building_beyond_the_gap() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(p.execute(TrackArea.track_cut(r.id, 6, 10)).ok)
	assert_eq(p.check(TrackArea.track_build(r.id, false, "straight")).error, "gap_far_end")
	var forged: Dictionary = TrackArea.track_build(r.id, false, "straight")
	forged["loose"] = true
	assert_eq(p.check(forged).error, "bad_value", "beyond the gap only as an undo")
	var first: TrackSegment = t.segments[6]
	var at: Vector2i = first.tile_in
	var cash: int = p.finance.cash
	var off: CommandResult = p.execute(TrackArea.track_remove_last(r.id, false))
	assert_true(off.ok, off.error)
	assert_eq(str(off.data.get("piece", "")), first.piece, "the far side of the gap")
	assert_eq(_counts(t), [5, 4, 4])
	assert_true(bool(off.inverse[0].get("loose", false)), "its undo goes beyond the gap")
	assert_true(p.execute(off.inverse[0]).ok, "undo")
	assert_eq(_counts(t), [5, 5, 5])
	assert_eq([t.segments[6].piece, t.segments[6].tile_in], [first.piece, at], "where it stood")
	assert_eq(p.finance.cash, cash, "charged back")


## Track built backward from the station can only be cut up to its end, the
## newest back piece (18 here), as a span inside it would leave a piece
## built backward on the near side of the gap.
func test_a_cut_inside_backward_track_reaches_its_end() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_with_back(p)
	if r == null:
		return
	assert_eq(_counts(r.track), [17, 0, 2])
	assert_eq(p.check(TrackArea.track_cut(r.id, 19, 19)).error, "built_backward")
	assert_true(p.check(TrackArea.track_cut(r.id, 18, 19)).ok, "to its end")
	assert_true(p.check(TrackArea.track_cut(r.id, 18, 18)).ok, "its newest piece")
	assert_true(p.check(TrackArea.track_cut(r.id, 10, 19)).ok, "from the front into it")


## A span never holds a station piece, nor runs backward or off the track.
## (A platform in the span, as a transport ride's second station, is made
## here by setting its flag.)
func test_a_span_never_holds_the_station() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	for bad: Array in [[0, 3], [5, 4], [5, 16], [1.5, 3], ["1", 3]]:
		var c: Dictionary = TrackArea.track_cut(r.id, 1, 3)
		c["from"] = bad[0]
		c["to"] = bad[1]
		assert_eq(p.check(c).error, "bad_value", "span %s" % [bad])
	r.track.segments[4].flags |= TrackSegment.FLAG_STATION
	assert_eq(p.check(TrackArea.track_cut(r.id, 3, 6)).error, "station")
	assert_true(p.check(TrackArea.track_cut(r.id, 5, 6)).ok, "past it")


## On a track that is not closed a span runs to an open end: the front end,
## or the newest back piece.
func test_on_an_open_track_a_cut_runs_to_an_open_end() -> void:
	var p: Park = Fx.park()
	var id: int = Fx.start(p, 20, 30, 0, 1, 3, "looping_coaster")
	for k: int in 2:
		assert_true(p.execute(TrackArea.track_build(id, false, "straight")).ok)
	for k: int in 5:
		assert_true(p.execute(TrackArea.track_build(id, true, "straight")).ok)
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_eq(_counts(t), [5, 0, 2])
	assert_true(t.has_gap(), "built track on both sides of the opening")
	assert_eq(p.check(TrackArea.track_cut(id, 2, 4)).error, "open_end")
	assert_true(p.check(TrackArea.track_cut(id, 2, 5)).ok, "to the front end")
	assert_true(p.check(TrackArea.track_cut(id, 6, 6)).ok, "the newest back piece")
	assert_eq(p.check(TrackArea.track_cut(id, 7, 7)).error, "built_backward")
	var before: String = _text(t)
	var res: CommandResult = p.execute(TrackArea.track_cut(id, 3, 5))
	assert_true(res.ok, res.error)
	assert_eq(_counts(t), [2, 0, 2])
	_undo(p, res, "the front")
	assert_eq(_text(t), before, "put back")


## A save keeps the gap: the loose stretch in ride order under "loose",
## written only when there is one, so older saves and tracks with no gap
## keep their text. It loads to the same pieces in the same places.
func test_a_gap_is_saved_and_loaded() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_with_back(p)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_false(t.to_dict().has("loose"), "no gap, no key")
	assert_true(p.execute(TrackArea.track_cut(r.id, 3, 5)).ok)
	assert_eq(_counts(t), [2, 12, 14])
	var parsed: Variant = JSON.parse_string(JSON.stringify(t.to_dict(), "", true, true))
	assert_true(parsed is Dictionary)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	assert_eq((d["loose"] as Array).size(), 12)
	assert_eq((d["back"] as Array).size(), 2)
	var copy: TrackRide = TrackRide.new()
	copy.def = r.def
	assert_true(copy.from_dict(p, d), "loads")
	assert_eq(_counts(copy), [2, 12, 14])
	assert_eq(copy.segments.size(), t.segments.size())
	for k: int in mini(copy.segments.size(), t.segments.size()):
		var a: TrackSegment = t.segments[k]
		var b: TrackSegment = copy.segments[k]
		assert_eq([b.piece, b.tile_in, b.dir_in, b.z_in, b.reversed, b.cost], [a.piece, a.tile_in, a.dir_in, a.z_in, a.reversed, a.cost], "piece %d" % k)
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), JSON.stringify(t.to_dict(), "", true, true), "same save text")
	assert_true(copy.has_gap())
	# A loose stretch that does not meet the back end: dropped like any
	# damaged ride.
	var bad: Dictionary = d.duplicate(true)
	(bad["loose"] as Array)[11]["piece"] = "slope_1_1"
	var broken: TrackRide = TrackRide.new()
	broken.def = r.def
	assert_false(broken.from_dict(p, bad), "refused")


## Test and Open say there is a gap. A track open at its front end alone is
## only not finished.
func test_test_and_open_say_there_is_a_gap() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	assert_true(p.execute(TrackArea.track_cut(r.id, 6, 10)).ok)
	assert_eq(p.check(RideArea.ride_test(r.id, false)).error, "track_gap")
	assert_eq(p.check(RideArea.ride_open(r.id)).error, "track_gap")
	assert_true(p.execute(TrackArea.track_cut(r.id, 6, 10)).ok, "the whole loose stretch")
	assert_false(r.track.has_gap())
	assert_eq(p.check(RideArea.ride_test(r.id, false)).error, "not_complete")


## A track built only backward from the station has its opening at the
## station's front end with nothing built past it. The player sees no gap,
## so Test and Open say it is not finished. One piece at the front makes it
## built on both sides of the opening, and then it is a gap.
func test_a_track_built_only_backward_is_not_finished() -> void:
	var p: Park = Fx.park()
	var id: int = Fx.start(p, 20, 30, 0, 1, 3, "looping_coaster")
	for k: int in 3:
		assert_true(p.execute(TrackArea.track_build(id, false, "straight")).ok)
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_eq(_counts(t), [0, 0, 3])
	assert_false(t.has_gap(), "nothing built past the opening")
	assert_eq(p.check(RideArea.ride_test(id, false)).error, "not_complete")
	assert_eq(p.check(RideArea.ride_open(id)).error, "not_complete")
	# Cutting the newest back piece (next to the station in ride order)
	# leaves it built only backward.
	var res: CommandResult = p.execute(TrackArea.track_cut(id, 1, 1))
	assert_true(res.ok, res.error)
	assert_false(bool(res.data.get("gap", true)), "the cut says no gap")
	assert_true(p.execute(TrackArea.track_build(id, true, "straight")).ok)
	assert_eq(_counts(t), [1, 0, 2])
	assert_true(t.has_gap(), "built on both sides")
	assert_eq(p.check(RideArea.ride_test(id, false)).error, "track_gap")
	assert_eq(p.check(RideArea.ride_open(id)).error, "track_gap")


## A cut of more pieces than one batch holds (TrackArea.MAX_BATCH) undoes in
## several batches, run one after another as the tool host runs an undo.
func test_a_long_cut_undoes_in_several_batches() -> void:
	var p: Park = Fx.park()
	var r: Ride = _ride(p, [], Fx.times("straight", 30) + U_TURN + Fx.times("straight", 33) + U_TURN)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.segments.size(), 68)
	var before: String = _text(t)
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(TrackArea.track_cut(r.id, 1, 66))
	assert_true(res.ok, res.error)
	if not res.ok:
		return
	assert_eq(_counts(t), [0, 1, 1])
	assert_eq(res.inverse.size(), 2, "two batches")
	assert_eq((res.inverse[0]["commands"] as Array).size(), TrackArea.MAX_BATCH)
	_undo(p, res, "66 pieces")
	assert_eq(_text(t), before, "every piece back")
	assert_eq(p.finance.cash, cash, "every cent back")


## Undo brings the track effects of the cut pieces back too, and charges
## their refund again: fog on the curve (piece 6) and chimes on a straight
## (piece 8), refunded in full as the ride never opened.
func test_undoing_a_cut_brings_its_effects_back() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(p.execute(TrackArea.track_fx(r.id, 6, TrackSegment.FX_FOG)).ok, "fog")
	assert_true(p.execute(TrackArea.track_fx(r.id, 8, TrackSegment.FX_SOUND, TrackSegment.SOUND_CHIMES)).ok, "chimes")
	var before: String = _text(t)
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var pieces: int = 0
	for k: int in range(6, 11):
		pieces += t.segments[k].cost
	var res: CommandResult = p.execute(TrackArea.track_cut(r.id, 6, 10))
	assert_true(res.ok, res.error)
	if not res.ok:
		return
	assert_eq(res.refund, pieces + 35000 + 15000, "the pieces, the fog and the chimes")
	assert_eq(t.fx_count(), 0)
	_undo(p, res, "the cut")
	assert_eq(t.segments[6].fx, TrackSegment.FX_FOG)
	assert_eq(t.segments[8].fx, TrackSegment.FX_SOUND)
	assert_eq(t.segments[8].fx_sound, TrackSegment.SOUND_CHIMES)
	assert_eq([t.segments[6].fx_cost, t.segments[8].fx_cost], [35000, 15000], "what they had cost")
	assert_eq(_text(t), before, "every piece back as it was")
	assert_eq(p.finance.cash, cash, "every cent charged again")
	assert_eq(r.paid, paid)
	assert_true(p.finance.ledger_matches(), "the ledger adds up")


## The whole park with a gap: saved as the game saves it and loaded, the same
## hash, and the same after both run on. A track with no gap saves no
## "loose" key, so the saves of older parks keep their text.
func test_a_park_with_a_gap_loads_with_the_same_hash() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop_with_back(p)
	if r == null:
		return
	assert_false(r.track.to_dict().has("loose"), "no gap, no key")
	assert_true(p.execute(TrackArea.track_cut(r.id, 3, 5)).ok)
	var parsed: Variant = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true))
	assert_true(parsed is Dictionary, "the save parses")
	if not (parsed is Dictionary):
		return
	var q: Park = SaveStore.park_from_dict(parsed, Fx.library())
	assert_not_null(q, "loaded: " + SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the same hash right after loading")
	var t: TrackRide = q.rides.ride(r.id).track
	assert_eq(_counts(t), [2, 12, 14], "the gap kept")
	assert_true(t.has_gap())
	for tick: int in 200:
		p.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the same after running on")


## A trapdoor hangs over the tile behind its hinge, and the vertical piece
## after it stands on its edge, so each shares tiles with the piece before
## it. A cut that ends at either joint leaves a gap that only those pieces
## can join, and its undo puts every piece back all the same.
func test_a_cut_beside_the_trapdoor_is_undone() -> void:
	var lib: DefLibrary = Fx.library()
	# The first built-in design of the trapdoor coaster, found by its type,
	# so a new name for the design never breaks the test.
	var d: TrackDesign = null
	var ids: Array = lib.designs.keys()
	ids.sort()
	for id: Variant in ids:
		var one: TrackDesign = lib.designs[id]
		if d == null and one.ride == "trapdoor_coaster" and one.built_in:
			d = one
	assert_not_null(d, "the trapdoor design")
	if d == null:
		return
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.designer())
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 22, 24, 12, 0))
	assert_true(placed.ok, "placed: %s %s" % [placed.error, placed.data])
	if not placed.ok:
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	var t: TrackRide = r.track
	var tilt: int = -1
	for k: int in range(1, t.segments.size()):
		if TrackCatalog.piece(t.segments[k].piece).family == "tilt":
			tilt = k
	assert_true(tilt > 2 and tilt < t.front_count, "a trapdoor with front pieces on both sides: %d" % tilt)
	if tilt <= 2 or tilt >= t.front_count:
		return
	var before: String = _text(t)
	for span: Array in [[tilt - 2, tilt - 1], [tilt - 1, tilt], [tilt, tilt]]:
		var what: String = "%d to %d" % [span[0], span[1]]
		var res: CommandResult = p.execute(TrackArea.track_cut(r.id, int(span[0]), int(span[1])))
		assert_true(res.ok, "cut %s: %s" % [what, res.error])
		if not res.ok:
			continue
		_undo(p, res, what)
		assert_true(t.is_circuit_complete(), "closed again after " + what)
		assert_eq(_text(t), before, "every piece back after " + what)


## In a batch, nothing may come after the piece that joins a gap: the check
## keeps the loose stretch apart and would judge what follows wrongly.
func test_nothing_follows_the_joining_piece_in_a_batch() -> void:
	var p: Park = Fx.park()
	var r: Ride = _loop(p)
	if r == null:
		return
	var t: TrackRide = r.track
	var list: Array = []
	for k: int in range(6, 11):
		list.append(TrackArea.track_build(r.id, true, t.segments[k].piece))
	assert_true(p.execute(TrackArea.track_cut(r.id, 6, 10)).ok)
	assert_true(p.check(TrackArea.track_batch(r.id, list)).ok, "the five pieces join the gap")
	list.append(TrackArea.track_remove_last(r.id, true))
	var res: CommandResult = p.check(TrackArea.track_batch(r.id, list))
	assert_eq(res.error, "bad_value", "an item after the join")
	assert_eq(int(res.data.get("index", -1)), 5)
