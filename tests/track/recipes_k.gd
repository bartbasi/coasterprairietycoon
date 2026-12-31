# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Recipes of the designs of pack k, the eight medium tracked rides, in the
## same form as RECIPES in make_designs.gd: id, name, coaster type, recipe.
## make_designs.gd reads them after its own.

const RECIPES: Array = [
	# Sleds down a low steel trough: a lift to 11 m, a drop, then two small hills with a raised turn after each.
	["toboggan_run_birch_slide", "Birch Slide", "toboggan_run", [
		"free", "slope_0_1:lift", "slope_1_1:lift*3", "slope_1_0:lift", "curve_medium_r*2", "slope_0_m1",
		"slope_m1_m1*3", "slope_m1_0", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_0_1",
		"slope_1_1", "slope_1_0", "curve_medium_l*2", "slope_0_m1", "slope_m1_m1", "slope_m1_0",
		"slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_0_1", "slope_1_0",
		"curve_medium_r*2", "slope_0_m1", "slope_m1_0", "straight:brake:60*2", "curve_medium_r",
		"straight", "curve_medium_l", "curve_small_r*2", "curve_small_l*2", "curve_small_r*2",
		"straight",
	]],
	# Cycles on a slim rail: a climb, a swoop, then long hills over a field.
	["treetop_cycles_nest_tour", "Nest Tour", "treetop_cycles", [
		"free", "slope_0_1:lift", "slope_1_1:lift*3", "slope_1_0:lift", "curve_large_r*2", "slope_0_m1",
		"slope_m1_m1*3", "slope_m1_0", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_0_1",
		"slope_1_0", "curve_large_l*2", "slope_0_m1", "slope_m1_0", "slope_0_1", "slope_1_0",
		"slope_0_m1", "slope_m1_0", "slope_0_1", "slope_1_0", "curve_medium_r*2", "slope_0_m1",
		"slope_m1_0", "slope_0_1", "slope_1_0", "curve_small_r", "straight", "curve_small_l",
		"slope_0_m1", "slope_m1_0", "curve_large_r", "straight*2", "curve_large_r", "curve_large_l",
		"straight", "curve_medium_r",
	]],
	# Four horses over the hedges: a lift, one long drop, then gallop hills along the far side.
	["steeple_chase_hedgerow_run", "Hedgerow Run", "steeple_chase", [
		"free", "slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift", "curve_small_r*2", "slope_0_m1",
		"slope_m1_m1*4", "slope_m1_0", "straight:brake:150", "bank_0_l1", "curve_large_l_b1*2",
		"bank_l1_0", "bank_0_r1", "curve_large_r_b1*2", "bank_r1_0", "straight:brake:120", "straight*17",
		"bank_0_r1", "curve_large_r_b1", "bank_r1_0", "straight:brake:70*2", "straight*11", "bank_0_r1",
		"curve_small_r_b1", "bank_r1_0", "straight*16",
	]],
	# Carts down the plank road: tight turns first, then hills, wild bends all the way.
	["soapbox_derby_hay_bale_dash", "Hay Bale Dash", "soapbox_derby", "tight e:45 n:10 s:26 h:31 side:12 crest:10 lift:11 turn drop turn hill turn hill"],
	# The dragon runs its laps: a lift, a slow drop and three humps for its back.
	["dragon_family_ember_laps", "Ember Laps", "dragon_family", "free lift:12 turn drop hill:5 rturn hill:4 rturn hill:3 rturn"],
	# Bikes with sidecars: a short lift, a drop, a low launch and the hills after it.
	["sidecar_coaster_kerb_crawler", "Kerb Crawler", "sidecar_coaster", "tight e:46 n:8 s:33 h:38 lift:11 turn drop lspeed:22 launch:3 turn hill turn hill hill"],
	# Boats rock in the bends: one lift, a drop and wide bends between low hills.
	["swing_boats_cradle_row", "Cradle Row", "swing_boats", [
		"free", "slope_0_1:lift", "slope_1_1:lift*4", "slope_1_0:lift", "curve_large_r*2", "slope_0_m1",
		"slope_m1_m1*4", "slope_m1_0", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0",
		"curve_large_l*2", "slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "straight:brake:140",
		"curve_medium_r*2", "slope_0_1", "slope_1_1", "slope_1_0", "curve_large_r", "curve_large_l",
		"curve_small_r", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight*2", "curve_large_r",
		"straight*4", "straight:brake:30",
	]],
	# Bamboo rafts: a lift, a slide down into the splash pool and a raised turn home.
	["bamboo_rapids_green_slide", "Green Slide", "bamboo_rapids", [
		"free", "slope_0_1:lift", "slope_1_1:lift*3", "slope_1_0:lift", "curve_large_r*2", "slope_0_m1",
		"slope_m1_m1*3", "slope_m1_0", "splash_pool", "curve_large_l*3", "curve_medium_r",
		"curve_large_l*3", "curve_small_r", "curve_medium_r", "curve_medium_l", "curve_small_r*2",
	]],
]
