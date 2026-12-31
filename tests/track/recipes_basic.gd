# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Recipes of the basic designs: small, cheap coasters a player can put in
## a park with one tap on its first day, a calm, a medium and a lively one
## for each type the campaign parks open first, and the two cheapest a
## junior and a wooden coaster can be, for the parks with the least cash.
## Same form as RECIPES in make_designs.gd: id, name, coaster type, recipe,
## trains, the lift's speed in tenths of m/s (0 keeps the type's fastest)
## and the cars in each train: the fewest the type takes, so the price stays
## low. One train, so none needs block brakes.
##
## Each is drawn by hand, piece by piece ("free"): the recipe is the
## design's whole piece list after the station, in train order, and ends on
## the station's rear tile. The station runs north with its gates on the
## west side, so the track keeps off the land west of the platform and a
## path can reach both gates. test_basic_designs.gd checks them.

const RECIPES: Array = [
	# An oval with a hop, gentle enough for nearly everyone: a slow lift north to 9 m, a turn at the
	# far end, down the east side and over a small hop, and a wide banked turn home.
	["looping_coaster_paper_clip", "Paper Clip", "looping_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*2", "slope_1_0:lift", "straight*4",
		"curve_medium_r", "straight*4", "curve_medium_r",
		"slope_0_m1", "slope_m1_m1*2", "slope_m1_0",
		"slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0",
		"bank_0_r1", "curve_large_r_b1*2", "bank_r1_0",
	], 1, 40, 3],
	# Four lanes side by side like a snake: up to 13 m and a U-turn, down and over a hill, a banked
	# U-turn, down and up again to a U-turn up high, down to the trims and home along the south.
	["looping_coaster_grass_snake", "Grass Snake", "looping_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift",
		"curve_small_r*2",
		"slope_0_m1", "slope_m1_m1*4", "slope_m1_0", "slope_0_1", "slope_1_1", "slope_1_0",
		"bank_0_l1", "curve_medium_l_b1*2", "bank_l1_0",
		"slope_0_m1", "slope_m1_m1", "slope_m1_0", "slope_0_1", "slope_1_1*2", "slope_1_0",
		"curve_small_r*2",
		"slope_0_m1", "slope_m1_m1*2", "slope_m1_0",
		"straight:brake:70*3", "straight*3",
		"curve_small_r", "straight*8", "curve_small_r",
	], 1, 0, 3],
	# Out and back with one loop: up to 15 m, a U-turn, the drop straight into a vertical loop, the
	# trims and a U-turn home.
	["looping_coaster_lone_loop", "Lone Loop", "looping_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*5", "slope_1_0:lift",
		"curve_small_r", "straight", "curve_small_r",
		"slope_0_m1", "slope_m1_m1*5", "slope_m1_0",
		"loop_medium_r",
		"straight:brake:70*6",
		"curve_small_r*2",
		"straight*5",
	], 1, 0, 3],
	# A flag on a pole: out of the station to the east and up a 7 m lift, north to a U-turn at the top,
	# down the far side to the trims, and the long way home along the south.
	["wild_mouse_crumb_trail", "Crumb Trail", "wild_mouse", [
		"free",
		"curve_small_r",
		"slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift",
		"curve_small_l", "straight*4", "curve_small_r*2",
		"slope_0_m1", "slope_m1_m1", "slope_m1_0",
		"straight:brake:60*3", "straight*4",
		"curve_small_r", "straight*9", "curve_small_r",
	], 1, 0, 1],
	# A zigzag along the top shelf: up to 11 m, five hairpins back and forth across the top, one drop,
	# the trims and home.
	["wild_mouse_zigzag_pantry", "Zigzag Pantry", "wild_mouse", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*3", "slope_1_0:lift",
		"curve_tight_r*2", "straight", "curve_tight_l*2", "straight", "curve_tight_r*2", "straight",
		"curve_tight_l*2", "straight", "curve_tight_r*2",
		"slope_0_m1", "slope_m1_m1*3", "slope_m1_0",
		"straight:brake:65*5", "straight",
		"curve_small_r", "straight*2", "curve_small_r",
	], 1, 0, 1],
	# A tall narrow stair: up to 15 m, three hairpins at the top, then three dips like steps down, the
	# trims and a U-turn home.
	["wild_mouse_attic_stairs", "Attic Stairs", "wild_mouse", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*5", "slope_1_0:lift",
		"curve_tight_r*2", "curve_tight_l*2", "curve_tight_r*2",
		"slope_0_m1", "slope_m1_0", "slope_0_m1", "slope_m1_0", "slope_0_m1", "slope_m1_0",
		"straight:brake:65*6",
		"curve_small_r*2",
		"straight*5",
	], 1, 0, 1],
	# A square: a short lift, then four turns round it, with a dip along the top, a drop and a hump
	# down the east side, and a last drop to the trims along the south.
	["wooden_coaster_picket_square", "Picket Square", "wooden_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift",
		"curve_small_r",
		"slope_0_m1", "slope_m1_0", "slope_0_1", "slope_1_0",
		"curve_small_r",
		"slope_0_m1", "slope_m1_m1", "slope_m1_0", "slope_0_1", "slope_1_0", "straight",
		"curve_medium_r",
		"slope_0_m1", "slope_m1_0", "straight:brake:70*3",
		"curve_medium_r",
	], 1, 0, 3],
	# An L: up to 13 m, east along the top and down, a wide banked turn back west, over a hill, a
	# U-turn in the corner, down to the trims and a banked turn into the station.
	["wooden_coaster_lumber_corner", "Lumber Corner", "wooden_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift",
		"curve_small_r",
		"slope_0_m1", "slope_m1_m1*4", "slope_m1_0",
		"bank_0_r1", "curve_large_r_b1*2", "bank_r1_0",
		"slope_0_1", "slope_1_1*2", "slope_1_0",
		"curve_medium_r", "straight*2", "curve_small_r*2",
		"slope_0_m1", "slope_m1_m1*2", "slope_m1_0",
		"straight*2", "straight:brake:70", "straight",
		"bank_0_r1", "curve_medium_r_b1", "curve_small_r_b1", "bank_r1_0",
	], 1, 0, 3],
	# A fork with two tines: up to 13 m, a U-turn, down beside the lift, a wide banked turn east, a
	# steep banked U-turn at the east end, over a hill, a second steep U-turn round the middle, and home.
	["wooden_coaster_timber_fork", "Timber Fork", "wooden_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift",
		"curve_small_r*2",
		"slope_0_m1", "slope_m1_m1*4", "slope_m1_0",
		"bank_0_l1", "curve_large_l_b1", "bank_l1_0",
		"bank_0_l1", "bank_l1_l2", "straight_l2", "curve_medium_l_b2*2", "bank_l2_l1", "bank_l1_0",
		"slope_0_1", "slope_1_0",
		"bank_0_l1", "bank_l1_l2", "curve_small_l_b2", "straight_l2", "curve_medium_l_b2", "bank_l2_l1", "bank_l1_0",
		"straight:brake:70", "straight*2",
		"curve_small_r*2",
		"slope_0_m1", "slope_m1_0", "straight:brake:60",
		"curve_medium_r",
	], 1, 0, 3],
	# A ring round the yard: up to 15 m, a U-turn, down beside the lift, two wide banked turns round the
	# east side, then hills and short turns back across the middle, over and under its own track.
	["mine_train_gravel_ring", "Gravel Ring", "mine_train", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*5", "slope_1_0:lift",
		"curve_small_r*2",
		"slope_0_m1", "slope_m1_m1*5", "slope_m1_0",
		"bank_0_l1", "curve_large_l_b1", "bank_l1_0",
		"bank_0_l1", "straight_l1", "curve_large_l_b1", "bank_l1_0",
		"slope_0_1", "slope_1_1*3", "slope_1_0", "straight",
		"curve_small_l", "slope_0_m1", "slope_m1_0", "slope_0_1", "slope_1_0",
		"curve_small_l", "slope_0_m1", "slope_m1_m1*3", "slope_m1_0", "slope_0_1", "slope_1_0",
		"straight:brake:70",
		"curve_medium_l", "curve_small_l", "curve_small_r", "curve_medium_r", "curve_small_r",
		"slope_0_m1", "slope_m1_0", "straight:brake:70",
		"curve_medium_r",
	], 1, 0, 3],
	# A comb with one tooth, the cars hanging under the rail: up to 9 m, east along the top and down,
	# a wide banked turn south, over a hill, banked turns west and back north up the middle, a U-turn,
	# down to the trims and home.
	["inverted_coaster_bat_glide", "Bat Glide", "inverted_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift*2", "slope_1_0:lift",
		"curve_small_r",
		"slope_0_m1", "slope_m1_m1*2", "slope_m1_0",
		"bank_0_r1", "curve_large_r_b1", "bank_r1_0",
		"slope_0_1", "slope_1_0",
		"bank_0_r1", "curve_medium_r_b1", "straight_r1", "curve_medium_r_b1", "straight_r1*5", "bank_r1_0",
		"curve_medium_l*2",
		"slope_0_m1", "slope_m1_0", "straight:brake:60", "straight*3",
		"curve_small_r*2",
	], 1, 0, 4],
	# A figure eight hanging under the rail: out of the station to the east and up to 11 m, north and
	# down, a steep banked U-turn, over a hill and under its own lift, the trims and home.
	["inverted_coaster_hang_eight", "Hang Eight", "inverted_coaster", [
		"free",
		"curve_small_r",
		"slope_0_1:lift", "slope_1_1:lift*3", "slope_1_0:lift",
		"curve_small_l",
		"slope_0_m1", "slope_m1_m1*3", "slope_m1_0", "straight",
		"bank_0_l1", "bank_l1_l2", "curve_medium_l_b2*2", "bank_l2_l1", "bank_l1_0",
		"slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0",
		"straight", "straight:brake:70*4", "straight*3",
		"curve_small_r", "straight*3", "curve_small_r",
	], 1, 0, 4],
	# The cheapest coaster of all, for a park with little cash: a lift to 7 m out of the station, a
	# U-turn, a drop and one hop on the way back past the station, a trim, a U-turn and a straight
	# run home. A little over 180 m, the shortest track that draws no warning. The station sits
	# halfway along: in Lantern Bay Boardwalk that made the join to the paths cheaper than with
	# the station at one end.
	["junior_coaster_penny_hill", "Penny Hill", "junior_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift",
		"curve_small_r*2",
		"slope_0_m1", "slope_m1_m1", "slope_m1_0",
		"slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0",
		"straight", "straight:brake:50", "curve_small_r*2", "straight*6",
	], 1, 0, 2],
	# The cheapest wooden coaster: a tall rectangle. A lift to 5 m beside the station, along the top,
	# down the far side, two trims and the long way home along the bottom. Small enough to fit beside
	# the paths of a crowded old fair.
	["wooden_coaster_plank_lane", "Plank Lane", "wooden_coaster", [
		"free",
		"slope_0_1:lift", "slope_1_0:lift", "curve_small_r", "straight*6", "curve_small_r",
		"slope_0_m1", "slope_m1_0", "straight*4", "straight:brake:70*2",
		"curve_medium_r", "straight*4", "curve_medium_r",
	], 1, 0, 3],
]
