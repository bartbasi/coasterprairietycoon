# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Which simulation events make a sound, and the story ride's five scenes in the ride camera.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## Event kind to the sound it makes. Soft ones that must never be harsh are "refuse" and "clunk".
const EVENTS: Dictionary[String, String] = {
	"scenario.won": "fanfare_big", "scenario.lost": "lose", "scenario.milestone": "goal",
	"ride.opened": "opened", "park.opened": "opened", "ride.repaired": "repaired",
	"staff.hired": "hired", "staff.trained": "trained", "vip.arrived": "vip", "ride.broke": "clunk",
	"ride.test_passed": "rise", "ride.test_failed": "refuse", "ride.cut_off": "refuse",
	"finance.cash_negative": "refuse", "park.loan_taken": "cash", "park.loan_repaid": "cash",
	"park.research_done": "research", "world.item_broken": "broken", "world.item_repaired": "repaired",
}


func _director() -> AudioDirector:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	for name: String in SoundBank.EFFECTS:
		d.sounds[name] = AudioStreamWAV.new()
	return d


func test_every_event_that_a_player_would_notice_has_a_sound() -> void:
	for kind: String in EVENTS:
		var d: AudioDirector = _director()
		d._on_event(kind, {})
		assert_eq(d.last_ui_sound, EVENTS[kind], kind)
		d.free()


func test_events_that_would_nag_stay_silent() -> void:
	for kind: String in ["money.spent", "guest.thought", "park.weather_changed", "ride.closed"]:
		var d: AudioDirector = _director()
		d._on_event(kind, {})
		assert_eq(d.last_ui_sound, "", kind + " is silent")
		d.free()


func test_repairs_do_not_chatter() -> void:
	var d: AudioDirector = _director()
	d._on_event("world.item_repaired", {})
	assert_eq(d.last_ui_sound, "repaired")
	d.last_ui_sound = ""
	d._on_event("world.item_repaired", {})
	assert_eq(d.last_ui_sound, "", "a second repair at once is quiet")
	d.free()


func test_the_story_ride_plays_its_scenes_as_the_car_comes_to_them() -> void:
	var lib: DefLibrary = Fx.library()
	var p: Park = Fx.park(64)
	var ids: Array = Fx.times("straight", 16)
	var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, "story_ride")
	assert_not_null(r, "story ride laid out")
	if r == null or lib == null:
		return
	var d: AudioDirector = _director()
	d.show_park(p)
	p.rides.start_test(p, r, false)
	var heard: Array[String] = []
	for i: int in 1500:
		p.tick()
		p.events.drain()
		d._clock += 0.05
		d._story_in_cab(r, r.track, 0)
		if d.last_shot.begins_with("story_") and (heard.is_empty() or heard[heard.size() - 1] != d.last_shot):
			heard.append(d.last_shot)
			if d.last_shot == "story_lanterns":
				break
	print("audio: the story ride played %s" % str(heard))
	assert_true(heard.size() >= 3, "at least three scenes sounded, got %d" % heard.size())
	var order: Array[String] = ["story_dragon", "story_moon", "story_tea", "story_boat", "story_lanterns"]
	var last_i: int = -1
	for name: String in heard:
		var at: int = order.find(name)
		assert_true(at >= last_i, "%s came out of order" % name)
		last_i = at
	d.free()


func _play(d: AudioDirector, kind: String, data: Dictionary) -> void:
	d.last_ui_sound = ""
	d._on_event(kind, data)


func test_the_win_is_a_fanfare_with_a_crowd_and_the_music_steps_back() -> void:
	var d: AudioDirector = _director()
	_play(d, "scenario.won", {})
	assert_eq(d.last_ui_sound, "fanfare_big")
	assert_eq(d._later.size(), 2, "two cheers are on their way")
	assert_eq(String(d._later[0][2]), "cheer")
	assert_near(d._fanfare_duck, 1.0, 0.001, "the music steps back")
	# The card asks for the old win sound three seconds later. It is left out.
	d._clock = 3.0
	d.last_ui_sound = ""
	d.play_ui("win")
	assert_eq(d.last_ui_sound, "", "one fanfare, not two")
	d._clock = 20.0
	d.play_ui("win")
	assert_eq(d.last_ui_sound, "win", "later it plays again")
	d._run_later()
	assert_eq(d._later.size(), 0, "the cheers were played")
	d.free()


func test_a_lost_park_is_two_gentle_notes_and_no_buzz() -> void:
	var d: AudioDirector = _director()
	_play(d, "scenario.lost", {})
	assert_eq(d.last_ui_sound, "lose")
	d.last_ui_sound = ""
	d.play_ui("refuse")
	assert_eq(d.last_ui_sound, "", "the card's refusal is left out")
	d.free()


func test_firsts_get_a_small_fanfare_and_the_rest_do_not() -> void:
	var d: AudioDirector = _director()
	_play(d, "ride.opened", {"ride": 4})
	assert_eq(d.last_ui_sound, "fanfare_small", "the first opening of a ride")
	_play(d, "ride.opened", {"ride": 4})
	assert_eq(d.last_ui_sound, "opened", "the second is news")
	_play(d, "ride.opened", {"ride": 5})
	assert_eq(d.last_ui_sound, "fanfare_small", "another ride, its first")
	_play(d, "ride.test_passed", {"ride": 4})
	assert_eq(d.last_ui_sound, "fanfare_small", "the first pass of a test")
	_play(d, "ride.test_passed", {"ride": 4})
	assert_eq(d.last_ui_sound, "rise")
	d.play_ui("connect")
	assert_eq(d.last_ui_sound, "fanfare_small", "the first queue joined")
	d.play_ui("connect")
	assert_eq(d.last_ui_sound, "connect")
	assert_true(d._fanfare_duck < 1.0, "a small one steps the music back less")
	d.free()


func test_a_row_of_walls_rises_one_tone_per_piece() -> void:
	var d: AudioDirector = _director()
	for i: int in 8:
		_play(d, "world.item_built", {"def": "fair_wall_plank"})
	assert_eq(d._later.size(), 8, "a tone for each piece")
	var last: float = 0.0
	for item: Array in d._later:
		assert_eq(String(item[2]), "piece")
		assert_true(float(item[4]) > last, "each is higher than the one before")
		last = float(item[4])
	assert_true(float(d._later[7][0]) - float(d._later[0][0]) < 0.6, "and quick")
	# A new row after a pause starts from the bottom again.
	d._later.clear()
	d._clock = 30.0
	_play(d, "world.item_built", {"def": "fair_wall_plank"})
	assert_near(float(d._later[0][4]), 1.0, 0.001)
	d.free()


func test_roof_door_trees_paint_and_paths_have_their_own_sounds() -> void:
	var table: Dictionary[String, String] = {
		"fair_roof_canopy": "roof_set", "fair_wall_door": "door_knock", "castle_wall_gate": "door_knock",
		"fair_tree_cone": "paint_pop", "bush_round": "paint_pop",
	}
	for def_id: String in table:
		var d: AudioDirector = _director()
		_play(d, "world.scenery_built", {"def": def_id})
		assert_eq(d.last_ui_sound, table[def_id], def_id)
		d.free()
	var e: AudioDirector = _director()
	_play(e, "world.paths_built", {"count": 3})
	assert_eq(e.last_ui_sound, "swap_click")
	_play(e, "land.painted", {"tiles": 4})
	assert_eq(e.last_ui_sound, "paint_pop")
	# A drag of many trees does not chatter.
	var n: int = 0
	e._clock = 50.0
	for i: int in 10:
		e.last_ui_sound = ""
		e._on_event("world.scenery_built", {"def": "fair_tree_cone"})
		if e.last_ui_sound != "":
			n += 1
	assert_eq(n, 1, "one pop inside the rest")
	e.free()


func test_building_stays_quiet_while_a_park_is_loading() -> void:
	var d: AudioDirector = _director()
	d._settle = 2.0
	_play(d, "world.item_built", {"def": "fair_wall_plank"})
	_play(d, "world.paths_built", {})
	assert_eq(d._later.size(), 0)
	assert_eq(d.last_ui_sound, "")
	d.free()


func test_notices_undo_build_and_a_soft_refusal() -> void:
	var d: AudioDirector = _director()
	d.notice("Undone: a wall. 12 back.", true)
	assert_eq(d.last_ui_sound, "undo_back")
	d.notice("Entrance and exit placed.", true)
	assert_eq(d.last_ui_sound, "build")
	d.notice("Not enough cash.", false)
	assert_eq(d.last_ui_sound, "soft_no")
	d.free()


func test_the_night_has_a_bed_under_every_weather_and_an_owl_in_the_deep() -> void:
	var d: AudioDirector = _director()
	var park: Park = Fx.park(64)
	d._park = park
	d.night_override = 0.0
	d._plan_ambient()
	assert_near(d._amb_target[AudioDirector.AMB_NIGHT], 0.0, 0.001, "none by day")
	d.night_override = 1.0
	d._plan_ambient()
	assert_true(d._amb_target[AudioDirector.AMB_NIGHT] > 0.8, "a full bed at night")
	park.weather.kind = Weather.Kind.STORM
	d._plan_ambient()
	assert_true(d._amb_target[AudioDirector.AMB_NIGHT] > 0.8, "and in a storm")
	assert_eq(AudioDirector.AMB_STREAMS[AudioDirector.AMB_NIGHT], "night_air")
	park.weather.kind = Weather.Kind.SUNNY
	d._owl_wait = 0.0
	d.shot_count = 0
	d._run_owl(1.0)
	assert_eq(d.last_shot, "owl", "an owl calls on a clear deep night")
	d._owl_wait = 0.0
	d.night_override = 0.2
	d.last_shot = ""
	d._run_owl(1.0)
	assert_eq(d.last_shot, "", "none at dusk")
	d.free()
