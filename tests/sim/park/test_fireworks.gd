# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Fireworks shows (DESIGN 19, ECONOMY 12): launch pads, the show commands and
## their inverses, the schedule, the cost, the cues on their ticks, the events,
## the pure reads, watching guests, f_night, saving and loading, and parks
## without shows playing exactly as before.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const G: int = F.GROUND
const NIGHT_SHOW: int = 7500


## The fixture library plus a launch pad and two show tracks.
static func lib() -> DefLibrary:
	var l: DefLibrary = F.library()
	var pad: SceneryDef = SceneryDef.new()
	pad.id = "launch_pad"
	pad.name = "Fireworks Launch Pad"
	pad.role = "launch_pad"
	pad.build_cost = 15000
	pad.clearance = 1
	pad.model_params = {"piece": "prop", "size": "Q"}
	l.scenery["launch_pad"] = pad
	for t: Array in [["show_a", "Show A", 60, 120], ["show_b", "Show B", 180, 90]]:
		var d: ShowTrackDef = ShowTrackDef.new()
		d.id = t[0]
		d.name = t[1]
		d.length_s = t[2]
		d.tempo_bpm = t[3]
		l.show_tracks[d.id] = d
	return l


static func park(seed_value: int = 7) -> Park:
	var p: Park = Park.new(lib(), seed_value)
	p.world.setup(F.SIZE, F.SIZE, G)
	p.world.set_owned_rect(Rect2i(0, 0, F.SIZE, F.SIZE), true)
	p.finance.add(p, "L01", 10000000)
	return p


static func pad(p: Park, x: int, y: int) -> int:
	var r: CommandResult = p.execute(WorldArea.scenery_place("launch_pad", x, y, 0))
	return int(r.data["id"]) if r.ok else 0


## A show in slot 1 on every night with the given cues [ms, pad, effect,
## color, height].
static func show_with(p: Park, cues: Array, schedule: String = "every", track: String = "show_a") -> int:
	var add: CommandResult = p.execute(FireworksArea.show_add("Night Sky", track))
	var slot: int = int(add.data["slot"])
	var list: Array[Dictionary] = []
	for c: Array in cues:
		list.append(FireworksArea.cue(c[0], c[1], c[2], c[3], c[4]))
	if not list.is_empty():
		p.execute(FireworksArea.cue_add(slot, list))
	p.execute(FireworksArea.show_set(slot, {"schedule": schedule}))
	return slot


static func run_to(p: Park, tick: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	while p.clock.tick < tick:
		p.tick()
		out.append_array(p.events.drain())
	return out


static func of_kind(events: Array[Dictionary], kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in events:
		if str(e["kind"]) == kind:
			out.append(e["data"])
	return out


# Data --------------------------------------------------------------------------

func test_the_real_data_has_show_tracks_and_a_launch_pad() -> void:
	var loader: DefLoader = DefLoader.new()
	var l: DefLibrary = loader.load_all()
	assert_true(l.show_tracks.size() >= 5, "five show tracks")
	for id: String in l.show_track_ids():
		var t: ShowTrackDef = l.show_track(id)
		assert_true(t.length_s >= 60 and t.length_s <= 180, "%s length" % id)
		assert_true(t.length_ticks() <= Fireworks.LATEST_END - Fireworks.START_POSITION, "%s fits in a night" % id)
		assert_true(t.tempo_bpm >= 40 and t.tempo_bpm <= 240, "%s tempo" % id)
	assert_eq(l.scenery_item("launch_pad").role, "launch_pad")
	assert_eq(l.scenery_item("launch_pad").build_cost, 15000, "ECONOMY 12: $150")
	for line: String in loader.errors:
		assert_false(line.contains("shows/") or line.contains("launch_pad"), line)


func test_effects_match_the_view_and_heights_match_the_design() -> void:
	var view: GDScript = load("res://src/render/fireworks_view.gd")
	var kinds: Array = view.get_script_constant_map()["KINDS"]
	assert_eq(Array(Fireworks.EFFECTS), kinds, "the same shell ids as fireworks_view.gd")
	assert_true(Fireworks.effect_allows("peony", "low") and Fireworks.effect_allows("peony", "high"))
	assert_false(Fireworks.effect_allows("ring", "low"))
	assert_false(Fireworks.effect_allows("crackle", "high"))
	assert_true(Fireworks.effect_allows("comet", "low"))
	assert_false(Fireworks.effect_allows("strobe", "high"))
	assert_true(Fireworks.effect_allows("fountain", "ground"))
	assert_false(Fireworks.effect_allows("fountain", "low"))
	assert_false(Fireworks.effect_allows("peony", "ground"))
	var p: Park = park()
	assert_eq(Fireworks.cue_cost(p, "comet"), 200)
	assert_eq(Fireworks.cue_cost(p, "palm"), 400)
	assert_eq(Fireworks.cue_cost(p, "fountain"), 100)


# Launch pads -------------------------------------------------------------------

func test_a_launch_pad_costs_150_and_needs_open_sky() -> void:
	var p: Park = park()
	var cash: int = p.finance.cash
	assert_ne(pad(p, 3, 3), 0)
	assert_eq(p.finance.cash, cash - 15000)
	assert_eq(p.finance.life_total("L22"), -15000, "ledger L22")
	# Something above the tile: no sky.
	p.world.add_element(Vector2i(5, 5), World.EL_SCENERY, 900, G + 6, G + 8)
	var r: CommandResult = p.check(WorldArea.scenery_place("launch_pad", 5, 5, 0))
	assert_eq(r.error, "no_sky")


func test_a_park_holds_16_launch_pads() -> void:
	var p: Park = park()
	for i: int in 16:
		assert_ne(pad(p, i, 0), 0, "pad %d" % i)
	var r: CommandResult = p.check(WorldArea.scenery_place("launch_pad", 0, 2, 0))
	assert_eq(r.error, "too_many_pads")
	assert_eq(int(r.data["max"]), 16)
	assert_eq(Fireworks.pad_ids(p).size(), 16)


# Commands ----------------------------------------------------------------------

func test_shows_take_the_lowest_free_slot_up_to_five() -> void:
	var p: Park = park()
	for i: int in 5:
		var r: CommandResult = p.execute(FireworksArea.show_add("", "show_a"))
		assert_true(r.ok, r.error)
		assert_eq(int(r.data["slot"]), i + 1)
	assert_eq(p.day_night.fireworks.show_at(3).name, "Show 3", "a default name")
	assert_eq(p.check(FireworksArea.show_add("x", "show_a")).error, "too_many_shows")
	assert_true(p.execute(FireworksArea.show_delete(2)).ok)
	assert_eq(int(p.execute(FireworksArea.show_add("Again", "show_b")).data["slot"]), 2)
	assert_eq(p.check(FireworksArea.show_add("x", "nope")).error, "too_many_shows")
	p.execute(FireworksArea.show_delete(5))
	assert_eq(p.check(FireworksArea.show_add("x", "nope")).error, "unknown_id")


func test_names_are_cleaned_and_edits_cost_nothing() -> void:
	var p: Park = park()
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(FireworksArea.show_add("  Big\nNight\t of all the summer and then some more  ", "show_a"))
	var s: Fireworks.Show = p.day_night.fireworks.show_at(int(r.data["slot"]))
	assert_eq(s.name, "BigNight of all the summer and t")
	assert_eq(s.name.length(), 32)
	assert_eq(p.check(FireworksArea.show_set(1, {"name": "   "})).error, "bad_value")
	assert_eq(p.check(FireworksArea.show_set(1, {"schedule": "daily"})).error, "bad_value")
	assert_eq(p.check(FireworksArea.show_set(1, {"schedule": "off"})).error, "no_change")
	assert_eq(p.check(FireworksArea.show_set(3, {"schedule": "every"})).error, "no_slot")
	assert_eq(p.check(FireworksArea.show_set(9, {"schedule": "every"})).error, "bad_value")
	assert_eq(p.finance.cash, cash)


func test_cues_are_checked_field_by_field() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	var slot: int = show_with(p, [])
	var bad: Array = [
		[[-1, a, "peony", "red", "mid"], "bad_cue", "ms"],
		[[60000, a, "peony", "red", "mid"], "bad_cue", "ms"],
		[[100, a, "sparkler", "red", "mid"], "bad_cue", "effect"],
		[[100, a, "peony", "pink", "mid"], "bad_cue", "color"],
		[[100, a, "ring", "red", "low"], "bad_cue", "height"],
		[[100, a, "fountain", "red", "high"], "bad_cue", "height"],
		[[100, 999, "peony", "red", "mid"], "not_a_pad", ""],
	]
	for b: Array in bad:
		var c: Array = b[0]
		var r: CommandResult = p.check(FireworksArea.cue_add(slot, [FireworksArea.cue(c[0], c[1], c[2], c[3], c[4])]))
		assert_eq(r.error, b[1], str(c))
		if str(b[2]) != "":
			assert_eq(str(r.data.get("field", "")), b[2], str(c))
	# A tree is not a pad.
	var tree: CommandResult = p.execute(WorldArea.scenery_place("tree_oak", 8, 8, 0))
	assert_eq(p.check(FireworksArea.cue_add(slot, [FireworksArea.cue(0, int(tree.data["id"]), "peony", "red", "mid")])).error, "not_a_pad")
	var ok: CommandResult = p.execute(FireworksArea.cue_add(slot, [FireworksArea.cue(59999, a, "fountain", "gold", "ground")]))
	assert_true(ok.ok, ok.error)
	assert_eq(p.check({"type": "fireworks_cue_add", "slot": slot, "cues": "lots"}).error, "bad_value")
	assert_eq(p.check({"type": "fireworks_cue_add", "slot": slot, "cues": [7]}).error, "bad_cue")


func test_a_show_holds_200_cues() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	var slot: int = show_with(p, [])
	var list: Array[Dictionary] = []
	for i: int in 200:
		list.append(FireworksArea.cue(i * 100, a, "comet", "white", "low"))
	assert_true(p.execute(FireworksArea.cue_add(slot, list)).ok)
	assert_eq(p.day_night.fireworks.show_at(slot).cues.size(), 200)
	assert_eq(p.check(FireworksArea.cue_add(slot, [FireworksArea.cue(5, a, "comet", "white", "low")])).error, "too_many_cues")


func test_every_edit_has_an_exact_inverse() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	var b: int = pad(p, 9, 9)
	var fw: Fireworks = p.day_night.fireworks
	var before: String = JSON.stringify(fw.to_dict())
	var steps: Array[Dictionary] = []
	var add: CommandResult = p.execute(FireworksArea.show_add("Ours", "show_b"))
	steps.append(add.inverse[0])
	var cues: CommandResult = p.execute(FireworksArea.cue_add(1, [FireworksArea.cue(1000, a, "peony", "red", "mid"), FireworksArea.cue(500, b, "ring", "blue", "high"), FireworksArea.cue(500, a, "comet", "gold", "low")]))
	assert_true(cues.ok, cues.error)
	assert_eq(cues.data["ids"], [1, 2, 3])
	steps.append(cues.inverse[0])
	var s: Fireworks.Show = fw.show_at(1)
	assert_eq(int(s.cues[0]["id"]), 2, "sorted by time, then id")
	assert_eq(int(s.cues[2]["id"]), 1)
	var moved: CommandResult = p.execute(FireworksArea.cue_set(1, [{"id": 1, "ms": 100, "pad": b, "effect": "willow", "color": "green", "height": "high"}]))
	assert_true(moved.ok, moved.error)
	assert_eq(int(s.cues[0]["id"]), 1)
	steps.append(moved.inverse[0])
	var set: CommandResult = p.execute(FireworksArea.show_set(1, {"name": "Renamed", "schedule": "fourth", "track": "show_a"}))
	assert_true(set.ok, set.error)
	steps.append(set.inverse[0])
	var gone: CommandResult = p.execute(FireworksArea.cue_delete(1, [2, 3]))
	assert_true(gone.ok, gone.error)
	steps.append(gone.inverse[0])
	var mid: String = JSON.stringify(fw.to_dict())
	var deleted: CommandResult = p.execute(FireworksArea.show_delete(1))
	assert_null(fw.show_at(1))
	var back: CommandResult = p.execute(deleted.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(JSON.stringify(fw.to_dict()), mid, "delete and restore give the same show")
	for i: int in range(steps.size() - 1, -1, -1):
		var r: CommandResult = p.execute(steps[i])
		assert_true(r.ok, "%s: %s" % [str(steps[i]["type"]), r.error])
	assert_eq(JSON.stringify(fw.to_dict()), before, "all undone")


func test_a_shorter_track_must_hold_every_cue() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	var slot: int = show_with(p, [[90000, a, "peony", "red", "mid"]], "every", "show_b")
	var r: CommandResult = p.check(FireworksArea.show_set(slot, {"track": "show_a"}))
	assert_eq(r.error, "cues_past_end")
	assert_eq(int(r.data["count"]), 1)


func test_check_changes_nothing() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	show_with(p, [[0, a, "peony", "red", "mid"]])
	var h: String = SaveStore.state_hash(p)
	for c: Dictionary in [FireworksArea.show_add("x", "show_a"), FireworksArea.show_delete(1), FireworksArea.show_set(1, {"name": "y"}),
			FireworksArea.cue_add(1, [FireworksArea.cue(5, a, "comet", "red", "low")]), FireworksArea.cue_delete(1, [1])]:
		assert_true(p.check(c).ok)
	assert_eq(SaveStore.state_hash(p), h)


# Running -----------------------------------------------------------------------

func test_a_show_starts_at_7500_charges_l34_and_fires_each_cue_on_its_tick() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	var b: int = pad(p, 12, 4)
	show_with(p, [[0, a, "peony", "red", "mid"], [1234, b, "ring", "blue", "high"], [1249, a, "comet", "gold", "low"], [59999, b, "fountain", "white", "ground"]])
	var cash: int = p.finance.cash
	var events: Array[Dictionary] = run_to(p, NIGHT_SHOW)
	assert_true(of_kind(events, "fireworks.started").is_empty(), "nothing before 7,500")
	events = run_to(p, NIGHT_SHOW + 1)
	var started: Array[Dictionary] = of_kind(events, "fireworks.started")
	assert_eq(started.size(), 1)
	assert_eq(int(started[0]["start"]), NIGHT_SHOW)
	assert_eq(int(started[0]["end"]), NIGHT_SHOW + 1200, "60 s of music")
	var cost: int = 300 + 400 + 200 + 100
	assert_eq(int(started[0]["cost"]), cost)
	assert_eq(p.finance.cash, cash - cost)
	assert_eq(p.finance.life_total("L34"), -cost)
	var first: Array[Dictionary] = of_kind(events, "fireworks.cue")
	assert_eq(first.size(), 1, "the cue at 0 ms fires on the start tick")
	assert_eq(int(first[0]["tick"]), NIGHT_SHOW)
	assert_eq(first[0]["pos"], Vector3(3 * 4.0 + 2.0, G + 40.0, 3 * 4.0 + 2.0), "40 m over the pad")
	events = run_to(p, NIGHT_SHOW + 1300)
	var cues: Array[Dictionary] = of_kind(events, "fireworks.cue")
	assert_eq(cues.size(), 3)
	assert_eq(int(cues[0]["tick"]), NIGHT_SHOW + 24, "1,234 ms is tick 24")
	assert_eq(int(cues[1]["tick"]), NIGHT_SHOW + 24, "1,249 ms is tick 24 too")
	assert_eq(int(cues[2]["tick"]), NIGHT_SHOW + 1199)
	assert_eq(str(cues[2]["effect"]), "fountain")
	assert_eq(float(cues[2]["pos"].y), float(G), "a fountain is on the ground")
	var ended: Array[Dictionary] = of_kind(events, "fireworks.ended")
	assert_eq(ended.size(), 1)
	assert_eq(int(ended[0]["tick"]), NIGHT_SHOW + 1200)
	assert_eq(p.day_night.fireworks.run_slot, 0)
	assert_eq(p.day_night.fireworks.runs_total, 1)
	assert_true(p.finance.ledger_matches())


func test_the_longest_show_ends_15_seconds_before_dawn() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	show_with(p, [[0, a, "peony", "red", "mid"]], "every", "show_b")
	var events: Array[Dictionary] = run_to(p, DayNight.CYCLE_TICKS)
	var ended: Array[Dictionary] = of_kind(events, "fireworks.ended")
	assert_eq(int(ended[0]["tick"]), 11100)
	assert_eq(DayNight.phase_at(11100), DayNight.Phase.NIGHT)


func test_schedules_follow_the_cycle_number_and_the_lower_slot_wins() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	show_with(p, [[0, a, "peony", "red", "mid"]], "fourth")
	show_with(p, [[0, a, "comet", "red", "low"], [50, a, "comet", "red", "low"]], "second")
	var fw: Fireworks = p.day_night.fireworks
	assert_eq(fw.due_slot(p, 0), 1, "cycle 0: both due, slot 1 runs")
	assert_eq(fw.due_slot(p, 1), 0)
	assert_eq(fw.due_slot(p, 2), 2)
	assert_eq(fw.due_slot(p, 4), 1)
	p.execute(FireworksArea.show_set(1, {"schedule": "off"}))
	assert_eq(fw.due_slot(p, 0), 2)
	assert_true(fw.show_due_between(p, 0, 7201))
	assert_false(fw.show_due_between(p, 7201, 12000 + 7200))
	assert_true(fw.show_due_between(p, 7201, 24000 + 7201))


func test_without_cash_the_show_does_not_run_and_says_so() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	show_with(p, [[0, a, "palm", "red", "high"]])
	p.finance.add(p, "L01", -p.finance.cash + 399)
	var events: Array[Dictionary] = run_to(p, NIGHT_SHOW + 10)
	var cancelled: Array[Dictionary] = of_kind(events, "fireworks.cancelled")
	assert_eq(cancelled.size(), 1)
	assert_eq(int(cancelled[0]["cost"]), 400)
	assert_true(str(cancelled[0]["text"]).contains("$4.00"), str(cancelled[0]["text"]))
	assert_true(of_kind(events, "fireworks.cue").is_empty())
	assert_eq(p.finance.cash, 399)


func test_cues_on_a_pad_that_is_gone_are_skipped_and_not_charged() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	var b: int = pad(p, 12, 4)
	show_with(p, [[0, a, "peony", "red", "mid"], [100, b, "palm", "red", "high"]])
	assert_true(p.execute(WorldArea.scenery_remove(b)).ok)
	var cash: int = p.finance.cash
	var events: Array[Dictionary] = run_to(p, NIGHT_SHOW + 100)
	assert_eq(int(of_kind(events, "fireworks.started")[0]["cost"]), 300)
	assert_eq(p.finance.cash, cash - 300)
	assert_eq(of_kind(events, "fireworks.cue").size(), 1)
	assert_eq(p.day_night.fireworks.run_pads, [Vector2i(3, 3)] as Array[Vector2i])


func test_the_running_show_cannot_be_changed() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	show_with(p, [[0, a, "peony", "red", "mid"]])
	run_to(p, NIGHT_SHOW + 5)
	assert_eq(p.check(FireworksArea.show_delete(1)).error, "show_running")
	assert_eq(p.check(FireworksArea.cue_delete(1, [1])).error, "show_running")
	assert_true(p.check(FireworksArea.show_add("Next", "show_a")).ok, "other shows can be edited")
	run_to(p, NIGHT_SHOW + 1201)
	assert_true(p.check(FireworksArea.show_delete(1)).ok)


func test_the_pure_reads_give_the_state_and_the_launches() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	show_with(p, [[0, a, "peony", "red", "mid"], [1000, a, "comet", "red", "low"], [2000, a, "comet", "red", "low"]])
	var fw: Fireworks = p.day_night.fireworks
	assert_false(bool(fw.state_at(100)["running"]))
	var preview: Array[Dictionary] = fw.launches(p, 1, 0, 0, 1000000)
	assert_eq(preview.size(), 3, "the preview lists every cue from tick 0")
	assert_eq(int(preview[1]["tick"]), 20)
	run_to(p, NIGHT_SHOW + 30)
	var h: String = SaveStore.state_hash(p)
	var st: Dictionary = fw.state_at(p.clock.tick)
	assert_true(bool(st["running"]))
	assert_eq(int(st["elapsed"]), 30)
	assert_eq(int(st["fired"]), 2)
	assert_near(float(st["music_s"]), 1.5, 0.001)
	var recent: Array[Dictionary] = fw.launches(p, 1, fw.run_start, p.clock.tick - 120, p.clock.tick)
	assert_eq(recent.size(), 2)
	assert_eq(SaveStore.state_hash(p), h, "reads change nothing")


func test_a_save_in_the_middle_of_a_show_plays_on_the_same() -> void:
	var a_park: Park = park(11)
	var a: int = pad(a_park, 3, 3)
	var cues: Array = []
	for i: int in 40:
		cues.append([i * 1000 + 7, a, "peony", Fireworks.COLORS[i % 6], "mid"])
	show_with(a_park, cues)
	run_to(a_park, NIGHT_SHOW + 400)
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(a_park))), a_park.defs)
	assert_not_null(loaded, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(a_park))
	var ea: Array[Dictionary] = of_kind(run_to(a_park, NIGHT_SHOW + 1300), "fireworks.cue")
	var eb: Array[Dictionary] = of_kind(run_to(loaded, NIGHT_SHOW + 1300), "fireworks.cue")
	assert_eq(ea.size(), 20)
	assert_eq(eb.size(), ea.size(), "no cue lost or fired twice")
	assert_eq(str(eb), str(ea))
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(a_park))


func test_bad_saved_shows_fall_back_safely() -> void:
	var p: Park = park()
	var fw: Fireworks = p.day_night.fireworks
	fw.from_dict(p, {"shows": [
		{"name": "Good", "track": "show_a", "schedule": "every", "cues": [[1, 0, 5, "peony", "red", "mid"], [2, 99999999, 5, "peony", "red", "mid"], [3, 0, 5, "ring", "red", "low"], [1, 10, 5, "comet", "red", "low"], "junk"]},
		{"name": "No track", "track": "gone", "cues": []},
		7,
		{"name": "x", "track": "show_b", "schedule": "hourly", "next_cue": -4},
	], "run": {"slot": 1, "start": "5", "end": "999999999"}, "runs": 1e300})
	assert_eq(fw.show_at(1).cues.size(), 1, "bad cues and a repeated id are dropped")
	assert_null(fw.show_at(2), "a show with an unknown track is dropped")
	assert_null(fw.show_at(3))
	assert_eq(fw.show_at(4).schedule, 0, "an unknown schedule is off")
	assert_eq(fw.show_at(4).next_cue, 1)
	assert_eq(fw.run_slot, 0, "a run longer than a night is dropped")
	assert_eq(fw.runs_total, 0)


# Guests and arrivals -------------------------------------------------------------

func test_f_night_is_0_9_on_a_night_with_a_show() -> void:
	var p: Park = park()
	var a: int = pad(p, 3, 3)
	p.clock.tick = 8000
	assert_eq(p.day_night.f_night(p), 1000, "no night rules")
	p.day_night.enabled = true
	assert_eq(p.day_night.f_night(p), 800)
	show_with(p, [[0, a, "peony", "red", "mid"]], "second")
	assert_eq(p.day_night.f_night(p), 900, "cycle 0 is even")
	p.clock.tick = 12000 + 8000
	assert_eq(p.day_night.f_night(p), 800, "cycle 1 has no show")
	p.clock.tick = 24000 + 3000
	assert_eq(p.day_night.f_night(p), 1000, "day")


## Clover Meadow with a carousel, a stall and a show over the gate path.
static func clover(seed_value: int, with_show: bool) -> Park:
	var l: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(l, seed_value)
	p.scenario.start(p, l.scenarios["clover_meadow_slice"])
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 20, 26, 0))
	var id: int = int(placed.data["id"])
	p.execute(RideArea.ride_gate(id, "entrance", 20, 29, 2))
	p.execute(RideArea.ride_gate(id, "exit", 22, 29, 2))
	p.execute(RideArea.ride_open(id))
	p.execute(RideArea.stall_place("burger_stall", 23, 31, 0))
	if with_show:
		var g: Vector2i = p.world.gate_tile
		var pad_tile: Vector2i = Vector2i(g.x + 6, g.y - 4)
		var pad_id: int = p.world.add_scenery("launch_pad", pad_tile, 1, 0, p.world.tile_top(pad_tile), p.world.tile_top(pad_tile) + 1, 0, 15000, 0, false)
		var cues: Array = []
		for i: int in 60:
			cues.append([i * 900, pad_id, Fireworks.EFFECTS[i % 7], Fireworks.COLORS[i % 6], "mid" if i % 7 != 3 else "low"])
		show_with(p, cues, "every", "show_first_spark")
	return p


func test_guests_near_a_show_stop_watch_and_are_happier() -> void:
	var p: Park = clover(5, true)
	run_to(p, NIGHT_SHOW - 1)
	var fw: Fireworks = p.day_night.fireworks
	var events: Array[Dictionary] = run_to(p, NIGHT_SHOW + 200)
	assert_eq(of_kind(events, "fireworks.started").size(), 1)
	var watching: Array[Guest] = []
	for id: int in p.guests.by_id.keys():
		var g: Guest = p.guests.guest(id)
		if g.watch_until >= 0:
			watching.append(g)
			# Watchers go on within the second after the show, by id.
			assert_eq(g.watch_until, fw.run_end + g.id % SimClock.TICKS_PER_SECOND)
			assert_true(g.state == Guest.State.WANDERING or g.state == Guest.State.WALKING or g.state == Guest.State.LEAVING)
	assert_true(watching.size() > 0, "guests watch")
	# They stand still while they watch.
	var spots: Array[Vector3] = []
	for g: Guest in watching:
		spots.append(g.position_at(p.clock.tick))
	run_to(p, NIGHT_SHOW + 600)
	for i: int in watching.size():
		if watching[i].watch_until >= 0:
			assert_eq(watching[i].position_at(p.clock.tick), spots[i], "still")
	events = run_to(p, fw.run_end + SimClock.TICKS_PER_SECOND + 1)
	var t56: int = 0
	for t: Dictionary in of_kind(events, "guest.thought"):
		if str(t["id"]) == "T56":
			t56 += 1
	assert_true(t56 > 0, "T56 at the end")
	for g: Guest in watching:
		assert_eq(g.watch_until, -1, "nobody keeps watching after the end")
	assert_eq(fw.watch_gain(), 0, "the run is over")
	assert_true(p.finance.ledger_matches())
	print("  fireworks: %d guests watched, %d thought T56" % [watching.size(), t56])


func test_queuing_guests_keep_queuing() -> void:
	var p: Park = clover(5, true)
	run_to(p, NIGHT_SHOW + 300)
	for id: int in p.guests.by_id.keys():
		var g: Guest = p.guests.guest(id)
		if g.state == Guest.State.QUEUING or g.state == Guest.State.RIDING:
			assert_eq(g.watch_until, -1)


func test_a_park_with_a_show_is_deterministic_and_saves_mid_show() -> void:
	var a: Park = clover(9, true)
	var b: Park = clover(9, true)
	run_to(a, NIGHT_SHOW + 500)
	run_to(b, NIGHT_SHOW + 500)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(a))), a.defs)
	assert_not_null(loaded, SaveStore.last_error)
	run_to(a, NIGHT_SHOW + 2000)
	run_to(loaded, NIGHT_SHOW + 2000)
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(a), "watchers wake the same after a load")


func test_parks_without_shows_save_and_play_as_before() -> void:
	var plain: Park = clover(3, false)
	var edited: Park = clover(3, false)
	edited.execute(FireworksArea.show_add("Gone", "show_first_spark"))
	edited.execute(FireworksArea.show_delete(1))
	assert_false(SaveStore.park_to_dict(plain)["day_night"].has("fireworks"), "nothing saved without a show")
	run_to(plain, 13000)
	run_to(edited, 13000)
	assert_eq(SaveStore.state_hash(edited), SaveStore.state_hash(plain))
	for id: int in plain.guests.by_id.keys():
		assert_eq(plain.guests.guest(id).watch_until, -1)
	var guests: Array = SaveStore.park_to_dict(plain)["guests"]["guests"]
	for g: Variant in guests:
		assert_false((g as Dictionary).has("watch_until"))
