# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The steam engine, the cable, the karts, the splashes, tunnels, children and
## the lazy making of rare sounds.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Lab = preload("res://tests/audio/audio_lab.gd")

static var _bank: SoundBank


func _all() -> SoundBank:
	if _bank == null:
		var b: SoundBank = SoundBank.new()
		b.keep_samples = true
		for name: String in FairSounds.names():
			b._build_effect(name)
		for name: String in ["crowd", "birds", "crickets", "wind", "rumble_flume", "belt", "cheer", "rain", "waterfall", "fountain"]:
			b._build_effect(name)
		_bank = b
	return _bank


func _director() -> AudioDirector:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = _all().streams
	return d


func test_crowd_and_children_loops_have_no_obvious_beat() -> void:
	var b: SoundBank = _all()
	for name: String in ["crowd", "crowd2", "kids", "birds", "wind", "rain", "waterfall", "fountain", "rumble_flume"]:
		var buf: PackedFloat32Array = b.samples[name]
		var rate: int = (b.streams[name] as AudioStreamWAV).mix_rate
		# A steady pulse between a quarter second and three seconds would show here. Ratchets and chains are near 0.9.
		var strength: float = Lab.pulse_strength(buf, rate, 0.25, 3.0)
		print("audio: %s pulse strength %.2f" % [name, strength])
		assert_true(strength < 0.5, "%s has an obvious beat (%.2f)" % [name, strength])


func test_the_two_murmurs_do_not_line_up() -> void:
	var b: SoundBank = _all()
	var a: float = float(b.samples["crowd"].size()) / float((b.streams["crowd"] as AudioStreamWAV).mix_rate)
	var c: float = float(b.samples["crowd2"].size()) / float((b.streams["crowd2"] as AudioStreamWAV).mix_rate)
	assert_near(a, 5.0, 0.01, "first murmur")
	assert_near(c, 7.3, 0.01, "second murmur")
	# 5 s and 7.3 s repeat together only every 365 s.
	assert_true(absf(a / c - roundf(a / c)) > 0.2, "not a whole number of times apart")


func test_the_new_sounds_sit_in_the_same_loudness_range() -> void:
	var b: SoundBank = _all()
	for name: String in FairSounds.LOOPS:
		var r: float = Synth.rms(b.samples[name])
		assert_true(r >= 0.03 and r <= 0.2, "%s loop rms %.3f" % [name, r])
		assert_true(Synth.peak(b.samples[name]) <= 0.86, name + " peak")
	for name: String in FairSounds.SHOTS:
		assert_true(Synth.peak(b.samples[name]) <= 0.71, "%s peak %.3f" % [name, Synth.peak(b.samples[name])])
		assert_true(Synth.peak(b.samples[name]) >= 0.25, name + " is not too quiet")
		assert_true(absf(Synth.mean(b.samples[name])) < 0.01, name + " has a DC offset")


func test_the_big_splash_is_bigger_than_the_plain_one() -> void:
	var b: SoundBank = _all()
	assert_true(b.samples["splash_big"].size() > b.samples["splash"].size(), "longer")
	var big: float = Synth.rms(b.samples["splash_big"]) * sqrt(float(b.samples["splash_big"].size()))
	var plain: float = Synth.rms(b.samples["splash"]) * sqrt(float(b.samples["splash"].size()))
	assert_true(big > plain, "more sound in all")
	assert_true(Lab.centroid(b.samples["splash_big"], SoundBank.RATE) < Lab.centroid(b.samples["splash"], SoundBank.RATE), "deeper")


func test_rare_sounds_are_not_made_at_start_but_when_asked() -> void:
	var lazy: SoundBank = SoundBank.new()
	lazy.lazy_rare = true
	lazy.build_all()
	for name: String in FairSounds.names():
		assert_false(lazy.streams.has(name), name + " was made at start")
	assert_eq(lazy.streams.size(), lazy.expected_count(), "the core sounds are all there")
	var side: SoundBank = SoundBank.new()
	side.queue_name("kids")
	side.queue_name("kids")
	side.queue_name("chuff")
	assert_true(side.has_queued(), "queued")
	side.build_queued()
	assert_false(side.has_queued(), "done")
	var got: Dictionary[String, AudioStreamWAV] = side.take_finished()
	assert_eq(got.size(), 2, "each made once")
	# The same whenever it is made.
	var again: SoundBank = SoundBank.new()
	again.queue_name("kids")
	again.build_queued()
	assert_eq(again.streams["kids"].data, got["kids"].data, "kids is the same each time")


func test_the_director_asks_for_a_rare_sound_only_when_it_is_needed() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = {}
	d._need("tap")
	assert_eq(d.rare_asked.size(), 0, "a core sound is never asked for")
	d._need("chuff")
	d._need("chuff")
	assert_eq(d.rare_asked, PackedStringArray(["chuff"]), "asked once")
	d.free()
	# On a real thread the sound turns up.
	SoundCache.dir_override = "user://dev/test_audio_director_%d" % OS.get_process_id()
	var real: AudioDirector = AudioDirector.new()
	real.sounds = {}
	real.auto_build = true
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(real)
	real._need("whistle")
	var t0: int = Time.get_ticks_usec()
	while not real.sounds.has("whistle") and Time.get_ticks_usec() - t0 < 20000000:
		real._take_rare()
		OS.delay_msec(10)
	assert_true(real.sounds.has("whistle"), "the whistle was made on request")
	root.remove_child(real)
	real.free()
	SoundCache.clear(SoundCache.default_dir())
	DirAccess.remove_absolute(SoundCache.default_dir())
	SoundCache.dir_override = ""


func _park_with(def_id: String) -> Dictionary:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.times("straight", 8)
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 6))
	var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, def_id)
	if r == null:
		return {}
	return {"park": p, "ride": r}


func _run_ticks(d: AudioDirector, made: Dictionary, ticks: int, listener_on_train: bool = true) -> void:
	var park: Park = made["park"]
	var ride: Ride = made["ride"]
	park.rides.start_test(park, ride, false)
	d.show_park(park)
	d._settle = 0.0
	for i: int in ticks:
		park.tick()
		var ev: Array[Dictionary] = park.events.drain()
		d._clock += 0.05
		var at: Vector3 = ride.track.car_transform(0, 0).origin if listener_on_train else Vector3.ZERO
		d.update_audio(ev, at, 40.0, 0.05)


func test_the_railway_chuffs_follow_the_speed() -> void:
	var made: Dictionary = _park_with("mini_railway")
	assert_false(made.is_empty(), "the ride was laid out")
	if made.is_empty():
		return
	var d: AudioDirector = _director()
	var park: Park = made["park"]
	var ride: Ride = made["ride"]
	park.rides.start_test(park, ride, false)
	d.show_park(park)
	d._settle = 0.0
	var slow: float = 9.0
	var fast: float = 0.0
	for i: int in 1200:
		park.tick()
		var ev: Array[Dictionary] = park.events.drain()
		d._clock += 0.05
		d.update_audio(ev, ride.track.car_transform(0, 0).origin, 40.0, 0.05)
		for k: int in d._want_count:
			var w: AudioDirector.Want = d._wants[k]
			if w.stream == "chuff":
				if ride.track.speed(0) > 3.5:
					fast = maxf(fast, w.pitch)
				elif ride.track.speed(0) > 0.6:
					slow = minf(slow, w.pitch)
	print("audio: chuff pitch slow %.2f, at speed %.2f" % [slow, fast])
	assert_true(fast > 0.0, "chuffs at speed")
	assert_true(slow < fast, "slower chuffs when the engine is slow")
	d.free()


func test_tunnel_sound_is_free_until_a_tunnel_is_ridden() -> void:
	var idx: int = AudioServer.get_bus_index("Rides")
	var d: AudioDirector = _director()
	var before: int = AudioServer.get_bus_effect_count(idx)
	var made: Dictionary = _park_with("mini_railway")
	if not made.is_empty():
		_run_ticks(d, made, 200)
		d.set_ride_view(true, Vector3(100, 2, 100), 3.0, (made["ride"] as Ride).id)
		for i: int in 40:
			d.update_audio([], Vector3.ZERO, 40.0, 0.05)
			d._process(0.05)
		assert_eq(AudioServer.get_bus_effect_count(idx), before, "no filter in a park with no tunnels")
		assert_eq(d.tunnel_level(), 0.0, "open air")
	# A tunnel: the filter and echo come on, dull and echoing, and go off at the end.
	d._riding = true
	d._tunnel_goal = 1.0
	for i: int in 40:
		d._process(0.05)
	assert_near(d.tunnel_level(), 1.0, 0.001, "deep in the tunnel")
	var count: int = AudioServer.get_bus_effect_count(idx)
	assert_eq(count, before + 2, "a low pass and an echo")
	assert_true(AudioServer.is_bus_effect_enabled(idx, count - 2), "dull")
	var low: AudioEffectLowPassFilter = AudioServer.get_bus_effect(idx, count - 2) as AudioEffectLowPassFilter
	assert_near(low.cutoff_hz, AudioDirector.TUNNEL_CUTOFF, 1.0, "the top is gone")
	d._tunnel_goal = 0.0
	d._riding = false
	for i: int in 40:
		d._process(0.05)
	assert_false(AudioServer.is_bus_effect_enabled(idx, count - 2), "open again")
	assert_false(AudioServer.is_bus_effect_enabled(idx, count - 1), "no echo")
	d.free()
	# Leave the bus as found for the other tests.
	for i: int in range(AudioServer.get_bus_effect_count(idx) - 1, before - 1, -1):
		AudioServer.remove_bus_effect(idx, i)


func test_a_park_with_no_underground_does_not_look_for_tunnels() -> void:
	var made: Dictionary = _park_with("monorail")
	assert_false(made.is_empty(), "the ride was laid out")
	if made.is_empty():
		return
	var d: AudioDirector = _director()
	var park: Park = made["park"]
	d.show_park(park)
	assert_false(park.world.underground, "no underground here")
	assert_eq(d._tunnel_depth((made["ride"] as Ride).track), 0.0, "no tunnel")
	d.free()


func test_quiet_looks_are_trimmed() -> void:
	assert_true(AudioDirector.LOOK_TRIM["monorail_beam"] < 1.0, "the monorail hum is quiet")


## Once the start sounds are done the build thread is stopped. The thread for rare sounds must go on:
## a ride or a tune asked for after that still gets its sound.
func test_rare_sounds_are_still_made_after_the_start_sounds_are_done() -> void:
	SoundCache.dir_override = "user://dev/test_audio_ready_%d" % OS.get_process_id()
	var d: AudioDirector = AudioDirector.new()
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(d)
	d.start_build()
	var t0: int = Time.get_ticks_usec()
	while not d.ready_to_play and Time.get_ticks_usec() - t0 < 120000000:
		d._process(0.05)
		OS.delay_msec(20)
	assert_true(d.ready_to_play, "the start sounds are done")
	d._need("whistle")
	d._need("ribbon_waltz")
	t0 = Time.get_ticks_usec()
	while not (d.sounds.has("whistle") and d.sounds.has("ribbon_waltz")) and Time.get_ticks_usec() - t0 < 60000000:
		d._process(0.05)
		OS.delay_msec(20)
	assert_true(d.sounds.has("whistle"), "a ride sound asked for after the start")
	assert_true(d.sounds.has("ribbon_waltz"), "a tune asked for after the start")
	root.remove_child(d)
	d.free()
	SoundCache.clear(SoundCache.default_dir())
	DirAccess.remove_absolute(SoundCache.default_dir())
	SoundCache.dir_override = ""


# Every sound is clean ------------------------------------------------------------

func test_every_fair_sound_is_finite_clean_and_has_no_click_at_its_join() -> void:
	var b: SoundBank = _all()
	var worst_join: float = 0.0
	for name: String in FairSounds.names():
		var buf: PackedFloat32Array = b.samples[name]
		var rate: int = (b.streams[name] as AudioStreamWAV).mix_rate
		var loop: bool = FairSounds.LOOPS.has(name)
		var peak: float = 0.0
		for v: float in buf:
			assert_true(is_finite(v), name + " has a bad sample")
			peak = maxf(peak, absf(v))
		var rms: float = Synth.rms(buf)
		print("audio: %-14s %5.2f s  peak %6.1f dB  rms %6.1f dB %s" % [name, float(buf.size()) / float(rate), 20.0 * log(maxf(peak, 0.00001)) / log(10.0), 20.0 * log(maxf(rms, 0.00001)) / log(10.0), "loop" if loop else ""])
		assert_true(peak <= 0.9, "%s peak %.2f" % [name, peak])
		assert_true(absf(Synth.mean(buf)) < 0.01, name + " has a DC offset")
		if loop:
			# The step across the join, against the usual step inside the sound.
			var sum: float = 0.0
			for i: int in range(1, buf.size()):
				var d: float = buf[i] - buf[i - 1]
				sum += d * d
			var typical: float = sqrt(sum / float(buf.size() - 1))
			var join: float = absf(buf[0] - buf[buf.size() - 1]) / maxf(typical, 0.000001)
			worst_join = maxf(worst_join, join)
			assert_true(join < 8.0, "%s clicks at its loop join (%.1f times the usual step)" % [name, join])
		else:
			assert_true(absf(buf[0]) < 0.05 and absf(buf[buf.size() - 1]) < 0.02, name + " starts or ends with a click")
	print("audio: worst loop join %.1f times the usual step" % worst_join)


func test_the_event_sounds_are_short_and_soft() -> void:
	var b: SoundBank = _all()
	for name: String in ["opened", "goal", "repaired", "hired", "vip"]:
		var buf: PackedFloat32Array = b.samples[name]
		var rate: int = (b.streams[name] as AudioStreamWAV).mix_rate
		assert_true(float(buf.size()) / float(rate) <= 2.0, name + " is short")
		assert_true(Synth.peak(buf) <= 0.6, "%s is soft, peak %.2f" % [name, Synth.peak(buf)])
		assert_true(Synth.peak(buf) >= 0.25, name + " is not too quiet")


func test_the_five_story_scenes_sound_different() -> void:
	var b: SoundBank = _all()
	var centres: Array[float] = []
	for name: String in ["story_dragon", "story_moon", "story_tea", "story_boat", "story_lanterns"]:
		var c: float = Lab.centroid(b.samples[name], (b.streams[name] as AudioStreamWAV).mix_rate)
		print("audio: %s brightness %.0f Hz" % [name, c])
		centres.append(c)
		assert_true(float(b.samples[name].size()) / float((b.streams[name] as AudioStreamWAV).mix_rate) >= 3.0, name + " lasts a scene")
	assert_true(centres[0] < centres[2] and centres[0] < centres[1], "the dragon is darker than the moon and the tea cups")
	assert_true(centres[4] < centres[0], "the warm chord is the darkest of all")
	assert_true(centres[1] > centres[4], "the moon chimes are brighter than the warm chord")
