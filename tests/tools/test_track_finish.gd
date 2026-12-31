# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Finish it for me (UX 4.16): one tap looks for the Simple finish and shows it
## as the ghost, Gentle and Wild are looked for on a tap on their chip, Another
## one steps the variant, the words say what it lays and what it takes off, and
## Build lays it as one undo step. Cancel leaves the track as it was.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## A finisher that answers at once, or after a number of steps, with what the
## test gave it: it lets the tests see every word the tool says.
class FakeFinisher extends TrackFinisher:
	static var made: Array[FakeFinisher] = []
	static var steps_needed: int = 0
	static var answer: PackedStringArray = PackedStringArray()
	static var answer_take_off: int = 0
	static var answer_guess: Dictionary = {}
	static var answer_why: String = ""
	static var answer_adds: Dictionary = {}
	static var answer_plain: bool = false
	## TrackFinisher.plain_why. Until the finisher has the property the tool reads
	## it through get(), which asks _get here; once it has it, step() sets it.
	static var answer_plain_why: String = ""
	## Per style, the finishes in the order they are offered: [route, pieces
	## taken off]. One in shown is skipped, and with none left it is no_more,
	## as the real finisher does it.
	static var cands: Dictionary = {}
	var steps_done: int = 0

	## The base the tool handed over before the first step.
	var got_base: Dictionary = {}
	var asked_style: int = 0
	var asked_variant: int = 0

	func _init(park: Park, ride_id: int, wanted: int = Style.SIMPLE, which: int = 0) -> void:
		super._init(park, ride_id, wanted, which)
		asked_style = wanted
		asked_variant = which
		made.append(self)

	func _get(property: StringName) -> Variant:
		if property == &"plain_why":
			return answer_plain_why if plain else ""
		return null


	## Simple's finish, as the real finisher hands it on: a Simple one has it once done.
	func base_out() -> Dictionary:
		if style == Style.SIMPLE and done and not route.is_empty():
			return {"mark": "simple", "for": get_instance_id()}
		return {}

	func step(_budget: int = STEP) -> bool:
		if steps_done == 0:
			got_base = base.duplicate(true)
		steps_done += 1
		if steps_done <= steps_needed:
			return false
		route = answer
		take_off = answer_take_off
		guess = answer_guess
		why = answer_why
		adds = answer_adds
		plain = answer_plain
		if "plain_why" in self:
			set("plain_why", answer_plain_why)
		var list: Array = cands.get(style, [])
		if not list.is_empty():
			var pick: Array = []
			for c: Array in list:
				if not shown.has(key_of(int(c[1]), c[0] as PackedStringArray)):
					pick = c
					break
			if pick.is_empty():
				route = PackedStringArray()
				take_off = 0
				adds = {}
				no_more = true
				why = "no_more"
			else:
				route = pick[0] as PackedStringArray
				take_off = int(pick[1])
		done = true
		return true

	func command() -> Dictionary:
		if route.is_empty():
			return {}
		return TrackBuilder.route_command(_park, _ride_id, route)


var park: Park
var rig: Variant
var host: ToolHost
var track: TrackTool
var ride_id: int = 0


func before_each() -> void:
	FakeFinisher.made = []
	FakeFinisher.steps_needed = 0
	FakeFinisher.answer = PackedStringArray()
	FakeFinisher.answer_take_off = 0
	FakeFinisher.answer_guess = {}
	FakeFinisher.answer_why = ""
	FakeFinisher.answer_adds = {}
	FakeFinisher.answer_plain = false
	FakeFinisher.answer_plain_why = ""
	FakeFinisher.cands = {}
	# These tests are about all three styles: a stand-in for the finisher's list.
	ToolText.styles_stand_in = [TrackFinisher.Style.SIMPLE, TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]
	park = Fx.park(96)
	park.finance.add(park, "L01", 100000000)
	rig = Rig.new(park)
	host = rig.host
	ride_id = Fx.start(park, 20, 30, 0, 1, 3)
	for i: int in 5:
		assert_true(park.execute(TrackArea.track_build(ride_id, true, "straight")).ok)
	host.edit_track(ride_id)
	track = host.track
	# The tools' clock is ours: the tests move it, so a Cancel is never "too soon".
	host.now_override = 100000
	track.finisher_factory = func(p: Park, id: int, style: int, variant: int) -> TrackFinisher: return FakeFinisher.new(p, id, style, variant)


func after_each() -> void:
	ToolText.styles_stand_in = []
	rig.free_all()


## A real route home for the fixture: what the plain closer finds.
func _real_route() -> PackedStringArray:
	return TrackCloser.new(park, ride_id, false).run_all()


func _look() -> void:
	var guard: int = 0
	while track.is_searching() and guard < 100:
		track.frame(0)
		guard += 1


func _pieces() -> int:
	return park.rides.ride(ride_id).track.segments.size()


func test_the_button_says_finish_it_for_me_and_one_tap_looks_for_the_simple_finish() -> void:
	FakeFinisher.answer = _real_route()
	assert_false(FakeFinisher.answer.is_empty(), "the fixture has a way home")
	assert_true(track.can_close())
	assert_eq(track.context_action(), "close")
	assert_eq(track.context_label(), "Finish it for me")
	track.close_circuit()
	assert_true(track.is_searching())
	assert_eq(track.readout()["line1"], "Looking for a way...")
	assert_true(track.finish_open(), "the chips show while it looks")
	_look()
	assert_false(track.is_searching())
	assert_eq(track.context_action(), "cancel_route")
	var state: Dictionary = track.finish_state()
	assert_eq(state["style"], TrackFinisher.Style.SIMPLE, "Simple first")
	assert_eq(FakeFinisher.made.size(), 1)
	assert_eq(FakeFinisher.made[0].asked_style, TrackFinisher.Style.SIMPLE)
	assert_true(bool(state["found"]))
	assert_false(bool(state["another"]), "Simple has no other one")


func test_a_tap_on_a_chip_looks_for_that_style_and_the_next_tap_starts_at_simple_again() -> void:
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	track.choose_finish(TrackFinisher.Style.WILD)
	assert_true(track.is_searching())
	_look()
	assert_eq(FakeFinisher.made.size(), 2)
	assert_eq(FakeFinisher.made[1].asked_style, TrackFinisher.Style.WILD)
	assert_eq(track.finish_state()["style"], TrackFinisher.Style.WILD)
	track.choose_finish(TrackFinisher.Style.GENTLE)
	_look()
	assert_eq(FakeFinisher.made[2].asked_style, TrackFinisher.Style.GENTLE)
	# Cancel, then a new tap on the button: Simple again, never remembered.
	track.close_circuit()
	assert_false(track.finish_open(), "cancel puts the chips away")
	track.close_circuit()
	_look()
	assert_eq(FakeFinisher.made[3].asked_style, TrackFinisher.Style.SIMPLE)
	assert_eq(track.finish_state()["style"], TrackFinisher.Style.SIMPLE)


func test_another_one_steps_the_variant_for_gentle_and_wild_only() -> void:
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	track.another_finish()
	assert_eq(FakeFinisher.made.size(), 1, "Simple has no other one")
	track.choose_finish(TrackFinisher.Style.GENTLE)
	_look()
	assert_true(bool(track.finish_state()["another"]))
	assert_eq(FakeFinisher.made[1].asked_variant, 0)
	track.another_finish()
	_look()
	assert_eq(FakeFinisher.made[2].asked_style, TrackFinisher.Style.GENTLE)
	assert_eq(FakeFinisher.made[2].asked_variant, 1)
	track.another_finish()
	_look()
	assert_eq(FakeFinisher.made[3].asked_variant, 2)
	# Another style starts at the best finish again.
	track.choose_finish(TrackFinisher.Style.WILD)
	_look()
	assert_eq(FakeFinisher.made[4].asked_variant, 0)


func test_a_quick_tap_on_another_chip_drops_the_old_search() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.steps_needed = 1000000000
	track.close_circuit()
	track.frame(0)
	track.frame(0)
	var first: FakeFinisher = FakeFinisher.made[0]
	assert_true(track.is_searching())
	assert_true(first.steps_done > 0, "it was working")
	track.choose_finish(TrackFinisher.Style.GENTLE)
	FakeFinisher.steps_needed = 0
	var worked: int = first.steps_done
	_look()
	assert_eq(first.steps_done, worked, "the dropped search did no more work")
	assert_eq(track.finish_state()["style"], TrackFinisher.Style.GENTLE)
	assert_true(bool(track.finish_state()["found"]))
	assert_eq(FakeFinisher.made[1].asked_style, TrackFinisher.Style.GENTLE)


func test_the_words_say_pieces_price_how_it_rides_and_what_comes_off() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.answer_guess = {"passes": true, "suits": 70, "excitement": 540, "intensity": 410, "nausea": 220, "pieces": FakeFinisher.answer.size()}
	track.close_circuit()
	_look()
	var out: Dictionary = track.readout()
	var pieces: int = FakeFinisher.answer.size()
	var cost: int = int(out["cost"])
	var adds: String = ToolText.finish_adds(PackedInt32Array(), _brakes_of(FakeFinisher.answer))
	assert_eq(out["line1"], ("%d pieces, %s." % [pieces, ToolText.money(cost)]) + ((" " + adds) if not adds.is_empty() else ""))
	assert_eq(out["line2"], "Passes the test. Suits about 70% of guests.")
	assert_eq(track.build_label(), "Build %d pieces" % pieces)
	# With pieces to take off first, it is said first.
	FakeFinisher.answer_take_off = 2
	track.choose_finish(TrackFinisher.Style.GENTLE)
	_look()
	# Two of the five pieces is more than a third: all of line one says it, and
	# line two starts with what the finish lays and costs (ToolText.finish_takes_most).
	var said: Dictionary = track.readout()
	assert_eq(said["line1"], "Takes off 2 of your 5 pieces." + ((" " + adds) if not adds.is_empty() else ""))
	assert_true(str(said["line2"]).begins_with("%d new pieces, $" % pieces), str(said["line2"]))
	assert_true(str(said["line2"]).ends_with(". Passes the test. Suits about 70% of guests."), str(said["line2"]))
	assert_true(track.take_off_mark() > 0, "the piece where it starts is marked")
	FakeFinisher.answer_take_off = 1
	track.choose_finish(TrackFinisher.Style.WILD)
	_look()
	assert_eq(track.readout()["line2"], "Takes off your last piece first. Passes the test. Suits about 70% of guests.")
	# A finish that may not pass says so.
	FakeFinisher.answer_take_off = 0
	FakeFinisher.answer_guess = {"passes": false, "suits": 4}
	track.choose_finish(TrackFinisher.Style.WILD)
	_look()
	assert_eq(track.readout()["line2"], "May not pass the test. Suits about 4% of guests.")


## A finish whose test goes past the warning limits says so in the strip,
## in all three widths (TrackTool.readout line2, line2_short, line2_least).
func test_the_strip_says_a_rough_finish_is_rough() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.answer_guess = {"passes": true, "suits": 0, "excitement": 150, "intensity": 1500, "nausea": 1000, "pieces": FakeFinisher.answer.size(),
		"rough": "added", "rough_what": 1, "rough_g": 7.84, "rough_turn": true}
	track.close_circuit()
	_look()
	var out: Dictionary = track.readout()
	assert_eq(out["line2"], "Passes the test. Rough: the finish takes a turn too fast (7.8 g sideways). Suits about 0% of guests.")
	assert_eq(out["line2_short"], "Passes the test. Rough: it takes a turn too fast. Suits about 0% of guests.")
	assert_eq(out["line2_least"], "Passes the test. Rough ride. Suits about 0% of guests.")


func _brakes_of(steps: PackedStringArray) -> int:
	var n: int = 0
	for step: String in steps:
		if step.ends_with(":brake"):
			n += 1
	return n


func test_what_else_the_finish_adds_is_short_and_only_said_when_it_adds() -> void:
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0), "")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4]), 0), "Adds a lift on piece 4.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4, 9]), 0), "Adds lifts on 2 climbs.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4, 9, 13]), 0), "Adds lifts on 3 climbs.")
	# Pieces next to each other are one climb.
	assert_eq(ToolText.finish_adds(PackedInt32Array([2, 3, 4, 5, 6]), 0), "Adds a lift on pieces 2 to 6.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4, 5]), 0), "Adds a lift on pieces 4 to 5.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([2, 3, 4, 9]), 0), "Adds lifts on 2 climbs.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([2, 3, 4, 9, 10, 15]), 0), "Adds lifts on 3 climbs.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([6, 2, 3, 5, 4]), 0), "Adds a lift on pieces 2 to 6.", "in any order")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4, 4]), 0), "Adds a lift on piece 4.", "a number once")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 2), "Adds brakes.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4]), 1), "Adds a lift on piece 4. Adds brakes.")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 4.5), "Raises the launch speed.")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, -2.0), "Lowers the launch speed.")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 0.0), "")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 0.0, PackedInt32Array([7])), "Adds brakes on your piece 7.")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 0.0, PackedInt32Array([7, 9])), "Adds brakes on your pieces 7 and 9.")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 0.0, PackedInt32Array([3, 7, 9])), "Adds brakes on 3 of your pieces.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4]), 1, 0.0, PackedInt32Array([7])), "Adds a lift on piece 4. Adds brakes.", "route brakes say it all")
	# Under the ground comes after the brakes and before the launch.
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 0.0, PackedInt32Array(), 3), "Goes under the ground.")
	assert_eq(ToolText.finish_adds(PackedInt32Array([4]), 1, 2.0, PackedInt32Array(), 2), "Adds a lift on piece 4. Adds brakes. Goes under the ground. Raises the launch speed.")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 0.0, PackedInt32Array(), 0), "")
	assert_eq(ToolText.finish_adds(PackedInt32Array(), 0, 0.0, PackedInt32Array(), -1), "")


## The finisher's count of pieces under the ground is read safely: a whole
## number or a float counts, anything else is no count.
func test_the_strip_says_when_the_finish_goes_under_the_ground() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.answer_adds = {"chain": PackedInt32Array([5]), "brakes": 1, "launch": 0.0, "off": 0, "under": 3}
	track.close_circuit()
	_look()
	assert_true(str(track.readout()["line1"]).ends_with("Adds a lift on piece 5. Adds brakes. Goes under the ground."), str(track.readout()["line1"]))
	for bad: Variant in [0, 0.0, "3", null, -4, [3], {"x": 1}]:
		FakeFinisher.answer_adds = {"chain": PackedInt32Array(), "brakes": 1, "launch": 0.0, "off": 0, "under": bad}
		track.cancel()
		track.close_circuit()
		_look()
		assert_false(str(track.readout()["line1"]).contains("under the ground"), "%s: %s" % [str(bad), str(track.readout()["line1"])])
	FakeFinisher.answer_adds = {"chain": PackedInt32Array(), "brakes": 1, "launch": 0.0, "off": 0, "under": 2.0}
	track.cancel()
	track.close_circuit()
	_look()
	assert_true(str(track.readout()["line1"]).ends_with("Goes under the ground."), str(track.readout()["line1"]))
	FakeFinisher.answer_adds = {"chain": PackedInt32Array(), "brakes": 1, "launch": 0.0, "off": 0}
	track.cancel()
	track.close_circuit()
	_look()
	assert_false(str(track.readout()["line1"]).contains("under the ground"))


## A closed circuit with an entrance spot is good news; with no spot beside the
## ride it is a real refusal and the words say so, not "tap a marked tile".
func test_a_closed_circuit_with_no_gate_spot_says_there_is_no_room() -> void:
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	assert_true(track.build())
	assert_not_null(track.gates)
	assert_true(track.gates.pending())
	track.gates.spots.clear()
	track.gates._chosen = -1
	track.gates._text = "No room for the entrance beside this ride."
	var r: Dictionary = track.readout()
	assert_false(bool(r["ok"]), "a real refusal keeps its mark")
	assert_true(str(r["line1"]).begins_with("Circuit closed. "), str(r["line1"]))
	assert_true(str(r["line1"]).contains("No room for the entrance"), str(r["line1"]))
	assert_false(str(r["line1"]).contains("Tap a marked tile"), str(r["line1"]))

func test_the_strip_says_the_lift_and_the_brakes_a_finish_adds() -> void:
	FakeFinisher.answer = PackedStringArray(["straight", "straight:brake"])
	track.close_circuit()
	_look()
	assert_true(track.finish_state()["found"])
	var line1: String = str(track.readout()["line1"])
	assert_true(line1.ends_with("Adds brakes."), line1)
	assert_false(line1.contains("lift"), line1)


func test_the_strip_reads_the_finishers_own_adds() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.answer_adds = {"chain": PackedInt32Array([5]), "brakes": 1, "launch": 0.0, "off": 0}
	track.close_circuit()
	_look()
	var line1: String = str(track.readout()["line1"])
	assert_true(line1.ends_with("Adds a lift on piece 5. Adds brakes."), line1)


## With only Simple ready there is nothing to choose: Finish it for me goes
## straight to the Simple way, a chip tap for another style does nothing, and
## the state says there is no choice.
func test_with_only_simple_ready_the_tap_goes_straight_to_the_simple_way() -> void:
	ToolText.styles_stand_in = [TrackFinisher.Style.SIMPLE]
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	assert_true(bool(track.finish_state()["found"]), "the Simple way is shown")
	assert_false(bool(track.finish_state()["choice"]), "no choice to show")
	assert_eq(track.context_action(), "cancel_route", "Cancel while it shows")
	assert_true(track.build_label().begins_with("Build"), track.build_label())
	var made: int = FakeFinisher.made.size()
	track.choose_finish(TrackFinisher.Style.WILD)
	track.choose_finish(TrackFinisher.Style.GENTLE)
	assert_false(track.is_searching(), "a style that is not ready is not looked for")
	assert_eq(FakeFinisher.made.size(), made)
	assert_eq(track.finish_state()["style"], TrackFinisher.Style.SIMPLE)
	assert_false(bool(track.finish_state()["another"]))


func test_the_state_names_the_styles_ready() -> void:
	ToolText.styles_stand_in = [TrackFinisher.Style.SIMPLE, TrackFinisher.Style.GENTLE]
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	assert_eq(track.finish_state()["styles"], [TrackFinisher.Style.SIMPLE, TrackFinisher.Style.GENTLE])
	assert_true(bool(track.finish_state()["choice"]))
	track.choose_finish(TrackFinisher.Style.WILD)
	assert_false(track.is_searching(), "Wild is not ready in this list")
	track.choose_finish(TrackFinisher.Style.GENTLE)
	assert_true(track.is_searching())
	ToolText.styles_stand_in = []
	var real: Array[int] = ToolText.finish_styles()
	assert_true(real.has(TrackFinisher.Style.SIMPLE), "the real list always has Simple")


func test_the_strip_says_trims_and_reads_the_brake_with_a_speed() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.answer_adds = {"chain": PackedInt32Array(), "brakes": 1, "launch": 0.0, "off": 0, "trims": PackedInt32Array([7, 9])}
	track.close_circuit()
	_look()
	var line1: String = str(track.readout()["line1"])
	assert_true(line1.ends_with("Adds brakes."), line1)
	assert_false(line1.contains("your pieces"), line1)
	FakeFinisher.answer_adds = {"chain": PackedInt32Array(), "brakes": 0, "launch": 0.0, "off": 0, "trims": PackedInt32Array([7, 9])}
	track.cancel()
	track.close_circuit()
	_look()
	assert_true(str(track.readout()["line1"]).ends_with("Adds brakes on your pieces 7 and 9."), str(track.readout()["line1"]))
	FakeFinisher.answer_adds = {"chain": PackedInt32Array(), "brakes": 1, "launch": 0.0, "off": 0, "trims": PackedInt32Array()}
	track.cancel()
	track.close_circuit()
	_look()
	# Without adds, a brake with its own speed is still a brake.
	FakeFinisher.answer = PackedStringArray(["straight", "straight:brake:35"])
	FakeFinisher.answer_adds = {}
	track.cancel()
	track.close_circuit()
	_look()
	assert_true(str(track.readout()["line1"]).ends_with("Adds brakes."), str(track.readout()["line1"]))


func test_with_the_real_list_the_card_shows_only_with_a_choice() -> void:
	ToolText.styles_stand_in = []
	var own: Array[int] = ToolText.finish_styles()
	assert_eq(own[0], TrackFinisher.Style.SIMPLE, "Simple first")
	assert_eq(own, TrackFinisher.styles_ready(), "the finisher's own list")
	assert_eq(ToolText.finish_has_choice(), own.size() > 1)
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	assert_eq(bool(track.finish_state()["choice"]), own.size() > 1, "a choice only with two or more")


## Looks for a style and waits for the answer.
func _pick(style: int) -> void:
	track.choose_finish(style)
	_look()


## Gentle with three finishes to go through, Simple with one.
func _three_gentle() -> void:
	var route: PackedStringArray = _real_route()
	FakeFinisher.answer = route
	FakeFinisher.cands = {
		TrackFinisher.Style.GENTLE: [[route, 0], [route, 1], [route, 2]],
		TrackFinisher.Style.WILD: [[route, 0], [route, 1]],
	}


func test_simple_is_chosen_again_every_time_the_finish_opens_also_after_a_gentle_one_was_built() -> void:
	_three_gentle()
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	assert_eq(track.finish_style, TrackFinisher.Style.GENTLE)
	assert_true(track.build())
	assert_eq(track.finish_style, TrackFinisher.Style.SIMPLE, "built: Simple again")
	host.undo()
	track.close_circuit()
	_look()
	assert_eq(track.finish_style, TrackFinisher.Style.SIMPLE)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].asked_style, TrackFinisher.Style.SIMPLE, "the search asks for Simple")
	assert_eq(int(track.finish_state()["style"]), TrackFinisher.Style.SIMPLE)
	# Cancelled on a Wild one: Simple again too.
	_pick(TrackFinisher.Style.WILD)
	track.cancel()
	track.close_circuit()
	_look()
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].asked_style, TrackFinisher.Style.SIMPLE)


## With three chips: a slow Gentle or Wild search says its style at once, the
## chips and Cancel work at any moment, and Build never builds a finish that is
## not the one on screen.
func test_while_a_slow_style_is_looked_for_build_waits_and_the_chips_and_cancel_work() -> void:
	_three_gentle()
	track.close_circuit()
	_look()
	var simple_pieces: int = int(track.finish_state()["pieces"])
	var before: int = _pieces()
	FakeFinisher.steps_needed = 4
	track.choose_finish(TrackFinisher.Style.GENTLE)
	var r: Dictionary = track.readout()
	assert_true(track.is_searching())
	assert_eq(r["line1"], "Looking for a gentle finish...")
	assert_true(str(r["line2"]).begins_with("Gentle goes on calmly."), str(r["line2"]))
	assert_true(str(r["line2"]).contains("Cancel"), str(r["line2"]))
	assert_false(bool(r["ok"]), "Build waits")
	assert_eq(track.build_label(), "Build", "no count of the old finish")
	assert_false(track.build(), "no Build for the finish on screen while the new one is looked for")
	assert_eq(_pieces(), before)
	assert_eq(track.context_action(), "cancel_route")
	# A chip taps in the middle of it: the old search is dropped.
	track.frame(0)
	track.choose_finish(TrackFinisher.Style.WILD)
	assert_eq(track.readout()["line1"], "Looking for a wild finish...")
	assert_true(str(track.readout()["line2"]).begins_with("Wild goes on fast."))
	assert_false(track.build())
	track.choose_finish(TrackFinisher.Style.SIMPLE)
	assert_eq(track.readout()["line1"], "Looking for a way...")
	assert_true(str(track.readout()["line2"]).begins_with("Simple goes straight home."))
	assert_false(track.build())
	_look()
	assert_false(track.is_searching())
	assert_eq(int(track.finish_state()["style"]), TrackFinisher.Style.SIMPLE)
	assert_eq(int(track.finish_state()["pieces"]), simple_pieces)
	# Cancel in the middle of a Wild search leaves nothing: no ghost, no Build.
	track.choose_finish(TrackFinisher.Style.WILD)
	track.frame(0)
	host.now_override += 1000
	track.run_context()
	assert_false(track.is_searching())
	assert_false(track.finish_open(), "the chips go")
	assert_false(bool(track.finish_state()["found"]), "no finish on screen")
	assert_eq(track.build_label(), "Build", "Build is the plain Build again")
	assert_eq(_pieces(), before)
	for k: int in 6:
		track.frame(0)
	assert_eq(_pieces(), before, "the dropped search lays nothing later")
	assert_false(track.is_searching())
	# Built after a switch: only the style on screen is laid.
	track.close_circuit()
	_look()
	FakeFinisher.steps_needed = 2
	track.choose_finish(TrackFinisher.Style.GENTLE)
	track.choose_finish(TrackFinisher.Style.SIMPLE)
	_look()
	assert_true(track.build())
	assert_eq(_pieces(), before + FakeFinisher.answer.size())


## The button that starts the finish is Cancel under the same finger a moment
## later: that second tap is ignored for 400 ms, by the tools' clock. Back and
## Close work at once, and Cancel works after the 400 ms.
func test_a_cancel_right_after_the_tap_that_started_the_finish_is_ignored() -> void:
	_three_gentle()
	FakeFinisher.steps_needed = 6
	track.close_circuit()
	assert_true(track.is_searching())
	assert_eq(track.context_action(), "cancel_route")
	host.now_override += 100
	track.run_context()
	assert_true(track.is_searching(), "100 ms later: the second tap of the finger does nothing")
	assert_true(track.finish_open())
	host.now_override += 299
	track.run_context()
	assert_true(track.is_searching(), "399 ms: still nothing")
	host.now_override += 2
	track.run_context()
	assert_false(track.is_searching(), "401 ms: Cancel works")
	assert_false(track.finish_open())
	# A found finish too: the grace is from the tap that started it.
	FakeFinisher.steps_needed = 0
	track.close_circuit()
	_look()
	assert_true(bool(track.finish_state()["found"]))
	host.now_override += 50
	track.run_context()
	assert_true(bool(track.finish_state()["found"]), "a quick second tap does not cancel a found finish")
	host.now_override += 400
	track.run_context()
	assert_false(bool(track.finish_state()["found"]), "later it does")
	# Back works at once, and so does closing the tool.
	FakeFinisher.steps_needed = 6
	track.close_circuit()
	assert_true(track.cancel(), "Back at once")
	assert_false(track.is_searching())
	track.close_circuit()
	assert_true(track.is_searching())
	host.close_tool()
	assert_false(track.is_searching(), "Close at once")


## Keyboard C is the same tap as the button: Cancel during a search, with the
## same 400 ms guard, so a held key cannot cancel its own search.
func test_key_c_cancels_a_search_like_the_button_and_a_held_key_cannot() -> void:
	_three_gentle()
	FakeFinisher.steps_needed = 8
	var press: Callable = func(echo: bool) -> void:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_C
		event.physical_keycode = KEY_C
		event.pressed = true
		event.echo = echo
		host._key(event)
	press.call(false)
	assert_true(track.is_searching(), "C starts the finish")
	for k: int in 6:
		host.now_override += 50
		press.call(true)
	assert_true(track.is_searching(), "a held key repeats for 300 ms and does not cancel it")
	host.now_override += 150
	press.call(false)
	assert_false(track.is_searching(), "a new press later is a Cancel")
	assert_false(track.finish_open())
	# With a finish on screen it cancels too, after the guard.
	FakeFinisher.steps_needed = 0
	press.call(false)
	_look()
	assert_true(bool(track.finish_state()["found"]))
	host.now_override += 100
	press.call(false)
	assert_true(bool(track.finish_state()["found"]), "too soon")
	host.now_override += 400
	press.call(false)
	assert_false(bool(track.finish_state()["found"]))
	assert_true(track.cancel_waits() == false)


## The sentence "No other one found." is said once in every form of line 2,
## also when the finish has nothing else to say.
func test_there_is_no_other_one_is_said_once_even_with_empty_words() -> void:
	var route: PackedStringArray = _real_route()
	FakeFinisher.answer = route
	FakeFinisher.answer_guess = {}
	FakeFinisher.cands = {TrackFinisher.Style.GENTLE: [[route, 0]]}
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	track.another_finish()
	_look()
	var r: Dictionary = track.readout()
	assert_true(bool(track.finish_state()["no_more"]))
	for key: String in ["line2", "line2_short", "line2_least"]:
		assert_eq(str(r.get(key, "")).count("No other one found."), 1, "%s: %s" % [key, str(r.get(key, ""))])


## The finish on screen is drawn faint while another is looked for, and normal
## again once the answer shows, after no_more, and after Cancel.
func test_the_old_finish_is_faint_only_while_another_is_looked_for() -> void:
	_three_gentle()
	var view: Variant = host.view
	track.close_circuit()
	assert_false(view.ghost_faint, "nothing was drawn yet: nothing is faint")
	_look()
	assert_false(view.ghost_faint, "found: normal")
	FakeFinisher.steps_needed = 5
	track.choose_finish(TrackFinisher.Style.GENTLE)
	assert_true(view.ghost_faint, "looking for Gentle: the Simple finish is faint")
	track.frame(0)
	track.refresh()
	assert_true(view.ghost_faint, "a refresh while it looks draws it faint again")
	track.choose_finish(TrackFinisher.Style.WILD)
	assert_true(view.ghost_faint, "another chip: still faint")
	_look()
	assert_false(view.ghost_faint, "found: the new finish is normal")
	# Another one.
	FakeFinisher.steps_needed = 3
	track.another_finish()
	assert_true(view.ghost_faint)
	_look()
	assert_false(view.ghost_faint, "found")
	# The end of the list: the finish that stays is normal, and Build builds it.
	FakeFinisher.steps_needed = 2
	track.another_finish()
	assert_true(view.ghost_faint)
	_look()
	assert_true(bool(track.finish_state()["no_more"]))
	assert_false(view.ghost_faint, "no_more: the finish that stays is not faint")
	# Cancel in the middle of a search, then open again.
	track.cancel()
	FakeFinisher.steps_needed = 5
	track.close_circuit()
	track.frame(0)
	host.now_override += 1000
	track.choose_finish(TrackFinisher.Style.GENTLE)
	host.now_override += 1000
	track.run_context()
	assert_false(track.is_searching())
	assert_false(view.ghost_faint, "after Cancel: normal")
	FakeFinisher.steps_needed = 0
	track.close_circuit()
	_look()
	assert_false(view.ghost_faint, "opened again: normal")
	assert_true(bool(track.finish_state()["found"]))


## Simple's finish is kept from the Simple search and handed to Gentle, Wild and
## "Another one" before their first step. A change of style keeps it, a changed
## track drops it, and Simple's own search gets none.
func test_simple_s_finish_is_handed_to_gentle_wild_and_another_one() -> void:
	_three_gentle()
	track.close_circuit()
	_look()
	var simple: FakeFinisher = FakeFinisher.made[FakeFinisher.made.size() - 1]
	assert_eq(simple.got_base, {}, "Simple's own search gets none")
	var mark: Dictionary = simple.base_out()
	assert_eq(str(mark["mark"]), "simple")
	_pick(TrackFinisher.Style.GENTLE)
	var gentle: FakeFinisher = FakeFinisher.made[FakeFinisher.made.size() - 1]
	assert_eq(gentle.got_base, mark, "Gentle starts from Simple's finish")
	track.another_finish()
	_look()
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].got_base, mark, "Another one too")
	_pick(TrackFinisher.Style.WILD)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].got_base, mark, "Wild too, after a change of style")
	_pick(TrackFinisher.Style.SIMPLE)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].got_base, {}, "Simple again: none")
	_pick(TrackFinisher.Style.GENTLE)
	assert_true(FakeFinisher.made[FakeFinisher.made.size() - 1].got_base.has("mark"), "and Gentle after it still has one")


func test_simple_s_finish_is_dropped_with_the_track_and_with_the_strip() -> void:
	_three_gentle()
	track.close_circuit()
	_look()
	assert_false(track._base.is_empty(), "kept after the Simple search")
	# The track changes: a piece built.
	assert_true(host.run(TrackArea.track_build(ride_id, true, "straight"), "straight", ride_id).ok)
	track.refresh()
	assert_true(track._base.is_empty(), "a changed track drops it")
	# A new strip finds Simple's again, and hands the new one over.
	track.close_circuit()
	_look()
	var simple: FakeFinisher = FakeFinisher.made[FakeFinisher.made.size() - 1]
	_pick(TrackFinisher.Style.GENTLE)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].got_base, simple.base_out())
	# Cancel drops it.
	host.now_override += 1000
	track.cancel()
	assert_true(track._base.is_empty())
	# Undo drops it, so a Gentle search after the change gets none.
	track.close_circuit()
	_look()
	host.undo()
	assert_true(track._base.is_empty())


## A search takes a small share of each frame at first and a larger one once
## the player has waited 300 ms (by the UI clock). A new search starts small.
func test_the_search_share_grows_after_300_ms_of_the_ui_clock() -> void:
	_three_gentle()
	host.now_override = 200000
	track.close_circuit()
	assert_true(track.is_searching())
	assert_eq(track._search_share_us(), TrackTool.SEARCH_SHARE_US, "at first the small share")
	host.now_override = 200000 + TrackTool.SEARCH_QUICK_MS - 1
	assert_eq(track._search_share_us(), TrackTool.SEARCH_SHARE_US, "just before 300 ms")
	host.now_override = 200000 + TrackTool.SEARCH_QUICK_MS
	assert_eq(track._search_share_us(), TrackTool.SEARCH_LATE_US, "then the large one")
	assert_true(TrackTool.SEARCH_LATE_US > TrackTool.SEARCH_SHARE_US)
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	assert_eq(track._search_share_us(), TrackTool.SEARCH_SHARE_US, "a new search starts with the small share again")


func test_a_style_that_found_no_room_says_so_and_does_not_promise_it() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.answer_plain = true
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.WILD)
	var state: Dictionary = track.finish_state()
	assert_true(bool(state["plain"]))
	assert_eq(int(state["shown_style"]), TrackFinisher.Style.SIMPLE, "the chip marked is the finish on screen")
	assert_eq(str(state["shown_words"]), "Simple goes straight home.")
	assert_false(bool(state["another"]), "no other one of a finish that fell back")
	var r: Dictionary = track.readout()
	assert_true(str(r["line2"]).begins_with("No wild finish found here. This is the simple one."), str(r["line2"]))
	assert_false(str(r["line2"]).to_lower().contains("room"), "the game does not know why")
	assert_eq(int(r["line2_keep"]), 2)
	assert_true(str(r["line2_short"]).begins_with("No wild one found. This is the simple one."), str(r["line2_short"]))
	assert_eq(str(r["line2_least"]).substr(0, 27), "No wild one found: Simple's")
	assert_false(track.build_label().to_lower().contains("wild"))
	assert_true(track.build())
	# Gentle says it the same way.
	host.undo()
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	assert_true(str(track.readout()["line2"]).begins_with("No gentle finish found here."))
	# A real Wild finish does not.
	FakeFinisher.answer_plain = false
	_pick(TrackFinisher.Style.WILD)
	assert_false(bool(track.finish_state()["plain"]))
	assert_false(str(track.readout()["line2"]).contains("found here"))


## Before a tap the chips can know what the searches already found
## (finish_state "barred", for ui-dev to grey the chip with its reason): a
## style whose own search found none here, and both styles when Simple's
## found no way back, since they start from Simple's finish. A search that
## finds one of its own takes its chip back, and a change of the track
## forgets it all. A tap on such a chip still searches.
func test_the_state_says_which_styles_can_not_be_done_here() -> void:
	var G: int = TrackFinisher.Style.GENTLE
	var W: int = TrackFinisher.Style.WILD
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	assert_eq(track.finish_state()["barred"], {}, "nothing known yet")
	FakeFinisher.answer_plain = true
	_pick(G)
	assert_eq(track.finish_state()["barred"], {G: "No gentle finish here."})
	FakeFinisher.answer_plain_why = "wild_enough"
	_pick(W)
	assert_eq(track.finish_state()["barred"], {G: "No gentle finish here.", W: "Already as wild as can be."})
	FakeFinisher.answer_plain_why = ""
	_pick(G)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].asked_style, G, "a tap on it still searches")
	FakeFinisher.answer_plain = false
	_pick(W)
	assert_eq(track.finish_state()["barred"], {G: "No gentle finish here."}, "Wild found one of its own")
	assert_true(track.build())
	assert_eq(track.finish_state()["barred"], {}, "the track changed")
	host.undo()
	FakeFinisher.answer = PackedStringArray()
	track.close_circuit()
	_look()
	assert_eq(track.finish_state()["barred"], {G: "No way back yet.", W: "No way back yet."}, "no way back for Simple")
	assert_eq(ToolText.finish_barred_words(W, "not_found"), "No wild finish here.")


## A search that ends with nothing found marks the style for the ground it began
## on. If the ground changed while it ran, the chip is not greyed for the new
## ground. (Without the key taken in _start_search this fails: the mark was keyed
## when the search ended, so it stood on the new ground.)
func test_a_search_that_began_before_the_ground_changed_does_not_grey_the_chip() -> void:
	var G: int = TrackFinisher.Style.GENTLE
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	FakeFinisher.answer_plain = true
	track.choose_finish(G)
	assert_true(track.is_searching(), "the search is under way")
	park.world.land_version += 1
	_look()
	assert_false(track.is_searching())
	assert_eq(track.finish_state()["barred"], {}, "the ground changed during the search: no grey chip")
	# On the new ground the same search greys it as before.
	_pick(G)
	assert_eq(track.finish_state()["barred"], {G: "No gentle finish here."})


## A Wild finish that is plain because the coaster is wild already says so, in
## three lengths. A plain one that was not found keeps its words.
func test_a_wild_coaster_that_is_wild_already_says_that() -> void:
	FakeFinisher.answer = _real_route()
	FakeFinisher.answer_plain = true
	FakeFinisher.answer_plain_why = "wild_enough"
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.WILD)
	var state: Dictionary = track.finish_state()
	assert_true(bool(state["plain"]))
	assert_eq(str(state["plain_why"]), "wild_enough")
	assert_eq(int(state["shown_style"]), TrackFinisher.Style.SIMPLE)
	var r: Dictionary = track.readout()
	assert_true(str(r["line2"]).begins_with("This coaster is already as wild as guests can take. This is the simple finish."), str(r["line2"]))
	assert_false(str(r["line2"]).contains("found"))
	assert_eq(int(r["line2_keep"]), 2)
	assert_true(str(r["line2_short"]).begins_with("Already as wild as guests can take: the simple one."), str(r["line2_short"]))
	assert_true(str(r["line2_least"]).begins_with("Already as wild as can be: Simple's."), str(r["line2_least"]))
	assert_true(track.build())
	# Not found keeps the old words.
	host.undo()
	track.close_circuit()
	_look()
	FakeFinisher.answer_plain_why = "not_found"
	_pick(TrackFinisher.Style.WILD)
	assert_eq(str(track.finish_state()["plain_why"]), "not_found")
	assert_true(str(track.readout()["line2"]).begins_with("No wild finish found here. This is the simple one."))
	assert_true(str(track.readout()["line2_short"]).begins_with("No wild one found. This is the simple one."))
	# A finish that is not plain has no reason, and the words helper names both.
	FakeFinisher.answer_plain = false
	_pick(TrackFinisher.Style.WILD)
	assert_eq(str(track.finish_state()["plain_why"]), "")
	assert_eq(ToolText.finish_plain_words(TrackFinisher.Style.WILD, false, false, "wild_enough"), "This coaster is already as wild as guests can take. This is the simple finish.")
	assert_eq(ToolText.finish_plain_words(TrackFinisher.Style.WILD, false, false, "not_found"), "No wild finish found here. This is the simple one.")
	assert_eq(ToolText.finish_plain_words(TrackFinisher.Style.WILD), "No wild finish found here. This is the simple one.")


func test_another_one_skips_what_was_shown_and_ends_with_no_other_one() -> void:
	_three_gentle()
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	var first: String = TrackFinisher.key_of(0, FakeFinisher.answer)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].shown, [], "the first look skips nothing")
	assert_true(bool(track.finish_state()["another"]))
	track.another_finish()
	_look()
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].shown, [first])
	assert_eq(track.finish_state()["take_off"], 1)
	track.another_finish()
	_look()
	assert_eq((FakeFinisher.made[FakeFinisher.made.size() - 1].shown as Array).size(), 2)
	assert_eq(track.finish_state()["take_off"], 2)
	# The third is the last: there is no fourth.
	var made_before: int = FakeFinisher.made.size()
	track.another_finish()
	_look()
	assert_eq((FakeFinisher.made[FakeFinisher.made.size() - 1].shown as Array).size(), 3)
	var state: Dictionary = track.finish_state()
	assert_true(bool(state["no_more"]))
	assert_true(bool(state["found"]), "the finish on screen stays")
	assert_eq(state["take_off"], 2, "and it is the one shown before")
	assert_false(track.is_searching())
	assert_true(str(track.readout()["line2"]).begins_with("No other one found."), str(track.readout()["line2"]))
	assert_true(bool(track.readout()["ok"]), "with its price")
	assert_eq(track.build_label(), "Build %d pieces" % int(state["pieces"]))
	track.another_finish()
	assert_eq(FakeFinisher.made.size(), made_before + 1, "Another one is off for this style")
	# Build still works and builds the finish on screen.
	assert_true(track.build())
	assert_true(park.rides.ride(ride_id).track.is_circuit_complete())


func test_the_shown_list_is_for_the_style_chosen_and_for_this_track() -> void:
	_three_gentle()
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	track.another_finish()
	_look()
	# Simple and back: Gentle starts again, shown is empty, and Simple's finish shows.
	_pick(TrackFinisher.Style.SIMPLE)
	assert_true(bool(track.finish_state()["found"]), "Simple's finish shows again, not no more")
	assert_false(bool(track.finish_state()["no_more"]))
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].shown, [])
	_pick(TrackFinisher.Style.GENTLE)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].shown, [], "nothing of Simple, nothing of the other style")
	assert_eq(track.finish_state()["take_off"], 0, "the first Gentle one again")
	# Wild has its own list.
	track.another_finish()
	_look()
	_pick(TrackFinisher.Style.WILD)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].shown, [])
	# Closing the strip forgets it.
	track.another_finish()
	_look()
	track.cancel()
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.WILD)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].shown, [], "a new strip starts the list again")
	# A changed track (a piece built, then undone) forgets it too.
	track.another_finish()
	_look()
	track.cancel()
	assert_true(host.run(TrackArea.track_build(ride_id, true, "straight"), "straight", ride_id).ok)
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	track.another_finish()
	_look()
	assert_eq((FakeFinisher.made[FakeFinisher.made.size() - 1].shown as Array).size(), 1)
	host.undo()
	track.refresh()
	track.close_circuit()
	_look()
	_pick(TrackFinisher.Style.GENTLE)
	assert_eq(FakeFinisher.made[FakeFinisher.made.size() - 1].shown, [], "undo starts the list again")


func test_words_helpers_without_money() -> void:
	assert_eq(ToolText.finish_line1(1, 340000, false), "1 piece.")
	assert_eq(ToolText.finish_line1(12, 340000, true), "12 pieces, $3,400.")
	assert_eq(ToolText.finish_line2(0, {}), "")
	assert_eq(ToolText.finish_line2(3, {}), "Takes off your last 3 pieces first.")


## A finish whose test goes past the warning limits says so on line two,
## after "Passes the test.": the player's own part, or the finish's own
## pieces with how (a turn, a top, a dip). Within them it says nothing more.
func test_a_rough_finish_says_so_in_one_plain_line() -> void:
	var calm: Dictionary = {"passes": true, "suits": 80}
	assert_eq(ToolText.finish_line2(0, calm), "Passes the test. Suits about 80% of guests.")
	var own: Dictionary = {"passes": true, "suits": 30, "rough": "own", "rough_what": 1, "rough_g": 1.62}
	assert_eq(ToolText.finish_line2(0, own), "Passes the test. The part you built is rough: 1.6 g sideways. Suits about 30% of guests.")
	assert_eq(ToolText.finish_line2(0, own, true), "Passes the test. Your part is rough. Suits about 30% of guests.")
	var up: Dictionary = {"passes": true, "rough": "own", "rough_what": 2, "rough_g": 5.4}
	assert_eq(ToolText.finish_rough_words(up), "The part you built is rough: 5.4 g into the seats.")
	var lift: Dictionary = {"passes": true, "rough": "own", "rough_what": 3, "rough_g": -1.3}
	assert_eq(ToolText.finish_rough_words(lift), "The part you built is rough: riders lift out of their seats (-1.3 g).")
	var turn: Dictionary = {"passes": true, "suits": 0, "rough": "added", "rough_what": 1, "rough_g": 7.84, "rough_turn": true}
	assert_eq(ToolText.finish_line2(2, turn), "Takes off your last 2 pieces first. Passes the test. Rough: the finish takes a turn too fast (7.8 g sideways). Suits about 0% of guests.")
	assert_eq(ToolText.finish_rough_words(turn, true), "Rough: it takes a turn too fast.")
	assert_eq(ToolText.finish_rough_words(turn, true, true), "Rough ride.")
	var dip: Dictionary = {"rough": "added", "rough_what": 2, "rough_g": 5.4, "rough_turn": false}
	assert_eq(ToolText.finish_rough_words(dip), "Rough: the finish comes out of a dip too fast (5.4 g).")
	var top: Dictionary = {"rough": "added", "rough_what": 3, "rough_g": -1.2, "rough_turn": false}
	assert_eq(ToolText.finish_rough_words(top), "Rough: the finish goes over a top too fast (-1.2 g).")
	var turning_dip: Dictionary = {"rough": "added", "rough_what": 2, "rough_g": 4.9, "rough_turn": true}
	assert_eq(ToolText.finish_rough_words(turning_dip), "Rough: the finish takes a turn too fast (4.9 g).")
	assert_eq(ToolText.finish_rough_words({"rough": "else"}), "", "an unknown part says nothing")


## A finish whose own test failed says before Build that it will not pass,
## why, and what to do, in three widths. With no guests to suit (-1) it does
## not say "Suits about 0%". Where the reason is not known, the old words.
func test_a_finish_that_fails_its_test_says_it_will_not_pass() -> void:
	var over: Dictionary = {"passes": false, "suits": -1, "fail": "overrun"}
	assert_eq(ToolText.finish_line2(2, over), "Takes off your last 2 pieces first. Will not pass the test: the train comes in too fast. Lower your climb, or end with a flat run for brakes before the station.")
	assert_eq(ToolText.finish_line2(2, over, true), "Takes off 2 pieces first. Will not pass: the train comes in too fast.")
	assert_eq(ToolText.finish_line2(0, over, true, -1, true), "Will not pass the test.")
	var stall: Dictionary = {"passes": false, "suits": -1, "fail": "rolled back"}
	assert_eq(ToolText.finish_line2(0, stall), "Will not pass the test: the train stops on a climb. Try another finish, or build the way home yourself.")
	assert_eq(ToolText.finish_fail_words("too fast"), "Will not pass the test: the train goes faster than this ride allows. Try another finish, or build the way home yourself.")
	assert_eq(ToolText.finish_fail_words("crashed", true), "Will not pass: a train crashes.")
	assert_eq(ToolText.finish_fail_words(""), "May not pass the test.", "no reason known")
	assert_eq(ToolText.finish_line2(0, {"passes": false, "suits": 4}), "May not pass the test. Suits about 4% of guests.")


func test_cancel_leaves_the_track_and_the_undo_alone() -> void:
	FakeFinisher.answer = _real_route()
	var before: int = _pieces()
	var undo_before: bool = host.can_undo()
	track.close_circuit()
	_look()
	host.now_override += 1000
	assert_true(track.context_action() == "cancel_route")
	assert_true(track.cancel(), "Back cancels the route")
	assert_false(track.finish_open())
	assert_eq(_pieces(), before)
	assert_eq(host.can_undo(), undo_before)
	# And so does the context button.
	track.close_circuit()
	_look()
	host.now_override += 1000
	track.run_context()
	assert_false(track.finish_open())
	assert_eq(_pieces(), before)


func test_build_lays_it_all_as_one_undo_step_and_the_next_step_is_test() -> void:
	FakeFinisher.answer = _real_route()
	var before: int = _pieces()
	track.close_circuit()
	_look()
	assert_true(track.build())
	var ride: Ride = park.rides.ride(ride_id)
	assert_true(ride.track.is_circuit_complete(), "the circuit is closed")
	assert_false(track.finish_open(), "the chips are gone")
	assert_eq(_pieces(), before + FakeFinisher.answer.size())
	host.undo()
	assert_eq(_pieces(), before, "one undo takes all of it back")
	assert_false(ride.track.is_circuit_complete())
	# Closed again: Test comes next.
	track.close_circuit()
	_look()
	assert_true(track.build())
	assert_eq(track.context_action(), "test")


func test_when_nothing_works_one_sentence_says_what_to_do_and_the_chips_stay() -> void:
	FakeFinisher.answer = PackedStringArray()
	track.close_circuit()
	_look()
	assert_false(bool(track.finish_state()["found"]))
	assert_true(track.finish_open(), "so another style can be tried")
	var words: String = str(track.readout().get("warning", ""))
	var expected: String = "No way back yet. Turn toward the station first." if track.end_points_away() else "No way back from here. Take a piece or two off, then try again."
	assert_eq(words, expected)
	# Gentle finds nothing: it says to try Simple.
	track.choose_finish(TrackFinisher.Style.GENTLE)
	_look()
	assert_eq(str(track.readout().get("warning", "")), "No gentle finish here. Try Simple, or take a piece or two off.")
	FakeFinisher.answer = _real_route()
	track.choose_finish(TrackFinisher.Style.SIMPLE)
	_look()
	assert_true(bool(track.finish_state()["found"]), "a style that works after one that did not")
	assert_eq(str(track.readout().get("warning", "")), "")
	# A change to the track puts the chips away.
	track.close_circuit()
	FakeFinisher.answer = PackedStringArray()
	track.close_circuit()
	_look()
	assert_true(track.finish_open())
	assert_true(host.run(TrackArea.track_build(ride_id, true, "straight"), "Straight", ride_id).ok)
	track.refresh()
	assert_false(track.finish_open())


func test_it_shows_with_a_few_pieces_only() -> void:
	var id2: int = Fx.start(park, 20, 50, 0, 1, 3)
	host.edit_track(id2)
	assert_false(host.track.can_close(), "no piece past the station yet")
	for i: int in TrackQueries.FINISH_MIN:
		assert_true(park.execute(TrackArea.track_build(id2, true, "straight")).ok)
	host.track.refresh()
	assert_true(host.track.can_close())


## The park's own finisher through the tool, on a track that runs out of room:
## the last piece comes off first, the words say so, and one undo takes the
## whole finish back, piece for piece.
func test_the_real_finisher_takes_a_piece_off_says_so_and_undoes_in_one_step() -> void:
	var park2: Park = Fx.park(96)
	park2.finance.add(park2, "L01", 100000000)
	var id: int = Fx.start(park2, 80, 30, 0, 1, 3)
	for i: int in 12:
		park2.execute(TrackArea.track_build(id, true, "straight"))
	rig.free_all()
	rig = Rig.new(park2)
	host = rig.host
	host.edit_track(id)
	track = host.track
	var ride: Ride = park2.rides.ride(id)
	var before: Dictionary = ride.track.to_dict()
	track.close_circuit()
	var guard: int = 0
	while track.is_searching() and guard < 4000:
		track.frame(0)
		guard += 1
	assert_false(track.is_searching(), "found in %d frames" % guard)
	var state: Dictionary = track.finish_state()
	assert_true(bool(state["found"]))
	assert_true(int(state["take_off"]) > 0, "this track must lose a piece first")
	var out: Dictionary = track.readout()
	assert_true(bool(out["ok"]), str(out))
	assert_true(str(out["line2"]).begins_with("Takes off your last"), str(out["line2"]))
	assert_true(str(out["line2"]).contains("Passes the test."), str(out["line2"]))
	assert_eq(track.build_label(), "Build %d pieces" % int(state["pieces"]))
	assert_true(track.take_off_mark() > 0)
	assert_true(track.build())
	assert_true(ride.track.is_circuit_complete())
	host.undo()
	assert_false(ride.track.is_circuit_complete())
	var after: Dictionary = ride.track.to_dict()
	assert_eq(after["front"], before["front"], "every piece back as it was")
	assert_false(host.can_undo(), "that was the one step")


## What the chips say about a finish (finish_state "facts"): the one on show with
## its pieces, price and excitement, and the styles looked at before it, for the
## same track. A track change forgets them. A style that fell back to Simple's
## finish has none of its own.
func test_the_state_keeps_the_facts_of_each_finish_looked_at() -> void:
	var S: int = TrackFinisher.Style.SIMPLE
	var G: int = TrackFinisher.Style.GENTLE
	var W: int = TrackFinisher.Style.WILD
	FakeFinisher.answer = _real_route()
	track.close_circuit()
	_look()
	var facts: Dictionary = track.finish_state()["facts"]
	assert_true(facts.has(S), "Simple's finish is known")
	assert_eq(int(facts[S]["pieces"]), _real_route().size())
	assert_true(facts[S].has("price") and facts[S].has("excitement"))
	assert_false(facts.has(G), "no search was made for Gentle")
	_pick(G)
	facts = track.finish_state()["facts"]
	assert_true(facts.has(S) and facts.has(G), "Simple is kept while Gentle is shown")
	FakeFinisher.answer_plain = true
	_pick(W)
	facts = track.finish_state()["facts"]
	assert_false(facts.has(W), "Wild fell back to Simple's finish: none of its own")
	assert_true(facts.has(S) and facts.has(G))
	assert_true(track.build())
	assert_eq(track.finish_state()["facts"], {}, "the track changed")
