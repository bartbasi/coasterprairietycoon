# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test: a tool for the lift's drive (TrackRide.lift_drive) and the
## coasters that passed their test before it. Each one that passes its test
## with the drive off (the rule before it) runs in operation twice, on a
## copy, the drive off and then on: every train leaves the station as soon
## as its block lets it, until each has done LAPS laps or a fault stops the
## line. It prints the fault, if any, the fastest a train came into the
## station and the top speed, both ways. The coasters are the ready designs
## (data/designs), the coasters of the ready parks (data/scenarios), and the
## open coasters of the save fixtures (tests/save/fixtures), which also run
## in their own park, with their guests, for a while.
##
##   bash scripts/cpu.sh 600 --headless --path . --script res://tests/track/open_drive_eval.gd
##
## Each runs with its own trains and again with as many as its blocks make
## room for. The designs whose lift speed went down with the drive also run
## as they were saved before it (OLD_LIFT). ONLY=<text> keeps the designs
## whose id holds it.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const LAPS: int = 5
## 30 minutes of operation at most.
const MAX_TICKS: int = 20 * 60 * 30
## Ticks a fixture park runs with its guests: 20 minutes.
const PARK_TICKS: int = 20 * 60 * 20
const FIXTURES: PackedStringArray = ["format_4_busy.json", "format_5_busy.json"]
const SCENARIOS: PackedStringArray = ["s05_old_gristmill_fair", "s10_lantern_bay_boardwalk", "s15_thistledown_downs"]
## The lift speeds, in tenths of a meter per second, of the designs whose
## lift went down when the drive came, as they were before.
const OLD_LIFT: Dictionary = {"spinning_coaster_whirligig": 40, "spinning_coaster_pinwheel_run": 40, "somersault_coaster_cartwheel_hop": 60}

var _bad: int = 0
var _runs: int = 0


func _init() -> void:
	var lib: DefLibrary = Fx.library()
	var only: String = OS.get_environment("ONLY")
	var ids: Array = lib.designs.keys()
	ids.sort()
	for id: Variant in ids:
		if only != "" and not str(id).contains(only):
			continue
		var d: TrackDesign = lib.designs[id]
		var p: Park = Fx.park(128, 12)
		var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 64, 64, 12, 0))
		if not placed.ok:
			print("%s: does not place (%s)" % [id, placed.error])
			continue
		var r: Ride = p.rides.ride(int(placed.data["id"]))
		_coaster(p, r, "design " + str(id), true)
		if OLD_LIFT.has(str(id)):
			r.track.lift_speed = float(int(OLD_LIFT[str(id)])) / 10.0
			r.track.refresh()
			r.state = Ride.State.CLOSED
			_coaster(p, r, "design %s as saved before, lift %.1f m/s" % [id, r.track.lift_speed], true)
	if only == "":
		for sid: String in SCENARIOS:
			var p: Park = Park.new(lib, 7)
			p.scenario.start(p, lib.scenario(sid))
			for rid: int in p.rides.ids:
				var r: Ride = p.rides.ride(rid)
				if r.track != null:
					_coaster(p, r, "%s %s" % [sid, r.name], false)
		for file_name: String in FIXTURES:
			_fixture(lib, file_name)
	print("RUNS %d, with a fault or a change for the worse %d" % [_runs, _bad])
	quit()


## Tests a coaster with the drive off, then runs it both ways. test false
## keeps the test it has (a ready park's coaster is open already).
func _coaster(p: Park, r: Ride, label: String, test: bool) -> void:
	var t: TrackRide = r.track
	if test:
		# The test turns the drive on as it starts: off again, as before it.
		p.rides.start_test(p, r, false)
		t.drive_off()
		var n: int = 0
		while n < 20 * 900 and r.state == Ride.State.TESTING:
			p.tick()
			n += 1
		t.drive_on()
		if t.test_state != TrackRide.TestState.PASSED:
			print("%s: fails its test with the drive off (%s), so no old park has it open" % [label, r.test_fail])
			return
	_both(t, label)


func _both(t: TrackRide, label: String) -> void:
	var counts: PackedInt32Array = PackedInt32Array([clampi(t.train_count, 1, t.max_trains())])
	if t.max_trains() > counts[0]:
		counts.append(t.max_trains())
	for n: int in counts:
		_runs += 1
		var off: Dictionary = _operate(t, false, n)
		var on: Dictionary = _operate(t, true, n)
		var worse: bool = int(on["hazard"]) != TrackRide.Hazard.NONE and int(off["hazard"]) == TrackRide.Hazard.NONE
		if worse:
			_bad += 1
		print("%s: %d trains, %d driven pieces | off: %s | on: %s%s" % [label, n, t.lift_driven().size(), _words(off), _words(on), " | WORSE" if worse else ""])


static func _words(o: Dictionary) -> String:
	var fault: String = "no fault" if int(o["hazard"]) == TrackRide.Hazard.NONE else "FAULT %s on piece %d%s" % [
			TrackRide.Hazard.keys()[int(o["hazard"])], int(o["segment"]) + 1, " (overran)" if bool(o["overran"]) else ""]
	return "%s, %d laps each in %d s, into the station at most %.2f m/s, top %.2f m/s" % [fault, int(o["laps"]), int(o["ticks"]) / 20,
			float(o["into"]), float(o["top"])]


## Runs the trains in operation on a copy of the track, the drive on or off.
static func _operate(t: TrackRide, drive: bool, count: int) -> Dictionary:
	var c: TrackRide = t.plan_copy()
	c.lift_drive = drive
	c.train_count = count
	c.refresh()
	c.reset_trains()
	var into: float = 0.0
	var top: float = 0.0
	var ticks: int = 0
	var seg_of: PackedInt32Array = PackedInt32Array()
	seg_of.resize(c.trains.size())
	for k: int in c.trains.size():
		seg_of[k] = c.segment_at(c.trains[k].front)
	var least: int = 0
	while ticks < MAX_TICKS:
		for k: int in c.trains.size():
			if c.can_dispatch(k):
				c.dispatch(k)
		c.step()
		ticks += 1
		least = 1000000
		for k: int in c.trains.size():
			var tr: TrackTrain = c.trains[k]
			top = maxf(top, absf(tr.speed))
			var s: int = c.segment_at(tr.front)
			if s == 0 and seg_of[k] != 0:
				into = maxf(into, absf(tr.speed))
			seg_of[k] = s
			least = mini(least, tr.laps)
		if c.hazard != TrackRide.Hazard.NONE or least >= LAPS:
			break
	return {"hazard": c.hazard, "segment": c.hazard_segment, "overran": c.overran(), "laps": least, "ticks": ticks, "into": into, "top": top}


## A save from before the drive: its open coasters run both ways on copies,
## then the park runs with its guests, the drive on as a load gives it.
func _fixture(lib: DefLibrary, file_name: String) -> void:
	var text: String = FileAccess.get_file_as_string("res://tests/save/fixtures/" + file_name)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		print("%s: does not parse" % file_name)
		return
	var data: Dictionary = parsed
	var format: int = int(data.get("format", 0))
	if format < SaveStore.FORMAT:
		data = SaveStore.migrate(data, format)
	var p: Park = SaveStore.park_from_dict(data, lib)
	if p == null:
		print("%s: does not load (%s)" % [file_name, SaveStore.last_error])
		return
	var coasters: Array[Ride] = []
	for rid: int in p.rides.ids:
		var r: Ride = p.rides.ride(rid)
		if r.track != null:
			coasters.append(r)
			_both(r.track, "%s %s (%s)" % [file_name, r.name, Ride.State.keys()[r.state]])
	var crashes: int = 0
	var states: Dictionary = {}
	var laps: PackedInt32Array = PackedInt32Array()
	laps.resize(coasters.size())
	for n: int in PARK_TICKS:
		p.tick()
		for i: int in coasters.size():
			var r: Ride = coasters[i]
			if r.track.hazard == TrackRide.Hazard.CRASHED:
				crashes += 1
			for k: int in r.track.trains.size():
				if r.track.has_returned(k):
					laps[i] += 1
	for i: int in coasters.size():
		var r: Ride = coasters[i]
		print("%s %s in its park for %d s: %s, hazard %s, %d returns, %d riders now" % [file_name, r.name, PARK_TICKS / 20,
				Ride.State.keys()[r.state], TrackRide.Hazard.keys()[r.track.hazard], laps[i], r.riders_total])
	if crashes > 0:
		_bad += 1
