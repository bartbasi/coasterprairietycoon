# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Undo the fix: the park engineer's whole job taken back in one step, for a
## repair and for a calming. The track comes back piece for piece with trains,
## name, colors and gates as they were, every cent comes back, the fee too, and the button is gone once something else was done.

const Cases: GDScript = preload("res://tests/ui/engineer_cases.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var nodes: Array[Node] = []
var park: Park
var ride: Ride
var screen: UiParkScreen


func before_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.forget_engineered()
	UiParkScreen.saving_enabled = false
	UiScale.touch_override = 1
	UiScale.k = 2.0


func after_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.forget_engineered()
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiScale.touch_override = -1
	UiScale.k = 1.0


## The ride's track and gates as a dictionary, to compare piece for piece.
func _shape(r: Ride) -> Dictionary:
	var d: Dictionary = r.track.to_dict()
	return {"front": d["front"], "back": d["back"], "trains": d["trains"], "cars": d["cars"], "lift": d["lift_speed"],
		"launch": d["launch_speed"], "drive": d["drive_speed"], "station": d["station"], "name": r.name, "paint": r.paint,
		"entrance": r.entrance, "exit": r.exit, "join": r.join_node, "exit_node": r.exit_node, "queue": r.queue_nodes,
		"price": r.price, "paid": r.paid}


## A park with a ride the engineer can work on ("repair": a failed test,
## "calm": a pass that suits nobody), joined to the paths, named and painted by
## the player.
func _open(which: String) -> void:
	if which == "repair":
		var case: Array = Cases.curve_case()
		park = case[0]
		ride = case[1]
	else:
		park = Fx.park(96)
		park.finance.add(park, "L01", 100000000)
		var ids: Array = ["straight"] + Fx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
		ride = Fx.layout(park, 30, 40, 0, ids, true, true, "looping_coaster")
		Fx.run_test(park, ride.id)
	screen = nodes_add(UiParkScreen.new()) as UiParkScreen
	assert_eq(screen.start_test(park.defs, null, park), "")
	screen.set_speed(0)
	screen.tools.connect_ride(ride.id)
	ride.name = "My Rocket"
	ride.paint = PackedInt32Array([2, 5, 1, 3])
	ride.price = 400
	ride.price_set_by_player = true


func nodes_add(node: Node) -> Node:
	nodes.append(node)
	return node


## The engineer does the job through the screen, as the button would.
func _job() -> Dictionary:
	UiEngineerDesk.work(park, ride.id, true)
	var plan: Dictionary = UiEngineerDesk.plan(park, ride.id)
	assert_false(plan.is_empty(), UiEngineerDesk.why(park, ride.id))
	var cash: int = park.finance.cash
	screen.engineer_fix(ride.id)
	return {"plan": plan, "cash": cash}


## What the undo of the newest entry does with the fee: -fee gives it back.
func _undo_fee() -> int:
	var entry: Dictionary = screen.tools._undo[screen.tools._undo.size() - 1]
	return int((entry["inverse"][0] as Dictionary).get("fee", 0))


func _check_job_taken_back(which: String) -> void:
	_open(which)
	var before: Dictionary = _shape(ride)
	var job: Dictionary = _job()
	var plan: Dictionary = job["plan"]
	assert_ne(_shape(ride), before, "the engineer changed the track")
	assert_false(UiEngineerDesk.fix_of(park, ride.id).is_empty(), "the job can be taken back")
	var fee: int = int(plan["fee"])
	var cash_with_job: int = park.finance.cash
	assert_true(fee > 0, "the job has a fee")
	assert_eq(_undo_fee(), -fee, "the undo gives the fee back")
	# The test the job started runs: the ride is not open, the job still stands.
	assert_eq(ride.state, Ride.State.TESTING)
	Fx.run_test(park, ride.id)
	assert_eq(ride.state, Ride.State.CLOSED, "the test ended")
	assert_false(UiEngineerDesk.fix_of(park, ride.id).is_empty(), "a test does not change the track")
	var one: bool = screen.tools.can_undo()
	assert_true(one)
	screen.undo_engineer_fix(ride.id)
	var back: Dictionary = _shape(ride)
	for key: String in before:
		assert_eq(back[key], before[key], "as before the job: " + key)
	assert_eq(ride.state, Ride.State.CLOSED)
	assert_true(UiEngineerDesk.fix_of(park, ride.id).is_empty(), "the button is gone")
	assert_eq(park.finance.cash, cash_with_job + int(plan["cost"]), "every cent comes back, the fee too")


func test_a_repair_is_taken_back_whole_with_the_test_done() -> void:
	_check_job_taken_back("repair")


func test_a_calming_is_taken_back_whole_with_the_test_done() -> void:
	_check_job_taken_back("calm")


func test_the_button_stops_a_test_the_job_started_and_takes_the_job_back() -> void:
	for which: String in ["repair", "calm"]:
		_open(which)
		var before: Dictionary = _shape(ride)
		_job()
		assert_eq(ride.state, Ride.State.TESTING, "%s: the job started a test" % which)
		# The normal Undo refuses while the train runs.
		screen.tools.undo()
		assert_ne(_shape(ride), before, "%s: not taken back under a running train" % which)
		screen.undo_engineer_fix(ride.id)
		assert_eq(ride.state, Ride.State.CLOSED, "%s: the test is stopped" % which)
		assert_eq(_shape(ride), before, "%s: and the track is as it was" % which)
		for node: Node in nodes:
			if is_instance_valid(node):
				node.free()
		nodes.clear()
		UiEngineerDesk.reset()


func test_the_card_after_the_job_says_what_the_money_does_before_the_press() -> void:
	for which: String in ["repair", "calm"]:
		_open(which)
		var job: Dictionary = _job()
		var _undo_fee_of_note: int = _undo_fee()
		Fx.run_test(park, ride.id)
		var card: UiTestCard = nodes_add(UiTestCard.new(park, ride, false)) as UiTestCard
		var button: UiButton = card.find_child("UndoFixButton", true, false) as UiButton
		assert_not_null(button, "%s: Undo the fix on the card" % which)
		if button == null:
			continue
		assert_eq(button.label, "Undo the fix")
		assert_true(button.custom_minimum_size.y >= UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5, "%s: 48 dp" % which)
		assert_ne(button.look, UiButton.Look.PRIMARY, "%s: quiet, the main button stays the main one" % which)
		var note: Label = card.find_child("UndoFixNote", true, false) as Label
		assert_not_null(note)
		# The note says what the undo really does with the fee.
		var fee: int = int(job["plan"]["fee"])
		var fee_back: int = maxi(0, -_undo_fee_of_note)
		assert_eq(fee_back, UiEngineerDesk.fix_of(park, ride.id)["fee_back"])
		assert_true(note.text.begins_with("Puts the track back as it was."), note.text)
		if fee > fee_back:
			assert_true(note.text.contains("The %s fee stays paid." % UiKit.money(fee - fee_back)), note.text)
		else:
			assert_false(note.text.contains("stays paid"), note.text)
		var back: int = int(job["plan"]["cost"]) - fee + fee_back
		if back > 0:
			assert_true(note.text.contains("You get %s back." % UiKit.money(back)), note.text)
		elif back < 0:
			assert_true(note.text.contains("It costs %s." % UiKit.money(-back)), note.text)
		var asked: Array[int] = []
		card.undo_fix_requested.connect(func(id: int) -> void: asked.append(id))
		button.pressed.emit()
		assert_eq(asked, [ride.id])
		for node: Node in nodes:
			if is_instance_valid(node):
				node.free()
		nodes.clear()
		UiEngineerDesk.reset()


func test_no_button_on_a_card_for_a_ride_the_engineer_never_touched() -> void:
	_open("calm")
	var card: UiTestCard = nodes_add(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_null(card.find_child("UndoFixButton", true, false))


func test_the_button_is_gone_when_something_else_was_built_since() -> void:
	for how: String in ["same ride", "elsewhere", "undone"]:
		_open("repair")
		_job()
		Fx.run_test(park, ride.id)
		assert_false(UiEngineerDesk.fix_of(park, ride.id).is_empty())
		match how:
			"same ride":
				screen.tools.run(TrackArea.track_speed(ride.id, "lift", TrackArea.speed_limits(ride.def, "lift").x), "Slower lift", ride.id)
			"elsewhere":
				var laid: CommandResult = screen.tools.run(WorldArea.path_place([[3, 3, 0, -1]], PathNode.KIND_PATH, "paved"), "Path", 0)
				assert_true(laid.ok, "a path is laid: %s %s" % [laid.error, laid.data])
			"undone":
				screen.tools.undo()
		assert_true(UiEngineerDesk.fix_of(park, ride.id).is_empty(), "%s: no longer one step" % how)
		var card: UiTestCard = nodes_add(UiTestCard.new(park, ride, false)) as UiTestCard
		assert_null(card.find_child("UndoFixButton", true, false), "%s: no button" % how)
		# Pressing what is left of it does nothing to the track.
		var shape: Dictionary = _shape(ride)
		screen.undo_engineer_fix(ride.id)
		assert_eq(_shape(ride), shape, "%s: nothing is undone" % how)
		for node: Node in nodes:
			if is_instance_valid(node):
				node.free()
		nodes.clear()
		UiEngineerDesk.reset()


func test_the_button_is_gone_when_the_ride_opens_or_the_park_is_loaded_again() -> void:
	_open("calm")
	_job()
	Fx.run_test(park, ride.id)
	assert_false(UiEngineerDesk.fix_of(park, ride.id).is_empty())
	# Loaded again: a new screen for the park starts with nothing to undo.
	var again: UiParkScreen = nodes_add(UiParkScreen.new()) as UiParkScreen
	assert_eq(again.start_test(park.defs, null, park), "")
	assert_true(UiEngineerDesk.fix_of(park, ride.id).is_empty(), "a loaded park has no undo stack")
	# Open ride.
	_open("calm")
	_job()
	Fx.run_test(park, ride.id)
	ride.state = Ride.State.OPEN
	assert_true(UiEngineerDesk.fix_of(park, ride.id).is_empty(), "no undo of a track a ride runs on")
