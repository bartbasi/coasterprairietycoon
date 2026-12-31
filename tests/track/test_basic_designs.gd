# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The basic designs (recipes_basic.gd): small, cheap coasters a player can
## put in a park with one tap on its first day. Each passes its test with no
## warning and suits enough guests for how wild it is. One tap places each in
## a park it was made for, from the opening view on the park gate, and joins
## it to a path. With them every campaign park and the sandbox can afford a
## calm, a medium and a lively coaster on day one, except where the table in
## GAPS says why not.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Recipes: GDScript = preload("res://tests/track/recipes_basic.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
## Where the designs go on the designer's field (as in test_track_designs.gd).
const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12
const TEST_LIMIT: int = 20000

## How wild a design feels, by its intensity in hundredths: calm below 4,
## medium from 4 to 5, lively from 5.
const CALM: int = 0
const MEDIUM: int = 1
const LIVELY: int = 2
const MEDIUM_FROM: int = 400
const LIVELY_FROM: int = 500
const FEELS: PackedStringArray = ["calm", "medium", "lively"]
## The share of guests a design must suit, in percent, by feel.
const SUITS: PackedInt32Array = [70, 40, 40]
## Each basic design, how it feels, and the park whose opening view the one
## tap test places it from: one it was made for.
const BASIC: Array = [
	["looping_coaster_paper_clip", CALM, "clover_meadow_slice"],
	["looping_coaster_grass_snake", MEDIUM, "clover_meadow_slice"],
	["looping_coaster_lone_loop", LIVELY, "clover_meadow_slice"],
	["wild_mouse_crumb_trail", CALM, "s17_halfmoon_lagoon"],
	["wild_mouse_zigzag_pantry", MEDIUM, "s15_thistledown_downs"],
	["wild_mouse_attic_stairs", LIVELY, "s06_saltmarsh_flats"],
	["wooden_coaster_picket_square", CALM, "s12_frostline_lodge"],
	["wooden_coaster_lumber_corner", MEDIUM, "s04_harbor_lights_pier"],
	["wooden_coaster_timber_fork", LIVELY, "s08_twin_ponds_estate"],
	["mine_train_gravel_ring", MEDIUM, "s02_brookside_commons"],
	["inverted_coaster_bat_glide", CALM, "s14_sunken_garden_works"],
	["inverted_coaster_hang_eight", MEDIUM, "s16_cinderpeak_caldera"],
	["junior_coaster_penny_hill", CALM, "s10_lantern_bay_boardwalk"],
	["wooden_coaster_plank_lane", CALM, "s05_old_gristmill_fair"],
]
## A basic design is small and cheap: at most 17 tiles across, 26 long, and
## $9,500 with its cars.
const MOST_ACROSS: int = 17
const MOST_LONG: int = 26
const MOST_COST: int = 950000

## The campaign parks and the sandbox start.
const PARKS: PackedStringArray = ["clover_meadow_slice", "s02_brookside_commons", "s03_pinecone_hollow",
	"s04_harbor_lights_pier", "s05_old_gristmill_fair", "s06_saltmarsh_flats", "s07_copperbluff_quarry",
	"s08_twin_ponds_estate", "s09_windmill_ridge", "s10_lantern_bay_boardwalk", "s11_redrock_canyon",
	"s12_frostline_lodge", "s13_marigold_isles", "s14_sunken_garden_works", "s15_thistledown_downs",
	"s16_cinderpeak_caldera", "s17_halfmoon_lagoon", "s18_glassridge_heights", "s19_driftwood_delta",
	"s20_starlight_exposition", "sandbox_meadow"]
## A player can afford a design that costs a quarter of the starting cash.
## Where nothing that rides well is that cheap, the share is larger: the park,
## and the percent its cheapest design of a feel needs.
##   s05: wooden coasters only and $12,000. A wooden station, three cars and
##     the gates cost $2,560 before any track, and a track under 180 m draws
##     a warning, so Plank Lane ($4,794) is as cheap as one gets.
##   s10: $10,000. Penny Hill ($2,328) is the calm one. Zigzag Pantry
##     ($3,109) and Attic Stairs ($3,372) are the cheapest medium and
##     lively ones.
##   s12: $30,000. Timber Fork ($7,720) is a little over a quarter.
const SHARE: Array = [["s05_old_gristmill_fair", 45], ["s10_lantern_bay_boardwalk", 35], ["s12_frostline_lodge", 26]]
## Feels a park cannot have on day one even so, and why.
##   s02: of its types only the mine train can be lively, and a lively mine
##     train needs a drop of about 20 m and room to turn at that speed. The
##     cheapest, Flint Spur ($10,314), is a third of $30,000: in reach for
##     half the cash (test_basic_reach.gd), not for a quarter.
##   s05: no medium wooden design costs 45% of $12,000 or less: the cheapest,
##     Lumber Corner, is $7,399. The lively Millrace Hook ($5,377) just fits,
##     because its leaning curves need no bank pieces.
const GAPS: Array = [["s02_brookside_commons", LIVELY], ["s05_old_gristmill_fair", MEDIUM]]

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


static func feel_of(intensity: int) -> int:
	if intensity >= LIVELY_FROM:
		return LIVELY
	return MEDIUM if intensity >= MEDIUM_FROM else CALM


## The percent of a park's starting cash its basic designs may cost (SHARE).
static func share_of(park_id: String) -> int:
	for row: Array in SHARE:
		if str(row[0]) == park_id:
			return int(row[1])
	return 25


## Every basic design has a recipe here, and every recipe a row in BASIC.
func test_every_basic_design_has_a_recipe_and_a_feel() -> void:
	assert_eq(Recipes.RECIPES.size(), BASIC.size())
	for row: Array in Recipes.RECIPES:
		var found: bool = false
		for b: Array in BASIC:
			found = found or str(b[0]) == str(row[0])
		assert_true(found, str(row[0]) + " has a row in BASIC")


## Each one places on the designer's field, passes its test with no warning
## a player would find odd, rates as stored, feels as it should, suits enough
## guests, and is small and cheap with its gates on the west side, where
## nothing of the track is in the way.
func test_basic_designs_ride_well() -> void:
	for b: Array in BASIC:
		var id: String = str(b[0])
		var d: TrackDesign = _defs().designs.get(id)
		assert_not_null(d, id + " loads")
		if d == null:
			continue
		assert_eq(d.problem, "", id)
		assert_true(d.built_in, id + " is built in")
		var r: Ride = _ride(d)
		if r == null:
			continue
		assert_eq(r.excitement, d.excitement, id + ": excitement as stored")
		assert_eq(r.intensity, d.intensity, id + ": intensity as stored")
		assert_eq(r.nausea, d.nausea, id + ": nausea as stored")
		var feel: int = int(b[1])
		assert_eq(FEELS[feel_of(r.intensity)], FEELS[feel], "%s feels %s (intensity %.2f)" % [id, FEELS[feel], r.intensity / 100.0])
		var suits: int = RideMath.suits_percent(r.intensity, r.nausea)
		assert_true(suits >= SUITS[feel], "%s suits %d%% of guests, at least %d%%" % [id, suits, SUITS[feel]])
		assert_true(d.flat_cost <= MOST_COST, "%s costs $%d" % [id, d.flat_cost / 100])
		var size: Vector2i = d.box.size
		assert_true(mini(size.x, size.y) <= MOST_ACROSS and maxi(size.x, size.y) <= MOST_LONG, "%s is %d by %d tiles" % [id, size.x, size.y])
		assert_true(d.box.position.x >= 0, id + ": no track west of the platform")
		assert_eq(d.gates.size(), 2, id + " has an entrance and an exit")
		for gate: Dictionary in d.gates:
			assert_eq(int(gate.get("x", 0)), -1, id + ": gates on the west side")
			assert_eq(int(gate.get("dir", 0)), 3, id + ": gates face west")
		print("    %s: E %.2f I %.2f N %.2f, suits %d%%, $%d, %d by %d" % [id, r.excitement / 100.0, r.intensity / 100.0,
			r.nausea / 100.0, suits, d.flat_cost / 100, size.x, size.y])


## Places a design on a fresh designer field, runs its test, checks the
## warnings and returns the ride, or null.
func _ride(d: TrackDesign) -> Ride:
	var p: Park = Park.new(_defs(), 3)
	p.scenario.start(p, _defs().designer())
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 0))
	assert_true(placed.ok, "%s places: %s %s" % [d.id, placed.error, placed.data])
	if not placed.ok:
		return null
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	assert_eq(r.test_fail, "", d.id + " passes its test")
	for line: String in r.why:
		for warning: String in ["Vertical forces", "Negative g", "Lateral forces", "Ride is too short", "Track is too short",
				"Nothing much happens", "Too intense", "Only daredevils", "Most guests", "Many guests"]:
			assert_false(line.begins_with(warning), "%s: %s" % [d.id, line])
	return r


## Each is drawn piece by piece: its pieces are the recipe's, one for one,
## so the recipe reads as the ride.
func test_basic_designs_keep_their_pieces() -> void:
	for row: Array in Recipes.RECIPES:
		var id: String = str(row[0])
		var d: TrackDesign = _defs().designs.get(id)
		assert_not_null(d, id + " loads")
		if d == null:
			continue
		var words: Array = row[3]
		assert_eq(str(words[0]), "free", id + " is drawn piece by piece")
		var want: PackedStringArray = PackedStringArray()
		for k: int in range(1, words.size()):
			var parts: PackedStringArray = str(words[k]).split("*")
			for n: int in (parts[1].to_int() if parts.size() > 1 else 1):
				want.append(parts[0])
		var have: PackedStringArray = PackedStringArray()
		for item: Variant in d.to_dict()["front"]:
			have.append(str(item))
		assert_eq(have.size(), want.size(), id + ": as many pieces as the recipe")
		for k: int in mini(have.size(), want.size()):
			if have[k] != want[k]:
				fail("%s: piece %d is %s, the recipe says %s" % [id, k + 1, have[k], want[k]])
				break
		assert_eq(d.trains, int(row[4]), id + ": trains")
		assert_eq(d.cars, int(row[6]), id + ": cars")


## One tap places each from the opening view of a park it was made for, and
## the ride joins a path: by itself, or with the one tap on Connect for me.
func test_one_tap_places_each_and_joins_it_to_a_path() -> void:
	for b: Array in BASIC:
		var id: String = str(b[0])
		var d: TrackDesign = _defs().designs.get(id)
		if d == null:
			fail(id + " loads")
			continue
		var park: Park = Park.new(_defs(), 1)
		park.scenario.start(park, _defs().scenarios.get(str(b[2])))
		assert_true(d.availability(park).is_empty(), "%s can be built in %s on day one" % [id, b[2]])
		var share: int = share_of(str(b[2]))
		assert_true(d.flat_cost * 100 <= park.finance.cash * share, "%s costs $%d, %d%% of %s's cash or less" % [id, d.flat_cost / 100, share, b[2]])
		var rig: Variant = Rig.new(park)
		var host: ToolHost = rig.host
		var gate: Vector2 = (Vector2(park.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
		host.set_free_view(Rect2(gate - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
		host.start_design(d)
		var tool: DesignTool = host.designing
		assert_not_null(tool, id)
		if tool == null:
			rig.free_all()
			continue
		var made: CommandResult = park.execute(tool.command())
		assert_true(made.ok, "%s places in %s with one tap: %s" % [id, b[2], ToolText.reason(park, made)])
		var ride_id: int = int(made.data.get("id", 0)) if made.ok else 0
		host.close_tool()
		var ride: Ride = park.rides.ride(ride_id)
		if ride != null:
			var how: String = "joined at once"
			if not RideLink.problem(park, ride).is_empty():
				var why: String = host.connect_ride(ride_id)
				assert_eq(why, "", "%s joins a path in %s with Connect for me" % [id, b[2]])
				how = "joined with Connect for me" if why.is_empty() else "not joined: " + why
			assert_eq(RideLink.problem(park, ride), "", "%s is joined to a path in %s" % [id, b[2]])
			print("    %s in %s: %s" % [id, b[2], how])
		rig.free_all()


## Every campaign park and the sandbox can afford a calm, a medium and a
## lively design of a type it opens on day one that suits enough guests,
## except the feels in GAPS, which stay gaps.
func test_every_park_can_afford_each_feel_on_day_one() -> void:
	for park_id: String in PARKS:
		var park: Park = Park.new(_defs(), 1)
		park.scenario.start(park, _defs().scenarios.get(park_id))
		var share: int = share_of(park_id)
		var best: Array = ["", "", ""]
		for id: String in _defs().design_ids():
			var d: TrackDesign = _defs().designs[id]
			if not d.built_in or not d.availability(park).is_empty() or d.flat_cost * 100 > park.finance.cash * share:
				continue
			var feel: int = feel_of(d.intensity)
			if RideMath.suits_percent(d.intensity, d.nausea) >= SUITS[feel] and str(best[feel]) == "":
				best[feel] = id
		for feel: int in 3:
			var gap: bool = false
			for row: Array in GAPS:
				gap = gap or (str(row[0]) == park_id and int(row[1]) == feel)
			if gap:
				assert_eq(str(best[feel]), "", "%s has a %s design now: take it out of GAPS" % [park_id, FEELS[feel]])
			else:
				assert_ne(str(best[feel]), "", "%s can afford a %s design for %d%% of its cash" % [park_id, FEELS[feel], share])
		print("    %s: %s" % [park_id, ", ".join(PackedStringArray(best))])
