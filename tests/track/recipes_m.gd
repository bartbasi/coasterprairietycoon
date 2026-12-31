# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Recipes of the designs of pack m (twin spike, trapdoor, somersault and
## backwards coasters). RECIPES are in the form of make_designs.gd and are
## read by it. SHUTTLE is read by make_shuttle_m.gd: an open track out and
## back, which the layout maker cannot build.

const RECIPES: Array = [
	# A 46 m lift (a long first piece makes the height even), a small turn, the deck tips and the train falls straight down 28 m into the pit,
	# then a pull out with the long foot (3.7 g, where the plain foot gave 4.5 g) that ends level at the platform, and trim brakes.
	["trapdoor_coaster_trapdoor_tumble", "Trapdoor Tumble", "trapdoor_coaster", "free lift:46 curve_small_r*2 straight:block tilt_drop slope_m3_m2 slope_m2_m1 slope_m1_0_long straight:brake:120*8"],
	# Riders face backwards: a 32 m lift, a drop, a loop, a hill and a turn home. The last turn home leans (lane lean).
	["backwards_coaster_moonwalk_loop", "Moonwalk Loop", "backwards_coaster", "tight e:38 n:5 s:28 h:32 lift:32 turn drop loop turn hill homev:14 lane lean"],
	# Wing seats turn head over heels on the drops. One train, and the lift runs at 5.5 m/s, not the type's 6 (sixth item):
	# the stored design has it so, and it rates 7.36 that way, 6.96 at 6 m/s.
	["somersault_coaster_cartwheel_hop", "Cartwheel Hop", "somersault_coaster", "tight e:38 n:5 s:28 h:32 lift:32 turn drop hill turn hill homev:14", 1, 55],
]

## id, name, coaster type, words, launch speed in m/s.
const SHUTTLE: Array = [
	["twin_spike_double_needle", "Double Needle", "twin_spike", [
		"straight:launch*3", "slope_0_1", "slope_1_2", "slope_2_3", "slope_3_3",
		"back", "straight:brake:30*7", "bank_0_r1", "bank_r1_r2", "curve_large_r_b2*2", "bank_r2_r1", "bank_r1_0",
		"slope_0_1", "slope_1_2", "slope_2_3", "slope_3_3", "finish",
	], 23.0],
]
