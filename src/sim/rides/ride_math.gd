# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideMath
extends RefCounted
## Pure rules for rides: flat ride ratings (RATINGS 12), why lines
## (RATINGS 11), appeal (RATINGS 13), reliability and breakdown chance
## (DESIGN 9.9), guest slots (DESIGN 7.4) and fair prices (ECONOMY 4).
## Ratings are hundredths, money is cents.

@warning_ignore_start("integer_division")

## Guest thrill classes (DESIGN 7.3): share in percent, i_hi range in hundredths.
const THRILL_SHARE: Array[int] = [15, 35, 35, 15]
const THRILL_LO: Array[int] = [250, 450, 700, 880]
const THRILL_HI: Array[int] = [450, 700, 880, 990]
## Nausea classes: share in percent and the highest ride nausea accepted.
const NAUSEA_SHARE: Array[int] = [30, 40, 20, 10]
const NAUSEA_LIMIT: Array[int] = [350, 550, 750, 990]


## Rounds half up to a whole number (RATINGS 1).
static func round_half_up(value: float) -> int:
	return int(floorf(value + 0.5))


## Flat ride ratings in hundredths: [E, I, N] (RATINGS 12). bonus is B in
## hundredths, 0 before Phase 3.
static func flat_ratings(def: RideDef, duration_s: int, power: int, bonus: int = 0) -> PackedInt32Array:
	var m_dur: float = 1.0
	if def.mode == "timed" or def.mode == "power" or def.mode == "boat_hire":
		var d_def: float = maxf(1.0, float(def.duration_default))
		m_dur = 0.85 + 0.15 * minf(2.0, float(duration_s) / d_def)
	var m_pow: float = 1.0
	var i_pow: float = 1.0
	# Timed rides take the power too, as their program (FEATURES F2). At the
	# default 3 both factors are exactly 1.
	if def.mode == "power" or def.mode == "timed":
		m_pow = 1.0 + 0.08 * float(power - 3)
		i_pow = 1.0 + 0.12 * float(power - 3)
	var e: float = clampf(float(def.excitement) / 100.0 * m_dur * m_pow + float(mini(bonus, 80)) / 100.0, 0.0, 10.0)
	var i: float = clampf(float(def.intensity) / 100.0 * i_pow, 0.0, 15.0)
	var n: float = clampf(float(def.nausea) / 100.0 * i_pow, 0.0, 10.0)
	return PackedInt32Array([round_half_up(e * 100.0), round_half_up(i * 100.0), round_half_up(n * 100.0)])


## Condition lost in one cycle of a flat ride at this power (FEATURES F2):
## the definition's wear × (1 + 0.15 × (power − 3)). The fraction is spread
## exactly over the runs: run number `runs` (counted from 0) takes
## (runs + 1) × w × f / 100 − runs × w × f / 100 in whole numbers, so the
## total after n runs is n × w × f / 100 rounded down and Wild is felt even
## at small wear. At power 3 it is exactly the wear, as before.
static func flat_wear(def_wear: int, power: int, runs: int = 0) -> int:
	if power == 3 or def_wear <= 0:
		return def_wear
	var per_hundred: int = def_wear * (100 + 15 * (power - 3))
	var n: int = maxi(0, runs)
	return (n + 1) * per_hundred / 100 - n * per_hundred / 100


## The warning lines that depend only on I and N (RATINGS 11, X07 to X10).
## Flat rides show these; tracked rides get their full list from the track.
static func warning_lines(intensity: int, nausea: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if intensity > 990:
		out.append("Too intense for any guest")
	elif intensity > 880:
		out.append("Only daredevils will ride this")
	if nausea > 750:
		out.append("Most guests would feel sick")
	elif nausea > 550:
		out.append("Many guests would feel sick")
	return out


## "Suits about p% of guests" (RATINGS 11). -1 while the ratings are unknown.
static func suits_percent(intensity: int, nausea: int) -> int:
	if intensity < 0 or nausea < 0:
		return -1
	var p_i: float = 0.0
	for c: int in THRILL_SHARE.size():
		var lo: int = THRILL_LO[c]
		var hi: int = THRILL_HI[c]
		var share: float = float(THRILL_SHARE[c]) / 100.0
		if intensity <= lo:
			p_i += share
		elif intensity < hi:
			p_i += share * float(hi - intensity) / float(hi - lo)
	var p_n: float = 0.0
	for c: int in NAUSEA_SHARE.size():
		if NAUSEA_LIMIT[c] >= nausea:
			p_n += float(NAUSEA_SHARE[c]) / 100.0
	return round_half_up(100.0 * p_i * p_n)


## Age multiplier in hundredths (RATINGS 13).
static func age_factor(age_months: int) -> int:
	if age_months <= 2:
		return 110
	if age_months <= 11:
		return 100
	if age_months <= 23:
		return 95
	if age_months <= 47:
		return 90
	if age_months <= 95:
		return 82
	return 75


## E_app in hundredths: E times the age multiplier times the weather
## multiplier in thousandths (RATINGS 13), rounded. -1 while E is unknown.
## With weather 1000 the result is the same as the age rule alone.
static func appeal(excitement: int, age_months: int, weather: int = 1000) -> int:
	if excitement < 0:
		return -1
	return (excitement * age_factor(age_months) * weather + 50000) / 100000


## Fair ride price in cents (ECONOMY 4.2).
static func fair_ride_price(appeal_h: int, admission: String) -> int:
	if appeal_h < 0:
		return 0
	var fair: int = 80 + 140 * appeal_h / 100
	if admission == "both":
		fair /= 2
	return fair


## 90% of a fair value, rounded down to the price step (ECONOMY 4.5).
static func suggested(fair: int, step: int) -> int:
	return (fair * 90 / 100) / step * step


## Age takes 0.3 points of reliability a month, at most 8 points (DESIGN
## 9.9), in tenths. The most was 30 points until 2026-12-24, and parks run
## with care lost a third of their rides to breakdowns by year 8.
const AGE_LOSS_MAX_TENTHS: int = 80


## Current reliability in percent (DESIGN 9.9).
static func reliability(base: int, age_months: int) -> int:
	return (base * 10 - mini(AGE_LOSS_MAX_TENTHS, 3 * age_months)) / 10


## Breakdown chance per cycle in millionths (DESIGN 9.9), for one train of n.
static func breakdown_chance(reliability_pct: int, condition: int, trains: int) -> int:
	var p: int = (100 - reliability_pct) * (300 + 14 * (100 - condition)) * 10
	return p / maxi(1, trains)


## Guest slot table value in hundredths of a slot, by category (DESIGN 7.4).
static func slot_table(category: String, excitement: int) -> int:
	match category:
		"coaster":
			return 8000 + 15 * excitement
		"thrill", "water":
			return 5000 + 8 * excitement
		"transport":
			return 4000
	return 4000 + 8 * excitement


## Slots for an open ride: the smaller of the table value and three quarters
## of the capacity, rounded down, times 1.3 while young (DESIGN 7.4).
static func slots(category: String, excitement: int, capacity: int, young: bool) -> int:
	if excitement < 0:
		return 0
	var value: int = mini(slot_table(category, excitement), capacity * 75) / 100
	if young:
		value = value * 13 / 10
	return value
