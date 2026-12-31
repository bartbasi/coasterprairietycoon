# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The built-in designs in data/designs/: two per coaster type, a typical
## one that fits a normal park and an ambitious one for later. Each is
## placed on the designer's flat field the way a player places a saved
## design, run through its test, and compared with the type's typical range
## in ROSTER 2.2. The designs were made with tests/track/layout_maker.gd.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## The basic designs, checked in test_basic_designs.gd.
const Basic: GDScript = preload("res://tests/track/recipes_basic.gd")
## Where the designs go on the designer's field (as in tests/sim/designs/).
const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12
const TEST_LIMIT: int = 20000
## The flat park without underground building, and where its designs go:
## the middle, so every design fits whichever way its station runs.
const FLAT_MAP: int = 128
const FLAT_AT: Vector2i = Vector2i(64, 64)

## Per type: the typical design, the ambitious one, and the ROSTER 2.2
## typical range as E low, E high, I low, I high, N low, N high.
const TYPES: Array = [
	["junior_coaster", "junior_coaster_clover_hop", "junior_coaster_bumblebee_bounce", [3.0, 4.2, 2.5, 3.8, 1.0, 1.8]],
	["wooden_coaster", "wooden_coaster_old_oak_rumbler", "wooden_coaster_splinter_ridge", [5.0, 7.0, 5.0, 7.0, 2.5, 3.5]],
	["mine_train", "mine_train_copper_creek_run", "mine_train_lantern_gulch_express", [4.0, 5.5, 3.5, 5.0, 1.8, 2.8]],
	["looping_coaster", "looping_coaster_ribbon_loops", "looping_coaster_hoop_parade", [5.0, 6.5, 5.5, 7.0, 3.0, 4.5]],
	["corkscrew_coaster", "corkscrew_coaster_pigtail_spiral", "corkscrew_coaster_spindle_top", [5.0, 6.5, 5.5, 7.0, 3.2, 4.8]],
	["inverted_coaster", "inverted_coaster_dangling_dragonfly", "inverted_coaster_night_owl", [6.0, 7.5, 6.0, 7.5, 3.5, 5.0]],
	["suspended_coaster", "suspended_coaster_weathervane", "suspended_coaster_kite_tail", [5.0, 6.5, 4.5, 6.0, 3.0, 4.0]],
	["flying_coaster", "flying_coaster_skylark", "flying_coaster_herons_flight", [6.5, 8.0, 6.5, 8.0, 4.0, 5.5]],
	["standup_coaster", "standup_coaster_upright_racer", "standup_coaster_tall_order", [5.5, 7.0, 6.5, 8.0, 4.0, 5.5]],
	["hyper_coaster", "hyper_coaster_cloud_nine_express", "hyper_coaster_skyline_strider", [7.0, 8.5, 6.0, 7.5, 3.0, 4.0]],
	["launched_coaster", "launched_coaster_firecracker", "launched_coaster_comet_catapult", [7.0, 8.5, 7.0, 8.5, 3.5, 5.0]],
	["vertical_drop_coaster", "vertical_drop_coaster_ledge_leaper", "vertical_drop_coaster_plumb_line", [6.5, 8.0, 6.5, 8.0, 3.0, 4.5]],
	["wild_mouse", "wild_mouse_whisker_dash", "wild_mouse_cheese_chase", [4.5, 5.5, 4.5, 6.0, 3.0, 4.0]],
	["spinning_coaster", "spinning_coaster_pinwheel_run", "spinning_coaster_whirligig", [4.5, 5.8, 4.0, 5.5, 4.5, 6.0]],
	["bobsled_coaster", "bobsled_coaster_frost_flume", "bobsled_coaster_avalanche_alley", [4.0, 5.5, 4.0, 5.5, 2.5, 3.5]],
	["outrider_coaster", "outrider_coaster_wingtip", "outrider_coaster_swallowtail", [6.5, 8.0, 6.0, 7.5, 3.5, 5.0]],
	["hybrid_coaster", "hybrid_coaster_ironbark", "hybrid_coaster_thunder_timber", [7.0, 8.5, 6.5, 8.0, 3.5, 4.5]],
	["water_coaster", "water_coaster_puddle_jumper", "water_coaster_rain_barrel_run", [4.5, 5.8, 3.5, 5.0, 2.0, 3.0]],
]
## Third designs of a type. Each places and passes its test with no warning.
## The sim engineer's example, a third junior one, is a little under the
## range (I 2.46). Rusty Pick Run is a small mine train for Pinecone Hollow
## (see test_pinecone_hollow_mine_train), Slate Hopper a mine train without
## a helix for Copperbluff Quarry (see test_copperbluff_quarry_mine_train).
## Flint Spur is a lively mine train for Brookside Commons and Redrock Canyon
## (see test_brookside_and_redrock_mine_train), Millrace Hook a lively wooden
## coaster cheap enough for Old Gristmill Fair (see
## test_gristmill_wooden_coaster).
const EXAMPLES: PackedStringArray = ["junior_coaster_meadow_hopper", "mine_train_rusty_pick_run", "mine_train_slate_hopper",
	"mine_train_flint_spur", "wooden_coaster_millrace_hook"]
## Coaster types still being added whose design is not written yet. Empty
## this list when the last designs land.
const WITHOUT_DESIGN: PackedStringArray = []
## A typical design fits a normal park: about 25 by 35 tiles. The tall
## types need a longer run for their first drop, up to 42.
const TYPICAL_BOX: Vector2i = Vector2i(25, 42)
## The typical designs of the types the small campaign parks offer first
## (s05, s09, s13, s17) are compact, so they fit narrow or wooded land:
## at most 16 tiles wide and 34 long.
const COMPACT: PackedStringArray = ["junior_coaster_clover_hop", "wild_mouse_whisker_dash", "spinning_coaster_pinwheel_run",
	"water_coaster_puddle_jumper", "looping_coaster_ribbon_loops", "corkscrew_coaster_pigtail_spiral", "wooden_coaster_old_oak_rumbler"]
const COMPACT_BOX: Vector2i = Vector2i(16, 34)
## Why lines a player would find odd on a built-in design.
const WARNINGS: PackedStringArray = ["Vertical forces", "Negative g", "Lateral forces", "Ride is too short", "Track is too short",
	"Nothing much happens", "Too intense", "Only daredevils", "Most guests", "Many guests"]

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


## Places a design on a fresh designer field, runs its test and returns the
## ride, or null. A design that reaches further north than AT leaves room
## for goes as far south as it needs, its north end on the field's first row.
func _ride(id: String) -> Ride:
	var d: TrackDesign = _defs().designs.get(id)
	assert_not_null(d, id + " loads")
	if d == null:
		return null
	assert_eq(d.problem, "", id)
	var p: Park = Park.new(_defs(), 3)
	p.scenario.start(p, _defs().designer())
	var at: Vector2i = Vector2i(AT.x, maxi(AT.y, -d.box.position.y))
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), at.x, at.y, Z, 0))
	assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])
	if not placed.ok:
		return null
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	assert_eq(r.test_fail, "", id + " passes its test")
	assert_true(r.excitement >= 0, id + " has ratings")
	for line: String in r.why:
		for warning: String in WARNINGS:
			assert_false(line.begins_with(warning), "%s: %s" % [id, line])
	print("    %s: E %.2f I %.2f N %.2f %s" % [id, r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
	return r


## Every coaster type has its two designs, every other built-in design is
## an example, and each says it is built in and has a name.
func test_two_designs_per_coaster_type() -> void:
	var listed: PackedStringArray = PackedStringArray()
	for row: Array in TYPES:
		for k: int in [1, 2]:
			var d: TrackDesign = _defs().designs.get(str(row[k]))
			assert_not_null(d, str(row[k]))
			if d != null:
				assert_eq(d.ride, str(row[0]), str(row[k]))
				assert_true(d.built_in, str(row[k]))
				assert_true(d.name.length() > 2, str(row[k]))
			listed.append(str(row[k]))
	# The later types are not counted: each coaster type needs one design at
	# least, each design names a type that exists, and the roster docs list
	# the type. A type that has no design yet goes in WITHOUT_DESIGN.
	var roster: String = _doc("res://docs/design/ROSTER.md") + _doc("res://docs/design/RIDES_80.md")
	var typed: Dictionary[String, int] = {}
	for id: String in _defs().design_ids():
		var d2: TrackDesign = _defs().designs[id]
		var def: RideDef = _defs().rides.get(d2.ride)
		assert_not_null(def, "%s names a type that exists: %s" % [id, d2.ride])
		if def != null:
			assert_eq(def.category, "coaster", id + " is for a coaster")
		typed[d2.ride] = typed.get(d2.ride, 0) + 1
		assert_true(listed.has(id) or EXAMPLES.has(id) or _basic(id) or (typed.get(d2.ride, 0) > 0 and not _old(d2.ride)), id + " belongs to a type of its own")
	for id: String in _defs().rides.keys():
		if _defs().rides[id].category != "coaster":
			continue
		assert_true(roster.contains(id), id + " is listed in ROSTER.md or RIDES_80.md")
		if not WITHOUT_DESIGN.has(id):
			assert_true(typed.has(id), id + " has at least one design")


func _old(ride: String) -> bool:
	for row: Array in TYPES:
		if str(row[0]) == ride:
			return true
	return false


func _basic(id: String) -> bool:
	for row: Array in Basic.RECIPES:
		if str(row[0]) == id:
			return true
	return false


func _doc(path: String) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


## The example designs place, pass their test and show no warning.
func test_example_designs_ride_well() -> void:
	for id: String in EXAMPLES:
		_ride(id)


## The typical ones fit a normal park.
func test_typical_designs_fit_a_normal_park() -> void:
	for row: Array in TYPES:
		var d: TrackDesign = _defs().designs.get(str(row[1]))
		if d == null:
			continue
		var size: Vector2i = Vector2i(mini(d.box.size.x, d.box.size.y), maxi(d.box.size.x, d.box.size.y))
		assert_true(size.x <= TYPICAL_BOX.x and size.y <= TYPICAL_BOX.y, "%s: %s" % [row[1], size])


## No built-in design dips below its platform: on flat land that would need
## a tunnel, and most parks do not allow digging.
func test_designs_stay_above_the_platform() -> void:
	for id: String in _defs().design_ids():
		var d: TrackDesign = _defs().designs[id]
		assert_true(d.problem.is_empty(), id + " " + d.problem)
		assert_true(d.low >= 0, "%s goes %d m below its platform" % [id, d.low])


## Every built-in design also places where digging is not allowed, as in
## most campaign parks: on flat owned ground with underground building off,
## its station running each of the four ways. Riders who hang below the rail
## (a roll, an inverted train) must stay above the ground there, or the game
## refuses the design. The check is the placing tool's own and changes
## nothing, so one park serves them all. First it shows it can refuse: a
## roll one straight off a platform on the ground hangs its riders in it.
func test_designs_place_without_underground() -> void:
	var p: Park = Fx.park(FLAT_MAP, Z)
	assert_false(p.world.underground, "no digging in this park")
	var low: int = Fx.start(p, 4, 4, Z, 1, 6, "pipeline_coaster")
	assert_true(low > 0, "the low station is built")
	assert_true(p.execute(TrackArea.track_build(low, true, "straight")).ok, "a straight after it")
	var roll: CommandResult = p.check(TrackArea.track_build(low, true, "inline_roll_l"))
	assert_eq(roll.error, "below_ground", "a roll at the platform's height is refused")
	for id: String in _defs().design_ids():
		var d: TrackDesign = _defs().designs[id]
		for rot: int in 4:
			var r: CommandResult = DesignArea.check_design(p, d, FLAT_AT.x, FLAT_AT.y, Z, rot)
			assert_true(r.ok, "%s, station running %d, places without underground: %s %s" % [id, rot, r.error, r.data])
			if r.ok:
				assert_eq((r.data["skipped"] as Array).size(), 0, "%s, station running %d: every gate fits: %s" % [id, rot, r.data["skipped"]])


## The compact ones stay compact.
func test_compact_designs_fit_narrow_land() -> void:
	for id: String in COMPACT:
		var d: TrackDesign = _defs().designs.get(id)
		assert_not_null(d, id)
		if d == null:
			continue
		var size: Vector2i = Vector2i(mini(d.box.size.x, d.box.size.y), maxi(d.box.size.x, d.box.size.y))
		assert_true(size.x <= COMPACT_BOX.x and size.y <= COMPACT_BOX.y, "%s: %s" % [id, size])


## Pinecone Hollow (s03) asks for three coaster types at E 4.00 or more on a
## plot of 52 by 31 tiles. Rusty Pick Run is the mine train for it: at most
## 10 tiles wide and 24 long, E 4.10 to 4.60 at an intensity most timid
## guests still ride (4.50 at most), under $9,000 on flat ground, and no
## warning (_ride checks that).
## Its top speed by hand: the lift ends 19 m above the platform at its 5
## m/s. The level turn on top (two small curves, 19.8 m) leaves v^2 = 25 -
## 2 x (0.12 + 0.0002 x 25) x 19.8 = 20.0. The first drop falls 15 m over
## 8.4 + 5 x 4.47 + 12.5 = 43.3 m with v^2 about 160 on the way down: v^2 =
## 20.0 + 2 x 9.81 x 15 - 2 x 0.12 x 43.3 - 2 x 0.0002 x 160 x 43.3 = 20.0 +
## 294.3 - 10.4 - 2.8 = 301.1, so v = 17.4 m/s at its foot, 4 m up. Nothing
## later is faster. The helix lets the train out 17 m up at about 5 m/s, and
## the next drop ends 4 m up: v^2 at most 25 + 2 x 9.81 x 13 = 280.1, 16.7
## m/s even with nothing lost. The trim brake before the far turn holds 9.5
## m/s 9 m up, and the drop after it ends on the ground: at most sqrt(90.3 +
## 2 x 9.81 x 9) = 16.3 m/s. The brake on the last hill holds 4 m/s 5 m up:
## at most sqrt(16 + 2 x 9.81 x 5) = 10.7 m/s into the last turn.
func test_pinecone_hollow_mine_train() -> void:
	var id: String = "mine_train_rusty_pick_run"
	var d: TrackDesign = _defs().designs.get(id)
	assert_not_null(d, id)
	if d == null:
		return
	var size: Vector2i = Vector2i(mini(d.box.size.x, d.box.size.y), maxi(d.box.size.x, d.box.size.y))
	assert_true(size.x <= 10 and size.y <= 24, "%s: %s tiles" % [id, size])
	assert_true(d.flat_cost < 900000, "%s: $%d on flat ground" % [id, d.flat_cost / 100])
	var r: Ride = _ride(id)
	if r == null:
		return
	_in(id, "E", r.excitement, 4.10, 4.60)
	_in(id, "I", r.intensity, 0.0, 4.50)
	var top: float = r.track.measurements.top_speed
	assert_true(absf(top - 17.4) <= 0.8, "%s: top speed %.2f m/s, by hand 17.4" % [id, top])


## Copperbluff Quarry (s07) asks for three coasters of different types, each
## E 5.00 or more and 500 m or longer, and locks the helix, block brakes and
## the on-ride photo at the start. Slate Hopper is the mine train for it:
## about 15 by 35 tiles, E 5.00 to 5.50, under $13,000 on flat ground, no
## piece s07 locks, and no warning (_ride checks that). One train, so it
## needs no block brake.
## Its top speed by hand (rolling 0.12 m/s^2 and drag 0.0002 v^2): the lift
## ends 25 m up at its 5 m/s. The level turn on top (two small curves, 19.8
## m) leaves v^2 = 25 - 2 x (0.12 + 0.0002 x 25) x 19.8 = 20.0. The first
## drop falls 19 m over 8.4 + 7 x 4.47 + 12.5 = 52.2 m with v^2 about 200 on
## the way: v^2 = 20.0 + 2 x 9.81 x 19 - 2 x 0.12 x 52.2 - 2 x 0.0002 x 200 x
## 52.2 = 20.0 + 372.8 - 12.5 - 4.2 = 376.1, so 19.4 m/s at its foot, 6 m up.
## The climb to 19 m (38.8 m, v^2 about 240) leaves 376.1 - 255.1 - 9.3 -
## 3.7 = 108.0 for the first raised turn (41.1 m at v^2 about 105: 11.6
## lost), the two hops along the rim come back to 19 m (83.6 m: 24.4 lost)
## and the second raised turn loses 11.0: v^2 = 61.0, 7.8 m/s at the top of
## the far drop. That drop falls 17 m to 2 m up over 8.4 + 6 x 4.47 + 12.5 =
## 47.7 m: v^2 = 61.0 + 333.5 - 11.4 - 4.2 = 378.9, 19.5 m/s. After it the
## track stays 2 m up or higher until the lane home, whose trims hold 9 m/s
## 7 m up before the last fall: at most sqrt(81 + 2 x 9.81 x 7) = 14.8 m/s.
## So the top speed is 19.4 to 19.5 m/s, at one of the two feet.
func test_copperbluff_quarry_mine_train() -> void:
	var id: String = "mine_train_slate_hopper"
	var d: TrackDesign = _defs().designs.get(id)
	assert_not_null(d, id)
	if d == null:
		return
	var size: Vector2i = Vector2i(mini(d.box.size.x, d.box.size.y), maxi(d.box.size.x, d.box.size.y))
	assert_true(size.x <= 15 and size.y <= 36, "%s: %s tiles" % [id, size])
	assert_true(d.flat_cost < 1300000, "%s: $%d on flat ground" % [id, d.flat_cost / 100])
	assert_eq(d.trains, 1, id + " runs one train")
	var s07: ScenarioDef = _defs().scenario("s07_copperbluff_quarry")
	assert_not_null(s07, "s07 loads")
	if s07 != null:
		assert_false(s07.research.has(d.ride), id + ": its type is open in s07 from the start")
		for piece: Array in d.front + d.back:
			var p: TrackPiece = TrackCatalog.piece(str(piece[0]))
			assert_not_null(p, str(piece[0]))
			if p != null:
				assert_false(s07.research.has(p.family), "%s: %s is locked in s07" % [id, p.family])
			var modifier: String = TrackBuilder.modifier_family(str(piece[1]))
			assert_false(modifier != "" and s07.research.has(modifier), "%s: %s is locked in s07" % [id, modifier])
	var r: Ride = _ride(id)
	if r == null:
		return
	_in(id, "E", r.excitement, 5.00, 5.50)
	_in(id, "I", r.intensity, 0.0, 5.00)
	var m: RideMeasurements = r.track.measurements
	assert_true(m.length >= 500.0, "%s: %.0f m" % [id, m.length])
	assert_true(absf(m.top_speed - 19.45) <= 0.8, "%s: top speed %.2f m/s, by hand 19.4 to 19.5" % [id, m.top_speed])


## Brookside Commons (s02) and Redrock Canyon (s11) open with the mine train,
## and had no coaster of intensity 5 or more suiting half the guests for half
## their first cash. Flint Spur is the one for them: I 5.00 or more, suiting
## half the guests or more, under half the first cash of either on flat
## ground, one train, buildable in both from the start, and no warning (_ride
## checks that). test_basic_reach.gd places it there with two taps.
## By hand (rolling 0.12 m/s^2, drag 0.0002 v^2, g 9.81 m/s^2): the lift
## ends 27 m up at its 5 m/s. The level turn on top (two small curves, 19.8
## m) leaves v^2 = 25 - 2 x (0.12 + 0.0002 x 25) x 19.8 = 20.0. The first
## drop falls 25 m to 2 m up over 8.4 + 11.6 + 17.4 + 12.5 = 49.9 m with v^2
## about 250 on the way: v^2 = 20.0 + 490.5 - 12.0 - 5.0 = 493.5, so 22.2
## m/s at its foot. The second drop ends 2 m up too, after 146 m more track
## that takes at least 2 x 0.12 x 146 = 35.0: at most sqrt(493.5 - 35.0) =
## 21.4 m/s. The third starts after trims that hold 12.5 m/s 15 m up and ends
## on the ground: at most sqrt(156.3 + 294.3) = 21.2 m/s. So the top speed is
## 22.2 m/s, at the first foot. There the track bends from gentle down to
## level, 0.464 rad over 12.5 m, easing in and out over 60% of it: at the
## tightest 0.464 / (0.7 x 12.5) = 0.053 per m. About 1 m above the foot v^2
## = 493.5 - 19.6 = 473.9, so the bend pushes 473.9 x 0.053 = 25.1 m/s^2 =
## 2.56 g, and gravity adds cos 13 deg = 0.97 g: 3.5 g into the seats, the
## most of the ride.
func test_brookside_and_redrock_mine_train() -> void:
	var id: String = "mine_train_flint_spur"
	var d: TrackDesign = _defs().designs.get(id)
	assert_not_null(d, id)
	if d == null:
		return
	assert_eq(d.trains, 1, id + " runs one train")
	for park_id: String in ["s02_brookside_commons", "s11_redrock_canyon"]:
		var s: ScenarioDef = _defs().scenario(park_id)
		assert_not_null(s, park_id + " loads")
		if s == null:
			continue
		var park: Park = Park.new(_defs(), 1)
		park.scenario.start(park, s)
		assert_true(d.availability(park).is_empty(), "%s: %s is open from the start: %s" % [park_id, id, d.availability(park)])
		assert_true(d.flat_cost * 2 <= s.cash, "%s: $%d on flat ground against half the first cash, $%d" % [park_id, d.flat_cost / 100, s.cash / 200])
	var r: Ride = _ride(id)
	if r == null:
		return
	assert_true(r.intensity >= 500, "%s: I %.2f" % [id, r.intensity / 100.0])
	var suits: int = RideMath.suits_percent(r.intensity, r.nausea)
	assert_true(suits >= 50, "%s suits %d%% of guests" % [id, suits])
	var m: RideMeasurements = r.track.measurements
	assert_true(absf(m.top_speed - 22.2) <= 0.8, "%s: top speed %.2f m/s, by hand 22.2" % [id, m.top_speed])
	assert_true(absf(m.g_vertical_max - 3.5) <= 0.3, "%s: %.2f g into the seats, by hand 3.5" % [id, m.g_vertical_max])


## Old Gristmill Fair (s05) opens with the wooden coaster alone and $12,000.
## Millrace Hook is a lively one cheap enough for it: I 5.00 or more,
## suiting half the guests or more, and on flat ground $500 or more under
## half the first cash, so the queue and the paths fit in that half too. One
## train of three cars, buildable from the start, no warning.
## By hand (as above): the lift ends 13 m up at its 4 m/s. The level turn on
## top (two small curves, 19.8 m) leaves v^2 = 16 - 2 x (0.12 + 0.0002 x 16)
## x 19.8 = 11.1. The drop falls 13 m to the ground over 8.4 + 4 x 4.47 +
## 12.5 = 38.8 m with v^2 about 130 on the way: v^2 = 11.1 + 255.1 - 9.3 -
## 2.0 = 254.9, so 16.0 m/s at its foot, the top speed: nothing after it is
## higher. Straight after it a leaning curve turns a quarter, 1.571 rad over
## 16.5 m, easing in and out over half of it: at the tightest 1.571 / (0.75 x
## 16.5) = 0.127 per m, where it leans 60 degrees. About 8 m in, v^2 = 254.9
## - 2 x 0.17 x 8 = 252.2, so the turn pulls 252.2 x 0.127 = 32.0 m/s^2 =
## 3.26 g toward its middle: into the seats 3.26 x sin 60 + cos 60 = 3.3 g,
## the most of the ride, and sideways only 3.26 x cos 60 - sin 60 = 0.76 g.
## The trims on the level way home hold 7.0 m/s. The last curve is small and
## flat, 0.211 per m at the tightest, about 9 m on: v^2 = 49.0 - 2 x 0.13 x 9
## = 46.7, so 46.7 x 0.211 = 9.9 m/s^2 = 1.0 g sideways, the most sideways
## of the ride.
func test_gristmill_wooden_coaster() -> void:
	var id: String = "wooden_coaster_millrace_hook"
	var d: TrackDesign = _defs().designs.get(id)
	assert_not_null(d, id)
	if d == null:
		return
	assert_eq(d.trains, 1, id + " runs one train")
	assert_eq(d.cars, 3, id + " has three cars")
	var s: ScenarioDef = _defs().scenario("s05_old_gristmill_fair")
	assert_not_null(s, "s05 loads")
	if s != null:
		var park: Park = Park.new(_defs(), 1)
		park.scenario.start(park, s)
		assert_true(d.availability(park).is_empty(), "s05: %s is open from the start: %s" % [id, d.availability(park)])
		assert_true(d.flat_cost + 50000 <= s.cash / 2, "s05: $%d on flat ground against half the first cash, $%d" % [d.flat_cost / 100, s.cash / 200])
	var r: Ride = _ride(id)
	if r == null:
		return
	assert_true(r.intensity >= 500, "%s: I %.2f" % [id, r.intensity / 100.0])
	var suits: int = RideMath.suits_percent(r.intensity, r.nausea)
	assert_true(suits >= 50, "%s suits %d%% of guests" % [id, suits])
	var m: RideMeasurements = r.track.measurements
	assert_true(absf(m.top_speed - 16.0) <= 0.8, "%s: top speed %.2f m/s, by hand 16.0" % [id, m.top_speed])
	assert_true(absf(m.g_vertical_max - 3.3) <= 0.3, "%s: %.2f g into the seats, by hand 3.3" % [id, m.g_vertical_max])
	assert_true(absf(m.g_lateral - 1.0) <= 0.15, "%s: %.2f g sideways, by hand 1.0" % [id, m.g_lateral])


## A typical design rates inside its type's ROSTER range, with no warning.
func test_typical_designs_rate_in_their_range() -> void:
	for row: Array in TYPES:
		var r: Ride = _ride(str(row[1]))
		if r == null:
			continue
		var band: Array = row[3]
		_in(str(row[1]), "E", r.excitement, float(band[0]), float(band[1]))
		_in(str(row[1]), "I", r.intensity, float(band[2]), float(band[3]))
		_in(str(row[1]), "N", r.nausea, float(band[4]), float(band[5]))


## An ambitious design is at least as exciting as a typical one of its
## type, a little stronger at most, and still suits most guests: under the
## daredevil line for intensity and the sickness line for nausea.
func test_ambitious_designs_are_bigger_but_still_ridden() -> void:
	for row: Array in TYPES:
		var r: Ride = _ride(str(row[2]))
		if r == null:
			continue
		var band: Array = row[3]
		var id: String = str(row[2])
		assert_true(r.excitement / 100.0 >= float(band[0]), "%s: E %.2f" % [id, r.excitement / 100.0])
		assert_true(r.intensity / 100.0 <= minf(float(band[3]) + 1.0, 8.8), "%s: I %.2f" % [id, r.intensity / 100.0])
		assert_true(r.nausea / 100.0 <= minf(float(band[5]) + 0.6, maxf(5.5, float(band[5]))), "%s: N %.2f" % [id, r.nausea / 100.0])


func _in(id: String, what: String, hundredths: int, lo: float, hi: float) -> void:
	var v: float = hundredths / 100.0
	assert_true(v >= lo and v <= hi, "%s: %s %.2f against %.1f to %.1f" % [id, what, v, lo, hi])
