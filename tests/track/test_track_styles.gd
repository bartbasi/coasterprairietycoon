# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Gentle and Wild finishes (TrackFinisher, Bart 2026-12-28). Gentle
## goes on from the open end with calm hills and wide turns, then home. It
## suits about as many guests as Simple's finish (2 points fewer at most,
## never none), is more exciting, and pushes riders no harder past the
## player's own part than Simple's does. Wild goes on with a climb, a big
## drop, airtime hills, fast turns and the type's elements: more exciting
## than Simple's by 0.25 or 4% of it, whichever is less, and 0.05 at least
## (wild_more), more intense, within the warning limits, with something
## wild in it, 60 pieces more at most. When no finish of the style can be
## had, the finish is Simple's, and says so (plain). Each
## variant is its own ride, the same every time and however the work is
## sliced, it keeps off paths and other rides, and it keeps within the
## park's cash when a finish of the style can. The search stops at its node
## budget, never the clock.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const SIMPLE: int = TrackFinisher.Style.SIMPLE
const GENTLE: int = TrackFinisher.Style.GENTLE
const WILD: int = TrackFinisher.Style.WILD

var _p: Park = null


## Four straights out of a station on open ground, from (20, 30) heading
## east, so the open end is at (30, 30): room all round.
func _open() -> Ride:
	_p = Fx.park()
	return Fx.layout(_p, 20, 30, 0, Fx.times("straight", 4), false)


## Runs a finish to its end with steps of budget nodes.
func _finish(r: Ride, style: int, which: int = 0, budget: int = 1000000) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, style, which)
	var guard: int = 0
	while not f.step(budget) and guard < 10000000:
		guard += 1
	print("    style %d, variant %d%s, %d pieces: %s" % [style, which, ", plain" if f.plain else "", f.route.size(), " ".join(f.route)])
	print("    ", " | ".join(f.trace))
	return f


## What the real test of the finished ride says, as the guess holds it.
func _real(r: Ride, pieces: int) -> Dictionary:
	var passed: bool = r.track.test_state == TrackRide.TestState.PASSED
	return {"passes": passed, "excitement": r.excitement if passed else -1, "intensity": r.intensity if passed else -1,
		"nausea": r.nausea if passed else -1, "suits": maxi(RideMath.suits_percent(r.intensity, r.nausea), 0) if passed else -1, "pieces": pieces}


## How long a way is, in m.
static func _length(way: PackedStringArray) -> float:
	var out: float = 0.0
	for item: String in way:
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p != null:
			out += p.length
	return out


## What a finish costs the park, in cents, when it can pay.
func _price(f: TrackFinisher) -> int:
	var res: CommandResult = _p.check(f.command())
	return res.cost - res.refund


## A helix from a slow, low open end: too low to go down one and too slow
## to go up, so the lead climbs on the chain first and comes down the helix,
## its bank changes before and after it, and ends above the ground.
func test_a_gentle_helix_from_low_down_climbs_on_the_chain_first() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var cut: TrackRide = r.track.plan_copy()
	var leads: TrackLeads = TrackLeads.new(_p, r, cut, TrackLeads.GENTLE, 2, 2, 300.0, Vector3(0.65, 1.85, 0.15), {}, 1)
	var guard: int = 0
	while not leads.step() and guard < 100:
		guard += 1
	print("    ", " | ".join(leads.trace), ": ", " ".join(leads.lead))
	var chain: int = leads.lead.find("slope_0_1:lift")
	var helix: int = -1
	for i: int in leads.lead.size():
		if leads.lead[i].begins_with("helix_large_") and leads.lead[i].contains("_down_"):
			helix = i
	assert_true(chain >= 0, "up on the chain")
	assert_true(helix > chain, "then down the helix")
	if helix < 1 or helix + 1 >= leads.lead.size():
		return
	assert_true(leads.lead[helix - 1].begins_with("bank_0_"), "banked into it")
	assert_true(leads.lead[helix + 1].ends_with("_0"), "and level out of it")
	assert_eq(cut.segments.size(), r.track.segments.size(), "the copy given is left as it was")


## From open ground Gentle goes on before it heads home: a longer ride than
## Simple's, with a hill in it, that passes, suits about as many guests and
## is more exciting, no rougher. Built, the real test says what the guess said.
func test_gentle_goes_on_calmly_and_beats_simple() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var simple: TrackFinisher = _finish(r, SIMPLE)
	var gentle: TrackFinisher = _finish(r, GENTLE)
	assert_false(simple.route.is_empty(), "a simple way: " + simple.why)
	assert_false(gentle.plain, "a gentle finish")
	assert_true(bool(gentle.guess.get("passes", false)), "it passes: %s" % gentle.guess)
	assert_true(int(gentle.guess["suits"]) >= int(simple.guess["suits"]) - TrackFinisher.GENTLE_SUITS_SPARE, "suits about as many: %s, Simple %s" % [gentle.guess, simple.guess])
	assert_true(int(gentle.guess["suits"]) > 0 or int(simple.guess["suits"]) <= 0, "some guests")
	assert_true(int(gentle.guess["excitement"]) > int(simple.guess["excitement"]), "more exciting: %s, Simple %s" % [gentle.guess, simple.guess])
	assert_true(TrackFinisher.roughness(gentle.forces) <= maxf(0.0, TrackFinisher.roughness(simple.forces)) + TrackFinisher.GENTLE_ROUGH, "no rougher")
	print("    added %.0f m, Simple %.0f m" % [_length(gentle.route), _length(simple.route)])
	assert_true(_length(gentle.route) > _length(simple.route), "a longer ride")
	var hill: bool = false
	for item: String in gentle.route:
		hill = hill or item.begins_with("slope_0_1")
	assert_true(hill, "with a hill")
	var cmd: Dictionary = gentle.command()
	assert_true(_p.check(cmd).ok, "the park takes it: " + _p.check(cmd).error)
	assert_true(_p.execute(cmd).ok, "built")
	assert_true(r.track.is_circuit_complete(), "closed")
	Fx.run_test(_p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	assert_eq(gentle.guess, _real(r, gentle.route.size()), "the guess is the test")


## The same Gentle finish however the work is sliced.
func test_gentle_is_the_same_however_it_is_sliced() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var whole: TrackFinisher = _finish(r, GENTLE, 1)
	for budget: int in [TrackFinisher.STEP, 37]:
		var f: TrackFinisher = TrackFinisher.new(_p, r.id, GENTLE, 1)
		var steps: int = 0
		while not f.step(budget) and steps < 10000000:
			steps += 1
		assert_eq(f.route, whole.route, "the route, %d a step" % budget)
		assert_eq(f.plain, whole.plain, "plain or not, %d a step" % budget)
		assert_eq(f.guess, whole.guess, "the guess, %d a step" % budget)
		assert_eq(f.nodes, whole.nodes, "the work, %d a step" % budget)
		assert_eq(f.trace, whole.trace, "every part, %d a step" % budget)
		assert_true(steps > 1, "sliced")


## "Another one": each of the first variants is a gentle finish of its own
## (the fourth turns the other way first from the first), and the same
## variant again is the same ride.
func test_gentle_variants_are_different_rides() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var routes: Array[PackedStringArray] = []
	for which: int in 4:
		var f: TrackFinisher = _finish(r, GENTLE, which)
		assert_false(f.plain, "variant %d is gentle" % which)
		assert_true(bool(f.guess.get("passes", false)), "variant %d passes" % which)
		for other: PackedStringArray in routes:
			assert_ne(f.route, other, "variant %d is a ride of its own" % which)
		routes.append(f.route)
	assert_eq(_finish(r, GENTLE, 2).route, routes[2], "the same variant again")


## With no room to go on (the park's land is only what the track and
## Simple's way home stand on), Gentle's finish is Simple's, and says so.
func test_gentle_with_no_room_is_simple_and_says_so() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var first: TrackFinisher = _finish(r, SIMPLE)
	assert_false(first.route.is_empty(), "a simple way")
	var tiles: Array[Vector2i] = []
	var segs: Array[TrackSegment] = TrackBuilder.preview_finish(_p, first.command())
	segs.append_array(r.track.segments)
	for seg: TrackSegment in segs:
		for box: Array in seg.boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not tiles.has(tile):
				tiles.append(tile)
	_p.world.set_owned_rect(Rect2i(0, 0, 64, 64), false)
	for tile: Vector2i in tiles:
		_p.world.set_owned_rect(Rect2i(tile, Vector2i.ONE), true)
	var simple: TrackFinisher = _finish(r, SIMPLE)
	var gentle: TrackFinisher = _finish(r, GENTLE)
	assert_false(simple.route.is_empty(), "still a simple way")
	assert_true(gentle.plain, "no room for a gentle finish")
	assert_eq(gentle.route, simple.route, "Simple's way")
	assert_eq(gentle.guess, simple.guess, "and what its test said")
	assert_false(simple.plain, "Simple is never plain")


## A path runs across the land three tiles past the open end: no piece Gentle
## goes on with passes over it at any height, and the way home passes over
## it high up if at all.
func test_gentle_keeps_off_the_paths() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	for y: int in range(14, 47):
		_p.world.add_path(Vector2i(33, y), 0, -1, PathNode.KIND_PATH, "paved")
	var f: TrackFinisher = _finish(r, GENTLE)
	assert_false(f.route.is_empty(), "a finish: " + f.why)
	var ghost: Array[TrackSegment] = TrackBuilder.preview_finish(_p, f.command())
	for i: int in ghost.size():
		for box: Array in ghost[i].boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			var on_path: bool = not _p.world.paths.ids_at(tile).is_empty()
			if i < f._lead.size():
				assert_false(on_path, "piece %d of the lead off the path at %s" % [i, tile])
			else:
				assert_false(on_path and int(box[2]) < 4, "piece %d of the way home not low over the path at %s" % [i, tile])


## Money: a park that can not pay for the first gentle finish gets another
## gentle one it can pay for, or when there is none, the cheapest gentle one
## all the same; with no cash at all, a gentle one is shown and the park
## says it costs too much.
func test_gentle_keeps_within_the_cash() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var rich: TrackFinisher = _finish(r, GENTLE)
	assert_false(rich.plain, "a gentle finish")
	var price: int = _price(rich)
	assert_true(price > 0, "it costs something: %d" % price)
	_p.finance.cash = price - 1
	var poor: TrackFinisher = _finish(r, GENTLE)
	assert_false(poor.plain, "still gentle")
	var paid: CommandResult = _p.check(poor.command())
	print("    with $%d: %s" % [(price - 1) / 100, "a cheaper one, $%d" % ((paid.cost - paid.refund) / 100) if paid.ok else paid.error])
	if paid.ok:
		assert_true(paid.cost - paid.refund < price, "a cheaper one")
		assert_ne(poor.route, rich.route, "another one")
	else:
		assert_eq(paid.error, "no_cash", "else one the park can not pay for")
	_p.finance.cash = 0
	var none: TrackFinisher = _finish(r, GENTLE)
	assert_false(none.plain, "gentle even so")
	assert_eq(_p.check(none.command()).error, "no_cash", "too dear for the park")


## "Another one" never shows a ride again: with the first gentle finish's key
## in shown, the same variant gives another ride or says there is no more.
func test_a_finish_already_shown_is_skipped() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var first: TrackFinisher = _finish(r, GENTLE)
	var key: String = first.finish_key()
	assert_ne(key, "", "a key for the finish")
	assert_eq(key, TrackFinisher.key_of(first.take_off, first.route), "the key of its pieces")
	var again: TrackFinisher = TrackFinisher.new(_p, r.id, GENTLE)
	again.shown = [key]
	var guard: int = 0
	while not again.step(1000000) and guard < 10000000:
		guard += 1
	print("    again: %s, %d pieces, %s" % ["no more" if again.no_more else "another", again.route.size(), " | ".join(again.trace)])
	assert_ne(again.finish_key(), key, "never the same ride")
	assert_true(again.no_more or not again.route.is_empty(), "another one, or no more")


## When the one finish there is was shown (Simple's, or Gentle's plain one
## where there is no room), there is no more: no route, no command.
func test_with_every_finish_shown_there_is_no_more() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var simple: TrackFinisher = _finish(r, SIMPLE)
	assert_false(simple.no_more, "the first time there is one")
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, SIMPLE)
	f.shown = [simple.finish_key()]
	var guard: int = 0
	while not f.step(1000000) and guard < 10000000:
		guard += 1
	assert_true(f.done, "done")
	assert_true(f.no_more, "no more")
	assert_true(f.route.is_empty(), "no route")
	assert_true(f.command().is_empty(), "no command")
	assert_eq(f.why, "no_more", "and why")
	assert_eq(f.finish_key(), "", "no key")
	# Gentle with no room is Simple's, plain; shown, there is no more.
	var g: TrackFinisher = TrackFinisher.new(_p, r.id, GENTLE)
	g._style_mode = true
	g._simple = _kept(["curve_small_r"], 0)
	g.shown = [TrackFinisher.key_of(0, PackedStringArray(["curve_small_r"]))]
	g._style_end()
	assert_true(g.done and g.no_more and not g.plain, "a plain one shown: no more")


## "Another one" on tight land (R11-M1): the park's land is only what the
## track, Simple's way home and the first gentle finish stand on. Each
## Another one is a gentle finish not shown before, as the tool asks for it
## (shown grows by each finish_key(), the variant goes on from the one
## shown, Simple's key never goes in), until there is no more. Never
## Simple's, never plain: plain is for the first search of a style only.
func test_another_one_on_tight_land_ends_with_no_more_never_plain() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var simple: TrackFinisher = _finish(r, SIMPLE)
	var first: TrackFinisher = _finish(r, GENTLE)
	assert_false(first.plain, "a gentle finish on open land")
	var tiles: Array[Vector2i] = []
	var segs: Array[TrackSegment] = r.track.segments.duplicate()
	segs.append_array(TrackBuilder.preview_finish(_p, simple.command()))
	segs.append_array(TrackBuilder.preview_finish(_p, first.command()))
	for seg: TrackSegment in segs:
		for box: Array in seg.boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not tiles.has(tile):
				tiles.append(tile)
	_p.world.set_owned_rect(Rect2i(0, 0, 64, 64), false)
	for tile: Vector2i in tiles:
		_p.world.set_owned_rect(Rect2i(tile, Vector2i.ONE), true)
	var shown: Array = []
	var variant: int = 0
	var ended: bool = false
	for round: int in 8:
		var f: TrackFinisher = TrackFinisher.new(_p, r.id, GENTLE, variant)
		f.shown = shown.duplicate()
		var guard: int = 0
		while not f.step(1000000) and guard < 10000000:
			guard += 1
		print("    round %d, variant %d: plain %s, no more %s, %d pieces" % [round, variant, f.plain, f.no_more, f.route.size()])
		assert_false(f.plain, "round %d: never plain" % round)
		if f.no_more:
			assert_true(f.route.is_empty(), "no route")
			assert_eq(f.why, "no_more", "and why")
			assert_true(round > 0, "the first one was there")
			ended = true
			break
		assert_false(f.route.is_empty(), "round %d: a gentle finish" % round)
		assert_false(shown.has(f.finish_key()), "round %d: not one shown before" % round)
		shown.append(f.finish_key())
		variant = f.variant + 1
	assert_true(ended, "the list ends with no more")
	# By hand: one gentle finish shown and none left of the style is no
	# more, not Simple's.
	var g: TrackFinisher = TrackFinisher.new(_p, r.id, GENTLE)
	g._style_mode = true
	g._simple = _kept(["curve_small_r"], 0)
	g.shown = [TrackFinisher.key_of(0, PackedStringArray(["straight", "curve_small_r"]))]
	g._style_end()
	assert_true(g.done and g.no_more and not g.plain, "one shown, none left: no more")
	assert_true(g.route.is_empty(), "and no route")


## Of the gentle finishes kept aside for the money (none the park could pay
## for), the cheapest is the one shown, not plain.
func test_the_cheapest_of_those_too_dear_is_shown() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, GENTLE)
	f._style_mode = true
	f._simple = _kept(["curve_small_r"], 0)
	f._dear = [_kept(["straight", "straight", "straight"], 900), _kept(["straight"], 300), _kept(["straight", "straight"], 500)]
	f._style_end()
	f.step()
	assert_true(f.done, "done")
	assert_false(f.plain, "one of the style")
	assert_eq(f.route, PackedStringArray(["straight"]), "the cheapest")


## With no finish of the style at all, the finish is Simple's, plain.
func test_with_none_of_the_style_simple_is_plain() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, GENTLE)
	f._style_mode = true
	f._simple = _kept(["curve_small_r"], 0)
	f._style_end()
	f.step()
	assert_true(f.done, "done")
	assert_true(f.plain, "plain")
	assert_eq(f.route, PackedStringArray(["curve_small_r"]), "Simple's way")
	assert_eq(f.guess, f._simple["said"] as Dictionary, "and what its test said")


## A finish as the finisher keeps one (TrackFinisher._snapshot), with way and
## a price.
static func _kept(way: Array, price: int) -> Dictionary:
	return {"k": 0, "way": PackedStringArray(way), "chain": PackedInt32Array(), "launch": 0, "trims": PackedInt32Array(), "tenths": PackedInt32Array(),
		"lead": PackedStringArray(), "forces": {}, "price": price,
		"said": {"passes": true, "excitement": 100 + price, "intensity": 100, "nausea": 100, "suits": 50, "pieces": way.size()}}


# Wild ------------------------------------------------------------------------

## True when a way looks wild by the rule the lead gave, written out again
## here: an element or the camelback, a launch, a drop of WILD_DROP m or
## more, or airtime on the added part by its test.
static func _wild_in(way: PackedStringArray, forces: Dictionary) -> bool:
	if not forces.is_empty() and (forces["added"] as Vector3).z < TrackLap.AIR_G:
		return true
	var down: float = 0.0
	for item: String in way:
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p == null:
			continue
		if item.ends_with(":launch") or TrackFinisher.WILD_ELEMENTS.has(p.element) or p.id == "camelback":
			return true
		down = down - float(p.rise) if p.rise < 0 else 0.0
		if down >= TrackFinisher.WILD_DROP:
			return true
	return false


## From open ground Wild goes on before it heads home. Simple's finish here
## is 14 calm pieces (E 0.35, I 0.24), far below the top, so Wild must be
## more exciting by 0.25 or 4% of Simple's excitement, whichever is less,
## and 0.05 at least (4% of 0.35 is 0.014: 0.05 here), no more than 0.20
## less intense, suit some guests, keep its own part within the warning
## limits (1.4 g sideways, 4.5 g up, -1.0 g down), have something wild in
## it, and add 60 pieces at most in one batch. Built, the real test says
## what the guess said.
func test_wild_goes_on_wildly_and_beats_simple() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var simple: TrackFinisher = _finish(r, SIMPLE)
	var wild: TrackFinisher = _finish(r, WILD)
	assert_false(simple.route.is_empty(), "a simple way: " + simple.why)
	assert_false(wild.plain, "a wild finish")
	assert_true(bool(wild.guess.get("passes", false)), "it passes: %s" % wild.guess)
	var e: int = int(wild.guess["excitement"])
	var i: int = int(wild.guess["intensity"])
	var se: int = int(simple.guess["excitement"])
	assert_true(e >= se + TrackFinisher.wild_more(se), "more exciting by wild_more (%d): %s, Simple %s" % [TrackFinisher.wild_more(se), wild.guess, simple.guess])
	assert_true(i >= int(simple.guess["intensity"]) - TrackFinisher.WILD_SAME, "about as intense at least: %s, Simple %s" % [wild.guess, simple.guess])
	assert_true(i < TrackFinisher.WILD_TOP, "not too intense for every guest")
	assert_true(int(wild.guess["suits"]) >= TrackFinisher.WILD_SUITS, "a quarter of the guests at least: %s" % wild.guess)
	var a: Vector3 = wild.forces["added"]
	assert_true(a.x <= TrackRatings.G_LAT_LIMIT and a.y <= TrackRatings.G_UP_LIMIT and a.z >= TrackRatings.G_DOWN_LIMIT, "within the warning limits: %s" % a)
	assert_true(_wild_in(wild.route, wild.forces), "something wild in it")
	assert_true(wild.route.size() <= TrackFinisher.ADDED_MOST, "60 pieces at most: %d" % wild.route.size())
	var cmd: Dictionary = wild.command()
	assert_false(cmd.is_empty(), "one command")
	assert_true((cmd.get("commands", []) as Array).size() <= TrackArea.MAX_BATCH, "in one batch")
	assert_true(_p.check(cmd).ok, "the park takes it: " + _p.check(cmd).error)
	assert_true(_p.execute(cmd).ok, "built")
	assert_true(r.track.is_circuit_complete(), "closed")
	Fx.run_test(_p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	assert_eq(wild.guess, _real(r, wild.route.size()), "the guess is the test")


## The same Wild finish however the work is sliced, the node budget
## included: the search stops at the same place.
func test_wild_is_the_same_however_it_is_sliced() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var whole: TrackFinisher = _finish(r, WILD, 1)
	for budget: int in [TrackFinisher.STEP, 37]:
		var f: TrackFinisher = TrackFinisher.new(_p, r.id, WILD, 1)
		var steps: int = 0
		while not f.step(budget) and steps < 10000000:
			steps += 1
		assert_eq(f.route, whole.route, "the route, %d a step" % budget)
		assert_eq(f.plain, whole.plain, "plain or not, %d a step" % budget)
		assert_eq(f.guess, whole.guess, "the guess, %d a step" % budget)
		assert_eq(f.nodes, whole.nodes, "the work, %d a step" % budget)
		assert_eq(f.out_of_nodes, whole.out_of_nodes, "out of nodes or not, %d a step" % budget)
		assert_eq(f.trace, whole.trace, "every part, %d a step" % budget)
		assert_true(steps > 1, "sliced")


## "Another one": the first three variants are each a wild finish of their
## own, and the same variant again is the same ride.
func test_wild_variants_are_different_rides() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var routes: Array[PackedStringArray] = []
	for which: int in 3:
		var f: TrackFinisher = _finish(r, WILD, which)
		assert_false(f.plain, "variant %d is wild" % which)
		assert_true(bool(f.guess.get("passes", false)), "variant %d passes" % which)
		for other: PackedStringArray in routes:
			assert_ne(f.route, other, "variant %d is a ride of its own" % which)
		routes.append(f.route)
	assert_eq(_finish(r, WILD, 2).route, routes[2], "the same variant again")


## With no room to go on, Wild's finish is Simple's, and says so.
func test_wild_with_no_room_is_simple_and_says_so() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var first: TrackFinisher = _finish(r, SIMPLE)
	assert_false(first.route.is_empty(), "a simple way")
	var tiles: Array[Vector2i] = []
	var segs: Array[TrackSegment] = TrackBuilder.preview_finish(_p, first.command())
	segs.append_array(r.track.segments)
	for seg: TrackSegment in segs:
		for box: Array in seg.boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not tiles.has(tile):
				tiles.append(tile)
	_p.world.set_owned_rect(Rect2i(0, 0, 64, 64), false)
	for tile: Vector2i in tiles:
		_p.world.set_owned_rect(Rect2i(tile, Vector2i.ONE), true)
	var simple: TrackFinisher = _finish(r, SIMPLE)
	var wild: TrackFinisher = _finish(r, WILD)
	assert_true(wild.plain, "no room for a wild finish")
	assert_eq(wild.route, simple.route, "Simple's way")
	assert_eq(wild.guess, simple.guess, "and what its test said")


## A path runs across the land three tiles past the open end: no piece Wild
## goes on with passes over it at any height, and the way home passes over
## it high up if at all.
func test_wild_keeps_off_the_paths() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	for y: int in range(14, 47):
		_p.world.add_path(Vector2i(33, y), 0, -1, PathNode.KIND_PATH, "paved")
	var f: TrackFinisher = _finish(r, WILD)
	assert_false(f.route.is_empty(), "a finish: " + f.why)
	var ghost: Array[TrackSegment] = TrackBuilder.preview_finish(_p, f.command())
	for i: int in ghost.size():
		for box: Array in ghost[i].boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			var on_path: bool = not _p.world.paths.ids_at(tile).is_empty()
			if i < f._lead.size():
				assert_false(on_path, "piece %d of the lead off the path at %s" % [i, tile])
			else:
				assert_false(on_path and int(box[2]) < 4, "piece %d of the way home not low over the path at %s" % [i, tile])


## Money: a park that can not pay for the first wild finish gets another
## wild one it can pay for, or the cheapest wild one all the same; with no
## cash at all, a wild one is shown and the park says it costs too much.
func test_wild_keeps_within_the_cash() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var rich: TrackFinisher = _finish(r, WILD)
	assert_false(rich.plain, "a wild finish")
	var price: int = _price(rich)
	assert_true(price > 0, "it costs something: %d" % price)
	_p.finance.cash = price - 1
	var poor: TrackFinisher = _finish(r, WILD)
	assert_false(poor.plain, "still wild")
	var paid: CommandResult = _p.check(poor.command())
	if paid.ok:
		assert_true(paid.cost - paid.refund < price, "a cheaper one")
	else:
		assert_eq(paid.error, "no_cash", "else one the park can not pay for")
	_p.finance.cash = 0
	var none: TrackFinisher = _finish(r, WILD)
	assert_false(none.plain, "wild even so")
	assert_eq(_p.check(none.command()).error, "no_cash", "too dear for the park")


## A Wild lead on open land (plan 0: a climb, a drop, then the rest), laid
## to its end.
func _wild_lead(r: Ride) -> TrackLeads:
	var leads: TrackLeads = TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.WILD, 0, 5, 300.0, TrackFinisher.WILD_LIM, {}, 1)
	var guard: int = 0
	while not leads.step() and guard < 100:
		guard += 1
	print("    ", " | ".join(leads.trace), ": ", " ".join(leads.lead))
	return leads


## A loop by the guess of speed at each height: a train at 10 m/s does not
## get over the top of the large loop (far past every limit, 99 g), and the
## fastest speed the lead would trim to for it keeps riders within the Wild
## limits, the top of the loop down to -1.0 g.
func test_a_wild_loop_is_taken_only_where_the_train_gets_over_it() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.WILD, 0, 5, 300.0, TrackFinisher.WILD_LIM, {}, 1)
	var loop: TrackPiece = TrackCatalog.piece("loop_large_r")
	assert_not_null(loop, "the large loop")
	if loop == null:
		return
	var slow: Vector3 = leads._felt_of(loop, Vector4(100.0, 0.0, 0.0, 0.0), Vector4.ZERO)
	assert_eq(slow, Vector3(99.0, 99.0, -99.0), "too slow for the top")
	# As if the train came at 25 m/s: the speed the trim sets.
	leads._states[leads._states.size() - 1] = Vector4(625.0, 0.0, 0.0, 0.0)
	var u: float = leads._element_speed(loop)
	print("    the large loop at %.1f m/s at most" % u)
	assert_true(u > 0.0 and u < 25.0, "a speed below 25 m/s: %.1f" % u)
	var felt: Vector3 = leads._felt_of(loop, Vector4(u * u, 0.0, 0.0, 0.0), Vector4.ZERO)
	var lim: Vector3 = TrackFinisher.WILD_LIM
	assert_true(felt.x <= lim.x and felt.y <= lim.y and felt.z >= TrackRatings.G_DOWN_LIMIT - 0.01, "within the limits there: %s" % felt)


## A Wild lead that ends fast ends with trim brakes set to 7.5 m/s, as many
## as bring the train down to about that by the guess, ten at most, and
## fewer only where more do not fit or leave its end walled (no way home
## starts there). By hand, here: the train comes off the airtime hill at
## about 20.5 m/s, so v^2 = 420, and 7.5 m/s is 56, so 364 must go. A trim is
## one 4 m tile at 5 m/s^2: 2 x 5 x 4 = 40 off v^2. The train (6 cars of
## 2.5 m, 15 m) is still on the last one for half its length: 5 x 15 = 75
## more. That wants (364 - 75) / 40 = 7.2, so 8 trims. Here 8 down to 5 do
## not fit (in the way), and with 4 the end is walled: 3. They take
## 120 + 75 = 195: v^2 = 420 - 195 = 225, about 15.0 m/s. Friction and drag
## on the straights take a little more, never less.
func test_a_wild_lead_ends_with_trims_for_the_way_home() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = _wild_lead(r)
	assert_false(leads.lead.is_empty(), "a lead")
	var trim: String = "straight:brake:%d" % roundi(TrackLeads.HOME_FAST * 10.0)
	var trims: int = 0
	for i: int in range(leads.lead.size() - 1, -1, -1):
		if leads.lead[i] != trim:
			break
		trims += 1
	var before: float = leads.speeds[leads.lead.size() - trims] if trims > 0 else leads._speed()
	var length: float = r.track.train_length()
	print("    %d trims from %.1f m/s, then %.1f m/s, a train of %.1f m" % [trims, before, leads._speed(), length])
	assert_true(before > TrackLeads.HOME_FAST, "fast off the drop: %.1f" % before)
	var half: float = TrackRide.BRAKE_DECEL * length
	var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
	var want: int = clampi(ceili((before * before - TrackLeads.HOME_FAST * TrackLeads.HOME_FAST - half) / per), 1, TrackLeads.HOME_BRAKES)
	if trims >= want:
		assert_eq(trims, want, "trims by hand")
	var after: float = sqrt(maxf(0.0, before * before - per * float(trims) - half))
	assert_true(leads._speed() <= after + 0.1 and leads._speed() >= after - 1.0, "%.1f m/s after them, by hand %.1f" % [leads._speed(), after])
	if trims < want:
		leads._pop(trims)
		var ids: Array = []
		for k: int in want:
			ids.append(trim)
		var walled: String = leads._walled() if leads._put(ids) else leads._why
		print("    with %d trims: %s" % [want, walled])
		assert_ne(walled, "", "fewer than by hand only where more leave the end walled: %d trims, %d by hand" % [trims, want])


## A finish of style and variant which run to its end in steps of STEP
## nodes, with base handed over and a budget of the style's own nodes.
func _run_with(r: Ride, style: int, which: int, base: Dictionary, budget: int, shown: Array = []) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, style, which)
	f.base = base
	f.node_budget = budget
	f.shown = shown
	var guard: int = 0
	while not f.step() and guard < 10000000:
		guard += 1
	return f


## The same finish with Simple's handed over (base) as without it: the
## route, what its test said, plain, no_more, out of nodes, and the style's
## own nodes, for Gentle and Wild, with the budget as it is and a small one,
## and for "Another one" with the base the first finisher hands on. With the
## base the search of the style starts in the first step and counts only
## its own nodes.
func test_a_handed_over_simple_finish_gives_the_same_finish() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var simple: TrackFinisher = _finish(r, SIMPLE)
	var base: Dictionary = simple.base_out()
	assert_false(base.is_empty(), "Simple's finish to hand over")
	for style: int in [GENTLE, WILD]:
		for budget: int in [TrackFinisher.new(_p, r.id, style).node_budget, 6000]:
			var again: TrackFinisher = _run_with(r, style, 0, {}, budget)
			var handed: TrackFinisher = _run_with(r, style, 0, base, budget)
			var what: String = "style %d, budget %d" % [style, budget]
			assert_true(handed.trace.has("Simple's finish handed over"), "handed over: " + what)
			assert_eq(handed.route, again.route, "the same route: " + what)
			assert_eq(handed.guess, again.guess, "the same test: " + what)
			assert_eq(handed.plain, again.plain, "plain the same: " + what)
			assert_eq(handed.out_of_nodes, again.out_of_nodes, "out of nodes the same: " + what)
			assert_eq(handed.nodes, again.nodes - again._nodes_from, "the style's own nodes: " + what)
			# Past the budget only by the step it ran out in, and taking and pricing
			# the best so far.
			assert_true(handed.nodes <= budget + 1000, "within the budget: %s, %d" % [what, handed.nodes])
		# Another one, with the base the first finisher hands on.
		var first: TrackFinisher = _run_with(r, style, 0, base, TrackFinisher.new(_p, r.id, style).node_budget)
		var shown: Array = [first.finish_key()]
		var next_again: TrackFinisher = _run_with(r, style, 1, {}, first.node_budget, shown)
		var next_handed: TrackFinisher = _run_with(r, style, 1, first.base_out(), first.node_budget, shown)
		assert_eq(next_handed.route, next_again.route, "another one the same: style %d" % style)
		assert_eq(next_handed.no_more, next_again.no_more, "no more the same: style %d" % style)


## A base made for the track as it was is not used once the track changed:
## the finisher looks for Simple's finish again, says so, and finishes as it
## would with no base. A Simple finisher never uses one.
func test_a_base_for_another_track_is_not_used() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var base: Dictionary = _finish(r, SIMPLE).base_out()
	Fx.layout_more(_p, r, ["straight"])
	var f: TrackFinisher = _run_with(r, WILD, 0, base, TrackFinisher.new(_p, r.id, WILD).node_budget)
	assert_true(f.trace.has("the base is not for this track as it is: Simple's again"), "not used: %s" % f.trace.slice(0, 2))
	var again: TrackFinisher = _run_with(r, WILD, 0, {}, f.node_budget)
	assert_eq(f.route, again.route, "the same as with none")
	var simple: TrackFinisher = _run_with(r, SIMPLE, 0, _finish(r, SIMPLE).base_out(), 1000000)
	assert_false(simple.trace.has("Simple's finish handed over"), "a Simple finisher looks for itself")


## A finisher of style with Simple's finish kept as said (and its forces
## suits_own), the way built and the lead set to way.
func _judge(style: int, said: Dictionary, suits_own: int, way: Array) -> TrackFinisher:
	var r: Ride = _open()
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, style)
	f._style_mode = true
	f._simple = _kept(["curve_small_r"], 0)
	f._simple["said"] = said
	f._simple["forces"] = {"own": Vector3(0.0, 1.0, 1.0), "added": Vector3(0.0, 1.0, 1.0), "suits_own": suits_own, "suits": int(said["suits"])}
	f._way = PackedStringArray(way)
	f._lead = PackedStringArray(way)
	return f


static func _said(e: int, i: int, suits: int) -> Dictionary:
	return {"passes": true, "excitement": e, "intensity": i, "nausea": 100, "suits": suits, "pieces": 10}


## Forces of the added part, calm and with no airtime.
const CALM: Dictionary = {"own": Vector3(0.0, 1.0, 1.0), "added": Vector3(0.5, 2.0, 0.5), "suits_own": 90, "suits": 90}


## Wild's rule, case by case. Simple's here is E 3.00, I 3.00, so Wild needs
## E 3.12 at least (wild_more: 4% of 3.00 is 0.12, less than 0.25) and I
## 2.80 at least, under 9.90; near the top (I 9.50) the same, I 9.30 to
## 9.89; past it (I 10.00, a rough ride) any intensity, its own pieces
## within the warning limits (the next test).
func test_wild_s_rule_for_excitement_and_intensity() -> void:
	var f: TrackFinisher = _judge(WILD, _said(300, 300, 90), 90, ["inline_roll_l"])
	assert_ne(f._style_fault(_said(311, 300, 80), CALM), "", "0.11 more exciting is not enough")
	assert_eq(f._style_fault(_said(312, 300, 80), CALM), "", "0.12 more is")
	assert_eq(f._style_fault(_said(325, 280, 80), CALM), "", "0.20 less intense will do")
	assert_ne(f._style_fault(_said(325, 279, 80), CALM), "", "0.21 less intense will not")
	assert_eq(f._style_fault(_said(400, 989, 80), CALM), "", "more intense, under 9.90")
	assert_ne(f._style_fault(_said(400, 990, 80), CALM), "", "9.90 is too intense")
	f._simple["said"] = _said(300, 950, 40)
	assert_eq(f._style_fault(_said(325, 930, 30), CALM), "", "near the top: about as intense")
	assert_ne(f._style_fault(_said(325, 929, 30), CALM), "", "near the top: not much calmer")
	assert_ne(f._style_fault(_said(325, 990, 30), CALM), "", "9.90 is too intense still")
	f._simple["said"] = _said(300, 1000, 0)
	f._simple["forces"]["suits_own"] = 0
	assert_eq(f._style_fault(_said(325, 1000, 0), CALM), "", "past the top: as intense as Simple's")
	assert_eq(f._style_fault(_said(325, 900, 0), CALM), "", "past the top: calmer will do")
	assert_eq(f._style_fault(_said(325, 1500, 0), CALM), "", "past the top: more intense too")
	assert_ne(f._style_fault(_said(311, 1000, 0), CALM), "", "past the top: more exciting still")


## A wild finish suits some guests where Simple's does, a quarter at least
## where the player's part alone would, stays within the warning limits,
## and has something wild in what the finish itself adds before it heads
## home (the lead): an element, a launch, the camelback, a drop of 10 m or
## more, or airtime. The same in the player's part or on the way home does
## not count.
func test_wild_s_rule_for_guests_limits_and_looks() -> void:
	var f: TrackFinisher = _judge(WILD, _said(300, 300, 90), 90, ["inline_roll_l"])
	assert_ne(f._style_fault(_said(400, 400, 0), CALM), "", "no guest at all")
	assert_ne(f._style_fault(_said(400, 400, 24), CALM), "", "under a quarter of the guests")
	assert_eq(f._style_fault(_said(400, 400, 25), CALM), "", "a quarter")
	var rough: Dictionary = CALM.duplicate()
	rough["added"] = Vector3(1.41, 2.0, 0.5)
	assert_ne(f._style_fault(_said(400, 400, 80), rough), "", "past the warning limit sideways")
	rough["added"] = Vector3(0.5, 4.51, 0.5)
	assert_ne(f._style_fault(_said(400, 400, 80), rough), "", "past it up")
	rough["added"] = Vector3(0.5, 2.0, -1.01)
	assert_ne(f._style_fault(_said(400, 400, 80), rough), "", "past it down")
	f._lead = PackedStringArray(["straight", "curve_small_l", "straight"])
	assert_ne(f._style_fault(_said(400, 400, 80), CALM), "", "nothing wild in it")
	# A drop of 10 m: 2 + 8 m down on plain slopes, then out of it.
	var drop: PackedStringArray = PackedStringArray(["slope_0_m1", "slope_m1_m2", "slope_m2_m1", "slope_m1_0"])
	f._lead = drop
	assert_eq(f._style_fault(_said(400, 400, 80), CALM), "", "a big drop is wild")
	f._lead = PackedStringArray(["straight:launch", "straight"])
	assert_eq(f._style_fault(_said(400, 400, 80), CALM), "", "a launch is wild")
	# The same drop and a loop on the way home, after a calm lead: not wild.
	f._lead = PackedStringArray(["straight", "curve_small_l"])
	f._way = PackedStringArray(f._lead + drop + PackedStringArray(["inline_roll_l"]))
	assert_ne(f._style_fault(_said(400, 400, 80), CALM), "", "the way home's drop and roll do not count")
	# Airtime counts where the lead has it (part_forces "lead"), not where
	# only the rest of the added part does.
	var air: Dictionary = CALM.duplicate()
	air["added"] = Vector3(0.5, 2.0, 0.1)
	assert_ne(f._style_fault(_said(400, 400, 80), air), "", "airtime on the way home only")
	air["lead"] = Vector3(0.5, 2.0, 0.1)
	assert_eq(f._style_fault(_said(400, 400, 80), air), "", "airtime in the lead is wild")


## A wild candidate is not tested where its guess already shows it can not
## be what Wild promises: nothing wild in its lead and riders never lighter
## than AIR_SKIP (0.5 g) on it by the guess, so no airtime either (the test
## counts airtime under 0.2 g: 0.3 g to spare); or a way home past the
## warning limits (1.4 g sideways, 4.5 g up, -1.0 g down) by ROUGH_SKIP
## (1.5 g) or more by the closer's walk. On the sample of 55 beginner
## coasters, of the 21 rough ways home tested, the one that became a wild
## finish was 1.1 g past; every one 2.3 g past or more failed.
func test_a_wild_candidate_is_not_tested_where_the_guess_rules_it_out() -> void:
	var f: TrackFinisher = _judge(WILD, _said(300, 300, 90), 90, ["straight", "curve_small_l"])
	f._closer.how = "calm"
	f._lead_low = 0.6
	assert_eq(f._wild_skip(), "nothing wild in the lead", "calm, and never light")
	f._lead_low = 0.4
	assert_eq(f._wild_skip(), "", "light enough for airtime: tested")
	f._lead = PackedStringArray(["straight", "inline_roll_l", "straight"])
	f._lead_low = 0.6
	assert_eq(f._wild_skip(), "", "a roll: tested")
	f._closer.how = "rough"
	f._closer.judged = {"ok": true, "g_lat": 1.4 + 1.6, "g_vert": 3.0, "g_vert_min": 0.2}
	assert_ne(f._wild_skip(), "", "1.6 g past sideways: not tested")
	f._closer.judged = {"ok": true, "g_lat": 1.4 + 1.4, "g_vert": 3.0, "g_vert_min": 0.2}
	assert_eq(f._wild_skip(), "", "1.4 g past: tested, the finish may calm it")
	f._closer.judged = {"ok": true, "g_lat": 1.0, "g_vert": 4.5 + 1.5, "g_vert_min": 0.2}
	assert_ne(f._wild_skip(), "", "1.5 g past up")
	f._closer.judged = {"ok": true, "g_lat": 1.0, "g_vert": 3.0, "g_vert_min": -1.0 - 1.5}
	assert_ne(f._wild_skip(), "", "1.5 g past down")
	assert_eq(TrackFinisher.new(_p, f._ride_id, WILD).node_budget, TrackFinisher.WILD_NODES, "Wild's budget")
	assert_eq(TrackFinisher.new(_p, f._ride_id, GENTLE).node_budget, TrackFinisher.GENTLE_NODES, "Gentle's budget")


## Where Simple's finish suits fewer than a quarter of guests, a wild one
## suits half of Simple's share at least, rounded up: 7% of 14%, 8% of 15%.
## From a quarter up the quarter rule stands instead (where the player's
## part alone would suit a quarter), and where Simple's suits none, none
## will do.
func test_wild_suits_half_of_a_small_share_at_least() -> void:
	var f: TrackFinisher = _judge(WILD, _said(300, 300, 14), 10, ["inline_roll_l"])
	assert_ne(f._style_fault(_said(325, 300, 6), CALM), "", "6% of 14%: too few")
	assert_eq(f._style_fault(_said(325, 300, 7), CALM), "", "7% of 14%: half")
	f._simple["said"] = _said(300, 300, 15)
	assert_ne(f._style_fault(_said(325, 300, 7), CALM), "", "7% of 15%: under half, rounded up")
	assert_eq(f._style_fault(_said(325, 300, 8), CALM), "", "8% of 15%")
	f._simple["said"] = _said(300, 300, 25)
	assert_eq(f._style_fault(_said(325, 300, 1), CALM), "", "from a quarter up this rule is not the one")
	f._simple["said"] = _said(300, 300, 0)
	assert_eq(f._style_fault(_said(325, 300, 0), CALM), "", "none of none")


## Gentle may suit 2 points fewer guests than Simple's, never 3, and never
## none where Simple's suits some.
func test_gentle_s_rule_for_guests() -> void:
	var f: TrackFinisher = _judge(GENTLE, _said(300, 300, 80), 80, ["straight"])
	var calm: Dictionary = {"own": Vector3(0.0, 1.0, 1.0), "added": Vector3(0.0, 1.0, 1.0), "suits_own": 80, "suits": 80}
	assert_eq(f._style_fault(_said(310, 300, 78), calm), "", "2 points fewer")
	assert_ne(f._style_fault(_said(310, 300, 77), calm), "", "3 points fewer")
	assert_ne(f._style_fault(_said(300, 300, 80), calm), "", "no more exciting")
	f._simple["said"] = _said(300, 300, 1)
	assert_ne(f._style_fault(_said(310, 300, 0), calm), "", "none where Simple's suits some")
	f._simple["said"] = _said(300, 300, 0)
	assert_eq(f._style_fault(_said(310, 300, 0), calm), "", "none where Simple's suits none")


## Of two wild finishes the clearly more exciting one, and of two about as
## exciting (WILD_ABOUT) the one that suits more guests.
func test_the_better_of_two_wild_finishes() -> void:
	var a: Dictionary = {"said": _said(500, 500, 40)}
	var b: Dictionary = {"said": _said(460, 450, 90)}
	assert_true(TrackFinisher._wild_better(a, b), "0.40 more exciting")
	assert_false(TrackFinisher._wild_better(b, a), "and not the other way")
	var c: Dictionary = {"said": _said(480, 450, 70)}
	assert_true(TrackFinisher._wild_better(c, {"said": _said(460, 450, 60)}), "about as exciting, suits more")
	assert_false(TrackFinisher._wild_better(c, {"said": _said(470, 450, 80)}), "about as exciting, suits fewer")


## Out of nodes with no wild finish found: Simple's, plain, and it says it
## ran out. The budget counts the style's own search only: Simple's part,
## found first or handed over (base), does not count, so a budget of 1
## stops the style's search at its first step.
func test_out_of_nodes_with_none_found_is_simple() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var simple: TrackFinisher = _finish(r, SIMPLE)
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, WILD)
	f.node_budget = 1
	var guard: int = 0
	while not f.step() and guard < 10000000:
		guard += 1
	assert_true(f.out_of_nodes, "out of nodes")
	assert_true(f.plain, "plain")
	assert_eq(f.route, simple.route, "Simple's way")
	assert_eq(f.guess, simple.guess, "and what its test said")
	# Another one out of nodes with none found: no more, not Simple's.
	var again: TrackFinisher = TrackFinisher.new(_p, r.id, WILD, 1)
	again.shown = ["0.1.00000000"]
	again.node_budget = 1
	guard = 0
	while not again.step() and guard < 10000000:
		guard += 1
	assert_true(again.out_of_nodes, "out of nodes again")
	assert_true(again.no_more and not again.plain, "no more, not plain")
	assert_true(again.route.is_empty(), "and no route")


## Out of nodes with a wild finish kept: that one, not plain.
func test_out_of_nodes_takes_the_best_so_far() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, WILD)
	f._style_mode = true
	f._simple = _kept(["curve_small_r"], 0)
	f._pick = _kept(["straight", "straight"], 0)
	f._cands = [Vector3i(0, 5, 0), Vector3i(1, 6, 1)]
	f._cand = 0
	f._phase = TrackFinisher.Phase.LEAD
	f.node_budget = 0
	f.step()
	assert_true(f.out_of_nodes, "out of nodes")
	var guard: int = 0
	while not f.done and guard < 1000:
		f.step()
		guard += 1
	assert_false(f.plain, "not plain")
	assert_eq(f.route, PackedStringArray(["straight", "straight"]), "the best so far")


## A batch checked a few items at a time (TrackArea.check_on) says what the
## park's check says of it at once, when it passes, when the park has no
## cash for it, and when a piece is in the way. The park's check also looks
## through the map's own trees (TreeClearing) and says so in its data; a
## finish never meets one, so those say none and the rest is the same.
func test_a_batch_checked_in_slices_is_the_same() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = _finish(r, WILD)
	var cmd: Dictionary = f.command()
	assert_false(cmd.is_empty(), "a command")
	var area: TrackArea = _p.area_of("track_batch") as TrackArea
	for case: String in ["passes", "no cash", "in the way"]:
		if case == "no cash":
			_p.finance.cash = 0
		elif case == "in the way":
			_p.finance.cash = 100000000
			var ghost: Array[TrackSegment] = TrackBuilder.preview_finish(_p, cmd)
			var box: Array = ghost[ghost.size() / 2].boxes[0]
			_p.world.add_path(Vector2i(int(box[0]), int(box[1])), 0, -1, PathNode.KIND_PATH, "paved")
		var whole: CommandResult = _p.check(cmd)
		print("    %s: %s %s, cost %d, refund %d" % [case, whole.ok, whole.error, whole.cost, whole.refund])
		assert_eq(whole.ok, case == "passes", "%s: the park's check" % case)
		assert_eq(int(whole.data.get("trees", 0)), 0, "%s: no trees in the way" % case)
		var rest: Dictionary = whole.data.duplicate()
		for key: String in ["trees", "trees_refund", "clear"]:
			rest.erase(key)
		for n: int in [1, 3, 64]:
			var bc: TrackArea.BatchCheck = area.batch_check(_p, cmd)
			var guard: int = 0
			while bc.result == null and guard < 10000:
				area.check_on(_p, bc, n)
				guard += 1
			assert_not_null(bc.result, "%s, %d at a time: an answer" % [case, n])
			if bc.result == null:
				continue
			assert_eq(bc.result.ok, whole.ok, "%s, %d at a time: ok" % [case, n])
			assert_eq(bc.result.error, whole.error, "%s, %d at a time: the error" % [case, n])
			assert_eq(bc.result.cost, whole.cost, "%s, %d at a time: the cost" % [case, n])
			assert_eq(bc.result.refund, whole.refund, "%s, %d at a time: the refund" % [case, n])
			assert_eq(bc.result.data, rest, "%s, %d at a time: the rest" % [case, n])


## A base is for the park as it was when Simple's search began (review
## R13-L1). Another park object built the same way never takes it. The park
## running on with nothing built keeps it. A path laid beside the station
## since makes it not match, and Simple's is looked for again; so does a
## wall put up since, which bumps no version of the world.
func test_a_base_is_only_for_the_park_as_it_was() -> void:
	var not_for: String = "the base is not for this track as it is: Simple's again"
	var a: Ride = _open()
	var base_a: Dictionary = _finish(a, SIMPLE).base_out()
	var b: Ride = _open()
	var other: TrackFinisher = _run_with(b, WILD, 0, base_a, 1)
	assert_true(other.trace.has(not_for), "another park: %s" % [other.trace.slice(0, 2)])
	var simple: TrackFinisher = _finish(b, SIMPLE)
	for k: int in 100:
		_p.tick()
	var kept: TrackFinisher = _run_with(b, WILD, 0, simple.base_out(), 1)
	assert_true(kept.trace.has("Simple's finish handed over"), "the park ran on, nothing built: %s" % [kept.trace.slice(0, 2)])
	_p.world.add_path(Vector2i(22, 31), 0, -1, PathNode.KIND_PATH, "paved")
	var f: TrackFinisher = _run_with(b, WILD, 0, simple.base_out(), 1)
	assert_true(f.trace.has(not_for), "a path beside the station since: %s" % [f.trace.slice(0, 2)])
	var base: Dictionary = f.base_out()
	assert_false(base.is_empty(), "Simple's found again, with the path")
	_p.world.add_edge_scenery("hedge", Vector2i(40, 40), 0, 0, 0, 0, 0, false)
	var g: TrackFinisher = _run_with(b, WILD, 0, base, 1)
	assert_true(g.trace.has(not_for), "a wall put up since: %s" % [g.trace.slice(0, 2)])


## Simple's finish with a way home of MAX_BATCH - 6 straights, the chain on
## 4 of the player's climbs and trims on 3 of the player's pieces: one item
## more than one command takes (TrackArea.MAX_BATCH, 64). Two trims fit.
func _too_long_one(r: Ride) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(_p, r.id, SIMPLE)
	f._way = PackedStringArray(Fx.times("straight", TrackArea.MAX_BATCH - 6))
	f._chain = PackedInt32Array([1, 2, 3, 4])
	f._trims = PackedInt32Array([5, 6, 7])
	f._trim_tenths = PackedInt32Array([50, 50, 50])
	return f


## A finish too long for one command is never offered (review R13-L2):
## command() would be empty while the route is set. Taken as it stands, a
## passing one gives way to the next cut, its trims forgotten; a way whose
## test failed gives no way at all. 4 + 2 + 58 = 64 items fit, one more
## trim makes 65.
func test_a_finish_too_long_for_one_command_is_not_taken() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = _too_long_one(r)
	assert_true(f._too_big(), "65 items: too long")
	f._take({"passes": true, "excitement": 100, "intensity": 100, "nausea": 100, "suits": 90, "pieces": f._way.size()})
	assert_true(f.route.is_empty(), "not taken")
	assert_eq(f._k, 1, "one more piece off")
	assert_eq(f._phase, TrackFinisher.Phase.CUT, "and it looks again")
	assert_true(f._trims.is_empty(), "its trims forgotten")
	assert_true(f.trace.has("too long for one command with its chain and trims"), "and says so")
	f = _too_long_one(r)
	f._take({"passes": false, "excitement": -1, "intensity": -1, "nausea": -1, "suits": -1, "pieces": f._way.size()})
	assert_true(f.done, "a failed one too long: done")
	assert_true(f.route.is_empty(), "with no way")
	assert_true(f.command().is_empty(), "and no command")
	f = _too_long_one(r)
	f._trims.resize(2)
	f._trim_tenths.resize(2)
	assert_false(f._too_big(), "64 items: one command")


## A test that passes with the finish too long for one command (review
## R13-L2): where it is a calming trial (a third trim), the trim is taken
## back and the best so far, two trims, is taken. Where it is the first
## finish to pass at this cut, made long by a mend's chain, Simple's looks
## again with one more piece off.
func test_a_test_passed_too_long_is_taken_back_or_given_up() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var f: TrackFinisher = _too_long_one(r)
	f._best = {"way": f._way.duplicate(), "chain": f._chain.duplicate(), "launch": 0, "said": {}, "forces": {},
		"trims": PackedInt32Array([5, 6]), "tenths": PackedInt32Array([50, 50]), "lead": PackedStringArray()}
	f._trial = Vector2i(-1, 2)
	var run: TrackRide = TrackFinisher._copy(r.track)
	run.test_state = TrackRide.TestState.PASSED
	f._run = run
	f._tested()
	assert_eq(f._trims, PackedInt32Array([5, 6]), "the third trim taken back")
	assert_false(f._too_big(), "one command again")
	assert_eq(f._phase, TrackFinisher.Phase.TAKE, "and the best so far is taken")
	assert_true(f.trace.has("too long for one command with its chain and trims"), "and says so")
	f = _too_long_one(r)
	run = TrackFinisher._copy(r.track)
	run.test_state = TrackRide.TestState.PASSED
	f._run = run
	f._tested()
	assert_eq(f._k, 1, "a first finish too long: one more piece off")
	assert_eq(f._phase, TrackFinisher.Phase.CUT, "and it looks again")
	assert_true(f._trims.is_empty(), "with nothing of it kept")


## A plain finish says why (plain_why): for Wild where Simple's finish is
## already WILD_TOP intense or more and no wild finish within the warning
## limits was found, "wild_enough", else "not_found", and "" when not
## plain. Simple's is handed over (base) and the style gets 1
## node, so it finds none of its own. On the open ground Simple's is far
## from WILD_TOP; a copy of the base says it is at WILD_TOP.
func test_a_plain_finish_says_why() -> void:
	var r: Ride = _open()
	var simple: TrackFinisher = _finish(r, SIMPLE)
	assert_false(simple.plain, "Simple's: not plain")
	assert_eq(simple.plain_why, "", "and no why")
	var base: Dictionary = simple.base_out()
	var si: int = int(((base["simple"] as Dictionary)["said"] as Dictionary)["intensity"])
	assert_true(si >= 0 and si < TrackFinisher.WILD_TOP, "Simple's intensity %d" % si)
	var wild: TrackFinisher = _run_with(r, WILD, 0, base, 1)
	assert_true(wild.plain, "Wild with 1 node: plain")
	assert_eq(wild.plain_why, "not_found", "under WILD_TOP")
	var gentle: TrackFinisher = _run_with(r, GENTLE, 0, base, 1)
	assert_true(gentle.plain, "Gentle with 1 node: plain")
	assert_eq(gentle.plain_why, "not_found", "Gentle never wild enough")
	var top: Dictionary = base.duplicate(true)
	((top["simple"] as Dictionary)["said"] as Dictionary)["intensity"] = TrackFinisher.WILD_TOP
	var at_top: TrackFinisher = _run_with(r, WILD, 0, top, 1)
	assert_true(at_top.trace.has("Simple's finish handed over"), "the base taken: %s" % [at_top.trace.slice(0, 2)])
	assert_true(at_top.plain, "Wild with 1 node: plain")
	assert_eq(at_top.plain_why, "wild_enough", "at WILD_TOP")


## A Wild search none of whose leads came to a way home (the open end is
## boxed in) lays every candidate again with one more of the player's
## pieces off, once (TrackFinisher.MORE_OFF); Gentle does not. On the 220
## beginner coasters 30 were boxed in so, and 6 of them got a wild finish
## that way, 5 with the first piece off. Here the search is stopped as if
## its last candidate had come to no way home.
func test_a_boxed_in_wild_search_takes_one_more_piece_off() -> void:
	for style: int in [WILD, GENTLE]:
		var r: Ride = _open()
		assert_not_null(r, "built")
		if r == null:
			return
		var f: TrackFinisher = TrackFinisher.new(_p, r.id, style, 0)
		var guard: int = 0
		while not f._style_mode and not f.step() and guard < 1000000:
			guard += 1
		assert_true(f._style_mode, "the style's search began")
		if not f._style_mode:
			return
		var k0: int = int(f._simple["k"])
		var n: int = f._round_cands
		f._homed = false
		f._cand = f._cands.size() - 1
		f._next_candidate()
		if style == WILD:
			assert_eq(f._off_round, 1, "a round with one more off")
			assert_eq(f._cands.size(), 2 * n, "every candidate again")
			assert_eq(f._k, k0 + 1, "one more piece off")
			assert_eq(f._phase, TrackFinisher.Phase.LEAD, "laying its lead")
			assert_true(" | ".join(f.trace).contains("boxed in: 1 more of the player's pieces off"), "on the trace")
			f._cand = f._cands.size() - 1
			f._next_candidate()
		assert_eq(f._off_round, 1 if style == WILD else 0, "no more rounds: style %d" % style)
		assert_eq(f._phase, TrackFinisher.Phase.FINAL, "over: style %d" % style)
		assert_true(f.plain, "Simple's finish: style %d" % style)

