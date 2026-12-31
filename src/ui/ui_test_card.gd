# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiTestCard
extends UiModal
## What the player sees when a test lap ends (UX 4.20). A passed test says in
## plain words how good the ride is, shows excitement, intensity and nausea
## with a number and a word, names the best moment (drop, airtime, inversions)
## and lists what to fix. A failed test says why and where, and what to try.
## Buttons: Open and ride, Just open, Ride panel, Keep building (a ride the
## engineer fixed shows the same pair as any pass, with Undo the fix).

signal ride_it_requested(ride_id: int)
signal open_requested(ride_id: int)
signal panel_requested(ride_id: int)
signal show_piece_requested(ride_id: int, segment: int)
## The park engineer's button: it fixes the track for a price (UiEngineerOffer).
signal engineer_requested(ride_id: int)
## Fix it myself: go to the builder with the piece in view (segment, or -1).
signal myself_requested(ride_id: int, segment: int)

## Rides the park engineer just fixed, and what was changed, by ride id. The
## park screen writes it when the engineer's command ran. The pass card of that
## ride reads it once and says so.
static var engineered: Dictionary = {}
## The park, ride and track version each note was written for
## (UiEngineerDesk.key_of). A note for another park, a ride taken down or a
## track that changed since is thrown away, never shown.
static var engineered_keys: Dictionary = {}


## Writes the note for a ride the engineer just fixed.
static func note_engineered(park: Park, ride_id: int, lines: PackedStringArray) -> void:
	engineered[ride_id] = lines
	engineered_keys[ride_id] = UiEngineerDesk.key_of(park, ride_id) if park != null else ""


## Throws every note away (a new park, or the screen leaving).
static func forget_engineered() -> void:
	engineered.clear()
	engineered_keys.clear()

## The piece with the worst peak of the last test, or -1 when the card does not
## know it yet (the test's peaks are worked out later, not here).
static func roughest_piece(park: Park, ride: Ride) -> int:
	if park == null or ride == null or ride.track == null:
		return -1
	var spots: Array[Dictionary] = TrackArea.sore_spots(park, ride.id, 0)
	return int(spots[0]["segment"]) if not spots.is_empty() else -1


## The piece Show piece goes to: the brake the train left too slowly when the
## cure names one (TrackArea.cure "brake_slow"), else the piece where the
## train came to grief. -1 when there is none.
static func piece_to_show(park: Park, ride: Ride) -> int:
	if ride == null or ride.track == null:
		return -1
	# A ride that passed: the roughest piece, when the test's peaks are known.
	if ride.track.test_state == TrackRide.TestState.PASSED:
		return roughest_piece(park, ride)
	if park != null:
		var cure: Dictionary = TrackArea.cure(park, ride.id)
		if str(cure.get("cure", "")) == "brake_slow" and int(cure.get("segment", -1)) >= 0:
			return int(cure["segment"])
	return ride.track.hazard_segment
## The repair button: fix the track the way TrackArea.repair says, then test again.
signal fix_requested(ride_id: int)
## Undo the fix: take the engineer's whole job back (UiParkScreen.undo_engineer_fix).
signal undo_fix_requested(ride_id: int)
## The ride is not joined to the paths: the Connect card first, then Open.
signal connect_requested(ride_id: int)
## The rough spots button: go to the next (1) or the one before (-1).
signal rough_requested(step: int)

## Warning lines of TrackRatings and what to do about each, by start of line.
const FIXES: Array = [
	["Vertical forces too high", "Ease the bottom of the biggest drop with a longer curve."],
	["Negative g too strong", "Flatten the tops of the hills."],
	["Lateral forces too high", "Lean the curves, make them larger, or brake before them."],
	["Ride is too short", "Add more track."],
	["Track is too short", "Add more track."],
	["Nothing much happens", "Add a taller drop, a loop or a faster hill."],
	["Too intense", "Ease the strongest forces, or slow the train with brakes."],
	["Only daredevils", "Ease the sharpest part to suit more guests."],
	["Most guests would feel sick", "Use fewer upside down parts and gentler curves."],
	["Many guests would feel sick", "Use fewer upside down parts and gentler curves."],
]

## A ride that fewer than this many percent of guests would ride is not worth
## opening as it is: the first button is how to make it better.
const NOBODY_PERCENT: int = 10
## Intensity above which the verdict says no guest, or only daredevils.
const NO_GUEST: int = 990
const DAREDEVILS: int = 880

## Intensity from this up (in hundredths) is too much for most guests.
const TOO_WILD: int = 750

var ride: Ride
var park: Park
var rough_button: UiButton
var _rough_state: Callable
## The two ways to mend a failed coaster, or null when the engineer cannot help.
var offer: UiEngineerOffer
## What the park engineer changed in the track that this card passes.
var fixed_lines: PackedStringArray = PackedStringArray()
var fixed_by_engineer: bool = false
## The one tap repair (with its line) under the engineer's offer, and what the
## card last read of the engineer's plan for it.
var _fix_box: Control
var _fix_signature: String = ""
var _fix_button: UiButton
var _fix_base: String = ""
var _fix_now: Dictionary = {}
var _fix_price: int = 0
var _last_need: float = 0.0
## True on a short wide screen (a phone held sideways): the card spends its width
## to save height, so every button is in sight without a drag (_compact_if_short).
var compact: bool = false
var _base_max_dp: float = 660.0
var _note: String = ""
var _built_k: float = 1.0
var _built_text: float = 1.0
var _kept_top: float = NAN
var _kept_for: Vector2 = Vector2.ZERO


## {"title", "text", "good": bool} for the three ratings in hundredths. good is
## true for a ride to be proud of and false for one with something to fix. What
## is really wrong comes first: too wild, then too sickening, then too dull,
## then the praise. Each problem has one plain fix. launch_speed is true when
## the ride has a launch speed the player can lower.
static func verdict(excitement: int, intensity: int, nausea: int, launch_speed: bool = false, def: RideDef = null, ride_in: Ride = null) -> Dictionary:
	if UiRideAdvice.is_scenic(def):
		return UiRideAdvice.scenic(intensity, TOO_WILD, def)
	var calm: String = UiRideAdvice.calm(def, ride_in)
	if def == null and launch_speed:
		calm = "Lower the launch speed, or slow the train with brakes."
	var settle: String = UiRideAdvice.settle(def)
	if intensity > NO_GUEST:
		return {"title": "Too intense", "text": "No guest will ride this. %s" % calm, "good": false}
	if intensity > DAREDEVILS:
		return {"title": "Only daredevils", "text": "Very few guests will ride it. %s" % calm, "good": false}
	if intensity >= TOO_WILD:
		return {"title": "Too wild for most guests", "text": "Many guests will skip it. %s" % calm, "good": false}
	if nausea > 750:
		return {"title": "It makes most guests sick", "text": settle, "good": false}
	if nausea > 550:
		return {"title": "A bit sickening", "text": "Many guests would feel sick. %s" % settle, "good": false}
	if excitement < 300:
		return {"title": "A bit dull", "text": "It is safe, but little happens. Try %s." % UiRideAdvice.join_ideas(UiRideAdvice.ideas(def, 3, ride_in)), "good": false}
	if excitement >= 650:
		return {"title": "A great ride!", "text": "Guests will line up for this one.", "good": true}
	var more: String = UiRideAdvice.join_ideas(UiRideAdvice.ideas(def, 2, ride_in))
	if excitement >= 450:
		return {"title": "A good ride", "text": "Guests will enjoy it. %s would make it better." % UiRideAdvice.sentence(more), "good": true}
	return {"title": "A fine ride", "text": "%s would make it livelier." % UiRideAdvice.sentence(more), "good": true}


## The best moment of the lap in words, from what the test measured. Picks the
## measurement that stands out most for its size.
static func best_moment(m: RideMeasurements) -> String:
	if m == null:
		return ""
	var best: float = 0.0
	var text: String = ""
	var options: Array = [
		[float(m.inversions) / 3.0, "%s" % ("an upside down part" if m.inversions == 1 else "%d upside down parts" % m.inversions)],
		[m.airtime / 2.5, "%.1f seconds floating off the seat" % m.airtime],
		[m.biggest_drop / 50.0, "a %d m drop" % roundi(m.biggest_drop)],
		[m.top_speed / 45.0 * 0.8, "a top speed of %d m/s" % roundi(m.top_speed)],
		[maxf(0.0, m.g_lateral - 0.8) / 0.6, "fast, sharp turns"],
	]
	for o: Array in options:
		if float(o[0]) > best and float(o[0]) >= 0.2:
			best = float(o[0])
			text = str(o[1])
	return text


## What to try after a failed lap, from what the ride type can have.
static func failed_advice(reason: String, def: RideDef = null, has_lift: bool = false) -> String:
	return UiRideAdvice.failed(reason, def, has_lift)


## True for a why line that is a warning, not praise.
static func is_warning(line: String) -> bool:
	for pair: Array in FIXES:
		if line.begins_with(str(pair[0])):
			return true
	return false


static func fix_for(line: String, def: RideDef = null, ride_in: Ride = null) -> String:
	if not is_warning(line):
		return ""
	return UiRideAdvice.fix_for(line, def, ride_in)


func _init(park_in: Park = null, ride_in: Ride = null, tall: bool = false) -> void:
	super._init(660.0 if not tall else 700.0)
	# On the open Fold the card keeps its buttons off the crease (UX 2.6).
	avoid_hinge = true
	_base_max_dp = _max_dp
	_built_k = UiScale.k
	_built_text = UiScale.text_scale
	park = park_in
	ride = ride_in
	if ride == null:
		return
	var passed: bool = ride.track != null and ride.track.test_state == TrackRide.TestState.PASSED
	# Read once: the engineer's note belongs to the first result after its work.
	if engineered.has(ride.id):
		var mine: String = UiEngineerDesk.key_of(park, ride.id) if park != null else ""
		if passed and str(engineered_keys.get(ride.id, "?")) == mine:
			fixed_by_engineer = true
			fixed_lines = engineered[ride.id] as PackedStringArray
		engineered.erase(ride.id)
		engineered_keys.erase(ride.id)
	if passed:
		_passed()
	else:
		_failed()


## A line the park screen adds to a failed card under the reason (a short block
## brake the strip no longer names). Kept when the card is built again.
func set_note(text: String) -> void:
	if text == _note:
		return
	_note = text
	if ride != null and body != null and ride.track != null and ride.track.test_state != TrackRide.TestState.PASSED:
		_rebuild()


## The window changed shape and the card was kept: it fits the new screen, built
## again at the new scale when it has to be (UiTrackPanel.rebuild).
func relayout() -> void:
	if not is_inside_tree():
		return
	# The outer panel keeps its padding and corner radius in pixels of the old scale.
	UiRescale.again_one(self, card)
	compact_for(UiScale.size_dp(get_viewport()))
	_kept_top = NAN
	_settle()


func _ready() -> void:
	compact_for(UiScale.size_dp(get_viewport()))
	super._ready()


## A short wide screen has no height to spare. At 100% to 130% text the card
## uses the width instead: a failed card's title and reason share a row, the
## engineer's lines sit side by side, and a passed card's main button sits in the
## head beside the close button. Larger text keeps one column that scrolls.
## The screen can change while the card is open (the Fold folds or opens, the phone
## turns): this is asked again on every fit and the card follows both ways, keeping
## what it shows (the engineer's plan lives in UiEngineerDesk, the repair is read
## again by the next frame).
func compact_for(size_dp: Vector2) -> bool:
	if ride == null or body == null:
		return compact
	var want: bool = is_short(size_dp)
	# Built at another scale (the window changed shape, the text size changed): every
	# length in it is stale, so it is built again.
	var rescaled: bool = not is_equal_approx(_built_k, UiScale.k) or not is_equal_approx(_built_text, UiScale.text_scale)
	if want == compact and not rescaled:
		return compact
	if compact or rescaled:
		# The card is built again in its tall layout.
		_rebuild()
		compact = false
	if want:
		# The whole width: five buttons in one row, not four and one cut off below.
		var safe_dp: float = UiScale.safe_rect(get_viewport()).size.x / UiScale.k if is_inside_tree() else size_dp.x
		_max_dp = maxf(_base_max_dp, safe_dp - 16.0)
		return _apply_compact()
	_max_dp = _base_max_dp
	return false


## A short wide screen (under 480 dp tall, wider than 1.4 times its height) at 100%
## to 130% text.
static func is_short(size_dp: Vector2) -> bool:
	return UiScale.text_scale <= 1.3 and UiScale.form_of(size_dp) == UiScale.Form.COMPACT and size_dp.x >= size_dp.y * 1.4


## Builds the card's content again in the tall layout and puts back what the park
## screen added to it.
func _rebuild() -> void:
	if _wrapped:
		var scroller: ScrollContainer = null
		for child: Node in card.get_children():
			if child is ScrollContainer:
				scroller = child as ScrollContainer
		if scroller != null:
			scroller.remove_child(body)
			card.remove_child(scroller)
			scroller.queue_free()
			card.add_child(body)
		_wrapped = false
	# Taken off now, freed at the end of the frame: the tutorial may hold the close
	# button as its target for the rest of this frame.
	for child: Node in body.get_children():
		body.remove_child(child)
		child.queue_free()
	offer = null
	rough_button = null
	_fix_box = null
	_fix_button = null
	_fix_signature = ""
	_fix_base = ""
	_last_need = 0.0
	_band_pad = null
	_built_k = UiScale.k
	_built_text = UiScale.text_scale
	var passed: bool = ride.track != null and ride.track.test_state == TrackRide.TestState.PASSED
	if passed:
		_passed()
	else:
		_failed()
	var rough: Callable = _rough_state
	_rough_state = Callable()
	if rough.is_valid():
		add_rough(rough)


func _apply_compact() -> bool:
	var head: HBoxContainer = body.get_child(0) as HBoxContainer
	if head == null:
		return false
	compact = true
	var passed: bool = ride.track != null and ride.track.test_state == TrackRide.TestState.PASSED
	if passed:
		# The main button moved under the title by _buttons goes beside it instead.
		var main: UiButton = body.get_child(1) as UiButton if body.get_child_count() > 1 else null
		if main != null and main.look == UiButton.Look.PRIMARY:
			body.remove_child(main)
			head.add_child(main)
			head.move_child(main, head.get_child_count() - 2)
			main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			main.size_flags_stretch_ratio = 1.4
			main.custom_minimum_size.x = UiScale.dp(200.0)
		return true
	# Failed: the title above the reason, in the one row with the close button.
	var title: Label = head.get_child(0) as Label
	var reason: Label = body.get_child(1) as Label if body.get_child_count() > 1 else null
	if title != null and reason != null:
		head.remove_child(title)
		body.remove_child(reason)
		title.add_theme_font_size_override(&"font_size", UiScale.sp(12.0))
		title.add_theme_color_override(&"font_color", UiPal.SOFT)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var words: VBoxContainer = UiKit.vbox(0.0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(title)
		words.add_child(reason)
		head.add_child(words)
		head.move_child(words, 0)
	if offer != null:
		offer.side_by_side()
	return true


func _passed() -> void:
	var has_launch: bool = TrackArea.speed_limits(ride.def, "launch").y > 0 and ride.track != null and ride.track.launch_speed > 0.0
	var v: Dictionary = verdict(ride.excitement, ride.intensity, ride.nausea, has_launch, ride.def, ride)
	var scenic: bool = UiRideAdvice.is_scenic(ride.def)
	var good: bool = bool(v["good"])
	var head: HBoxContainer = UiKit.hbox(10.0)
	head.add_child(UiIconView.new(&"star" if good else &"warn", 36.0))
	var words: VBoxContainer = UiKit.vbox(0.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiKit.label("Test passed. %s" % UiEngineerWords.FIXED if fixed_by_engineer else "Test passed", 12.0, UiPal.SOFT))
	words.add_child(UiKit.label(str(v["title"]), 20.0, UiPal.INK, true))
	head.add_child(words)
	var close_button: UiButton = UiKit.button("", UiButton.Look.NORMAL, &"close", 48.0, 48.0)
	close_button.pressed.connect(close)
	head.add_child(close_button)
	body.add_child(head)
	# A ride that passed but few guests would ride: the engineer's two choices
	# come straight under the title, never for a ride he has just fixed.
	if park != null and not fixed_by_engineer and UiEngineerDesk.calming(park, ride.id):
		_add_offer()
	# Two columns when there is room. Large text goes in one column that scrolls.
	var columns: BoxContainer = UiKit.hbox(16.0) if UiScale.text_scale < 1.4 else UiKit.vbox(8.0)
	body.add_child(columns)
	var left: VBoxContainer = UiKit.vbox(6.0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size.x = UiScale.dp(260.0)
	columns.add_child(left)
	left.add_child(UiKit.label(str(v["text"]), 14.0))
	for pair: Array in [["Excitement", ride.excitement], ["Intensity", ride.intensity], ["Nausea", ride.nausea]]:
		left.add_child(rating_row(str(pair[0]), int(pair[1]), scenic))
	var right: VBoxContainer = UiKit.vbox(6.0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = UiScale.dp(220.0)
	columns.add_child(right)
	var measured: RideMeasurements = ride.track.measurements if ride.track != null else null
	var moment: String = best_moment(measured)
	var best_row: HBoxContainer = UiKit.hbox(6.0)
	best_row.add_child(UiIconView.new(&"star", 20.0))
	if scenic:
		var trip: String = "A lap is %d m and takes %d s." % [roundi(measured.length), roundi(measured.lap_time)] if measured != null and measured.lap_time > 0.0 else "A calm ride round the track."
		best_row.add_child(UiKit.label(trip, 14.0, UiPal.INK, true))
	else:
		best_row.add_child(UiKit.label("Best moment: %s." % moment if not moment.is_empty() else "Best moment: nothing stands out yet.", 14.0, UiPal.INK, true))
	right.add_child(best_row)
	if park != null:
		var suits: int = park.rides.suits_percent(ride)
		if suits >= 0:
			right.add_child(UiKit.label("Suits about %d%% of guests." % suits, 14.0))
	# A park with a coaster goal: whether this one counts for it, in one line.
	var goal_words: String = UiText.coaster_goal_note(park, ride)
	if not goal_words.is_empty():
		var goal_label: Label = UiKit.label(goal_words, 13.0, UiPal.INK, true)
		goal_label.name = &"GoalNote"
		# In the shorter column: the engineer's list makes the right one the long one.
		(left if fixed_by_engineer else right).add_child(goal_label)
	if fixed_by_engineer:
		var changed: VBoxContainer = UiKit.vbox(2.0)
		changed.name = &"EngineerChanges"
		changed.add_child(UiKit.label("The engineer changed:", 14.0, UiPal.INK, true))
		for words_line: String in fixed_lines:
			changed.add_child(UiKit.label(words_line, 13.0))
		right.add_child(changed)
	var shown: int = 0
	var spent_force: bool = false
	for line: String in ride.why:
		if shown >= 3 or not is_warning(line):
			continue
		# A calm ride is not judged by its length.
		if scenic and line.contains("too short"):
			continue
		var cost: int = UiRideAdvice.cost_percent(line, measured, ride.def) if UiRideAdvice.costs_excitement(line) else 0
		var force: bool = line.contains("forces") or line.begins_with("Negative g")
		if force and spent_force:
			cost = 0
		spent_force = spent_force or force
		var text: String = line + "."
		if cost > 0:
			text += " It costs about %d%% of the excitement." % cost
		text += " " + fix_for(line, ride.def, ride)
		# A ride that still rates well gets a calm tip. One with a problem gets
		# the warning color.
		if bool(v["good"]):
			right.add_child(UiKit.label("Tip: " + text.strip_edges(), 13.0, UiPal.SOFT))
		else:
			right.add_child(UiKit.label(text.strip_edges(), 13.0, UiPal.RED))
		shown += 1
	_buttons(true)


## True when hardly any guest would ride it as built. Without a park to ask,
## the intensity says it.
static func nobody_rides(park_in: Park, ride_in: Ride) -> bool:
	if park_in != null:
		var suits: int = park_in.rides.suits_percent(ride_in)
		if suits >= 0:
			return suits < NOBODY_PERCENT
	return ride_in.intensity > 880


## True when the paths do not reach the ride (or it has no gates yet). A ride
## that is not in the park is judged by its gates alone.
static func needs_connecting(park_in: Park, ride_in: Ride) -> bool:
	if park_in != null and park_in.rides.ride(ride_in.id) == ride_in:
		return not RideLink.problem(park_in, ride_in).is_empty()
	return ride_in.entrance.x < 0 or ride_in.exit.x < 0


## The Connect button's words: what one tap does for this ride.
static func connect_words(park_in: Park, ride_in: Ride) -> String:
	if park_in != null and park_in.rides.ride(ride_in.id) == ride_in:
		return ToolText.connect_label(park_in, ride_in)
	return "Place entrance and exit, connect, open"


## The repair button's words: what it does and what it costs ("Make this climb
## a lift, $305"). A repair that costs nothing, or a park with no money, shows
## the label alone.
static func fix_label(park: Park, fix: Dictionary) -> String:
	var text: String = str(fix.get("label", "Fix it"))
	var priced: CommandResult = park.check(fix["command"])
	if priced.ok and priced.cost > 0 and park.finance.enabled:
		text += ", %s" % UiKit.money(priced.cost)
	return text


func _failed() -> void:
	add_title("Test failed", true)
	var reason: String = ride.test_fail if not ride.test_fail.is_empty() else "The train did not finish a lap."
	# With a repair button, the button says what to do: the card does not say it twice.
	var fix: Dictionary = TrackArea.repair(park, ride.id) if park != null else {}
	if not fix.is_empty():
		reason = without_repair(reason, str(fix.get("label", "")))
	body.add_child(UiKit.label(reason, 16.0, UiPal.INK, true))
	if not _note.is_empty():
		var note_label: Label = UiKit.label(_note, 14.0, UiPal.INK, true)
		note_label.name = &"NoteWords"
		body.add_child(note_label)
	var lifted: bool = false
	if ride.track != null:
		for seg: TrackSegment in ride.track.segments:
			if seg.flags & TrackSegment.FLAG_LIFT != 0:
				lifted = true
				break
	# A train that stalled in a loop or roll: say how much higher the hill before it
	# should start (the card's own words, from the cure the sim worked out).
	var cure: String = ToolText.cure_words(park, ride.id) if park != null else ""
	if not cure.is_empty():
		var cure_label: Label = UiKit.label(cure, 14.0, UiPal.INK, true)
		cure_label.name = &"CureWords"
		body.add_child(cure_label)
	elif fix.is_empty():
		body.add_child(UiKit.label(failed_advice(reason, ride.def, lifted), 14.0))
	if park != null and TrackEngineer.can_help(park, ride.id):
		_add_offer()
	_buttons(false)


## The engineer's two choices (UiEngineerOffer) in the card's body.
func _add_offer() -> void:
	offer = UiEngineerOffer.new(park, ride.id, 620.0)
	offer.slice_us = UiEngineerDesk.FAST_SLICE_US
	offer.engineer_requested.connect(func(id: int) -> void:
		engineer_requested.emit(id)
		close())
	offer.myself_requested.connect(func(id: int, segment: int) -> void:
		myself_requested.emit(id, segment)
		close())
	body.add_child(offer)


## The why line without a closing sentence that is the repair button's words
## ("The train came in too fast. Add brakes before the station." with the
## button "Add brakes before the station").
static func without_repair(reason: String, label: String) -> String:
	var text: String = reason.strip_edges()
	var said: String = label.strip_edges().trim_suffix(".")
	if said.is_empty():
		return text
	var at: int = text.rfind(". ")
	if at >= 0 and text.substr(at + 2).strip_edges().trim_suffix(".").to_lower() == said.to_lower():
		return text.left(at + 1)
	return text


## Adds the rough spots button next to Keep building. state returns
## {"count", "pending"}. A tap closes the card and goes to the first spot.
func add_rough(state: Callable) -> void:
	var keep: Node = find_child("KeepButton", true, false)
	if keep == null or keep.get_parent() == null or not state.is_valid():
		return
	_rough_state = state
	rough_button = UiKit.button("Rough spots", UiButton.Look.NORMAL, &"warn", 120.0, 48.0)
	rough_button.name = &"RoughButton"
	rough_button.inline = true
	rough_button.pressed.connect(func() -> void:
		rough_requested.emit(1)
		close())
	rough_button.long_pressed.connect(func() -> void:
		rough_requested.emit(-1)
		close())
	var row: Node = keep.get_parent()
	row.add_child(rough_button)
	row.move_child(rough_button, keep.get_index())
	_update_rough()
	set_process(true)


func _process(_delta: float) -> void:
	_update_rough()
	_update_fix()
	_update_fit()
	_clear_buttons_of_band()


## On the open Fold a card that is too tall to stand wholly above or below the
## hinge band (UiModal) cannot put an empty stretch between two of its rows when the
## buttons are inside one of them, as the engineer's two choices are. So the card
## moves up or down, as little as it can, until no button is in the band. The
## content stays as it is. A card that scrolls cannot move: an empty stretch goes
## above the row the band hits instead (_pad_over_band), at the top of the list.
func _clear_buttons_of_band() -> void:
	if not avoid_hinge or not _laid_out or card == null or not is_inside_tree():
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		# Nothing moves under a finger that is down (touches come as the left button too).
		return
	if _wrapped:
		_pad_over_band()
		return
	var screen_dp: Vector2 = UiScale.size_dp(get_viewport())
	if not UiScale.has_hinge_band(screen_dp):
		return
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var gap: float = UiScale.dp(2.0)
	var band_top: float = UiScale.dp(band.x) - gap
	var band_end: float = UiScale.dp(band.y) + gap
	var top: float = card.position.y
	# Each button as its offset from the card's top and its height.
	var spans: Array[Vector2] = []
	for button: UiButton in _visible_buttons(card):
		var rect: Rect2 = button.get_global_rect()
		if rect.size.x < 1.0:
			continue
		spans.append(Vector2(rect.position.y - top, rect.size.y))
	if spans.is_empty() or not _hits_band(top, spans, band_top, band_end):
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var margin: float = UiScale.dp(8.0)
	var low: float = safe.position.y + margin
	var high: float = safe.end.y - margin - card.size.y
	if high < low:
		# Nearly the whole screen: it grows and scrolls with the stretch above the row.
		_pad_over_band()
		return
	# The tops just clear of each button's passage over the band, and the ends.
	var tries: Array[float] = [low, high]
	for span: Vector2 in spans:
		tries.append(band_top - span.x - span.y)
		tries.append(band_end - span.x)
	var best: float = NAN
	for t: float in tries:
		if t < low - 0.5 or t > high + 0.5 or _hits_band(t, spans, band_top + 0.5, band_end - 0.5):
			continue
		if is_nan(best) or absf(t - top) < absf(best - top):
			best = t
	if is_nan(best):
		_pad_over_band()
		return
	card.position.y = best
	_kept_top = best


var _band_pad: Control = null
var _pad_wait: int = 0


## A card that cannot move clear (it scrolls, or fills the screen), at the top of its
## list: the first button that stands in the band gets an empty stretch above its
## row, and the stretch grows by how far the button still is from the band's far side
## until it clears. The card sits in a scroll list that re-centers as it grows, so a
## button does not move by the whole stretch each time: each look is taken after the
## last change has been laid out (three frames), and the stretch only grows.
func _pad_over_band() -> void:
	var frame: int = Engine.get_process_frames()
	if frame < _pad_wait:
		return
	var scroller: ScrollContainer = null
	for child: Node in card.get_children():
		if child is ScrollContainer:
			scroller = child as ScrollContainer
	var screen_dp: Vector2 = UiScale.size_dp(get_viewport())
	if (scroller != null and scroller.scroll_vertical != 0) or (scroller == null and _wrapped) or not UiScale.has_hinge_band(screen_dp):
		return
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var band_top: float = UiScale.dp(band.x) - UiScale.dp(2.0)
	var band_end: float = UiScale.dp(band.y) + UiScale.dp(2.0)
	var found: Array = []
	_buttons_by_pad(body, false, found)
	var hit: UiButton = null
	var hit_y: float = 0.0
	for entry: Array in found:
		var button: UiButton = entry[0] as UiButton
		var rect: Rect2 = button.get_global_rect()
		if rect.size.x < 1.0:
			continue
		if rect.end.y > band_top and rect.position.y < band_end:
			hit = button
			hit_y = rect.position.y
			break
	if hit == null:
		return
	var row: Control = pad_row(hit, card)
	if row == null:
		return
	if _band_pad == null or not is_instance_valid(_band_pad):
		_band_pad = Control.new()
		_band_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band_pad.name = &"BandPad"
	place_pad(_band_pad, row)
	_band_pad.custom_minimum_size.y += maxf((band_end - hit_y) * 0.6, UiScale.dp(2.0))
	_pad_wait = frame + 3


## The part of the card the stretch goes above, for a button in the band: the button's
## own row of a column. Two choices side by side are two columns of one row, so the
## stretch goes above that whole row and moves both. Null when there is none.
static func pad_row(hit: Control, stop: Node) -> Control:
	var row: Control = hit
	while row.get_parent() != null and row.get_parent() != stop:
		var up: Node = row.get_parent()
		if up is VBoxContainer and not (up.get_parent() is HBoxContainer):
			return row
		if not (up is Control):
			return null
		row = up as Control
	return null


## Puts the stretch right above the row. One that stands above it already stays where
## it is: growing it there only ever moves the row down, never back up.
static func place_pad(pad: Control, row: Control) -> void:
	var column: Node = row.get_parent()
	if pad.get_parent() == column and pad.get_index() < row.get_index():
		return
	if pad.get_parent() != column:
		if pad.get_parent() != null:
			pad.get_parent().remove_child(pad)
		column.add_child(pad)
	column.move_child(pad, row.get_index())


## Every visible button under the node, in the order they stand, each with whether the
## band's stretch lies above it.
func _buttons_by_pad(node: Node, after_pad: bool, out: Array) -> bool:
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return after_pad
	if node == _band_pad:
		return true
	if node is UiButton:
		out.append([node, after_pad])
	for child: Node in node.get_children():
		after_pad = _buttons_by_pad(child, after_pad, out)
	return after_pad


static func _hits_band(top: float, spans: Array[Vector2], band_top: float, band_end: float) -> bool:
	for span: Vector2 in spans:
		if top + span.x + span.y > band_top and top + span.x < band_end:
			return true
	return false


func _visible_buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return out
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		out.append_array(_visible_buttons(child))
	return out


## The card's top stays where it stood when its height changes (the engineer's
## plan coming in, the repair showing), so a button under a finger does not move:
## the card grows down. UiModal centers it again on every fit; only the first fit
## after layout and a new screen size are allowed to.
func _fit() -> void:
	super()
	if card == null:
		return
	if is_inside_tree():
		var was: bool = compact
		compact_for(UiScale.size_dp(get_viewport()))
		if compact != was:
			# The other layout has another height: it is centered once it is laid out.
			_kept_top = NAN
			_settle()
			return
	# Growing down from the top that stays, not from the middle for a frame (UiModal
	# lets it grow both ways).
	card.grow_vertical = Control.GROW_DIRECTION_END
	if not is_inside_tree():
		return
	if compact and offer != null:
		# A short screen has no room to grow into once the plan comes: the card starts
		# at the top margin and grows down, so nothing under a finger moves.
		card.position.y = UiScale.safe_rect(get_viewport()).position.y + UiScale.dp(8.0)
	if not _laid_out:
		return
	# A card that scrolls leaves room between the content and the scroll bar. The
	# constant is in the 4.7 class reference (ScrollContainer, theme items), the gap
	# between the vertical bar and the content; a picture with and without showed it.
	for child: Node in card.get_children():
		if child is ScrollContainer:
			child.add_theme_constant_override(&"scrollbar_h_separation", roundi(UiScale.dp(12.0)))
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	if is_nan(_kept_top) or _kept_for != safe.size:
		_kept_top = card.position.y
		_kept_for = safe.size
		return
	card.position.y = top_kept(_kept_top, safe, card.size.y)
	if avoid_hinge:
		_clear_of_hinge(safe, UiScale.size_dp(get_viewport()))
	_kept_top = card.position.y


## Where the card's top goes when it is fit again: where it was, while the card
## still stands inside the safe area with the same margin UiModal leaves (half of
## its 16 dp). Else centered, as UiModal does, so a card that grew to the screen's
## height has the same margins whichever way it came.
static func top_kept(was: float, safe: Rect2, height: float) -> float:
	var margin: float = UiScale.dp(8.0)
	if was >= safe.position.y + margin - 1.0 and was + height <= safe.end.y - margin + 1.0:
		return was
	return maxf(safe.position.y, safe.position.y + (safe.size.y - height) * 0.5)


## The engineer's lines and the repair come in after the card is up, so the card
## can grow past the screen. Whenever its content changes height it is fitted
## again: a card too tall for the screen scrolls (UiModal), title and X with it,
## and the main button stays up under the title.
func _update_fit() -> void:
	var need: float = card.get_combined_minimum_size().y
	if is_equal_approx(need, _last_need):
		return
	_last_need = need
	_settle()


## Hides the one tap repair when the engineer's plan is the same change or costs
## no more than it (UiEngineerDesk.repair_stands): two paid buttons for one change
## are a coin toss. Shows it again when the plan changes.
func _update_fix() -> void:
	if _fix_box == null or not is_instance_valid(_fix_box) or park == null or ride == null:
		return
	var asked: int = int(UiEngineerDesk.plan(park, ride.id).get("cost", 0))
	var base: String = "%d|%d" % [UiEngineerDesk.state(park, ride.id), asked]
	if base != _fix_base:
		_fix_base = base
		_fix_now = TrackArea.repair(park, ride.id)
		_fix_price = int(park.check(_fix_now["command"]).cost) if _fix_now.has("command") else 0
	# The money too: the card follows what can be paid while it is open.
	var signature: String = "%s|%s|%s" % [base, park.finance.can_pay(asked), park.finance.can_pay(_fix_price)]
	if signature == _fix_signature:
		return
	_fix_signature = signature
	_fix_box.visible = UiEngineerDesk.repair_stands(park, ride.id, _fix_now)
	# Grey with its reason, or live, as the cash says now.
	if _fix_button != null and _fix_now.has("command"):
		var priced: CommandResult = park.check(_fix_now["command"])
		_fix_button.disabled = not priced.ok
		_fix_button.reason = ToolText.reason(park, priced) if not priced.ok else ""


func _update_rough() -> void:
	if rough_button == null or not _rough_state.is_valid():
		return
	var state: Dictionary = _rough_state.call()
	var pending: bool = bool(state.get("pending", false))
	var count: int = int(state.get("count", 0))
	rough_button.visible = pending or count > 0
	rough_button.disabled = pending
	rough_button.reason = "Looking at the test..."
	rough_button.label = "Rough spots..." if pending else "Rough spots: %d" % count


func rating_row(name_text: String, hundredths: int, small: bool = false) -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox(8.0)
	var size: float = 12.0 if small else 14.0
	var name_label: Label = UiKit.label(name_text, size, UiPal.INK, false, false)
	name_label.custom_minimum_size.x = UiScale.dp(84.0) * maxf(1.0, UiScale.text_scale)
	row.add_child(name_label)
	var bar: UiBar = UiBar.new(10.0 if small else 14.0)
	bar.value = clampf(float(hundredths) / 1000.0, 0.0, 1.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var number: Label = UiKit.label("%s %s" % [UiKit.rating(hundredths), UiKit.rating_word(hundredths)], size, UiPal.INK, true, false)
	number.custom_minimum_size.x = UiScale.dp(104.0) * maxf(1.0, UiScale.text_scale * 0.9)
	row.add_child(number)
	return row


func _buttons(passed: bool) -> void:
	var id: int = ride.id
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var primary_keep: bool = false
	if passed:
		if offer != null:
			# The engineer's offer holds the one main button. Connecting and
			# opening stay one tap away, as quiet buttons: the player may keep the
			# ride as it is.
			if needs_connecting(park, ride):
				var connect_calm: UiButton = UiKit.button(connect_words(park, ride), UiButton.Look.NORMAL, &"", 120.0, 56.0)
				connect_calm.name = &"ConnectButton"
				var room_calm: float = UiScale.dp(260.0 if UiScale.text_scale <= 1.3 else 300.0)
				connect_calm.custom_minimum_size.x = room_calm
				UiKit.fit_wrapped(connect_calm, room_calm)
				connect_calm.pressed.connect(func() -> void:
					connect_requested.emit(id)
					close())
				row.add_child(connect_calm)
			elif ride.state != Ride.State.OPEN:
				var open_calm: UiButton = UiKit.button("Open ride", UiButton.Look.NORMAL, &"", 120.0, 56.0)
				open_calm.name = &"open_button"
				open_calm.pressed.connect(func() -> void:
					open_requested.emit(id)
					close())
				row.add_child(open_calm)
		elif nobody_rides(park, ride) and ride.state != Ride.State.OPEN:
			# Nobody would ride it: what the card advises, making it better, is the
			# one big button (Keep building). Connecting and opening it stay
			# possible, as quiet buttons. Fixed by the engineer or not.
			primary_keep = true
			if needs_connecting(park, ride):
				var connect_quiet: UiButton = UiKit.button(connect_words(park, ride), UiButton.Look.NORMAL, &"", 120.0, 56.0)
				connect_quiet.name = &"ConnectButton"
				# The words wrap by the width the button is given, so give it one.
				var room: float = UiScale.dp(260.0 if UiScale.text_scale <= 1.3 else 300.0)
				connect_quiet.custom_minimum_size.x = room
				UiKit.fit_wrapped(connect_quiet, room)
				connect_quiet.pressed.connect(func() -> void:
					connect_requested.emit(id)
					close())
				row.add_child(connect_quiet)
			else:
				var open_anyway: UiButton = UiKit.button("Open anyway", UiButton.Look.NORMAL, &"", 120.0, 56.0)
				open_anyway.name = &"open_button"
				open_anyway.pressed.connect(func() -> void:
					open_requested.emit(id)
					close())
				row.add_child(open_anyway)
		elif needs_connecting(park, ride):
			# Nothing can open before the paths reach it: Connect comes first,
			# with its price on the card, and Open after that.
			var connect: UiButton = UiKit.primary(connect_words(park, ride))
			connect.name = &"ConnectButton"
			connect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UiKit.fit_wrapped(connect, UiScale.dp(360.0))
			connect.pressed.connect(func() -> void:
				connect_requested.emit(id)
				close())
			body.add_child(connect)
			body.move_child(connect, 1)
		else:
			var ride_it: UiButton = UiKit.primary("Ride it", &"coaster")
			ride_it.name = &"RideItButton"
			ride_it.inline = true
			if ride.state != Ride.State.OPEN and ride.state != Ride.State.TESTING:
				ride_it.label = "Open and ride"
			ride_it.pressed.connect(func() -> void:
				ride_it_requested.emit(id)
				close())
			row.add_child(ride_it)
			if ride.state != Ride.State.OPEN:
				var open_button: UiButton = UiKit.button("Just open", UiButton.Look.NORMAL, &"", 120.0, 56.0)
				open_button.name = &"open_button"
				open_button.pressed.connect(func() -> void:
					open_requested.emit(id)
					close())
				row.add_child(open_button)
		var panel_button: UiButton = UiKit.button("Ride panel", UiButton.Look.NORMAL, &"", 120.0, 56.0)
		panel_button.pressed.connect(func() -> void:
			panel_requested.emit(id)
			close())
		row.add_child(panel_button)
		row.add_child(UiDesignSave.make_button(park, id))
	else:
		var segment: int = piece_to_show(park, ride)
		var fix: Dictionary = TrackArea.repair(park, id)
		if not fix.is_empty():
			# With the engineer's two choices above, the one tap repair is a
			# smaller third button in the row. Without them it is the main one.
			var small: bool = offer != null
			var fix_button: UiButton = UiKit.button(fix_label(park, fix), UiButton.Look.NORMAL, &"", 120.0, 48.0) if small else UiKit.primary(fix_label(park, fix))
			fix_button.name = &"FixButton"
			if not small:
				fix_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UiKit.fit_wrapped(fix_button, UiScale.dp(360.0) if not small else UiScale.dp(260.0))
			if small:
				fix_button.custom_minimum_size.y = maxf(fix_button.custom_minimum_size.y, UiScale.dp(48.0))
				# At large text the words wrap by the width the button is given.
				# The words wrap by the width the button is given, so give it one.
				fix_button.custom_minimum_size.x = UiScale.dp(260.0 if UiScale.text_scale <= 1.3 else 300.0)
			var priced: CommandResult = park.check(fix["command"])
			fix_button.disabled = not priced.ok
			fix_button.reason = ToolText.reason(park, priced) if not priced.ok else ""
			fix_button.pressed.connect(func() -> void:
				fix_requested.emit(id)
				close())
			# Right under the title, as wide as the card, so a long label wraps and
			# the button is on screen at any text size without scrolling.
			if small:
				# With the line of what it does (the engineer's change may be another),
				# or gone when the engineer's plan is the same change.
				var box: VBoxContainer = UiKit.vbox(4.0)
				box.mouse_filter = Control.MOUSE_FILTER_IGNORE
				box.add_child(fix_button)
				var about: Label = UiKit.label(UiEngineerWords.repair_note(str(fix.get("label", ""))), 13.0, UiPal.INK, false)
				about.name = &"FixNote"
				box.add_child(about)
				box.visible = false
				_fix_box = box
				_fix_button = fix_button
				row.add_child(box)
				set_process(true)
			else:
				body.add_child(fix_button)
				body.move_child(fix_button, 1)
		if segment >= 0 and offer == null:
			# The line above names where the train stopped, so say when this goes to the brake.
			var show_words: String = "Show piece" if segment == ride.track.hazard_segment else "Show brake"
			var show: UiButton = UiKit.button(show_words, UiButton.Look.NORMAL, &"", 120.0, 56.0) if not fix.is_empty() else UiKit.primary(show_words)
			show.pressed.connect(func() -> void:
				show_piece_requested.emit(id, segment)
				close())
			row.add_child(show)
	var fix_job: Dictionary = UiEngineerDesk.fix_of(park, id) if park != null else {}
	var undo_fix: UiButton = null
	if not fix_job.is_empty():
		undo_fix = UiKit.button(UiEngineerWords.UNDO, UiButton.Look.NORMAL, &"undo", 160.0 * maxf(1.0, UiScale.text_scale * 0.9), 56.0)
		undo_fix.name = &"UndoFixButton"
		undo_fix.pressed.connect(func() -> void:
			undo_fix_requested.emit(id)
			close())
		var note: Label = UiKit.label(UiEngineerWords.undo_note(park, fix_job), 13.0, UiPal.INK)
		note.name = &"UndoFixNote"
		body.add_child(note)
	var lead: UiButton = null
	if row.get_child_count() > 0:
		var first: UiButton = row.get_child(0) as UiButton
		if first != null and first.look == UiButton.Look.PRIMARY:
			lead = first
	var keep: UiButton = UiKit.primary("Keep building") if primary_keep else UiKit.button("Keep building", UiButton.Look.NORMAL, &"", 120.0, 56.0)
	keep.name = &"KeepButton"
	keep.pressed.connect(close)
	row.add_child(keep)
	if undo_fix != null:
		row.add_child(undo_fix)
		row.move_child(undo_fix, 0 if lead == null else 1)
	body.add_child(row)
	# On a short screen, and at large text, the card scrolls and a button at the
	# bottom would be out of sight, so the main button always goes up under the
	# title, as wide as the card (like Connect). The rest stay in the row.
	var main: UiButton = lead
	if main == null and primary_keep:
		main = keep
	if main != null:
		row.remove_child(main)
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(main)
		body.move_child(main, 1)
