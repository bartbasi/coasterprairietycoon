# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Recipes of the lively designs for the campaign parks that had no coaster
## of intensity 5 or more, suiting half the guests, for half their first
## cash, in the same form as RECIPES in make_designs.gd: id, name, coaster
## type, recipe, trains, lift speed in tenths of m/s (0 is the type's
## fastest), cars. make_designs.gd reads them after its own. Each recipe
## names every piece, so the closer never adds any.
## Flint Spur is the mine train for Brookside Commons (s02) and Redrock
## Canyon (s11): a 27 m lift, then a run that winds back and forth over
## three drops, with leaning turns and no helix. The trims before the
## second leaning turn hold it under 1.0 g sideways.
## Millrace Hook is the wooden coaster for Old Gristmill Fair (s05): a 13 m
## drop beside its own lift into steep leaning turns. The leaning curves need
## no bank pieces, which keeps it near $5,400. The lift runs at 4 m/s so the
## ride lasts more than 35 seconds.

const RECIPES: Array = [
	["mine_train_flint_spur", "Flint Spur", "mine_train", [
		"free", "field:72",
		"slope_0_1:lift", "slope_1_1:lift*11", "slope_1_0:lift", "curve_small_r*2",
		"slope_0_m1", "slope_m1_m2", "slope_m2_m1", "slope_m1_0",
		"slope_0_1", "slope_1_1*5", "slope_1_0", "lean_curve_large_l_b1*2",
		"slope_0_m1", "slope_m1_m1*5", "slope_m1_0",
		"slope_0_1", "slope_1_1*4", "slope_1_0", "straight:brake:125*2", "lean_curve_medium_l_b1*2",
		"slope_0_m1", "slope_m1_m1*5", "slope_m1_0",
		"straight:brake:90*4", "straight*11", "curve_large_r", "curve_medium_r", "straight*4",
	], 1, 0, 6],
	["wooden_coaster_millrace_hook", "Millrace Hook", "wooden_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift", "curve_small_r*2",
		"slope_0_m1", "slope_m1_m1*4", "slope_m1_0",
		"lean_curve_medium_l_b2", "lean_curve_medium_r_b2*2", "straight:brake:70*3", "straight", "curve_small_r",
	], 1, 40, 3],
]
