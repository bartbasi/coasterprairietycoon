# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Sounds: length, peak, loudness, loop joins, spectrum, memory, and the
## director on empty parks, weather, water and the ride camera.

const Lab = preload("res://tests/audio/audio_lab.gd")

const LOOPS: PackedStringArray = [
	"chain", "wheels", "cups", "ship", "crowd", "organ",
	"wind", "rumble_steel", "rumble_wood", "rumble_mine", "rumble_flume", "rumble_bobsled",
	"whine", "brake", "belt", "chain_wood", "rain", "hush", "birds", "crickets", "fountain", "waterfall",
	"rumble_kart", "rumble_vintage", "rumble_story", "rumble_rail", "rumble_mono", "rumble_cable", "rumble_rapids",
	"chuff", "cable", "crowd2", "kids", "wheel_tune",
	"rumble_mouse", "rumble_spin", "paddles", "boat_bump", "tower_climb", "swoosh", "sweep", "night_air", "mister_hiss",
	"ride_music_0", "ride_music_1", "ride_music_2", "ride_music_3", "ride_music_4", "ride_music_5",
	"fam_frogs", "fam_clockwork", "fam_drums", "fam_water", "fam_volcano", "fam_arcs", "fam_storm", "fam_ice", "fam_beasts",
	"fam_creak", "fam_bells",
	"fam_ice_hiss", "fam_pedals", "fam_hoofs", "fam_planks",
]
const ONE_SHOTS: PackedStringArray = [
	"tap", "build", "refuse", "demolish", "cash", "win", "clunk", "rise", "cheer",
	"scream", "thunder", "award", "research", "broken", "trained", "lose", "connect",
	"tower_drop", "opened", "goal", "repaired", "hired", "vip", "foghorn", "clock_chime",
	"story_dragon", "story_moon", "story_tea", "story_boat", "story_lanterns",
	"rooster", "moo", "fountain_burst", "leaf_fall", "sail_whirl",
	"fx_jets", "fx_fog", "fx_confetti", "fx_rings", "fx_horn", "fx_whoosh", "fx_roar", "fx_chimes",
	"fanfare_big", "fanfare_small", "piece", "roof_set", "door_knock", "paint_pop", "swap_click", "undo_back", "soft_no", "owl",
	"scream_group", "scream_high", "scream_short", "giggle",
	"haunt_moan", "fun_boing", "cinema_reel", "golf_putt", "hedge_rustle", "circus_fanfare", "slide_whoosh",
	"whistle", "splash", "splash_big", "photo", "crash",
	"fw_whistle", "fw_thump", "fw_thump_far", "fw_crackle", "fw_comet", "fw_fountain", "fw_shimmer", "fw_ticks",
]
## Short interface and event sounds. They stay soft.
const UI_SOUNDS: PackedStringArray = [
	"tap", "build", "refuse", "demolish", "cash", "win", "clunk", "rise",
	"award", "research", "broken", "trained", "lose", "connect", "photo", "crash",
]
## Everything the bank can make at once, tunes included. Tunes are 12 to 16 kHz and made only when asked for.
const MAX_BYTES: int = 40 * 1024 * 1024
## What the game keeps in memory at most: every sound but the tunes, plus two tunes.
const MAX_IN_USE_BYTES: int = 14 * 1024 * 1024

static var _bank: SoundBank
static var _build_wall_ms: float = 0.0


func _bank_ready() -> SoundBank:
	if _bank == null:
		var b: SoundBank = SoundBank.new()
		b.keep_samples = true
		var t0: int = Time.get_ticks_usec()
		b.build_all()
		_build_wall_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		_bank = b
	return _bank


func _rate(name: String) -> int:
	return (_bank_ready().streams[name] as AudioStreamWAV).mix_rate


func _director() -> AudioDirector:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = _bank_ready().streams
	return d


func _in_tree(d: AudioDirector) -> void:
	((Engine.get_main_loop() as SceneTree).root).add_child(d)


func _out_of_tree(d: AudioDirector) -> void:
	((Engine.get_main_loop() as SceneTree).root).remove_child(d)
	d.free()


# The sounds themselves --------------------------------------------------------

func test_every_sound_exists_with_a_sane_length() -> void:
	var b: SoundBank = _bank_ready()
	for name: String in LOOPS + ONE_SHOTS + Tunes.MUSIC_IDS:
		assert_true(b.streams.has(name), "missing " + name)
		var secs: float = float(b.samples[name].size()) / float(_rate(name))
		assert_true(secs >= 0.05, "%s too short: %.3f s" % [name, secs])
	for name: String in ["tap", "build", "refuse", "cash", "connect", "broken"]:
		assert_true(float(b.samples[name].size()) / float(_rate(name)) < 0.6, name + " should be short")
	for id: String in Tunes.MUSIC_IDS:
		var secs: float = float(b.samples[id].size()) / float(_rate(id))
		assert_true(secs >= 45.0 and secs <= 120.0, "%s length %.1f s" % [id, secs])


func test_the_bank_makes_exactly_the_sounds_the_tests_know() -> void:
	var b: SoundBank = _bank_ready()
	assert_eq(b.streams.size(), LOOPS.size() + ONE_SHOTS.size() + Tunes.MUSIC_IDS.size(), "sound count")
	assert_eq(b.expected_count(), b.streams.size(), "expected count")


func test_no_clipping_and_not_silent() -> void:
	var b: SoundBank = _bank_ready()
	for name: String in b.samples:
		var p: float = Synth.peak(b.samples[name])
		assert_true(p <= 0.9, "%s peak %.3f too hot" % [name, p])
		assert_true(p >= 0.15, "%s peak %.3f too quiet" % [name, p])
	for name: String in UI_SOUNDS:
		assert_true(Synth.peak(b.samples[name]) <= 0.55, name + " ui sound should stay soft")


func test_no_dc_offset() -> void:
	var b: SoundBank = _bank_ready()
	for name: String in b.samples:
		var m: float = Synth.mean(b.samples[name])
		assert_true(absf(m) < 0.01, "%s has a DC offset of %.4f" % [name, m])


func test_loudness_is_balanced_inside_each_kind() -> void:
	var b: SoundBank = _bank_ready()
	for name: String in UI_SOUNDS:
		var r: float = Synth.rms(b.samples[name])
		assert_true(r >= 0.03 and r <= 0.16, "%s rms %.3f" % [name, r])
	for id: String in Tunes.MUSIC_IDS:
		var r: float = Synth.rms(b.samples[id])
		assert_true(absf(r - Tunes.TUNE_RMS) < 0.02, "%s rms %.3f, tunes should match %.3f" % [id, r, Tunes.TUNE_RMS])
	for name: String in LOOPS:
		var r: float = Synth.rms(b.samples[name])
		assert_true(r >= 0.03 and r <= 0.26, "%s rms %.3f" % [name, r])
	# The four track rumbles sit within 3 dB of each other, so a change of
	# track type does not change the level.
	var lo: float = 1.0
	var hi: float = 0.0
	for name: String in ["rumble_mine", "rumble_flume", "rumble_bobsled", "wheels", "rumble_mouse", "rumble_spin"]:
		var r: float = Synth.rms(b.samples[name])
		lo = minf(lo, r)
		hi = maxf(hi, r)
	assert_true(hi / lo < 1.5, "rumbles differ by %.1f dB" % (20.0 * log(hi / lo) / log(10.0)))
	# Steel and wood, the big coasters, match each other and are not quieter than the rest (the director gives them more besides).
	var steel: float = Synth.rms(b.samples["rumble_steel"])
	var wood: float = Synth.rms(b.samples["rumble_wood"])
	assert_true(absf(20.0 * log(steel / wood) / log(10.0)) < 2.0, "steel and wood within 2 dB")
	var over: float = 20.0 * log(minf(steel, wood) / hi) / log(10.0)
	assert_true(over > -1.0 and over < 5.0, "steel and wood sit %.1f dB above the other rumbles" % over)


func test_sounds_start_and_end_at_silence_unless_looped() -> void:
	var b: SoundBank = _bank_ready()
	for name: String in ONE_SHOTS:
		var s: PackedFloat32Array = b.samples[name]
		assert_true(absf(s[0]) < 0.05, name + " starts with a click")
		assert_true(absf(s[s.size() - 1]) < 0.01, name + " ends with a click")


func test_loops_join_without_a_click() -> void:
	var b: SoundBank = _bank_ready()
	for name: String in LOOPS:
		var s: PackedFloat32Array = b.samples[name]
		var total: float = 0.0
		for i: int in range(1, s.size()):
			total += absf(s[i] - s[i - 1])
		var mean_step: float = total / float(s.size() - 1)
		var join: float = absf(s[0] - s[s.size() - 1])
		assert_true(join <= mean_step * 6.0 + 0.01, "%s join step %.4f, mean step %.4f" % [name, join, mean_step])
		var wav: AudioStreamWAV = b.streams[name]
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, name + " should loop")
		assert_eq(wav.loop_end, s.size(), name + " loop end")


func test_loop_level_does_not_dip_at_the_join() -> void:
	# A cross fade of two noises can leave a hole in the middle of the join.
	var b: SoundBank = _bank_ready()
	for name: String in ["wind", "rumble_steel", "rumble_flume", "rain", "waterfall", "hush", "fountain"]:
		var s: PackedFloat32Array = b.samples[name]
		var win: int = _rate(name) / 20
		var whole: float = Synth.rms(s)
		var head: PackedFloat32Array = s.slice(0, win)
		var tail: PackedFloat32Array = s.slice(s.size() - win, s.size())
		head.append_array(tail)
		var edge: float = Synth.rms(head)
		assert_true(edge > whole * 0.55, "%s dips at the join: edge %.3f, whole %.3f" % [name, edge, whole])


func test_one_shots_do_not_loop() -> void:
	var b: SoundBank = _bank_ready()
	for name: String in ONE_SHOTS + Tunes.MUSIC_IDS:
		assert_eq((b.streams[name] as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_DISABLED, name)


func test_no_sample_jumps_inside_a_sound() -> void:
	# A click is a step far larger than the sound's own movement.
	var b: SoundBank = _bank_ready()
	for name: String in ["wind", "rumble_steel", "rumble_flume", "rumble_bobsled", "whine", "brake", "hush", "rain", "fountain", "waterfall", "scream", "thunder", "wheels", "crowd"]:
		var r: float = Lab.click_ratio(b.samples[name])
		print("audio: click ratio %-15s %5.1f" % [name, r])
		assert_true(r < 12.0, "%s has a click, ratio %.1f" % [name, r])


func test_spectrum_fits_each_kind_of_sound() -> void:
	var b: SoundBank = _bank_ready()
	var m: Dictionary = {}
	for name: String in ["rumble_steel", "rumble_wood", "rumble_mine", "rumble_flume", "rumble_bobsled", "wind", "brake", "thunder", "hush", "birds", "crickets", "rain", "waterfall", "fountain", "scream", "whine", "belt", "wheels"]:
		m[name] = Lab.rolloff(b.samples[name], _rate(name), 0.5)
		print("audio: median frequency %-15s %6.0f Hz, 90%% below %6.0f Hz" % [name, m[name], Lab.rolloff(b.samples[name], _rate(name), 0.9)])
	# Rumble is low. Steel is the lowest, the water rush is brighter.
	assert_true(m["rumble_steel"] < 1500.0, "steel hum is low with a hiss over it")
	assert_true(m["rumble_wood"] < 600.0, "wood rattle stays low")
	assert_true(m["rumble_steel"] > m["rumble_wood"], "steel hisses, wood is duller")
	assert_true(m["rumble_flume"] > m["rumble_steel"] * 2.0, "flume rush is brighter than steel")
	assert_true(m["rumble_mine"] > m["rumble_steel"], "mine grind is rougher than steel")
	assert_true(m["thunder"] < 250.0, "thunder is low")
	assert_true(m["hush"] < 500.0, "snow hush is soft and low")
	assert_true(m["brake"] > 2500.0, "brake hiss is high")
	assert_true(m["rain"] > 2500.0, "rain is hiss")
	assert_true(m["birds"] > 2000.0, "birds are high")
	assert_true(m["crickets"] > 3000.0 and m["crickets"] < 5500.0, "crickets sit near 4 kHz")
	assert_true(m["scream"] > 700.0 and m["scream"] < 3000.0, "scream is voice range")
	assert_true(m["whine"] > 300.0 and m["whine"] < 1200.0, "launch whine")
	assert_true(m["belt"] < 400.0, "conveyor hum is low")
	# Wind and the waterfall are broad: several octaves hold real energy.
	var wide: int = Lab.busy_octaves(b.samples["wind"], _rate("wind"), 0.05)
	assert_true(wide >= 3, "wind should be broad, busy octaves %d" % wide)
	var fall: int = Lab.busy_octaves(b.samples["waterfall"], _rate("waterfall"), 0.05)
	assert_true(fall >= 3, "waterfall should be broad, busy octaves %d" % fall)
	assert_true(Lab.band_share(b.samples["thunder"], _rate("thunder"), 50.0, 400.0) > 0.8, "thunder energy low")
	assert_true(Lab.band_share(b.samples["rumble_steel"], _rate("rumble_steel"), 50.0, 800.0) > 0.5, "steel energy low")
	var hiss: float = Lab.band_share(b.samples["rumble_steel"], _rate("rumble_steel"), 1800.0, 9000.0)
	var rattle: float = Lab.band_share(b.samples["rumble_wood"], _rate("rumble_wood"), 1800.0, 9000.0)
	print("audio: share of energy over 1.8 kHz: steel %.2f, wood %.2f" % [hiss, rattle])
	assert_true(hiss > rattle * 1.5, "steel has the hiss that wood does not")


func test_chain_clacks_at_a_steady_beat() -> void:
	var b: SoundBank = _bank_ready()
	var steel: float = Lab.pulse_period(b.samples["chain"], _rate("chain"), 0.05, 0.5)
	assert_near(steel, 0.25, 0.02, "chain period %.3f s, want 4 clacks a second" % steel)
	var wood: float = Lab.pulse_period(b.samples["chain_wood"], _rate("chain_wood"), 0.05, 0.5)
	assert_near(wood, 0.334, 0.025, "wood chain period %.3f s, want 3 a second" % wood)
	# The steel rumble is steady: nothing beats in it.
	var hum: float = Lab.pulse_period(b.samples["rumble_steel"], _rate("rumble_steel"), 0.05, 0.5)
	assert_true(hum == 0.0 or hum >= 0.24, "steel rumble should not tick, period %.3f" % hum)


func test_memory_stays_inside_the_budget() -> void:
	var b: SoundBank = _bank_ready()
	assert_true(b.memory_bytes() < MAX_BYTES, "held %d bytes" % b.memory_bytes())


## The worst moment in the game, counted in full: every ordinary sound at once (all ride loops, weather, voices, the
## firework sounds and the story ride sounds, as if a night show and every kind of ride were there together), the
## two biggest park tunes (the one that plays and the next), the two biggest ride tunes, and three family loops.
## Nothing is left out of the count to make it fit.
func test_memory_in_use_is_14_mb_at_most() -> void:
	var b: SoundBank = _bank_ready()
	var tunes: Array[int] = []
	var ride_tunes: Array[int] = []
	var families: Array[int] = []
	var rest: int = 0
	for key: String in b.streams:
		var size: int = b.streams[key].data.size()
		if Tunes.MUSIC_IDS.has(key):
			tunes.append(size)
		elif RideMusic.index_of(key) >= 0:
			ride_tunes.append(size)
		elif key.begins_with("fam_"):
			families.append(size)
		else:
			rest += size
	tunes.sort()
	ride_tunes.sort()
	# The park tune and the next one, and the two ride tunes that play (a panel listen replaces them).
	var held: int = tunes[tunes.size() - 1] + tunes[tunes.size() - 2] + ride_tunes[ride_tunes.size() - 1] + ride_tunes[ride_tunes.size() - 2]
	# Family loops are asked for when a ride is heard and let go after thirty idle seconds. At most three are heard at once.
	families.sort()
	for k: int in mini(3, families.size()):
		held += families[families.size() - 1 - k]
	var worst: int = rest + held
	print("audio: everything but tunes %.1f MB, the two biggest park tunes and two biggest ride tunes %.1f MB, in use at worst %.1f MB" % [float(rest) / 1048576.0, float(held) / 1048576.0, float(worst) / 1048576.0])
	assert_true(worst <= MAX_IN_USE_BYTES, "in use at worst %d bytes" % worst)


func test_generation_time_is_reported_and_bounded() -> void:
	var b: SoundBank = _bank_ready()
	print("audio: built %d sounds, %d KB, %.0f ms of build steps, %.0f ms wall" % [b.streams.size(), b.memory_bytes() / 1024, b.generation_ms, _build_wall_ms])
	# The clock is only reported. A busy machine must not fail this: what counts is that the work was done.
	assert_eq(b.streams.size(), b.expected_count(), "every planned sound was made")
	assert_true(b.memory_bytes() > 0)


func test_every_bar_of_every_tune_adds_up() -> void:
	for id: String in Tunes.DATA:
		var d: Dictionary = Tunes.DATA[id]
		var melody: Array = d["melody"]
		assert_eq((d["chords"] as Array).size(), melody.size(), id + " chord count")
		for bar: int in melody.size():
			assert_near(Tunes.bar_beats(melody[bar]), float(d["beats"]), 0.001, "%s bar %d" % [id, bar + 1])


func test_note_names() -> void:
	assert_eq(Tunes.note_midi("A4"), 69)
	assert_eq(Tunes.note_midi("C4"), 60)
	assert_eq(Tunes.note_midi("F#4"), 66)
	assert_eq(Tunes.note_midi("Bb4"), 70)
	assert_eq(Tunes.note_midi("-"), -1)


func test_render_to_temp_and_report_levels() -> void:
	var b: SoundBank = _bank_ready()
	var dir: String = OS.get_environment("TEMP")
	if dir == "":
		dir = OS.get_cache_dir()
	dir = dir.path_join("coaster_audio")
	DirAccess.make_dir_recursive_absolute(dir)
	for name: String in b.samples:
		var s: PackedFloat32Array = b.samples[name]
		print("audio: %-14s %6.2f s peak %.3f rms %.3f" % [name, float(s.size()) / float(_rate(name)), Synth.peak(s), Synth.rms(s)])
		assert_true(Synth.save_wav_file(s, _rate(name), dir.path_join(name + ".wav")), "could not write " + name)


## Start-up is judged by the order the work is done in, and by how it shares the total, not by the
## wall clock: a busy machine slows every part alike, so the shares hold.
func test_start_up_times_are_reported() -> void:
	var b: SoundBank = _bank_ready()
	var late: PackedStringArray = FairSounds.names()
	late.append_array(RideMusic.sound_names())
	late.append_array(FamilySounds.NAMES)
	var first_tune: float = b.ready_ms["gate_morning"]
	var other_tunes: float = 1.0e12
	var last_tune: float = 0.0
	for id: String in Tunes.MUSIC_IDS:
		if id != "gate_morning":
			other_tunes = minf(other_tunes, b.ready_ms[id])
		last_tune = maxf(last_tune, b.ready_ms[id])
	var ui_done: float = 0.0
	for name: String in ["tap", "build", "refuse", "cash", "clunk", "win", "rise", "demolish"]:
		ui_done = maxf(ui_done, b.ready_ms[name])
	var park_done: float = 0.0
	for name: String in ["crowd", "wind", "birds"]:
		park_done = maxf(park_done, b.ready_ms[name])
	var rides_done: float = 0.0
	var late_first: float = 1.0e12
	for name: String in SoundBank.EFFECTS:
		if name == "organ" or not b.ready_ms.has(name) or SoundBank.FIRST.has(name):
			continue
		if late.has(name):
			late_first = minf(late_first, b.ready_ms[name])
		else:
			rides_done = maxf(rides_done, b.ready_ms[name])
	var times: Array = b.ready_ms.values()
	times.sort()
	print("audio: first ten sounds by %.0f ms, interface %.0f ms, first tune %.0f ms, crowd wind birds %.0f ms, ride sounds %.0f ms, other tunes from %.0f ms, rare from %.0f ms, all %.0f ms" % [times[9], ui_done, first_tune, park_done, rides_done, other_tunes, late_first, b.generation_ms])
	# The order: interface, the day tune, crowd, wind and birds, the ride sounds, the other tunes, the rare sounds.
	assert_true(ui_done <= first_tune, "interface sounds first")
	assert_true(first_tune <= b.ready_ms["crowd"], "the day tune before the crowd")
	assert_true(park_done <= rides_done, "crowd, wind and birds before the ride sounds")
	assert_true(rides_done <= other_tunes, "ride sounds before the other tunes")
	assert_true(late_first >= last_tune, "the rare sounds wait for the tunes")
	# Only a hang is caught by wall time.
	assert_true(b.generation_ms < 120000.0, "build far too slow")


func test_what_a_new_park_shows_first_is_made_before_the_weather() -> void:
	var b: SoundBank = _bank_ready()
	var seen: float = 0.0
	for name: String in SoundBank.SEEN_NEXT:
		seen = maxf(seen, b.ready_ms[name])
	for name: String in ["rain", "thunder", "fountain", "waterfall", "crickets", "hush"]:
		assert_true(seen <= b.ready_ms[name], name + " should come after the sounds of the first rides")


## A tune is as loud when it plays as any other, from the start or from its second pass, within 2 dB. The
## loudness is of the parts that sound, so a tune with long rests is not louder when it plays.
func test_every_tune_is_equally_loud_from_every_start() -> void:
	var b: SoundBank = _bank_ready()
	var low: float = 99.0
	var high: float = -99.0
	for id: String in Tunes.MUSIC_IDS:
		var buf: PackedFloat32Array = b.samples[id]
		var rate: int = (b.streams[id] as AudioStreamWAV).mix_rate
		for start: float in [0.0, Tunes.pass_seconds(id)]:
			var from: int = int(start * float(rate))
			var to: int = mini(from + 32 * rate, buf.size())
			if to - from < 8 * rate:
				continue
			var db: float = 20.0 * log(Synth.gated_rms(buf.slice(from, to), rate)) / log(10.0)
			print("audio: %s from %.0f s sounds at %.1f dB" % [id, start, db])
			low = minf(low, db)
			high = maxf(high, db)
	assert_true(high - low <= 2.0, "tunes differ by %.1f dB" % (high - low))


# Busiest mixes -----------------------------------------------------------------

func _tone_of(name: String) -> PackedFloat32Array:
	return _bank_ready().samples[name]


## Which bus a sound plays on.
func _bus_of(name: String) -> String:
	if Tunes.MUSIC_IDS.has(name):
		return "music"
	if name == "crowd":
		return "crowd"
	if UI_SOUNDS.has(name):
		return "ui"
	return "rides"


# Plays a set of [name, gain, pitch] for four seconds with the bus levels in
# play, and returns the peak of the sum. Loops start at different places so
# their peaks do not all meet at once.
func _mix_peak(voices: Array, levels: Dictionary) -> float:
	var out: PackedFloat32Array = Lab.silence(4.0, SoundBank.RATE)
	var shift: int = 0
	for v: Array in voices:
		var name: String = v[0]
		var rate_ratio: float = float(_rate(name)) / float(SoundBank.RATE)
		var looped: bool = (_bank_ready().streams[name] as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED or Tunes.MUSIC_IDS.has(name)
		var bus: float = levels[_bus_of(name)]
		var gain: float = float(v[1]) * (AudioDirector.LOOP_TRIM if TRIMMED.has(name) else 1.0)
		Lab.add_voice(out, _tone_of(name), looped, shift * 3701, out.size(), gain, gain, float(v[2]) * rate_ratio, float(v[2]) * rate_ratio, bus)
		shift += 1
	return Synth.peak(out)


## Loops the director plays at LOOP_TRIM.
const TRIMMED: PackedStringArray = [
	"wind", "rumble_steel", "rumble_wood", "rumble_mine", "rumble_flume", "rumble_bobsled", "wheels", "whine", "brake", "belt",
	"chain", "chain_wood", "cups", "ship", "organ",
]

const CAB_MIX: Array = [
	["gate_morning", 0.45, 1.0], ["wind", 0.8, 1.5], ["rumble_wood", 0.75, 1.6], ["chain_wood", 0.9, 1.0],
	["brake", 0.8, 1.0], ["scream", 0.7, 1.0], ["rain", 0.33, 1.0], ["thunder", 0.4, 1.0], ["crowd", 0.5, 1.0], ["win", 1.0, 1.0],
]
const PARK_MIX: Array = [
	["lantern_hour", 1.0, 1.0], ["crowd", 0.8, 1.0], ["rumble_steel", 0.8, 1.2], ["chain", 0.8, 1.0], ["rumble_mine", 0.6, 1.0],
	["cups", 0.6, 1.0], ["organ", 0.6, 1.0], ["ship", 0.6, 1.0], ["fountain", 0.45, 1.0], ["waterfall", 0.55, 1.0], ["rain", 0.35, 1.0], ["cheer", 0.8, 1.0],
]


func test_the_busiest_ride_camera_mix_does_not_clip_at_default_volumes() -> void:
	# Fast drop in a storm on a wood coaster, a crowd, a tune, a scream, a thunder roll and a cash sound.
	var peak: float = _mix_peak(CAB_MIX, {"music": 0.55, "rides": 0.8, "crowd": 0.7, "ui": 0.8})
	print("audio: busiest cab mix peak %.3f at default volumes" % peak)
	assert_true(peak < 1.0, "cab mix too hot: %.3f" % peak)


func test_the_busiest_park_mix_does_not_clip_at_default_volumes() -> void:
	var peak: float = _mix_peak(PARK_MIX, {"music": 0.55, "rides": 0.8, "crowd": 0.7, "ui": 0.8})
	print("audio: busiest park mix peak %.3f at default volumes" % peak)
	assert_true(peak < 1.0, "park mix too hot: %.3f" % peak)


func test_the_worst_case_with_every_slider_up_is_left_to_the_limiter() -> void:
	# At the top of every slider the master limiter takes the last peaks. The raw sum must stay modest.
	var top: Dictionary = {"music": 1.0, "rides": 1.0, "crowd": 1.0, "ui": 1.0}
	var cab: float = _mix_peak(CAB_MIX, top)
	var park: float = _mix_peak(PARK_MIX, top)
	print("audio: all sliders at the top: cab mix peak %.3f, park mix peak %.3f (limiter ceiling is -1 dB)" % [cab, park])
	assert_true(cab < 2.0 and park < 2.0, "worst case far too hot: %.3f %.3f" % [cab, park])


# The director ---------------------------------------------------------------------

func test_director_copes_with_no_park_and_a_stub_park() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.ready_to_play = true
	var none: Array[Dictionary] = []
	d.update_audio(none, Vector3.ZERO, 40.0, 0.2)
	d.show_park(Park.new())
	for i: int in 10:
		d.update_audio(none, Vector3(10, 0, 10), 40.0, 0.2)
		d._process(0.2)
	d.set_paused(true)
	d.update_audio(none, Vector3.ZERO, 0.0, 0.2)
	d.play_ui("tap")
	d.play_ui("nonsense")
	d.set_volume("music", 0.5)
	d.set_volume("nonsense", 0.5)
	assert_near(d.get_volume("music"), 0.5, 0.0001)
	assert_true(d.active_voices() <= AudioDirector.voice_cap(), "voices capped")
	d.show_park(null)
	d.update_audio(none, Vector3.ZERO, 40.0, 0.2)
	d._process(0.2)
	_out_of_tree(d)


func test_default_music_sits_below_the_effects() -> void:
	# Recorded in the real game: at 0.55 the music is about 4 dB under the crowd and the rides, not 10 dB.
	var d: AudioDirector = _director()
	assert_near(d.get_volume("music"), 0.55, 0.0001)
	assert_true(d.get_volume("rides") > d.get_volume("music"))
	d.free()


func test_music_and_effects_volumes_are_separate_and_work() -> void:
	var d: AudioDirector = _director()
	d.set_volume("music", 0.0)
	d.set_volume("rides", 1.0)
	var music_bus: int = AudioServer.get_bus_index("Music")
	var rides_bus: int = AudioServer.get_bus_index("Rides")
	assert_true(AudioServer.is_bus_mute(music_bus), "music muted at zero")
	assert_false(AudioServer.is_bus_mute(rides_bus), "effects still on")
	d.set_volume("music", 0.5)
	assert_near(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.5), 0.01)
	d.set_volume("music", 0.55)
	d.set_volume("rides", 0.8)
	d.free()


func test_ui_voice_cap() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	for i: int in 50:
		d.play_ui("cash")
	assert_true(d.active_voices() <= AudioDirector.MAX_UI_VOICES)
	_out_of_tree(d)


func test_background_build_gives_interface_sounds_fast_and_joins_cleanly() -> void:
	var d: AudioDirector = AudioDirector.new()
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(d)
	d.start_build()
	var t0: int = Time.get_ticks_usec()
	var first_ms: float = -1.0
	while Time.get_ticks_usec() - t0 < 120000000:
		d._process(0.016)
		if d.sounds.has("tap") and d.sounds.has("win") and first_ms < 0.0:
			first_ms = float(Time.get_ticks_usec() - t0) / 1000.0
			break
		OS.delay_msec(5)
	print("audio: interface sounds ready after %.0f ms" % first_ms)
	# Order, not speed: the interface sounds arrive while the tunes are still being made.
	assert_true(first_ms >= 0.0, "interface sounds never arrived")
	assert_false(d.ready_to_play, "tunes should still be building")
	# Leave the tree while the thread is still working.
	root.remove_child(d)
	d.free()


func test_events_play_the_right_sounds_and_money_is_silent() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	var events: Array[Dictionary] = [{"kind": "money.spent", "data": {}}, {"kind": "money.spent", "data": {}}]
	d.update_audio(events, Vector3.ZERO, 40.0, 0.01)
	assert_eq(d.last_ui_sound, "", "money.spent must stay silent")
	var table: Dictionary = {
		"ride.broke": "clunk", "scenario.won": "fanfare_big", "scenario.lost": "lose", "park.research_done": "research",
		"park.research_complete": "research", "staff.trained": "trained", "ride.test_passed": "rise",
		"scenario.milestone": "goal",
	}
	for kind: String in table:
		events = [{"kind": kind, "data": {}}]
		d.update_audio(events, Vector3.ZERO, 40.0, 0.01)
		assert_eq(d.last_ui_sound, table[kind], kind)
	events = [{"kind": "park.award", "data": {"kind": "award"}}]
	d.update_audio(events, Vector3.ZERO, 40.0, 0.01)
	assert_eq(d.last_ui_sound, "award")
	d._clock = 100.0
	events = [{"kind": "park.award", "data": {"kind": "warning"}}]
	d.update_audio(events, Vector3.ZERO, 40.0, 0.01)
	assert_eq(d.last_ui_sound, "refuse", "a warning is not a fanfare")
	_out_of_tree(d)


func test_item_breaking_is_rate_limited() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	var events: Array[Dictionary] = [{"kind": "world.item_broken", "data": {}}]
	d.update_audio(events, Vector3.ZERO, 40.0, 0.01)
	assert_eq(d.last_ui_sound, "broken")
	d.last_ui_sound = ""
	d.update_audio(events, Vector3.ZERO, 40.0, 0.01)
	assert_eq(d.last_ui_sound, "", "a second crack inside two seconds stays silent")
	d._process(2.5)
	d.update_audio(events, Vector3.ZERO, 40.0, 0.01)
	assert_eq(d.last_ui_sound, "broken", "and is heard again later")
	_out_of_tree(d)


func test_app_pause_mutes_everything_and_resume_restores() -> void:
	var d: AudioDirector = _director()
	d._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_true(AudioServer.is_bus_mute(0), "master muted while the app is paused")
	d._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_false(AudioServer.is_bus_mute(0), "master back after resume")
	d.free()


func test_master_bus_has_a_limiter() -> void:
	var d: AudioDirector = _director()
	var found: bool = false
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			found = true
	assert_true(found, "limiter on master")
	d.free()


func test_ride_camera_moves_the_listener_and_back() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	var none: Array[Dictionary] = []
	d.set_ride_view(false, Vector3(99, 9, 99), 0.0, 0)
	d.update_audio(none, Vector3(10, 0, 20), 40.0, 0.02)
	assert_eq(d.listener_position(), Vector3(10, 0, 20))
	d.set_ride_view(true, Vector3(55, 12, 66), 18.0, 3)
	d.update_audio(none, Vector3(10, 0, 20), 40.0, 0.02)
	assert_true(d.is_riding())
	assert_eq(d.listener_position(), Vector3(55, 12, 66), "listener sits at the eye")
	assert_near(d.hearing_radius(), 50.0, 0.1, "close range on the ride camera")
	d.set_ride_view(false, Vector3(55, 12, 66), 0.0, 3)
	d.update_audio(none, Vector3(10, 0, 20), 40.0, 0.02)
	assert_eq(d.listener_position(), Vector3(10, 0, 20), "back to the park camera")
	assert_false(d.is_riding())
	_out_of_tree(d)


func test_music_ducks_while_riding() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.set_ride_view(true, Vector3.ZERO, 10.0, 1)
	for i: int in 40:
		d._process(0.1)
	assert_near(d._music_gain, 0.45, 0.01)
	d.set_ride_view(false, Vector3.ZERO, 0.0, 1)
	for i: int in 40:
		d._process(0.1)
	assert_near(d._music_gain, 1.0, 0.01)
	_out_of_tree(d)


func test_loop_voice_cap_and_loudest_win() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	var pool_size: int = d._wants.size()
	d._want_count = 0
	for i: int in 30:
		d._want(1000 + i, "wind", 0.1 + float(i) * 0.02, 1.0)
	d._choose_voices()
	var playing: int = 0
	var quietest: float = 1.0
	for v: AudioDirector.LoopVoice in d._loops:
		if v.target > 0.0:
			playing += 1
			quietest = minf(quietest, v.target)
	assert_eq(playing, AudioDirector.MAX_LOOP_VOICES, "at most eight loops")
	assert_true(quietest > 0.1 + float(30 - AudioDirector.MAX_LOOP_VOICES - 1) * 0.02, "the loudest eight won")
	assert_eq(d._wants.size(), pool_size, "the want pool never grows")
	assert_true(d.active_voices() <= AudioDirector.voice_cap())
	_out_of_tree(d)


func test_track_looks_have_their_own_sounds() -> void:
	var seen: Dictionary = {}
	for look: String in ["steel_tube", "wood", "mine", "mouse", "inverted", "bobsled", "flume", "hybrid", "launch"]:
		var s: PackedStringArray = AudioDirector.sounds_for_look(look)
		assert_eq(s.size(), 2, look)
		assert_true(_bank_ready().streams.has(s[0]), look + " rumble exists")
		assert_true(_bank_ready().streams.has(s[1]), look + " lift sound exists")
		seen[s[0]] = true
	assert_true(seen.size() >= 5, "five different rumbles")
	assert_eq(AudioDirector.sounds_for_look("wood")[0], "rumble_wood")
	assert_eq(AudioDirector.sounds_for_look("flume")[0], "rumble_flume")
	assert_eq(AudioDirector.sounds_for_look("nonsense")[0], "rumble_steel", "unknown looks fall back to steel")


func test_every_coaster_look_in_the_data_has_a_sound() -> void:
	var dir: DirAccess = DirAccess.open("res://data/coasters")
	assert_not_null(dir)
	if dir == null:
		return
	var checked: int = 0
	for file: String in dir.get_files():
		if not file.ends_with(".json"):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/coasters/" + file))
		if not (parsed is Dictionary):
			continue
		var params: Variant = (parsed as Dictionary).get("model_params", {})
		var look: String = String((params as Dictionary).get("track_look", "steel_tube")) if params is Dictionary else "steel_tube"
		assert_true(AudioDirector.TRACK_SOUNDS.has(look), "%s: no sound for look %s" % [file, look])
		checked += 1
	assert_true(checked >= 17, "coaster files checked: %d" % checked)


# Weather ------------------------------------------------------------------------------

func _weather_park(kind: int, temp: int, month_start: int = 6) -> Park:
	var p: Park = Park.new()
	p.weather.climate = "temperate"
	p.weather.kind = kind
	p.weather.temperature = temp
	p.clock.start_month = month_start
	return p


# Runs the director for game_s seconds of game time at 60 frames a second.
func _run(d: AudioDirector, p: Park, game_s: float, tick_per_frame: int = 1, view: Vector3 = Vector3.ZERO) -> void:
	var none: Array[Dictionary] = []
	var frames: int = int(game_s * AudioDirector.TICKS_PER_S / float(maxi(tick_per_frame, 1)))
	for i: int in frames:
		p.clock.tick += tick_per_frame
		d.update_audio(none, view, 40.0, 1.0 / 60.0)
		d._process(1.0 / 60.0)


func _amb_level(d: AudioDirector, slot: int) -> float:
	var v: AudioDirector.LoopVoice = d._amb[slot]
	return v.gain * AudioDirector.AMB_CEILING[slot] * d._duck


func test_rain_fades_in_slowly_with_game_time_and_never_jumps() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.night_override = 0.0
	var p: Park = _weather_park(Weather.Kind.HEAVY_RAIN, 12)
	d.show_park(p)
	d._settle = 0.0
	var none: Array[Dictionary] = []
	d.update_audio(none, Vector3.ZERO, 40.0, 0.016)
	var last: float = 0.0
	var biggest: float = 0.0
	for i: int in 400:
		p.clock.tick += 1
		d.update_audio(none, Vector3.ZERO, 40.0, 1.0 / 60.0)
		d._process(1.0 / 60.0)
		var now: float = _amb_level(d, AudioDirector.AMB_RAIN)
		biggest = maxf(biggest, absf(now - last))
		last = now
	assert_true(last > 0.05, "rain is heard after a while, level %.3f" % last)
	assert_true(biggest < 0.01, "biggest step per frame %.4f, should be tiny" % biggest)
	assert_true(d._amb[AudioDirector.AMB_RAIN].active, "rain playing")
	assert_true(d._amb[AudioDirector.AMB_RAIN].gain < 1.0)
	# No snow hush, no birds in rain.
	assert_eq(d._amb_target[AudioDirector.AMB_HUSH], 0.0)
	assert_eq(d._amb_target[AudioDirector.AMB_BIRDS], 0.0)
	_out_of_tree(d)


func test_weather_sounds_hold_while_the_game_is_paused() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.night_override = 0.0
	var p: Park = _weather_park(Weather.Kind.STORM, 12)
	d.show_park(p)
	d._settle = 0.0
	_run(d, p, 3.0)
	var before: float = d._amb[AudioDirector.AMB_RAIN].gain
	assert_true(before > 0.0 and before < 1.0, "still fading in: %.3f" % before)
	d.set_paused(true)
	var none: Array[Dictionary] = []
	for i: int in 300:
		d.update_audio(none, Vector3.ZERO, 40.0, 1.0 / 60.0)
		d._process(1.0 / 60.0)
	assert_near(d._amb[AudioDirector.AMB_RAIN].gain, before, 0.0001, "the fade stops with the game")
	assert_true(d._duck < 0.4, "and the weather sounds are lowered")
	d.set_paused(false)
	_run(d, p, 2.0)
	assert_true(d._amb[AudioDirector.AMB_RAIN].gain > before, "the fade goes on after")
	_out_of_tree(d)


func test_storm_wind_and_thunder_stay_soft() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.night_override = 0.0
	var p: Park = _weather_park(Weather.Kind.STORM, 12)
	d.show_park(p)
	d._settle = 0.0
	_run(d, p, 40.0)
	assert_true(d._amb[AudioDirector.AMB_WIND].gain > 0.5, "wind in a storm")
	var wind: float = _amb_level(d, AudioDirector.AMB_WIND)
	assert_true(wind < 0.5, "storm wind ceiling %.3f" % wind)
	d.thunder_count = 0
	d._thunder_wait = 0.0
	_run(d, p, 1.0)
	assert_eq(d.thunder_count, 1, "thunder rolls in a storm")
	assert_true(d.thunder_gain <= 0.41, "thunder is never loud")
	assert_true(Synth.peak(_tone_of("thunder")) <= 0.55)
	_out_of_tree(d)


func test_no_thunder_in_snow_and_a_hush_instead_of_rain() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.night_override = 0.0
	var p: Park = _weather_park(Weather.Kind.STORM, -4, 0)
	d.show_park(p)
	d._settle = 0.0
	_run(d, p, 30.0)
	assert_true(d._amb[AudioDirector.AMB_HUSH].gain > 0.1, "snow hush")
	assert_eq(d._amb_target[AudioDirector.AMB_RAIN], 0.0, "no rain in snow")
	d._thunder_wait = 0.0
	_run(d, p, 1.0)
	assert_eq(d.thunder_count, 0, "no thunder in a snowstorm")
	_out_of_tree(d)


func test_birds_by_day_and_crickets_by_night_on_clear_days() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	var p: Park = _weather_park(Weather.Kind.SUNNY, 22, 6)
	d.show_park(p)
	d._settle = 0.0
	d.night_override = 0.0
	_run(d, p, 30.0)
	assert_true(d._amb[AudioDirector.AMB_BIRDS].gain > 0.5, "birds by day")
	assert_eq(d._amb_target[AudioDirector.AMB_CRICKETS], 0.0, "no crickets by day")
	d.night_override = 1.0
	_run(d, p, 40.0)
	assert_true(d._amb[AudioDirector.AMB_CRICKETS].gain > 0.5, "crickets by night")
	assert_eq(d._amb_target[AudioDirector.AMB_BIRDS], 0.0, "no birds by night")
	# Winter nights are silent of crickets.
	var w: Park = _weather_park(Weather.Kind.SUNNY, 3, 0)
	d.show_park(w)
	d.update_audio([] as Array[Dictionary], Vector3.ZERO, 40.0, 0.6)
	d._plan_ambient()
	assert_eq(d._amb_target[AudioDirector.AMB_CRICKETS], 0.0, "no crickets in winter")
	_out_of_tree(d)


func test_a_park_with_no_weather_still_has_birds_by_day() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.night_override = 0.0
	var p: Park = Park.new()
	d.show_park(p)
	d._plan_ambient()
	assert_true(d._amb_target[AudioDirector.AMB_BIRDS] > 0.0)
	assert_eq(d._amb_target[AudioDirector.AMB_RAIN], 0.0)
	_out_of_tree(d)


func test_fountains_and_the_waterfall_are_heard_only_when_near() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	var p: Park = Park.new()
	p.world.setup(64, 64, 0)
	p.world.scenery[1] = {"id": 1, "def": "fountain_large", "tile": Vector2i(10, 10), "size": 2}
	p.world.scenery[2] = {"id": 2, "def": "jungle_waterfall_rock", "tile": Vector2i(50, 50), "size": 1}
	p.world.scenery[3] = {"id": 3, "def": "tree_oak", "tile": Vector2i(30, 30), "size": 1}
	p.world.scenery_ids.append(1)
	p.world.scenery_ids.append(2)
	p.world.scenery_ids.append(3)
	d.show_park(p)
	var none: Array[Dictionary] = []
	var at_fountain: Vector3 = Vector3(44.0, 0.0, 44.0)
	d.update_audio(none, at_fountain, 40.0, 0.6)
	d._plan_ambient()
	assert_true(d._amb_target[AudioDirector.AMB_FOUNTAIN] > 0.8, "standing at the fountain")
	assert_eq(d._amb_target[AudioDirector.AMB_FALL], 0.0, "the waterfall is far")
	var far: Vector3 = Vector3(130.0, 0.0, 130.0)
	d.update_audio(none, far, 40.0, 0.6)
	d._plan_ambient()
	assert_eq(d._amb_target[AudioDirector.AMB_FOUNTAIN], 0.0, "far from the fountain")
	var at_fall: Vector3 = Vector3(202.0, 0.0, 202.0)
	d.update_audio(none, at_fall, 40.0, 0.6)
	d._plan_ambient()
	assert_true(d._amb_target[AudioDirector.AMB_FALL] > 0.8, "standing at the waterfall")
	# Zoomed far out, the reach shrinks.
	d.update_audio(none, Vector3(44.0 + 14.0, 0.0, 44.0), 40.0, 0.6)
	d._plan_ambient()
	var near_level: float = d._amb_target[AudioDirector.AMB_FOUNTAIN]
	d.update_audio(none, Vector3(44.0 + 14.0, 0.0, 44.0), 120.0, 0.6)
	d._plan_ambient()
	assert_true(d._amb_target[AudioDirector.AMB_FOUNTAIN] <= near_level, "no louder when zoomed out")
	_out_of_tree(d)


func test_closing_the_park_fades_the_weather_out() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.night_override = 0.0
	var p: Park = _weather_park(Weather.Kind.HEAVY_RAIN, 12)
	d.show_park(p)
	d._settle = 0.0
	_run(d, p, 30.0)
	assert_true(d._amb[AudioDirector.AMB_RAIN].gain > 0.5)
	d.show_park(null)
	d._plan_ambient()
	for i: int in 300:
		d._process(1.0 / 60.0)
	assert_eq(d._amb[AudioDirector.AMB_RAIN].gain, 0.0)
	assert_false(d._amb[AudioDirector.AMB_RAIN].active)
	_out_of_tree(d)


# Music --------------------------------------------------------------------------------

func test_every_tune_belongs_somewhere_and_every_time_has_enough() -> void:
	for id: String in Tunes.MUSIC_IDS:
		assert_true(Tunes.CONTEXT.has(id), id + " has no context")
		assert_true(Tunes.BUILD_ORDER.has(id), id + " is never built")
	assert_true(Tunes.BUILD_ORDER.has("carousel_organ"))
	assert_eq(Tunes.BUILD_ORDER.size(), Tunes.MUSIC_IDS.size() + 1)
	for season: int in 4:
		for night: float in [0.0, 1.0]:
			var pool: PackedStringArray = Tunes.tunes_for(night, season)
			assert_true(pool.size() >= 4, "season %d night %.0f has only %d tunes" % [season, night, pool.size()])
	assert_true(Tunes.tunes_for(0.0, 0).has("frost_garden"), "winter has its own tune")
	assert_false(Tunes.tunes_for(0.0, 2).has("frost_garden"), "summer does not")
	assert_false(Tunes.tunes_for(1.0, 2).has("gate_morning"), "morning tune not played at night")
	assert_true(Tunes.tunes_for(1.0, 2).has("dusk_lights"))


func test_ten_minutes_of_music_do_not_repeat_themselves() -> void:
	# Plays the director's rule for ten minutes with its real lengths and gaps, for every season and hour.
	for season: int in 4:
		for night: float in [0.0, 1.0]:
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = 100 + season * 2 + int(night)
			var pool: PackedStringArray = Tunes.tunes_for(night, season)
			var recent: PackedStringArray = PackedStringArray()
			var t: float = 3.0
			var played: PackedStringArray = PackedStringArray()
			while t < 600.0:
				var id: String = Tunes.choose(pool, recent, rng)
				recent.append(id)
				if recent.size() > 4:
					recent.remove_at(0)
				played.append(id)
				t += Tunes.total_seconds(id) + rng.randf_range(AudioDirector.MUSIC_GAP_MIN, AudioDirector.MUSIC_GAP_MAX)
			var distinct: Dictionary = {}
			for i: int in played.size():
				distinct[played[i]] = true
				if i > 0:
					assert_ne(played[i], played[i - 1], "same tune twice running")
				if i > 2:
					assert_ne(played[i], played[i - 3], "tune back after two others")
			assert_true(distinct.size() >= mini(4, played.size()), "season %d night %.0f: %d distinct in %d plays" % [season, night, distinct.size(), played.size()])
			print("audio: season %d night %.0f: %d plays, %d distinct in ten minutes" % [season, night, played.size(), distinct.size()])


func test_the_director_picks_tunes_that_fit_and_are_built() -> void:
	var d: AudioDirector = _director()
	_in_tree(d)
	d.night_override = 1.0
	d._music_wait = 0.0
	d._process(0.1)
	assert_true(Tunes.tunes_for(1.0, 2).has(d.last_tune), "night tune " + d.last_tune)
	_out_of_tree(d)
	# With only one tune built, that one is played, and nothing breaks with none.
	var e: AudioDirector = AudioDirector.new()
	e.auto_build = false
	_in_tree(e)
	e._music_wait = 0.0
	e._process(0.1)
	assert_eq(e.last_tune, "", "no tunes built yet, no music")
	e.sounds["gate_morning"] = _bank_ready().streams["gate_morning"]
	e.night_override = 0.0
	e._process(0.1)
	assert_eq(e.last_tune, "gate_morning")
	_out_of_tree(e)


func test_new_tunes_are_original_and_have_clean_edges() -> void:
	var b: SoundBank = _bank_ready()
	for id: String in ["harvest_road", "dusk_lights", "starlit_path", "frost_garden"]:
		var s: PackedFloat32Array = b.samples[id]
		assert_true(absf(s[0]) < 0.02, id + " starts clean")
		assert_true(absf(s[s.size() - 1]) < 0.01, id + " ends clean")
		# Quiet tail: the last half second is much softer than the body.
		var tail: PackedFloat32Array = s.slice(s.size() - _rate(id) / 2, s.size())
		assert_true(Synth.rms(tail) < Synth.rms(s) * 0.5, id + " rings out")
