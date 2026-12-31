# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every ride kind in the data, once, with a director that has made its start sounds. A ride that asks for a
## sound that never arrives, or that has no sound and is not on the list of quiet attractions, fails here.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## Attractions with no motor: one short, quiet sound now and then.
const QUIET: PackedStringArray = [
	"haunted_house", "fun_house", "cinema_3d", "mini_golf", "hedge_maze", "circus_tent", "spiral_slide",
]
const KARTS: Array = ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
	"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"]


## Layouts to try for a ride, until the ride accepts one.
func _layouts() -> Array[Array]:
	var out: Array[Array] = []
	for curve: String in ["curve_large_r", "curve_small_r", "curve_medium_r", "curve_r"]:
		var ring: Array = Fx.times("straight", 8)
		ring.append_array([curve, curve])
		ring.append_array(Fx.times("straight", 6))
		out.append(ring)
	var flume: Array = Fx.hill(5)
	flume.append_array(Fx.times("straight", 10))
	out.append(flume)
	out.append(KARTS)
	var hill: Array = Fx.hill(6)
	hill.append_array(["straight", "curve_large_r", "curve_large_r"])
	hill.append_array(Fx.times("straight", 10))
	out.append(hill)
	return out


func _wait_for(d: AudioDirector, names: Array, seconds: float) -> PackedStringArray:
	var t0: int = Time.get_ticks_usec()
	var missing: PackedStringArray = PackedStringArray()
	while Time.get_ticks_usec() - t0 < int(seconds * 1000000.0):
		missing = PackedStringArray()
		for n: String in names:
			if not d.sounds.has(n):
				missing.append(n)
		if missing.is_empty():
			break
		d._process(0.05)
		OS.delay_msec(20)
	return missing


func test_every_ride_kind_gets_the_sounds_it_asks_for() -> void:
	SoundCache.dir_override = "user://dev/test_audio_all_rides_%d" % OS.get_process_id()
	var d: AudioDirector = AudioDirector.new()
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(d)
	d.start_build()
	var t0: int = Time.get_ticks_usec()
	while not d.ready_to_play and Time.get_ticks_usec() - t0 < 120000000:
		d._process(0.05)
		OS.delay_msec(20)
	assert_true(d.ready_to_play, "the start sounds are ready")
	var lib: DefLibrary = Fx.library()
	var park: Park = Fx.park(64)
	d.show_park(park)
	var ids: Array = lib.rides.keys()
	ids.sort()
	assert_true(ids.size() >= 50, "all ride kinds are in the library (%d)" % ids.size())
	var wanted: Dictionary[String, bool] = {}
	var table: Array[String] = []
	var tracked: Array[RideDef] = []
	var flat: Array[Ride] = []
	for id: String in ids:
		var def: RideDef = lib.rides[id]
		var ride: Ride = Ride.new()
		ride.def = def
		ride.tile = Vector2i(8, 8)
		var names: PackedStringArray = d.ride_sounds(ride)
		if def.kind != "tracked":
			assert_true(AudioDirector.FLAT_STREAMS.has(id) or RideFamilies.of(def) != "", id + " has no sound family (give model_params sound, a row in RideFamilies.FOR_ID, or FLAT_STREAMS; say \"\" if it is quiet)")
			flat.append(ride)
		else:
			tracked.append(def)
		if QUIET.has(id):
			assert_eq(names.size(), 1, id + " has one quiet sound")
			assert_true(AudioDirector.QUIET_SHOTS.has(names[0]), id + " sound is a quiet shot")
		else:
			assert_true(names.size() > 0, id + " has no sound at all")
		for n: String in names:
			wanted[n] = true
			d._need(n)
		table.append("%s (%s): %s" % [id, def.kind, ", ".join(names)])
	for line: String in table:
		print("audio: ride sound  " + line)
	var missing: PackedStringArray = _wait_for(d, wanted.keys(), 90.0)
	assert_eq(missing.size(), 0, "sounds that never arrived: " + ", ".join(missing))
	# Flat rides really plan their sound.
	for ride: Ride in flat:
		if QUIET.has(ride.def.id):
			_check_quiet(d, ride)
			continue
		ride.state = Ride.State.OPEN
		ride.phase = Ride.Phase.RUNNING
		d._want_count = 0
		d._focus = d._flat_center(ride)
		d._plan_flat(ride)
		assert_true(d._want_count >= 1, ride.def.id + " plans a sound")
		for k: int in d._want_count:
			assert_true(d.sounds.has(d._wants[k].stream), "%s asks for %s" % [ride.def.id, d._wants[k].stream])
	# Tracked rides laid out with the real commands, run, and listened to.
	var not_laid: PackedStringArray = PackedStringArray()
	var laid: int = 0
	for def: RideDef in tracked:
		var p: Park = null
		var r: Ride = null
		for plan_ids: Array in _layouts():
			p = Fx.park(64)
			r = Fx.layout(p, 6, 40, 0, plan_ids, true, true, def.id)
			if r != null:
				break
		if r == null:
			not_laid.append(def.id)
			continue
		laid += 1
		d.show_park(p)
		d._want_count = 0
		d._settle = 0.0
		p.rides.start_test(p, r, false)
		var heard: Dictionary[String, bool] = {}
		for i: int in 700:
			p.tick()
			var ev: Array[Dictionary] = p.events.drain()
			d._clock += 0.05
			d.update_audio(ev, r.track.car_transform(0, 0).origin, 40.0, 0.05)
			for k: int in d._want_count:
				heard[d._wants[k].stream] = true
		assert_true(heard.size() > 0, def.id + " makes no sound while it runs")
		var gone: PackedStringArray = _wait_for(d, heard.keys(), 30.0)
		assert_eq(gone.size(), 0, "%s asked for %s, which never arrived" % [def.id, ", ".join(gone)])
		print("audio: ride runs  %s plays %s" % [def.id, ", ".join(PackedStringArray(heard.keys()))])
	print("audio: %d tracked rides laid out and run, not laid out by the fixture: %s" % [laid, ", ".join(not_laid)])
	assert_true(laid >= 8, "enough tracked rides could be laid out")
	root.remove_child(d)
	d.free()
	SoundCache.clear(SoundCache.default_dir())
	DirAccess.remove_absolute(SoundCache.default_dir())
	SoundCache.dir_override = ""


## A quiet attraction plays one short sound at long gaps and never a loop.
func _check_quiet(d: AudioDirector, ride: Ride) -> void:
	ride.state = Ride.State.OPEN
	ride.phase = Ride.Phase.RUNNING
	d._focus = d._flat_center(ride)
	var stream: String = AudioDirector.FLAT_STREAMS[ride.def.id]
	var before: int = d.shot_count
	var played: int = 0
	var first_at: float = -1.0
	d._quiet_next.erase(ride.id)
	d._adv_game = 0.0
	for step: int in 1200:
		d._adv_game = float(step) * 0.1
		d._want_count = 0
		var n: int = d.shot_count
		d._plan_flat(ride)
		assert_eq(d._want_count, 0, ride.def.id + " has no loop")
		if d.shot_count > n:
			played += 1
			if first_at < 0.0:
				first_at = d._adv_game
			assert_eq(d.last_shot, stream, ride.def.id + " plays its own sound")
	assert_true(d.shot_count - before == played, "counted")
	assert_true(first_at >= AudioDirector.QUIET_FIRST_MIN and first_at <= AudioDirector.QUIET_FIRST_MAX + 0.2, ride.def.id + " starts soon: %.1f s" % first_at)
	# 120 s: never more than one every 16 s, and at least two.
	assert_true(played >= 2 and played <= 8, "%s played %d times in 120 s" % [ride.def.id, played])
