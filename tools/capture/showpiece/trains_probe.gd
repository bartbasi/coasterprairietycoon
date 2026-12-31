# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Places a built-in design on the designer's field with as many trains as its
## blocks allow, runs the test lap and prints where each train is as it goes.
##   godot --headless --path . --script res://tools/capture/showpiece/trains_probe.gd -- <design id>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func _initialize() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	var lib: DefLibrary = Fx.library()
	var d: TrackDesign = lib.designs.get(id)
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.designer())
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 22, 24, 12, 0))
	if not placed.ok:
		print("PROBE place failed: ", placed.error)
		quit()
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	p.rides.start_test(p, r, false)
	var first: int = 0
	while first < 20000 and r.state == Ride.State.TESTING:
		p.tick()
		first += 1
	print("PROBE first test lap took %d ticks, fail '%s'" % [first, r.test_fail])
	var most: int = r.track.max_trains()
	p.execute(TrackArea.track_trains(r.id, most, r.track.cars))
	print("PROBE %d blocks, %d trains, %d segments" % [r.track.block_count(), most, r.track.segments.size()])
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < 20000 and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
		if n % 300 == 0:
			var line: PackedStringArray = PackedStringArray()
			for k: int in r.track.trains.size():
				line.append("t%d laps %d v %.1f" % [k, r.track.trains[k].laps, r.track.speed(k)])
			print("PROBE tick %d: %s" % [n, " | ".join(line)])
	print("PROBE end at tick %d, fail '%s', state %d" % [n, r.test_fail, r.state])
	for k: int in r.track.trains.size():
		print("PROBE after: train %d laps %d phase %d" % [k, r.track.trains[k].laps, r.track.trains[k].phase])
	quit()
