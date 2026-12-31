# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every coaster type (ROSTER 2): a small circuit that suits the type, closed
## by the closing search, then the test lap with no stall, and ratings that
## fit the type. Each layout stays inside its type's height and speed limits.
##
## Every circuit is built the way a player would build it: the station heads
## east, the type's hills and elements follow, trim brakes slow the train for
## the turn home, a U-turn to the right brings it back west beside the
## station, more trim brakes slow it to 6 m/s, and Close circuit makes the
## last U-turn into the station.
##
## Heights of the catalog pieces used here, worked out from the catalog:
## gentle up from flat 3 m, each gentle straight 2 m, gentle to flat 2 m, so
## Fx.hill(n) climbs 5 + 2 n m and comes back down. Steep: gentle to steep
## 12 m, each steep straight 8 m, steep to gentle 8 m. Steep to vertical and
## back 16 m each, each vertical straight 8 m.
##
## Speeds are worked out with no losses as v^2 = v0^2 + 2 g h, g = 9.81. The
## chain lets a train go at the middle of its type's lift range.
##
## A 4 m trim brake straight slows the train at 5 m/s^2 (TrackRide
## BRAKE_DECEL), so it takes 2 x 5 x 4 = 40 off v^2. From v to the brake's
## speed u takes (v^2 - u^2) / 40 of them, rounded up. v is the speed
## TrackRide.guess() gives at the end of the track so far.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const G: float = 9.81
## The station's west end and the map (the largest a map can be): room for
## the layout east of it and for the last U-turn west of it.
const X0: int = 24
const Y0: int = 40
const MAP: int = 128
## The speed the trim brakes leave before Close circuit, in m/s: the same as
## the trim brakes Close circuit adds itself (TrackBuilder CLOSE_BRAKE_SPEED).
const HOME_SPEED: float = 6.0

## The turns home, each a U-turn to the right with the speed it is taken at.
## Flat medium curves (10 m) at 9 m/s: 81 / 10 = 8.1 m/s^2, 0.83 g.
const TURN_MEDIUM: Array = ["curve_medium_r", "curve_medium_r"]
const TURN_MEDIUM_SPEED: float = 9.0
## Medium curves banked 30 degrees at 11 m/s: 121 / 10 = 12.1 m/s^2 toward
## the bend. Sideways (12.1 cos 30 - 9.81 sin 30) / 9.81 = 0.57 g, into the
## seat (12.1 sin 30 + 9.81 cos 30) / 9.81 = 1.48 g.
const TURN_BANKED: Array = ["bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0"]
const TURN_BANKED_SPEED: float = 11.0
## Large curves banked 60 degrees at 17 m/s: 289 / 18 = 16.1 m/s^2.
## Sideways (16.1 cos 60 - 9.81 sin 60) / 9.81 = -0.05 g, into the seat
## (16.1 sin 60 + 9.81 cos 60) / 9.81 = 1.92 g.
const TURN_STEEP: Array = ["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"]
const TURN_STEEP_SPEED: float = 17.0
## A 5 m climb on the lift to a raised base: 3 m up to gentle, 2 m back to
## flat. A roll or corkscrew needs room under it for riders upside down.
const RAISE: Array = ["slope_0_1:lift", "slope_1_0:lift"]


## Builds a circuit for a type: ids heading east from the station, trim
## brakes down to turn_speed, the turn home, straights west until a few tiles
## short of the station, trim brakes down to HOME_SPEED, then Close circuit.
## x0 is the station's west end. Runs the test lap and prints what it
## measured. Returns the ride, or null.
## The park of the last _circuit().
var _last_park: Park


func _circuit(def_id: String, ids: Array, turn: Array, turn_speed: float, x0: int = X0) -> Ride:
	var p: Park = Fx.park(MAP)
	_last_park = p
	var r: Ride = Fx.layout(p, x0, Y0, 0, ids, false, true, def_id)
	assert_not_null(r, "%s: built" % def_id)
	if r == null:
		return null
	if not _brake(p, r, turn_speed) or Fx.layout_more(p, r, turn) == null:
		fail("%s: the turn home" % def_id)
		return null
	for i: int in MAP:
		var end: Vector2i = r.track.end_state(true)["tile"]
		if end.x <= x0 + 6:
			break
		if not p.execute(TrackArea.track_build(r.id, true, "straight")).ok:
			fail("%s: the way home at %s" % [def_id, end])
			return null
	if not _brake(p, r, HOME_SPEED):
		fail("%s: the brakes home" % def_id)
		return null
	var t0: int = Time.get_ticks_msec()
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	var ms: int = Time.get_ticks_msec() - t0
	assert_false(route.is_empty(), "%s: a closing route from %s" % [def_id, r.track.end_state(true)])
	if route.is_empty():
		return null
	var res: CommandResult = p.execute(route)
	assert_true(res.ok, "%s: the route builds: %s" % [def_id, res.error])
	assert_true(r.track.is_circuit_complete(), "%s: closed" % def_id)
	var ticks: int = Fx.run_test(p, r.id)
	print("    %s: %d pieces (route %d, %d ms), %d trains, test %d ticks, fail '%s'" % [def_id, r.track.segments.size() - 1, (route["commands"] as Array).size(), ms, r.track.train_count, ticks, r.test_fail])
	print("      ", Fx.describe(r.track.measurements))
	print("      E %.2f I %.2f N %.2f why %s" % [r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
	assert_eq(r.test_fail, "", "%s: the test lap passes" % def_id)
	assert_not_null(r.track.measurements, "%s: measured" % def_id)
	if r.test_fail != "" or r.track.measurements == null:
		return null
	return r


## Trim brakes at the front, enough to slow the train to speed: none when it
## is already that slow.
func _brake(p: Park, r: Ride, speed: float) -> bool:
	var v: float = r.track.end_speed()
	if v <= speed:
		return true
	for i: int in ceili((v * v - speed * speed) / 40.0):
		if not p.execute(TrackArea.track_build(r.id, true, "straight", "brake", roundi(speed * 10.0))).ok:
			return false
	return true


## A chain lift of n gentle straights, and the crest: 5 + 2 n m.
func _gentle_lift(n: int) -> Array:
	var out: Array = ["slope_0_1:lift"]
	out.append_array(Fx.times("slope_1_1:lift", n))
	out.append("slope_1_0:lift")
	return out


## Up steep to 3 + 12 + 8 n + 8 + 2 m, with or without the chain.
func _steep_up(n: int, lift: bool) -> Array:
	var mod: String = ":lift" if lift else ""
	var out: Array = ["slope_0_1" + mod, "slope_1_2" + mod]
	out.append_array(Fx.times("slope_2_2" + mod, n))
	out.append_array(["slope_2_1" + mod, "slope_1_0" + mod])
	return out


## Down steep by the same 25 + 8 n m.
func _steep_down(n: int) -> Array:
	var out: Array = ["slope_0_m1", "slope_m1_m2"]
	out.append_array(Fx.times("slope_m2_m2", n))
	out.append_array(["slope_m2_m1", "slope_m1_0"])
	return out


## The mouse layout: a 13 m chain lift, a block brake at the top, a hairpin
## of two tight turns (2 m radius) taken at the block's 2 m/s, 4 / 2 =
## 2 m/s^2 or 0.2 g sideways, and the drop back down beside the lift. Three
## blocks (station, lift top, block brake) let two cars run. The hairpin is
## the turn home: two straights between its turns put the way back three
## tiles over, so Close circuit can mirror it with two small curves. A climb
## on the chain that would slow the car for them is no way home: the chain
## goes only where the car would not get home without it.
func _mouse() -> Array:
	var ids: Array = _gentle_lift(4)
	ids.append_array(["straight:block", "curve_tight_r", "straight", "straight", "curve_tight_r"])
	ids.append_array(Fx.hill(4, false).slice(6))
	ids.append_array(Fx.times("straight", 2))
	return ids


## Ratings inside broad sane bounds: some fun, not off the scale.
func _sane(r: Ride, def_id: String) -> void:
	assert_true(r.excitement > 200, "%s: some excitement, %d" % [def_id, r.excitement])
	assert_true(r.intensity < 1000, "%s: intensity below extreme, %d" % [def_id, r.intensity])
	assert_true(r.nausea < 1000, "%s: nausea below extreme, %d" % [def_id, r.nausea])
	assert_true(r.track.measurements.g_lateral < 1.4, "%s: sideways push below too high, %.2f g" % [def_id, r.track.measurements.g_lateral])


## The first type, for comparison: a 19 m hill and a loop. v^2 = 4.5^2 +
## 2 x 9.81 x 19 = 393.0 at the foot, 19.8 m/s, what the medium loop was
## worked out for.
func test_looping_coaster() -> void:
	var ids: Array = Fx.hill(7)
	ids.append_array(["straight", "loop_medium_r", "straight"])
	var r: Ride = _circuit("looping_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "looping_coaster")
	assert_eq(r.track.measurements.inversions, 1)


## An 11 m hill: the chain lets go at 3 m/s (lift 2 to 4), so at the foot
## v^2 = 9 + 2 x 9.81 x 11 = 224.8, v = 15.0 m/s, under the type's 19 m/s.
## The junior coaster rates gentle: intensity below 5.
func test_junior_coaster() -> void:
	var ids: Array = Fx.hill(3)
	ids.append_array(Fx.times("straight", 2))
	var r: Ride = _circuit("junior_coaster", ids, TURN_BANKED, TURN_BANKED_SPEED)
	if r == null:
		return
	_sane(r, "junior_coaster")
	assert_true(r.intensity < 500, "gentle: intensity %d" % r.intensity)
	assert_true(r.track.measurements.top_speed < 18.0, "under 18 m/s")


## A 21 m hill, then an 11 m hill taken at speed for airtime. Foot of the
## first drop: v^2 = 4^2 + 2 x 9.81 x 21 = 428.0, v = 20.7 m/s. Over the
## second crest v^2 = 428.0 - 2 x 9.81 x 11 = 212.2, 14.6 m/s less losses.
func test_wooden_coaster() -> void:
	var ids: Array = Fx.hill(8)
	ids.append_array(Fx.hill(3, false))
	ids.append_array(Fx.times("straight", 2))
	var r: Ride = _circuit("wooden_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "wooden_coaster")
	assert_true(r.track.measurements.airtime > 0.0, "the second hill gives airtime")


## A 15 m hill: v^2 = 3.5^2 + 2 x 9.81 x 15 = 306.6, v = 17.5 m/s, well
## under the type's 27 m/s.
func test_mine_train() -> void:
	var ids: Array = Fx.hill(5)
	ids.append_array(Fx.times("straight", 2))
	var r: Ride = _circuit("mine_train", ids, TURN_BANKED, TURN_BANKED_SPEED)
	if r == null:
		return
	_sane(r, "mine_train")
	assert_true(r.track.measurements.top_speed < 18.0, "17.5 m/s less losses: %.1f" % r.track.measurements.top_speed)


## A 15 m hill, then two corkscrews, right and back left. At the first:
## v^2 = 4.5^2 + 2 x 9.81 x 15 = 314.6, v = 17.7 m/s less losses, where the
## corkscrew pushes sideways about 0.8 g at worst. Two inversions. The hill
## stands on a 5 m base (RAISE) so riders upside down stay over the ground.
func test_corkscrew_coaster() -> void:
	var ids: Array = RAISE.duplicate()
	ids.append_array(Fx.hill(5))
	ids.append_array(["straight", "corkscrew_r", "straight", "corkscrew_l", "straight"])
	var r: Ride = _circuit("corkscrew_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "corkscrew_coaster")
	assert_eq(r.track.measurements.inversions, 2, "two corkscrews, two inversions")


## The inverted coaster hangs: its station rail is 4 m over the platform,
## and every piece keeps the riders' feet over the ground. A 15 m hill from
## the 4 m rail, a corkscrew and an inline roll.
func test_inverted_coaster() -> void:
	var ids: Array = Fx.hill(5)
	ids.append_array(["straight", "corkscrew_r", "straight", "inline_roll_r", "straight"])
	var r: Ride = _circuit("inverted_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "inverted_coaster")
	assert_eq(r.track.segments[0].z_in, 4, "station rail 4 m over the platform")
	assert_eq(r.base_z, 0, "the platform, and so the gates, on the ground")
	assert_eq(r.track.measurements.inversions, 2)


## The swinging cars swing out in the turns, and riders feel the swing as
## the sideways part of the ride (RATINGS 2). A 13 m hill: v^2 = 4^2 + 2 x
## 9.81 x 13 = 271.1, 16.5 m/s at the foot. The unbanked medium turns at
## 9 m/s push 81 / 10 / 9.81 = 0.83 g sideways: the car swings out to
## atan(0.83) = 0.69 rad, inside its 1.2, and riders feel sin 0.69 = 0.64 g
## (a little more where the bend is sharpest). However far it swings, the
## swing alone never shows more than sin 1.2 = 0.93 g.
func test_suspended_coaster() -> void:
	var ids: Array = Fx.hill(4)
	ids.append_array(Fx.times("straight", 2))
	var r: Ride = _circuit("suspended_coaster", ids, TURN_MEDIUM, TURN_MEDIUM_SPEED)
	if r == null:
		return
	_sane(r, "suspended_coaster")
	var g: float = r.track.measurements.g_lateral
	assert_true(g > 0.55 and g < 0.93, "the cars swing out: %.2f g sideways" % g)


## A 15 m hill and its signature inline roll, hanging under the rail.
func test_flying_coaster() -> void:
	var ids: Array = Fx.hill(5)
	ids.append_array(["straight", "inline_roll_r", "straight"])
	var r: Ride = _circuit("flying_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "flying_coaster")
	assert_eq(r.track.measurements.inversions, 1)


## A 19 m hill into its signature loop, as the looping coaster does.
func test_standup_coaster() -> void:
	var ids: Array = Fx.hill(7)
	ids.append_array(["straight", "loop_medium_r", "straight"])
	var r: Ride = _circuit("standup_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "standup_coaster")
	assert_eq(r.track.measurements.inversions, 1)


## A 50 m lift and drop on long slope changes (the plain ones bend too hard
## at this speed), then a 30 m hill with long ends for airtime. The chain
## lets go at 6 m/s (lift 4 to 8). Up: flat to gentle 6 m, gentle to steep
## 24 m, steep to gentle 16 m, gentle to flat 4 m, all long. Down the same
## 50 m. Foot of the drop: v^2 = 6^2 + 2 x 9.81 x 50 = 1017.0, 31.9 m/s less
## losses. The hill climbs 6 + 2 x 10 + 4 = 30 m: over its crest
## v^2 = 1017.0 - 2 x 9.81 x 30 = 428.4, 20.7 m/s less losses, where the long
## crest lifts riders out of their seats: airtime.
func test_hyper_coaster() -> void:
	var ids: Array = ["slope_0_1_long:lift", "slope_1_2_long:lift", "slope_2_1_long:lift", "slope_1_0_long:lift"]
	ids.append_array(["slope_0_m1_long", "slope_m1_m2_long", "slope_m2_m1_long", "slope_m1_0_long"])
	ids.append("slope_0_1_long")
	ids.append_array(Fx.times("slope_1_1", 10))
	ids.append_array(["slope_1_0_long", "slope_0_m1_long"])
	ids.append_array(Fx.times("slope_m1_m1", 10))
	ids.append_array(["slope_m1_0_long", "straight"])
	var r: Ride = _circuit("hyper_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED, 10)
	if r == null:
		return
	_sane(r, "hyper_coaster")
	assert_true(r.track.measurements.airtime > 0.5, "airtime %.2f s" % r.track.measurements.airtime)
	assert_true(r.track.measurements.top_speed > 28.0, "fast: %.1f m/s" % r.track.measurements.top_speed)


## No chain: the launch fires the train to the type's launch_default,
## 20 m/s, at 12 m/s^2 (TrackRide LAUNCH_PUSH): from the station's 2 m/s
## that takes (20^2 - 2^2) / (2 x 12) = 16.5 m, about four of the six launch
## straights. Then a 15 m hill: v^2 = 400 - 2 x 9.81 x 15 = 105.7, 10.3 m/s
## less losses over the crest.
func test_launched_coaster() -> void:
	var ids: Array = Fx.times("straight:launch", 6)
	ids.append_array(Fx.hill(5, false))
	ids.append("straight")
	var r: Ride = _circuit("launched_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "launched_coaster")
	assert_true(r.track.measurements.top_speed > 19.0, "launched to speed: %.1f m/s" % r.track.measurements.top_speed)
	assert_true(r.track.measurements.top_speed < 21.5, "and no faster: %.1f m/s" % r.track.measurements.top_speed)


## A 59 m lift, a holding block brake at the top, and the drop straight over
## the edge: the edge piece takes the train from flat to vertical in one
## tile while the brake still holds it, then a vertical straight and long
## pull outs. Within ROSTER's intensity of 6.5 to 8.0.
func test_vertical_drop_coaster() -> void:
	# Lift to 3 + 24 + 2 x 8 + 8 + 3 x 2 + 2 = 59 m, a block brake, over the
	# edge (5 m), one vertical straight (8 m), and the pull out: vertical to
	# steep (16 m), steep to gentle, long (24 m), gentle to flat, long (6 m),
	# to the ground. 5 + 8 + 16 + 24 + 6 = 59 m.
	var ids: Array = ["slope_0_1:lift", "slope_1_2_long:lift"]
	ids.append_array(Fx.times("slope_2_2:lift", 2))
	ids.append_array(["slope_2_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight:block"])
	ids.append_array(["slope_0_m3", "slope_m3_m3", "slope_m3_m2", "slope_m2_m1_long", "slope_m1_0_long", "straight"])
	var r: Ride = _circuit("vertical_drop_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED, 10)
	if r == null:
		return
	var m: RideMeasurements = r.track.measurements
	# The block brake lets the train go at 2 m/s while any car is on it, so
	# it creeps over the edge. There the bend adds 2^2 x k / 9.81, under
	# 0.1 g, and riders feel g = cos(pitch), from 1 down to 0 at vertical.
	# Once the last car leaves the brake the train speeds up while its middle
	# is still on the last of the bend, which tapers out over most of the
	# piece. That lift takes three cars to about -0.3 g, against -1.4 g when
	# the train came to the vertical bend at 14 m/s off two slope pieces.
	assert_true(m.g_vertical_min > -0.5, "over the edge %.2f g" % m.g_vertical_min)
	# The bottom: from 2 m/s at 59 m, over about 87 m of rail with rolling
	# friction 0.12 m/s^2 and drag 0.0002 v^2 (about 0.12 at the mean v^2):
	# v^2 = 2^2 + 2 x 9.81 x 59 - 2 x 0.24 x 87 = 4 + 1158 - 42 = 1120,
	# v = 33.5 m/s. The middle of the train, where speed is measured, is a
	# little slower.
	assert_near(m.top_speed, 33.1, 1.0, "top speed")
	assert_near(m.biggest_drop, 59.0, 0.5, "the drop")
	# The hardest pull is near the end of the long gentle to flat bend. It
	# turns 0.4636 rad over 25.1 m, 0.0185 per m on average, and 0.0264 per m
	# in its steady middle (the easing takes 30 % of the length, so the
	# middle is 1 / 0.7 = 1.43 times the mean). At 33 m/s:
	# 33^2 x 0.0264 / 9.81 = 2.9, plus cos(pitch), near 1: about 3.9 g.
	assert_near(m.g_vertical_max, 3.9, 0.25, "the pull out")
	# Intensity by RATINGS 7 with b_I 0.4, from what was measured (about):
	# (3.9 - 1) + 2 x 0.35 + 2.5 x 0.83 + 1.5 x 33 / 58 + 59 / 99 + 0.4
	# = 2.9 + 0.70 + 2.08 + 0.85 + 0.60 + 0.4 = 7.5, inside ROSTER's
	# 6.5 to 8.0. Excitement stays under ROSTER's 6.5 to 8.0 on a layout this
	# plain (one drop and a turn home), as it does for the other types.
	assert_true(r.intensity >= 650 and r.intensity <= 800, "intensity %d" % r.intensity)
	assert_true(r.nausea >= 300 and r.nausea <= 450, "nausea %d" % r.nausea)
	assert_true(r.excitement > 500, "excitement %d" % r.excitement)
	assert_true(m.g_lateral < 1.4, "sideways %.2f g" % m.g_lateral)
	assert_true(m.top_speed < 40.0, "under 40 m/s: %.1f" % m.top_speed)


## The vertical drop element: from the flat, the edge; from a slope, a step
## back to the flat first. Types without vertical slopes do not offer it.
func test_vertical_drop_element() -> void:
	var p: Park = Fx.park(MAP)
	var id: int = Fx.start(p, X0, Y0, 0, 1, 6, "vertical_drop_coaster")
	assert_true(id > 0, "station")
	var names: PackedStringArray = PackedStringArray()
	for item: Variant in TrackBuilder.options(p, id, true)["elements"]:
		names.append(str((item as Dictionary)["id"]))
	assert_true(names.has("vertical_drop"), "offered: %s" % names)
	var cmd: Dictionary = TrackBuilder.next_piece(p, id, true, {"element": "vertical_drop"})
	assert_eq(str(cmd.get("piece", "")), "slope_0_m3", "the edge from the flat")
	assert_true(p.execute(TrackArea.track_build(id, true, "slope_0_1")).ok, "a gentle slope")
	cmd = TrackBuilder.next_piece(p, id, true, {"element": "vertical_drop"})
	assert_eq(str(cmd.get("piece", "")), "slope_1_0", "back to the flat first")
	var other: int = Fx.start(p, X0, Y0 + 20, 0, 1, 6, "looping_coaster")
	for item: Variant in TrackBuilder.options(p, other, true)["elements"]:
		assert_ne(str((item as Dictionary)["id"]), "vertical_drop", "not on a looping coaster")


## Single cars on the mouse layout: two run at once.
func test_wild_mouse() -> void:
	var r: Ride = _circuit("wild_mouse", _mouse(), [], HOME_SPEED)
	if r == null:
		return
	_sane(r, "wild_mouse")
	assert_eq(r.track.train_count, 2, "two cars run on three blocks")


## The same layout with spinning cars: the spin adds nausea over the mouse.
func test_spinning_coaster() -> void:
	var r: Ride = _circuit("spinning_coaster", _mouse(), [], HOME_SPEED)
	var mouse: Ride = _circuit("wild_mouse", _mouse(), [], HOME_SPEED)
	if r == null or mouse == null:
		return
	_sane(r, "spinning_coaster")
	assert_true(r.nausea > mouse.nausea, "spinning %d over mouse %d nausea" % [r.nausea, mouse.nausea])


## A 15 m hill and the banked turns the bobsled must use: it has no flat
## curves.
func test_bobsled_coaster() -> void:
	var ids: Array = Fx.hill(5)
	ids.append_array(Fx.times("straight", 2))
	var r: Ride = _circuit("bobsled_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "bobsled_coaster")


## A 15 m hill on the 5 m base and its signature inline roll.
func test_outrider_coaster() -> void:
	var ids: Array = RAISE.duplicate()
	ids.append_array(Fx.hill(5))
	ids.append_array(["straight", "inline_roll_r", "straight"])
	var r: Ride = _circuit("outrider_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "outrider_coaster")
	assert_eq(r.track.measurements.inversions, 1)


## A 21 m hill on the 5 m base and its signature inline roll: v^2 = 4^2 +
## 2 x 9.81 x 21 = 428.0, 20.7 m/s at the foot.
func test_hybrid_coaster() -> void:
	var ids: Array = RAISE.duplicate()
	ids.append_array(Fx.hill(8))
	ids.append_array(["straight", "inline_roll_r", "straight"])
	var r: Ride = _circuit("hybrid_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	_sane(r, "hybrid_coaster")
	assert_eq(r.track.measurements.inversions, 1)


## A 15 m hill: v^2 = 3.5^2 + 2 x 9.81 x 15 = 306.6, v = 17.5 m/s, well
## under the type's 26 m/s.
func test_water_coaster() -> void:
	var ids: Array = Fx.hill(5)
	ids.append_array(Fx.times("straight", 2))
	var r: Ride = _circuit("water_coaster", ids, TURN_BANKED, TURN_BANKED_SPEED)
	if r == null:
		return
	_sane(r, "water_coaster")


## A launch at least a train long is a block boundary (DESIGN 10.6): a train
## waits on it, stopped, until the block ahead is clear, and the launch then
## fires from a standstill. Six launch straights are 24 m, more than the
## train (5 cars x 2.5 m = 12.5 m). With a block brake on the hill top that
## makes three blocks, so two trains may run (blocks less one); without the
## launch boundary it would be one.
func test_a_long_launch_holds_a_train() -> void:
	var ids: Array = Fx.times("straight:launch", 6)
	ids.append_array(["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight:block"])
	ids.append_array(["slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight"])
	var r: Ride = _circuit("launched_coaster", ids, TURN_STEEP, TURN_STEEP_SPEED)
	if r == null:
		return
	assert_true(r.track.train_length() <= 24.0, "the train fits on the launch")
	assert_eq(r.track.block_count(), 3, "station, launch and block brake")
	assert_eq(r.track.max_trains(), 2, "two trains")
	var p: Park = _last_park
	assert_true(p.execute(TrackArea.track_trains(r.id, 2, r.track.cars)).ok, "two trains")
	var ticks: int = Fx.run_test(p, r.id)
	print("    two trains: test %d ticks, fail '%s'" % [ticks, r.test_fail])
	assert_eq(r.test_fail, "", "two trains run clean")
	assert_eq(r.track.trains.size(), 2, "both ran")
