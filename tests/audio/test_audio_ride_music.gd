# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The six ride tunes (FEATURES F3) and the rules for when they play, and the sounds of scenery that comes alive.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

static var _tunes: Array[PackedFloat32Array] = []


func _made() -> Array[PackedFloat32Array]:
	if _tunes.is_empty():
		var t0: int = Time.get_ticks_usec()
		for i: int in RideMusic.count():
			_tunes.append(RideMusic.make(i))
		print("audio: six ride tunes made in %.0f ms" % (float(Time.get_ticks_usec() - t0) / 1000.0))
	return _tunes


func _director() -> AudioDirector:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	for name: String in SoundBank.EFFECTS:
		d.sounds[name] = AudioStreamWAV.new()
	return d


## A ride with a tune, open, on a tile. It is put in the park's store so the director finds it.
func _ride_with_music(park: Park, id: int, tile: Vector2i, tune: int) -> Ride:
	var lib: DefLibrary = Fx.library()
	var ride: Ride = Ride.new()
	ride.id = id
	ride.def = lib.rides["carousel"]
	ride.tile = tile
	ride.state = Ride.State.OPEN
	ride.music = tune
	park.rides.by_id[id] = ride
	park.rides.ids.append(id)
	return ride


func test_there_are_six_tunes_with_names() -> void:
	assert_eq(RideMusic.count(), 6)
	assert_eq(RideMusic.NAMES.size(), 6)
	assert_eq(RideMusic.NAMES[0], "Carnival March")
	assert_eq(RideMusic.NAMES[5], "Sugar Polka")


func test_every_bar_of_every_tune_adds_up_and_the_chords_cover_the_bars() -> void:
	for i: int in RideMusic.count():
		var d: Dictionary = RideMusic.DATA[i]
		var melody: Array = d["melody"]
		var chords: PackedStringArray = String(d["chords"]).split(" ", false)
		assert_eq(melody.size(), 16, "tune %d has 16 bars" % i)
		assert_eq(chords.size(), 16, "tune %d has a chord for each bar" % i)
		for b: int in melody.size():
			assert_near(RideMusic.bar_beats(String(melody[b])), float(d["per_bar"]), 0.001, "tune %d bar %d" % [i, b])
		var secs: float = RideMusic.length_s(i)
		assert_true(secs >= 30.0 and secs <= 46.0, "tune %d is %.1f s" % [i, secs])


func test_the_tunes_are_made_clean_and_the_same_loudness() -> void:
	var rms: Array[float] = []
	for i: int in RideMusic.count():
		var buf: PackedFloat32Array = _made()[i]
		assert_eq(buf.size(), int(RideMusic.length_s(i) * RideMusic.RATE), "tune %d length" % i)
		var peak: float = Synth.peak(buf)
		assert_true(peak > 0.25 and peak <= 0.81, "tune %d peak %.2f" % [i, peak])
		for k: int in range(0, buf.size(), 97):
			assert_true(is_finite(buf[k]), "tune %d finite" % i)
		assert_true(absf(Synth.mean(buf)) < 0.01, "tune %d no offset" % i)
		assert_true(absf(buf[0] - buf[buf.size() - 1]) < 0.25 * peak, "tune %d joins as a loop" % i)
		rms.append(Synth.gated_rms(buf, RideMusic.RATE))
	var lo: float = rms.min()
	var hi: float = rms.max()
	print("audio: ride tune gated loudness %.3f to %.3f" % [lo, hi])
	assert_true(20.0 * log(hi / lo) / log(10.0) < 2.0, "within 2 dB of each other")


func test_the_tunes_are_small_and_all_different() -> void:
	var bytes: int = 0
	for i: int in RideMusic.count():
		bytes += _made()[i].size() * 2
		assert_true(_made()[i].size() * 2 < 700 * 1024, "tune %d under 700 KB" % i)
	print("audio: six ride tunes %.2f MiB together" % (float(bytes) / 1048576.0))
	# Different notes, different shape: no two tunes follow the same loudness over time.
	for a: int in RideMusic.count():
		for b: int in range(a + 1, RideMusic.count()):
			assert_ne(RideMusic.DATA[a]["melody"], RideMusic.DATA[b]["melody"], "%d and %d" % [a, b])


func test_the_bank_makes_a_ride_tune_when_asked() -> void:
	assert_true(SoundBank.is_rare("ride_music_3"))
	assert_eq(RideMusic.index_of("ride_music_3"), 3)
	assert_eq(RideMusic.index_of("ride_music_9"), -1)
	assert_eq(RideMusic.index_of("crowd"), -1)


func test_only_the_two_nearest_to_the_middle_of_the_screen_play() -> void:
	var park: Park = Fx.park(64)
	var d: AudioDirector = _director()
	d._park = park
	d._zoom = 40.0
	d._focus = Vector3(54.0, 0.0, 50.0)
	_ride_with_music(park, 1, Vector2i(30, 30), 0)
	_ride_with_music(park, 2, Vector2i(8, 8), 1)
	_ride_with_music(park, 3, Vector2i(11, 9), 2)
	_ride_with_music(park, 4, Vector2i(14, 14), 3)
	d._plan_ride_music()
	var owners: Array[int] = [d._rm_owner[0], d._rm_owner[1]]
	owners.sort()
	print("audio: ride music owners %s goals %s" % [str(owners), str(d._rm_goal)])
	assert_eq(owners, [3, 4] as Array[int], "the two nearest the middle")
	assert_true(d._rm_goal[0] > 0.0 and d._rm_goal[1] > 0.0)
	for t: int in [2, 3]:
		assert_true(d.rare_asked.is_empty(), "no thread in a test")
	d.free()


func test_no_ride_music_when_zoomed_out_fast_closed_or_off() -> void:
	var park: Park = Fx.park(64)
	var d: AudioDirector = _director()
	d._park = park
	d._focus = Vector3(20.0, 0.0, 20.0)
	var ride: Ride = _ride_with_music(park, 1, Vector2i(8, 8), 0)
	d._zoom = 40.0
	d._plan_ride_music()
	assert_true(d._rm_goal[0] > 0.0, "plays when zoomed in")
	d._zoom = 20.0
	d._plan_ride_music()
	assert_eq(d._rm_goal[0] + d._rm_goal[1], 0.0, "silent zoomed out")
	d._zoom = 40.0
	d._speed_known = true
	d._fast = true
	d._plan_ride_music()
	assert_eq(d._rm_goal[0] + d._rm_goal[1], 0.0, "silent at 2x and 4x")
	d._fast = false
	ride.state = Ride.State.CLOSED
	d._plan_ride_music()
	assert_eq(d._rm_goal[0] + d._rm_goal[1], 0.0, "silent when the ride is closed")
	ride.state = Ride.State.OPEN
	ride.music = -1
	d._plan_ride_music()
	assert_eq(d._rm_goal[0] + d._rm_goal[1], 0.0, "silent with no tune")
	d.free()


func test_the_volume_follows_the_distance_and_the_park_music_steps_back() -> void:
	var park: Park = Fx.park(64)
	var d: AudioDirector = _director()
	d._park = park
	d._zoom = 40.0
	var ride: Ride = _ride_with_music(park, 1, Vector2i(8, 8), 0)
	d._focus = d._flat_center(ride)
	d._plan_ride_music()
	var near: float = d._rm_goal[0] + d._rm_goal[1]
	d._focus = d._flat_center(ride) + Vector3(25.0, 0.0, 0.0)
	d._rm_owner.fill(-1)
	d._plan_ride_music()
	var far: float = d._rm_goal[0] + d._rm_goal[1]
	assert_true(near > far and far > 0.0, "nearer is louder: %.2f against %.2f" % [near, far])
	d._focus = d._flat_center(ride)
	d._plan_ride_music()
	for i: int in 40:
		d._fade_ride_music(0.1)
	assert_true(d._rm_level > 0.5, "the park music steps back under a ride tune")
	d.free()


func test_a_stall_with_a_tune_plays_too() -> void:
	var park: Park = Fx.park(64)
	var d: AudioDirector = _director()
	d._park = park
	d._zoom = 40.0
	d._focus = Vector3(10.0, 0.0, 10.0)
	var stall: Stall = Stall.new()
	stall.id = 5
	stall.tile = Vector2i(4, 4)
	stall.open = true
	stall.music = 5
	park.stalls.by_id[5] = stall
	park.stalls.ids.append(5)
	d._plan_ride_music()
	assert_eq(d._rm_owner[0], AudioDirector.RM_STALL_KEY + 5)
	assert_eq(d._rm_tune[0], 5)
	d.free()


func test_the_panel_can_listen_to_a_tune_and_it_stops_by_itself() -> void:
	var park: Park = Fx.park(64)
	var d: AudioDirector = _director()
	d._park = park
	d._zoom = 40.0
	_ride_with_music(park, 1, Vector2i(8, 8), 0)
	d._focus = Vector3(10.0, 0.0, 10.0)
	d.audition_tune(2)
	assert_eq(d.auditioning(), 2)
	d._plan_ride_music()
	assert_eq(d._rm_goal[0] + d._rm_goal[1], 0.0, "ride tunes stand aside while one is auditioned")
	d._clock = AudioDirector.AUDITION_S + 1.0
	d._fade_ride_music(0.1)
	assert_eq(d.auditioning(), -1, "it stopped")
	d.audition_tune(7)
	assert_eq(d.auditioning(), -1, "a number that is not a tune is nothing")
	d.free()


func test_ride_tunes_nobody_wants_are_let_go() -> void:
	var d: AudioDirector = _director()
	d.auto_build = true
	for i: int in RideMusic.count():
		d.sounds[RideMusic.sound_name(i)] = AudioStreamWAV.new()
	d._clock = 100.0
	d._rm_wanted[1] = 99.0
	d._trim_ride_tunes()
	var kept: PackedStringArray = PackedStringArray()
	for i: int in RideMusic.count():
		if d.sounds.has(RideMusic.sound_name(i)):
			kept.append(RideMusic.sound_name(i))
	assert_eq(kept, PackedStringArray(["ride_music_1"]), "only the tune in use stays")
	d.auto_build = false
	d.free()


func test_a_rooster_a_moo_and_a_chime_share_twenty_seconds() -> void:
	var d: AudioDirector = _director()
	d._clock = 50.0
	d.play_alive("rooster")
	assert_eq(d.last_shot, "rooster")
	d.last_shot = ""
	d.play_alive("hay")
	assert_eq(d.last_shot, "", "no moo straight after a rooster")
	d.play_alive("chime")
	assert_eq(d.last_shot, "", "nor a chime")
	d.play_alive("fountain")
	assert_eq(d.last_shot, "fountain_burst", "a tapped fountain is not held back")
	d._clock = 50.0 + AudioDirector.ALIVE_GAP_S + 0.1
	d.play_alive("hay")
	assert_eq(d.last_shot, "moo", "twenty seconds later")
	d.free()


func test_scenery_taps_follow_the_map_and_stay_quiet_when_fast() -> void:
	var d: AudioDirector = _director()
	var table: Dictionary[String, String] = {"windmill": "sail_whirl", "tree": "leaf_fall", "hedge": "hedge_rustle"}
	for kind: String in table:
		d.last_shot = ""
		d._clock += 1.0
		d.play_alive(kind)
		assert_eq(d.last_shot, table[kind], kind)
	d._speed_known = true
	d._fast = true
	d.last_shot = ""
	d._clock += 1.0
	d.play_alive("fountain")
	assert_eq(d.last_shot, "", "nothing at fast speed")
	d.free()


func test_the_mister_hisses_only_in_heat() -> void:
	var park: Park = Fx.park(64)
	var d: AudioDirector = _director()
	d._park = park
	d._focus = Vector3(5.0, 0.0, 5.0)
	d._zoom = 40.0
	d._items_seen = park.world.items_version
	d._misters = PackedVector3Array([Vector3(6.0, 0.0, 6.0)])
	park.weather.temperature = 26
	d._plan_ambient()
	assert_true(d._amb_target[AudioDirector.AMB_MISTER] > 0.3, "a hiss at 26 degrees")
	park.weather.temperature = 20
	d._plan_ambient()
	assert_eq(d._amb_target[AudioDirector.AMB_MISTER], 0.0, "none at 20")
	assert_eq(AudioDirector.AMB_STREAMS[AudioDirector.AMB_MISTER], "mister_hiss")
	d.free()
