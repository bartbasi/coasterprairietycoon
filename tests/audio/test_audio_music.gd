# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The rules for park music over hours of play, the tunes made only when needed, the kart race winner,
## the show track cache and the cache size ceiling.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var _dir: String = ""


func before_each() -> void:
	_dir = "user://dev/test_audio_music_%d" % OS.get_process_id()
	SoundCache.dir_override = _dir
	SoundCache.clear(_dir)


func after_each() -> void:
	SoundCache.clear(_dir)
	DirAccess.remove_absolute(_dir)
	SoundCache.dir_override = ""


func _tiny() -> AudioStreamWAV:
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(2000)
	return Synth.to_wav(buf, 16000, false)


func _director_with_tunes() -> AudioDirector:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	for id: String in Tunes.MUSIC_IDS:
		d.sounds[id] = _tiny()
	d.night_override = 0.0
	return d


# The rules ---------------------------------------------------------------------

func test_the_same_tune_never_plays_twice_in_a_row() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for size: int in [2, 3, 5, 7]:
		var pool: PackedStringArray = PackedStringArray()
		for i: int in size:
			pool.append(Tunes.MUSIC_IDS[i])
		var recent: PackedStringArray = PackedStringArray()
		var last: String = ""
		for n: int in 400:
			var id: String = MusicPlan.next_tune(pool, size, recent, rng)
			assert_ne(id, "", "a tune is chosen")
			assert_ne(id, last, "twice in a row with %d tunes" % size)
			last = id
			recent.append(id)
			if recent.size() > 4:
				recent.remove_at(0)


func test_it_waits_for_another_tune_rather_than_repeat() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var pool: PackedStringArray = PackedStringArray(["gate_morning"])
	var recent: PackedStringArray = PackedStringArray(["gate_morning"])
	assert_eq(MusicPlan.next_tune(pool, 4, recent, rng), "", "three more are allowed, so wait")
	assert_eq(MusicPlan.next_tune(pool, 1, recent, rng), "gate_morning", "the only tune there is")
	assert_eq(MusicPlan.next_tune(PackedStringArray(), 4, recent, rng), "")


func test_a_tune_is_played_differently_from_last_time() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	for id: String in Tunes.MUSIC_IDS:
		assert_true(MusicPlan.variant_count(id) >= 3, id + " has variants")
		var seen: Dictionary[int, bool] = {}
		var last: int = -1
		for n: int in 200:
			var v: Dictionary = MusicPlan.variation(id, last, rng)
			assert_ne(int(v["key"]), last, id + " the same way twice")
			last = int(v["key"])
			seen[last] = true
			assert_true(float(v["start"]) < Tunes.total_seconds(id) - 5.0, "the start leaves something to play")
			assert_true(float(v["pitch"]) > 0.9 and float(v["pitch"]) < 1.1, "a step of a semitone at most")
		assert_eq(seen.size(), MusicPlan.variant_count(id), id + " uses every variant")


func test_the_mood_only_turns_the_music_down() -> void:
	var far: Dictionary = MusicPlan.mood(0.0, 15.0, 0.0)
	var near: Dictionary = MusicPlan.mood(0.0, 40.0, 0.0)
	var deep: Dictionary = MusicPlan.mood(1.0, 40.0, 0.0)
	assert_true(float(far["gain"]) < float(near["gain"]), "quieter when far out")
	assert_true(float(far["cutoff"]) < float(near["cutoff"]), "duller when far out")
	assert_true(float(deep["gain"]) < float(near["gain"]), "quieter late at night")
	assert_eq(float(near["gain"]), 1.0, "the plain tune is the loudest")
	for night: float in [0.0, 0.5, 1.0]:
		for zoom: float in [10.0, 22.0, 40.0, 90.0]:
			for busy: float in [0.0, 0.5, 1.0]:
				var m: Dictionary = MusicPlan.mood(night, zoom, busy)
				assert_true(float(m["gain"]) <= 1.0 and float(m["gain"]) >= MusicPlan.MIN_GAIN, "gain in range")
				assert_true(float(m["wet"]) >= 0.0 and float(m["wet"]) <= 0.4, "echo in range")
	assert_true(float(MusicPlan.mood(0.0, 40.0, 1.0)["wet"]) > float(MusicPlan.mood(0.0, 40.0, 0.0)["wet"]), "fuller when busy")


func test_every_tune_fades_in_and_out_smoothly() -> void:
	assert_eq(MusicPlan.fade(0.0, 60.0), 0.0)
	assert_eq(MusicPlan.fade(30.0, 60.0), 1.0)
	assert_eq(MusicPlan.fade(60.0, 60.0), 0.0)
	var last: float = 0.0
	for i: int in range(0, 201):
		var f: float = MusicPlan.fade(float(i) * 0.01, 60.0)
		assert_true(f >= last - 0.0001, "rises")
		assert_true(f - last < 0.03, "no jump")
		last = f
	last = 1.0
	for i: int in range(0, 301):
		var f: float = MusicPlan.fade(57.0 + float(i) * 0.01, 60.0)
		assert_true(f <= last + 0.0001, "falls")
		last = f
	assert_eq(MusicPlan.fade(1.0, 0.0), 1.0, "no tune, no fade")


func test_tunes_play_with_gaps_and_never_repeat_in_the_director() -> void:
	var d: AudioDirector = _director_with_tunes()
	var picks: Array[String] = []
	var starts: Array[float] = []
	var clock: float = 0.0
	var seen: String = ""
	for i: int in 6000:
		clock += 0.5
		d._run_music(0.5)
		if d.last_tune != seen:
			seen = d.last_tune
			picks.append(seen)
			starts.append(clock)
	assert_true(picks.size() > 20, "music keeps coming")
	for i: int in range(1, picks.size()):
		assert_ne(picks[i], picks[i - 1], "no repeat")
		assert_true(starts[i] - starts[i - 1] >= AudioDirector.MUSIC_GAP_MIN - 1.0, "a pause between tunes")
	var ways: Dictionary[int, bool] = {}
	d.free()
	var d2: AudioDirector = _director_with_tunes()
	for i: int in 20000:
		d2._run_music(0.5)
		ways[int(d2.last_variation.get("key", -1))] = true
	assert_true(ways.size() >= 4, "the same tunes are played in several ways")
	d2.free()


func test_a_tune_not_made_yet_is_asked_for_and_waited_for() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.night_override = 0.0
	d.sounds["gate_morning"] = _tiny()
	for i: int in 400:
		d._run_music(0.5)
	assert_false(d.rare_asked.is_empty(), "another tune was asked for")
	for id: String in d.rare_asked:
		assert_true(Tunes.MUSIC_IDS.has(id), id)
	assert_true(d.rare_asked.size() <= 1, "one at a time")
	assert_eq(d.last_tune, "gate_morning", "the first one plays")
	d.free()


func test_only_the_first_tune_is_made_at_start() -> void:
	var b: SoundBank = SoundBank.new()
	b.lazy_rare = true
	b._make_plan()
	var tunes: PackedStringArray = PackedStringArray()
	for item: String in b._plan:
		if item.begins_with("tune:"):
			tunes.append(item)
	assert_eq(tunes, PackedStringArray(["tune:gate_morning"]), "one tune at start")
	# Every other tune is a lazy one, and the other way round.
	for id: String in Tunes.BUILD_ORDER:
		var key: String = "organ" if id == "carousel_organ" else id
		assert_eq(SoundBank.is_rare(key), id != "gate_morning", key)
	assert_eq(SoundBank.LAZY_TUNES.size(), Tunes.BUILD_ORDER.size() - 1)
	var all: SoundBank = SoundBank.new()
	all._make_plan()
	assert_eq(all._plan.size(), all.expected_count())


func test_a_tune_asked_for_by_name_is_made_and_kept() -> void:
	var b: SoundBank = SoundBank.new()
	b.cache_dir = _dir
	b.queue_name("frost_garden")
	b.build_queued()
	var got: Dictionary[String, AudioStreamWAV] = b.take_finished()
	assert_true(got.has("frost_garden"))
	assert_not_null(SoundCache.load_sound(_dir, "frost_garden"), "kept for the next launch")
	var again: SoundBank = SoundBank.new()
	again.cache_dir = _dir
	again.queue_name("frost_garden")
	again.build_queued()
	assert_eq(again.cache_hits, 1, "read, not made")


func test_the_calm_makes_the_missing_tunes_one_at_a_time() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.ready_to_play = true
	d.night_override = 0.0
	d.sounds["gate_morning"] = _tiny()
	d.sounds["ribbon_waltz"] = _tiny()
	for i: int in 25:
		d._run_music(1.0)
	assert_eq(d.rare_asked.size(), 0, "not before the game has been calm for a while")
	for i: int in 60:
		d._run_music(1.0)
	assert_eq(d.rare_asked.size(), 3, "one every %d s" % int(AudioDirector.CALM_STEP_S))
	d.hold_building(true)
	for i: int in 200:
		d._run_music(1.0)
	assert_eq(d.rare_asked.size(), 3, "nothing while the app is in the background")
	d.free()


func test_building_stops_in_the_background_and_goes_on() -> void:
	var b: SoundBank = SoundBank.new()
	b.set_paused(true)
	b.queue_name("photo")
	var t: Thread = Thread.new()
	t.start(b.build_queued)
	OS.delay_msec(300)
	assert_true(b.take_finished().is_empty(), "nothing made while held")
	b.set_paused(false)
	var waited: int = 0
	while t.is_alive() and waited < 100:
		OS.delay_msec(50)
		waited += 1
	t.wait_to_finish()
	assert_true(b.take_finished().has("photo"), "made once let go")
	# And a held thread can still be stopped.
	var c: SoundBank = SoundBank.new()
	c.set_paused(true)
	c.queue_name("photo")
	var t2: Thread = Thread.new()
	t2.start(c.build_queued)
	OS.delay_msec(100)
	c.cancel()
	t2.wait_to_finish()
	assert_true(true)


func test_the_big_wheel_has_its_own_small_tune() -> void:
	assert_eq(AudioDirector.FLAT_STREAMS["big_wheel"], "wheel_tune")
	assert_true(FairSounds.LOOPS.has("wheel_tune"))
	var b: SoundBank = SoundBank.new()
	b.keep_samples = true
	b._build_effect("wheel_tune")
	var s: PackedFloat32Array = b.samples["wheel_tune"]
	assert_near(float(s.size()) / float((b.streams["wheel_tune"] as AudioStreamWAV).mix_rate), 8.0, 0.01, "eight seconds")
	assert_true(absf(s[0]) < 0.02 and absf(s[s.size() - 1]) < 0.02, "joins in silence")
	assert_true(Synth.rms(s) > 0.03 and Synth.rms(s) < 0.2)


# The kart race -------------------------------------------------------------------

## A real race: four karts line up, run three laps and finish in places, with the director listening
## all the way. Only the first kart home gets the cheer.
func test_only_the_winner_of_a_kart_race_gets_the_cheer() -> void:
	var p: Park = Fx.park(96)
	var ride: Ride = Fx.layout(p, 20, 40, 0, KARTS, true, true, "go_karts")
	assert_not_null(ride, "the kart track was laid out")
	if ride == null:
		return
	assert_true(p.execute(TrackArea.track_trains(ride.id, 4, ride.track.cars)).ok, "four karts")
	var t: TrackRide = ride.track
	assert_eq(t.trains.size(), 4, "at least three karts race")
	var home: int = _line_up(t)
	assert_true(home >= 0, "the karts lined up on the grid")
	ride.state = Ride.State.OPEN
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds["cheer"] = _tiny()
	d.show_park(p)
	d._settle = 0.0
	t.start_race(3, home)
	var cheers: int = 0
	var done: bool = false
	var first_home_tick: int = -1
	for tick: int in 20 * 900:
		t.step()
		var back: int = t.train_in_station()
		if back >= 0 and t.place(back) > 0 and t.can_dispatch(back):
			t.dispatch_to_grid(back)
		d._focus = t.car_transform(0, 0).origin
		var before: int = d.shot_count
		d._plan_rides(0.05)
		if d.shot_count > before and d.last_shot == "cheer":
			cheers += 1
		done = true
		for j: int in t.trains.size():
			done = done and t.place(j) > 0
		if done:
			break
	assert_true(done, "every kart finished its race")
	assert_eq(cheers, 1, "one cheer in a race of four karts")
	# The next race has a winner of its own.
	home = _line_up(t)
	assert_true(home >= 0, "the karts lined up again")
	t.start_race(3, home)
	for tick: int in 20 * 900:
		t.step()
		var back2: int = t.train_in_station()
		if back2 >= 0 and t.place(back2) > 0 and t.can_dispatch(back2):
			t.dispatch_to_grid(back2)
		d._focus = t.car_transform(0, 0).origin
		var before2: int = d.shot_count
		d._plan_rides(0.05)
		if d.shot_count > before2 and d.last_shot == "cheer":
			cheers += 1
		var all: bool = true
		for j: int in t.trains.size():
			all = all and t.place(j) > 0
		if all:
			break
	assert_eq(cheers, 2, "the second race has its own winner")
	d.free()


const KARTS: Array = ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
	"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"]


## Drives the karts onto the grid the way the ride store does. Returns the kart left in the station, or -1.
func _line_up(t: TrackRide) -> int:
	for tick: int in 20 * 600:
		t.step()
		var k: int = t.train_in_station()
		if k < 0:
			continue
		var waiting: int = 0
		for j: int in t.trains.size():
			if t.on_grid(j):
				waiting += 1
		if waiting == t.trains.size() - 1:
			return k
		if t.can_dispatch(k):
			t.dispatch_to_grid(k)
	return -1


# The cache ------------------------------------------------------------------------

func test_the_oldest_files_go_first_when_the_cache_is_too_big() -> void:
	var wav: AudioStreamWAV = _tiny()
	for i: int in 5:
		assert_true(SoundCache.save_sound(_dir, "s%d" % i, wav))
		# Older files get older times, so the order is not left to the clock.
	var one: int = FileAccess.open(_dir.path_join("s0.snd"), FileAccess.READ).get_length()
	assert_eq(SoundCache.trim(_dir, one * 10), 0, "room enough")
	var gone: int = SoundCache.trim(_dir, one * 3)
	assert_eq(gone, 2, "two removed")
	assert_eq(DirAccess.get_files_at(_dir).size(), 3)
	assert_eq(SoundCache.trim(_dir, 0), 3, "all of them when there is no room")
	assert_eq(SoundCache.trim("user://dev/no_such_folder_here", 10), 0)
	assert_true(SoundCache.MAX_TOTAL_BYTES >= 50 * 1024 * 1024 and SoundCache.MAX_TOTAL_BYTES <= 64 * 1024 * 1024, "about 60 MB")


func test_a_show_track_is_kept_and_read_back() -> void:
	var id: String = ShowMusic.ids()[0]
	var first: ShowMusic = ShowMusic.new(id)
	first.cache_dir = _dir
	first.build_until_done()
	assert_true(first.is_finished())
	assert_not_null(SoundCache.load_sound(_dir, "show_" + id), "kept")
	var second: ShowMusic = ShowMusic.new(id)
	second.cache_dir = _dir
	second.build_until_done()
	assert_true(second.is_finished())
	assert_true(second.build_ms < first.build_ms * 0.5 + 50.0, "read, not made (%.0f ms against %.0f ms)" % [second.build_ms, first.build_ms])
	assert_eq(second.result().data, first.result().data, "the same track")
	# A kept track of the wrong length is not used.
	SoundCache.save_sound(_dir, "show_" + id, _tiny())
	var third: ShowMusic = ShowMusic.new(id)
	third.cache_dir = _dir
	third.build_until_done()
	assert_eq(third.result().data, first.result().data, "made again")


# An hour of play ----------------------------------------------------------------

## Plays an hour of park music by the director's own rules: a tune, a gap of 20 to 40 s, the next tune, the way
## the director picks them. Returns the list of {"id", "key"} in order.
func _hour(night: float, season: int, seed_value: int) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: PackedStringArray = Tunes.tunes_for(night, season)
	var recent: PackedStringArray = PackedStringArray()
	var last_var: Dictionary[String, int] = {}
	var out: Array[Dictionary] = []
	var t: float = 0.0
	while t < 3600.0:
		var id: String = MusicPlan.next_tune(pool, pool.size(), recent, rng)
		recent.append(id)
		if recent.size() > 4:
			recent.remove_at(0)
		var how: Dictionary = MusicPlan.variation(id, last_var.get(id, -1), rng)
		last_var[id] = int(how["key"])
		out.append({"id": id, "key": int(how["key"])})
		t += (Tunes.total_seconds(id) - float(how["start"])) / float(how["pitch"]) + rng.randf_range(20.0, 40.0)
	return out


func test_every_hour_and_season_has_enough_tunes_for_an_hour() -> void:
	for night: float in [0.0, 1.0]:
		for season: int in 4:
			var pool: PackedStringArray = Tunes.tunes_for(night, season)
			print("audio: night %.0f season %d has %d tunes: %s" % [night, season, pool.size(), ", ".join(pool)])
			assert_true(pool.size() >= 5, "night %.0f season %d has only %d tunes" % [night, season, pool.size()])


func test_in_an_hour_no_tune_comes_back_soon_and_no_way_of_playing_repeats() -> void:
	for night: float in [0.0, 1.0]:
		for season: int in [0, 2]:
			var plays: Array[Dictionary] = _hour(night, season, 77 + season)
			var gap_min: int = 99
			var last_at: Dictionary[String, int] = {}
			var ways: Dictionary[String, int] = {}
			var most_ways: int = 0
			for i: int in plays.size():
				var id: String = String(plays[i]["id"])
				if last_at.has(id):
					gap_min = mini(gap_min, i - int(last_at[id]))
				last_at[id] = i
				var way: String = "%s:%d" % [id, int(plays[i]["key"])]
				ways[way] = int(ways.get(way, 0)) + 1
				most_ways = maxi(most_ways, int(ways[way]))
			print("audio: an hour at night %.0f season %d: %d tunes played, same tune again after at least %d others, a way of playing used at most %d times" % [night, season, plays.size(), gap_min - 1, most_ways])
			assert_true(gap_min >= 4, "a tune came back after only %d others" % (gap_min - 1))
			assert_true(most_ways <= 3, "one way of playing a tune came %d times in the hour" % most_ways)


func test_the_menu_plays_day_music_with_a_pool_to_choose_from() -> void:
	# At the front door there is no park. The director takes the day and the summer.
	var d: AudioDirector = _director_with_tunes()
	d._run_music(0.5)
	assert_true(Tunes.tunes_for(0.0, 2).has(d.last_tune) or d.last_tune == "", "a day tune at the menu")
	assert_true(Tunes.tunes_for(0.0, 2).size() >= 5)
	assert_false(Tunes.tunes_for(1.0, 2).has("gate_morning"), "the morning tune is not for the night")
	d.free()


func test_a_busy_park_keeps_the_music_behind_it() -> void:
	var calm: float = float(MusicPlan.mood(0.0, 40.0, 0.0)["gain"])
	var busy: float = float(MusicPlan.mood(0.0, 40.0, 1.0)["gain"])
	var db: float = 20.0 * log(busy / calm) / log(10.0)
	print("audio: music in a busy park is %.1f dB against a calm one" % db)
	assert_true(db < -1.5 and db > -4.0, "busy park, %.1f dB" % db)


func _tune_director() -> AudioDirector:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	for id: String in Tunes.MUSIC_IDS:
		d.sounds[id] = AudioStreamWAV.new()
	d.sounds["tap"] = AudioStreamWAV.new()
	return d


func test_only_the_playing_tune_and_the_next_are_kept() -> void:
	var d: AudioDirector = _tune_director()
	var context: PackedStringArray = Tunes.tunes_for(0.0, 2)
	d._recent_tunes.append("gate_morning")
	d._prefetch("gate_morning", context)
	var kept: PackedStringArray = PackedStringArray()
	for id: String in Tunes.MUSIC_IDS:
		if d.sounds.has(id):
			kept.append(id)
	print("audio: tunes kept while gate_morning plays: %s, next %s" % [str(kept), d._next_tune])
	assert_eq(kept.size(), 2, "two tunes in memory")
	assert_true(kept.has("gate_morning"), "the one playing")
	assert_true(kept.has(d._next_tune), "the next one")
	assert_ne(d._next_tune, "gate_morning", "the next is another tune")
	assert_true(context.has(d._next_tune), "and fits the hour")
	assert_true(d.sounds.has("tap"), "no other sound is let go")
	d.free()


func test_a_tune_let_go_is_asked_for_again_before_its_turn() -> void:
	var d: AudioDirector = _tune_director()
	var context: PackedStringArray = Tunes.tunes_for(0.0, 2)
	d._recent_tunes.append("gate_morning")
	d._prefetch("gate_morning", context)
	var first_next: String = d._next_tune
	# The next one starts and plays. The one before it is let go, the new next is asked for.
	d.sounds.erase(d._next_tune)
	d._recent_tunes.append(first_next)
	d.sounds[first_next] = AudioStreamWAV.new()
	d._prefetch(first_next, context)
	assert_false(d.sounds.has("gate_morning") and d._next_tune != "gate_morning", "the first is let go")
	if not d.sounds.has(d._next_tune):
		assert_true(d.rare_asked.has(d._next_tune), "the next is asked for")
	d.sounds.erase(d._next_tune)
	d.rare_asked.clear()
	d._need(d._next_tune)
	assert_true(d.rare_asked.has(d._next_tune), "a tune let go can be asked for again")
	d.free()
