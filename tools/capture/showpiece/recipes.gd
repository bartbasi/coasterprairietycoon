# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Recipes of the showpiece designs for tools/capture/showpiece/make.gd. Each id is
## written once, by the first recipe that keeps every rule.

const MIN_E: float = 7.0
const MIN_I: float = 7.0
const TOP_LO: float = 24.0
const TOP_HI: float = 30.0
const MAX_ROWS: int = 35

## Quarter turn right and left, and U-turns, on banked curves: the large ones
## for a train at about 24 m/s, the medium ones on a crest at 14 m/s or less.
const Q_R: String = "bank_0_r1 bank_r1_r2 curve_large_r_b2 bank_r2_r1 bank_r1_0"
const U_L: String = "bank_0_l1 bank_l1_l2 curve_medium_l_b2 curve_medium_l_b2 bank_l2_l1 bank_l1_0"
const U_R: String = "bank_0_r1 bank_r1_r2 curve_medium_r_b2 curve_medium_r_b2 bank_r2_r1 bank_r1_0"

## Giga: a 64 m lift east, a drop and a banked turn, then every descent starts
## from a crest braked to 7 to 9 m/s, the turns sit on the crests, and the
## track climbs after the fast turn (a descent from a flat at 23 m/s floats
## riders below -1 g).
const GIGA: String = "free side:12 e:62 curve_medium_r lift:64 curve_medium_r down:28 " + Q_R + " raise:16 trims:9 " + U_L + " down:20 trims:17 raise:8 trims:7 " + U_R + " down:34 trims:8 block"

const RECIPES: Array = [
	["giga_coaster_highline_run", "Highline Run", "giga_coaster", GIGA],
	["storm_launch_squall_line", "Squall Line", "storm_launch", "free side:12 e:62 curve_medium_r lspeed:28 launch:7 trims:19 half_loop_up_r drop left turn launch:6 turn hill loop roll block trims:10"],
]
