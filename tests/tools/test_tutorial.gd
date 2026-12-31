# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The tutorial's step runner on the real First Gates park, driven by the real
## tools through the fake view. The runner only reads the park.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var lib: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost
var tut: Tutorial


func before_each() -> void:
	lib = DefLoader.new().load_all()
	park = Park.new(lib, 7)
	park.scenario.start(park, lib.scenario(Tutorial.SCENARIO_ID))
	rig = Rig.new(park)
	host = rig.host
	tut = Tutorial.new()
	TutorialRecord.path_override = "user://dev/test_tutorial.json"


func after_each() -> void:
	SaveStore.test_write_cap = -1
	rig.free_all()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TutorialRecord.path_override))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TutorialRecord.path_override + ".bak"))
	TutorialRecord.path_override = ""


## The app can die after the old file was moved away and before the new one got
## its name.
func test_the_record_survives_a_death_between_the_renames() -> void:
	var record: TutorialRecord = TutorialRecord.new()
	record.offered = true
	assert_eq(record.save_file(), "")
	var file: String = ProjectSettings.globalize_path(TutorialRecord.path_override)
	assert_eq(DirAccess.rename_absolute(file, file + ".bak"), OK)
	assert_true(TutorialRecord.load_file().offered, "read from the old file")


func _id() -> String:
	return str(tut.step().get("id", ""))


func _look() -> void:
	tut.note("pan")
	tut.note("zoom")
	tut.update(park)


## A carousel on the marked spot, with the gates the game suggests.
func _carousel() -> Ride:
	host.start_place("ride", "carousel")
	rig.tap(Vector2i(9, 23))
	host.confirm()
	host.confirm()
	host.confirm()
	return Tutorial.flat_ride(park)


func test_the_scenario_loads_with_a_goal_and_no_deadline() -> void:
	var def: ScenarioDef = lib.scenario(Tutorial.SCENARIO_ID)
	assert_not_null(def)
	assert_eq(str(def.objective["kind"]), "guests")
	assert_true(int(def.objective["target"]) > 0, "a guest goal (the number lives in the scenario file)")
	assert_eq(int(def.objective.get("deadline_months", 0)), 0, "no deadline")
	assert_eq(UiCampaignBook.number_of(Tutorial.SCENARIO_ID), 0, "not one of the 20 campaign parks")
	assert_true(park.scenario.park_open, "the park starts open")
	for id: String in ["carousel", "junior_coaster", "burger_stall", "soft_drink_stall", "bench", "litter_bin"]:
		assert_true(RideArea.is_available(park, id), "%s can be built" % id)


func test_years_without_the_goal_never_lose() -> void:
	for i: int in 40:
		park.scenario.end_month(park)
	assert_eq(park.scenario.outcome, ScenarioState.Outcome.PLAYING)


func test_the_marked_spots_are_free_owned_grass() -> void:
	var w: World = park.world
	for y: int in range(Tutorial.RIDE_SPOT.position.y, Tutorial.RIDE_SPOT.end.y):
		for x: int in range(Tutorial.RIDE_SPOT.position.x, Tutorial.RIDE_SPOT.end.x):
			assert_true(w.is_owned(Vector2i(x, y)) and not w.has_elements(Vector2i(x, y)), "ride spot %d,%d" % [x, y])
	for t: Vector2i in Tutorial.STALL_TILES:
		assert_true(w.is_owned(t) and not w.has_elements(t), "stall spot %s" % str(t))
	for t2: Vector2i in Tutorial.ITEM_TILES:
		assert_eq(w.paths.nodes_at(t2).size(), 1, "item tile %s is on the start path" % str(t2))
	for y2: int in range(Tutorial.STATION_SPOT.position.y, Tutorial.STATION_SPOT.end.y):
		assert_true(w.is_owned(Vector2i(22, y2)), "station spot")


func test_the_usual_way_round_stays_on_the_land_with_room_to_spare() -> void:
	# A lift held a little long or a medium turn reaches past the dotted route:
	# 4 tiles round it must still be the park's land, and free of the paths.
	var w: World = park.world
	var lo: Vector2i = Tutorial.ROUTE[0]
	var hi: Vector2i = Tutorial.ROUTE[0]
	for t: Vector2i in Tutorial.ROUTE:
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	for y: int in range(lo.y - 4, hi.y + 1):
		for x: int in range(lo.x - 4, hi.x + 5):
			assert_true(w.is_owned(Vector2i(x, y)), "owned at %d,%d" % [x, y])
	for y2: int in range(lo.y - 4, Tutorial.STATION_SPOT.end.y):
		assert_true(w.paths.nodes_at(Vector2i(Tutorial.STATION_SPOT.position.x, y2)).is_empty(), "no path in the station's way at y %d" % y2)


func test_a_short_write_on_a_full_phone_keeps_the_old_record() -> void:
	var record: TutorialRecord = TutorialRecord.new()
	record.offered = true
	assert_eq(record.save_file(), "")
	record.completed = true
	SaveStore.test_write_cap = 10
	assert_eq(record.save_file(), "The tutorial record could not be saved. The device may be full.")
	SaveStore.test_write_cap = -1
	var loaded: TutorialRecord = TutorialRecord.load_file()
	assert_true(loaded.offered, "the old record is still whole")
	assert_false(loaded.completed, "the cut off write did not replace it")
	assert_false(FileAccess.file_exists(ProjectSettings.globalize_path(TutorialRecord.path_override + ".tmp")), "no temp file left")


func test_a_fresh_park_starts_at_look_around() -> void:
	tut.update(park)
	assert_eq(tut.current, 0)
	assert_eq(_id(), "look")
	tut.note("pan")
	tut.update(park)
	assert_eq(_id(), "look", "zoom is still missing")
	assert_true(bool(tut.parts(0, park)[0]["done"]))
	assert_false(bool(tut.parts(0, park)[1]["done"]))
	tut.note("zoom")
	tut.update(park)
	assert_eq(_id(), "ride")


func test_unknown_notes_are_ignored() -> void:
	tut.note("anything")
	assert_true(tut.notes.is_empty())


func test_place_connect_open_moves_through_the_steps() -> void:
	_look()
	var ride: Ride = _carousel()
	assert_not_null(ride, "the carousel was built")
	assert_true(ride.exit.x >= 0, "with its gates")
	tut.update(park)
	assert_eq(_id(), "connect")
	assert_eq(host.connect_ride(ride.id), "")
	tut.update(park)
	assert_eq(_id(), "open")
	assert_true(park.execute(RideArea.ride_open(ride.id)).ok)
	tut.update(park)
	assert_eq(_id(), "rider")


func test_a_queue_drawn_by_hand_counts_like_the_button() -> void:
	_look()
	var ride: Ride = _carousel()
	# Close the offer and draw it: queue from the entrance to the path, then the exit path.
	host.start_queue(ride.id)
	var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
	rig.drag([front, front + World.DIRS[ride.entrance_dir]])
	if RideLink.problem(park, ride) == "exit_not_connected":
		host.confirm()
	tut.update(park)
	assert_eq(RideLink.problem(park, ride), "", "connected by drawing")
	assert_eq(_id(), "open")


func test_undo_goes_back_to_the_step_that_built_it() -> void:
	_look()
	var ride: Ride = _carousel()
	assert_eq(host.connect_ride(ride.id), "")
	tut.update(park)
	assert_eq(_id(), "open")
	host.undo()
	tut.update(park)
	assert_eq(_id(), "connect", "undoing the queue goes back to connect")
	host.undo()
	host.undo()
	host.undo()
	tut.update(park)
	assert_eq(_id(), "ride", "undoing the carousel goes back to placing it")


func test_a_step_done_early_is_passed_over() -> void:
	_look()
	host.start_place("stall", "burger_stall")
	rig.tap(Tutorial.STALL_TILES[0])
	host.confirm()
	host.start_place("stall", "soft_drink_stall")
	rig.tap(Tutorial.STALL_TILES[1])
	host.confirm()
	assert_eq(park.stalls.ids.size(), 2, "both stalls built")
	assert_true(park.execute(StaffArea.staff_hire("handyman")).ok)
	assert_true(park.execute(StaffArea.staff_hire("mechanic")).ok)
	var ride: Ride = _carousel()
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	tut.note("guest_panel")
	tut.update(park)
	assert_eq(_id(), "rider")
	# The first rider: run the park until a guest gets on.
	for i: int in 6000:
		park.tick()
		if ride.riders_total > 0:
			break
	assert_true(ride.riders_total > 0, "a guest rode within 5 minutes at 1x")
	tut.update(park)
	assert_eq(_id(), "tidy", "thoughts and stalls were done already")
	assert_true(tut.parts(Tutorial.index_of("staff"), park)[0]["done"], "the staff part reads as done")


func test_an_opening_stays_done_but_a_demolished_ride_comes_back() -> void:
	_look()
	var ride: Ride = _carousel()
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	tut.update(park)
	assert_eq(_id(), "rider")
	park.execute(RideArea.ride_close(ride.id))
	tut.update(park)
	assert_eq(_id(), "rider", "closing it again does not undo the lesson")
	var r: CommandResult = park.execute(RideArea.ride_demolish(ride.id))
	for i: int in 200:
		if Tutorial.flat_ride(park) == null:
			break
		park.tick()
	if Tutorial.flat_ride(park) != null:
		fail("the carousel was not demolished: %s" % r.error)
		return
	tut.update(park)
	assert_eq(_id(), "ride")
	assert_false(tut.latched.has("open"), "the opening latch is dropped with the ride")


func test_skipping_a_step_skips_the_ones_that_need_it() -> void:
	_look()
	tut.update(park)
	assert_eq(tut.skip_step(), "ride")
	tut.update(park)
	assert_eq(_id(), "thoughts", "connect, open and rider need the ride")


func test_end_and_finish() -> void:
	tut.update(park)
	tut.end()
	assert_true(tut.step().is_empty())
	var all: Tutorial = Tutorial.new()
	for i: int in Tutorial.count():
		all.skipped[str(Tutorial.STEPS[i]["id"])] = true
	all.update(park)
	assert_true(all.finished())
	assert_true(all.step().is_empty())


func test_reading_never_changes_the_park() -> void:
	_look()
	var ride: Ride = _carousel()
	host.connect_ride(ride.id)
	var before: String = SaveStore.state_hash(park)
	for i: int in 5:
		tut.update(park)
		for k: int in Tutorial.count():
			tut.parts(k, park)
	assert_eq(SaveStore.state_hash(park), before)


func test_progress_round_trips_and_rejects_junk() -> void:
	tut.note("pan")
	tut.skipped["stalls"] = true
	tut.latched["open"] = true
	var back: Tutorial = Tutorial.new()
	back.from_dict(tut.to_dict())
	assert_eq(back.to_dict(), tut.to_dict())
	back.from_dict({"latched": ["open", "nope", 3], "skipped": "x", "notes": ["pan", "hack"], "ended": 1})
	assert_eq(back.latched.keys(), ["open"])
	assert_true(back.skipped.is_empty())
	assert_eq(back.notes.keys(), ["pan"])
	assert_false(back.ended, "a number is not true")


func test_the_record_file_keeps_progress_for_its_own_park_only() -> void:
	var record: TutorialRecord = TutorialRecord.new()
	tut.note("pan")
	tut.note("zoom")
	record.keep(park.park_seed, tut)
	record.offered = true
	assert_eq(record.save_file(), "")
	var loaded: TutorialRecord = TutorialRecord.load_file()
	assert_true(loaded.offered)
	assert_eq(loaded.park_seed, park.park_seed)
	assert_true(loaded.tutorial_for(park.park_seed).notes.has("zoom"))
	assert_true(loaded.tutorial_for(park.park_seed + 1).notes.is_empty(), "another park starts fresh")
	for junk: String in ["", "[]", "{\"format\": 1, \"park_seed\": 5}", "{\"format\": 99}", "not json", "{\"format\": 1, \"park_seed\": \"12a\"}"]:
		var bad: TutorialRecord = TutorialRecord.parse(junk)
		assert_eq(bad.park_seed, -1, "junk: %s" % junk)
	assert_true(TutorialRecord.parse("{\"format\": 99}").from_newer_game)


## The coaster the cards suggest, built with what the builder's buttons call:
## station on the marks, Up and Lift to the climb tick, flat, Right until it
## points back, Straight, Down to the ground, flat, Close circuit. It must fit
## on the park's land, close, and tick every coaster step on the way. A lift
## held one piece too long must still fit.
func test_the_suggested_coaster_fits_and_ticks_each_step() -> void:
	for extra: int in [0, 1, 2, 3]:
		before_each_coaster()
		var track: TrackTool = host.track
		track.search_at_once = true
		track._station_center = Vector2i(Tutorial.STATION_SPOT.position.x, Tutorial.STATION_SPOT.get_center().y)
		track._station_dir = Tutorial.STATION_DIR
		track.refresh()
		track.build()
		tut.update(park)
		assert_eq(_id(), "lift", "station built (lift %d more)" % extra)
		track.select("slope", 1)
		# Up turns the chain on by itself on a first climb (UX 4.15).
		if str(track.selection["modifier"]) != "lift":
			track.select("modifier", "lift")
		var coaster: Ride = Tutorial.coaster_ride(park)
		var pieces: int = 0
		while not tut.check("lift", park) and pieces < 8:
			track.build()
			pieces += 1
		for i: int in extra:
			track.build()
		assert_true(tut.check("lift", park), "climbed")
		track.select("slope", 0)
		track.build()
		tut.update(park)
		assert_eq(_id(), "drop", "levelled out (lift %d more)" % extra)
		track.select("turn", 1)
		var turns: int = 0
		while not Tutorial.turned_back(coaster) and turns < 6:
			track.build()
			turns += 1
		assert_true(Tutorial.turned_back(coaster), "turned back (lift %d more): %s" % [extra, str(track.info())])
		track.select("turn", 0)
		track.build()
		track.select("slope", -1)
		var downs: int = 0
		while downs < 10:
			var end: Dictionary = coaster.track.end_state(true)
			if int(end["slope"]) < 0 and int(end["z"]) <= coaster.track.station_z + 5:
				break
			track.build()
			downs += 1
		track.select("slope", 0)
		track.build()
		tut.update(park)
		assert_eq(_id(), "close", "down near the ground (lift %d more): %s" % [extra, str(track.info())])
		assert_eq(track.context_action(), "close")
		track.run_context()
		track.build()
		tut.update(park)
		assert_true(coaster.track.is_circuit_complete(), "closed (lift %d more): %s" % [extra, str(track.info())])
		assert_eq(_id(), "test")


## The words a part may point at: the head of each target word.
const TARGET_HEADS: PackedStringArray = ["look", "hud", "speed", "chip", "card", "popover", "bar", "confirm", "ride", "track", "manage", "hire", "mark", "flat_ride", "coaster", "guest", "drag", "design", "ready"]


func test_every_target_word_is_one_the_screen_knows() -> void:
	for step: Dictionary in Tutorial.STEPS:
		for part: Dictionary in step["parts"]:
			for word: Variant in part["targets"]:
				assert_true(TARGET_HEADS.has(str(word).get_slice(":", 0)), "%s: %s" % [str(step["id"]), str(word)])
		for word2: Variant in step.get("choice", {}).get("targets", []):
			assert_true(TARGET_HEADS.has(str(word2).get_slice(":", 0)), "%s choice: %s" % [str(step["id"]), str(word2)])


## A step that points at a ride on the map says, in its own words, how to get
## back to it once the builder, the card or the panel is gone.
func test_a_step_that_points_at_a_ride_has_its_words_for_when_the_target_is_gone() -> void:
	var with_words: int = 0
	for step: Dictionary in Tutorial.STEPS:
		var on_map: bool = false
		for part: Dictionary in step["parts"]:
			for word: Variant in part["targets"]:
				if Tutorial.GONE_WORDS.has(str(word).get_slice(":", 0)):
					on_map = true
		var id: String = str(step["id"])
		if on_map:
			with_words += 1
			assert_true(str(step.get("gone", "")).length() > 10, "%s has words for a gone target" % id)
			assert_true(str(step.get("gone_mouse", "")).contains("Click"), "%s has mouse words" % id)
			assert_false(str(step["gone"]).contains("Click"), "%s touch words say Tap" % id)
		else:
			assert_false(step.has("gone"), "%s has gone words but never points at a ride" % id)
	assert_true(with_words >= 8, "the connect, open and coaster steps have them (%d)" % with_words)


func test_gone_words_show_only_while_the_finger_is_on_the_map() -> void:
	var step: Dictionary = Tutorial.STEPS[Tutorial.index_of("test")]
	assert_eq(Tutorial.gone_text(step, "coaster", true), "Tap your coaster's station, then tap Test.")
	assert_eq(Tutorial.gone_text(step, "coaster", false), "Click your coaster's station, then click Test.")
	assert_eq(Tutorial.gone_text(step, "track:context", true), "", "the builder is open: the usual words")
	assert_eq(Tutorial.gone_text(step, "ride:test", true), "", "the panel is open: the usual words")
	assert_eq(Tutorial.gone_text(step, "", true), "")
	var look: Dictionary = Tutorial.STEPS[0]
	assert_eq(Tutorial.gone_text(look, "coaster", true), "", "a step without gone words never gets any")


## Every step that points into the builder can be picked up again from the map:
## the coaster's station, then Keep building. Test goes through its page.
func test_the_builder_steps_say_where_the_way_back_is() -> void:
	for id: String in ["lift", "drop", "close", "test"]:
		var step: Dictionary = Tutorial.STEPS[Tutorial.index_of(id)]
		for part: Dictionary in step["parts"]:
			var targets: Array = part["targets"]
			assert_true(targets.has("coaster"), "%s: %s ends on the coaster" % [id, str(part["text"])])
			assert_true(targets.find("coaster") > targets.find("track:build") if id != "test" else targets.find("coaster") > targets.find("track:context"), "%s: the builder first" % id)
			assert_true(targets.has("ride:keep") or targets.has("ride:test"), "%s: the panel's button before the map" % id)
	for id2: String in ["connect", "open"]:
		var gone: String = str(Tutorial.STEPS[Tutorial.index_of(id2)]["gone"])
		assert_true(gone.begins_with("Tap your carousel"), id2)


## Every line that speaks of a tap, a finger or a pinch has a mouse version
## that does not, for the main words, the stuck line and the gone words.
func test_every_touch_line_has_mouse_words() -> void:
	var pairs: Array = [["text", "mouse"], ["stuck", "stuck_mouse"], ["gone", "gone_mouse"]]
	var checked: int = 0
	for step: Dictionary in Tutorial.STEPS:
		for pair: Array in pairs:
			var touch: String = str(step.get(pair[0], "")).to_lower()
			if not (touch.contains("tap") or touch.contains("finger") or touch.contains("pinch")):
				continue
			checked += 1
			var id: String = "%s %s" % [str(step["id"]), str(pair[0])]
			assert_true(step.has(pair[1]), "%s has a mouse twin" % id)
			var mouse: String = str(step.get(pair[1], "")).to_lower()
			assert_false(mouse.contains("tap") or mouse.contains("finger") or mouse.contains("pinch") or mouse.contains("touch"), "%s: the mouse words say nothing of touch" % id)
			assert_true(mouse.length() > 10, id)
	assert_true(checked >= 30, "the lines were found (%d)" % checked)


func test_the_stuck_line_follows_the_device() -> void:
	var step: Dictionary = Tutorial.STEPS[Tutorial.index_of("stalls")]
	assert_eq(Tutorial.stuck_text(step, true), "Tap Build, then Food and drink.")
	assert_eq(Tutorial.stuck_text(step, false), "Click Build, then Food and drink.")
	var rider: Dictionary = Tutorial.STEPS[Tutorial.index_of("rider")]
	assert_eq(Tutorial.stuck_text(rider, false), str(rider["stuck"]), "a line with no mouse twin is the same")


func test_the_first_coaster_step_offers_a_ready_made_one() -> void:
	var step: Dictionary = Tutorial.STEPS[Tutorial.index_of("station")]
	var choice: Dictionary = step["choice"]
	assert_eq(str(choice["label"]), "Ready to ride")
	assert_eq(str(choice["action"]), "ready_coasters")
	assert_true(str(step["text"]).contains("Ready to ride"), "the words name the button")
	assert_true(str(step["mouse"]).contains("Ready to ride"))
	assert_true(str(step["text"]).contains("by hand"), "and the other way")
	var count: int = 0
	for other: Dictionary in Tutorial.STEPS:
		if other.has("choice"):
			count += 1
	assert_eq(count, 1, "one step has a choice")


## A ready made coaster is a closed circuit: the steps that build the track by
## hand are passed over, and the card goes on to Test.
func test_a_ready_made_coaster_passes_the_hand_building_steps() -> void:
	for i: int in Tutorial.index_of("station"):
		tut.skipped[str(Tutorial.STEPS[i]["id"])] = true
	tut.update(park)
	assert_eq(_id(), "station")
	var placed: int = 0
	for entry: Dictionary in DesignStore.list_designs(lib):
		var design: TrackDesign = entry["design"]
		if design.ride != "junior_coaster" or not RideArea.is_available(park, design.ride):
			continue
		host.start_design(design)
		if host.designing == null:
			continue
		var r: CommandResult = park.execute(host.designing.command())
		host.close_tool()
		if r.ok:
			placed = int(r.data.get("id", 0))
			break
	assert_ne(placed, 0, "a ready made junior coaster fits on the tutorial park")
	if placed == 0:
		return
	tut.update(park)
	for id: String in ["station", "lift", "drop", "close"]:
		assert_true(tut.is_done(Tutorial.index_of(id), park), "%s is passed over" % id)
	assert_eq(_id(), "test", "the next card is Test")


## A fresh park with every step before the coaster passed, and the builder open
## on a new junior coaster.
func before_each_coaster() -> void:
	rig.free_all()
	park = Park.new(lib, 7)
	park.scenario.start(park, lib.scenario(Tutorial.SCENARIO_ID))
	rig = Rig.new(park)
	host = rig.host
	tut = Tutorial.new()
	for i: int in Tutorial.index_of("station"):
		tut.skipped[str(Tutorial.STEPS[i]["id"])] = true
	host.start_track("junior_coaster")
	tut.update(park)
