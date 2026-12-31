# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## QA ninth round: a copy of tests/track/beginner_eval.gd for the five coaster
## types of Pinecone Hollow, printing the tested excitement. Use FINISH=0, 1 or
## 2 (Simple, Gentle, Wild) with COUNT=n (n coasters, types in turn) and
## BATCH_OFF=1 bash scripts/cpu.sh 900 --headless --path . --script res://tools/soak/ninth_hand.gd
## The original text follows.
## Not a test: coasters built the way a beginner builds them by hand, and how
## they fare. For each seed, a coaster type in turn: the station, a climb of
## 2 to 6 pieces with the chain on all, some or none of them, a top that is
## level, curved or missing, a drop back down, then a random mix of hills,
## curves, helixes, loops, rolls and corkscrews of the type, each built when
## it fits and skipped when not, and Close circuit (TrackCloser) for the way
## home, as the track tool runs it: the plain search only after a "stall".
## Then the test, and for a failed one the park engineer's plan and a test
## again. It prints a line a coaster and the totals: how many close, pass
## their first test, are repaired, and suit at least the fair share of guests
## (TrackEngineer.fair_share) or none, with the time Close and the engineer
## took.
## Run from the repo root, one engine at a time, a share at a time:
##   FROM=0 COUNT=110 BATCH_OFF=1 bash scripts/cpu.sh 900 --headless --path . --script res://tests/track/beginner_eval.gd
## TRACE=1 prints the pieces, what Close did and what the engineer tried.
## NOENG=1 leaves the engineer out: a quicker count of what passes at once.
## FINISH=0, 1 or 2 (with VARIANT=v) finishes each coaster with TrackFinisher
## in that style in place of Close circuit, and counts how the ways home turn
## and climb. ROUTE=1 prints each way home, PROFILE=1 the closer's slow steps,
## PROFILE_TEST=1 what starting a test on a copy costs, PROFILE_FINISH=1 each
## step of the finish over 8 ms, PHASES_RIDE=1 each finish's time and nodes
## by phase, TEST_TICKS=1 what the ticks of the finished test cost, part by
## part, UNDERGROUND=1 parks that allow building under the ground.
## TRAINS=1 tests the finish of a ride with more than one train again, with
## all its trains and with its first alone, and prints what each cost and
## found (see _trains).
## DIAG=1 prints why a tested coaster suits few guests (see _diag).
## HINT=1: the beginner takes the track tool's hint for a curve too sharp
## (TrackTool.lean_hint): where the leaning curve takes it, that is built.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var _lib: DefLibrary
## What the ghost said before each player piece was built, by piece index:
## "sharp" (Too sharp at this speed), "dip" (Too hard a dip), "stall" (the
## train may not make it), or "" (no warning), as TrackTool.rough_text
## reads TrackBuilder.estimate.
var _warned: Dictionary = {}
## Hot player curves in the last passing test, by what the ghost said before
## they were built (see _warn_tally).
var _warn_counts: Dictionary = {}
## Curves the beginner swapped for leaning ones on the hint (HINT=1).
var _hints: int = 0
## The slowest step of a finish, in microseconds (FINISH=...).
var _slowest_step: int = 0
## PHASES=1: by the finisher's phase a step starts in, the steps, their
## microseconds, the nodes they counted, and the slowest one, summed over
## every finish; and the style part of each finish (after Simple's), as
## [microseconds, nodes].
var _phase_rows: Dictionary = {}
var _style_parts: Array[Vector2i] = []
## FINISH: how the ways home turn, summed (TrackFinisher.shape_of): ways,
## curves, turns the other way, of those with nothing between, and ways with
## such a zigzag.
var _shapes: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0])


func _init() -> void:
	_lib = Fx.library()
	var types: Array = ["junior_coaster", "wooden_coaster", "mine_train", "wild_mouse", "soapbox_derby"]
	var from: int = int(OS.get_environment("FROM")) if OS.get_environment("FROM") != "" else 0
	var count: int = int(OS.get_environment("COUNT")) if OS.get_environment("COUNT") != "" else 110
	var tally: Dictionary = {"tried": 0, "closed": 0, "first": 0, "fails": 0, "fixed": 0, "first_fair": 0, "fixed_fair": 0, "first_zero": 0, "fixed_zero": 0, "lifted": 0, "plain": 0}
	var not_closed: Dictionary = {}
	var fixes: Dictionary = {}
	var hows: Dictionary = {}
	var close_ms: Array[float] = []
	var close_nodes: Array[float] = []
	var eng_ms: Array[float] = []
	var started: int = Time.get_ticks_msec()
	# SEEDS=3,17,40 runs only those.
	var seeds: Array = range(from, from + count)
	if OS.get_environment("SEEDS") != "":
		seeds = Array(OS.get_environment("SEEDS").split(",", false)).map(func(s: String) -> int: return int(s))
	for n: int in seeds:
		var type: String = types[n % types.size()]
		tally["tried"] += 1
		var a: Dictionary = _one(n, type)
		if not bool(a.get("closed", false)):
			var why: String = str(a.get("why", ""))
			not_closed[why] = int(not_closed.get(why, 0)) + 1
			print("%d %s: not closed (%s) %s%s" % [n, type, why, a.get("shape", ""), " | " + str(a["close"]) if a.has("close") else ""])
			continue
		tally["closed"] += 1
		close_ms.append(float(a["close_ms"]))
		close_nodes.append(float(a["close_nodes"]))
		hows[a["how"]] = int(hows.get(a["how"], 0)) + 1
		tally["lifted"] += 1 if bool(a["lifted"]) else 0
		tally["plain"] += 1 if bool(a["plain"]) else 0
		var fair: int = int(a["fair"])
		var line: String = "%d %s: %s | %s | " % [n, type, a["shape"], a["close"]]
		if bool(a["passed"]):
			tally["first"] += 1
			tally["first_fair"] += 1 if int(a["suits"]) >= fair else 0
			tally["first_zero"] += 1 if int(a["suits"]) <= 0 else 0
			print(line + "pass E %.2f suits %d%% fair %d%%" % [float(a.get("E", -1)) / 100.0, int(a["suits"]), fair])
			continue
		tally["fails"] += 1
		var row: Array = fixes.get(a["reason"], [0, 0])
		row[0] += 1
		row[1] += 1 if a["fixed"] else 0
		fixes[a["reason"]] = row
		eng_ms.append(float(a["ms"]))
		line += "FAIL %s%s | engineer " % [a["reason"], " (route)" if a["in_route"] else ""]
		if bool(a["fixed"]):
			tally["fixed"] += 1
			tally["fixed_fair"] += 1 if int(a["suits"]) >= fair else 0
			tally["fixed_zero"] += 1 if int(a["suits"]) <= 0 else 0
			line += "FIXED E %.2f suits %d%% first %d%% fair %d%%%s" % [float(a.get("E", -1)) / 100.0, int(a["suits"]), int(a.get("first", -1)), fair, "" if bool(a.get("after_ok", true)) else " MISMATCH"]
		else:
			line += "no"
		line += ", %d tests %d ticks %.0f ms %s" % [a["tests"], a["ticks"], a["ms"], a["words"]]
		print(line)
	print("TRIED %d in %.0f s" % [tally["tried"], float(Time.get_ticks_msec() - started) / 1000.0])
	var reasons: Array = not_closed.keys()
	reasons.sort()
	var parts: PackedStringArray = PackedStringArray()
	for k: Variant in reasons:
		parts.append("%s %d" % [k, not_closed[k]])
	print("CLOSED %d of %d (not closed: %s)" % [tally["closed"], tally["tried"], ", ".join(parts)])
	var how_keys: Array = hows.keys()
	how_keys.sort()
	var how_parts: PackedStringArray = PackedStringArray()
	for k: Variant in how_keys:
		how_parts.append("%s %d" % [k, hows[k]])
	print("CLOSE ways: %s; with the chain assumed %d, plain after a stall %d" % [", ".join(how_parts), tally["lifted"], tally["plain"]])
	print("CLOSE ms %s; nodes %s" % [_spread(close_ms), _spread(close_nodes)])
	print("FIRST TEST %d of %d pass, %d at the fair share or more, %d at 0%%" % [tally["first"], tally["closed"], tally["first_fair"], tally["first_zero"]])
	print("REPAIRED %d of %d fails, %d at the fair share or more, %d at 0%%; engineer ms %s" % [tally["fixed"], tally["fails"], tally["fixed_fair"], tally["fixed_zero"], _spread(eng_ms)])
	print("ALL PASSING %d, %d at the fair share or more, %d at 0%%" % [tally["first"] + tally["fixed"], tally["first_fair"] + tally["fixed_fair"], tally["first_zero"] + tally["fixed_zero"]])
	if OS.get_environment("HINT") != "":
		print("HINT %d curves built leaning on the hint" % _hints)
	if OS.get_environment("FINISH") != "":
		print("FINISH slowest step %.1f ms" % (float(_slowest_step) / 1000.0))
		print("FINISH shapes: %d ways, %d curves, %d turns the other way, %d of them at once, %d ways with such a zigzag, %d climbing pieces, %d ways that climb" % Array(_shapes))
		_print_forces()
		print("FINISH under: %d ways go into the ground, %d pieces in all" % [_under[0], _under[1]])
		_print_styles()
		if OS.get_environment("PHASES") != "":
			_print_phases()
	var keys: Array = fixes.keys()
	keys.sort()
	for k: Variant in keys:
		var row2: Array = fixes[k]
		print("REASON %s: %d of %d fixed" % [k, row2[1], row2[0]])
	var warn_keys: Array = _warn_counts.keys()
	warn_keys.sort()
	var warn_parts: PackedStringArray = PackedStringArray()
	for k: Variant in warn_keys:
		warn_parts.append("%s %d" % [k if k != "" else "none", _warn_counts[k]])
	print("HOT PLAYER CURVES, what the ghost said before each was built: %s" % ", ".join(warn_parts))
	quit()


## "median m p90 q max x" of these numbers, or "none".
static func _spread(values: Array[float]) -> String:
	if values.is_empty():
		return "none"
	var v: Array[float] = values.duplicate()
	v.sort()
	return "median %.0f p90 %.0f p95 %.0f max %.0f" % [v[(v.size() - 1) / 2], v[int(0.9 * float(v.size() - 1))], v[int(0.95 * float(v.size() - 1))], v[v.size() - 1]]


## Builds coaster n of a type, closes it and runs its test. A failed test
## goes to the engineer.
func _one(n: int, type: String) -> Dictionary:
	_warned = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 104729 * (n + 1)
	var p: Park = Fx.park(160, 12)
	var id: int = Fx.start(p, 80, 80, 12, 1, 6, type)
	if id == 0:
		return {"closed": false, "why": "station"}
	var r: Ride = p.rides.ride(id)
	var shape: PackedStringArray = PackedStringArray()
	var chain: bool = _ok(p, r, "chain_lift")
	var steep: bool = _ok(p, r, "steep_slope") and rng.randf() < 0.3
	# A launched type with no chain starts with its launch.
	if not chain and _ok(p, r, "launch"):
		var launches: Array = []
		for k: int in rng.randi_range(3, 6):
			launches.append("straight:launch")
		_build(p, r, launches)
		shape.append("launch x%d" % launches.size())
	# The climb, and how much of it has the chain: one piece shorter at a
	# time while it is too high for the type.
	var ups: int = rng.randi_range(2, 6)
	var mode: int = rng.randi_range(0, 2)
	var pick: float = rng.randf()
	var climb: Array = []
	var chained: int = 0
	while true:
		climb = ["slope_0_1"]
		if steep and ups >= 4:
			climb.append("slope_1_2")
			for k: int in ups - 4:
				climb.append("slope_2_2")
			climb.append("slope_2_1")
		else:
			for k: int in ups - 2:
				climb.append("slope_1_1")
		climb.append("slope_1_0")
		chained = 0
		if chain:
			chained = climb.size() if mode == 0 else (1 + int(pick * float(climb.size() - 1)) if mode == 1 else 0)
		for k: int in climb.size():
			if k < chained:
				climb[k] = str(climb[k]) + ":lift"
		if _build(p, r, climb):
			break
		ups -= 1
		if ups < 2:
			return {"closed": false, "why": "climb", "shape": " ".join(shape)}
	shape.append("climb %d%s chain %d" % [climb.size(), " steep" if steep and ups >= 4 else "", chained])
	# The top: level, curved or missing.
	match rng.randi_range(0, 2):
		0:
			var flat: Array = ["straight"]
			if rng.randf() < 0.5:
				flat.append("straight")
			_build(p, r, flat)
			shape.append("top level")
		1:
			var turn: String = _curve(p, r, rng)
			if turn != "" and _build(p, r, [turn]):
				shape.append("top curved")
			else:
				shape.append("top missing")
		_:
			shape.append("top missing")
	_drop(p, r, steep)
	# The mix.
	var made: PackedStringArray = PackedStringArray()
	for k: int in rng.randi_range(3, 7):
		var what: String = _element(p, r, rng)
		if what != "":
			made.append(what)
	shape.append("then " + ",".join(made))
	var before: int = r.track.front_count
	if OS.get_environment("FINISH") != "":
		return _finish_one(p, r, n, " ".join(shape))
	# Close circuit as the track tool runs it: the judged way, and the plain
	# one only when the train stalls on every judged way (TrackTool
	# _search_slice).
	var t0: int = Time.get_ticks_usec()
	var peek: PeekCloser = PeekCloser.new(p, id)
	peek.loud = OS.get_environment("JUDGE") != ""
	var c: TrackCloser = peek
	var guard: int = 0
	while not c.step() and guard < 1000000:
		guard += 1
	var route: PackedStringArray = c.route
	var nodes: int = c.nodes
	var plain: bool = false
	var close_trace: PackedStringArray = c.trace.duplicate()
	# The built pieces Close took the chain on (TrackCloser.lifted).
	var got: Variant = c.get("lifted")
	var lifted: PackedInt32Array = (got as PackedInt32Array).duplicate() if got is PackedInt32Array else PackedInt32Array()
	var how: String = c.how
	if route.is_empty() and c.why == "stall":
		plain = true
		if OS.get_environment("TRACE") != "":
			_stall_trace(p, r)
		c = TrackCloser.new(p, id, false, true)
		guard = 0
		while not c.step() and guard < 1000000:
			guard += 1
		route = c.route
		nodes += c.nodes
		close_trace.append("then plain: " + " | ".join(c.trace))
		how = "plain"
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var close_words: String = "close %s %d nodes %.0f ms%s%s" % [how, nodes, ms, " lifted " + ",".join(Array(lifted).map(func(i: int) -> String: return str(i))) if not lifted.is_empty() else "", " plain" if plain else ""]
	if not c.judged.is_empty():
		close_words += " | in %.1f slowest %.1f m/s, %d pieces, %d on the chain" % [float(c.judged.get("speed", 0.0)), float(c.judged.get("slowest", 0.0)), route.size(), TrackCloser._lifts(route)]
		if c == peek and TrackCloser._lifts(route) == 0 and peek.chain_guests <= float(c.judged.get("guests", 0.0)) - TrackCloser.GUESTS_CLEAR:
			close_words += " | chain corner: riders %.2f, with the chain %.2f" % [float(c.judged.get("guests", 0.0)), peek.chain_guests]
	if OS.get_environment("TRACE") != "":
		print("    closer: ", " | ".join(close_trace))
	if route.is_empty():
		if OS.get_environment("TRACE") != "":
			var e0: Dictionary = r.track.end_state(true)
			var ids0: PackedStringArray = PackedStringArray()
			for seg: TrackSegment in r.track.segments:
				ids0.append(seg.piece)
			print("    not closed: end %s dir %d z %d slope %d, station %s dir %d z %d, %d pieces: %s" % [e0["tile"], e0["dir"], e0["z"], e0["slope"], r.track.station_tile, r.track.station_dir, r.track.station_z, ids0.size(), " ".join(ids0)])
		return {"closed": false, "why": c.why if c.why != "" else "none", "shape": " ".join(shape), "close": close_words}
	var res: CommandResult = p.execute(TrackBuilder.route_command(p, id, route))
	if not res.ok or not r.track.is_circuit_complete():
		return {"closed": false, "why": "route " + res.error, "shape": " ".join(shape), "close": close_words}
	if OS.get_environment("TRACE") != "":
		var ids: PackedStringArray = PackedStringArray()
		for seg: TrackSegment in r.track.segments:
			ids.append(seg.piece + ("" if seg.flags == 0 else "*"))
		print("    %s: %s" % [type, " ".join(ids)])
	Fx.run_test(p, id)
	var t: TrackRide = r.track
	var out: Dictionary = {"closed": true, "shape": " ".join(shape), "passed": t.test_state == TrackRide.TestState.PASSED, "close": close_words,
		"close_ms": ms, "close_nodes": nodes, "how": how, "lifted": not lifted.is_empty(), "plain": plain, "fair": TrackEngineer.fair_share(p, r.def)}
	# The share of guests it suits, as the pass card says it.
	out["suits"] = RideMath.suits_percent(t.intensity, t.nausea)
	out["E"] = r.excitement if bool(out["passed"]) else -1
	_diag(p, r, n, "first" if bool(out["passed"]) else "failed")
	if bool(out["passed"]):
		_warn_tally(r, before, n)
		return out
	out["reason"] = _reason(t)
	out["in_route"] = t.hazard_segment > before
	out["fixed"] = false
	out["tests"] = 0
	out["ticks"] = 0
	out["ms"] = 0.0
	out["words"] = r.test_fail
	# NOENG=1: no engineer, for a quicker count of what passes at once.
	if OS.get_environment("NOENG") != "":
		return out
	var t1: int = Time.get_ticks_usec()
	var e: TrackEngineer = TrackEngineer.new(p, id)
	e.run_all()
	out["ms"] = float(Time.get_ticks_usec() - t1) / 1000.0
	out["tests"] = e.tests
	out["ticks"] = e.ticks
	if OS.get_environment("TRACE") != "":
		for line: String in e.trace:
			print("      ", line)
	if e.plan.is_empty():
		out["words"] = "WHY " + e.why
		return out
	var words: PackedStringArray = PackedStringArray()
	for change: Dictionary in e.plan["changes"]:
		words.append(str(change["words"]))
	out["words"] = "; ".join(words)
	if p.execute(e.plan["command"]).ok:
		Fx.run_test(p, id)
		out["fixed"] = r.track.test_state == TrackRide.TestState.PASSED
		out["suits"] = RideMath.suits_percent(r.track.intensity, r.track.nausea)
		# What the first passing plan suited: the plan before the search went
		# on after a pass.
		out["first"] = -1
		for line: String in e.trace:
			if line.begins_with("suits "):
				out["first"] = int(line.trim_prefix("suits ").get_slice("%", 0))
				break
		# What the offer said the ride would rate, against the real test.
		var said: Dictionary = e.plan.get("after", {})
		var real: Dictionary = {"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": int(out["suits"])}
		out["after_ok"] = said == real
		if said != real:
			out["words"] += " AFTER SAID %s REAL %s" % [said, real]
		if bool(out["fixed"]):
			out["E"] = r.excitement
			_diag(p, r, n, "fixed")
			_warn_tally(r, before, n)
		if not bool(out["fixed"]):
			out["words"] += " AFTER " + r.test_fail
	else:
		out["words"] += " REFUSED"
	return out


## FINISH: for each finished ride that passed, [suits, the finish has a
## higher peak than the rest, the finish lowers the share, the share were it
## no rougher than the rest, excitement, intensity].
var _forces: Array = []
## Ways home that go into the ground, and their pieces there.
var _under: PackedInt32Array = PackedInt32Array([0, 0])
## FINISH=1 or 2: each finished ride against Simple's finish, which the
## style's finisher works out first: [plain (0 or 1), excitement less
## Simple's, intensity less Simple's, suits, Simple's suits, added length over
## Simple's, ms], and the style's rides that failed their test.
var _styles: Array = []
var _style_fails: int = 0


func _print_forces() -> void:
	var shares: Array[int] = []
	var own_shares: Array[int] = []
	var e: Array[int] = []
	var i: Array[int] = []
	var higher: int = 0
	var lowers: int = 0
	for row: Array in _forces:
		shares.append(int(row[0]))
		own_shares.append(int(row[3]))
		e.append(int(row[4]))
		i.append(int(row[5]))
		higher += 1 if bool(row[1]) else 0
		lowers += 1 if bool(row[2]) else 0
	shares.sort()
	own_shares.sort()
	e.sort()
	i.sort()
	var mid: int = shares.size() / 2
	if shares.is_empty():
		return
	print("FINISH forces: %d rides, %d where the finish has a higher peak, %d where it lowers the share; median suits %d%%, were it no rougher %d%%; median E %d I %d" % [shares.size(), higher, lowers, shares[mid], own_shares[mid], e[mid], i[mid]])


## PHASES=1: the steps by phase (see _phase_rows), with the nodes they
## counted for each millisecond, and the style parts' nodes against time.
func _print_phases() -> void:
	var keys: Array = _phase_rows.keys()
	keys.sort()
	for k: Variant in keys:
		var row: PackedInt64Array = _phase_rows[k]
		print("PHASE %s: %d steps, %.0f ms, %d nodes, %.1f nodes a ms, slowest %.1f ms" % [k, row[0], float(row[1]) / 1000.0, row[2], float(row[2]) / maxf(0.001, float(row[1]) / 1000.0), float(row[3]) / 1000.0])
	var rates: Array[float] = []
	for v: Vector2i in _style_parts:
		if v.x > 200000:
			rates.append(float(v.y) / (float(v.x) / 1000.0))
	rates.sort()
	if not rates.is_empty():
		print("PHASE style parts over 0.2 s: %d, nodes a ms min %.1f median %.1f max %.1f" % [rates.size(), rates[0], rates[rates.size() / 2], rates[rates.size() - 1]])


## The styles against Simple (FINISH=1 or 2), over the rides that passed.
func _print_styles() -> void:
	if _styles.is_empty():
		return
	var plain: int = 0
	var e_up: int = 0
	var e_big: int = 0
	var i_big: int = 0
	var suits_ok: int = 0
	var suits_near: int = 0
	var quarter: int = 0
	var suits: Array[int] = []
	var simple_suits: Array[int] = []
	var ratios: Array[float] = []
	var ms: Array[float] = []
	var short: Vector2i = Vector2i.ZERO
	for row: Array in _styles:
		plain += int(row[0])
		ms.append(float(row[6]))
		if int(row[7]) == 1:
			short += Vector2i(1, int(row[0]))
		if int(row[0]) == 1:
			continue
		e_up += 1 if int(row[1]) > 0 else 0
		e_big += 1 if int(row[1]) >= 100 and int(row[2]) >= 100 else 0
		i_big += 1 if int(row[2]) >= 100 else 0
		suits_ok += 1 if int(row[3]) >= int(row[4]) else 0
		suits_near += 1 if int(row[3]) >= int(row[4]) - TrackFinisher.GENTLE_SUITS_SPARE else 0
		quarter += 1 if int(row[3]) >= 25 else 0
		suits.append(int(row[3]))
		simple_suits.append(int(row[4]))
		ratios.append(float(row[5]))
	suits.sort()
	simple_suits.sort()
	ratios.sort()
	var own: int = _styles.size() - plain
	@warning_ignore("integer_division")
	var mid: int = maxi(0, own - 1) / 2
	print("STYLE %d passing rides: %d of the style, %d plain (Simple's); %d failed their test" % [_styles.size(), own, plain, _style_fails])
	if own > 0:
		print("STYLE of the style's own: E above Simple's %d, E and I both +1.00 or more %d (I alone %d), suits at least Simple's %d (within %d points %d), suits 25%% or more %d; median suits %d%% (Simple's %d%%), median length %.1fx (p10 %.1fx, p90 %.1fx)" % [e_up, e_big, i_big, suits_ok, TrackFinisher.GENTLE_SUITS_SPARE, suits_near, quarter, suits[mid], simple_suits[mid], ratios[mid], ratios[int(0.1 * float(own - 1))], ratios[int(0.9 * float(own - 1))]])
	print("STYLE ms a finish %s" % _spread(ms))
	print("STYLE out of nodes on %d rides, %d of them plain" % [short.x, short.y])


## How long a way is, in m.
static func _way_length(way: PackedStringArray) -> float:
	var out: float = 0.0
	for item: String in way:
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p != null:
			out += p.length
	return out


## TEST_TICKS=1: the test of a finished copy, tick by tick, timed by how many
## trains move and whether the first train's lap is measured; then what parts
## of a substep's work cost, each timed alone at points along the track.
func _test_ticks(run: TrackRide) -> void:
	run.reset_trains()
	run.start_test()
	var rows: Dictionary = {}
	var ticks: int = 0
	var t0: int = Time.get_ticks_usec()
	while run.test_state == TrackRide.TestState.RUNNING and ticks < 40000:
		var moving: int = 0
		for tr: TrackTrain in run.trains:
			if tr.phase != TrackTrain.Phase.STATION and not tr.frozen:
				moving += 1
		var key: String = "%d moving%s" % [moving, ", lap" if run._lap.active else ""]
		var u0: int = Time.get_ticks_usec()
		run.step()
		var row: Vector2i = rows.get(key, Vector2i.ZERO)
		rows[key] = row + Vector2i(1, Time.get_ticks_usec() - u0)
		ticks += 1
	var parts: PackedStringArray = PackedStringArray()
	var names: Array = rows.keys()
	names.sort()
	for k: Variant in names:
		var row2: Vector2i = rows[k]
		parts.append("%s: %d ticks %.1f us a tick" % [k, row2.x, float(row2.y) / float(row2.x)])
	print("    TEST_TICKS %s, %d ticks %.0f ms, %d trains, %d pieces: %s" % [str(run.test_state), ticks, float(Time.get_ticks_usec() - t0) / 1000.0, run.trains.size(), run.segments.size(), "; ".join(parts)])
	# The parts, each called N times at points spread along the track.
	var n: int = 20000
	var total: float = run.segment_start(run.segments.size())
	var span: float = run.train_length()
	var ws: PackedFloat64Array = PackedFloat64Array()
	var segs: PackedInt32Array = PackedInt32Array()
	var rears: PackedInt32Array = PackedInt32Array()
	for i: int in n:
		var w: float = fposmod(float(i) * 7.31, total)
		ws.append(w)
		segs.append(run.segment_at(w))
		rears.append(run.segment_at(w - span))
	var cost: PackedStringArray = PackedStringArray()
	var c0: int = Time.get_ticks_usec()
	for i: int in n:
		run._search_near(ws[i], segs[i])
	cost.append("search_near %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run.segments[segs[i]].height_at(ws[i] - run.segment_start(segs[i]))
	cost.append("height_at+start %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run._flags_from(rears[i], segs[i])
	cost.append("flags_from %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run._frame_on(segs[i], ws[i] - run.segment_start(segs[i]))
	cost.append("frame_on %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run.segments[segs[i]].curvature_at(ws[i] - run.segment_start(segs[i]))
	cost.append("curvature_at %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	var fr: Transform3D = run._frame_on(segs[0], 0.0)
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run._felt(run.segments[segs[i]], ws[i] - run.segment_start(segs[i]), fr, 10.0, 1.0, 0.0, false)
	cost.append("felt %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		TrackCatalog.piece(run.segments[segs[i]].piece)
	cost.append("catalog piece %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run.segment_at(ws[i])
	cost.append("segment_at %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run.train_length()
		run.shuttle()
		run._has_pool()
	cost.append("length+shuttle+has_pool %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		TrackRide._numf(run.def.track, "max_speed", 1000.0)
	cost.append("numf max_speed %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run._carry2(ws[i])
	cost.append("carry2 %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run._hold(0, ws[i])
	cost.append("hold %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run._brake_from(rears[i], segs[i], TrackSegment.FLAG_BRAKE, TrackRide.DEFAULT_BRAKE)
	cost.append("brake_from %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		run._on_pool(ws[i])
	cost.append("on_pool %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	var lap: TrackLap = TrackLap.new()
	lap.begin(0.0, run.segments.size())
	c0 = Time.get_ticks_usec()
	for i: int in n:
		lap.sample(TrackRide.DT, 10.0, 1.0, 0.1, 5.0, 1.0, false, segs[i])
	cost.append("lap sample %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	c0 = Time.get_ticks_usec()
	for i: int in n:
		pass
	cost.append("empty loop %.2f" % (float(Time.get_ticks_usec() - c0) / n))
	print("    TEST_PARTS us a call: %s" % ", ".join(cost))


## FINISH=0 (simple), 1 (gentle) or 2 (wild), and VARIANT=v: the park's own
## One TEST step of f as TrackFinisher.step() makes it with STEP nodes, its
## ticks and the end of the test timed apart: a line for each over 4 ms.
func _tick_step(f: TrackFinisher) -> void:
	var per: int = TrackFinisher.TICK_COST * maxi(1, f._run.trains.size())
	@warning_ignore("integer_division")
	var most: int = maxi(1, f._slice(TrackFinisher.STEP) / per)
	var used: int = 0
	while used < most and f._left > 0 and f._run.test_state == TrackRide.TestState.RUNNING:
		var t0: int = Time.get_ticks_usec()
		f._run.step()
		var us: int = Time.get_ticks_usec() - t0
		if us > 4000:
			var lap: TrackLap = f._run.last_lap()
			print("    PROFILE_TICK %.1f ms, %d trains, %d pieces, test %s, lap %s" % [float(us) / 1000.0, f._run.trains.size(), f._run.segments.size(), f._run.test_state, "done" if lap != null and lap.done else "on"])
		used += 1
		f._left -= 1
		if f._stuck():
			break
	f.nodes += used * per
	f.ticks += used
	if f._run.test_state != TrackRide.TestState.RUNNING or f._left <= 0:
		var t1: int = Time.get_ticks_usec()
		f._tested()
		var us2: int = Time.get_ticks_usec() - t1
		if us2 > 4000:
			print("    PROFILE_TESTED %.1f ms, now %s" % [float(us2) / 1000.0, TrackFinisher.Phase.keys()[f._phase]])


## finish (TrackFinisher) in place of Close circuit, a step at a time as the
## track tool runs it, then its command and the test, with no engineer. The
## line says how many pieces it took off, how many climbs it put the chain
## on, the slowest step, and when its guess was not what the test found.
func _finish_one(p: Park, r: Ride, n: int, shape: String) -> Dictionary:
	var style: int = int(OS.get_environment("FINISH"))
	var which: int = int(OS.get_environment("VARIANT")) if OS.get_environment("VARIANT") != "" else 0
	var built: int = r.track.front_count
	if OS.get_environment("PROFILE") != "":
		_profile_closer(p, r)
	if OS.get_environment("ENDS") != "":
		# Where the open end is with k pieces off, k from 0 to 5, and the
		# station's end the way home comes into.
		var said: PackedStringArray = PackedStringArray()
		var c: TrackRide = TrackFinisher._copy(r.track)
		for k: int in 6:
			if k > 0:
				if c.front_count < 1:
					break
				c.remove_last(true)
			var e: Dictionary = c.end_state(true)
			said.append("off %d: %s dir %d z %d slope %d bank %d (%s)" % [k, str(e["tile"]), int(e["dir"]), int(e["z"]), int(e["slope"]), int(e["bank"]), c.segments[c.front_count].piece])
		var b: Dictionary = r.track.end_state(false)
		said.append("station end %s dir %d z %d" % [str(b["tile"]), int(b["dir"]), int(b["z"])])
		print("    ENDS %d: %s" % [n, "; ".join(said)])
	# UNDERGROUND=1: the finish may build under the ground, as in the sandbox.
	# The player's part was built without it, the same as ever.
	p.world.underground = OS.get_environment("UNDERGROUND") != ""
	var f: TrackFinisher = TrackFinisher.new(p, r.id, style, which)
	# Gentle and Wild start from Simple's finish, as the track tool hands it
	# over (TrackFinisher.base), so the time is the style's own search. BASE=0:
	# the style's finisher looks for Simple's again first, its time counted.
	if style != TrackFinisher.Style.SIMPLE and OS.get_environment("BASE") != "0":
		var simple: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
		while not simple.step(1000000):
			pass
		f.base = simple.base_out()
		if OS.get_environment("GUESS") != "" and OS.get_environment("GUESS") != "off":
			_self_guess(simple)
	# GUESS=1: the excitement guess before each test of the style, and what
	# the test found, on the trace (TrackFinisher.guess_log).
	# GUESS=off: no guess at all, every candidate tested (guess_off).
	f.guess_log = OS.get_environment("GUESS") != "" and OS.get_environment("GUESS") != "off"
	f.guess_off = OS.get_environment("GUESS") == "off"
	var t0: int = Time.get_ticks_usec()
	# BUDGET=n: the style's search looks at n nodes at most, 0 for no limit.
	if OS.get_environment("BUDGET") != "":
		f.node_budget = int(OS.get_environment("BUDGET")) if int(OS.get_environment("BUDGET")) > 0 else 1 << 40
	var slowest: int = 0
	var slow_in: String = ""
	var style_part: Vector2i = Vector2i.ZERO
	# When a style search found the open end boxed in and took more of the
	# player's pieces off (TrackFinisher.MORE_OFF), in ms from the start, and
	# the style's nodes spent by then.
	var boxed_ms: float = -1.0
	var boxed_nodes: int = 0
	# PHASES_RIDE=1: this finish's steps by the phase they start in, the
	# closer's phase too (as slow_in names it): [microseconds, nodes].
	var ride_rows: Dictionary = {}
	while true:
		var s0: int = Time.get_ticks_usec()
		var phase0: String = TrackFinisher.Phase.keys()[f._phase]
		var fnodes0: int = f.nodes
		var in_style: bool = f._style_mode
		var leads0: TrackLeads = f._leads
		var lead_notes: int = leads0.trace.size() if leads0 != null else 0
		var was: String = TrackFinisher.Phase.keys()[f._phase]
		if f._phase == TrackFinisher.Phase.CLOSE and f._closer != null:
			was += "/" + str(TrackCloser.Phase.keys()[f._closer._phase])
			# PHASES_RIDE: a window's making by the stage it is at.
			var making: TrackCloser.Shared = f._closer._wide if f._closer._phase == TrackCloser.Phase.WIDE_SETUP else f._closer._shared
			if (f._closer._phase == TrackCloser.Phase.SETUP or f._closer._phase == TrackCloser.Phase.WIDE_SETUP) and making != null:
				was += " s%d" % making._stage
		if f._phase == TrackFinisher.Phase.TEST:
			was += " %d" % f.tests
		var notes: int = f._closer.trace.size() if f._closer != null else 0
		var judged: int = f._closer._judged_here if f._closer != null else 0
		var nodes0: int = f._closer.nodes if f._closer != null else 0
		# PROFILE_TICKS=1: a test's tick and what comes after the test timed
		# apart, the same work as the finisher's own TEST step.
		if OS.get_environment("PROFILE_TICKS") != "" and f._phase == TrackFinisher.Phase.TEST and f._run != null:
			_tick_step(f)
			continue
		var run0: TrackRide = f._run if f._phase == TrackFinisher.Phase.TEST else null
		var over: bool = f.step()
		var us: int = Time.get_ticks_usec() - s0
		# PEAKS=1: after each test of the style, the finish's pieces that push
		# riders past what the excitement takes well (RATINGS 8.1).
		if OS.get_environment("PEAKS") != "" and run0 != null and f._run != run0 and in_style:
			_peaks_of(f, run0)
		var row0: PackedInt64Array = _phase_rows.get(phase0, PackedInt64Array([0, 0, 0, 0]))
		row0[0] += 1
		row0[1] += us
		row0[2] += f.nodes - fnodes0
		row0[3] = maxi(row0[3], us)
		_phase_rows[phase0] = row0
		if in_style:
			style_part += Vector2i(us, f.nodes - fnodes0)
		if OS.get_environment("PHASES_RIDE") != "":
			var rr: Vector2i = ride_rows.get(was, Vector2i.ZERO)
			ride_rows[was] = rr + Vector2i(us, f.nodes - fnodes0)
		if OS.get_environment("PROFILE_FINISH") != "" and us > 8000 and phase0 != "CLOSE":
			var said: String = " ".join(leads0.trace.slice(lead_notes)) if leads0 != null else ""
			print("    PROFILE_STEP %.1f ms %s>%s nodes %d %s" % [float(us) / 1000.0, phase0, TrackFinisher.Phase.keys()[f._phase], f.nodes - fnodes0, said])
		if OS.get_environment("PROFILE_FINISH") != "" and us > 8000 and f._closer != null:
			print("    PROFILE_FINISH %.1f ms %s>%s nodes %d judged %d->%d %s" % [float(us) / 1000.0, was, TrackCloser.Phase.keys()[f._closer._phase], f._closer.nodes - nodes0, judged, f._closer._judged_here, " ".join(f._closer.trace.slice(notes))])
		if us > slowest:
			slowest = us
			slow_in = was + ">" + str(TrackFinisher.Phase.keys()[f._phase])
		if boxed_ms < 0.0 and f._off_round > 0:
			boxed_ms = float(Time.get_ticks_usec() - t0) / 1000.0
			boxed_nodes = f._spent()
		if over:
			break
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	_slowest_step = maxi(_slowest_step, slowest)
	if OS.get_environment("PHASES_RIDE") != "":
		var parts: PackedStringArray = PackedStringArray()
		var names: Array = ride_rows.keys()
		names.sort()
		for k: Variant in names:
			var rr2: Vector2i = ride_rows[k]
			parts.append("%s %.0f ms %d nodes" % [k, float(rr2.x) / 1000.0, rr2.y])
		print("    PHASES %d: %s" % [n, ", ".join(parts)])
	if style != TrackFinisher.Style.SIMPLE:
		_style_parts.append(style_part)
	var turns: Vector4i = TrackFinisher.shape_of(f.route)
	if not f.route.is_empty():
		_shapes[0] += 1
		_shapes[1] += turns.x
		_shapes[2] += turns.y
		_shapes[3] += turns.z
		_shapes[4] += 1 if turns.z > 0 else 0
		_shapes[5] += turns.w
		_shapes[6] += 1 if turns.w > 0 else 0
	var words: String = "finish off %d, %d pieces (%d curves, %d flips, %d at once, %d up), %d chained, %d tests, %d ticks, %d nodes, %.0f ms, slowest step %.1f ms (%s)" % [f.take_off, f.route.size(), turns.x, turns.y, turns.z, turns.w, f.lifted.size(), f.tests, f.ticks, f.nodes, ms, float(slowest) / 1000.0, slow_in]
	if boxed_ms >= 0.0:
		words += ", boxed in at %.0f ms and %d nodes" % [boxed_ms, boxed_nodes]
	if OS.get_environment("ROUTE") != "":
		print("    route: ", " ".join(f.route))
	if OS.get_environment("TRACE") != "":
		print("    finisher: ", " | ".join(f.trace))
	if OS.get_environment("TRAINS") != "" and f._best_run != null and f._best_run.trains.size() > 1:
		_trains(f)
	if f.route.is_empty():
		return {"closed": false, "why": f.why if f.why != "" else "none", "shape": shape, "close": words}
	if OS.get_environment("PROFILE_TEST") != "":
		# What starting a test on a copy costs, part by part.
		var u0: int = Time.get_ticks_usec()
		var copy: TrackRide = TrackFinisher._copy(f._cut)
		var u1: int = Time.get_ticks_usec()
		var run: TrackRide = TrackFinisher.finished_copy(f._cut, f.lifted, f.route, f.launch)
		var u2: int = Time.get_ticks_usec()
		run.reset_trains()
		var u3: int = Time.get_ticks_usec()
		run.start_test()
		var u4: int = Time.get_ticks_usec()
		copy.refresh()
		var u5: int = Time.get_ticks_usec()
		print("    test start: copy %.1f ms, finished copy %.1f ms, trains %.1f ms, start %.1f ms, a refresh %.1f ms, %d pieces, %d trains" % [(u1 - u0) / 1000.0, (u2 - u1) / 1000.0, (u3 - u2) / 1000.0, (u4 - u3) / 1000.0, (u5 - u4) / 1000.0, run.segments.size(), run.trains.size()])
	if OS.get_environment("TEST_TICKS") != "":
		_test_ticks(TrackFinisher.finished_copy(f._cut, f.lifted, f.route, f.launch))
	var res: CommandResult = p.execute(f.command())
	if not res.ok or not r.track.is_circuit_complete():
		return {"closed": false, "why": "route " + res.error, "shape": shape, "close": words}
	Fx.run_test(p, r.id)
	var t: TrackRide = r.track
	var passed: bool = t.test_state == TrackRide.TestState.PASSED
	var out: Dictionary = {"closed": true, "shape": shape, "passed": passed, "close": words, "close_ms": ms, "close_nodes": f.nodes,
		"how": "finish", "lifted": not f.lifted.is_empty(), "plain": false, "fair": TrackEngineer.fair_share(p, r.def)}
	out["suits"] = RideMath.suits_percent(t.intensity, t.nausea)
	out["E"] = r.excitement if passed else -1
	var real: Dictionary = {"passes": passed, "excitement": r.excitement if passed else -1, "intensity": r.intensity if passed else -1,
		"nausea": r.nausea if passed else -1, "suits": maxi(int(out["suits"]), 0) if passed else -1, "pieces": f.route.size()}
	if f.guess != real:
		out["close"] = str(out["close"]) + " GUESS %s REAL %s" % [f.guess, real]
	# The pieces of the way home that go into the ground (a tunnel mouth or
	# deeper), as Underground.box_state counts them.
	var way_from: int = built - f.take_off + 1
	var under: int = 0
	for i: int in range(way_from, mini(way_from + f.route.size(), t.segments.size())):
		for box: Array in t.segments[i].boxes:
			if Underground.box_state(p.world, box) != Underground.SURFACE:
				under += 1
				break
	_under[0] += 1 if under > 0 else 0
	_under[1] += under
	if under > 0:
		out["close"] = str(out["close"]) + " | UNDER %d" % under
	if passed:
		# The worst forces of the real test on the finish's pieces and on the rest.
		var first: int = built - f.take_off + 1
		var pf: Dictionary = TrackFinisher.part_forces(t, first, first + f.route.size() - 1)
		if not pf.is_empty():
			var o: Vector3 = pf["own"]
			var d: Vector3 = pf["added"]
			var higher: bool = d.x > o.x + 0.05 or d.y > o.y + 0.05 or d.z < o.z - 0.05
			var lowers: bool = int(pf["suits_own"]) > int(pf["suits"])
			_forces.append([int(pf["suits"]), higher, lowers, int(pf["suits_own"]), r.excitement, r.intensity])
			out["close"] = str(out["close"]) + " | own lat %.2f hi %.2f lo %.2f, added lat %.2f hi %.2f lo %.2f%s, suits %d own %d%s" % [o.x, o.y, o.z, d.x, d.y, d.z, " HIGHER" if higher else "", int(pf["suits"]), int(pf["suits_own"]), " LOWERS" if lowers else ""]
	if style != TrackFinisher.Style.SIMPLE and not f._simple.is_empty():
		var said: Dictionary = f._simple["said"]
		var ratio: float = _way_length(f.route) / maxf(1.0, _way_length(f._simple["way"]))
		if passed:
			_styles.append([1 if f.plain else 0, r.excitement - int(said["excitement"]), r.intensity - int(said["intensity"]), int(out["suits"]), int(said["suits"]), ratio, ms, 1 if f.out_of_nodes else 0])
		else:
			_style_fails += 1
		out["close"] = str(out["close"]) + " | STYLE %s E %d (Simple %d) I %d (%d) suits %d%% (%d%%) length %.1fx" % ["PLAIN" if f.plain else "own", r.excitement, int(said["excitement"]), r.intensity, int(said["intensity"]), int(out["suits"]), int(said["suits"]), ratio]
	if passed:
		return out
	out["reason"] = _reason(t)
	out["in_route"] = t.hazard_segment > built - f.take_off
	out["fixed"] = false
	out["tests"] = 0
	out["ticks"] = 0
	out["ms"] = 0.0
	out["words"] = r.test_fail
	return out


## TRAINS=1: the finish f took tested again on a copy, with all its trains
## and with its first train alone: for each the ticks, those to the first
## train's lap and the time, the ticks each train spent moving, still on the
## track and in the station, the ratings, the measurements and the forces
## of the way home (TrackFinisher.part_forces).
func _trains(f: TrackFinisher) -> void:
	var said: PackedStringArray = PackedStringArray()
	for one: bool in [false, true]:
		var run: TrackRide = TrackFinisher.finished_copy(f._cut, f._chain, f._way, f._launch, f._trims, f._trim_tenths)
		if one:
			run.train_count = 1
		run.reset_trains()
		run.start_test()
		var t0: int = Time.get_ticks_usec()
		var ticks: int = 0
		var first_round: int = -1
		var first_us: int = 0
		var held: int = 0
		var moving: int = 0
		var waiting: int = 0
		while run.test_state == TrackRide.TestState.RUNNING and ticks < 200000:
			for tr: TrackTrain in run.trains:
				if tr.phase == TrackTrain.Phase.STATION:
					waiting += 1
				elif tr.speed == 0.0:
					held += 1
				else:
					moving += 1
			run.step()
			ticks += 1
			if first_round < 0 and run.measurements != null:
				first_round = ticks
				first_us = Time.get_ticks_usec() - t0
		var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		var pf: Dictionary = TrackFinisher.part_forces(run, f._cut.front_count + 1, f._cut.front_count + f._way.size())
		var m: RideMeasurements = run.measurements
		var ms_line: String = "none" if m == null else "top %.4f avg %.4f hi %.4f lo %.4f lat %.4f air %.4f drops %d big %.4f inv %d len %.3f time %.4f h %.3f" % [m.top_speed, m.average_speed, m.g_vertical_max, m.g_vertical_min, m.g_lateral, m.airtime, m.drops, m.biggest_drop, m.inversions, m.length, m.lap_time, m.max_height]
		said.append("%s: %d trains state %d E %d I %d N %d, %d ticks (first round %d at %.0f ms), %.0f ms, train ticks moving %d held %d in station %d, m %s, pf %s" % ["one" if one else "all", run.trains.size(), run.test_state, run.excitement, run.intensity, run.nausea, ticks, first_round, float(first_us) / 1000.0, ms, moving, held, waiting, ms_line, str(pf)])
	print("    TRAINS ", " || ".join(said))


## PEAKS=1: the pieces of the finish of test run that push riders past
## 1.4 g sideways, 4.5 g into the seat or -1.0 g, by the test lap: L for the
## lead, W for the way home, with the speed the train came to each at.
func _peaks_of(f: TrackFinisher, run: TrackRide) -> void:
	var lap: TrackLap = run.last_lap()
	if lap == null or not lap.by_piece:
		print("      PEAKS none")
		return
	var n: int = f._cut.front_count
	var words: PackedStringArray = PackedStringArray()
	var top: Vector3 = Vector3(0.0, 1.0, 1.0)
	for k: int in range(n + 1, mini(run.segments.size(), lap.win_lat.size())):
		var i: int = k - n - 1
		var part: String = "L" if i < f._lead.size() else "W"
		top = Vector3(maxf(top.x, lap.win_lat[k]), maxf(top.y, lap.win_hi[k]), minf(top.z, lap.win_lo[k]))
		if lap.win_lat[k] > 1.4 or lap.win_hi[k] > 4.5 or lap.win_lo[k] < -1.0:
			var pc: TrackPiece = TrackCatalog.piece(run.segments[k].piece)
			var raw: Vector3 = pc.forces(lap.in_speed[k]) if pc != null else Vector3.ZERO
			words.append("%s%d %s %.1f m/s lat %.2f hi %.2f lo %.2f (piece %.2f %.2f %.2f)" % [part, i, run.segments[k].piece, lap.in_speed[k], lap.win_lat[k], lap.win_hi[k], lap.win_lo[k], raw.x, raw.y, raw.z])
	var own: Vector3 = Vector3(0.0, 1.0, 1.0)
	for k: int in range(1, mini(n + 1, lap.win_lat.size())):
		own = Vector3(maxf(own.x, lap.win_lat[k]), maxf(own.y, lap.win_hi[k]), minf(own.z, lap.win_lo[k]))
	print("      PEAKS test %d, %s, E %d: own lat %.2f hi %.2f lo %.2f, finish lat %.2f hi %.2f lo %.2f; lead %d, way %d | %s" % [f.tests, "passed" if run.test_state == TrackRide.TestState.PASSED else "failed", run.excitement, own.x, own.y, own.z, top.x, top.y, top.z, f._lead.size(), f._way.size() - f._lead.size(), " | ".join(words)])


## GUESS=1: Simple's finish guessed from its own test lap on from the first
## piece of its way home (TrackFinisher.excite_guess), as "SELF guess real
## meters microseconds": the guess against the test with nothing changed,
## and what the guess costs for the meters it walks.
func _self_guess(simple: TrackFinisher) -> void:
	if simple._simple.is_empty() or not (simple._simple.get("run") is TrackRide):
		print("    SELF none")
		return
	var run: TrackRide = simple._simple["run"]
	var from: int = simple._guess_from(run)
	var t0: int = Time.get_ticks_usec()
	var e: int = simple.excite_guess(run)
	var us: int = Time.get_ticks_usec() - t0
	var walked: float = run.segment_start(run.segments.size()) - run.segment_start(from) if from > 0 else 0.0
	print("    SELF %d %d %.0f %d" % [e, run.excitement, walked, us])


## PROFILE=1: Close circuit on its own, a step at a time, and each step over
## 8 ms with the phase it ran in and what the closer noted then.
func _profile_closer(p: Park, r: Ride) -> void:
	var c: TrackCloser = TrackCloser.new(p, r.id)
	var steps: int = 0
	while true:
		var was: String = str(TrackCloser.Phase.keys()[c._phase])
		var notes: int = c.trace.size()
		var judged: int = c._judged_here
		var searching: bool = c._search != null
		var s0: int = Time.get_ticks_usec()
		var over: bool = c.step()
		var us: int = Time.get_ticks_usec() - s0
		steps += 1
		if us > 8000:
			print("    PROFILE step %d %.1f ms %s>%s search %s->%s judged %d->%d %s" % [steps, float(us) / 1000.0, was, TrackCloser.Phase.keys()[c._phase], searching, c._search != null, judged, c._judged_here, " ".join(c.trace.slice(notes))])
		if over:
			break


## TRACE=1, after a stall no chain mends (TrackCloser.lifted_copy is null):
## where the train stops on the track as built and after each climb the
## chain goes on, as lifted_copy goes.
func _stall_trace(p: Park, r: Ride) -> void:
	var copy: TrackRide = r.track.plan_copy()
	copy.friction = r.track.friction
	copy.drag = r.track.drag
	var words: PackedStringArray = PackedStringArray()
	for n: int in TrackCloser.STALL_CLIMBS + 1:
		var g: Dictionary = copy.guess()
		var stop: int = int(g["stall_at"])
		if not bool(g["stalls"]) or stop < 1 or stop > copy.front_count:
			words.append("gets there")
			break
		var climb: PackedInt32Array = copy.climb_without_lift(stop)
		var back: int = -1
		if climb.is_empty():
			back = TrackArea._climb_behind(copy, stop)
			if back >= 0:
				climb = copy.climb_without_lift(back)
		words.append("stops on %d (%s)%s, chain on %s" % [stop + 1, copy.segments[stop].piece, " behind %d" % (back + 1) if back >= 0 else "", ",".join(Array(climb).map(func(k: int) -> String: return str(k + 1)))])
		if climb.is_empty():
			break
		for k: int in climb:
			var seg: TrackSegment = copy.segments[k].copy()
			seg.flags = TrackSegment.FLAG_LIFT
			copy.segments[k] = seg
		copy.refresh()
	print("    stall: ", "; ".join(words))


## DIAG=1: what makes a tested coaster hard to ride, as one line: its
## ratings and share of guests, the intensity terms (RATINGS: vertical,
## negative, sideways, speed, inversions, drop; each times a_i), and the
## pieces past a force limit (TrackArea.sore_spots), with who built them.
func _diag(p: Park, r: Ride, n: int, what: String) -> void:
	if OS.get_environment("DIAG") == "":
		return
	var t: TrackRide = r.track
	var m: RideMeasurements = t.measurements
	if m == null:
		return
	var a_i: float = float(t.def.track.get("a_i", 1.0))
	var g_hi: float = m.g_vertical_max
	var g_lo: float = m.g_vertical_min
	var g_lat: float = m.g_lateral
	var vert: float = (maxf(0.0, g_hi - 1.0) + 2.0 * maxf(0.0, g_hi - 4.5)) * a_i
	var neg: float = (maxf(0.0, -g_lo) + 3.0 * maxf(0.0, -g_lo - 1.0)) * a_i
	var lat: float = (1.5 * g_lat + 4.0 * maxf(0.0, g_lat - 1.4)) * a_i
	var speed: float = 1.5 * TrackRatings.sat(m.top_speed, 25.0) * a_i
	var inv: float = 1.5 * TrackRatings.sat(float(m.inversions), 4.0) * a_i
	var drop: float = TrackRatings.sat(m.biggest_drop, 40.0) * a_i
	var spots: PackedStringArray = PackedStringArray()
	for spot: Dictionary in TrackArea.sore_spots(p, r.id):
		var i: int = int(spot["segment"])
		spots.append("%s@%d:%s=%.2f(%s,%s)" % [spot["kind"], i + 1, t.segments[i].piece, float(spot["value"]), spot["cure"], spot["by"]])
	print("DIAG %d %s %s suits %d E %d I %d N %d | g_hi %.2f g_lo %.2f g_lat %.2f v %.1f | vert %.2f neg %.2f lat %.2f speed %.2f inv %.2f drop %.2f b_i %.2f | %s" % [n, t.def.id, what,
			RideMath.suits_percent(t.intensity, t.nausea), t.excitement, t.intensity, t.nausea, g_hi, g_lo, g_lat, m.top_speed, vert, neg, lat, speed, inv, drop, float(t.def.track.get("b_i", 0.0)), " ".join(spots)])


func _ok(p: Park, r: Ride, family: String) -> bool:
	return TrackBuilder.family_state(p, r.def, family) == "ok"


## Builds the pieces in order at the front; when one is refused, takes back
## the ones this call built and returns false.
func _build(p: Park, r: Ride, ids: Array) -> bool:
	var built: int = 0
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		if TrackCatalog.piece(parts[0]) == null:
			break
		var cmd: Dictionary = TrackArea.track_build(r.id, true, parts[0], parts[1] if parts.size() > 1 else "", 0)
		var est: Dictionary = TrackBuilder.estimate(p, cmd)
		if OS.get_environment("HINT") != "":
			var lean: Dictionary = _lean_hint(p, r, cmd, est)
			if not lean.is_empty():
				cmd = lean["cmd"]
				est = lean["est"]
				_hints += 1
		var said: String = ""
		if bool(est.get("stalls", false)):
			said = "stall"
		elif float(est.get("g_lat", 0.0)) > TrackTool.MAX_G_LAT:
			said = "sharp"
		elif float(est.get("g_vert", 0.0)) > TrackTool.MAX_G_VERT:
			said = "dip"
		var at: int = r.track.segments.size()
		var res: CommandResult = p.execute(cmd)
		if res.ok:
			_warned[at] = said
		if not res.ok:
			if OS.get_environment("TRACE") != "":
				print("      refused %s: %s %s" % [item, res.error, res.data])
			break
		built += 1
	if built == ids.size():
		return true
	for k: int in built:
		p.execute(TrackArea.track_remove_last(r.id, true))
	return false


## As the track tool's lean hint: for a flat curve the train would take
## past MAX_G_LAT, the leaning curve of the lean the type has that leaves
## the least sideways force within MAX_G_VERT, when it takes the curve
## within MAX_G_LAT: {"cmd", "est"}. {} otherwise.
func _lean_hint(p: Park, r: Ride, cmd: Dictionary, est: Dictionary) -> Dictionary:
	if est.is_empty() or bool(est.get("stalls", false)) or float(est.get("g_lat", 0.0)) <= TrackTool.MAX_G_LAT:
		return {}
	var flat: TrackPiece = TrackCatalog.piece(str(cmd["piece"]))
	var out: Dictionary = {}
	for level: int in [1, 2]:
		var q: TrackPiece = TrackCatalog.lean_curve_of(flat, level)
		if q == null or not TrackBuilder.piece_allowed(p, r.def, q):
			continue
		var c: Dictionary = cmd.duplicate()
		c["piece"] = q.id
		var e: Dictionary = TrackBuilder.estimate(p, c)
		if e.is_empty() or bool(e.get("stalls", false)) or float(e.get("g_vert", 0.0)) > TrackTool.MAX_G_VERT or float(e.get("g_lat", 9.0)) > TrackTool.MAX_G_LAT:
			continue
		if out.is_empty() or float(e["g_lat"]) < float((out["est"] as Dictionary)["g_lat"]):
			out = {"cmd": c, "est": e}
	return out


## A curve of a size the type has, either way.
func _curve(p: Park, r: Ride, rng: RandomNumberGenerator) -> String:
	var sizes: Array = r.def.track.get("curve_sizes", ["medium"])
	var size: String = str(sizes[rng.randi_range(0, sizes.size() - 1)])
	var id: String = "curve_%s_%s" % [size, "l" if rng.randf() < 0.5 else "r"]
	return id if TrackCatalog.piece(id) != null else ""


## Down to the station's height, gentle or steep.
func _drop(p: Park, r: Ride, steep: bool) -> void:
	var z0: int = r.track.station_z
	var z: int = int(r.track.end_state(true)["z"])
	if z <= z0:
		return
	var first: Array = ["slope_0_m1", "slope_m1_m2"] if steep else ["slope_0_m1"]
	var last: Array = ["slope_m2_m1", "slope_m1_0"] if steep else ["slope_m1_0"]
	var mid: String = "slope_m2_m2" if steep else "slope_m1_m1"
	var ends: int = 0
	for id: Variant in first + last:
		ends += TrackCatalog.piece(str(id)).rise
	var step: int = TrackCatalog.piece(mid).rise
	var count: int = maxi(0, (z0 - z - ends) / step) if step < 0 else 0
	var down: Array = first.duplicate()
	for k: int in count:
		down.append(mid)
	down.append_array(last)
	if not _build(p, r, down) and steep:
		_drop(p, r, false)


## One part of the mix, built when it fits: its name, or "" when skipped.
func _element(p: Park, r: Ride, rng: RandomNumberGenerator) -> String:
	var hand: String = "l" if rng.randf() < 0.5 else "r"
	var z0: int = r.track.station_z
	var z: int = int(r.track.end_state(true)["z"])
	var kinds: Array = ["hill", "curve", "curve", "straight"]
	if _ok(p, r, "helix"):
		kinds.append("helix")
	if _ok(p, r, "vertical_loop"):
		kinds.append("loop")
	if _ok(p, r, "inline_roll"):
		kinds.append("roll")
	if _ok(p, r, "corkscrew"):
		kinds.append("corkscrew")
	var kind: String = str(kinds[rng.randi_range(0, kinds.size() - 1)])
	var ids: Array = []
	match kind:
		"hill":
			var k: int = rng.randi_range(0, 2)
			ids = ["slope_0_1"]
			for i: int in k:
				ids.append("slope_1_1")
			ids.append_array(["slope_1_0", "slope_0_m1"])
			for i: int in k:
				ids.append("slope_m1_m1")
			ids.append("slope_m1_0")
		"curve":
			var c: String = _curve(p, r, rng)
			if c == "":
				return ""
			ids = [c]
			if rng.randf() < 0.4:
				ids.append(c)
		"straight":
			for i: int in rng.randi_range(1, 3):
				ids.append("straight")
		"helix":
			var way: String = "down" if z > z0 + 4 else "up"
			ids = ["bank_0_%s1" % hand, "helix_large_%s_%s_b1" % [hand, way], "bank_%s1_0" % hand]
		"loop":
			ids = ["loop_%s_%s" % ["large" if rng.randf() < 0.5 else "medium", hand]]
		"roll":
			ids = ["inline_roll_" + hand]
		"corkscrew":
			ids = ["corkscrew_" + hand]
	return kind if _build(p, r, ids) else ""


func _reason(t: TrackRide) -> String:
	if t.fail_overrun:
		return "overrun"
	match t.fail_hazard:
		TrackRide.Hazard.ROLLED_BACK, TrackRide.Hazard.STALLED:
			if TrackArea._element_near(t, t.hazard_segment) >= 0:
				return "slow_element"
			for k: int in range(maxi(1, t.hazard_segment - 6), t.hazard_segment + 1):
				if k < t.segments.size() and t.segments[k].flags & (TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK) != 0:
					return "slow_after_brakes"
			return "slow_climb"
		TrackRide.Hazard.CRASHED:
			return "off_end" if t.fail_off_end else "crash"
		TrackRide.Hazard.TOO_FAST:
			return "too_fast"
	return "lap_too_long"


## JUDGE=1: a closer that prints each way it judges, with what the walk of
## the train said.
class PeekCloser extends TrackCloser:
	## Prints each way it judges (JUDGE=1).
	var loud: bool = false
	## The least riders' count ("guests") of a judged way with the chain
	## that gets the train home: to tell when a way with none was taken
	## though riders would clearly like one with the chain more.
	var chain_guests: float = INF

	func _keep(way: PackedStringArray, j: Dictionary) -> void:
		if float(j.get("bad", 1.0e9)) < TrackCloser.BAD_FAIL and TrackCloser._lifts(way) > 0:
			chain_guests = minf(chain_guests, float(j.get("guests", INF)))
		if not loud:
			super._keep(way, j)
			return
		print("      judged %s: ok %s bad %.2f lat %.2f up %.2f down %.2f in %.1f slowest %.1f m/s guests %.2f | %s" % [Phase.keys()[_phase], j.get("ok"), float(j.get("bad", 0.0)), float(j.get("g_lat", 0.0)),
				float(j.get("g_vert", 0.0)), float(j.get("g_vert_min", 0.0)), float(j.get("speed", 0.0)), float(j.get("slowest", 0.0)), float(j.get("guests", 0.0)), " ".join(way)])
		super._keep(way, j)


## The player curves (pieces before the way home) that threw riders past
## the sideways limit in the last passing test, counted by what the ghost
## said before each was built (_warned). WARN=1 prints them per coaster.
func _warn_tally(r: Ride, player: int, n: int) -> void:
	var t: TrackRide = r.track
	var lap: TrackLap = t.last_lap()
	if lap == null or not lap.by_piece:
		return
	var words: PackedStringArray = PackedStringArray()
	for i: int in range(1, mini(player + 1, lap.win_lat.size())):
		var p: TrackPiece = TrackCatalog.piece(t.segments[i].piece)
		if p == null or p.turn == 0 or lap.win_lat[i] <= TrackRatings.G_LAT_LIMIT:
			continue
		var said: String = str(_warned.get(i, "?"))
		_warn_counts[said] = int(_warn_counts.get(said, 0)) + 1
		words.append("%d:%s=%.2f(%s)" % [i + 1, t.segments[i].piece, lap.win_lat[i], said if said != "" else "none"])
	if OS.get_environment("WARN") != "" and not words.is_empty():
		print("    WARN %d: %s" % [n, " ".join(words)])
