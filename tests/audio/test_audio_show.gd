# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The five fireworks show tracks (exact length, beats on the grid, levels, shape,
## seeking, memory, build time) and the director's handling of them: playing at 1x
## from the show's tick, silence at 2x, 4x and on pause, the park music ducking,
## the preview calls and the firework sounds.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Registry: GDScript = preload("res://src/models/trains/registry.gd")
const IDS: PackedStringArray = [
	"show_first_spark", "show_harbor_lights", "show_bright_parade", "show_starfall_waltz", "show_grand_finale",
]

static var _built: Dictionary[String, ShowMusic] = {}
static var _samples: Dictionary[String, PackedFloat32Array] = {}
static var _streams: Dictionary[String, AudioStreamWAV] = {}
static var _bank_streams: Dictionary[String, AudioStreamWAV] = {}


func _track(id: String) -> ShowMusic:
	if not _built.has(id):
		var m: ShowMusic = ShowMusic.new(id)
		m.build_all()
		_built[id] = m
		_streams[id] = m.result()
		_samples[id] = m.samples()
	return _built[id]


func _wave(id: String) -> PackedFloat32Array:
	_track(id)
	return _samples[id]


# The tracks ---------------------------------------------------------------------

func test_ids_lengths_and_tempos_match_the_show_data() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: PackedStringArray = ShowMusic.ids()
	assert_eq(ids.size(), IDS.size(), "five tracks")
	for id: String in IDS:
		assert_true(ShowMusic.has_track(id), "score for " + id)
		var def: ShowTrackDef = lib.show_track(id)
		assert_not_null(def, "data for " + id)
		if def == null:
			continue
		assert_eq(ShowMusic.length_s(id), def.length_s, id + " length")
		assert_eq(ShowMusic.bpm(id), def.tempo_bpm, id + " tempo")


func test_every_bar_of_every_score_adds_up() -> void:
	for id: String in IDS:
		var score: Dictionary = ShowScores.SCORES[id]
		var beats: int = int(score["beats"])
		var phrases: Dictionary = score["phrases"]
		for key: String in phrases:
			var ph: Dictionary = phrases[key]
			var melody: Array = ph["m"]
			var chords: Array = ph["c"]
			assert_eq(melody.size(), chords.size(), "%s %s: a chord bar for every melody bar" % [id, key])
			for bar: int in melody.size():
				assert_near(Tunes.bar_beats(String(melody[bar])), float(beats), 0.0001, "%s %s bar %d beats" % [id, key, bar + 1])
				assert_true(PackedStringArray(String(chords[bar]).split(" ", false)).size() in [1, 2], "%s %s bar %d chords" % [id, key, bar + 1])


func test_the_bars_fill_the_length_exactly() -> void:
	for id: String in IDS:
		var m: ShowMusic = ShowMusic.new(id)
		assert_eq(m.bar_count() * m.bar_length(), ShowMusic.length_s(id) * ShowMusic.RATE, id + " bars times bar length")


func test_a_beat_is_a_whole_number_of_samples() -> void:
	for id: String in IDS:
		assert_eq((ShowMusic.RATE * 60) % ShowMusic.bpm(id), 0, id + " beat is a whole number of samples")
		assert_eq(ShowMusic.beat_samples(id) * ShowMusic.bpm(id), ShowMusic.RATE * 60, id)


func test_every_drum_hit_sits_on_the_grid() -> void:
	for id: String in IDS:
		var m: ShowMusic = ShowMusic.new(id)
		var spb: int = ShowMusic.beat_samples(id)
		var hits: int = 0
		for e: Array in m.events():
			var inst: int = int(e[1])
			if not ShowMusic.DRUMS.has(inst):
				continue
			hits += 1
			var at: int = int(e[0])
			# A sixteenth is a quarter of a beat. Off by at most one sample, by rounding.
			var nearest: int = int(round(float(at) * 4.0 / float(spb)))
			assert_true(absi(at * 4 - nearest * spb) <= 4, "%s drum at %d is off the grid" % [id, at])
			if inst == ShowMusic.I_KICK or inst == ShowMusic.I_CRASH:
				assert_eq(at % spb, 0, "%s kick or cymbal at %d is off the beat" % [id, at])
		assert_true(hits > 20, id + " has drums")


## A small score of its own: a kick on the beat, so the rendered samples can be looked at.
func test_a_kick_sounds_on_its_beat_from_zero() -> void:
	var score: Dictionary = {
		"length_s": 8, "bpm": 120, "beats": 4, "voice": "soft",
		"phrases": {"p": {"m": ["-:4", "-:4", "-:4", "-:4"], "c": ["C", "C", "C", "C"]}},
		"sections": [["p", "kick", 0, 1.0]],
	}
	var m: ShowMusic = ShowMusic.new("grid", score)
	assert_eq(m.bar_count(), 4, "four bars")
	m.build_all()
	var s: PackedFloat32Array = m.samples()
	var spb: int = 8400
	assert_eq(s.size(), 8 * ShowMusic.RATE, "exact length")
	# Kicks on beats 0 and 2 of the first three bars. From the second bar on they follow silence.
	for bar: int in range(1, 3):
		for beat: int in [0, 2]:
			var at: int = bar * 4 * spb + beat * spb
			assert_true(absf(s[at - 2]) < 0.05, "silence just before the kick at %d" % at)
			var loud: float = 0.0
			for i: int in range(at + 4, at + 40):
				loud = maxf(loud, absf(s[i]))
			assert_true(loud > 0.3, "kick at beat %d of bar %d starts on its sample (%.3f)" % [beat, bar, loud])
	# Nothing sounds on the beats between.
	for beat: int in [1, 3]:
		var at2: int = 4 * spb + beat * spb
		assert_true(absf(s[at2 + 3]) < 0.05, "no kick on beat %d" % beat)


func test_every_track_is_exactly_as_long_as_its_show() -> void:
	for id: String in IDS:
		var s: PackedFloat32Array = _wave(id)
		assert_eq(s.size(), ShowMusic.length_s(id) * ShowMusic.RATE, id + " samples")
		var wav: AudioStreamWAV = _streams[id]
		assert_eq(wav.mix_rate, ShowMusic.RATE, id + " rate")
		assert_near(wav.get_length(), float(ShowMusic.length_s(id)), 0.00001, id + " stream length in seconds")
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_DISABLED, id + " plays once")


func test_no_clipping_and_not_silent() -> void:
	for id: String in IDS:
		var s: PackedFloat32Array = _wave(id)
		var peak: float = Synth.peak(s)
		var over: int = 0
		for i: int in s.size():
			if absf(s[i]) > ShowMusic.KNEE:
				over += 1
		var share: float = float(over) / float(s.size())
		print("audio: %s peak %.3f rms %.3f, %.2f %% of samples above the knee" % [id, peak, Synth.rms(s), share * 100.0])
		assert_true(peak <= 0.9, "%s peak %.3f" % [id, peak])
		assert_true(peak >= 0.5, "%s too quiet, peak %.3f" % [id, peak])
		assert_near(Synth.rms(s), ShowMusic.TARGET_RMS, 0.01, id + " loudness")
		assert_true(share < 0.01, "%s bends %.2f %% of its samples" % [id, share * 100.0])
		assert_true(absf(Synth.mean(s)) < 0.005, id + " has a DC offset")
		assert_true(absf(s[0]) < 0.01 and absf(s[s.size() - 1]) < 0.01, id + " starts and ends at silence")


## Every show has a quiet moment in the middle and ends louder than it began.
func test_each_track_builds_has_a_quiet_moment_and_ends_big() -> void:
	for id: String in IDS:
		var s: PackedFloat32Array = _wave(id)
		var win: int = ShowMusic.RATE * 4
		var count: int = s.size() / win
		var levels: PackedFloat32Array = PackedFloat32Array()
		for w: int in count:
			levels.append(Synth.rms(s.slice(w * win, (w + 1) * win)))
		var loudest: float = 0.0
		var quiet: float = 1.0
		for w: int in count:
			loudest = maxf(loudest, levels[w])
			if w >= count / 5 and w <= count * 4 / 5:
				quiet = minf(quiet, levels[w])
		assert_true(quiet < 0.45 * loudest, "%s: quiet moment %.3f against loudest %.3f" % [id, quiet, loudest])
		assert_true(levels[count - 1] > 0.75 * loudest, "%s: ends loud (%.3f of %.3f)" % [id, levels[count - 1], loudest])
		# A build: the 8 s before the last section is louder than the start.
		assert_true(levels[count - 1] > 1.5 * levels[0], "%s: the end is bigger than the start" % id)
		# The final chord lands on the downbeat of the last bar.
		var m: ShowMusic = _track(id)
		var last: int = s.size() - m.bar_length()
		assert_true(Synth.rms(s.slice(last, last + 1680)) > 2.0 * Synth.rms(s), "%s: the final hit is big" % id)
		assert_true(Synth.rms(s.slice(last - 1680, last)) < Synth.rms(s.slice(last, last + 1680)), "%s: it lands on the downbeat" % id)


func test_a_track_is_stable_from_run_to_run() -> void:
	var a: ShowMusic = ShowMusic.new("show_first_spark")
	var b: ShowMusic = ShowMusic.new("show_first_spark")
	assert_eq(a.events().size(), b.events().size(), "same plan")
	for i: int in a.events().size():
		assert_eq(a.events()[i], b.events()[i], "event %d" % i)
	assert_true(a.events().size() > 500, "a track has hundreds of notes")


## Playing from the middle gives the same sound as playing from the start and reaching that place.
func test_seeking_equals_playing_from_the_start() -> void:
	var id: String = "show_first_spark"
	_track(id)
	var wav: AudioStreamWAV = _streams[id]
	var pos: float = 12.5
	var a: AudioStreamPlayback = wav.instantiate_playback()
	a.start(0.0)
	var frames: int = 0
	var rate: float = AudioServer.get_mix_rate()
	var want: int = int(pos * rate)
	var _skip: PackedVector2Array
	while frames < want:
		var chunk: int = mini(2048, want - frames)
		_skip = a.mix_audio(1.0, chunk)
		frames += chunk
	var from_start: PackedVector2Array = a.mix_audio(1.0, 2048)
	var b: AudioStreamPlayback = wav.instantiate_playback()
	b.start(pos)
	var seeked: PackedVector2Array = b.mix_audio(1.0, 2048)
	assert_eq(from_start.size(), seeked.size(), "same number of frames")
	# The two playbacks may differ by a fraction of a frame (their resamplers start in a different phase).
	# So look at the best match within three frames: it must be nearly the same wave.
	var loud: float = 0.0
	for i: int in seeked.size():
		loud = maxf(loud, absf(seeked[i].x))
	var best: float = 1.0e9
	var best_lag: int = 0
	for lag: int in range(-3, 4):
		var err: float = 0.0
		var ref: float = 0.0
		for i: int in range(100, 1900):
			var d: float = from_start[i + lag].x - seeked[i].x
			err += d * d
			ref += seeked[i].x * seeked[i].x
		var rel: float = sqrt(err / maxf(ref, 0.0000001))
		if rel < best:
			best = rel
			best_lag = lag
	print("audio: seek check at %.1f s: loudest %.3f, relative difference %.4f at a lag of %d frames" % [pos, loud, best, best_lag])
	assert_true(loud > 0.02, "the place we seek to is not silent")
	assert_true(best < 0.1, "the same wave: relative difference %.4f" % best)
	assert_true(absi(best_lag) <= 2, "within a couple of frames")


func test_memory_and_build_time_per_track_are_reported() -> void:
	var total: int = 0
	for id: String in IDS:
		var m: ShowMusic = _track(id)
		var bytes: int = _streams[id].data.size()
		total += bytes
		print("audio: %s %d KB held, built in %.0f ms from %d notes" % [id, bytes / 1024, m.build_ms, m.events().size()])
		assert_eq(bytes, ShowMusic.length_s(id) * ShowMusic.RATE * 2, id + " holds 16 bit mono samples and nothing else")
		assert_true(bytes < 6200000, id + " is small enough for a phone")
		# Wall time only catches a hang. How the work is shared is checked by the note counts.
		assert_true(m.build_ms < 120000.0, id + " build far too slow")
	print("audio: all five tracks would take %d KB, one is held at a time" % [total / 1024])


## The build can be stopped from the main thread between steps and starts clean afterwards.
func test_a_build_can_be_cancelled() -> void:
	var m: ShowMusic = ShowMusic.new("show_grand_finale")
	assert_false(m.step(10), "not done after ten notes")
	m.cancel()
	m.build_until_done()
	assert_false(m.is_finished(), "a cancelled build is not finished")


func test_chords_are_read_right() -> void:
	assert_eq(ShowMusic.parse_chord("C", 0), Vector2i(0, 0))
	assert_eq(ShowMusic.parse_chord("Am", 0), Vector2i(9, 1))
	assert_eq(ShowMusic.parse_chord("Bb", 0), Vector2i(10, 0))
	assert_eq(ShowMusic.parse_chord("B7", 2), Vector2i(1, 2))
	assert_eq(ShowMusic.parse_chord("F#m7", 0), Vector2i(6, 3))
	assert_eq(ShowMusic.bass_root(0), 36)
	assert_eq(ShowMusic.bass_root(9), 33)


# The director ----------------------------------------------------------------------

func _director() -> AudioDirector:
	if _bank_streams.is_empty():
		var b: SoundBank = SoundBank.new()
		for name: String in SoundBank.EFFECTS:
			b._build_effect(name)
		_bank_streams = b.streams
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = _bank_streams
	return d


## A park with a show running: it started at tick 1000 and plays the given track.
func _show_park(track: String) -> Park:
	var p: Park = Fx.park(32)
	var fw: Fireworks = p.day_night.fireworks
	var s: Fireworks.Show = Fireworks.Show.new()
	s.name = "Test"
	s.track = track
	fw.shows[0] = s
	fw.run_slot = 1
	fw.run_start = 1000
	fw.run_end = 1000 + ShowMusic.length_s(track) * 20
	p.clock.tick = 1000
	return p


## Runs frames of 0.05 s. Each frame moves the park by ticks_per_frame ticks.
func _run(d: AudioDirector, p: Park, frames: int, ticks_per_frame: int) -> void:
	for i: int in frames:
		p.clock.tick += ticks_per_frame
		d.update_audio([], Vector3.ZERO, 40.0, 0.05)
		d._process(0.05)


func test_the_music_plays_from_the_shows_tick_at_1x() -> void:
	var d: AudioDirector = _director()
	var p: Park = _show_park("show_first_spark")
	d.provide_show_music("show_first_spark", _track("show_first_spark").result())
	d.show_park(p)
	p.clock.tick = 1000 + 20 * 20
	_run(d, p, 30, 1)
	assert_true(d.show_active(), "a show is on")
	assert_true(d.show_playing, "the music plays at 1x")
	var wanted: float = d.show_wanted_position()
	assert_near(wanted, float(p.clock.tick - 1000) / 20.0, 0.001, "wanted position is the tick position")
	assert_near(d.show_position, 20.0 + 0.65, 1.0, "it started near 20 s in")
	d.free()


func test_the_music_is_silent_at_2x_and_4x_and_comes_back_in_place() -> void:
	var d: AudioDirector = _director()
	var p: Park = _show_park("show_first_spark")
	d.provide_show_music("show_first_spark", _track("show_first_spark").result())
	d.show_park(p)
	p.clock.tick = 1000 + 10 * 20
	_run(d, p, 30, 1)
	assert_true(d.show_playing, "playing at 1x")
	var seeks: int = d.show_seeks
	# 2x: two ticks a frame.
	_run(d, p, 40, 2)
	assert_false(d.show_playing, "silent at 2x")
	assert_eq(d.show_wanted_position(), -1.0, "nothing wanted at 2x")
	assert_true(d.show_active(), "the park music still stays away")
	# 4x.
	_run(d, p, 40, 4)
	assert_false(d.show_playing, "silent at 4x")
	# Back to 1x: it comes back at the tick position.
	_run(d, p, 40, 1)
	assert_true(d.show_playing, "back at 1x")
	var tick_pos: float = float(p.clock.tick - 1000) / 20.0
	assert_near(d.show_position, tick_pos, 1.5, "restarted at the show's position (%.2f against %.2f)" % [d.show_position, tick_pos])
	assert_true(d.show_seeks > seeks, "it was started again")
	d.free()


func test_the_music_stops_on_pause_and_resumes_in_place() -> void:
	var d: AudioDirector = _director()
	var p: Park = _show_park("show_first_spark")
	d.provide_show_music("show_first_spark", _track("show_first_spark").result())
	d.show_park(p)
	p.clock.tick = 1000 + 5 * 20
	_run(d, p, 30, 1)
	assert_true(d.show_playing, "playing")
	d.set_paused(true)
	_run(d, p, 20, 0)
	assert_false(d.show_playing, "silent while paused")
	var held: int = p.clock.tick
	_run(d, p, 100, 0)
	assert_eq(p.clock.tick, held, "the park did not move")
	d.set_paused(false)
	_run(d, p, 30, 1)
	assert_true(d.show_playing, "playing after resume")
	assert_near(d.show_position, float(p.clock.tick - 1000) / 20.0, 1.5, "at the tick position")
	# Resume at 2x: it stays silent.
	d.set_paused(true)
	_run(d, p, 20, 0)
	d.set_paused(false)
	_run(d, p, 40, 2)
	assert_false(d.show_playing, "silent after resuming at 2x")
	d.free()


func test_a_jump_in_the_show_moves_the_music() -> void:
	# A park loaded in the middle of a show, or a long hitch: the music follows the tick.
	var d: AudioDirector = _director()
	var p: Park = _show_park("show_harbor_lights")
	d.provide_show_music("show_harbor_lights", _track("show_harbor_lights").result())
	d.show_park(p)
	p.clock.tick = 1000 + 30 * 20
	_run(d, p, 30, 1)
	assert_true(d.show_playing, "playing")
	p.clock.tick += 20 * 20
	d.update_audio([], Vector3.ZERO, 40.0, 0.05)
	d._process(0.05)
	assert_near(d.show_position, float(p.clock.tick - 1000) / 20.0, 0.2, "moved to the new place")
	d.free()


func test_the_music_does_not_start_before_the_track_is_built_and_joins_the_show_late() -> void:
	var d: AudioDirector = _director()
	var p: Park = _show_park("show_first_spark")
	d.show_park(p)
	p.clock.tick = 1000 + 3 * 20
	_run(d, p, 30, 1)
	assert_false(d.show_playing, "nothing to play yet")
	d.provide_show_music("show_first_spark", _track("show_first_spark").result())
	_run(d, p, 2, 1)
	assert_true(d.show_playing, "plays when the track arrives")
	assert_near(d.show_position, float(p.clock.tick - 1000) / 20.0, 0.2, "at the place the show has reached")
	d.free()


func test_the_park_music_ducks_for_a_show_and_returns_after() -> void:
	var d: AudioDirector = _director()
	var p: Park = _show_park("show_first_spark")
	d.provide_show_music("show_first_spark", _track("show_first_spark").result())
	d.show_park(p)
	p.clock.tick = 1000
	_run(d, p, 80, 1)
	assert_true(d._show_duck < 0.01, "the park music is away (%.2f)" % d._show_duck)
	var tunes: String = d.last_tune
	# The show ends.
	p.day_night.fireworks.run_slot = 0
	_run(d, p, 80, 1)
	assert_false(d.show_active(), "the show is over")
	assert_true(d._show_duck > 0.9, "the park music is back (%.2f)" % d._show_duck)
	assert_eq(d.last_tune, tunes, "no tune started during the show")
	d.free()


func test_no_show_no_music_and_nothing_held_for_long() -> void:
	var d: AudioDirector = _director()
	var p: Park = Fx.park(32)
	d.show_park(p)
	_run(d, p, 20, 1)
	assert_false(d.show_playing, "no show")
	assert_false(d.show_active(), "no ducking")
	d.provide_show_music("show_first_spark", _track("show_first_spark").result())
	for i: int in 50:
		d._process(1.0)
	assert_eq(d.show_track_id, "", "an unused track is let go after a while")
	assert_null(d.show_stream, "and its memory with it")
	d.free()


func test_the_preview_plays_from_a_position_in_real_time_and_stops() -> void:
	var d: AudioDirector = _director()
	d.provide_show_music("show_bright_parade", _track("show_bright_parade").result())
	d.preview_play("show_bright_parade", 33.0)
	d._process(0.05)
	assert_true(d.show_playing, "the preview plays")
	assert_near(d.show_position, 33.0, 0.2, "from 33 s")
	assert_true(d.show_active(), "the park music steps away")
	for i: int in 40:
		d._process(0.05)
	assert_true(d.show_playing, "still playing, in real time")
	d.preview_stop()
	for i: int in 20:
		d._process(0.05)
	assert_false(d.show_playing, "stopped")
	assert_false(d.show_active(), "park music may return")
	# The hook the editor emits does the same.
	d.on_show_hook("play", {"track": "show_bright_parade", "slot": 1, "position_s": 5.0})
	d._process(0.05)
	assert_near(d.show_position, 5.0, 0.2, "the signal plays from 5 s")
	d.on_show_hook("stop", {"track": "show_bright_parade", "slot": 1})
	for i: int in 20:
		d._process(0.05)
	assert_false(d.show_playing, "the signal stops it")
	d.free()


func test_the_preview_plays_while_the_park_is_paused() -> void:
	# The editor pauses the park. Its preview has music and bursts anyway.
	var d: AudioDirector = _director()
	d.provide_show_music("show_harbor_lights", _track("show_harbor_lights").result())
	d.show_park(Fx.park(32))
	d.set_paused(true)
	d.preview_play("show_harbor_lights", 10.0)
	d.preview_burst(_launch("peony", Vector3(20, 0, 0), 40))
	_settle(d, 4.0)
	assert_true(d.show_playing, "music plays under a paused park")
	assert_eq(d.fw_played, 2, "the burst sounds too")
	d.free()


func test_the_preview_of_an_unknown_track_does_nothing() -> void:
	var d: AudioDirector = _director()
	d.preview_play("show_nonsense", 0.0)
	d._process(0.05)
	assert_false(d.show_playing, "no such track")
	assert_false(d.show_active(), "and no ducking")
	d.free()


# Firework sounds ------------------------------------------------------------------------

func _launch(effect: String, at: Vector3, height_m: int = 40) -> Dictionary:
	return {"effect": effect, "color": "red", "height_m": height_m, "pos": at, "size": 13.0, "seed": 1, "tick": 0}


func _settle(d: AudioDirector, seconds: float) -> void:
	for i: int in int(seconds / 0.05):
		d._process(0.05)


func test_each_effect_has_its_sounds_and_they_arrive_in_order() -> void:
	var expected: Dictionary = {
		"peony": ["fw_whistle", "fw_thump"], "ring": ["fw_whistle", "fw_thump"], "willow": ["fw_whistle", "fw_thump", "fw_shimmer"],
		"crackle": ["fw_whistle", "fw_thump", "fw_crackle"], "comet": ["fw_comet", "fw_thump"],
		"palm": ["fw_whistle", "fw_thump", "fw_crackle"], "strobe": ["fw_whistle", "fw_thump", "fw_ticks"], "fountain": ["fw_fountain"],
	}
	for effect: String in expected:
		var d: AudioDirector = _director()
		d._focus = Vector3(0, 0, 0)
		d._fw_cue(_launch(effect, Vector3(30, 0, 0), 0 if effect == "fountain" else 40))
		var heard: PackedStringArray = PackedStringArray()
		for i: int in 100:
			var before: int = d.fw_played
			d._process(0.05)
			if d.fw_played > before:
				heard.append(d.last_fw)
		assert_eq(heard, PackedStringArray(expected[effect]), effect + " sounds")
		d.free()


func test_the_burst_comes_after_the_climb_and_farther_is_later_and_softer() -> void:
	var d: AudioDirector = _director()
	d._focus = Vector3.ZERO
	d._fw_cue(_launch("peony", Vector3(10, 0, 0), 40))
	var near_shots: Array[float] = []
	for sh: AudioDirector.Shot in d._shots:
		if sh.live:
			near_shots.append(sh.wait)
	d.free()
	var far: AudioDirector = _director()
	far._focus = Vector3.ZERO
	far._fw_cue(_launch("peony", Vector3(120, 0, 0), 40))
	var far_shots: Array[float] = []
	var far_gain: float = 0.0
	for sh2: AudioDirector.Shot in far._shots:
		if sh2.live:
			far_shots.append(sh2.wait)
			far_gain = sh2.gain
	assert_eq(near_shots.size(), 2, "whistle and thump")
	assert_true(near_shots[1] > near_shots[0] + 1.0, "the thump is over a second after the whistle (climb of a 40 m shell)")
	assert_true(far_shots[1] > near_shots[1] + 0.2, "sound takes time to travel")
	var near_gain: float = 0.0
	var nd: AudioDirector = _director()
	nd._fw_cue(_launch("peony", Vector3(10, 0, 0), 40))
	for sh3: AudioDirector.Shot in nd._shots:
		if sh3.live:
			near_gain = sh3.gain
	assert_true(far_gain < near_gain * 0.5, "far is softer")
	far.free()
	nd.free()


func test_a_far_burst_uses_the_far_thump_and_a_very_far_one_is_silent() -> void:
	var d: AudioDirector = _director()
	d._focus = Vector3.ZERO
	d._fw_cue(_launch("peony", Vector3(100, 0, 0), 40))
	var names: PackedStringArray = PackedStringArray()
	for sh: AudioDirector.Shot in d._shots:
		if sh.live:
			names.append(sh.stream)
	assert_true(names.has("fw_thump_far"), "the far thump")
	d.free()
	var d2: AudioDirector = _director()
	d2._focus = Vector3.ZERO
	d2._fw_cue(_launch("peony", Vector3(900, 0, 0), 40))
	var live: int = 0
	for sh2: AudioDirector.Shot in d2._shots:
		if sh2.live:
			live += 1
	assert_eq(live, 0, "too far to hear")
	d2.free()


func test_a_big_finale_never_passes_the_voice_limit() -> void:
	var d: AudioDirector = _director()
	d._focus = Vector3.ZERO
	var most: int = 0
	for wave: int in 20:
		for k: int in 12:
			d._fw_cue(_launch(Fireworks.EFFECTS[(wave + k) % Fireworks.EFFECTS.size()], Vector3(20 + k * 3, 0, 10), 40))
		for i: int in 6:
			d._process(0.05)
			var live: int = 0
			for t: float in d._fw_ends:
				if t > d._clock:
					live += 1
			most = maxi(most, live)
	print("audio: finale mix, most firework voices at once %d of %d, %d played, %d dropped" % [most, AudioDirector.MAX_FW_VOICES, d.fw_played, d.fw_dropped])
	assert_true(most <= AudioDirector.MAX_FW_VOICES, "voice limit")
	assert_true(d.fw_played > 20, "plenty played")
	assert_true(d.fw_dropped > 0, "and the rest dropped")
	assert_true(d.active_voices() <= AudioDirector.voice_cap(), "never above the cap")
	d.free()


func test_firework_sounds_wait_while_the_park_is_paused() -> void:
	var d: AudioDirector = _director()
	d._focus = Vector3.ZERO
	d._fw_cue(_launch("peony", Vector3(20, 0, 0), 40))
	d.set_paused(true)
	var before: int = d.fw_played
	_settle(d, 5.0)
	assert_eq(d.fw_played, before, "frozen with the picture")
	d.set_paused(false)
	_settle(d, 5.0)
	assert_eq(d.fw_played, before + 2, "then they play")
	d.free()


func test_fireworks_cue_events_from_the_simulation_make_sound() -> void:
	var d: AudioDirector = _director()
	d._focus = Vector3.ZERO
	var events: Array[Dictionary] = [{"kind": "fireworks.cue", "data": _launch("comet", Vector3(15, 0, 15), 40)}]
	d.update_audio(events, Vector3.ZERO, 40.0, 0.05)
	_settle(d, 5.0)
	assert_true(d.fw_played >= 2, "the comet and its pop")
	d.free()


func test_the_editor_burst_hook_makes_sound() -> void:
	var d: AudioDirector = _director()
	d.on_show_hook("burst", _launch("palm", Vector3(15, 0, 15), 60))
	_settle(d, 6.0)
	assert_eq(d.fw_played, 3, "whistle, thump and crackle")
	d.free()


# Ride and small sounds ---------------------------------------------------------------------

func test_every_new_track_look_has_ride_sounds() -> void:
	var looks: PackedStringArray = PackedStringArray([
		"kart_track", "guide_rail", "show_tunnel", "railway", "monorail_beam", "cable", "log_channel", "rapids_channel", "splash_channel",
	])
	var d: AudioDirector = _director()
	for look: String in looks:
		var snd: PackedStringArray = AudioDirector.sounds_for_look(look)
		assert_eq(snd.size(), 2, look + " has a rumble and a lift sound")
		for name: String in snd:
			assert_true(d.sounds.has(name), "%s: %s is built" % [look, name])
		assert_ne(snd[0], "rumble_steel", look + " does not fall back to the steel rumble")
		assert_true(AudioDirector.LOOK_REF.has(look), look + " has its own top speed")
	d.free()


func test_the_look_names_match_the_model_registry() -> void:
	for look: String in Registry.TRACK_LOOKS:
		assert_true(AudioDirector.TRACK_SOUNDS.has(look), "sounds for track look " + look)


func test_a_splash_is_for_a_boat_that_lands() -> void:
	assert_true(AudioDirector.splash_hit(6.0, -0.2, 9.0), "after a drop, level in the pool")
	assert_false(AudioDirector.splash_hit(0.5, -0.2, 9.0), "no drop")
	assert_false(AudioDirector.splash_hit(6.0, -8.0, 9.0), "still falling")
	assert_false(AudioDirector.splash_hit(6.0, -0.2, 1.0), "too slow")


func test_a_crash_is_a_soft_bump_even_when_far() -> void:
	var d: AudioDirector = _director()
	d._focus = Vector3.ZERO
	d.update_audio([{"kind": "ride.crashed", "data": {"ride": 3, "pos": Vector3(2000, 0, 0), "riders": true}}], Vector3.ZERO, 40.0, 0.05)
	assert_eq(d.last_shot, "crash", "the crash sound")
	assert_eq(d.shot_count, 1, "once")
	d.free()
	var b: SoundBank = SoundBank.new()
	b.keep_samples = true
	b._build_effect("crash")
	var s: PackedFloat32Array = b.samples["crash"]
	assert_true(Synth.peak(s) <= 0.5, "gentle: peak %.2f" % Synth.peak(s))
	assert_true(float(s.size()) / float(SoundBank.RATE) < 2.0, "short")


func test_the_win_fanfare_and_evening_crickets_exist() -> void:
	var d: AudioDirector = _director()
	assert_true(d.sounds.has("win"), "win fanfare")
	assert_true(d.sounds.has("crickets"), "crickets")
	d.free()
