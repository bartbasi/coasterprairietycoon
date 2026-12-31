# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the strip says a finish costs is what Build really charges: the new
## pieces less what the pieces taken off pay back (UX 4.16). Zero, a refund and
## a normal price each have their own words.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Beginner: GDScript = preload("res://tests/track/beginner_rides.gd")


func test_words_for_a_price_zero_and_a_refund() -> void:
	assert_eq(ToolText.finish_line1(30, 340000, true, 9), "30 pieces, $3,400.")
	assert_eq(ToolText.finish_line1(30, 340000, true, 9, true), "30 pieces, $3,400.")
	assert_eq(ToolText.finish_line1(30, 0, true, 9), "30 pieces, paid for by the 9 taken off.")
	assert_eq(ToolText.finish_line1(30, 0, true, 1), "30 pieces, paid for by the piece taken off.")
	assert_eq(ToolText.finish_line1(30, 0, true, 9, true), "30 pieces, no charge.")
	assert_eq(ToolText.finish_line1(30, 0, true, 0), "30 pieces, no charge.")
	assert_eq(ToolText.finish_line1(30, -12000, true, 9), "30 pieces. You get $120 back.")
	assert_eq(ToolText.finish_line1(30, -12000, true, 9, true), "30 pieces, $120 back.")
	assert_eq(ToolText.finish_line1(30, 0, false, 9), "30 pieces.", "no money, no price words")
	assert_eq(ToolText.finish_line1(30, -12000, false, 9), "30 pieces.")


func _types(lib: DefLibrary) -> Array:
	var types: Array = []
	for id: Variant in lib.rides.keys():
		var def: RideDef = lib.rides[id]
		if def == null or def.kind != "tracked" or def.category != "coaster" or def.track.has("modes") or not (def.track.get("families", []) as Array).has("station"):
			continue
		var fam: Array = def.track.get("families", [])
		if not fam.has("chain_lift") and not fam.has("launch"):
			continue
		types.append(str(id))
	types.sort()
	return types


## Real finishes on real unfinished rides: the words come from the price Build
## charges, whatever it is, and Build charges that price.
func test_the_strip_says_what_build_charges() -> void:
	var lib: DefLibrary = Beginner.Fx.library()
	var types: Array = _types(lib)
	var took_off: int = 0
	for n: int in [13, 36]:
		var made: Dictionary = Beginner.make(n, str(types[n % types.size()]))
		assert_true(made.has("ride"), "ride %d builds" % n)
		if not made.has("ride"):
			continue
		var p: Park = made["park"]
		var r: Ride = made["ride"]
		var rig: Variant = Rig.new(p)
		var host: ToolHost = rig.host
		host.now_override = 100000
		host.edit_track(r.id)
		var track: TrackTool = host.track
		track.close_circuit()
		var guard: int = 0
		while track.is_searching() and guard < 20000:
			track.frame(0)
			guard += 1
		assert_true(bool(track.finish_state()["found"]), "ride %d: a finish" % n)
		var res: CommandResult = track._ghost_result
		var net: int = res.cost - res.refund
		var pieces: int = int(track.finish_state()["pieces"])
		var off: int = int(track.finish_state()["take_off"])
		took_off += off
		var ro: Dictionary = track.readout()
		# A take off of more than a third of the player's pieces fills line one,
		# and the price starts line two (ToolText.finish_takes_most).
		var own: int = r.track.front_count + r.track.back_count
		assert_true(str(ro["line1"]).begins_with(ToolText.finish_line1(pieces, net, true, off, false, own)), "ride %d: %s" % [n, str(ro["line1"])])
		assert_true(str(ro["line1_short"]).begins_with(ToolText.finish_line1(pieces, net, true, off, true, own)))
		if ToolText.finish_takes_most(off, own):
			assert_true(str(ro["line2"]).begins_with(ToolText.finish_lays(pieces, net, true)), "ride %d: %s" % [n, str(ro["line2"])])
		var before: int = p.finance.cash
		assert_true(track.build(), "ride %d builds the finish" % n)
		assert_eq(before - p.finance.cash, net, "ride %d: Build charges %d" % [n, net])
		rig.free_all()
	assert_true(took_off > 0, "one of them takes pieces off, so the refund is in play")
