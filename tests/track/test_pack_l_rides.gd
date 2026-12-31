# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pack l's ready designs, each placed on the track designer's field the way
## a player places a saved design: rated inside its window, with the top
## speed worked out by hand, and run with every train it can take. The type
## list and the aims are in test_pack_l.gd; a type whose design is "" has
## none yet and is skipped.

const L: GDScript = preload("res://tests/track/test_pack_l.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12
const TEST_LIMIT: int = 20000
## Each design rates within this much of its type's aims.
const WINDOW: float = 0.3
## Nothing in the pack is more intense than this: past 8.8 nearly every
## guest refuses.
const MOST_INTENSE: float = 8.6
## The measured top speed may differ this much from the one worked out by
## hand: the working treats the train as one point, the simulation as a row
## of cars.
const SPEED_SLACK: float = 0.8
## Why lines a player would find odd on a ready design (as in
## test_track_designs.gd).
const WARNINGS: PackedStringArray = ["Vertical forces", "Negative g", "Lateral forces", "Ride is too short", "Track is too short",
	"Nothing much happens", "Too intense", "Only daredevils", "Most guests", "Many guests"]

var _park: Park
## Tested rides by design id, shared by the tests that only read them.
static var _tested: Dictionary = {}


## Each design rates within WINDOW of its type's aims and never over
## MOST_INTENSE, with no force past what riders take well (4.5 g into the
## seat, 1.0 g out of it, 1.4 g to the side) and no odd why line.
func test_each_design_rates_in_its_window() -> void:
	for row: Array in L.TYPES:
		if str(row[1]) == "":
			continue
		var r: Ride = _shared(str(row[1]))
		if r == null:
			continue
		var m: RideMeasurements = r.track.measurements
		var e: float = r.excitement / 100.0
		var i: float = r.intensity / 100.0
		print("    %s: E %.2f I %.2f N %.2f, %s" % [row[1], e, i, r.nausea / 100.0, Fx.describe(m)])
		assert_true(absf(e - float(row[2])) <= WINDOW, "%s: E %.2f against %.2f" % [row[1], e, row[2]])
		assert_true(absf(i - float(row[3])) <= WINDOW, "%s: I %.2f against %.2f" % [row[1], i, row[3]])
		assert_true(i <= MOST_INTENSE, "%s: I %.2f, most guests still ride it" % [row[1], i])
		assert_true(m.g_vertical_max <= 4.5 and m.g_vertical_min >= -1.0 and m.g_lateral <= 1.4, "%s: forces %s" % [row[1], Fx.describe(m)])
		for line: String in r.why:
			for warning: String in WARNINGS:
				assert_false(line.begins_with(warning), "%s: %s" % [row[1], line])


## The top speed of each design, worked out by hand. Down a drop of height
## h: v^2 = v_top^2 + 2 g h at the foot, less 2 x 0.12 x L for rolling
## friction and 2 x 0.0002 x (mean v^2) x L for air drag over the drop's
## length L (TrackRide FRICTION and DRAG). Lengths and heights of the pieces
## are in the catalog. A type without a design yet is skipped.
##
## The working, piece lengths from the catalog (bank pieces 4.0 m, small
## curves 9.9 m, slope_0_m1 8.4 m, slope_m1_m2 11.6 m, slope_m2_m1 17.4 m,
## slope_m1_0 12.5 m):
##
## Barefoot Comet (floorless): the lift ends 32 m above the platform at its
## 6 m/s. The level turn on top (two bank pieces and two small curves, 27.8 m)
## leaves v^2 = 36 - 2 x (0.12 + 0.0002 x 36) x 27.8 = 28.9. The first drop
## falls 25 m over 8.4 + 11.6 + 17.4 + 12.5 = 49.9 m, with v^2 about 265 on
## the way down: v^2 = 28.9 + 2 x 9.81 x 25 - 2 x 0.12 x 49.9 - 2 x 0.0002 x
## 265 x 49.9 = 28.9 + 490.5 - 12.0 - 5.3 = 502.1, so v = 22.4 m/s at its
## foot, 7 m up. Nothing later is faster: the track stays above that foot up
## to the block brake, 16 m up, which lets the train go at 2 m/s, and from
## there the whole fall to the platform gives at most sqrt(2^2 + 2 x 9.81 x
## 16) = 17.8 m/s.
##
## Needle Thread (blade): the lift ends 30 m up at 6 m/s, then the same turn
## and the same 25 m drop to 5 m up: 22.4 m/s. After it the block brake is
## 18 m up, at most sqrt(2^2 + 2 x 9.81 x 18) = 18.9 m/s after that.
##
## Throttle Twist (superbike): the launch pushes 12 m/s^2 up to its 21 m/s
## while any car is on its 20 m of launch track. Even from a standstill that
## takes 21^2 / (2 x 12) = 18.4 m, so the train leaves at 21.0 m/s. The
## track never goes below the launch, and friction, drag and the brakes only
## take speed, so nothing later is faster: 21.0 m/s.
##
## Hammock Hill (pipeline): the lift ends 29 m above the platform at its
## 6 m/s. The level top (two medium curves of 16.5 m and two rolls of 16.0 m,
## 65 m in all) leaves v^2 = 36 - 2 x (0.12 + 0.0002 x 30) x 65 = 19.6. The
## same 25 m first drop as above, over 49.9 m with v^2 about 250 on the way
## down: v^2 = 19.6 + 490.5 - 12.0 - 5.0 = 493.1, so v = 22.2 m/s at its foot,
## 4 m up, where the fast roll keeps its riders clear of the ground. Nothing
## later is faster: after the foot the track climbs to the block brake, 19 m
## up, which lets the train go at 2 m/s, and from there the whole fall to the
## platform gives at most sqrt(2^2 + 2 x 9.81 x 19) = 19.4 m/s.
##
## Crooked Pine (super hybrid): the lift ends 41 m above the platform at its
## 6 m/s. The level turn on top (two medium curves, 33.0 m) leaves v^2 = 36 -
## 2 x (0.12 + 0.0002 x 36) x 33.0 = 27.6. The first drop falls 40 m over 8.4
## + 11.6 + 34.9 + 25.1 = 80.0 m, with v^2 about 400 on the way down: v^2 =
## 27.6 + 2 x 9.81 x 40 - 2 x 0.12 x 80.0 - 2 x 0.0002 x 400 x 80.0 = 27.6 +
## 784.8 - 19.2 - 12.8 = 780.4, so v = 27.9 m/s at its foot, 1 m up. Nothing
## later is faster: the track stays above the foot up to the trim brake after
## the overbank, 10 m up, where the train comes in at sqrt(780.4 - 2 x 9.81 x
## 9) = 24.5 m/s at most. The brake's 4 m and the 15 m train at 5 m/s^2 take
## 2 x 5 x 19 = 190 off v^2, so it leaves at about 20.2 m/s at most, and the
## lowest point after it is the platform, 10 m down: at most sqrt(410 + 2 x
## 9.81 x 10) = 24.6 m/s.## Anvil Top (cloud): the launch motors push at 20 m/s^2 up to the 48 m/s
## set. A train held with its last car at the start of the 15 tile launch is
## pushed over all 60 m of it: v^2 = 2 x 20 x 60 = 2400, more than 48^2 =
## 2304, so every train leaves at 48 m/s. Nothing later is faster: no point
## of the lap is lower than the launch and nothing pushes after it. The hat
## climbs 106 m, so on top v^2 = 2304 - 2 x 9.81 x 106 = 224 before any loss,
## and the turn there runs at about 8 m/s once rolling and drag have had
## their share. The drop comes back to the launch's height over at least
## 424 m of track from the launch's end (the chords of the climb's and the
## drop's pieces, 191.5 m each, and 41 m for the turn), and rolling alone
## takes 2 x 0.12 x 424 = 102 off v^2, so its foot is at most sqrt(2304 -
## 102) = 46.9 m/s. The trims after it hold 29.5 m/s, so the 34 m hill is
## topped at sqrt(870 - 2 x 9.81 x 34) = 14.2 m/s at most.

func test_each_design_reaches_its_top_speed() -> void:
	for row: Array in L.TYPES:
		if str(row[1]) == "":
			continue
		var r: Ride = _shared(str(row[1]))
		if r == null:
			continue
		var top: float = r.track.measurements.top_speed
		assert_true(absf(top - float(row[4])) <= SPEED_SLACK, "%s: top speed %.2f m/s, by hand %.1f" % [row[1], top, row[4]])


## Each design with as many trains as its blocks allow: the test lap sends
## every train round in turn and only passes once each is back, so a pass
## with all of them and no crash shows the blocks keep them apart. (An open
## ride with nobody in the park sends no train: an empty train waits.)
func test_each_design_runs_all_its_trains() -> void:
	for row: Array in L.TYPES:
		if str(row[1]) == "":
			continue
		var r: Ride = _place(str(row[1]))
		if r == null:
			continue
		var p: Park = _park
		var most: int = r.track.max_trains()
		print("    %s: %d blocks, %d trains" % [row[1], r.track.block_count(), most])
		assert_true(most >= 2, "%s: blocks for at least two trains" % row[1])
		if most < 2:
			continue
		assert_true(p.execute(TrackArea.track_trains(r.id, most, r.track.cars)).ok, "%s takes %d trains" % [row[1], most])
		p.events.drain()
		assert_true(_test(p, r), "%s passes its test with %d trains: %s" % [row[1], most, r.test_fail])
		var crashes: int = 0
		for e: Dictionary in p.events.drain():
			if str(e["kind"]) == "ride.crashed":
				crashes += 1
		assert_eq(crashes, 0, "%s with %d trains: no crash" % [row[1], most])
		assert_eq(r.track.trains.size(), most, "%s: %d trains run" % [row[1], most])
		# The pass is the proof that each train went round: a test only
		# passes once every train is back (TrackRide._all_lapped). The trains
		# are then put back at the station afresh (RideStore._test_passed),
		# so their lap counts read 0 after it.


## The tested ride of a design, placed once for every test that only reads
## it.
func _shared(id: String) -> Ride:
	if not _tested.has(id):
		_tested[id] = _place(id)
	return _tested[id]


## Places a built-in design on a fresh track designer's field and runs its
## test. The ride, or null. A design that reaches further north than the
## designer's field has room for goes on a bigger flat field (_field_side).
func _place(id: String) -> Ride:
	var lib: DefLibrary = Fx.library()
	var d: TrackDesign = lib.designs.get(id)
	assert_not_null(d, id + " loads")
	if d == null:
		return null
	assert_eq(d.problem, "", id)
	var p: Park = Park.new(lib, 3)
	var field: ScenarioDef = lib.designer()
	var at: Vector2i = AT
	var side: int = _field_side(d, field.map_size.y)
	if side > field.map_size.y:
		at = Vector2i(AT.x, AT.y + side - field.map_size.y)
		field = field.copy()
		field.map_size = Vector2i(side, side)
	p.scenario.start(p, field)
	_park = p
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), at.x, at.y, Z, 0))
	assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])
	if not placed.ok:
		return null
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	assert_true(_test(p, r), id + " passes its test: " + r.test_fail)
	if r.test_fail != "" or r.track.measurements == null:
		return null
	return r


## The side of the designer's square field, or of a bigger one with the
## extra rows north of the station, enough for the design's box with two
## rows to spare. By the design's size, never by its name.
static func _field_side(d: TrackDesign, side: int) -> int:
	return maxi(side, side - AT.y - d.box.position.y + 2)


## Runs a test lap to its end. True when it passed.
func _test(p: Park, r: Ride) -> bool:
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	return r.test_fail == "" and r.state != Ride.State.TESTING
