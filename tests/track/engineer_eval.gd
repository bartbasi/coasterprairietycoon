# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test: how often the park engineer (TrackEngineer) mends a broken
## coaster, and how long it takes. Every ready design is placed and broken
## each of the ways in KINDS (chain off, trims too slow, launch at its
## least, and so on); when its test then fails, the engineer looks, its plan
## runs, and the test runs again. With LOOPS set, small hills before big
## loops too. It prints a line a case and the share fixed for each reason.
## Run from the repo root, one engine at a time:
##   BATCH_OFF=1 bash scripts/cpu.sh 1500 --headless --path . --script res://tests/track/engineer_eval.gd
## Optional: ONLY=part,part (design ids that contain one), KINDS=a,b,
## TRACE=1 (what it tried), LOOPS=1. About 10 minutes for all on the dev PC.
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const KINDS: Array = ["no_chain", "chain_top_only", "slow_lift", "block_low", "no_trims", "slow_trims", "launch_max", "launch_min", "no_chain_no_trims"]

func _break(p: Park, r: Ride, kind: String) -> bool:
	var t: TrackRide = r.track
	var cmds: Array[Dictionary] = []
	var n: int = t.segments.size()
	match kind:
		"no_chain", "no_chain_no_trims":
			for i: int in range(1, n):
				if t.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "", 0))
			if kind == "no_chain_no_trims":
				for i: int in range(1, n):
					if t.segments[i].flags & TrackSegment.FLAG_BRAKE != 0:
						cmds.append(TrackArea.track_modify(r.id, i, "", 0))
		"chain_top_only":
			for i: int in range(1, n - 1):
				if t.segments[i].flags & TrackSegment.FLAG_LIFT != 0 and t.segments[i + 1].flags & TrackSegment.FLAG_LIFT != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "", 0))
		"slow_lift":
			var lim: Vector2i = TrackArea.speed_limits(r.def, "lift")
			if lim.y > 0 and t.has_lift() and TrackArea.speed_of(t, "lift") > lim.x:
				cmds.append(TrackArea.track_speed(r.id, "lift", lim.x))
		"block_low":
			for i: int in range(1, n):
				if t.segments[i].flags & TrackSegment.FLAG_BLOCK != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "block", 10))
		"no_trims":
			for i: int in range(1, n):
				if t.segments[i].flags & TrackSegment.FLAG_BRAKE != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "", 0))
		"slow_trims":
			for i: int in range(1, n):
				if t.segments[i].flags & TrackSegment.FLAG_BRAKE != 0:
					cmds.append(TrackArea.track_modify(r.id, i, "brake", 10))
		"launch_max", "launch_min":
			var lim2: Vector2i = TrackArea.speed_limits(r.def, "launch")
			var has_launch: bool = false
			for s: TrackSegment in t.segments:
				has_launch = has_launch or s.flags & TrackSegment.FLAG_LAUNCH != 0
			if lim2.y > 0 and has_launch:
				var to: int = lim2.y if kind == "launch_max" else lim2.x
				if to != TrackArea.speed_of(t, "launch"):
					cmds.append(TrackArea.track_speed(r.id, "launch", to))
	if cmds.is_empty():
		return false
	for c: Dictionary in cmds:
		var res: CommandResult = p.execute(c)
		if not res.ok:
			print("   break refused: ", res.error, " ", res.data)
			return false
	return true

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

func _init() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.designs.keys()
	ids.sort()
	var only: String = OS.get_environment("ONLY")
	var kinds_env: String = OS.get_environment("KINDS")
	var kinds: Array = KINDS if kinds_env == "" else Array(kinds_env.split(","))
	var tally: Dictionary = {}
	var cases: int = 0
	var most_ms: float = 0.0
	var all_ms: float = 0.0
	for id: Variant in ids:
		if only != "":
			var hit: bool = false
			for part: String in only.split(","):
				hit = hit or str(id).contains(part)
			if not hit:
				continue
		var d: TrackDesign = lib.designs[id]
		var doc: Dictionary = d.to_dict()
		for kind: String in kinds:
			var p: Park = Fx.park(128, 12)
			p.finance.add(p, "L01", 100000000)
			var placed: CommandResult = p.execute(DesignArea.design_place(doc, 64, 64, 12, 0))
			if not placed.ok:
				continue
			var r: Ride = p.rides.ride(int(placed.data["id"]))
			if not _break(p, r, kind):
				continue
			Fx.run_test(p, r.id)
			if r.track.test_state != TrackRide.TestState.FAILED:
				print("%s %s: still passes" % [id, kind])
				continue
			var reason: String = _reason(r.track)
			var fail: String = r.test_fail
			var cash0: int = p.finance.cash
			var t0: int = Time.get_ticks_usec()
			var e: TrackEngineer = TrackEngineer.new(p, r.id)
			e.run_all()
			var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
			cases += 1
			most_ms = maxf(most_ms, ms)
			all_ms += ms
			var fixed: bool = false
			var words: PackedStringArray = PackedStringArray()
			var suits: String = ""
			if not e.plan.is_empty():
				for c: Dictionary in e.plan["changes"]:
					words.append(str(c["words"]))
				var res: CommandResult = p.execute(e.plan["command"])
				if res.ok:
					Fx.run_test(p, r.id)
					fixed = r.track.test_state == TrackRide.TestState.PASSED
					if not fixed:
						print("   AFTER: ", r.test_fail)
					else:
						# The share of guests it suits now, the fair level, what the
						# first passing plan suited (the plan before the search went
						# on after a pass) and what the ready design suits.
						var first: int = -1
						for line: String in e.trace:
							if line.begins_with("suits "):
								first = int(line.trim_prefix("suits ").get_slice("%", 0))
								break
						var real: Dictionary = {"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": RideMath.suits_percent(r.intensity, r.nausea)}
						suits = " SUITS %d first %d fair %d design %d%s" % [int(real["suits"]), first, TrackEngineer.fair_share(p, r.def), RideMath.suits_percent(d.intensity, d.nausea),
							"" if e.plan.get("after", {}) == real else " MISMATCH said %s real %s" % [e.plan.get("after", {}), real]]
				else:
					print("   COMMAND REFUSED: ", res.error, " ", res.data)
			if not fixed or OS.get_environment("TRACE") != "":
				for line: String in e.trace:
					print("      ", line)
			var row: Array = tally.get(reason, [0, 0])
			row[0] += 1
			row[1] += 1 if fixed else 0
			tally[reason] = row
			print("%s %s: %s [%s] -> %s tests %d ticks %d %.0f ms cost %d fee %d paid %d | %s%s%s" % [id, kind, reason, fail, "FIXED" if fixed else "no", e.tests, e.ticks, ms,
				int(e.plan.get("cost", 0)), int(e.plan.get("fee", 0)), cash0 - p.finance.cash, "; ".join(words), "" if fixed else " WHY " + e.why, suits])
	# Big loops after small hills: a chain hill of 1 to 3 climbs, then a loop,
	# closed by the plain route (as tests/track/test_track_cure.gd builds).
	if OS.get_environment("LOOPS") != "":
		for hill: int in [1, 2, 3]:
			for loop: String in ["loop_medium_r", "loop_large_r"]:
				var p2: Park = Fx.park(64)
				var ids2: Array = Fx.hill(hill)
				ids2.append(loop)
				ids2.append("straight")
				var r2: Ride = Fx.layout(p2, 10, 30, 0, ids2, true, false)
				if r2 == null:
					print("loops %d %s: not built" % [hill, loop])
					continue
				Fx.run_test(p2, r2.id)
				if r2.track.test_state != TrackRide.TestState.FAILED:
					print("loops %d %s: passes" % [hill, loop])
					continue
				var reason2: String = "loop_after_small_hill"
				var t1: int = Time.get_ticks_usec()
				var e2: TrackEngineer = TrackEngineer.new(p2, r2.id)
				e2.run_all()
				var ms2: float = float(Time.get_ticks_usec() - t1) / 1000.0
				cases += 1
				most_ms = maxf(most_ms, ms2)
				all_ms += ms2
				var fixed2: bool = false
				if not e2.plan.is_empty() and p2.execute(e2.plan["command"]).ok:
					Fx.run_test(p2, r2.id)
					fixed2 = r2.track.test_state == TrackRide.TestState.PASSED
				var row3: Array = tally.get(reason2, [0, 0])
				row3[0] += 1
				row3[1] += 1 if fixed2 else 0
				tally[reason2] = row3
				if OS.get_environment("TRACE") != "":
					for line2: String in e2.trace:
						print("      ", line2)
					if not e2.plan.is_empty():
						for c2: Dictionary in e2.plan["changes"]:
							print("      plan: ", c2["words"], " / ", c2["done"])
				print("loops %d %s: %s tests %d ticks %d %.0f ms | %s" % [hill, loop, "FIXED" if fixed2 else "no", e2.tests, e2.ticks, ms2, e2.why])
	print("SUMMARY cases %d, average %.0f ms, most %.0f ms" % [cases, all_ms / maxf(1.0, float(cases)), most_ms])
	var keys: Array = tally.keys()
	keys.sort()
	for k: Variant in keys:
		var row2: Array = tally[k]
		print("REASON %s: %d of %d fixed (%.0f%%)" % [k, row2[1], row2[0], 100.0 * float(row2[1]) / maxf(1.0, float(row2[0]))])
	quit()
