# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Recipes of the designs built around leaning curves, in the same form as
## RECIPES in make_designs.gd: id, name, coaster type, recipe, and the number
## of trains. make_designs.gd reads them after its own. Every turn on them
## leans: no bank changes, no banked curves and no flat curves. One train
## each, so none needs block brakes, which these types have to research
## first. test_track_lean_designs.gd checks them.
##
## Paddock Sweep is made by the layout maker ("lean" in layout_maker.gd).
## Knee Down and Leaning Larch are drawn by hand, piece by piece ("free"):
## each recipe is the design's whole piece list after the station, in
## train order, and test_hand_built_designs_keep_their_pieces holds it.

const RECIPES: Array = [
	# Horses over the hedges, leaning into every bend: a lift, the drop, two turns on raised track, one hedge and home.
	["steeple_chase_paddock_sweep", "Paddock Sweep", "steeple_chase", "lean tight e:40 n:8 s:33 h:38 crest:10 lift:20 turn drop rturn rturn hill", 1],
	# Race bikes in a tangle of leaning bends, never higher than 10 m: launched to 22 m/s, they sweep round the north end, dive,
	# climb into a tight U-turn up in the west and dive again, then weave left and right under their own track, knees nearly down.
	["superbike_coaster_knee_down", "Knee Down", "superbike_coaster", [
		"free", "field:72", "lspeed:22",
		# The launch, north along the platform's line, and up to 10 m.
		"straight:launch*5", "slope_0_1_long", "slope_1_0_long",
		# A wide leaning sweep to the east up there, down to the ground and a leaning U-turn back west.
		"lean_curve_large_r_b2", "slope_0_m1_long", "slope_m1_0_long", "lean_curve_large_r_b2", "lean_curve_large_r_b2",
		# Up to 9 m and a tight leaning U-turn to the left, high in the west.
		"slope_0_1", "slope_1_1", "slope_1_0_long", "lean_curve_medium_l_b2", "lean_curve_medium_l_b2",
		# Down again to the east, three leaning quarters round the south east, and the trims on a short run north under that drop.
		"slope_0_m1_long", "slope_m1_m1", "slope_m1_0", "lean_curve_large_r_b2", "lean_curve_large_r_b2", "lean_curve_large_r_b2",
		"straight:brake:120*3", "straight*2",
		# The weave: leaning S-bends left and right, under the high U-turn and the drop after it, and a tight finish into the station.
		"lean_curve_medium_l_b2", "lean_curve_medium_r_b2", "lean_curve_small_l_b2", "lean_curve_small_l_b2", "straight*2",
		"lean_curve_medium_l_b2", "lean_curve_medium_r_b2", "lean_curve_medium_r_b2",
		"lean_curve_small_l_b2", "lean_curve_small_l_b2", "lean_curve_small_r_b2", "lean_curve_small_r_b2",
		"lean_curve_small_l_b2", "lean_curve_small_r_b2", "lean_curve_small_r_b2",
	], 1],
	# A tall timber giant in layers: a 40 m lift that leans round at the top, the drop beside it, a 22 m hill into a high leaning
	# U-turn, two floating hills, a run back under the top of the lift, and a falling spiral of six leaning quarters round the
	# first drop, its second lap under its first. Then the trims, one more hop and drop, and home.
	["super_hybrid_leaning_larch", "Leaning Larch", "super_hybrid", [
		"free", "field:72",
		# The lift, north along the platform's line, to 40 m.
		"slope_0_1_long:lift", "slope_1_2:lift", "slope_2_2:lift", "slope_2_1:lift", "slope_1_1:lift*2", "slope_1_0:lift",
		# The wide leaning turn on top, round to the south.
		"lean_curve_small_r_b1", "lean_curve_large_r_b1",
		# The first drop, 40 m down beside the lift.
		"slope_0_m1", "slope_m1_m2", "slope_m2_m1_long", "slope_m1_0_long",
		# The first hill, up to 22 m, and a leaning U-turn at the top of it.
		"slope_0_1_long", "slope_1_1*6", "slope_1_0_long",
		"lean_curve_large_l_b2", "straight*3", "lean_curve_large_l_b2",
		# North again over two floating hills, the first cresting at 20 m, the second at 22 m.
		"slope_0_m1_long", "slope_m1_m1", "slope_m1_0", "slope_0_1", "slope_1_0_long",
		"slope_0_m1_long", "slope_m1_0", "slope_0_1", "slope_1_1", "slope_1_0_long", "straight*2",
		# A leaning turn west and the run back under the top of the lift.
		"lean_curve_large_l_b2", "straight*8",
		# The spiral: six leaning quarters to the left round the first drop, down from 22 m to 10 m, the second lap under the
		# first and under the lift's top.
		"lean_curve_large_l_b2", "slope_0_m1", "slope_m1_0",
		"lean_curve_large_l_b2", "straight*2",
		"lean_curve_large_l_b2", "slope_0_m1_long", "slope_m1_0",
		"lean_curve_large_l_b2", "straight*2",
		"lean_curve_large_l_b2", "straight*9",
		"lean_curve_large_l_b2",
		# The trims, a hop up to 15 m, a leaning turn and the last drop to the ground.
		"straight:brake:140", "slope_0_1", "slope_1_0", "lean_curve_medium_r_b2",
		"slope_0_m1", "slope_m1_m1*5", "slope_m1_0",
		# Brakes, and home under the first hill.
		"straight:brake:80*3", "lean_curve_medium_r_b2", "straight*9", "lean_curve_medium_r_b2", "straight*8",
	], 1],
]
