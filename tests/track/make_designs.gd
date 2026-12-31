# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Makes the built-in designs in data/designs/ with the layout maker
## (tests/track/layout_maker.gd), one recipe each, and prints what each
## rates. Not a test: run it by hand after a change to the pieces or the
## physics, check the printout, then run tests/track/test_track_designs.gd.
##   godot --headless --path . --script res://tests/track/make_designs.gd
## adds --write after a lone -- to write the files, --only=id1,id2 to make
## only those, and --trace to print what each word of the recipe built.
## --type=<coaster type> --recipe="<words>" tries a recipe without writing,
## and "--try=<coaster type>|<words>" does too, for any type. --forces
## prints the piece under the middle of the first train each time the
## test lap reaches a new extreme of vertical or lateral g. --check says
## how each design made differs from its file, and --stored places each
## design file as it is, tests it and says the same: whether the file's
## numbers are still those of a fresh test. With --write it writes the
## fresh numbers into each file that differs; the pieces stay as they are.

const Maker: GDScript = preload("res://tests/track/layout_maker.gd")
## The side of the field --stored places the design files on, the station in
## the middle: room for the largest whichever way it runs.
const STORED_FIELD: int = 160
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## The recipe files of the ride packs, read after RECIPES. Each is loaded
## when the tool runs, so a broken one is named and skipped and never stops
## this file from parsing.
const PACK_RECIPES: PackedStringArray = ["res://tests/track/recipes_k.gd", "res://tests/track/recipes_l.gd", "res://tests/track/recipes_m.gd",
	"res://tests/track/recipes_lean.gd", "res://tests/track/recipes_basic.gd", "res://tests/track/recipes_lively.gd"]

## id, name, coaster type, recipe (the words layout_maker.gd reads), an
## optional fifth item, the number of trains, an optional sixth, the lift's
## speed in tenths of m/s (0 keeps the type's fastest), and an optional
## seventh, the cars in each train.
## The RECIPES of every pack file that loads; a file that does not is named.
static func pack_recipes() -> Array:
	var out: Array = []
	for path: String in PACK_RECIPES:
		var script: GDScript = load(path) as GDScript
		var found: Variant = script.get_script_constant_map().get("RECIPES") if script != null and script.can_instantiate() else null
		if found is Array:
			out.append_array(found)
		else:
			print("  recipes: %s did not load, its designs are skipped" % path)
	return out


const RECIPES: Array = [
	# A square spiral out from the top of the lift: tight turns first, over the lift, then wider and faster ones, two hills on the long side.
	["bobsled_coaster_avalanche_alley", "Avalanche Alley", "bobsled_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift*7", "slope_1_0:lift", "bank_0_r1",
		"curve_small_r_b1", "bank_r1_0", "bank_0_r1", "curve_small_r_b1", "bank_r1_0", "slope_0_m1",
		"slope_m1_0", "bank_0_r1", "bank_r1_r2", "curve_small_r_b2", "bank_r2_r1", "bank_r1_0",
		"bank_0_r1", "bank_r1_r2", "curve_medium_r_b2", "bank_r2_r1", "bank_r1_0", "slope_0_m1",
		"slope_m1_0", "bank_0_r1", "bank_r1_r2", "curve_medium_r_b2", "bank_r2_r1", "bank_r1_0",
		"straight*4", "bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0",
		"slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_0_m1", "slope_m1_m1*2",
		"slope_m1_0", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "bank_0_r1", "bank_r1_r2",
		"curve_large_r_b2", "bank_r2_r1", "bank_r1_0", "straight:brake:80*2", "bank_0_r1",
		"curve_medium_r_b1", "bank_r1_0", "straight*5", "straight:brake:60*2", "straight*6",
	]],
	# A sled run down a mountain: up the lift, a drop, then two helixes one after the other on the way down.
	["bobsled_coaster_frost_flume", "Frost Flume", "bobsled_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift*12", "slope_1_0:lift", "curve_small_r*2", "slope_0_m1",
		"slope_m1_m1*2", "slope_m1_0", "bank_0_l1", "bank_l1_l2", "helix_medium_l_down_b2", "bank_l2_l1",
		"bank_l1_0", "bank_0_r1", "bank_r1_r2", "helix_medium_r_down_b2", "bank_r2_r1", "bank_r1_0",
		"straight:brake:60", "straight*2", "straight:brake:60", "curve_medium_r", "curve_small_l",
		"slope_0_m1", "slope_m1_0", "straight:brake:60", "slope_0_m1", "slope_m1_m1", "slope_m1_0",
		"straight:brake:60", "curve_medium_r*2", "curve_medium_l", "curve_small_r", "straight",
	]],
	# The last turn home leans (lane lean): the same ride, a little less sickening and cheaper than with bank pieces.
	["corkscrew_coaster_pigtail_spiral", "Pigtail Spiral", "corkscrew_coaster", "tight e:37 n:7 s:27 h:31 lift:27 turn drop corkscrew hill turn corkscrew hill homev:16 lane lean"],
	# A 36 m drop beside the station, a high turn, then three screws in a row 22 m over the queue side, a wide turn and a long dive home.
	["corkscrew_coaster_spindle_top", "Spindle Top", "corkscrew_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_2:lift", "slope_2_2:lift", "slope_2_1:lift",
		"slope_1_0:lift", "bank_0_r1", "curve_medium_r_b1*2", "bank_r1_0", "slope_0_m1", "slope_m1_m2",
		"slope_m2_m2", "slope_m2_m1", "slope_m1_0_long", "slope_0_1_long", "slope_1_1*6",
		"slope_1_0_long", "bank_0_r1", "bank_r1_r2", "curve_large_r_b2*2", "bank_r2_r1", "bank_r1_0",
		"corkscrew_l", "corkscrew_r", "corkscrew_l", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2*2",
		"bank_l2_l1", "bank_l1_0", "slope_0_m1_long", "slope_m1_m1*6", "slope_m1_0_long",
		"straight:brake:130*2", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2", "bank_l2_l1",
		"bank_l1_0", "straight:brake:80", "straight", "bank_0_l1", "curve_large_l_b1", "bank_l1_0",
		"straight*4", "straight:brake:60*2", "straight*5",
	]],
	# Low sweeps: a 28 m drop into a wide turn a few meters off the ground, a roll, a high turn, a dive and a floating hill, a roll on the way home.
	["flying_coaster_herons_flight", "Heron's Flight", "flying_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_2:lift", "slope_2_1:lift", "slope_1_0:lift",
		"bank_0_r1", "curve_medium_r_b1*2", "bank_r1_0", "slope_0_m1", "slope_m1_m2", "slope_m2_m1",
		"slope_m1_0_long", "straight*5", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2*2", "bank_l2_l1",
		"bank_l1_0", "inline_roll_r", "slope_0_1_long", "slope_1_1*2", "slope_1_0_long", "bank_0_r1",
		"bank_r1_r2", "curve_medium_r_b2*2", "bank_r2_r1", "bank_r1_0", "slope_0_m1_long",
		"slope_m1_m1*2", "slope_m1_0_long", "slope_0_1", "slope_1_0_long", "slope_0_m1_long",
		"slope_m1_0", "bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0",
		"inline_roll_l", "straight:brake:80*2", "straight*2", "bank_0_r1", "bank_r1_r2",
		"curve_medium_r_b2", "bank_r2_r1", "bank_r1_0", "straight*6", "straight:brake:70*2",
		"straight*3",
	]],
	# A skylark climbing as it sings: the drop and a turn, then a helix that circles up, a roll, a hill and a second roll on the way home.
	["flying_coaster_skylark", "Skylark", "flying_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_1:lift*2", "slope_1_2:lift", "slope_2_1:lift",
		"slope_1_0:lift", "bank_0_r1", "curve_medium_r_b1*2", "bank_r1_0", "slope_0_m1", "slope_m1_m2",
		"slope_m2_m1", "slope_m1_m1*2", "slope_m1_0_long", "straight:brake:210*5", "bank_0_l1",
		"bank_l1_l2", "curve_large_l_b2*2", "bank_l2_l1", "bank_l1_0", "straight:brake:150*5",
		"bank_0_r1", "bank_r1_r2", "helix_medium_r_up_b2", "bank_r2_r1", "bank_r1_0", "slope_0_1",
		"slope_1_0", "inline_roll_r*2", "curve_medium_r", "slope_0_m1_long", "slope_m1_m1", "slope_m1_0",
		"straight*3", "bank_0_r1", "curve_large_r_b1", "bank_r1_0", "straight*3", "straight:brake:30",
	]],
	# A dip under its own lift: the drop and a hill on the east side, then low under the lift tower, up 7 m on the far side and home over the queue.
	# The turn up there leans, in the tiles of the banked one it replaced: less side force, so more guests ride it. The way home is
	# written out piece by piece as Close circuit first built it: the way it takes now is 4 tiles wider.
	["hybrid_coaster_ironbark", "Ironbark", "hybrid_coaster", "free tight lift:40 turn drop turn hill bank_0_l1 bank_l1_l2 curve_large_l_b2 bank_l2_l1 bank_l1_0 straight*5 raise:7 straight lean_curve_medium_l_b2 straight*3 curve_large_l straight:brake:60 curve_small_r curve_medium_r curve_small_l slope_0_m1_long slope_m1_0 straight:brake:60 curve_small_l curve_large_l straight*3"],
	# A 36 m drop, a high turn and a roll, a second climb, then a figure eight of two helices, down to the left and up to the right.
	["hybrid_coaster_thunder_timber", "Thunder Timber", "hybrid_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_2:lift", "slope_2_2:lift", "slope_2_1:lift",
		"slope_1_0:lift", "bank_0_r1", "curve_medium_r_b1*2", "bank_r1_0", "slope_0_m1", "slope_m1_m2",
		"slope_m2_m2", "slope_m2_m1", "slope_m1_0_long", "slope_0_1_long", "slope_1_1",
		"slope_1_0_long", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2", "bank_l2_l1", "bank_l1_0",
		"inline_roll_l", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2", "bank_l2_l1", "bank_l1_0",
		"slope_0_m1_long", "slope_m1_0_long", "slope_0_1_long", "slope_1_1*2", "slope_1_0_long",
		"bank_0_l1", "bank_l1_l2", "curve_large_l_b2*2", "bank_l2_l1", "bank_l1_0", "straight:block*2",
		"slope_0_m1", "slope_m1_0", "bank_0_l1", "bank_l1_l2", "helix_medium_l_down_b2*2",
		"bank_l2_l1", "bank_l1_0", "straight*4", "bank_0_r1", "bank_r1_r2", "helix_medium_r_up_b2*2",
		"bank_r2_r1", "bank_r1_0", "slope_0_m1", "slope_m1_m1*3", "slope_m1_0", "straight*2",
		"straight:brake:100*2", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "straight*6",
		"bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "straight*6", "straight:brake:70*2",
		"straight*6",
	]],
	["hyper_coaster_cloud_nine_express", "Cloud Nine Express", "hyper_coaster", "tight e:45 n:4 s:33 h:35 lift:40 turn drop rturn crest:15 hill turn crest:12 hill hill homev:18"],
	# Out and back: a 44 m lift, a falling row of humps, a high turn, a block brake and a second drop home.
	["hyper_coaster_skyline_strider", "Skyline Strider", "hyper_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_2:lift", "slope_2_2:lift*2", "slope_2_1:lift",
		"slope_1_0:lift", "bank_0_r1", "curve_medium_r_b1*2", "bank_r1_0", "slope_0_m1", "slope_m1_m2",
		"slope_m2_m1", "slope_m1_0", "slope_0_1", "slope_1_0_long", "slope_0_m1_long", "slope_m1_m1*2",
		"slope_m1_0", "slope_0_1", "slope_1_0_long", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2*2",
		"bank_l2_l1", "bank_l1_0", "slope_0_m1_long", "slope_m1_m1*2", "slope_m1_0", "slope_0_1_long",
		"slope_1_1*2", "slope_1_0_long", "straight*4", "bank_0_l1", "bank_l1_l2",
		"curve_medium_l_b2*2", "bank_l2_l1", "bank_l1_0", "straight:block*2", "slope_0_m1",
		"slope_m1_m2", "slope_m2_m1", "slope_m1_0", "straight:brake:150*2", "straight", "bank_0_r1",
		"bank_r1_r2", "curve_large_r_b2*2", "bank_r2_r1", "bank_r1_0", "straight:brake:70*2",
	]],
	["inverted_coaster_dangling_dragonfly", "Dangling Dragonfly", "inverted_coaster", "tight e:45 n:4 s:33 h:35 lift:40 turn drop rturn crest:15 hill turn loop hill homev:18"],
	# An owl on the hunt: a dive from the lift, a turn high up where it looks around, a loop, a helix that climbs as it circles, and a corkscrew to finish.
	["inverted_coaster_night_owl", "Night Owl", "inverted_coaster", "free side:12 lift:32 turn drop rturn loop helix turn corkscrew"],
	# A bee from flower to flower: a hop after the drop, each turn on top of a climb, a hop between them, so the little train bounces all the way round.
	["junior_coaster_bumblebee_bounce", "Bumblebee Bounce", "junior_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift", "curve_medium_r*2", "slope_0_m1",
		"slope_m1_m1*4", "slope_m1_0", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_0_1",
		"slope_1_1", "slope_1_0", "bank_0_l1", "curve_medium_l_b1*2", "bank_l1_0", "slope_0_m1",
		"slope_m1_m1", "slope_m1_0", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_0_1",
		"slope_1_0", "bank_0_r1", "curve_medium_r_b1*2", "bank_r1_0", "slope_0_m1", "slope_m1_0",
		"straight:brake:60", "straight", "curve_medium_r", "straight", "curve_medium_l",
		"curve_small_r*2", "curve_small_l*2", "curve_small_r*2", "straight",
	]],
	# A turn over the station: up the lift, round to the queue side, 10 m up across the station roof, then the drop on the far side.
	["junior_coaster_clover_hop", "Clover Hop", "junior_coaster", "free lift:15 curve_medium_l*2 down:5 straight*2 bank_0_l1 curve_medium_l_b1 bank_l1_0 straight*2 bank_0_r1 curve_medium_r_b1 bank_r1_0 drop"],
	# A comet flung round the sun: out of the station round a slow bend, a launch into a big loop, a banked turn up high, and two rolls on the way home.
	["launched_coaster_comet_catapult", "Comet Catapult", "launched_coaster", [
		"free", "lspeed:23", "curve_medium_r*2", "straight:launch*4", "loop_large_l", "slope_0_1_long",
		"slope_1_0_long", "bank_0_r1", "bank_r1_r2", "curve_large_r_b2*2", "bank_r2_r1", "bank_r1_0",
		"slope_0_m1_long", "slope_m1_0_long", "slope_0_1_long", "slope_1_1*3", "slope_1_0",
		"inline_roll_r*2", "straight:brake:60", "curve_medium_r", "curve_large_r", "slope_0_m1_long",
		"slope_m1_0", "straight:brake:60", "slope_0_m1_long", "slope_m1_0", "straight:brake:60",
		"curve_small_r", "curve_medium_r", "straight*2",
	]],
	["launched_coaster_firecracker", "Firecracker", "launched_coaster", "tight e:46 n:8 s:33 h:38 lift:11 turn drop lspeed:26 launch:3 turn loop roll hill turn hill hill"],
	# Two loops beside the station, a climb and a banked turn after each, a roll, the way home under both climbs.
	["looping_coaster_hoop_parade", "Hoop Parade", "looping_coaster", [
		"free", "slope_0_1:lift", "slope_1_2:lift", "slope_2_1:lift", "slope_1_0:lift",
		"curve_small_r*2", "slope_0_m1", "slope_m1_m2", "slope_m2_m1", "slope_m1_0", "loop_large_r",
		"slope_0_1", "slope_1_1*3", "slope_1_0_long", "bank_0_l1", "bank_l1_l2", "curve_medium_l_b2*2",
		"bank_l2_l1", "bank_l1_0", "slope_0_m1_long", "slope_m1_m1*3", "slope_m1_0", "loop_large_l",
		"slope_0_1", "slope_1_1*3", "slope_1_0_long", "bank_0_r1", "bank_r1_r2", "curve_medium_r_b2*2",
		"bank_r2_r1", "bank_r1_0", "slope_0_m1", "slope_m1_0_long", "inline_roll_r",
		"straight:brake:120", "slope_0_m1", "slope_m1_0", "bank_0_r1", "bank_r1_r2",
		"curve_large_r_b2", "bank_r2_r1", "bank_r1_0", "bank_0_r1", "bank_r1_r2", "curve_medium_r_b2",
		"bank_r2_r1", "bank_r1_0", "straight*3", "straight:brake:70",
	]],
	# The last turn home leans (lane lean), as on Pigtail Spiral.
	["looping_coaster_ribbon_loops", "Ribbon Loops", "looping_coaster", "tight e:37 n:8 s:27 h:31 lift:25 turn drop loop turn loop homev:16 lane lean"],
	# Down into the pit and back out: a drop into a helix round the bottom of the shaft, a second chain up, and one last drop home.
	["mine_train_copper_creek_run", "Copper Creek Run", "mine_train", "free tight lift:24 turn down:11 helix turn lift:12 turn drop"],
	# Three chain lifts, each into a helix of its own, then a drop and a fast turn home.
	["mine_train_lantern_gulch_express", "Lantern Gulch Express", "mine_train", [
		"free", "slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift", "bank_0_r1",
		"curve_medium_r_b1", "bank_r1_0", "bank_0_r1", "helix_medium_r_down_b1*2", "bank_r1_0",
		"straight", "slope_0_1:lift", "slope_1_1:lift*3", "slope_1_0:lift", "bank_0_r1",
		"curve_medium_r_b1", "bank_r1_0", "bank_0_r1", "helix_medium_r_down_b1*2", "bank_r1_0",
		"straight*7", "slope_0_1:lift", "slope_1_1:lift*3", "slope_1_0:lift", "bank_0_r1",
		"curve_medium_r_b1", "bank_r1_0", "bank_0_r1", "helix_medium_r_down_b1*2", "bank_r1_0",
		"slope_0_m1", "slope_m1_m1*3", "slope_m1_0", "straight:brake:80", "bank_0_r1",
		"curve_medium_r_b1", "bank_r1_0", "straight*2",
	]],
	# Pinecone Hollow's third type, 9 by 24 tiles: a 19 m lift and a slow turn on top, a 15 m drop, a climbing helix, an air hill into a banked turn, a drop and a second air hill, then a flat turn home.
	["mine_train_rusty_pick_run", "Rusty Pick Run", "mine_train", "free side:12 slope_0_1:lift slope_1_1:lift*7 slope_1_0:lift curve_small_r*2 slope_0_m1 slope_m1_m1*5 slope_m1_0 slope_0_1 slope_1_1*2 slope_1_0 bank_0_l1 helix_medium_l_up_b1 bank_l1_0 slope_0_m1 slope_m1_m1*4 slope_m1_0 slope_0_1 slope_1_0 straight:brake:95 straight bank_0_l1 curve_small_l_b1*2 bank_l1_0 slope_0_m1 slope_m1_m1*2 slope_m1_0 slope_0_1 slope_1_0 straight:brake:40 slope_0_m1 slope_m1_0 curve_medium_r*2 straight"],
	# Copperbluff Quarry's mine train without a helix, 14 by 35 tiles: a 25 m lift and a slow turn on top, a 19 m drop and a climb to a raised turn, two hops along the quarry rim, a 17 m drop, a trim, two low hops and a raised lane home.
	["mine_train_slate_hopper", "Slate Hopper", "mine_train", "free side:12 slope_0_1:lift slope_1_1:lift*10 slope_1_0:lift curve_small_r*2 slope_0_m1 slope_m1_m1*7 slope_m1_0 slope_0_1 slope_1_1*4 slope_1_0 bank_0_l1 curve_medium_l_b1*2 bank_l1_0 slope_0_m1 slope_m1_0 slope_0_1 slope_1_0 slope_0_m1 slope_m1_0 slope_0_1 slope_1_0 bank_0_r1 curve_medium_r_b1*2 bank_r1_0 slope_0_m1 slope_m1_m1*6 slope_m1_0 straight:brake:140 slope_0_1 slope_1_0 slope_0_m1 slope_m1_0 slope_0_1 slope_1_0 bank_0_r1 curve_medium_r_b1 bank_r1_0 straight*2 straight:brake:90*2 straight*2 bank_0_r1 curve_medium_r_b1 bank_r1_0 slope_0_m1 slope_m1_m1 slope_m1_0 straight:brake:100"],
	# A swallow's flight: a 30 m dive, a wide swoop low over the grass, a barrel roll, a turn and a second roll on the way home.
	["outrider_coaster_swallowtail", "Swallowtail", "outrider_coaster", "free lift:30 turn drop turn roll turn roll"],
	# A roll over the station: the drop and a hill on the east side, then back 9 m up, a roll across the station roof, over the queue and down behind it.
	["outrider_coaster_wingtip", "Wingtip", "outrider_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_1:lift*3", "slope_1_2:lift", "slope_2_1:lift",
		"slope_1_0:lift", "curve_medium_r*2", "slope_0_m1", "slope_m1_m2", "slope_m2_m1",
		"slope_m1_m1*3", "slope_m1_0_long", "straight:brake:210*6", "bank_0_l1", "bank_l1_l2",
		"curve_large_l_b2*2", "bank_l2_l1", "bank_l1_0", "straight:brake:181*2", "slope_0_1",
		"slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight:brake:160*2",
		"bank_0_l1", "bank_l1_l2", "curve_medium_l_b2*2", "bank_l2_l1", "bank_l1_0", "slope_0_1",
		"slope_1_1*2", "slope_1_0", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "straight",
		"inline_roll_l", "straight", "bank_0_l1", "curve_medium_l_b1", "bank_l1_0", "slope_0_m1_long",
		"slope_m1_m1", "slope_m1_0", "bank_0_l1", "curve_large_l_b1", "bank_l1_0", "straight:brake:60",
		"curve_medium_l*2", "curve_medium_r", "straight*4",
	]],
	# Hairpins up high: three tight turns 19 m up beside the lift, where the cars spin slowly, then one drop to the ground.
	["spinning_coaster_pinwheel_run", "Pinwheel Run", "spinning_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift*7", "slope_1_0:lift", "curve_tight_r*2", "straight*5",
		"curve_tight_l*2", "straight*5", "curve_tight_r*2", "slope_0_m1", "slope_m1_m1*7", "slope_m1_0",
		"straight:brake:60*7", "curve_small_r*2", "straight",
	], 1, 30],
	# Switchbacks on top of the lift where the cars turn slowly, a drop beside the station, a climb into a falling spiral, back along the far side and under the switchbacks, down beside the lift and a slow hairpin home.
	["spinning_coaster_whirligig", "Whirligig", "spinning_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift*7", "slope_1_0:lift", "curve_small_r*2", "straight*2",
		"curve_tight_l*2", "straight*2", "curve_tight_r*2", "slope_0_m1", "slope_m1_m1*7", "slope_m1_0",
		"slope_0_1", "slope_1_1*4", "slope_1_0", "bank_0_l1", "helix_medium_l_down_b1", "bank_l1_0",
		"slope_0_m1", "slope_m1_m1*2", "slope_m1_0", "straight*3", "slope_0_1", "slope_1_1*2", "slope_1_0",
		"bank_0_l1", "curve_medium_l_b1", "bank_l1_0", "bank_0_l1", "curve_medium_l_b1", "bank_l1_0",
		"slope_0_m1", "slope_m1_m1*2", "slope_m1_0", "straight:brake:40*7", "curve_small_r*2",
	], 1, 25],
	# A loop beside the station, a second lift, then a wide helix that winds down around the loop, a corkscrew and a roll.
	["standup_coaster_tall_order", "Tall Order", "standup_coaster", [
		"free", "slope_0_1:lift", "slope_1_2:lift", "slope_2_1:lift", "slope_1_0:lift", "bank_0_r1",
		"curve_medium_r_b1*2", "bank_r1_0", "slope_0_m1", "slope_m1_m2", "slope_m2_m1", "slope_m1_0",
		"straight*5", "loop_large_l", "straight", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2*2",
		"bank_l2_l1", "bank_l1_0", "slope_0_1_long:lift", "slope_1_2:lift", "slope_2_1:lift",
		"slope_1_0:lift", "bank_0_l1", "curve_medium_l_b1*2", "bank_l1_0", "slope_0_m1", "slope_m1_m1",
		"slope_m1_0", "bank_0_r1", "bank_r1_r2", "helix_large_r_down_b2*2", "bank_r2_r1", "bank_r1_0",
		"corkscrew_r", "inline_roll_l", "straight:brake:70*4", "bank_0_r1", "curve_medium_r_b1",
		"bank_r1_0", "straight*2", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "straight*5",
		"slope_0_m1", "slope_m1_0", "straight:brake:50*2", "straight*6",
	]],
	["standup_coaster_upright_racer", "Upright Racer", "standup_coaster", "tight e:45 n:7 s:30 h:35 lift:30 turn drop loop turn corkscrew hill turn hill hill"],
	# A 30 m drop, a high swinging turn, a dive and a wide turn, then the tail: a zigzag of S bends round the corner and home.
	["suspended_coaster_kite_tail", "Kite Tail", "suspended_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_2:lift", "slope_2_1:lift",
		"slope_1_0:lift", "curve_medium_r*2", "slope_0_m1", "slope_m1_m2", "slope_m2_m1",
		"slope_m1_m1", "slope_m1_0_long", "slope_0_1_long", "slope_1_1*2", "slope_1_0_long",
		"curve_large_l*2", "slope_0_m1_long", "slope_m1_m1", "slope_m1_0", "curve_large_r*2",
		"straight:brake:100*2", "sbend_l", "sbend_r", "sbend_l", "sbend_r", "curve_medium_r",
		"sbend_l", "sbend_r", "sbend_l", "sbend_r", "straight:brake:80*2", "straight*4",
		"curve_medium_r", "straight*2", "slope_0_m1", "slope_m1_0", "straight:brake:60", "straight*4",
	]],
	# A weathervane in a gusty wind: the drop and a hill, then two S-bends a leg apart, where the hanging cars swing from side to side, a hill after each.
	["suspended_coaster_weathervane", "Weathervane", "suspended_coaster", "tight e:46 n:6 s:30 h:35 crest:12 lift:31 turn drop hill turn trims:13 sbend hill turn hill sbend turn hill"],
	["vertical_drop_coaster_ledge_leaper", "Ledge Leaper", "vertical_drop_coaster", [
		"free", "slope_0_1_long:lift", "slope_1_1:lift*2", "slope_1_2:lift", "slope_2_2:lift",
		"slope_2_1:lift", "slope_1_0:lift", "curve_medium_r*2", "slope_0_m1", "slope_m1_m2",
		"slope_m2_m1_long", "slope_m1_0_long", "slope_0_1_long", "slope_1_1*4", "slope_1_0_long",
		"bank_0_l1", "bank_l1_l2", "curve_large_l_b2*2", "bank_l2_l1", "bank_l1_0", "slope_0_m1_long",
		"slope_m1_m1*4", "slope_m1_0_long", "straight:brake:210*7", "bank_0_r1", "bank_r1_r2",
		"curve_large_r_b2*2", "bank_r2_r1", "bank_r1_0", "straight:brake:180*3", "slope_0_1",
		"slope_1_1", "slope_1_0", "inline_roll_r", "slope_0_m1_long", "slope_m1_0", "straight*3",
		"bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0", "straight*10",
		"bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0", "straight:brake:90*3",
		"straight*7",
	]],
	# A plumb line: 51 m straight down off the edge, a run of trim brakes, a half loop that flips the train back toward the station, and a roll.
	["vertical_drop_coaster_plumb_line", "Plumb Line", "vertical_drop_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift", "slope_1_2:lift", "slope_2_2:lift*3",
		"slope_2_1:lift", "slope_1_0:lift", "curve_large_r*2", "straight:block:0", "slope_0_m3",
		"slope_m3_m2", "slope_m2_m1_long", "slope_m1_0_long", "straight:brake:180*16", "half_loop_up_r",
		"slope_0_m1_long", "slope_m1_m1*2", "slope_m1_0_long", "slope_0_1_long", "slope_1_0",
		"inline_roll_r", "curve_large_l*2", "straight:brake:60", "straight*2", "curve_large_l",
		"straight", "curve_medium_r", "slope_0_m1", "slope_m1_0_long", "straight:brake:60",
		"curve_medium_r", "curve_large_r", "straight*3",
	]],
	["water_coaster_puddle_jumper", "Puddle Jumper", "water_coaster", "tight e:37 n:6 s:28 h:32 crest:12 lift:26 turn drop hill turn hill hill"],
	# Water spilling from barrel to barrel: a 27 m drop into a splash pool, a turn up high, and down into a second pool.
	["water_coaster_rain_barrel_run", "Rain Barrel Run", "water_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift", "slope_1_2:lift", "slope_2_1:lift", "slope_1_0:lift",
		"curve_large_r*2", "slope_0_m1", "slope_m1_m2", "slope_m2_m1", "slope_m1_m1", "slope_m1_0",
		"splash_pool", "bank_0_l1", "curve_large_l_b1*2", "bank_l1_0", "splash_pool", "curve_large_l",
		"curve_medium_r", "curve_medium_l*2", "curve_medium_r", "curve_medium_l", "curve_large_l",
		"curve_small_r", "curve_large_r", "curve_medium_r",
	]],
	# Two decks of hairpins stacked high beside the lift, then three drops with a climb and a turn after each.
	["wild_mouse_cheese_chase", "Cheese Chase", "wild_mouse", [
		"free", "slope_0_1:lift", "slope_1_1:lift*7", "slope_1_0:lift", "curve_tight_r*2",
		"straight*3", "curve_tight_l*2", "straight*3", "curve_tight_r*2", "slope_0_m1", "slope_m1_0",
		"straight:brake:46*2", "curve_tight_r*2", "straight*5", "curve_tight_l*2", "straight",
		"slope_0_m1", "slope_m1_m1*2", "slope_m1_0", "slope_0_1", "slope_1_1", "slope_1_0",
		"curve_small_l*2", "slope_0_m1", "slope_m1_m1*3", "slope_m1_0", "slope_0_1", "slope_1_1*2",
		"slope_1_0", "curve_small_r*2", "slope_0_m1", "slope_m1_0", "straight:brake:70*2", "straight",
		"slope_0_m1", "slope_m1_0", "straight:brake:60*2", "straight*2", "curve_small_r",
		"straight:brake:50", "straight*3", "curve_small_r",
	]],
	["wild_mouse_whisker_dash", "Whisker Dash", "wild_mouse", "tight e:45 n:10 s:26 h:31 side:12 crest:10 lift:15 turn drop turn hill turn hill turn hill"],
	# The last turn home leans (lane lean), as on Pigtail Spiral.
	["wooden_coaster_old_oak_rumbler", "Old Oak Rumbler", "wooden_coaster", "tight e:37 n:6 s:28 h:32 lift:30 turn drop rturn hill hill homev:16 lane lean"],
	# A knot of timber: the drop beside the station, a helix on its own, then under the lift and the drop and back over them.
	["wooden_coaster_splinter_ridge", "Splinter Ridge", "wooden_coaster", [
		"free", "slope_0_1:lift", "slope_1_1:lift*2", "slope_1_2:lift", "slope_2_1:lift",
		"slope_1_0:lift", "curve_small_r*2", "slope_0_m1", "slope_m1_m2", "slope_m2_m1",
		"slope_m1_m1*2", "slope_m1_0", "slope_0_1", "slope_1_1", "slope_1_2", "slope_2_1", "slope_1_0",
		"bank_0_l1", "bank_l1_l2", "curve_large_l_b2", "bank_l2_l1", "bank_l1_0", "bank_0_l1",
		"bank_l1_l2", "helix_medium_l_down_b2*2", "bank_l2_l1", "bank_l1_0", "bank_0_l1", "bank_l1_l2",
		"curve_large_l_b2", "bank_l2_l1", "bank_l1_0", "slope_0_m1_long", "slope_m1_m1*6",
		"slope_m1_0", "bank_0_l1", "bank_l1_l2", "curve_large_l_b2", "bank_l2_l1", "bank_l1_0",
		"slope_0_1", "slope_1_0_long", "slope_0_m1_long", "slope_m1_0", "straight", "slope_0_1",
		"slope_1_1", "slope_1_0_long", "bank_0_l1", "bank_l1_l2", "curve_medium_l_b2*2", "bank_l2_l1",
		"bank_l1_0", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "bank_0_r1", "bank_r1_r2",
		"curve_medium_r_b2", "bank_r2_r1", "bank_r1_0", "slope_0_m1_long", "slope_m1_m1", "slope_m1_0",
		"straight:brake:110", "bank_0_r1", "bank_r1_r2", "curve_medium_r_b2*2", "bank_r2_r1",
		"bank_r1_0", "straight*4",
	]],
]


## Brake pieces in all, the longest run of them, and the longest run of
## plain flat straights.
static func _runs(design: Dictionary) -> String:
	var brakes: int = 0
	var run: int = 0
	var most: int = 0
	var flat: int = 0
	var flat_most: int = 0
	for item: Variant in design.get("front", []):
		var piece: String = str(item)
		if piece.contains(":brake") or piece.contains(":block"):
			brakes += 1
			run += 1
			most = maxi(most, run)
		else:
			run = 0
		flat = flat + 1 if piece == "straight" else 0
		flat_most = maxi(flat_most, flat)
	return "%d pieces, %d brakes, longest run %d, longest flat %d" % [(design.get("front", []) as Array).size(), brakes, most, flat_most]


## Runs the test lap like the maker does and prints where each new extreme
## of the lap's g happens: the piece under the middle of train one.
static func _test_with_forces(m: RefCounted) -> void:
	var p: Park = m.p
	var r: Ride = m.r
	var t: TrackRide = r.track
	p.rides.start_test(p, r, false)
	var hi: float = 1.5
	var lo: float = 0.5
	var lat: float = 0.6
	var n: int = 0
	while n < 20 * 900 and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
		if t.trains.is_empty():
			continue
		var tr: TrackTrain = t.trains[0]
		var s: int = t.segment_at(tr.front - 0.5 * t.train_length())
		var at: String = "piece %d at %.1f m/s" % [s, tr.speed]
		if t._lap.g_v_max > hi + 0.1:
			hi = t._lap.g_v_max
			print("    g_v up to %.2f, %s" % [hi, at])
		if t._lap.g_v_min < lo - 0.1:
			lo = t._lap.g_v_min
			print("    g_v down to %.2f, %s" % [lo, at])
		if t._lap.g_lat > lat + 0.1:
			lat = t._lap.g_lat
			print("    g_lat up to %.2f, %s" % [lat, at])


## How a design differs from its file in data/designs/: "same as the file",
## or each key that differs, the file's value first. For the pieces, where
## the two lists part.
static func _against_file(id: String, design: Dictionary) -> String:
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/designs/%s.json" % id))
	if not stored is Dictionary:
		return "no file to compare with"
	var old: Dictionary = stored
	var now: Dictionary = JSON.parse_string(JSON.stringify(design))
	var keys: Array = old.keys()
	for k: Variant in now.keys():
		if not keys.has(k):
			keys.append(k)
	keys.sort()
	var said: PackedStringArray = PackedStringArray()
	for k: Variant in keys:
		var a: Variant = old.get(k)
		var b: Variant = now.get(k)
		if a == b:
			continue
		if a is Array and b is Array:
			said.append("%s: %s" % [k, _parting(a, b)])
		elif a is Dictionary and b is Dictionary:
			var parts: PackedStringArray = PackedStringArray()
			var inner: Array = (a as Dictionary).keys()
			inner.sort()
			for n: Variant in inner:
				if (a as Dictionary).get(n) != (b as Dictionary).get(n):
					parts.append("%s %s -> %s" % [n, str((a as Dictionary).get(n)), str((b as Dictionary).get(n))])
			said.append("%s: %s" % [k, ", ".join(parts)])
		else:
			said.append("%s: %s -> %s" % [k, str(a), str(b)])
	return "same as the file" if said.is_empty() else "differs: " + "; ".join(said)


## now with its keys in the order was has them, new keys last, so a
## rewritten file differs from the old one only in its values.
static func _in_order(now: Variant, was: Variant) -> Variant:
	if now is Array:
		var items: Array = []
		for i: int in (now as Array).size():
			items.append(_in_order(now[i], was[i] if was is Array and i < (was as Array).size() else null))
		return items
	if not now is Dictionary:
		return now
	var out: Dictionary = {}
	if was is Dictionary:
		for k: Variant in (was as Dictionary).keys():
			if (now as Dictionary).has(k):
				out[k] = _in_order(now[k], was[k])
	for k: Variant in (now as Dictionary).keys():
		if not out.has(k):
			out[k] = _in_order(now[k], null)
	return out


## Where two lists part: their sizes and the first item that differs.
static func _parting(a: Array, b: Array) -> String:
	var k: int = 0
	while k < mini(a.size(), b.size()) and a[k] == b[k]:
		k += 1
	return "%d in the file, %d now, the same up to item %d (%s, now %s)" % [a.size(), b.size(), k,
		str(a[k]) if k < a.size() else "end", str(b[k]) if k < b.size() else "end"]


## Places each design file as it is in the middle of a big designer field,
## runs its test and compares the ride it makes with the file. With write,
## a file that differs gets the fresh numbers.
static func _check_stored(lib: DefLibrary, only: PackedStringArray, write: bool) -> void:
	var where: ScenarioDef = lib.designer().copy()
	where.map_size = Vector2i(STORED_FIELD, STORED_FIELD)
	for id: String in lib.design_ids():
		if not only.is_empty() and not only.has(id):
			continue
		var d: TrackDesign = lib.designs[id]
		var p: Park = Park.new(lib, 3)
		p.scenario.start(p, where)
		var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), STORED_FIELD / 2, STORED_FIELD / 2, Maker.Z, 0))
		if not placed.ok:
			print("%s: does not place: %s %s" % [id, placed.error, placed.data])
			continue
		var ride_id: int = int(placed.data["id"])
		Fx.run_test(p, ride_id)
		var r: Ride = p.rides.ride(ride_id)
		if r.track.measurements == null or r.test_fail != "":
			print("%s: the test fails: %s" % [id, r.test_fail])
			continue
		var out: TrackDesign = TrackDesign.from_ride(p, ride_id)
		out.id = id
		out.name = d.name
		out.built_in = true
		var now: Dictionary = out.to_dict()
		now["id"] = id
		print("%s: E %.2f I %.2f N %.2f %s" % [id, r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
		var said: String = _against_file(id, now)
		print("    " + said)
		if write and said.begins_with("differs"):
			# Read before the file is opened to write, which empties it.
			var was: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/designs/%s.json" % id))
			var f: FileAccess = FileAccess.open("res://data/designs/%s.json" % id, FileAccess.WRITE)
			if f == null:
				print("    cannot write")
				continue
			f.store_string(JSON.stringify(_in_order(now, was), "\t", false) + "\n")
			f.close()
			print("    written")


## A recipe is one string of words, or an array of words when it is long.
static func _words(recipe: Variant) -> Array:
	if recipe is Array:
		return recipe as Array
	return Array(str(recipe).split(" "))


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var write: bool = args.has("--write")
	var trace: bool = args.has("--trace")
	var forces: bool = args.has("--forces")
	var check: bool = args.has("--check")
	var only: PackedStringArray = PackedStringArray()
	var rows: Array = RECIPES + pack_recipes()
	var try_type: String = ""
	for a: String in args:
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		if a.begins_with("--type="):
			try_type = a.trim_prefix("--type=")
	var tries: Array = []
	for a: String in args:
		if a.begins_with("--recipe=") and try_type != "":
			tries.append(["try%d" % tries.size(), "Try", try_type, a.trim_prefix("--recipe=")])
		if a.begins_with("--try=") and a.contains("|"):
			var parts: PackedStringArray = a.trim_prefix("--try=").split("|")
			tries.append(["try%d" % tries.size(), "Try", parts[0], parts[1]])
	if not tries.is_empty():
		rows = tries
		write = false
		only = PackedStringArray()
	var lib: DefLibrary = Fx.library()
	if args.has("--stored"):
		_check_stored(lib, only, write)
		quit()
		return
	for row: Array in rows:
		var id: String = str(row[0])
		if not only.is_empty() and not only.has(id):
			continue
		var m: RefCounted = Maker.new()
		var made: bool = m.begin(str(row[2]), lib, 6, Maker.field_of(_words(row[3]))) and m.make(_words(row[3]))
		if trace:
			for line: String in m.trace:
				print("    " + line)
		if not made:
			print("%s: the layout fails: %s" % [id, m.error])
			continue
		if not m.gates():
			print("%s: the gates fail: %s" % [id, m.error])
			continue
		# A fifth item is the number of trains, set before the test: the
		# ratings are those of a lap with them all, and the price counts them.
		# A seventh is the cars in each train, set with them.
		if row.size() > 4:
			var cars: int = int(row[6]) if row.size() > 6 else m.r.track.cars
			var set_trains: CommandResult = m.p.execute(TrackArea.track_trains(m.id, int(row[4]), cars))
			if not set_trains.ok:
				print("%s: %d trains refused: %s" % [id, int(row[4]), set_trains.error])
				continue
		# A sixth item is the lift's speed, set once the layout is built: the
		# maker plans every hill with the type's own lift speed.
		if row.size() > 5 and int(row[5]) > 0:
			var set_lift: CommandResult = m.p.execute(TrackArea.track_speed(m.id, "lift", int(row[5])))
			if not set_lift.ok:
				print("%s: lift speed %d refused: %s" % [id, int(row[5]), set_lift.error])
				continue
		if forces:
			_test_with_forces(m)
		else:
			m.test()
		var r: Ride = m.r
		if r.track.measurements == null or r.test_fail != "":
			print("%s: the test fails: %s" % [id, r.test_fail])
			continue
		var design: Dictionary = m.design(id, str(row[1]))
		if design.is_empty():
			print("%s: no design: %s" % [id, m.error])
			continue
		design["id"] = id
		# Track below the platform needs a tunnel on flat land: no good for a
		# built-in design (test_track_designs.gd refuses it).
		var below: float = r.track.bottom() - float(Maker.Z)
		if below < -0.01:
			print("%s: goes %.0f m below the platform, not written" % [id, -below])
		var box: Array = design.get("box", [0, 0, 0, 0])
		print("%s: %d by %d tiles, $%.0f, E %.2f I %.2f N %.2f %s" % [id, int(box[2]) - int(box[0]) + 1, int(box[3]) - int(box[1]) + 1,
			float(design.get("cost", 0)) / 100.0, r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
		print("    %s; %s" % [_runs(design), Fx.describe(r.track.measurements)])
		if check:
			print("    " + _against_file(id, design))
		if trace:
			var listed: PackedStringArray = PackedStringArray()
			for i: int in (design["front"] as Array).size():
				listed.append("%d:%s" % [i + 1, design["front"][i]])
			print("    " + " ".join(listed))
		if write and below >= -0.01:
			var f: FileAccess = FileAccess.open("res://data/designs/%s.json" % id, FileAccess.WRITE)
			if f == null:
				print("%s: cannot write" % id)
				continue
			f.store_string(JSON.stringify(design, "\t", false) + "\n")
			f.close()
	quit()
