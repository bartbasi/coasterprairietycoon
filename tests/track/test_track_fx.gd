# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Track effects (FEATURES F20): water jets, fog, confetti, a light tunnel or
## a sound on a built piece of coaster track, set with track_fx. Prices from
## the F20 table in cents: jets 40000, fog 35000, confetti 30000, rings
## 50000, sound 15000. B_effects in hundredths: 6 each, 3 for a sound, at
## most 24. At most four effects a ride.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## A looping coaster station of 4 tiles at (20, 30) facing north on flat
## ground at 0, then four straights (segments 1 to 4) and a medium curve
## right (segment 5).
func _ride(p: Park) -> int:
	var id: int = Fx.start(p, 20, 30, 0, 0, 4)
	assert_true(id != 0, "station")
	if id == 0:
		return 0
	for k: int in 4:
		assert_true(p.execute(TrackArea.track_build(id, true, "straight")).ok, "straight %d" % k)
	assert_true(p.execute(TrackArea.track_build(id, true, "curve_medium_r")).ok, "curve")
	return id


func _fx(p: Park, id: int, seg: int, kind: int, sound: int = 0) -> CommandResult:
	return p.execute(TrackArea.track_fx(id, seg, kind, sound))


## One jets piece: $400 charged to ride construction, B_effects 0.06, $5 a
## month, and the track itself as it was.
func test_an_effect_costs_its_price_and_counts_in_the_bonus() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var version: int = t.version
	var seen: int = t.fx_version
	r.bonus_dirty = false
	var res: CommandResult = _fx(p, id, 1, TrackSegment.FX_JETS)
	assert_true(res.ok, "jets set: %s" % res.error)
	assert_eq(p.finance.cash, cash - 40000, "the price")
	assert_eq(r.paid, paid + 40000, "counts as what the ride cost")
	assert_eq(t.segments[1].fx, TrackSegment.FX_JETS)
	assert_eq(t.segments[1].fx_cost, 40000)
	assert_eq(t.fx_count(), 1)
	assert_eq(t.fx_bonus(), 6, "0.06")
	assert_eq(t.fx_running_cost(), 500, "$5 a month")
	assert_true(t.has_fx(TrackSegment.FX_JETS))
	assert_eq(t.version, version, "the track did not change")
	assert_eq(t.fx_version, seen + 1, "the view redraws its effects")
	assert_true(r.bonus_dirty, "the bonus is worked out again")


## Four effects make 0.24; a fifth piece is refused, but a piece that has one
## may take another kind in its place.
func test_four_effects_at_most() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	assert_true(_fx(p, id, 1, TrackSegment.FX_JETS).ok)
	assert_true(_fx(p, id, 2, TrackSegment.FX_FOG).ok)
	assert_true(_fx(p, id, 3, TrackSegment.FX_CONFETTI).ok)
	assert_true(_fx(p, id, 4, TrackSegment.FX_RINGS).ok)
	assert_eq(t.fx_bonus(), 24, "6 + 6 + 6 + 6 hundredths")
	assert_eq(t.fx_running_cost(), 500 + 500 + 500 + 800)
	var fifth: CommandResult = _fx(p, id, 5, TrackSegment.FX_SOUND, TrackSegment.SOUND_ROAR)
	assert_false(fifth.ok)
	assert_eq(fifth.error, "fx_limit")
	assert_eq(TrackArea.fx_refusal(p, id, 5, TrackSegment.FX_FOG), "fx_limit")
	assert_eq(TrackArea.fx_refusal(p, id, 1, TrackSegment.FX_SOUND), "", "a piece with an effect may change kind")
	assert_true(_fx(p, id, 1, TrackSegment.FX_SOUND, TrackSegment.SOUND_ROAR).ok, "jets become a roar")
	assert_eq(t.fx_bonus(), 21, "3 + 6 + 6 + 6")


## A light tunnel only on straight track; the other kinds go on a curve.
## The light tunnel's tiles count once for the tunnel bonus.
func test_a_light_tunnel_only_on_straight_track() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	var res: CommandResult = _fx(p, id, 5, TrackSegment.FX_RINGS)
	assert_false(res.ok)
	assert_eq(res.error, "fx_straight_only")
	assert_true(_fx(p, id, 5, TrackSegment.FX_FOG).ok, "fog on the curve")
	assert_true(_fx(p, id, 2, TrackSegment.FX_RINGS).ok, "rings on a straight")
	var tiles: Array[Vector2i] = t.fx_ring_tiles()
	assert_eq(tiles.size(), t.segments[2].boxes.size(), "one straight's tiles, each once")


## Jets and confetti need open sky: under raised ground they are refused, fog
## and a light tunnel are not. The station takes no effect.
func test_jets_and_confetti_not_underground_and_none_on_the_station() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	assert_eq(TrackArea.fx_refusal(p, id, 0, TrackSegment.FX_FOG), "fx_station")
	assert_eq(_fx(p, id, 0, TrackSegment.FX_FOG).error, "fx_station")
	assert_eq(TrackArea.fx_refusal(p, id, 3, TrackSegment.FX_JETS), "", "open sky")
	# Ground raised 6 m over every tile of the third straight: its rail at 0
	# is under the highest corner.
	for box: Array in t.segments[3].boxes:
		var x: int = int(box[0])
		var y: int = int(box[1])
		for c: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]:
			p.world.set_corner(c.x, c.y, 6)
	assert_eq(TrackArea.fx_refusal(p, id, 3, TrackSegment.FX_JETS), "fx_underground")
	assert_eq(TrackArea.fx_refusal(p, id, 3, TrackSegment.FX_CONFETTI), "fx_underground")
	assert_eq(TrackArea.fx_refusal(p, id, 3, TrackSegment.FX_FOG), "")
	assert_eq(TrackArea.fx_refusal(p, id, 3, TrackSegment.FX_RINGS), "")


## Coasters may have all five kinds; other rides what their type field
## "fx" lists: the railway fog and sound, the monorail none.
func test_each_type_has_its_own_kinds() -> void:
	var p: Park = Fx.park(64, 0)
	var rail: int = Fx.start(p, 20, 30, 0, 0, 4, "mini_railway")
	assert_true(rail != 0, "a railway station")
	if rail == 0:
		return
	assert_true(p.execute(TrackArea.track_build(rail, true, "straight")).ok)
	assert_eq(TrackArea.fx_refusal(p, rail, 1, TrackSegment.FX_FOG), "")
	assert_eq(TrackArea.fx_refusal(p, rail, 1, TrackSegment.FX_SOUND), "")
	assert_eq(TrackArea.fx_refusal(p, rail, 1, TrackSegment.FX_JETS), "not_for_type")
	assert_eq(TrackArea.fx_refusal(p, rail, 1, TrackSegment.FX_RINGS), "not_for_type")
	var mono: int = Fx.start(p, 40, 30, 0, 0, 4, "monorail")
	assert_true(mono != 0, "a monorail station")
	if mono == 0:
		return
	assert_true(p.execute(TrackArea.track_build(mono, true, "straight")).ok)
	for kind: int in range(1, 6):
		assert_eq(TrackArea.fx_refusal(p, mono, 1, kind), "not_for_type", "monorail kind %d" % kind)
	# Every coaster type may have every kind.
	var ids: Array = p.defs.rides.keys()
	ids.sort()
	var coasters: int = 0
	for id: String in ids:
		var d: RideDef = p.defs.ride(id)
		if d.category == "coaster":
			var t: TrackRide = TrackRide.new()
			t.def = d
			coasters += 1
			for kind: int in range(1, 6):
				assert_true(t.fx_allowed(kind), "%s kind %d" % [id, kind])
	assert_true(coasters >= 18, "the coaster types: %d" % coasters)


## Taking an effect off refunds by the demolish rule: all of it while the
## ride never opened, half after. The undo of setting one gives back exactly
## what was paid, even after the ride opened; a tampered undo asking more is
## refused.
func test_refunds_and_undo() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_true(_fx(p, id, 2, TrackSegment.FX_FOG).ok)
	var cash: int = p.finance.cash
	assert_true(_fx(p, id, 2, TrackSegment.FX_NONE).ok, "off")
	assert_eq(p.finance.cash, cash + 35000, "all of it back before opening")
	assert_eq(t.segments[2].fx, TrackSegment.FX_NONE)
	assert_eq(t.segments[2].fx_cost, 0)
	assert_eq(_fx(p, id, 2, TrackSegment.FX_NONE).error, "bad_value", "nothing to take off")
	# Opened: half back.
	r.opened_tick = 1
	var set: CommandResult = _fx(p, id, 2, TrackSegment.FX_FOG)
	assert_true(set.ok)
	cash = p.finance.cash
	var paid: int = r.paid
	var off: CommandResult = _fx(p, id, 2, TrackSegment.FX_NONE)
	assert_true(off.ok)
	assert_eq(p.finance.cash, cash + 17500, "half back after opening")
	assert_eq(r.paid, paid - 35000)
	# Its undo puts the fog back for what the removal paid out.
	cash = p.finance.cash
	assert_eq(off.inverse.size(), 1)
	assert_true(p.execute(off.inverse[0]).ok, "undo of taking it off")
	assert_eq(p.finance.cash, cash - 17500)
	assert_eq(t.segments[2].fx, TrackSegment.FX_FOG)
	assert_eq(t.segments[2].fx_cost, 17500, "what the undo charged")
	# The undo of setting gives back exactly what was paid.
	var jets: CommandResult = _fx(p, id, 3, TrackSegment.FX_JETS)
	assert_true(jets.ok)
	var greedy: Dictionary = (jets.inverse[0] as Dictionary).duplicate()
	greedy["cash"] = 40001
	assert_eq(p.execute(greedy).error, "bad_value", "no more than was paid")
	cash = p.finance.cash
	assert_true(p.execute(jets.inverse[0]).ok, "undo")
	assert_eq(p.finance.cash, cash + 40000, "exactly what was paid")
	assert_eq(t.segments[3].fx, TrackSegment.FX_NONE)


## Another kind in place of one: the old one refunded by the rule, the new one
## charged; its undo puts the old one back. Only the sound changing is free.
func test_changing_kind_and_sound() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	assert_true(_fx(p, id, 1, TrackSegment.FX_JETS).ok)
	var cash: int = p.finance.cash
	var swap: CommandResult = _fx(p, id, 1, TrackSegment.FX_FOG)
	assert_true(swap.ok)
	assert_eq(p.finance.cash, cash + 40000 - 35000, "jets back, fog paid")
	assert_eq(t.segments[1].fx_cost, 35000)
	for back: Dictionary in swap.inverse:
		assert_true(p.execute(back).ok, "undo step %s" % str(back))
	assert_eq(p.finance.cash, cash, "as before")
	assert_eq(t.segments[1].fx, TrackSegment.FX_JETS)
	assert_eq(t.segments[1].fx_cost, 40000)
	# Sound: the horn bought, then chimes for nothing.
	assert_true(_fx(p, id, 4, TrackSegment.FX_SOUND, TrackSegment.SOUND_HORN).ok)
	cash = p.finance.cash
	var chimes: CommandResult = _fx(p, id, 4, TrackSegment.FX_SOUND, TrackSegment.SOUND_CHIMES)
	assert_true(chimes.ok)
	assert_eq(p.finance.cash, cash, "free")
	assert_eq(t.segments[4].fx_sound, TrackSegment.SOUND_CHIMES)
	assert_true(p.execute(chimes.inverse[0]).ok)
	assert_eq(t.segments[4].fx_sound, TrackSegment.SOUND_HORN, "undo")


## Removing the last piece takes its effect off with the same refund rule;
## its undo puts the piece back with its effect and charges both again, so
## the track, the cash and what the ride has cost are as before.
func test_removing_the_piece_refunds_its_effect() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_true(_fx(p, id, 5, TrackSegment.FX_FOG).ok)
	var piece_cost: int = t.segments[5].cost
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var res: CommandResult = p.execute(TrackArea.track_remove_last(id, true))
	assert_true(res.ok)
	assert_eq(p.finance.cash, cash + piece_cost + 35000, "the piece and its fog, all back before opening")
	assert_eq(r.paid, paid - piece_cost - 35000)
	assert_eq(t.fx_count(), 0)
	var back: Dictionary = res.inverse[0]
	assert_eq(int(back["restore"]), piece_cost + 35000, "the undo charges the piece and its fog")
	assert_eq(int(back["restore_fx"]), TrackSegment.FX_FOG)
	assert_true(p.execute(back).ok, "the piece put back")
	assert_eq(t.segments[5].fx, TrackSegment.FX_FOG, "with its effect")
	assert_eq(t.segments[5].fx_cost, 35000, "what the effect had cost")
	assert_eq(t.fx_count(), 1)
	assert_eq(p.finance.cash, cash, "every cent charged again")
	assert_eq(r.paid, paid)
	# A charge below what taking it out again would refund is refused, so
	# undo and redo never gain anything.
	var off: CommandResult = p.execute(TrackArea.track_remove_last(id, true))
	assert_true(off.ok, off.error)
	if not off.ok:
		return
	var greedy: Dictionary = off.inverse[0].duplicate(true)
	greedy["restore"] = piece_cost
	assert_eq(p.check(greedy).error, "bad_value", "the fog's refund is charged too")
	var sound: Dictionary = off.inverse[0].duplicate(true)
	sound["restore_fx"] = 99
	assert_eq(p.check(sound).error, "bad_value", "no such effect")


## The save keeps the effects; a ride without effects saves as before, with
## no new keys.
func test_the_save_keeps_effects_and_adds_nothing_without_them() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = _ride(p)
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	var plain: String = JSON.stringify(t.to_dict(), "", true, true)
	assert_false(plain.contains("\"fx"), "no effect keys without effects")
	assert_true(_fx(p, id, 2, TrackSegment.FX_RINGS).ok)
	assert_true(_fx(p, id, 5, TrackSegment.FX_SOUND, TrackSegment.SOUND_WHOOSH).ok)
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	var parsed: Variant = JSON.parse_string(JSON.stringify(t.to_dict(), "", true, true))
	assert_true(parsed is Dictionary and copy.from_dict(p, parsed), "loads")
	assert_eq(copy.segments[2].fx, TrackSegment.FX_RINGS)
	assert_eq(copy.segments[2].fx_cost, 50000)
	assert_eq(copy.segments[5].fx, TrackSegment.FX_SOUND)
	assert_eq(copy.segments[5].fx_sound, TrackSegment.SOUND_WHOOSH)
	assert_eq(copy.fx_bonus(), 9)
	# A tampered save: rings on the curve and a price above the list are
	# not taken.
	var d: Dictionary = parsed
	var front: Array = d["front"]
	(front[4] as Dictionary)["fx"] = TrackSegment.FX_RINGS
	(front[1] as Dictionary)["fx_cost"] = 99999999
	var bad: TrackRide = TrackRide.new()
	bad.def = t.def
	assert_true(bad.from_dict(p, d), "still loads")
	assert_eq(bad.segments[5].fx, TrackSegment.FX_NONE, "no rings on a curve")
	assert_eq(bad.segments[2].fx_cost, 0, "a price out of range falls back")


## An effect on a tested ride needs no new test and leaves E, I and N as they
## were.
func test_an_effect_keeps_the_test() -> void:
	var p: Park = Fx.park(64, 0)
	var ids: Array = Fx.hill(3)
	ids.append_array(Fx.times("straight", 6))
	var r: Ride = Fx.layout(p, 10, 30, 0, ids)
	assert_not_null(r, "ride")
	if r == null:
		return
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	assert_eq(t.test_state, TrackRide.TestState.PASSED, "tested")
	var e: float = t.excitement
	var n: float = t.nausea
	assert_true(_fx(p, r.id, 8, TrackSegment.FX_CONFETTI).ok, "confetti on a straight")
	assert_true(t.test_is_current(), "the test still stands")
	assert_eq(t.test_state, TrackRide.TestState.PASSED)
	assert_eq(t.excitement, e)
	assert_eq(t.nausea, n)
