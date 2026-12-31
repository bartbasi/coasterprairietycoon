# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Small faults found by finger on the ride page, the loan card and the
## builder strip: Trains Plus that is grey with a reason, a page that
## changes with its news, a bigger borrow step, a strip that goes to the
## short block brake.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Short: GDScript = preload("res://tests/tools/test_track_short_block.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var park: Park
var rig: Variant
var host: ToolHost
var nodes: Array[Node] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fx.park(96)
	rig = Rig.new(park)
	host = rig.host
	TrackTool.hold_told = false


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	rig.free_all()
	TrackTool.hold_told = false


func _ride_panel(id: int) -> UiRidePanel:
	host.view = null
	var p: UiRidePanel = UiRidePanel.new(id, park, host)
	nodes.append(p)
	p.refresh()
	return p


## A closed coaster with no block brake: one train only.
func _one_train_ride() -> Ride:
	var r: Ride = Fx.layout(park, 30, 30, 0, ["straight", "straight", "straight"], true)
	assert_not_null(r, "a closed loop")
	return r


func test_trains_plus_is_grey_with_the_reason_when_the_track_takes_no_more() -> void:
	var r: Ride = _one_train_ride()
	if r == null:
		return
	assert_true(r.track.type_trains_max() > 1, "the type allows more trains")
	assert_eq(r.track.max_trains(), 1, "this track takes one")
	var p: UiRidePanel = _ride_panel(r.id)
	assert_true(p._op_trains._plus.disabled, "Plus is grey")
	var note: Label = p.find_child("TrainsNote", true, false) as Label
	assert_not_null(note)
	assert_true(note.visible, "the reason shows beside it")
	assert_true(note.text.begins_with("More trains need a block brake."), note.text)
	assert_true(note.text.contains("most it can run now is %d" % r.track.max_trains()), note.text)
	assert_eq(p._op_trains._plus.reason, note.text, "a tap says the same words")


func test_a_track_with_a_block_brake_takes_a_second_train_and_plus_is_on() -> void:
	var r: Ride = Short.layout(park, 1)
	assert_not_null(r)
	if r == null:
		return
	assert_true(r.track.max_trains() >= 2)
	var p: UiRidePanel = _ride_panel(r.id)
	assert_false(p._op_trains._plus.disabled)
	var note: Label = p.find_child("TrainsNote", true, false) as Label
	assert_false(note.visible)
	p._op_trains._plus.pressed.emit()
	assert_eq(r.track.train_count, 2, "one tap, one more train")


func test_no_enabled_stepper_end_answers_with_the_generic_line() -> void:
	for r: Ride in [_one_train_ride(), Short.layout(park, 1, 30, 70)]:
		if r == null:
			continue
		var p: UiRidePanel = _ride_panel(r.id)
		var t: TrackRide = r.track
		var ends: Array[Dictionary] = [
			{"on": not p._op_trains._plus.disabled, "cmd": TrackArea.track_trains(r.id, t.train_count + 1, t.cars)},
			{"on": not p._op_cars._plus.disabled, "cmd": TrackArea.track_trains(r.id, mini(t.train_count, t.max_trains_with(t.cars + 1)), t.cars + 1)},
		]
		for end: Dictionary in ends:
			if bool(end["on"]):
				var res: CommandResult = park.check(end["cmd"])
				assert_ne(res.error, "bad_value", "an enabled end would say 'not allowed'")


func test_the_page_changes_with_the_news_not_on_the_next_slow_refresh() -> void:
	var r: Ride = Short.layout(park, 1)
	assert_not_null(r)
	if r == null:
		return
	var p: UiRidePanel = _ride_panel(r.id)
	park.rides.start_test(park, r, false)
	p._process(0.0)
	assert_eq(p._state_label.text, UiText.state_word(Ride.State.TESTING), "testing while it tests")
	var n: int = 0
	while n < 20 * 900 and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	assert_ne(r.state, Ride.State.TESTING)
	p._process(0.0)
	assert_eq(p._state_label.text, UiText.state_word(r.state), "the word follows at once")
	assert_false(p._note.text == "Needs a new test." and not r.needs_test)


# Borrowing ----------------------------------------------------------------------

func _loan_park() -> Park:
	var p: Park = Fx.park(96)
	p.finance.enabled = true
	p.finance.max_loan = 5_000_000
	p.finance.loan_rate = 600
	p.finance.cash = -20_300
	return p


func test_the_loan_card_has_a_bigger_step_within_the_limit() -> void:
	var p: Park = _loan_park()
	var card: UiLoanCard = UiLoanCard.new(p)
	nodes.append(card)
	card.refresh(true)
	assert_eq(card.big_amount(), Finance.LOAN_STEP * 10)
	var more: UiButton = card.find_child("BorrowMore", true, false) as UiButton
	assert_not_null(more, "a bigger step")
	assert_eq(more.label, "Borrow $10,000")
	var before: int = p.finance.loan
	more.pressed.emit()
	assert_eq(p.finance.loan, before + Finance.LOAN_STEP * 10, "one tap borrows ten steps")
	# Near the limit the step is what is left, and none when one step is all.
	p.finance.loan = p.finance.max_loan - Finance.LOAN_STEP * 4
	assert_eq(card.big_amount(), Finance.LOAN_STEP * 4)
	p.finance.loan = p.finance.max_loan - Finance.LOAN_STEP
	assert_eq(card.big_amount(), 0, "no bigger step at the end")
	var small: UiButton = card.find_child("Borrow", true, false) as UiButton
	assert_not_null(small)


func test_the_loan_card_stands_out_only_when_cash_is_short() -> void:
	var p: Park = _loan_park()
	var card: UiLoanCard = UiLoanCard.new(p)
	nodes.append(card)
	card.refresh(true)
	assert_true(card.short())
	assert_not_null(card.find_child("ShortWords", true, false), "the line says so")
	p.finance.cash = 5_000_000_00
	var calm: UiLoanCard = UiLoanCard.new(p)
	nodes.append(calm)
	calm.refresh(true)
	assert_false(calm.short())
	assert_null(calm.find_child("ShortWords", true, false))


# The strip -----------------------------------------------------------------------

func test_a_tap_on_the_strip_goes_to_the_short_block() -> void:
	var r: Ride = Short.layout(park, 1)
	assert_not_null(r)
	if r == null:
		return
	Short.run_test(park, r)
	var short: Array[Dictionary] = r.track.short_blocks()
	assert_false(short.is_empty(), "the test names a short block")
	if short.is_empty():
		return
	host.edit_track(r.id)
	var track: TrackTool = host.track
	if track.gates != null and track.gates.pending():
		track.build()
		track.build()
	var p: UiTrackPanel = UiTrackPanel.new()
	nodes.append(p)
	p.tools = host
	p.park = park
	p.track = track
	var device: Array = Probe.DEVICES[0]
	p.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	p.refresh()
	assert_true(track.readout().has("short_block"), "the strip names the block")
	track.selected_segment = -1
	p.strip.pressed.emit()
	assert_eq(track.selected_segment, int(short[0]["segment"]), "the block is selected, the camera goes there")


## A coaster with a short block, its panel built and refreshed.
func _short_panel(failed: bool) -> Array:
	var r: Ride = Short.layout(park, 1)
	if r == null:
		return []
	Short.run_test(park, r)
	if failed:
		# As if the same test had also failed: the engineer can help.
		r.track.test_state = TrackRide.TestState.FAILED
		r.test_fail = "A train rolled back on piece 2. It climbs there without a chain lift."
		r.state = Ride.State.CLOSED
	host.edit_track(r.id)
	var track: TrackTool = host.track
	if track.gates != null and track.gates.pending():
		track.build()
		track.build()
	var p: UiTrackPanel = UiTrackPanel.new()
	nodes.append(p)
	p.tools = host
	p.park = park
	p.track = track
	var device: Array = Probe.DEVICES[0]
	p.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	p.refresh()
	return [p, track, r]


func test_the_strip_line_and_its_tap_agree_on_a_failed_test_with_a_short_block() -> void:
	var got: Array = _short_panel(true)
	if got.is_empty():
		fail("the short block coaster did not build")
		return
	var p: UiTrackPanel = got[0] as UiTrackPanel
	var track: TrackTool = got[1] as TrackTool
	assert_true(track.readout().has("short_block"), "the strip would name the block")
	assert_true(TrackEngineer.can_help(park, (got[2] as Ride).id), "the engineer can help")
	assert_eq(p.strip_action(), &"engineer")
	assert_eq(p.strip.sub_label, UiTrackPanel.ENGINEER_WAITS, "line 2 says what the tap does")
	track.selected_segment = -1
	p.strip.pressed.emit()
	assert_eq(track.selected_segment, -1, "the tap did not go to the block")
	var card: UiTestCard = null
	for c: UiModal in p.open_cards():
		if c is UiTestCard:
			card = c as UiTestCard
	assert_not_null(card, "the tap opened the card")
	if card == null:
		return
	var note: Label = card.find_child("NoteWords", true, false) as Label
	assert_not_null(note, "the block's words stand on the card")
	if note != null:
		assert_true(note.text.contains("too short to stop a train"))


func test_the_strip_names_the_short_block_when_the_engineer_has_no_part() -> void:
	var got: Array = _short_panel(false)
	if got.is_empty():
		fail("the short block coaster did not build")
		return
	var p: UiTrackPanel = got[0] as UiTrackPanel
	assert_eq(p.strip_action(), &"block")
	assert_true(p.strip.sub_label != UiTrackPanel.ENGINEER_WAITS)


# The test card names the brake ---------------------------------------------------------

const Carry: GDScript = preload("res://tests/track/test_track_block_carry.gd")


## A ride whose train leaves a block brake too slowly, tested as a player tests it.
func _brake_ride(p: Park) -> Ride:
	var carry: Variant = Carry.new()
	var r: Ride = carry._hill_ride(p, "block", 0)
	assert_eq(carry.failures.size(), 0, "the ride builds: " + str(carry.failures))
	return r


func test_show_piece_goes_to_the_brake_when_the_cure_names_it() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _brake_ride(p)
	if r == null:
		return
	var cure: Dictionary = TrackArea.cure(p, r.id)
	assert_eq(str(cure.get("cure", "")), "brake_slow")
	var brake: int = int(cure["segment"])
	assert_eq(UiTestCard.piece_to_show(p, r), brake, "the brake, not where the train stopped")
	assert_ne(r.track.hazard_segment, brake, "the train stopped somewhere else")
	var card: UiTestCard = UiTestCard.new(p, r)
	nodes.append(card)
	var heard: Array[int] = []
	card.show_piece_requested.connect(func(_id: int, segment: int) -> void: heard.append(segment))
	# With the park engineer's two choices on the card, Fix it myself goes to the
	# brake. Without them the card has Show brake.
	card.myself_requested.connect(func(_id: int, segment: int) -> void: heard.append(segment))
	var shown: UiButton = card.offer.myself_button if card.offer != null else null
	for button: UiButton in Probe.buttons(card):
		if button.label == "Show brake":
			shown = button
	assert_not_null(shown, "the card has Show brake or Fix it myself")
	if shown != null:
		shown.pressed.emit()
		assert_eq(heard, [brake] as Array[int], "it sends the brake's piece")
	var words: Label = card.find_child("CureWords", true, false) as Label
	assert_not_null(words)
	if words != null:
		assert_true(words.text.contains("block brake on piece %d" % (brake + 1)), words.text)


func test_show_piece_keeps_the_stop_piece_with_no_brake_cure() -> void:
	var r: Ride = _one_train_ride()
	if r == null:
		return
	r.track.hazard_segment = 2
	assert_eq(UiTestCard.piece_to_show(park, r), 2)
	assert_eq(UiTestCard.piece_to_show(park, null), -1)


func test_a_plain_bad_value_says_only_the_most() -> void:
	var r: Ride = _one_train_ride()
	if r == null:
		return
	# The sim's own codes pass through as the tool words them.
	var said: String = UiRidePanel.trains_block_words(park, r, 2)
	assert_eq(said, ToolText.reason(park, park.check(TrackArea.track_trains(r.id, 2, r.track.cars))))
	assert_false(said.is_empty())


# The goal line on the ride page ---------------------------------------------------------

func test_the_ride_page_says_whether_the_coaster_counts_for_the_goal() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var goal: Dictionary = UiText.coaster_goal_of(lib.scenario("s03_pinecone_hollow"))
	assert_false(goal.is_empty(), "Pinecone Hollow has a coaster goal")
	var r: Ride = Short.layout(park, 1)
	if r == null:
		fail("the coaster did not build")
		return
	Short.run_test(park, r)
	park.scenario.def = lib.scenario("s03_pinecone_hollow")
	r.needs_test = false
	r.goal_counted = true
	r.excitement = 276
	var p: UiRidePanel = _ride_panel(r.id)
	var note: Label = p.find_child("GoalNote", true, false) as Label
	assert_not_null(note, "the ride page has the line")
	if note == null:
		return
	assert_true(note.visible, "shown for a tested coaster: %s" % note.text)
	assert_true(note.text.begins_with("Does not count for the goal yet. Excitement 2.8, needs"), note.text)
	r.excitement = 950
	p.refresh()
	assert_eq(note.text, "Counts for the goal.")
