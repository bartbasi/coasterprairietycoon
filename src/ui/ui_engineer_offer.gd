# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEngineerOffer
extends VBoxContainer
## The two ways to mend a coaster that failed its test: the park engineer, for
## a price, or the player in the builder. Two buttons of the same size. The
## engineer's button says "Park engineer" while the search runs (UiEngineerDesk,
## a slice a frame), then the whole price. Under each button is a line of what
## it does. The block hides itself when the engineer cannot help.

signal engineer_requested(ride_id: int)
signal myself_requested(ride_id: int, segment: int)

var park: Park
var ride_id: int = 0
## One button above the other (the narrow ride panel, large text).
var stacked: bool = false
var engineer_button: UiButton
var myself_button: UiButton
var engineer_note: Label
var myself_note: Label
var changes_box: VBoxContainer
var dots: UiLookingDots
## A ride that passed but few guests would ride: the lead line, and "quiet" set
## by the ride panel, where the engineer's button is not the main one.
var intro: Label
var quiet: bool = false
var calm: bool = false
var _left: VBoxContainer
## How the ride will rate after the change (one line, with a warning icon when
## it will be too wild). Shown only for a plan that says so.
var after_row: HBoxContainer
var after_label: Label
var after_icon: UiIconView
## Microseconds of search a frame this block asks for (the card asks for more).
var slice_us: int = UiEngineerDesk.SLICE_US

var _signature: String = ""
var _room_px: float = 0.0


## room_dp is the width the block has, for wrapping the button words.
func _init(park_in: Park = null, ride_id_in: int = 0, room_dp: float = 360.0, stacked_in: bool = false) -> void:
	park = park_in
	ride_id = ride_id_in
	stacked = stacked_in or UiScale.text_scale > 1.3
	_room_px = UiScale.dp(room_dp)
	name = &"EngineerOffer"
	add_theme_constant_override(&"separation", roundi(UiScale.dp(6.0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro = UiKit.label("", 14.0, UiPal.INK, true)
	intro.name = &"CalmLead"
	intro.visible = false
	add_child(intro)
	var buttons: BoxContainer = UiKit.vbox(8.0) if stacked else UiKit.hbox(8.0)
	engineer_button = UiKit.primary(UiEngineerWords.ASK)
	engineer_button.name = &"EngineerButton"
	engineer_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	engineer_button.pressed.connect(func() -> void: engineer_requested.emit(ride_id))
	myself_button = UiKit.button(UiEngineerWords.MYSELF, UiButton.Look.NORMAL, &"build", 120.0, 56.0)
	myself_button.name = &"MyselfButton"
	myself_button.font_sp = 16.0
	myself_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	myself_button.pressed.connect(func() -> void: myself_requested.emit(ride_id, piece()))
	var left: VBoxContainer = UiKit.vbox(4.0)
	_left = left
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(engineer_button)
	var note_row: HBoxContainer = UiKit.hbox(8.0)
	engineer_note = UiKit.label(UiEngineerWords.ASK_NOTE, 13.0, UiPal.INK)
	engineer_note.name = &"EngineerNote"
	note_row.add_child(engineer_note)
	dots = UiLookingDots.new()
	dots.name = &"LookingDots"
	dots.visible = false
	note_row.add_child(dots)
	left.add_child(note_row)
	after_row = UiKit.hbox(6.0)
	after_row.name = &"AfterLine"
	after_icon = UiIconView.new(&"warn", 18.0)
	after_row.add_child(after_icon)
	after_label = UiKit.label("", 13.0, UiPal.INK, true)
	after_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	after_row.add_child(after_label)
	after_row.visible = false
	changes_box = UiKit.vbox(2.0)
	changes_box.name = &"Changes"
	# What the engineer will do runs the full width under both buttons: a short
	# screen has no room for it in one narrow column, and when his plan comes in the
	# second button stays where it was.
	var right: VBoxContainer = UiKit.vbox(4.0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(myself_button)
	myself_note = UiKit.label(UiEngineerWords.MYSELF_NOTE, 13.0, UiPal.INK)
	myself_note.name = &"MyselfNote"
	right.add_child(myself_note)
	buttons.add_child(left)
	buttons.add_child(right)
	add_child(buttons)
	if stacked:
		# One column: what comes of the engineer's plan stands under his button, not
		# under Fix it myself, where it would read as that button's.
		left.add_child(after_row)
		left.add_child(changes_box)
	else:
		add_child(after_row)
		add_child(changes_box)
	visible = false
	if park != null:
		refresh()


## On a short wide screen: what the engineer will do and what comes of it share
## one row under the two buttons, so the block is one line shorter.
func side_by_side() -> void:
	if after_row.get_parent() != self or changes_box.get_parent() != self:
		return
	var row: HBoxContainer = UiKit.hbox(16.0)
	row.name = &"Details"
	remove_child(after_row)
	remove_child(changes_box)
	changes_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	after_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(changes_box)
	after_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(after_row)
	add_child(row)


## The piece where the test went wrong, or -1.
func piece() -> int:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	return UiTestCard.piece_to_show(park, r) if r != null else -1


func _process(_delta: float) -> void:
	if park == null or not visible:
		return
	UiEngineerDesk.work(park, ride_id, false, slice_us)
	refresh()


## Reads the desk and the cash and sets the words. Cheap when nothing changed.
func refresh() -> void:
	if park == null:
		visible = false
		return
	var state: int = UiEngineerDesk.state(park, ride_id)
	visible = state != UiEngineerDesk.State.NONE
	set_process(visible)
	if not visible:
		_signature = ""
		return
	var plan: Dictionary = UiEngineerDesk.plan(park, ride_id)
	var cost: int = int(plan.get("cost", 0))
	var why: String = UiEngineerDesk.why(park, ride_id)
	var lines: PackedStringArray = UiEngineerDesk.lines(plan)
	var unpaid: String = _unpaid(plan, cost)
	if UiEngineerDesk.state(park, ride_id) != state:
		# The plan was found stale just now (the track or the money changed):
		# the desk started a new search.
		state = UiEngineerDesk.state(park, ride_id)
		plan = UiEngineerDesk.plan(park, ride_id)
		cost = int(plan.get("cost", 0))
		lines = UiEngineerDesk.lines(plan)
		why = UiEngineerDesk.why(park, ride_id)
		unpaid = ""
	var now_calm: bool = UiEngineerDesk.calming(park, ride_id)
	var after: Dictionary = {"text": "", "warn": false}
	if state == UiEngineerDesk.State.READY and plan.get("after") is Dictionary:
		var r: Ride = park.rides.ride(ride_id)
		after = UiEngineerWords.after_line(plan["after"], r.def if r != null else null, park.rides.suits_percent(r) if now_calm and r != null else -1, UiText.goal_excitement(park) if r != null and r.def != null and r.def.category == "coaster" else 0)
	var signature: String = "%d|%d|%s|%s|%s|%d|%s|%s|%s" % [state, cost, why, "/".join(lines), unpaid, UiScale.text_scale * 100.0, after["text"], now_calm, quiet]
	if signature == _signature:
		return
	_signature = signature
	calm = now_calm
	var no_plan_calm: bool = calm and state == UiEngineerDesk.State.NO_PLAN
	intro.visible = calm
	intro.text = UiEngineerWords.CALM_LEAD
	if no_plan_calm:
		intro.text = "%s %s" % [UiEngineerWords.CALM_LEAD, why if not why.is_empty() else UiEngineerWords.NO_PLAN_FALLBACK]
	_left.visible = not no_plan_calm
	# The main button is the engineer's, except in the ride panel (quiet) and
	# when there is no plan: then the one way on is back to building.
	engineer_button.look = UiButton.Look.NORMAL if (calm and quiet) else UiButton.Look.PRIMARY
	myself_button.look = UiButton.Look.PRIMARY if (no_plan_calm and not quiet) else UiButton.Look.NORMAL
	myself_note.text = UiEngineerWords.CALM_MYSELF_NOTE if calm else UiEngineerWords.MYSELF_NOTE
	dots.visible = state == UiEngineerDesk.State.LOOKING
	after_row.visible = not str(after["text"]).is_empty()
	after_icon.visible = bool(after["warn"])
	after_label.text = str(after["text"])
	for old: Node in changes_box.get_children():
		changes_box.remove_child(old)
		old.free()
	match state:
		UiEngineerDesk.State.LOOKING:
			engineer_button.label = UiEngineerWords.ASK
			engineer_button.disabled = true
			engineer_button.reason = UiEngineerWords.LOOKING
			engineer_note.text = UiEngineerWords.LOOKING
		UiEngineerDesk.State.NO_PLAN:
			engineer_button.label = UiEngineerWords.ASK
			engineer_button.disabled = true
			engineer_button.reason = why
			engineer_note.text = why if not why.is_empty() else UiEngineerWords.NO_PLAN_FALLBACK
		_:
			engineer_button.label = UiEngineerWords.fix_label(park, cost)
			engineer_button.disabled = not unpaid.is_empty()
			engineer_button.reason = unpaid
			var refund: String = UiEngineerWords.refund_line(park, cost)
			engineer_note.text = unpaid if not unpaid.is_empty() else (refund if not refund.is_empty() else (UiEngineerWords.CALM_NOTE if calm else UiEngineerWords.ASK_NOTE))
			if not lines.is_empty():
				var lead: Label = UiKit.label(UiEngineerWords.WILL, 13.0, UiPal.INK, true)
				lead.name = &"WillLine"
				changes_box.add_child(lead)
			for words: String in lines:
				changes_box.add_child(UiKit.label(words, 13.0, UiPal.SOFT))
	changes_box.visible = changes_box.get_child_count() > 0
	_fit_buttons()


## Why the plan cannot be paid for now, or "".
func _unpaid(plan: Dictionary, cost: int) -> String:
	if plan.is_empty() or not park.finance.enabled:
		return ""
	if cost > 0 and park.finance.cash < cost:
		return UiEngineerWords.poor(park, cost)
	var checked: CommandResult = park.check(plan["command"])
	if not checked.ok:
		if checked.error == "engineer_stale":
			# Refused because the track or the money changed since: look again.
			UiEngineerDesk.forget(ride_id)
			return ""
		return ToolText.reason(park, checked)
	return ""


## Both buttons wrap their words and are as tall as the taller of the two.
func _fit_buttons() -> void:
	var room: float = _room_px if stacked else _room_px * 0.5
	engineer_button.custom_minimum_size.y = 0.0
	myself_button.custom_minimum_size.y = 0.0
	UiKit.fit_wrapped(engineer_button, room)
	UiKit.fit_wrapped(myself_button, room)
	var tall: float = maxf(engineer_button.custom_minimum_size.y, myself_button.custom_minimum_size.y)
	if not stacked:
		engineer_button.custom_minimum_size.y = tall
		myself_button.custom_minimum_size.y = tall
