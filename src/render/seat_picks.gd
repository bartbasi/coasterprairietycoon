# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The seat the ride camera takes for each choice on a flat ride, worked out
## once over the whole run by tests/render/seat_views.gd (picks=1) and kept
## here, so a phone does no ray casting at the start of a ride. Each entry:
## the model's seat count, then one seat per choice. A model not listed, or
## built with another seat count, falls back to the camera's own check.
## SHUT lists, per model with its seat count, the picked seats that look at
## the ride from close by while it stands between runs (a bucket at the
## bottom of its well facing the wall): the camera then waits over the ride.
## TURNS and DOWNS give, per model with its seat count, the look of each
## choice's seat in degrees: turned to the left from the seat's way, and
## tipped down. A seat facing out of the ride then still shows some of it.
## Made by tools/capture/seat_picks/picks.sh: run it again after a flat
## ride's seats or motion change (tools/capture/STUDIO.md).

const PICKS: Dictionary = {
	"airship_swing": [24, 0, 3, 6, 9, 12, 15, 18, 21],
	"balloon_rise": [24, 2, 6, 11, 16, 20, 21, 17, 19],
	"beetle_bowl": [20, 0, 2, 4, 6, 10, 12, 14, 16],
	"big_beat": [24, 0, 3, 5, 9, 11, 15, 18, 20],
	"big_wheel": [48, 0, 8, 9, 18, 26, 32, 36, 42],
	"black_hole": [40, 0, 5, 10, 15, 20, 25, 30, 36],
	"bumper_boats": [10, 0, 1, 2, 3, 5, 6, 7, 8],
	"bumper_cars": [20, 19, 2, 3, 10, 11, 12, 15, 17],
	"busy_bees": [12, 0, 1, 3, 4, 6, 7, 9, 10],
	"canyon_swing": [24, 0, 3, 6, 9, 12, 15, 18, 21],
	"carousel": [30, 1, 4, 10, 11, 15, 18, 21, 25],
	"caterpillar_dash": [20, 2, 3, 8, 10, 12, 14, 15, 16],
	"clockwork_titan": [32, 2, 6, 10, 14, 18, 22, 26, 30],
	"clockwork_whirl": [24, 0, 2, 6, 4, 13, 14, 18, 21],
	"comet_swings": [32, 0, 4, 8, 12, 16, 20, 24, 28],
	"crossfire": [40, 39, 31, 20, 22, 28, 33, 29, 34],
	"cyclone_disc": [28, 0, 2, 1, 17, 15, 19, 23, 3],
	"deep_dive": [24, 0, 3, 7, 8, 11, 4, 19, 20],
	"dock_crane": [24, 23, 22, 15, 16, 17, 18, 19, 21],
	"double_blast": [24, 0, 1, 11, 17, 18, 19, 16, 21],
	"dragon_chase": [24, 0, 3, 6, 9, 12, 15, 18, 21],
	"firebird": [32, 28, 24, 8, 12, 16, 20, 27, 31],
	"flip_gondola": [30, 8, 11, 13, 10, 12, 18, 21, 0],
	"flower_power": [24, 22, 5, 21, 9, 13, 16, 19, 1],
	"flying_carpet": [20, 18, 17, 12, 10, 11, 19, 15, 16],
	"freefall_tower": [16, 6, 3, 4, 5, 8, 9, 13, 14],
	"frog_hoppers": [8, 0, 3, 4, 7, 5, 6, 1, 2],
	"grand_carousel": [48, 46, 45, 16, 18, 24, 30, 36, 42],
	"gravity_garden": [36, 1, 4, 10, 11, 25, 30, 31, 34],
	"great_pendulum": [40, 5, 6, 7, 21, 14, 13, 3, 4],
	"gyro_rings": [8, 6, 3, 5, 2, 4, 7, 0, 1],
	"half_pipe_surf": [24, 6, 18, 7, 0, 19, 16, 20, 4],
	"hula_disc": [28, 26, 25, 7, 10, 12, 17, 20, 24],
	"ice_breaker": [40, 0, 5, 10, 15, 20, 25, 30, 35],
	"jellyfish_drift": [16, 1, 8, 4, 2, 10, 11, 13, 0],
	"kraken_tubs": [24, 9, 3, 6, 8, 12, 15, 18, 21],
	"lantern_wheel": [40, 0, 5, 10, 15, 20, 25, 30, 35],
	"lava_launcher": [16, 0, 2, 4, 6, 9, 10, 12, 14],
	"looping_ship": [20, 2, 3, 17, 16, 9, 14, 15, 0],
	"mantis_strike": [24, 21, 8, 9, 10, 11, 20, 18, 19],
	"meteor_strike": [36, 0, 5, 11, 12, 18, 23, 29, 30],
	"moon_hopper": [18, 0, 2, 3, 6, 9, 11, 12, 15],
	"motion_simulator": [8, 6, 5, 4, 7, 3, 0, 1, 2],
	"music_box": [16, 14, 4, 6, 8, 9, 10, 12, 13],
	"nova_wheel": [36, 0, 3, 17, 34, 32, 19, 33, 2],
	"observation_tower": [30, 10, 6, 7, 9, 8, 12, 11, 5],
	"orbit_works": [48, 0, 6, 5, 19, 20, 35, 1, 2],
	"propeller": [16, 13, 2, 3, 0, 12, 15, 14, 1],
	"red_planet": [32, 0, 4, 8, 12, 16, 20, 24, 28],
	"rising_ring": [40, 14, 7, 9, 17, 20, 18, 25, 38],
	"rocket_tower": [12, 10, 0, 2, 4, 6, 11, 9, 8],
	"rodeo_bulls": [16, 5, 2, 4, 6, 8, 10, 12, 14],
	"rolling_barrels": [16, 14, 0, 4, 5, 10, 11, 13, 1],
	"scorpion_sting": [20, 0, 2, 5, 7, 10, 12, 15, 17],
	"sea_serpent_spin": [40, 6, 20, 21, 7, 34, 35, 38, 39],
	"sky_hook": [6, 1, 5, 4, 0, 3, 2],
	"sky_needle": [36, 0, 3, 9, 13, 18, 22, 27, 31],
	"snap_jaws": [8, 0, 1, 2, 3, 4, 5, 6, 7],
	"snow_sleds": [24, 0, 1, 8, 20, 12, 2, 18, 21],
	"spin_drum": [24, 0, 3, 6, 9, 12, 15, 18, 21],
	"spinning_cups": [24, 2, 4, 10, 16, 17, 19, 20, 22],
	"storm_chasers": [24, 17, 5, 13, 21, 16, 19, 23, 1],
	"storm_king": [64, 0, 24, 25, 39, 40, 41, 48, 56],
	"swing_tower": [32, 0, 4, 8, 12, 16, 20, 24, 28],
	"swinging_ship": [32, 6, 7, 8, 11, 15, 20, 24, 25],
	"tesla_coils": [40, 39, 9, 12, 30, 13, 31, 0, 1],
	"thunder_claw": [24, 21, 22, 23, 8, 13, 16, 19, 20],
	"tugboat_rock": [16, 4, 5, 6, 7, 8, 11, 12, 15],
	"tumble_bench": [28, 0, 3, 7, 10, 13, 12, 1, 2],
	"twin_hammers": [16, 2, 13, 5, 10, 14, 1, 9, 6],
	"twisting_arm": [16, 14, 13, 11, 8, 1, 10, 2, 5],
	"umbrella_whirl": [16, 0, 3, 6, 9, 12, 14, 11, 13],
	"viper_pit": [30, 23, 9, 11, 21, 15, 17, 29, 27],
	"whale_tail": [24, 23, 22, 12, 13, 14, 15, 18, 21],
	"whirlwind_tower": [24, 0, 3, 6, 9, 12, 15, 18, 21],
	"windmill_wheel": [20, 0, 4, 5, 9, 10, 14, 15, 19],
	"wishing_well": [20, 1, 4, 5, 6, 9, 11, 14, 16],
}

const SHUT: Dictionary = {
	"crossfire": [40, 20],
	"lantern_wheel": [40, 0, 5, 10, 15, 20, 25, 30, 35],
	"motion_simulator": [8, 3, 0, 1, 2],
	"twisting_arm": [16, 1, 2, 5],
	"whirlwind_tower": [24, 0, 3, 6, 9, 12, 15, 18, 21],
	"wishing_well": [20, 1, 4, 5, 6, 9, 11, 14, 16],
}

const TURNS: Dictionary = {
	"airship_swing": [24, 35, 0, 35, 0, 35, 0, 35, 0],
	"balloon_rise": [24, 0, 0, 0, 0, 0, 0, 0, -35],
	"beetle_bowl": [20, 35, 35, 35, 35, 35, 35, 35, 35],
	"busy_bees": [12, 0, 35, 35, 0, 0, 0, 35, 0],
	"canyon_swing": [24, 70, 70, -70, 70, -70, 70, 70, 70],
	"clockwork_titan": [32, 110, 110, 110, 110, 110, 110, 110, 110],
	"clockwork_whirl": [24, 0, 0, 0, 0, -35, 0, 0, -35],
	"comet_swings": [32, 70, 70, 70, 70, 70, 70, 70, 70],
	"crossfire": [40, 110, -110, 70, 110, -110, -70, -35, -110],
	"cyclone_disc": [28, 0, 35, 35, -35, -35, 35, 35, 35],
	"deep_dive": [24, 0, 0, -35, 70, -70, 35, -35, 35],
	"double_blast": [24, 0, 0, 0, 0, 0, 0, -35, 70],
	"firebird": [32, 0, 0, 0, 0, -35, -35, 35, 35],
	"flip_gondola": [30, 0, -35, 0, -35, -35, -35, -35, -70],
	"flower_power": [24, -70, 70, -70, -70, 110, -70, 110, 110],
	"flying_carpet": [20, 0, 0, 0, 35, 35, -35, 70, 70],
	"freefall_tower": [16, 0, 35, 70, -70, 35, 35, -35, 35],
	"frog_hoppers": [8, -110, 110, 110, -110, 110, 110, 110, 110],
	"gravity_garden": [36, 70, 0, -70, -70, 70, -70, 0, 70],
	"great_pendulum": [40, 0, 0, 0, 0, 35, 0, -35, -35],
	"gyro_rings": [8, -110, 0, -70, 110, -70, -70, 0, 70],
	"half_pipe_surf": [24, 0, 0, 35, 0, 0, -35, 35, 35],
	"hula_disc": [28, -70, -70, -110, 110, -110, 110, -110, 110],
	"ice_breaker": [40, 35, 35, -35, -35, 35, 35, -35, -35],
	"jellyfish_drift": [16, 0, 0, 0, 35, 0, 35, 0, -70],
	"kraken_tubs": [24, -110, 0, 0, 0, 0, 0, 0, 0],
	"lantern_wheel": [40, -35, 35, 35, -35, -35, 35, 35, -35],
	"mantis_strike": [24, 0, -35, -35, 0, 0, 0, -70, -70],
	"meteor_strike": [36, 70, -70, -70, 70, 70, -70, -70, 70],
	"motion_simulator": [8, 0, 0, -35, 35, 70, -70, -70, 70],
	"music_box": [16, 0, 0, 0, 0, 0, 0, 0, 35],
	"observation_tower": [30, 0, 0, 0, 0, 0, 35, -35, 0],
	"propeller": [16, -35, -35, 35, 35, 0, 35, -70, 35],
	"rising_ring": [40, 0, 35, -70, -35, 0, -35, 110, -35],
	"rocket_tower": [12, 0, 35, 0, -35, 35, 35, 70, -70],
	"rodeo_bulls": [16, 0, 35, 70, 70, 70, 70, 35, 70],
	"rolling_barrels": [16, 0, -35, 0, -35, -35, 35, -35, 35],
	"scorpion_sting": [20, 110, 110, 110, 110, 110, 110, 110, 110],
	"sky_hook": [6, -35, 70, 70, -35, -35, 0],
	"sky_needle": [36, -35, -35, -35, -35, 70, 70, 70, 70],
	"snap_jaws": [8, 70, 70, 0, 70, 70, -70, 70, 70],
	"snow_sleds": [24, 0, 0, 0, 0, 0, 35, 35, 0],
	"spinning_cups": [24, 0, 35, 35, 70, 35, 35, -35, 0],
	"storm_chasers": [24, 0, 35, 35, 35, 0, -35, -35, 35],
	"storm_king": [64, 70, 70, 70, 70, 70, 70, 70, -70],
	"swinging_ship": [32, 0, 0, 35, 0, 35, 35, -35, 35],
	"tesla_coils": [40, 0, -35, 0, 0, 0, 35, 0, 35],
	"thunder_claw": [24, 0, 0, 0, 35, -35, 0, 0, 0],
	"tumble_bench": [28, 35, -35, -35, -35, -35, -35, -35, -35],
	"twin_hammers": [16, -70, -70, -70, -70, -70, -70, -70, -70],
	"twisting_arm": [16, 0, 35, -35, 35, -110, -35, -110, 70],
	"umbrella_whirl": [16, 70, 70, 70, 70, 35, 35, -35, 0],
	"viper_pit": [30, 0, 0, 0, 0, 0, 0, -110, 110],
	"whale_tail": [24, 70, 70, -70, -70, -70, -70, 70, 70],
	"whirlwind_tower": [24, -70, 70, 70, 70, -70, -70, 70, 70],
	"wishing_well": [20, -110, -70, 70, 70, 110, -110, 110, -110],
}

const DOWNS: Dictionary = {
	"busy_bees": [12, 15, 0, 0, 15, 15, 0, 0, 15],
	"cyclone_disc": [28, 15, 0, 0, 0, 0, 0, 0, 15],
	"dock_crane": [24, 15, 15, 15, 15, 15, 15, 15, 15],
	"flip_gondola": [30, 15, 0, 15, 0, 0, 15, 15, 0],
	"flower_power": [24, 15, 15, 15, 15, 0, 15, 0, 0],
	"freefall_tower": [16, 0, 0, 0, 0, 15, 15, 15, 15],
	"frog_hoppers": [8, 0, 0, 0, 0, 15, 15, 15, 15],
	"gravity_garden": [36, 0, 15, 0, 0, 0, 0, 15, 0],
	"great_pendulum": [40, 0, 0, 0, 0, 0, 15, 0, 0],
	"jellyfish_drift": [16, 15, 15, 15, 15, 15, 15, 15, 15],
	"lantern_wheel": [40, 15, 15, 15, 15, 15, 15, 15, 15],
	"mantis_strike": [24, 15, 0, 0, 15, 15, 15, 0, 0],
	"nova_wheel": [36, 0, 0, 0, 0, 0, 15, 15, 0],
	"observation_tower": [30, 0, 15, 15, 15, 15, 0, 0, 15],
	"propeller": [16, 0, 0, 0, 15, 0, 15, 0, 0],
	"rising_ring": [40, 15, 15, 15, 0, 15, 0, 0, 15],
	"rocket_tower": [12, 0, 0, 15, 0, 0, 0, 0, 0],
	"sea_serpent_spin": [40, 0, 0, 0, 0, 15, 15, 15, 15],
	"sky_needle": [36, 15, 15, 15, 15, 0, 0, 0, 0],
	"spinning_cups": [24, 0, 0, 0, 0, 0, 0, 0, 15],
	"tumble_bench": [28, 15, 15, 15, 15, 15, 15, 15, 15],
	"twisting_arm": [16, 0, 0, 0, 15, 0, 15, 0, 0],
	"umbrella_whirl": [16, 0, 0, 0, 0, 0, 0, 15, 0],
	"viper_pit": [30, 0, 0, 0, 0, 0, 0, 0, 15],
	"wishing_well": [20, 0, 15, 15, 15, 0, 0, 0, 0],
}


## The look of choice on a model with n seats: x the turn to the left, y the
## tip down, in degrees. Zero when the model has none.
static func look(model: String, n: int, choice: int) -> Vector2:
	return Vector2(_row_value(TURNS, model, n, choice), _row_value(DOWNS, model, n, choice))


static func _row_value(table: Dictionary, model: String, n: int, choice: int) -> float:
	var row: Variant = table.get(model)
	if not row is Array:
		return 0.0
	var list: Array = row
	if list.size() < 2 or int(list[0]) != n or choice < 0 or choice + 1 >= list.size():
		return 0.0
	return clampf(float(list[choice + 1]), -180.0, 180.0)


## True when the seat of a model with n seats is listed in SHUT.
static func shut_in(model: String, n: int, seat: int) -> bool:
	var row: Variant = SHUT.get(model)
	if not row is Array:
		return false
	var list: Array = row
	if list.is_empty() or int(list[0]) != n:
		return false
	for i: int in range(1, list.size()):
		if int(list[i]) == seat:
			return true
	return false


## The seat for choice on a model with n seats, or -1.
static func pick(model: String, n: int, choice: int) -> int:
	var row: Variant = PICKS.get(model)
	if not row is Array:
		return -1
	var list: Array = row
	if list.size() < 2 or int(list[0]) != n or choice < 0 or choice + 1 >= list.size():
		return -1
	var s: int = int(list[choice + 1])
	return s if s >= 0 and s < n else -1
