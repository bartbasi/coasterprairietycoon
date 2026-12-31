# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Records a steel coaster with a full train from the seat: the lift, the first drop, the loop and
## the brakes, 40 seconds through the real game mix. Riders' voices come from the director as in the game.
## The seats are filled only while the director looks, so the simulation is not touched.
##   bash scripts/cpu.sh 600 --path . --script res://tests/audio/make_full_train.gd -- out=<folder> [empty=1]

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var _dir: String = ""
var _empty: bool = false


func _initialize() -> void:
	_dir = OS.get_environment("TEMP").path_join("coaster_tour")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_dir = arg.substr(4)
		if arg == "empty=1":
			_empty = true
	DirAccess.make_dir_recursive_absolute(_dir)
	_run()


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.000001)) / log(10.0)


## A park with the coaster, its test lap started.
func _make() -> Dictionary:
	var park: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var ride: Ride = Fx.layout(park, 6, 40, 0, ids)
	if ride != null:
		park.rides.start_test(park, ride, false)
	return {"park": park, "ride": ride}


func _run() -> void:
	SoundCache.dir_override = OS.get_environment("TEMP").path_join("coaster_record_cache")
	# A dry run finds the tick where the train tops the lift, so the recording can start a little before it.
	var dry: Dictionary = _make()
	var dry_ride: Ride = dry["ride"]
	if dry_ride == null:
		print("full train: the coaster could not be built")
		quit(1)
		return
	var crest: int = -1
	var was_lift: bool = false
	for i: int in 6000:
		(dry["park"] as Park).tick()
		var on: bool = dry_ride.track.train_on_lift(0)
		if was_lift and not on and crest < 0:
			crest = i
		was_lift = on
	var skip: int = maxi(crest - 240, 0)
	var made: Dictionary = _make()
	var park: Park = made["park"]
	var ride: Ride = made["ride"]
	for i: int in skip:
		park.tick()
	park.events.drain()
	var d: AudioDirector = AudioDirector.new()
	d.rest_rare = 0.0
	root.add_child(d)
	d.show_park(park)
	var rate: int = int(AudioServer.get_mix_rate())
	var cap: AudioEffectCapture = AudioEffectCapture.new()
	cap.buffer_length = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), cap)
	var want: PackedStringArray = PackedStringArray(["gate_morning", "wind", "rumble_steel", "chain", "brake", "scream", "scream_high", "scream_short", "scream_group"])
	for n: String in want:
		d._need(n)
	var waited: float = 0.0
	var last_us: int = Time.get_ticks_usec()
	while waited < 200.0:
		await process_frame
		var now: int = Time.get_ticks_usec()
		waited += float(now - last_us) / 1000000.0
		last_us = now
		var ok: bool = true
		for n: String in want:
			if not d.sounds.has(n):
				ok = false
		if ok:
			break
	cap.get_buffer(cap.get_frames_available())
	var lift_was: bool = false
	var rec: PackedFloat32Array = PackedFloat32Array()
	var notes: PackedStringArray = PackedStringArray()
	var debt: float = 0.0
	var peak: float = 0.0
	var seen_bursts: int = 0
	var seats: int = maxi(ride.riders.size(), 8)
	last_us = Time.get_ticks_usec()
	while float(rec.size()) / float(rate) < 40.0:
		await process_frame
		var now2: int = Time.get_ticks_usec()
		var dt: float = minf(float(now2 - last_us) / 1000000.0, 0.1)
		last_us = now2
		debt += dt * 20.0
		while debt >= 1.0:
			park.tick()
			debt -= 1.0
		if ride.state != Ride.State.TESTING and ride.state != Ride.State.OPEN:
			park.rides.start_test(park, ride, false)
		var ev: Array[Dictionary] = park.events.drain()
		var track: TrackRide = ride.track
		var v: float = track.speed(0)
		d.set_ride_view(true, track.car_transform(0, 0).origin + Vector3(0.0, 1.5, 0.0), v, ride.id)
		if not _empty:
			if ride.riders.size() < seats:
				ride.riders.resize(seats)
			ride.riders.fill(7)
		var lift_now: bool = track.train_on_lift(0)
		if lift_now != lift_was:
			notes.append("%5.1f s  the train %s the lift" % [float(rec.size()) / float(rate), "is on" if lift_now else "leaves"])
			lift_was = lift_now
		d.update_audio(ev, Vector3(500.0, 0.0, 500.0), 40.0, dt)
		if not _empty:
			ride.riders.fill(0)
		if d.burst_count > seen_bursts:
			seen_bursts = d.burst_count
			notes.append("%5.1f s  %s  (speed %.1f m/s)" % [float(rec.size()) / float(rate), d.last_burst, v])
		var n: int = cap.get_frames_available()
		if n > 0:
			for fr: Vector2 in cap.get_buffer(n):
				rec.append((fr.x + fr.y) * 0.5)
				peak = maxf(peak, maxf(absf(fr.x), absf(fr.y)))
	var name: String = "coaster_empty" if _empty else "coaster_full"
	Synth.save_wav_file(rec, rate, _dir.path_join(name + ".wav"))
	notes.append("%d shouts, loudest moment %.1f dB below the top, average %.1f dB" % [seen_bursts, -_db(peak), _db(Synth.rms(rec))])
	var f: FileAccess = FileAccess.open(_dir.path_join(name + ".txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("\n".join(notes))
	d.queue_free()
	quit(0)
