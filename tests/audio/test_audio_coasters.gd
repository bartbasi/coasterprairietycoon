# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What a passing coaster sounds like, and the rides that got sounds of their own: the crowd that grows slowly,
## the hush at the top of a lift, the tower drop, and a rumble for each of the mine train, the mouse and the
## spinning coaster.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func _director() -> AudioDirector:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	for name: String in SoundBank.EFFECTS:
		d.sounds[name] = AudioStreamWAV.new()
	return d


func test_the_crowd_grows_slowly_with_numbers() -> void:
	var at_60: float = AudioDirector.crowd_level(60)
	var at_300: float = AudioDirector.crowd_level(300)
	var at_1000: float = AudioDirector.crowd_level(1000)
	var db: float = 20.0 * log(at_1000 / at_300) / log(10.0)
	print("audio: crowd level at 60 %.2f, 300 %.2f, 1000 %.2f (%.1f dB from 300 to 1000)" % [at_60, at_300, at_1000, db])
	assert_true(db > 2.5 and db < 3.5, "300 to 1000 guests is about 3 dB, got %.1f" % db)
	assert_true(AudioDirector.crowd_level(0) == 0.0, "nobody, no murmur")
	assert_true(at_60 < at_300 and at_300 < at_1000 and at_1000 <= 1.0, "grows with numbers, never past full")


func test_three_mine_style_coasters_have_three_rumbles() -> void:
	var lib: DefLibrary = Fx.library()
	var d: AudioDirector = _director()
	var seen: Dictionary[String, String] = {}
	for id: String in ["mine_train", "wild_mouse", "spinning_coaster", "looping_coaster", "wooden_coaster"]:
		var ride: Ride = Ride.new()
		ride.def = lib.rides[id]
		var names: PackedStringArray = d.ride_sounds(ride)
		assert_true(names.size() > 0, id + " has sounds")
		seen[id] = names[0]
	print("audio: rumbles %s" % str(seen))
	assert_ne(seen["mine_train"], seen["wild_mouse"], "mine train and mouse differ")
	assert_ne(seen["wild_mouse"], seen["spinning_coaster"], "mouse and spinning coaster differ")
	assert_ne(seen["mine_train"], seen["spinning_coaster"], "mine train and spinning coaster differ")
	assert_ne(seen["looping_coaster"], seen["wooden_coaster"], "steel and wood differ")
	d.free()


func test_a_tower_climbs_with_ticks_then_drops_once() -> void:
	var lib: DefLibrary = Fx.library()
	var d: AudioDirector = _director()
	var park: Park = Fx.park(64)
	d._park = park
	var ride: Ride = Ride.new()
	ride.id = 3
	ride.def = lib.rides["freefall_tower"]
	ride.tile = Vector2i(8, 8)
	ride.state = Ride.State.OPEN
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = 100
	ride.phase_end = 200
	ride.riders.resize(8)
	ride.riders.fill(5)
	d._focus = d._flat_center(ride)
	var seen: Array[String] = []
	var drops: int = 0
	for tick: int in range(100, 201, 2):
		park.clock.tick = tick
		d._want_count = 0
		var before: int = d.shot_count
		d._plan_flat(ride)
		if d.shot_count > before:
			drops += 1
		var names: String = ""
		for k: int in d._want_count:
			names += d._wants[k].stream
		seen.append(names)
	assert_eq(seen[2], "tower_climb", "the climb has its ticks")
	assert_eq(seen[27], "", "a silence at the top")
	assert_eq(seen[45], "", "the drop is a shot, not a loop")
	assert_eq(drops, 1, "one drop shot in a run")
	assert_eq(d.burst_count, 1, "and one scream with it")
	assert_eq(d.last_burst, "scream_group", "a full tower screams loud")
	ride.riders.fill(0)
	d._tower_stage.clear()
	d._scream_hold.clear()
	for tick: int in range(100, 201, 2):
		park.clock.tick = tick
		d._plan_flat(ride)
	assert_eq(d.burst_count, 1, "an empty tower drops without a scream")
	d.free()


func test_a_swinging_ride_swooshes_with_its_motion() -> void:
	var lib: DefLibrary = Fx.library()
	var d: AudioDirector = _director()
	var park: Park = Fx.park(64)
	d._park = park
	var ride: Ride = Ride.new()
	ride.id = 4
	ride.def = lib.rides["great_pendulum"]
	ride.tile = Vector2i(8, 8)
	ride.state = Ride.State.OPEN
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = 0
	ride.phase_end = 600
	d._focus = d._flat_center(ride)
	var gains: Array[float] = []
	for tick: int in range(0, 600, 5):
		park.clock.tick = tick
		d._want_count = 0
		d._plan_flat(ride)
		var gain: float = 0.0
		for k: int in d._want_count:
			if d._wants[k].stream == "swoosh":
				gain = d._wants[k].gain
		gains.append(gain)
	var top: float = 0.0
	var quiet: int = 0
	for gv: float in gains:
		top = maxf(top, gv)
		if gv < 0.05:
			quiet += 1
	print("audio: swoosh loudest %.2f, quiet %d of %d steps" % [top, quiet, gains.size()])
	assert_true(top > 0.3, "the swoosh is heard at the bottom of the swing")
	assert_true(quiet > 8, "it fades at the ends of the swing and the start")
	d.free()


func test_a_train_hushes_at_the_top_and_the_crowd_ducks_under_it() -> void:
	var d: AudioDirector = _director()
	var ids: Array = Fx.hill(6)
	ids.append_array(["straight", "curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 10))
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, "wooden_coaster")
	assert_not_null(r, "wooden coaster laid out")
	if r == null:
		d.free()
		return
	d.show_park(p)
	p.rides.start_test(p, r, false)
	var lift_end: int = -1
	var was_lift: bool = false
	var rumble: Array[float] = []
	var chain: Array[float] = []
	var duck: float = 0.0
	for i: int in 900:
		p.tick()
		var ev: Array[Dictionary] = p.events.drain()
		d._clock += 0.05
		var pos: Vector3 = r.track.car_transform(0, 0).origin
		d.update_audio(ev, pos, 40.0, 0.05)
		var on_lift: bool = r.track.train_on_lift(0)
		if was_lift and not on_lift and lift_end < 0:
			lift_end = i
		was_lift = on_lift
		var rg: float = 0.0
		var cg: float = 0.0
		for k: int in d._want_count:
			if d._wants[k].stream == "rumble_wood":
				rg = d._wants[k].gain
			elif d._wants[k].stream == "chain_wood":
				cg = d._wants[k].gain
		rumble.append(rg)
		chain.append(cg)
		duck = maxf(duck, d._train_near)
	assert_true(lift_end > 0, "the train left its lift")
	if lift_end > 0:
		var hushed: float = 0.0
		# The plan runs a few times a second, so look a little after the lift ends.
		for i: int in range(lift_end + 6, lift_end + 18):
			hushed = maxf(hushed, rumble[i])
		var later: float = 0.0
		for i: int in range(lift_end + 40, mini(lift_end + 160, rumble.size())):
			later = maxf(later, rumble[i])
		var lifting: float = 0.0
		for i: int in range(0, lift_end):
			lifting = maxf(lifting, chain[i])
		print("audio: lift chain %.2f, rumble at the top %.2f, rumble in the rush %.2f, train nearness (crowd duck) %.2f" % [lifting, hushed, later, duck])
		assert_true(lifting > 0.5, "the chain is loud on the lift")
		assert_true(hushed < later * 0.4, "a hush at the top: %.2f against %.2f" % [hushed, later])
	assert_true(duck > 0.3, "the crowd ducks under a passing train, got %.2f" % duck)
	d.free()


func _ride_with(def_id: String, riders: int) -> Ride:
	var lib: DefLibrary = Fx.library()
	var ride: Ride = Ride.new()
	ride.id = 9
	ride.def = lib.rides[def_id]
	ride.riders.resize(8)
	for i: int in riders:
		ride.riders[i] = i + 1
	return ride


func test_screams_follow_the_ride() -> void:
	var d: AudioDirector = _director()
	var steel: Ride = _ride_with("looping_coaster", 8)
	var got: Dictionary = {}
	for intensity: float in [0.3, 0.6, 0.6, 1.0]:
		d._scream_hold.clear()
		d._rider_burst(steel, 1, intensity, 1.0)
		got[str(intensity) + "@" + str(got.size())] = d.last_burst
	print("audio: screams by intensity %s" % str(got))
	var names: Array = got.values()
	assert_eq(names[0], "scream_short", "a little lift is a yelp")
	assert_true(names[1] == "scream" or names[1] == "scream_high", "a medium one is a scream: " + str(names[1]))
	assert_eq(names[3], "scream_group", "the first drop with a full train is the chorus")
	# Two held-back shouts a moment apart: only the first.
	var n: int = d.burst_count
	d._rider_burst(steel, 1, 1.0, 1.0)
	assert_eq(d.burst_count, n, "the same train does not shout again at once")
	# A single rider cannot make a chorus.
	var lone: Ride = _ride_with("looping_coaster", 1)
	d._scream_hold.clear()
	d._rider_burst(lone, 2, 1.0, 1.0)
	assert_eq(d.last_burst, "scream", "one rider, one voice")
	# A far train is quieter than a near one, and an empty one is silent.
	var empty: Ride = _ride_with("looping_coaster", 0)
	n = d.burst_count
	d._rider_burst(empty, 3, 1.0, 1.0)
	assert_eq(d.burst_count, n, "empty, silent")
	d.free()


func test_a_gentle_ride_laughs_instead_of_screaming() -> void:
	var d: AudioDirector = _director()
	var karts: Ride = _ride_with("go_karts", 4)
	karts.track = TrackRide.new()
	d._rider_burst(karts, 1, 1.0, 1.0)
	assert_eq(d.last_burst, "giggle", "karts laugh")
	d.free()


func test_the_riders_sounds_are_asked_for() -> void:
	var d: AudioDirector = _director()
	var steel: PackedStringArray = d.ride_sounds(_ride_with("looping_coaster", 0))
	for n: String in ["scream", "scream_high", "scream_short", "scream_group"]:
		assert_true(steel.has(n), "a steel coaster asks for " + n)
	assert_false(steel.has("giggle"), "and no laughter")
	assert_true(d.ride_sounds(_ride_with("go_karts", 0)).has("giggle"), "karts ask for laughter")
	d.free()


## A track still being built can say it has more trains than it holds. The nearest train then comes from real
## trains only, never one at the world origin.
func test_a_track_that_claims_more_trains_than_it_has_has_no_ghost_train() -> void:
	var d: AudioDirector = _director()
	var track: TrackRide = TrackRide.new()
	track.segments.append(TrackSegment.new())
	track.train_count = 3
	d._focus = Vector3.ZERO
	assert_eq(track.trains.size(), 0, "no real train")
	assert_eq(d._nearest_train(track), -1, "so none is nearest")
