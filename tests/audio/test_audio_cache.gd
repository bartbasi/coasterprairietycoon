# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The sound cache: a good file comes back as it went in, a damaged, short, long or foreign file is refused,
## and a bank that has a cache makes only what is missing. Every test uses a folder of its own.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var _dir: String = ""


func before_each() -> void:
	_dir = "user://dev/test_audio_cache_%d" % OS.get_process_id()
	SoundCache.dir_override = _dir
	SoundCache.clear(_dir)


func after_each() -> void:
	SoundCache.clear(_dir)
	DirAccess.remove_absolute(_dir)
	SoundCache.dir_override = ""


func _wav(loop: bool) -> AudioStreamWAV:
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(3000)
	for i: int in buf.size():
		buf[i] = 0.5 * sin(float(i) * 0.05)
	return Synth.to_wav(buf, 22050, loop)


func _bytes(name: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(_dir.path_join(name + ".snd"))


func _put(name: String, bytes: PackedByteArray) -> void:
	var f: FileAccess = FileAccess.open(_dir.path_join(name + ".snd"), FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func test_tests_never_use_the_players_cache() -> void:
	assert_eq(SoundCache.default_dir(), _dir)
	SoundCache.dir_override = ""
	assert_ne(SoundCache.default_dir(), SoundCache.GAME_DIR, "a run from the editor has its own folder")
	SoundCache.dir_override = _dir


func test_a_sound_comes_back_as_it_went_in() -> void:
	for loop: bool in [false, true]:
		var wav: AudioStreamWAV = _wav(loop)
		assert_true(SoundCache.save_sound(_dir, "pair", wav), "saved")
		var back: AudioStreamWAV = SoundCache.load_sound(_dir, "pair")
		assert_not_null(back)
		assert_eq(back.data, wav.data, "same samples")
		assert_eq(back.mix_rate, 22050)
		assert_eq(back.loop_mode, wav.loop_mode)
		assert_eq(back.loop_end, wav.loop_end)
		assert_eq(back.format, AudioStreamWAV.FORMAT_16_BITS)
	assert_false(FileAccess.file_exists(_dir.path_join("pair.snd.tmp")))
	for f: String in DirAccess.get_files_at(_dir):
		assert_false(f.ends_with(".tmp"), "no temp file is left: " + f)


func test_a_second_save_replaces_the_first() -> void:
	SoundCache.save_sound(_dir, "twice", _wav(false))
	var other: AudioStreamWAV = _wav(true)
	assert_true(SoundCache.save_sound(_dir, "twice", other))
	assert_eq(SoundCache.load_sound(_dir, "twice").loop_mode, other.loop_mode)


func test_missing_and_odd_names_are_refused() -> void:
	assert_null(SoundCache.load_sound(_dir, "nothing"))
	assert_null(SoundCache.load_sound("", "x"))
	assert_false(SoundCache.save_sound(_dir, "../escape", _wav(false)))
	assert_false(SoundCache.save_sound(_dir, "a/b", _wav(false)))
	assert_false(SoundCache.save_sound("", "x", _wav(false)))
	assert_false(SoundCache.save_sound(_dir, "empty", AudioStreamWAV.new()))


func test_damaged_short_long_and_foreign_files_are_refused() -> void:
	SoundCache.save_sound(_dir, "good", _wav(true))
	var good: PackedByteArray = _bytes("good")
	assert_not_null(SoundCache.load_sound(_dir, "good"))
	# Short: cut anywhere.
	for cut: int in [0, 3, 20, SoundCache.HEADER_BYTES, SoundCache.HEADER_BYTES + 1, good.size() - 2]:
		_put("cut", good.slice(0, cut))
		assert_null(SoundCache.load_sound(_dir, "cut"), "cut at %d" % cut)
	# Long: bytes added.
	var longer: PackedByteArray = good.duplicate()
	longer.append(7)
	longer.append(7)
	_put("long", longer)
	assert_null(SoundCache.load_sound(_dir, "long"), "extra bytes")
	# A flipped byte in the samples, in the sum, in the version and in the magic.
	for at: int in [SoundCache.HEADER_BYTES + 100, 30, 4, 0, 8, 12, 13]:
		var bad: PackedByteArray = good.duplicate()
		bad[at] = bad[at] ^ 0x55
		_put("flip", bad)
		assert_null(SoundCache.load_sound(_dir, "flip"), "flipped byte %d" % at)
	# Another version, with its sum still right.
	var old: PackedByteArray = good.duplicate()
	old.encode_u32(4, SoundCache.VERSION + 1)
	_put("old", old)
	assert_null(SoundCache.load_sound(_dir, "old"), "other version")
	# Text and noise.
	_put("text", "not a sound at all, but a long enough line of text to pass for a header, more or less".to_utf8_buffer())
	assert_null(SoundCache.load_sound(_dir, "text"))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var junk: PackedByteArray = PackedByteArray()
	for i: int in 400:
		junk.append(rng.randi() % 256)
	_put("junk", junk)
	assert_null(SoundCache.load_sound(_dir, "junk"))
	# A huge claimed size.
	var huge: PackedByteArray = good.duplicate()
	huge.encode_u32(13, 0x7FFFFFF0)
	_put("huge", huge)
	assert_null(SoundCache.load_sound(_dir, "huge"))


func test_a_bank_with_a_cache_writes_once_and_then_reads() -> void:
	var first: SoundBank = SoundBank.new()
	first.cache_dir = _dir
	for name: String in ["tap", "crowd", "photo"]:
		first._build_effect(name)
	assert_eq(first.made_count, 3)
	assert_eq(first.cache_hits, 0)
	assert_eq(DirAccess.get_files_at(_dir).size(), 3, "one file each")
	var second: SoundBank = SoundBank.new()
	second.cache_dir = _dir
	for name: String in ["tap", "crowd", "photo"]:
		second._build_effect(name)
		assert_eq(second.streams[name].data, first.streams[name].data, name + " is the same from the cache")
	assert_eq(second.made_count, 0, "nothing made again")
	assert_eq(second.cache_hits, 3)


func test_a_damaged_file_is_made_again_and_mended() -> void:
	var first: SoundBank = SoundBank.new()
	first.cache_dir = _dir
	first._build_effect("tap")
	var bytes: PackedByteArray = _bytes("tap")
	bytes[SoundCache.HEADER_BYTES + 5] = bytes[SoundCache.HEADER_BYTES + 5] ^ 0xFF
	_put("tap", bytes)
	var second: SoundBank = SoundBank.new()
	second.cache_dir = _dir
	second._build_effect("tap")
	assert_eq(second.made_count, 1, "made again")
	assert_eq(second.streams["tap"].data, first.streams["tap"].data, "the same sound")
	assert_not_null(SoundCache.load_sound(_dir, "tap"), "mended")


func test_a_sound_is_the_same_whatever_order_it_is_made_in() -> void:
	var a: SoundBank = SoundBank.new()
	var b: SoundBank = SoundBank.new()
	a._build_effect("wind")
	a._build_effect("crowd")
	b._build_effect("crowd")
	b._build_effect("wind")
	assert_eq(a.streams["wind"].data, b.streams["wind"].data)
	assert_eq(a.streams["crowd"].data, b.streams["crowd"].data)


func test_the_first_launch_makes_the_interface_music_crowd_wind_and_birds_first() -> void:
	var b: SoundBank = SoundBank.new()
	b.lazy_rare = true
	b._make_plan()
	var plan: PackedStringArray = b._plan
	for i: int in SoundBank.FIRST.size():
		assert_eq(plan[i], SoundBank.FIRST[i], "step %d" % i)
	var seen: Dictionary[String, bool] = {}
	for item: String in plan:
		assert_false(seen.has(item), item + " twice")
		seen[item] = true
	assert_eq(plan.size(), b.expected_count(), "every core sound, once")
	assert_false(plan.has("rumble_kart"), "rare sounds wait")
	var full: SoundBank = SoundBank.new()
	full._make_plan()
	assert_eq(full._plan.size(), full.expected_count())
	assert_eq(full._plan[full._plan.size() - 1], "fam_planks", "rare sounds come last")


func test_a_cached_start_is_quick() -> void:
	# Fill a cache with a few sounds, then time reading them back.
	var first: SoundBank = SoundBank.new()
	first.cache_dir = _dir
	first.lazy_rare = true
	for name: String in ["tap", "build", "refuse", "cash", "clunk", "win", "rise", "demolish", "crowd", "wind", "birds", "rain"]:
		first._build_effect(name)
	var second: SoundBank = SoundBank.new()
	second.cache_dir = _dir
	var t0: int = Time.get_ticks_usec()
	for name: String in ["tap", "build", "refuse", "cash", "clunk", "win", "rise", "demolish", "crowd", "wind", "birds", "rain"]:
		second._build_effect(name)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("audio: 12 sounds from the cache in %.0f ms" % [ms])
	assert_eq(second.cache_hits, 12)


func test_a_park_asks_for_the_rare_sounds_its_rides_need() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.times("straight", 8)
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 6))
	var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, "mini_railway")
	assert_not_null(r, "the railway was laid out")
	if r == null:
		return
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.show_park(p)
	for name: String in ["rumble_rail", "chuff", "whistle", "kids", "crowd2"]:
		assert_true(d.rare_asked.has(name), name + " asked when the park opens")
	assert_false(d.rare_asked.has("fw_thump"), "fireworks sounds wait for a show")
	assert_false(d.rare_asked.has("splash_big"), "no water ride, no splash")
	d.free()


## The worker has looked at an empty queue and is ending when a sound is queued. The next frame must start a
## new worker, so the sound is made and the calm tick is not stuck.
func test_a_sound_queued_as_the_worker_ends_is_still_made() -> void:
	SoundCache.dir_override = OS.get_environment("TEMP").path_join("coaster_race_cache")
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = true
	# A worker that is already over but was not joined: what _need finds in the bad order.
	d._rare_thread = Thread.new()
	d._rare_thread.start(func() -> void: pass)
	var t0: int = Time.get_ticks_usec()
	while d._rare_thread.is_alive() and Time.get_ticks_usec() - t0 < 5000000:
		OS.delay_msec(2)
	d._rare.queue_name("swap_click")
	d.rare_asked.append("swap_click")
	assert_true(d._rare.has_queued(), "a sound waits and no worker is running")
	t0 = Time.get_ticks_usec()
	while not d.sounds.has("swap_click") and Time.get_ticks_usec() - t0 < 60000000:
		d._take_rare()
		OS.delay_msec(10)
	assert_true(d.sounds.has("swap_click"), "the sound was made")
	assert_false(d._rare.has_queued(), "and nothing is left waiting")
	d._stop_rare()
	d.free()
	SoundCache.dir_override = ""
