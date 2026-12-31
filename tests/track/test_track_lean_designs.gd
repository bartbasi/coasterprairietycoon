# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ready designs built around leaning curves (tests/track/recipes_lean.gd),
## each opened the way the track designer opens a design: every turn leans,
## it rates inside its window with no odd why line and no rough spot, it
## suits at least the share of guests the park engineer counts as fair for
## its type, it reaches the top speed worked out by hand, and it runs every
## train its blocks allow without a crash. The two drawn by hand keep their
## piece lists and the shapes they were drawn for. Four older designs lean on
## their last turn home, and Ironbark on its high turn. And a park saved with
## an older version of a built-in design loads and runs on unchanged: placing
## a design copies it, and a saved park keeps its own track.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Designs: GDScript = preload("res://tests/track/test_track_designs.gd")
const Lean: GDScript = preload("res://tests/track/recipes_lean.gd")
const TEST_LIMIT: int = 20000
## Each design rates within this much of its aims.
const WINDOW: float = 0.3
## The measured top speed may differ this much from the one worked out by
## hand: the working treats the train as one point, the simulation as a row
## of cars.
const SPEED_SLACK: float = 0.8
## Per design: its id, the excitement and intensity it aims at, its top
## speed worked out by hand (test_each_design_reaches_its_top_speed), and
## how many leaning curves it has at least.
const LEAN: Array = [
	["steeple_chase_paddock_sweep", 5.39, 4.08, 19.2, 8],
	["superbike_coaster_knee_down", 6.30, 5.85, 22.0, 20],
	["super_hybrid_leaning_larch", 7.97, 6.53, 28.1, 12],
]
## The designs drawn by hand, piece by piece: their id, the widest and
## deepest they may be in tiles, the largest share of their length that may
## be level straight track on the ground (the platform counts), and the
## fewest places where the track crosses over or under itself.
const HAND: Array = [
	["superbike_coaster_knee_down", Vector2i(24, 30), 0.15, 2],
	["super_hybrid_leaning_larch", Vector2i(24, 45), 1.0, 2],
]
## Leaning Larch's spiral: this many leaning curves before its first trim
## brake all turn left, and the last is at least SPIRAL_FALL m below the
## first of them.
const SPIRAL: String = "super_hybrid_leaning_larch"
const SPIRAL_TURNS: int = 6
const SPIRAL_FALL: int = 8
## Ironbark's turn up on the far side leans, in the tiles of the banked
## curve and the two bank changes it replaced: piece 53 of its front.
const IRONBARK: String = "hybrid_coaster_ironbark"
const IRONBARK_LEAN: int = 52
## Older designs whose last turn home is a leaning curve in place of bank
## changes and a banked curve (the recipe word "lane lean"): the same
## excitement and share of guests, a little less nausea, a little cheaper.
const LAST_TURN: PackedStringArray = ["corkscrew_coaster_pigtail_spiral", "looping_coaster_ribbon_loops",
	"wooden_coaster_old_oak_rumbler", "backwards_coaster_moonwalk_loop"]
## The design the saved park test places, and how long the park runs before
## it is saved and after it is loaded, in ticks.
const SAVED: String = "superbike_coaster_knee_down"
const BEFORE_SAVE: int = 600
const AFTER_LOAD: int = 3000

## Tested rides by design id, shared by the tests that only read them.
static var _tested: Dictionary = {}
var _park: Park


## Every turn on each design is a leaning curve: no bank changes, no banked
## curves and no flat curves, and at least the number of leaning curves
## the table says.
func test_every_turn_leans() -> void:
	for row: Array in LEAN:
		var id: String = str(row[0])
		var d: TrackDesign = Fx.library().designs.get(id)
		assert_not_null(d, id + " loads")
		if d == null:
			continue
		var leaning: int = 0
		for item: Array in d.front + d.back:
			var p: TrackPiece = TrackCatalog.piece(str(item[0]))
			assert_not_null(p, "%s: %s is a piece" % [id, item[0]])
			if p == null:
				continue
			assert_eq(p.bank_in, 0, "%s: %s enters level" % [id, p.id])
			assert_eq(p.bank_out, 0, "%s: %s leaves level" % [id, p.id])
			if p.family == "lean_curve":
				leaning += 1
			elif p.turn != 0:
				assert_false(p.element.is_empty(), "%s: %s turns without leaning" % [id, p.id])
		assert_true(leaning >= int(row[4]), "%s: %d leaning curves" % [id, leaning])


## On each older design in LAST_TURN the last piece that turns is a leaning
## curve, and the only one.
func test_older_designs_lean_on_their_last_turn_home() -> void:
	for id: String in LAST_TURN:
		var d: TrackDesign = Fx.library().designs.get(id)
		assert_not_null(d, id + " loads")
		if d == null:
			continue
		var leaning: int = 0
		var last: String = ""
		for item: Array in d.front:
			var p: TrackPiece = TrackCatalog.piece(str(item[0]))
			if p == null or p.turn == 0:
				continue
			last = p.id
			if p.family == "lean_curve":
				leaning += 1
		assert_eq(leaning, 1, id + ": one leaning curve")
		assert_true(last.begins_with("lean_curve_"), "%s: the last turn is %s" % [id, last])


## Each design drawn by hand holds exactly the pieces of its recipe in
## recipes_lean.gd, so the recipe rebuilds it: "free" and the settings first,
## then every word is a piece, "*N" N of it. The launch speed is the one the
## recipe sets.
func test_hand_built_designs_keep_their_pieces() -> void:
	for row: Array in HAND:
		var id: String = str(row[0])
		var d: TrackDesign = Fx.library().designs.get(id)
		assert_not_null(d, id + " loads")
		var words: Array = _recipe(id)
		assert_false(words.is_empty(), id + " has a recipe")
		if d == null or words.is_empty():
			continue
		assert_eq(str(words[0]), "free", id + " is drawn piece by piece")
		var doc: Dictionary = d.to_dict()
		var want: PackedStringArray = PackedStringArray()
		for word: Variant in words:
			var w: String = str(word)
			if w.begins_with("lspeed:"):
				assert_eq(int(doc.get("launch", 0)), w.trim_prefix("lspeed:").to_int() * 10, id + ": launch speed")
				continue
			if w == "free" or w.begins_with("field:"):
				continue
			var parts: PackedStringArray = w.split("*")
			for k: int in (parts[1].to_int() if parts.size() > 1 else 1):
				want.append(parts[0])
		var have: PackedStringArray = PackedStringArray()
		for item: Variant in doc["front"]:
			have.append(str(item))
		assert_eq(have.size(), want.size(), id + ": as many pieces as the recipe")
		for k: int in mini(have.size(), want.size()):
			if have[k] != want[k]:
				fail("%s: piece %d is %s, the recipe says %s" % [id, k + 1, have[k], want[k]])
				break


## Each design drawn by hand stays inside its box, keeps level straight
## track on the ground to its share of the length, and crosses over or under
## its own track in at least as many places as HAND says.
func test_hand_built_designs_keep_their_shapes() -> void:
	for row: Array in HAND:
		var id: String = str(row[0])
		var r: Ride = _shared(id)
		if r == null:
			continue
		var size: Vector2i = Fx.library().designs[id].footprint(Vector2i.ZERO, 0).size
		var most: Vector2i = row[1]
		var share: float = _level_ground_share(r.track)
		var places: int = _crossings(r.track)
		print("    %s: %d by %d tiles, %.1f%% level on the ground, crosses itself in %d places" % [id, size.x, size.y, share * 100.0, places])
		assert_true(mini(size.x, size.y) <= mini(most.x, most.y) and maxi(size.x, size.y) <= maxi(most.x, most.y), "%s: %d by %d tiles" % [id, size.x, size.y])
		assert_true(share <= float(row[2]), "%s: %.1f%% level on the ground" % [id, share * 100.0])
		assert_true(places >= int(row[3]), "%s crosses itself in %d places" % [id, places])


## Leaning Larch spirals down round its first drop before its trims: the
## SPIRAL_TURNS pieces that turn before its first trim brake are all leaning
## curves to the left, the last at least SPIRAL_FALL m below the first. And
## the track runs under the top of its lift: the piece after the last lift
## piece stands over a later piece.
func test_leaning_larch_spirals_down_before_its_trims() -> void:
	var r: Ride = _shared(SPIRAL)
	if r == null:
		return
	var t: TrackRide = r.track
	var trims: int = -1
	var top: int = -1
	for s: int in t.segments.size():
		if t.segments[s].flags & TrackSegment.FLAG_LIFT != 0:
			top = s + 1
		if trims < 0 and t.segments[s].flags & TrackSegment.FLAG_BRAKE != 0:
			trims = s
	assert_true(trims > 0 and top > 0, "the first trims at %d, the lift's top at %d" % [trims, top])
	if trims <= 0 or top <= 0:
		return
	var turns: Array[int] = []
	var k: int = trims - 1
	while k > top and turns.size() < SPIRAL_TURNS:
		var p: TrackPiece = TrackCatalog.piece(t.segments[k].piece)
		if p != null and p.turn != 0:
			turns.append(k)
			assert_true(p.family == "lean_curve" and p.hand < 0, "piece %d (%s) leans to the left" % [k, p.id])
		k -= 1
	assert_eq(turns.size(), SPIRAL_TURNS, "turns before the trims")
	if turns.size() == SPIRAL_TURNS:
		var fall: float = t.segments[turns[SPIRAL_TURNS - 1]].bottom - t.segments[turns[0]].bottom
		assert_true(fall >= float(SPIRAL_FALL), "the spiral falls %.1f m" % fall)
	var under: bool = false
	for box: Array in t.segments[top].boxes:
		for later: int in range(top + 2, t.segments.size()):
			for other: Array in t.segments[later].boxes:
				if int(other[0]) == int(box[0]) and int(other[1]) == int(box[1]) and int(other[4]) < int(box[4]):
					under = true
	assert_true(under, "the track runs under the top of the lift")


## Ironbark's turn up on the far side leans: its one leaning curve is piece
## IRONBARK_LEAN + 1, with a level straight either side, where the banked
## curve and its two bank changes were.
func test_ironbark_leans_on_its_high_turn() -> void:
	var d: TrackDesign = Fx.library().designs.get(IRONBARK)
	assert_not_null(d, IRONBARK + " loads")
	if d == null:
		return
	var leaning: int = 0
	for item: Array in d.front:
		if str(item[0]).begins_with("lean_curve_"):
			leaning += 1
	assert_eq(leaning, 1, "one leaning curve")
	assert_eq(str(d.front[IRONBARK_LEAN][0]), "lean_curve_medium_l_b2", "the high turn")
	assert_eq(str(d.front[IRONBARK_LEAN - 1][0]), "straight", "a straight before it")
	assert_eq(str(d.front[IRONBARK_LEAN + 1][0]), "straight", "a straight after it")


## Each design rates within WINDOW of its aims, with no force past what
## riders take well (4.5 g into the seat, 1.0 g out of it, 1.4 g to the
## side), no odd why line and no rough spot, and suits at least the share of
## guests the park engineer counts as fair for its type.
func test_each_design_rates_in_its_window() -> void:
	for row: Array in LEAN:
		var id: String = str(row[0])
		var r: Ride = _shared(id)
		if r == null:
			continue
		var m: RideMeasurements = r.track.measurements
		var e: float = r.excitement / 100.0
		var i: float = r.intensity / 100.0
		var share: int = RideMath.suits_percent(r.intensity, r.nausea)
		var fair: int = TrackEngineer.fair_share(_park, r.def)
		print("    %s: E %.2f I %.2f N %.2f, suits %d%% (fair %d%%), %s" % [id, e, i, r.nausea / 100.0, share, fair, Fx.describe(m)])
		assert_true(absf(e - float(row[1])) <= WINDOW, "%s: E %.2f against %.2f" % [id, e, row[1]])
		assert_true(absf(i - float(row[2])) <= WINDOW, "%s: I %.2f against %.2f" % [id, i, row[2]])
		assert_true(m.g_vertical_max <= 4.5 and m.g_vertical_min >= -1.0 and m.g_lateral <= 1.4, "%s: forces %s" % [id, Fx.describe(m)])
		for line: String in r.why:
			for warning: String in Designs.WARNINGS:
				assert_false(line.begins_with(warning), "%s: %s" % [id, line])
		assert_eq(TrackArea.sore_spots(_park, r.id).size(), 0, id + ": no rough spot")
		assert_true(share >= fair, "%s suits %d%% of guests, fair is %d%%" % [id, share, fair])


## The top speed of each design, worked out by hand. Down a drop of height
## h: v^2 = v_top^2 + 2 g h at the foot, less 2 x 0.12 x L for rolling
## friction and 2 x 0.0002 x (mean v^2) x L for air drag over the drop's
## length L (TrackRide FRICTION and DRAG). A level turn of length L at speed
## v takes 2 x (0.12 + 0.0002 x v^2) x L off v^2. Piece lengths and rises
## are the catalog's: small curve 9.92 m, slope_0_m1 8.36 m (2 m down),
## slope_m1_m1 4.47 m (2 m), slope_m1_m2 11.62 m (8 m), slope_m2_m1 17.43 m
## (12 m), slope_m2_m1_long 34.87 m (24 m), slope_m1_0 12.54 m (3 m) and
## slope_m1_0_long 25.08 m (6 m). On each design the foot of the first
## drop, or the end of the launch, is the fastest place: the track never
## goes below the platform, so every later climb starts from the ground at
## that speed or less and comes back down to it.
##
## Paddock Sweep: the lift ends 19 m above the platform at its 4.0 m/s. The
## level turn on top, two small leaning curves (19.84 m), leaves v^2 = 16 -
## 2 x (0.12 + 0.0002 x 16) x 19.84 = 11.1. The drop falls 19 m over 8.36 +
## 7 x 4.47 + 12.54 = 52.19 m with v^2 about 190 on the way down: v^2 =
## 11.1 + 2 x 9.81 x 19 - 2 x 0.12 x 52.19 - 2 x 0.0002 x 190 x 52.19 =
## 11.1 + 372.8 - 12.5 - 4.0 = 367.4, so v = 19.2 m/s at its foot.
##
## Knee Down: the launch pushes at 12 m/s^2 (TrackRide LAUNCH_PUSH) up to
## its set speed, 22 m/s. From the platform's 2 m/s that takes
## (22^2 - 2^2) / (2 x 12) = 20 m, the length of its five straights, and it
## pushes while any car is on them, so the train leaves at 22.0 m/s. Its
## highest point is 10 m up: a crest there leaves at most
## v^2 = 484 - 2 x 9.81 x 10 = 287.8, and the way back down gives back no
## more than the 196.2 that took, so nothing later beats 22.0 m/s.
##
## Leaning Larch: the lift ends 40 m up at 6.0 m/s, and its drive carries
## the train at that speed over the level turn on top to the drop
## (TrackRide._find_lift_carry). The drop falls 40 m over 8.36 + 11.62 +
## 34.87 + 25.08 = 79.93 m with v^2 about 410 on the way down: v^2 = 36 +
## 2 x 9.81 x 40 - 2 x 0.12 x 79.93 - 2 x 0.0002 x 410 x 79.93 = 36 + 784.8
## - 19.2 - 13.1 = 788.5, so v = 28.1 m/s at its foot.
func test_each_design_reaches_its_top_speed() -> void:
	for row: Array in LEAN:
		var r: Ride = _shared(str(row[0]))
		if r == null:
			continue
		var top: float = r.track.measurements.top_speed
		assert_true(absf(top - float(row[3])) <= SPEED_SLACK, "%s: top speed %.2f m/s, by hand %.1f" % [row[0], top, row[3]])


## Each design with as many trains as its blocks allow, and the design's own
## count no more than that: the test lap sends every train round in turn and
## only passes once each is back, so a pass with all of them and no crash
## shows the blocks keep them apart. These designs have no block brakes, so
## each runs one train.
func test_each_design_runs_all_its_trains() -> void:
	for row: Array in LEAN:
		var id: String = str(row[0])
		var r: Ride = _place(id)
		if r == null:
			continue
		var p: Park = _park
		var d: TrackDesign = Fx.library().designs[id]
		var most: int = r.track.max_trains()
		print("    %s: %d blocks, %d trains at most, the design runs %d" % [id, r.track.block_count(), most, d.trains])
		assert_true(most >= 1 and d.trains <= most, "%s: %d trains, at most %d" % [id, d.trains, most])
		if most > r.track.train_count:
			assert_true(p.execute(TrackArea.track_trains(r.id, most, r.track.cars)).ok, "%s takes %d trains" % [id, most])
		p.events.drain()
		assert_true(_test(p, r), "%s passes its test with %d trains: %s" % [id, most, r.test_fail])
		var crashes: int = 0
		for e: Dictionary in p.events.drain():
			if str(e["kind"]) == "ride.crashed":
				crashes += 1
		assert_eq(crashes, 0, "%s with %d trains: no crash" % [id, most])
		assert_eq(r.track.trains.size(), most, "%s: %d trains run" % [id, most])


## A park saved while a built-in design stands in it loads and runs on the
## same after the library's design has changed or is gone: placing copies
## the design's pieces into the park (DesignArea.design_place carries the
## whole design), and the saved track is the park's own. The newer version
## here leans each curve the other way (b1 and b2 swapped), which keeps
## every piece on its tiles.
func test_a_park_with_an_older_version_loads_and_runs_unchanged() -> void:
	var old: TrackDesign = Fx.library().designs.get(SAVED)
	assert_not_null(old, SAVED)
	if old == null:
		return
	var p: Park = Fx.park(128, 12)
	var placed: CommandResult = p.execute(DesignArea.design_place(old.to_dict(), 64, 64, 12, 0))
	assert_true(placed.ok, "placed: %s %s" % [placed.error, placed.data])
	if not placed.ok:
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	var res: CommandResult = p.execute(RideArea.ride_test(r.id, false))
	assert_true(res.ok, "test started: %s" % res.error)
	for tick: int in BEFORE_SAVE:
		p.tick()
	var saved: String = _text(SaveStore.park_to_dict(p))
	# The newer library: the same files, with this design changed.
	var newer: DefLibrary = DefLoader.new().load_all()
	var doc: Dictionary = old.to_dict()
	var front: Array = doc["front"]
	var swapped: int = 0
	for k: int in front.size():
		var text: String = str(front[k])
		if text.begins_with("lean_curve_"):
			front[k] = text.trim_suffix("_b1") + "_b2" if text.ends_with("_b1") else text.trim_suffix("_b2") + "_b1"
			swapped += 1
	assert_true(swapped > 0, "the newer version differs")
	var changed: TrackDesign = TrackDesign.from_dict(doc, newer)
	assert_eq(changed.problem, "", "the newer version is a good design")
	newer.designs[SAVED] = changed
	for step: String in ["changed", "gone"]:
		if step == "gone":
			newer.designs.erase(SAVED)
		var parsed: Variant = JSON.parse_string(saved)
		var q: Park = SaveStore.park_from_dict(parsed as Dictionary, newer) if parsed is Dictionary else null
		assert_not_null(q, "loaded with the design %s: %s" % [step, SaveStore.last_error])
		if q == null:
			continue
		var loaded: String = _text(SaveStore.park_to_dict(q))
		assert_true(loaded == saved, "same park, design %s: %s" % [step, _first_difference(saved, loaded)])
		var t: TrackRide = q.rides.ride(r.id).track
		var same: bool = t.segments.size() == old.front.size() + 1
		for k: int in range(1, mini(t.segments.size(), old.front.size() + 1)):
			same = same and t.segments[k].piece == str(old.front[k - 1][0])
		assert_true(same, "the older version's pieces, design " + step)
		# Run both on: the copy keeps step with a park that was never saved.
		var a: Park = SaveStore.park_from_dict(JSON.parse_string(saved) as Dictionary, Fx.library())
		for tick: int in AFTER_LOAD:
			a.tick()
			q.tick()
		var a_text: String = _text(SaveStore.park_to_dict(a))
		var q_text: String = _text(SaveStore.park_to_dict(q))
		assert_true(a_text == q_text, "the same after running on, design %s: %s" % [step, _first_difference(a_text, q_text)])
	# The park that was never saved, run on as far, is the same as well.
	for tick: int in AFTER_LOAD:
		p.tick()
	var after: Park = SaveStore.park_from_dict(JSON.parse_string(saved) as Dictionary, newer)
	for tick: int in AFTER_LOAD:
		after.tick()
	assert_true(_text(SaveStore.park_to_dict(p)) == _text(SaveStore.park_to_dict(after)), "a loaded park runs as the one never saved")
	assert_eq(p.rides.ride(r.id).track.test_state, TrackRide.TestState.PASSED, "the test passed")


## The words of a design's recipe in recipes_lean.gd, or [] when it has none.
static func _recipe(id: String) -> Array:
	for row: Array in Lean.RECIPES:
		if str(row[0]) == id:
			return row[3] as Array if row[3] is Array else Array(str(row[3]).split(" "))
	return []


## The share of a track's length that is level straight track on the
## ground: the platform, and straight pieces with their rail at its height
## at both ends.
static func _level_ground_share(t: TrackRide) -> float:
	var ground: int = t.segments[0].z_in
	var level: float = 0.0
	var total: float = 0.0
	for s: int in t.segments.size():
		var seg: TrackSegment = t.segments[s]
		total += seg.length
		var p: TrackPiece = TrackCatalog.piece(seg.piece)
		var straight: bool = s == 0 or (p != null and p.family == "straight")
		if straight and seg.z_in == ground and seg.z_out == ground:
			level += seg.length
	return level / maxf(total, 1.0)


## The places where a track crosses over or under itself: groups of
## touching tiles, corners too, that boxes of two or more pieces share.
static func _crossings(t: TrackRide) -> int:
	var owners: Dictionary = {}
	for s: int in t.segments.size():
		for box: Array in t.segments[s].boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			var list: Array = owners.get(tile, [])
			if not list.has(s):
				list.append(s)
			owners[tile] = list
	var shared: Dictionary = {}
	for tile: Vector2i in owners:
		if (owners[tile] as Array).size() > 1:
			shared[tile] = true
	var places: int = 0
	var seen: Dictionary = {}
	for start: Vector2i in shared:
		if seen.has(start):
			continue
		places += 1
		seen[start] = true
		var todo: Array[Vector2i] = [start]
		while not todo.is_empty():
			var at: Vector2i = todo.pop_back()
			for dx: int in [-1, 0, 1]:
				for dy: int in [-1, 0, 1]:
					var next: Vector2i = at + Vector2i(dx, dy)
					if shared.has(next) and not seen.has(next):
						seen[next] = true
						todo.append(next)
	return places


## The tested ride of a design, placed once for every test that only reads
## it.
func _shared(id: String) -> Ride:
	if not _tested.has(id):
		_tested[id] = [_place(id), _park]
	var pair: Array = _tested[id]
	_park = pair[1]
	return pair[0]


## Places a built-in design the way the track designer opens one: on the
## designer's field, grown for a long track, at the spot it picks. Runs
## its test. The ride, or null.
func _place(id: String) -> Ride:
	var lib: DefLibrary = Fx.library()
	var d: TrackDesign = lib.designs.get(id)
	assert_not_null(d, id + " loads")
	if d == null:
		return null
	assert_eq(d.problem, "", id)
	var foot: Rect2i = d.footprint(Vector2i.ZERO, 0)
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.designer_for(maxi(foot.size.x, foot.size.y)))
	_park = p
	var spot: Dictionary = DesignArea.edit_spot(p, d)
	assert_false(spot.is_empty(), id + " fits on the designer's field")
	if spot.is_empty():
		return null
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), int(spot["x"]), int(spot["y"]), int(spot["z"]), 0))
	assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])
	if not placed.ok:
		return null
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	assert_true(_test(p, r), id + " passes its test: " + r.test_fail)
	if r.test_fail != "" or r.track.measurements == null:
		return null
	return r


## Runs a test lap to its end. True when it passed.
func _test(p: Park, r: Ride) -> bool:
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	return r.test_fail == "" and r.state != Ride.State.TESTING


## The save as the save store writes it: JSON with full precision.
func _text(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


func _first_difference(a: String, b: String) -> String:
	for i: int in mini(a.length(), b.length()):
		if a[i] != b[i]:
			return "at %d: ...%s... and ...%s..." % [i, a.substr(maxi(0, i - 80), 160), b.substr(maxi(0, i - 80), 160)]
	return "lengths %d and %d" % [a.length(), b.length()]
