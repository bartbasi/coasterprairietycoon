# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackRatings
extends RefCounted
## Excitement, intensity and nausea of a tracked ride from its test lap, with
## the why lines (RATINGS 4 to 11). Only +, -, *, /, min and max, in double
## precision, so every platform gets the same hundredths.
##
## The positive why lines compare each excitement term after the type's
## multiplier and the force, short and dull factors, which is how the worked
## examples in RATINGS 14 read (14.3 lists no positive line although its raw
## inversion term passes).

## The rating constants of a type, read from its track dictionary.
const KEYS: PackedStringArray = ["a_e", "b_e", "a_i", "b_i", "a_n", "b_n"]
## Past these the why lines warn (RATINGS 8.1): the most vertical g, the
## least vertical g and the most sideways g of the test lap.
const G_UP_LIMIT: float = 4.5
const G_DOWN_LIMIT: float = -1.0
const G_LAT_LIMIT: float = 1.4


static func sat(x: float, k: float) -> float:
	var v: float = maxf(0.0, x)
	return v / (v + k)


## Hundredths, rounded half up (RATINGS 1).
static func hundredths(x: float) -> int:
	return int(floorf(x * 100.0 + 0.5 + 1.0e-9))


## {"excitement", "intensity", "nausea"} in hundredths, "why" lines, and
## "terms" for tests. consts holds a_e to b_n and may hold "no_dull_check"
## and "backwards" (riders face backwards: BACKWARDS_E and BACKWARDS_N go
## in with b_e and b_n).
## bonus is B (RATINGS 9), 0 before Phase 3.
static func compute(m: RideMeasurements, consts: Dictionary, bonus: float = 0.0) -> Dictionary:
	var a_e: float = _c(consts, "a_e", 1.0)
	var back: bool = consts.get("backwards", false) == true
	var b_e: float = _c(consts, "b_e", 0.0) + (BACKWARDS_E if back else 0.0)
	var a_i: float = _c(consts, "a_i", 1.0)
	var b_i: float = _c(consts, "b_i", 0.0)
	var a_n: float = _c(consts, "a_n", 1.0)
	var b_n: float = _c(consts, "b_n", 0.0) + (BACKWARDS_N if back else 0.0)
	var v_max: float = m.top_speed
	var v_avg: float = m.average_speed
	var g_hi: float = m.g_vertical_max
	var g_lo: float = m.g_vertical_min
	var g_lat: float = m.g_lateral
	var air: float = m.airtime
	var drops: int = m.drops
	var h_max: float = m.biggest_drop
	# A full turn of seats that flip on their own counts like an inversion in
	# E and N. I keeps the track's own: the forces are the track's.
	var inv: int = m.inversions + m.flips
	var track_inv: int = m.inversions
	var big_l: float = m.length
	var big_t: float = maxf(1.0, m.lap_time)
	var e1: float = 2.0 * sat(v_max, 20.0)
	var e2: float = 1.0 * sat(v_avg, 12.0)
	var e3: float = 1.5 * sat(h_max, 25.0)
	var e4: float = 0.12 * float(mini(drops, 10))
	var e5: float = 2.0 * sat(air, 4.0)
	var e6: float = 1.6 * sat(float(inv), 3.0)
	var e7: float = 1.0 * sat(big_t, 60.0)
	var e8: float = 0.6 * minf(g_lat, 1.2) / 1.2
	var e9: float = 0.5 * clampf((g_hi - 1.5) / 2.0, 0.0, 1.0)
	# The splash: a boat that hits a splash pool fast, nothing at the
	# current's pace (5 m/s or less), all of it from 15 m/s.
	var e10: float = 0.5 * clampf((m.splash_speed - 5.0) / 10.0, 0.0, 1.0)
	var e_raw: float = e1 + e2 + e3 + e4 + e5 + e6 + e7 + e8 + e9 + e10
	# X is how far the forces go past what riders take well (RATINGS 8.1): it
	# cuts excitement and adds to intensity (I7), so a wild layout stays wild.
	var x: float = maxf(0.0, g_hi - 4.5) + 1.5 * maxf(0.0, -g_lo - 1.0) + 2.0 * maxf(0.0, g_lat - 1.4)
	var i_raw: float = maxf(0.0, g_hi - 1.0) + 1.0 * maxf(0.0, -g_lo) + 1.5 * g_lat + 1.5 * sat(v_max, 25.0) + 1.5 * sat(float(track_inv), 4.0) + 1.0 * sat(h_max, 40.0) + 2.0 * x
	var n_raw: float = 1.5 * g_lat + 1.5 * sat(float(inv), 3.0) + 1.0 * maxf(0.0, -g_lo) + 0.5 * maxf(0.0, g_hi - 1.0) + 0.5 * sat(big_t, 90.0)
	var f_force: float = maxf(0.3, 1.0 - 0.25 * x)
	var f_short: float = minf(1.0, big_t / 35.0) * minf(1.0, big_l / 180.0)
	var dull: bool = h_max < 4.0 and inv == 0 and air < 0.3 and not CommandInput.get_bool(consts, "no_dull_check")
	var f_dull: float = 0.6 if dull else 1.0
	var e_core: float = (e_raw * a_e + b_e) * f_force * f_short * f_dull
	var e: int = hundredths(clampf(e_core + bonus, 0.0, 10.0))
	var i: int = hundredths(clampf(i_raw * a_i + b_i, 0.0, 15.0))
	var n: int = hundredths(clampf(n_raw * a_n + b_n, 0.0, 10.0))
	# Why lines: the three largest positive terms that pass, then warnings.
	var scale: float = a_e * f_force * f_short * f_dull
	var good: Array[Array] = []
	if e1 * scale >= 1.2:
		good.append([e1 * scale, "High top speed (%.1f m/s)" % v_max])
	if e3 * scale >= 0.9:
		good.append([e3 * scale, "Big drop (%d m)" % roundi(h_max)])
	if e4 * scale >= 0.84:
		good.append([e4 * scale, "Lots of drops (%d)" % drops])
	if e5 * scale >= 0.8:
		good.append([e5 * scale, "Strong airtime (%.1f s)" % air])
	if e6 * scale >= 0.8:
		good.append([e6 * scale, "Plenty of inversions (%d)" % inv])
	if e7 * scale >= 0.55:
		good.append([e7 * scale, "A good long ride (%d s)" % roundi(big_t)])
	if e10 * scale >= 0.35:
		good.append([e10 * scale, "A big splash (%d m/s)" % roundi(m.splash_speed)])
	# Stable: equal values keep their table order.
	var lines: PackedStringArray = PackedStringArray()
	for pick: int in mini(3, good.size()):
		var best: int = -1
		for j: int in good.size():
			if best < 0 or float(good[j][0]) > float(good[best][0]):
				best = j
		lines.append(str(good[best][1]))
		good.remove_at(best)
	if back:
		lines.append("Riders face backwards")
	if g_hi > G_UP_LIMIT:
		var families: Variant = consts.get("families")
		var longer: bool = families is Array and ((families as Array).has("long_slope") or (families as Array).has("long9_slope") or (families as Array).has("xlong_slope") \
				or (families as Array).has("xxlong_slope"))
		lines.append("Vertical forces too high (%.1f g)%s" % [g_hi, ": use the long slope pieces at the bottom of drops" if longer else ""])
	if g_lo < G_DOWN_LIMIT:
		lines.append("Negative g too strong (%.1f g)" % g_lo)
	if g_lat > G_LAT_LIMIT:
		lines.append("Lateral forces too high (%.1f g)" % g_lat)
	if big_t < 35.0:
		lines.append("Ride is too short (%d s)" % roundi(big_t))
	if big_l < 180.0:
		lines.append("Track is too short (%d m)" % roundi(big_l))
	if dull:
		lines.append("Nothing much happens: no real drop, no inversion, no airtime")
	if i > 990:
		lines.append("Too intense for any guest")
	elif i > 880:
		lines.append("Only daredevils will ride this")
	if n > 750:
		lines.append("Most guests would feel sick")
	elif n > 550:
		lines.append("Many guests would feel sick")
	return {
		"excitement": e, "intensity": i, "nausea": n, "why": lines,
		"terms": {"e_raw": e_raw, "i_raw": i_raw, "n_raw": n_raw, "e_core": e_core, "f_force": f_force, "f_short": f_short, "f_dull": f_dull},
	}


## What facing backwards adds, with the type's b_e and b_n.
const BACKWARDS_E: float = 0.3
const BACKWARDS_N: float = 0.4


static func _c(consts: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = consts.get(key)
	if (v is float or v is int) and is_finite(float(v)):
		return float(v)
	return fallback
