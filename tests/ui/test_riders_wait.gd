# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Riders still aboard: the builder says it waits, on the strip where the
## player looks, asks no question first, and is ready again by itself when the
## train is empty. No button is silent: each one acts or says why.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")
const WORDS: String = "Waiting for the riders to get off."
const WAIT_CRASH_WORDS: String = "The train crashed. Clear it in the ride panel first."

var rig: Variant
var host: ToolHost
var track: TrackTool
var panel: UiTrackPanel
var park: Park
var ride: Ride
var said: Array[String] = []
var acts: Array[String] = []


func after_each() -> void:
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	Probe.reset()
	UiScale.k = 1.0
	UiButton.hint_sink = Callable()


func _open(riders: bool) -> void:
	park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3, true) + ["straight"]
	ride = Fx.layout(park, 20, 40, 0, ids, false)
	assert_not_null(ride, "built")
	ride.opened_tick = 5
	if riders:
		ride.riders = PackedInt32Array([7, 0, 0, 0])
	rig = Rig.new(park)
	host = rig.host
	host.edit_track(ride.id)
	track = host.track
	track.search_at_once = true
	var device: Array = Probe.DEVICES[1]
	Probe.use(device)
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.hint.connect(func(text: String) -> void: said.append(text))
	panel.action.connect(func(name: StringName) -> void: acts.append(str(name)))
	UiButton.hint_sink = func(text: String) -> void: said.append(text)
	panel.refresh()


func _tap(button: UiButton) -> void:
	button._press(Vector2(4, 4))
	button._release(Vector2(4, 4))


## Everything a tap on a builder button can change that the player sees.
func _snapshot() -> String:
	return "%s|%d|%d|%d|%s|%s|%s" % [str(track.selection), ride.track.segments.size(), panel.open_cards().size(), int(panel.has_tray()), str(rig.notices.size()), str(track.at_front), str(host.follow)]


func test_the_strip_says_it_waits_and_stays() -> void:
	_open(true)
	assert_eq(panel.strip.label, WORDS)
	assert_eq(panel.strip.icon, &"info", "not a refusal mark")
	assert_eq(track.waiting_words(), WORDS)
	assert_false(bool(track.readout()["ok"]))


func test_demolish_asks_no_question_while_riders_are_aboard() -> void:
	_open(true)
	var demolish: UiButton = panel.controls[&"demolish_last"]
	var pieces: int = ride.track.segments.size()
	assert_true(demolish.disabled, "off")
	assert_eq(demolish.reason, WORDS)
	_tap(demolish)
	assert_eq(panel.open_cards().size(), 0, "no Continue question")
	assert_eq(ride.track.segments.size(), pieces, "nothing taken off")
	assert_true(said.has(WORDS), "the tap says why")
	# The tool itself also asks nothing and says the words.
	said.clear()
	panel._demolish_last(demolish)
	assert_eq(panel.open_cards().size(), 0)
	assert_eq(ride.track.segments.size(), pieces)


func test_it_is_ready_by_itself_when_the_riders_have_left() -> void:
	_open(true)
	var build: UiButton = panel.controls[&"build"]
	assert_true(build.disabled)
	assert_eq(build.reason, WORDS)
	ride.riders = PackedInt32Array([0, 0, 0, 0])
	panel._process(0.0)
	assert_ne(panel.strip.label, WORDS, "the strip moves on")
	assert_false(build.disabled, "Build is ready: %s" % build.reason)
	var demolish: UiButton = panel.controls[&"demolish_last"]
	assert_false(demolish.disabled, "Demolish is ready")
	_tap(demolish)
	assert_eq(panel.open_cards().size(), 1, "the 50% question comes now")
	assert_false(panel.is_processing(), "no longer looking each frame")


func test_undo_says_it_waits_and_wakes_up() -> void:
	_open(false)
	assert_true(track.build(), "something to undo")
	var undo: UiButton = panel.controls[&"undo"]
	assert_false(undo.disabled, "a plain undo works")
	ride.riders = PackedInt32Array([7, 0, 0, 0])
	panel.refresh()
	assert_true(undo.disabled)
	assert_eq(undo.reason, WORDS)
	ride.riders = PackedInt32Array([0, 0, 0, 0])
	panel._process(0.0)
	assert_false(undo.disabled, "Undo is ready again: %s" % undo.reason)


func test_every_button_acts_or_says_why_with_riders_aboard() -> void:
	_open(true)
	_walk()


## Taps every visible button of the builder: each one acts or says why.
func _walk() -> void:
	var names: Array = panel.controls.keys()
	assert_true(names.size() > 10, "the walk has buttons")
	for id: Variant in names:
		var button: UiButton = panel.controls[id]
		if button == null or not button.visible:
			continue
		said.clear()
		acts.clear()
		var before: String = _snapshot()
		var notices: int = rig.notices.size()
		_tap(button)
		var after: String = _snapshot()
		# Follow only moves the camera: it never meets a rider.
		var did: bool = id == &"follow" or before != after or not said.is_empty() or not acts.is_empty() or rig.notices.size() > notices or button.active
		if button.disabled:
			assert_false(button.reason.is_empty(), "%s is off and says why" % id)
			assert_false(said.is_empty(), "%s: the tap on it says why" % id)
		else:
			assert_true(did, "%s: the tap does something" % id)
		panel.close_tray()
		panel.free_cards()
		track.refresh()
		panel.refresh()


func test_paused_the_strip_says_to_press_play_and_play_is_the_orange_button() -> void:
	_open(true)
	host.is_paused = true
	panel.refresh()
	assert_eq(track.waiting_kind(), TrackTool.Wait.PAUSED)
	var words: String = "Riders are on the train. Tap Play so they can get off."
	assert_eq(str(track.readout()["line1"]), words)
	assert_true(panel.strip.label.begins_with("Riders are on the train"), panel.strip.label)
	var play: UiButton = panel.controls[&"pause"]
	assert_eq(play.look, UiButton.Look.PRIMARY, "Play draws the eye")
	assert_true(panel.controls[&"build"].disabled)
	assert_eq(panel.controls[&"build"].reason, words)
	_walk()
	# On Windows it is a click.
	UiScale.touch_override = 0
	panel.refresh()
	assert_eq(str(track.readout()["line1"]), "Riders are on the train. Click Play so they can get off.")
	# Play is pressed: the game runs, and the wait is the plain one.
	host.is_paused = false
	panel._process(0.0)
	assert_eq(track.waiting_kind(), TrackTool.Wait.RIDERS)
	assert_eq(str(track.readout()["line1"]), WORDS)
	assert_eq(play.look, UiButton.Look.NORMAL, "Play is quiet again")


func test_an_empty_train_still_moving_says_so_and_paused_says_play() -> void:
	_open(false)
	assert_true(ride.track.trains.size() > 0, "the fixture has a train")
	ride.track.trains[0].speed = 3.0
	panel.refresh()
	assert_eq(track.waiting_kind(), TrackTool.Wait.TRAIN)
	assert_eq(panel.strip.label, "Waiting for the train to stop.")
	assert_true(panel.controls[&"build"].disabled)
	host.is_paused = true
	panel.refresh()
	assert_eq(str(track.readout()["line1"]), "The train is still moving. Tap Play so it can stop.")
	assert_eq(panel.controls[&"pause"].look, UiButton.Look.PRIMARY)
	_walk()
	ride.track.trains[0].speed = 0.0
	panel._process(0.0)
	assert_eq(track.waiting_kind(), TrackTool.Wait.NONE)
	assert_false(panel.controls[&"build"].disabled)


func test_a_broken_down_ride_says_a_mechanic_has_to_fix_it() -> void:
	_open(true)
	ride.state = Ride.State.BROKEN
	panel.refresh()
	assert_eq(track.waiting_kind(), TrackTool.Wait.BROKEN)
	# Nobody is hired: the words say to hire a mechanic.
	assert_eq(str(track.readout()["line1"]), TrackTool.broken_hire_words(park))
	assert_false(panel.controls[&"context"].disabled, "the hire button works while the builder waits")
	assert_true(panel.controls[&"context"].label.begins_with("Hire a mechanic"), panel.controls[&"context"].label)
	assert_eq(panel.controls[&"build"].reason, TrackTool.broken_hire_words(park))
	assert_ne(panel.controls[&"pause"].look, UiButton.Look.PRIMARY, "Play does not help here")
	_walk()
	# With a mechanic on the staff, it waits for the mechanic.
	var mechanic: StaffMember = StaffMember.new()
	mechanic.id = 1
	mechanic.kind = "mechanic"
	park.staff.by_id[1] = mechanic
	park.staff.ids.append(1)
	panel.refresh()
	assert_eq(str(track.readout()["line1"]), TrackTool.WAIT_BROKEN)
	assert_eq(panel.controls[&"build"].reason, TrackTool.WAIT_BROKEN)
	# Paused or not, the cause is the breakdown.
	host.is_paused = true
	assert_eq(track.waiting_kind(), TrackTool.Wait.BROKEN)


## Every state TrackArea._editable refuses has words, and the same state is the
## one the builder waits on. Walks the refusals the check gives.
func test_the_builder_waits_exactly_when_the_check_refuses_the_track() -> void:
	_open(false)
	var cases: Array = []
	var make: Callable = func(setup: Callable) -> void:
		ride.state = Ride.State.CLOSED
		ride.riders = PackedInt32Array([0, 0, 0, 0])
		for train: TrackTrain in ride.track.trains:
			train.frozen = false
			train.speed = 0.0
		setup.call()
		var refused: bool = not park.check(TrackArea.track_remove_last(ride.id, true)).ok
		var kind: int = track.waiting_kind()
		cases.append([refused, kind])
		if refused:
			assert_ne(kind, TrackTool.Wait.NONE, "refused, so the builder says why: %d" % kind)
			assert_false(track.waiting_words().is_empty())
	make.call(func() -> void: pass)
	make.call(func() -> void: ride.riders = PackedInt32Array([7, 0, 0, 0]))
	make.call(func() -> void: ride.track.trains[0].speed = 2.0)
	make.call(func() -> void: ride.track.trains[0].frozen = true)
	make.call(func() -> void: ride.state = Ride.State.OPEN)
	make.call(func() -> void: ride.state = Ride.State.BROKEN)
	make.call(func() -> void: ride.state = Ride.State.CRASHED)
	assert_eq(cases.size(), 7)
	assert_false(cases[0][0], "the plain ride is free")
	assert_eq(cases[0][1], TrackTool.Wait.NONE)
	assert_eq(cases[3][1], TrackTool.Wait.STOPPED, "a train stopped by a fault has its own words")
	assert_eq(cases[4][1], TrackTool.Wait.OPEN)
	assert_eq(track.waiting_words() , WAIT_CRASH_WORDS, "last case: crashed")


func test_a_crashed_train_says_to_clear_it_first() -> void:
	_open(true)
	ride.state = Ride.State.CRASHED
	panel.refresh()
	assert_eq(track.waiting_kind(), TrackTool.Wait.CRASHED)
	assert_eq(str(track.readout()["line1"]), TrackTool.WAIT_CRASHED)
	assert_true(panel.controls[&"demolish_last"].disabled)
	assert_eq(panel.controls[&"demolish_last"].reason, TrackTool.WAIT_CRASHED)
	_walk()
	# The ride is cleared: the builder is free again by itself.
	ride.state = Ride.State.CLOSED
	ride.riders = PackedInt32Array([0, 0, 0, 0])
	panel._process(0.0)
	assert_eq(track.waiting_kind(), TrackTool.Wait.NONE)
	assert_false(panel.controls[&"build"].disabled)


func test_the_actions_the_builder_runs_say_the_words_and_change_nothing() -> void:
	_open(true)
	var pieces: int = ride.track.segments.size()
	track.demolish_last()
	assert_false(track.build())
	track.select("modifier", "lift")
	track.run_context()
	track.start_test()
	assert_eq(ride.track.segments.size(), pieces, "the track is as it was")
	var count: int = 0
	for text: String in rig.notices:
		if text == WORDS:
			count += 1
	assert_true(count >= 4, "each one said it: %d" % count)


func test_a_train_stopped_by_a_fault_lets_a_test_run_bring_the_trains_home() -> void:
	park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3, true) + ["straight"]
	ride = Fx.layout(park, 20, 40, 0, ids, true)
	assert_not_null(ride, "built")
	if ride == null or not ride.track.is_circuit_complete():
		fail("a closed circuit is needed")
		return
	ride.state = Ride.State.CLOSED
	ride.track.trains[0].frozen = true
	ride.track.hazard = TrackRide.Hazard.STALLED
	rig = Rig.new(park)
	host = rig.host
	host.edit_track(ride.id)
	track = host.track
	var device: Array = Probe.DEVICES[1]
	Probe.use(device)
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.hint.connect(func(text: String) -> void: said.append(text))
	panel.action.connect(func(name: StringName) -> void: acts.append(str(name)))
	UiButton.hint_sink = func(text: String) -> void: said.append(text)
	panel.refresh()
	assert_eq(track.waiting_kind(), TrackTool.Wait.STOPPED)
	assert_eq(str(track.readout()["line1"]), "A train stopped on the track. Run a test to bring the trains home.")
	assert_true(panel.controls[&"build"].disabled)
	assert_true(panel.controls[&"demolish_last"].disabled)
	var test_button: UiButton = panel.controls[&"context"]
	assert_eq(track.context_action(), "test")
	assert_false(test_button.disabled, "Test is on: %s" % test_button.reason)
	# Every other button is refused with a reason (the walk would press Test too).
	for id: StringName in [&"build", &"demolish_last", &"undo"]:
		assert_true(panel.controls[id].disabled and not panel.controls[id].reason.is_empty(), str(id))
	test_button.pressed.emit()
	assert_eq(ride.state, Ride.State.TESTING, "the test runs")
	for train: TrackTrain in ride.track.trains:
		assert_false(train.frozen, "the trains are home again")
