# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A Gentle and a Wild finish that change Simple's way (the finisher's
## RESHAPE candidate, kept aside and taken), applied, undone and applied
## again, with a save and load in between (review R40-L1). After the undo
## the track's pieces, their trims, the cash and the park are as before the
## finish; the same finish again gives the same as the first time.
##
## The start is one style_starts_eval.gd lays (flying_coaster, start 0,
## flat): its station at (15, 50) facing north, a straight, a hill on the
## chain and a long way down. Both Gentle and Wild take Simple's way changed
## there. A third start (bamboo_rapids, start 2, flat: station at (49, 32)
## facing west) has Gentle take it with none of the player's pieces off and
## trims on its own way. Neither start puts trims on the player's own
## pieces (TrackFinisher.trimmed); the test checks them when there are any.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TYPE: String = "flying_coaster"
const START: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift",
	"slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1"]


func _start(type: String = TYPE, at: Vector2i = Vector2i(15, 50), dir: int = 0, pieces: Array = START) -> Array:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, at.x, at.y, 0, dir, 6, type)
	if id == 0:
		fail("setup: no station")
		return []
	var r: Ride = Fx.layout_more(p, p.rides.ride(id), pieces)
	if r == null:
		fail("setup: the start was refused")
		return []
	return [p, r]


static func _run(p: Park, r: Ride, style: int, base: Dictionary) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(p, r.id, style)
	if not base.is_empty():
		f.base = base.duplicate(true)
	while not f.step(1000000):
		pass
	return f


## Every piece in segment order with its flags, trim and effect.
static func _pieces(r: Ride) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for seg: TrackSegment in r.track.segments:
		out.append("%s %d %d %d" % [seg.piece, seg.flags, seg.brake_speed, seg.fx])
	return out


## The park's state as saved, without the track version counts (a change
## and its undo count on, as RideMove's tests say) and the ledger's list of
## entries (a payment and its refund each leave one; the cash is checked on
## its own).
static func _same(p: Park) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	d.erase("finance")
	for item: Variant in (d["rides"] as Dictionary)["rides"]:
		var rd: Dictionary = item
		rd.erase("track_version")
		if rd.get("track") is Dictionary:
			(rd["track"] as Dictionary).erase("version")
	return JSON.stringify(d, "", true, true).sha256_text()


func _undo(p: Park, done: CommandResult, what: String) -> void:
	for c: Dictionary in done.inverse:
		var res: CommandResult = p.execute(c)
		assert_true(res.ok, "%s: undo step %s refused: %s %s" % [what, c.get("type"), res.error, res.data])


func _case(style: int, what: String, made: Array) -> void:
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var simple: TrackFinisher = _run(p, r, TrackFinisher.Style.SIMPLE, {})
	var f: TrackFinisher = _run(p, r, style, simple.base_out())
	assert_true(f.trace.has("the one kept aside"), "%s takes Simple's way changed: %s" % [what, " | ".join(f.trace)])
	assert_false(f.plain, "%s: a finish of the style" % what)
	print("    %s: %d off, %d trims on own pieces %s, way %s" % [what, f.take_off, f.trimmed.size(), f.trimmed, " ".join(f.route)])
	var cmd: Dictionary = f.command()
	assert_false(cmd.is_empty(), "%s: a command" % what)
	var before: PackedStringArray = _pieces(r)
	var cash: int = p.finance.cash
	var start: String = _same(p)
	var done: CommandResult = p.execute(cmd)
	assert_true(done.ok, "%s: built: %s %s" % [what, done.error, done.data])
	if not done.ok:
		return
	assert_true(r.track.is_circuit_complete(), "%s: closed" % what)
	var first: PackedStringArray = _pieces(r)
	var first_cash: int = p.finance.cash
	var first_state: String = _same(p)
	for i: int in f.trimmed.size():
		assert_eq(r.track.segments[f.trimmed[i]].brake_speed, f.trim_speeds[i], "%s: own piece %d trimmed" % [what, f.trimmed[i]])
	# A save and load with the finish on, then the undo in the loaded park.
	var loaded: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), p.defs)
	assert_not_null(loaded, "%s: loads" % what)
	if loaded == null:
		return
	var lr: Ride = loaded.rides.ride(r.id)
	assert_eq(_pieces(lr), first, "%s: the same track after the load" % what)
	_undo(loaded, done, what)
	assert_eq(_pieces(lr), before, "%s: every piece and trim as before" % what)
	assert_eq(loaded.finance.cash, cash, "%s: every cent back" % what)
	assert_eq(_same(loaded), start, "%s: the park as before the finish" % what)
	# Saved and loaded again with the finish undone, then the same finish.
	var again: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(loaded), p.defs)
	var ar: Ride = again.rides.ride(r.id)
	var redo: CommandResult = again.execute(cmd)
	assert_true(redo.ok, "%s: built again: %s %s" % [what, redo.error, redo.data])
	assert_eq(_pieces(ar), first, "%s: the same track as the first time" % what)
	assert_eq(again.finance.cash, first_cash, "%s: the same price" % what)
	assert_eq(_same(again), first_state, "%s: the same park as the first time" % what)
	# And the undo in the park that never saved.
	_undo(p, done, what)
	assert_eq(_pieces(r), before, "%s: undone without a save too" % what)
	assert_eq(p.finance.cash, cash)
	assert_eq(_same(p), start)


func test_a_gentle_finish_of_simple_s_way_changed_undoes_and_redoes() -> void:
	_case(TrackFinisher.Style.GENTLE, "Gentle", _start())


func test_a_wild_finish_of_simple_s_way_changed_undoes_and_redoes() -> void:
	_case(TrackFinisher.Style.WILD, "Wild", _start())


func test_a_gentle_finish_with_nothing_off_and_trims_on_its_way() -> void:
	var pieces: Array = ["straight", "straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift",
		"slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "curve_small_r", "curve_small_r"]
	_case(TrackFinisher.Style.GENTLE, "Gentle, nothing off", _start("bamboo_rapids", Vector2i(49, 32), 3, pieces))
