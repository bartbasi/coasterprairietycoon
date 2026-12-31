# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every flat ride has a sound family, and the families that are new make sound.

const RIDE_DIR: String = "res://data/rides"


func _ride_files() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file: String in DirAccess.get_files_at(RIDE_DIR):
		if not file.ends_with(".json"):
			continue
		var text: String = FileAccess.get_file_as_string(RIDE_DIR.path_join(file))
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			out.append(parsed as Dictionary)
	return out


func _def(id: String, sound: String) -> RideDef:
	var def: RideDef = RideDef.new()
	def.id = id
	def.kind = "flat"
	if sound != "":
		def.model_params = {"sound": sound}
	return def


func test_every_flat_ride_has_a_sound_family() -> void:
	var missing: PackedStringArray = PackedStringArray()
	var bad: PackedStringArray = PackedStringArray()
	var flat: int = 0
	for data: Dictionary in _ride_files():
		if String(data.get("kind", "")) != "flat":
			continue
		flat += 1
		var id: String = String(data.get("id", ""))
		var params: Dictionary = data.get("model_params", {}) as Dictionary
		if params.has("sound"):
			if not RideFamilies.STREAMS.has(String(params["sound"])):
				bad.append("%s says sound %s" % [id, String(params["sound"])])
			continue
		if RideFamilies.FOR_ID.has(id) or AudioDirector.FLAT_STREAMS.has(id):
			continue
		missing.append(id)
	print("audio: %d flat rides, %d without a sound family" % [flat, missing.size()])
	assert_eq(bad, PackedStringArray(), "a ride names a family that does not exist")
	assert_eq(missing, PackedStringArray(), "these rides have no sound family: add model_params sound, or a row in RideFamilies.FOR_ID")


func test_the_table_only_names_real_families_and_loops() -> void:
	for id: String in RideFamilies.FOR_ID:
		assert_true(RideFamilies.STREAMS.has(RideFamilies.FOR_ID[id]), "%s: %s" % [id, RideFamilies.FOR_ID[id]])
	for family: String in RideFamilies.STREAMS:
		var stream: String = RideFamilies.STREAMS[family]
		if stream.begins_with("fam_"):
			assert_true(FamilySounds.NAMES.has(stream), stream)
			assert_true(SoundBank.EFFECTS.has(stream), stream + " is in the bank plan")
		elif stream != "":
			assert_true(SoundBank.EFFECTS.has(stream), stream + " is in the bank plan")
	assert_true(FamilySounds.NAMES.size() >= 8 and FamilySounds.NAMES.size() <= 20, "eight to twenty new loops")


func test_the_new_loops_are_two_seconds_clean_and_alike_in_loudness() -> void:
	var rms: Array[float] = []
	var bytes: int = 0
	for name: String in FamilySounds.NAMES:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 99
		var buf: PackedFloat32Array = FamilySounds.make(name, rng)
		assert_eq(buf.size(), int(FamilySounds.SECONDS * FamilySounds.RATE), name + " length")
		var peak: float = Synth.peak(buf)
		assert_true(peak > 0.25 and peak <= 0.81, "%s peak %.2f" % [name, peak])
		assert_true(absf(Synth.mean(buf)) < 0.01, name + " has no offset")
		assert_true(absf(buf[0] - buf[buf.size() - 1]) < 0.3, name + " joins as a loop")
		rms.append(Synth.rms(buf))
		bytes += buf.size()
	print("audio: %d new family loops, %.0f KB at half rate" % [FamilySounds.NAMES.size(), float(bytes) / 1024.0])
	assert_true(rms.max() / rms.min() < 1.6, "the families are about as loud as each other")


func test_the_bank_builds_a_family_loop_at_half_rate() -> void:
	var b: SoundBank = SoundBank.new()
	b._build_effect("fam_drums")
	var wav: AudioStreamWAV = b.streams["fam_drums"]
	assert_eq(wav.mix_rate, FamilySounds.RATE / 2)
	assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_true(SoundBank.is_rare("fam_drums"), "built only when asked")


func test_a_ride_file_may_choose_its_family() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	var ride: Ride = Ride.new()
	ride.def = _def("some_new_ride", "frogs")
	assert_eq(RideFamilies.of(ride.def), "frogs")
	assert_eq(d._flat_stream(ride), "fam_frogs")
	ride.def = _def("some_new_ride", "not_a_family")
	assert_eq(RideFamilies.of(ride.def), "", "an unknown name is ignored")
	assert_eq(d._flat_stream(ride), "cups", "and the old default stays")
	ride.def = _def("carousel", "")
	assert_eq(d._flat_stream(ride), "organ", "an older ride keeps its list")
	ride.def = _def("sky_needle", "")
	assert_true(d._is_tower(ride), "the tower family drops")
	assert_true(d.ride_sounds(ride).has("tower_drop"))
	ride.def = _def("canyon_swing", "")
	assert_true(d._is_swinger(ride), "the swing family swooshes")
	assert_true(d.ride_sounds(ride).has("swoosh"))
	d.free()


func test_family_loops_are_asked_for_when_heard_and_let_go_when_idle() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d._want(5, "fam_arcs", 0.5, 1.0)
	assert_true(d.rare_asked.has("fam_arcs"), "asked when a ride of the family is heard")
	d.sounds["fam_arcs"] = AudioStreamWAV.new()
	d._clock = 10.0 + AudioDirector.FAMILY_EVICT_S
	d._idle_check = 0.0
	d.auto_build = true
	d._trim_idle()
	d.auto_build = false
	assert_false(d.sounds.has("fam_arcs"), "let go after thirty idle seconds")
	assert_false(d.rare_asked.has("fam_arcs"), "and can be asked for again")
	d.free()


func test_taps_on_scenery_map_to_sounds() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	for name: String in SoundBank.EFFECTS:
		d.sounds[name] = AudioStreamWAV.new()
	var want: Dictionary[String, String] = {
		"fountain": "fountain_burst", "windmill": "sail_whirl", "lighthouse": "foghorn", "lamp": "swap_click",
		"tree": "leaf_fall", "hop": "fun_boing",
	}
	for kind: String in want:
		d.last_shot = ""
		d._clock += 1.0
		d.play_alive(kind)
		assert_eq(d.last_shot, want[kind], kind)
	d.free()


func test_track_effects_have_a_sound_each() -> void:
	assert_eq(AudioDirector.FX_SOUNDS[TrackSegment.FX_JETS], "fx_jets")
	assert_eq(AudioDirector.FX_SOUNDS[TrackSegment.FX_FOG], "fx_fog")
	assert_eq(AudioDirector.FX_SOUNDS[TrackSegment.FX_CONFETTI], "fx_confetti")
	assert_eq(AudioDirector.FX_SOUNDS[TrackSegment.FX_RINGS], "fx_rings")
	assert_eq(AudioDirector.FX_BOX_SOUNDS.size(), 4, "horn, whoosh, roar, chimes")
	for name: String in AudioDirector.FX_SOUNDS + AudioDirector.FX_BOX_SOUNDS:
		if name != "":
			assert_true(SoundBank.EFFECTS.has(name) and SoundBank.is_rare(name), name)


const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## A coaster with a station and five pieces, an effect on piece 3, and a train moved by hand along it.
func test_a_train_entering_a_piece_with_an_effect_makes_its_sound_once() -> void:
	var p: Park = Fx.park(48, 0)
	var id: int = Fx.start(p, 20, 30, 0, 0, 4)
	if id == 0:
		fail("the station did not build")
		return
	for k: int in 4:
		p.execute(TrackArea.track_build(id, true, "straight"))
	var track: TrackRide = p.rides.ride(id).track
	assert_true(p.execute(TrackArea.track_fx(id, 3, TrackSegment.FX_JETS, 0)).ok, "jets on piece 3")
	assert_true(p.execute(TrackArea.track_fx(id, 4, TrackSegment.FX_SOUND, 2)).ok, "a roar box on piece 4")
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	for name: String in SoundBank.EFFECTS:
		d.sounds[name] = AudioStreamWAV.new()
	if track.trains.is_empty():
		track.trains.append(TrackTrain.new())
	var train: TrackTrain = track.trains[0]
	var heard: PackedStringArray = PackedStringArray()
	# Walk the front car along the whole track in small steps. Each piece is entered once.
	var total: float = 0.0
	for s: TrackSegment in track.segments:
		total += s.length
	var at: float = 0.0
	while at < total:
		train.front = at
		d.last_shot = ""
		d._clock += 1.0
		d._track_fx(track, 0, 7, 1.0)
		if d.last_shot != "":
			heard.append(d.last_shot)
		at += 0.5
	d.free()
	assert_eq(heard, PackedStringArray(["fx_jets", "fx_roar"]), "the water jets once and the roar once, in track order")


func test_the_mister_search_goes_in_slices_and_finishes() -> void:
	var park: Park = Fx.park(48, 0)
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d._park = park
	var nodes: int = park.world.paths.ids.size()
	var calls: int = 0
	while calls < 100:
		calls += 1
		d._scan_misters()
		if d._mister_at < 0:
			break
	assert_true(d._mister_at < 0, "the search finished")
	assert_true(calls <= nodes / AudioDirector.MISTER_SLICE + 2, "in slices: %d calls for %d nodes" % [calls, nodes])
	assert_eq(d._misters.size(), 0, "none in an empty park")
	d.free()


func test_the_three_extra_family_sounds() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	var ride: Ride = Ride.new()
	ride.def = _def("windmill_wheel", "")
	assert_eq(d._flat_stream(ride), "fam_creak", "a slow wooden creak")
	ride.def = _def("snow_sleds", "")
	assert_eq(d._flat_stream(ride), "fam_bells", "sleigh bells")
	ride.def = _def("lava_launcher", "")
	assert_eq(d._flat_stream(ride), "tower_climb", "the launcher climbs")
	assert_true(d.ride_sounds(ride).has("fx_whoosh"), "and lets a whoosh go")
	assert_true(SoundBank.EFFECTS.has("fam_creak") and SoundBank.EFFECTS.has("fam_bells"))
	d.free()


func test_the_water_search_goes_in_slices_and_finishes() -> void:
	var park: Park = Fx.park(48, 0)
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d._park = park
	var calls: int = 0
	while calls < 100:
		calls += 1
		d._scan_water()
		if d._water_at < 0 and calls > 0:
			break
	assert_true(d._water_at < 0, "the search finished")
	assert_true(calls <= park.world.scenery_ids.size() / AudioDirector.SCAN_SLICE + 2, "in slices")
	d.free()


## The level of the music under the fanfare: down by half (6 dB), then back. The test runner has no live scene
## tree, so a player cannot play here. tests/audio/report_duck.gd does the same with music really playing and
## reads the bus.
func test_the_music_level_steps_back_under_the_fanfare() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(d)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	var data: PackedByteArray = PackedByteArray()
	data.resize(22050 * 2 * 2)
	for i: int in 22050 * 2:
		data.encode_s16(i * 2, int(sin(TAU * 440.0 * float(i) / 22050.0) * 12000.0))
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 22050 * 2
	d._music.stream = wav
	for i: int in 60:
		d._run_music(0.1)
	var before_db: float = d._music.volume_db
	d._fanfare(true)
	d._run_music(0.01)
	var during_db: float = d._music.volume_db
	print("audio: music at %.1f dB, during the fanfare %.1f dB" % [before_db, during_db])
	assert_near(before_db - during_db, 6.0, 0.6, "the music steps back by about 6 dB")
	for i: int in 50:
		d._run_music(0.1)
	assert_near(d._music.volume_db, before_db, 0.6, "and it comes back")
	root.remove_child(d)
	d.free()


func test_every_track_look_sound_is_a_sound_the_bank_makes() -> void:
	for look: String in AudioDirector.TRACK_SOUNDS:
		for name: String in AudioDirector.sounds_for_look(look):
			assert_true(SoundBank.EFFECTS.has(name), "%s uses %s, which the bank does not make" % [look, name])
	assert_eq(AudioDirector.sounds_for_look("toboggan_trough")[0], "fam_ice_hiss")
	assert_eq(AudioDirector.sounds_for_look("steeple_rails")[0], "fam_hoofs")
	assert_true(AudioDirector.LAUNCH_LOOKS.has("superbike_track"), "the superbike whines at the launch")
