# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiTutorial
extends CanvasLayer
## The tutorial on the park screen (UX 14): the step card, a soft dim with a
## cut-out around the control to press, a finger that shows the gesture (still
## with reduce motion), and marks on the ground. It only points. Every tap
## still reaches the game, so a player who does a step another way is never
## stopped. Tutorial (src/tools/) decides the step from the park.
##
## The park screen adds it with bind(). It reads the screen through get() so
## the two scripts never name each other as types (ARCHITECTURE 4).

## A step that has not moved on for this long shows its more direct hint.
const STUCK_S: float = 20.0
const REFRESH_S: float = 0.2
const CARD_DP: float = 360.0
const CARD_WIDE_DP: float = 460.0
const GAP_DP: float = 8.0
## Ground marks.
const MARK_FILL: Color = Color(1.0, 0.97, 0.80, 0.30)
const MARK_LINE: Color = Color(1.0, 0.55, 0.10, 0.95)
const DIM: Color = Color(0.08, 0.12, 0.24, 0.38)
const RING: Color = Color(1.0, 0.62, 0.12, 1.0)
const FINGER: Color = Color(1.0, 1.0, 1.0, 0.92)

var park: Park
var tools: ToolHost
var view: ParkView
var screen: Control
var tutorial: Tutorial
var record: TutorialRecord
## Tests set this: the card and finger do not wait for real seconds.
var stuck_after_s: float = STUCK_S

var card: PanelContainer
var skip_button: UiButton
var done_button: UiButton
## The second way through a step, when the step has one ("choice" in the data).
var choice_button: UiButton
var painter: Control
var _counter: Label
## The card shows only its title, because the full text would not fit or would
## cover the target. A tap on the card opens the full text (_peek) and a second
## tap closes it again.
var _short: bool = false
## The card is long but the list of parts is left out, because the whole card
## would cover a button. The words stay.
var _compact: bool = false
var _parts_wanted: bool = false
## The player pressed the step's choice button: its targets go first.
var _choice_on: bool = false
var _peek: bool = false
var _count_text: String = ""
var _title: Label
var _body: Label
var _parts_box: VBoxContainer
var _stuck_label: Label
## The text and the parts. Hidden while a dialog the step points into is open,
## so the card stays small and off the dialog, which says the same thing.
var _details: VBoxContainer
## Draws the ground marks, under the game's buttons.
var ground: Control
## The control the drawing helpers draw on: painter or ground.
var _pen: Control
## Where the spot marks were drawn last frame, so the card can keep off them.
var _mark_boxes: Array[Rect2] = []
## The open part, so the card can keep off every control it names, not only
## the one the finger is on (the group chip beside the marked card).
var _part: Dictionary = {}
## Which target the card's long or short form was chosen for.
var _layout_key: String = ""
var _layout_wait: int = 0
var _confirm: Control

## What the card points at now: {"rect": Rect2, "kind": "control" | "world" |
## "gesture", "gesture": "tap" | "hold" | "drag" | "pinch" | "look",
## "from": Vector2, "to": Vector2, "control": Control, "world": Vector3}.
var target: Dictionary = {}
var target_word: String = ""
var _step_key: String = ""
var _stuck_s: float = 0.0
var _timer: float = 0.0
var _anim_s: float = 0.0
var _quarter: int = -1
var _done_closed: bool = false
var _hidden: bool = false
var _saved_sig: String = ""
## Why the step's button is off, when the finger points at Undo instead.
var _blocked: String = ""


func _init() -> void:
	layer = 20
	painter = Control.new()
	painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painter.set_anchors_preset(Control.PRESET_FULL_RECT)
	painter.draw.connect(_paint)
	add_child(painter)
	# Marks on the ground draw under the game's buttons: a layer below the
	# default one, which still draws over the 3D park.
	var under: CanvasLayer = CanvasLayer.new()
	under.layer = -1
	add_child(under)
	ground = Control.new()
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	ground.draw.connect(_paint_ground)
	under.add_child(ground)
	_pen = painter
	_build_card()


## Makes the card's controls. Called again when the text size changes.
func _build_card() -> void:
	if card != null and is_instance_valid(card):
		card.queue_free()
	card = UiKit.card(UiPal.PAPER, 12.0, UiPal.EDGE, 16.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_input)
	add_child(card)
	var column: VBoxContainer = UiKit.vbox(6.0)
	card.add_child(column)
	_title = UiKit.label("", 17.0, UiPal.INK, true)
	column.add_child(_title)
	_details = UiKit.vbox(6.0)
	column.add_child(_details)
	_body = UiKit.label("", 14.0)
	_details.add_child(_body)
	_parts_box = UiKit.vbox(2.0)
	_details.add_child(_parts_box)
	_stuck_label = UiKit.label("", 14.0, UiPal.TEAL, true)
	_stuck_label.visible = false
	column.add_child(_stuck_label)
	choice_button = UiKit.button("", UiButton.Look.NORMAL, &"coaster", 160.0, 48.0)
	choice_button.font_sp = 14.0
	# The icon and the word sit together, and the button asks for room for both
	# at any text size.
	choice_button.inline = true
	choice_button.focus_mode = Control.FOCUS_NONE
	choice_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	choice_button.visible = false
	choice_button.pressed.connect(_on_choice)
	column.add_child(choice_button)
	var row: HBoxContainer = UiKit.hbox(8.0)
	_counter = UiKit.label("", 12.0, UiPal.SOFT, false, false)
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_counter)
	skip_button = UiKit.button("Skip", UiButton.Look.QUIET, &"", 88.0, 48.0)
	skip_button.font_sp = 14.0
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.pressed.connect(ask_skip)
	row.add_child(skip_button)
	done_button = UiKit.button("Play on", UiButton.Look.PRIMARY, &"play", 120.0, 48.0)
	done_button.font_sp = 15.0
	done_button.focus_mode = Control.FOCUS_NONE
	done_button.visible = false
	done_button.pressed.connect(_close_done)
	row.add_child(done_button)
	column.add_child(row)


## The window or the text size changed: build the card again at the new size.
func relayout() -> void:
	_build_card()
	_step_key = ""
	if tutorial != null and park != null:
		_show_step()


## True when the park on this screen is the tutorial's and it is not ended.
static func wanted(shown: Park) -> bool:
	if not Tutorial.is_tutorial(shown):
		return false
	var saved: TutorialRecord = TutorialRecord.load_file()
	return not saved.tutorial_for(shown.park_seed).ended


func bind(park_screen: Control) -> void:
	screen = park_screen
	park = screen.get("park") as Park
	tools = screen.get("tools") as ToolHost
	view = screen.get("view") as ParkView
	record = TutorialRecord.load_file()
	tutorial = record.tutorial_for(park.park_seed)
	if tools != null and not tools.looked.is_connected(_on_looked):
		tools.looked.connect(_on_looked)
	if view != null and view.camera() != null:
		_quarter = view.camera().quarter
	tutorial.update(park)
	_show_step()
	_save()


func _on_looked(kind: String) -> void:
	if tutorial != null:
		tutorial.note(kind)


# The frame ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if tutorial == null or park == null:
		return
	_anim_s += delta
	_timer += delta
	if not _hidden:
		_stuck_s += delta
	if _timer >= REFRESH_S:
		_timer = 0.0
		refresh()
	_place_card()
	painter.queue_redraw()
	ground.queue_redraw()


## Reads the screen and the park, moves on when a step is done, and finds the
## target again. Tests call it directly.
func refresh() -> void:
	if tutorial == null:
		return
	_watch_screen()
	var before: int = tutorial.current
	tutorial.update(park)
	if tutorial.current != before:
		if tutorial.current > before:
			_play("build")
		if tutorial.finished() and not record.completed:
			record.completed = true
	_show_step()
	_save()


## Notes what only the screen can see.
func _watch_screen() -> void:
	if view != null and view.camera() != null and view.camera().quarter != _quarter:
		_quarter = view.camera().quarter
		tutorial.note("rotate")
	for panel: Variant in _panels():
		if panel is UiGuestPanel:
			tutorial.note("guest_panel")
	if view != null and view.is_riding():
		tutorial.note("rode")
	var top: Control = _top_layer()
	if top is UiManageScreen:
		var tab: String = (top as UiManageScreen).tab
		if tab == "finance":
			tutorial.note("finance")
		elif tab == "goal":
			tutorial.note("goal")


func _show_step() -> void:
	_gather_rects(true)
	var shown: Dictionary = tutorial.step()
	var finished: bool = tutorial.finished() and not tutorial.ended
	if tutorial.ended or (finished and _done_closed):
		card.visible = false
		visible = false
		set_process(false)
		target = {}
		return
	var part: Dictionary = tutorial.open_part(tutorial.current, park) if not shown.is_empty() else {}
	var key: String = "%s|%s" % [str(shown.get("id", "done")), str(part.get("check", ""))]
	if key != _step_key:
		var new_step: bool = _step_key.get_slice("|", 0) != key.get_slice("|", 0)
		_step_key = key
		_stuck_s = 0.0
		target_word = ""
		_fill_card(shown, finished)
		# The last steps need the speed buttons and the top bar: a ride
		# panel left open from the ride steps goes away when they begin.
		if new_step and (finished or LAST_STEPS.has(str(shown.get("id", "")))):
			_close_info_panels()
		if new_step:
			_choice_on = false
	_update_parts(shown)
	var old_word: String = target_word
	_part = {} if finished else part
	target = {} if finished else _find_target(part)
	# The rule holds for every way a target is found: no finger on a button
	# that is off.
	if is_dead(target):
		target = {}
	# Pointing at a Back, Cancel or close button: say so at once, since the
	# card's words are about what comes after it.
	var held_cancel: bool = _is_tool_cancel(target.get("control") as Control)
	if tools != null and tools.track != null:
		# The hand built way is the one taken now.
		_choice_on = false
	# What the step speaks of is closed and the finger is on the ride instead:
	# the card says how to get back (the step's "gone" words).
	var gone: String = "" if finished else Tutorial.gone_text(shown, target_word, UiScale.is_touch())
	if not finished:
		var want: String = gone if not gone.is_empty() else _step_words(shown)
		if _body.text != want:
			_body.text = want
	if target_word == "undo" and not _blocked.is_empty():
		_stuck_label.text = "%s %s Undo, then try another way." % [_blocked, _tap_word()]
		_stuck_label.visible = true
	elif held_cancel and tools != null and tools.placer != null:
		# Placed, and the next one is still in hand.
		_stuck_label.text = "%s Cancel to put it away." % _tap_word()
		_stuck_label.visible = true
	elif WAY_BACK.has(target_word):
		_stuck_label.text = "First, close this with the marked button."
		_stuck_label.visible = true
	elif not gone.is_empty():
		_stuck_label.visible = false
	else:
		_stuck_label.text = Tutorial.stuck_text(shown, UiScale.is_touch())
		_stuck_label.visible = not finished and _stuck_s >= stuck_after_s and not _stuck_label.text.is_empty()
	if str(target.get("kind", "")) == "world" and tools != null:
		if target.has("world_from"):
			if target_word != old_word:
				tools.bring_span_into_view(target["world_from"], target["world_to"])
		elif target_word != old_word or _under_controls(target["from"]):
			# Once when it starts, and again if it ends up under a button,
			# where no finger can reach it.
			tools.bring_into_view(target["world"], 0.5 if target_word == old_word else 0.7)
	_hidden = _should_hide()
	card.visible = not _hidden
	painter.visible = not _hidden
	ground.visible = not _hidden


## The park's guest goal, read from its scenario: never written down here,
## so the designer can change it in the scenario file.
static func goal_guests(shown: Park) -> int:
	if shown == null or shown.scenario == null or shown.scenario.def == null:
		return 0
	return int(shown.scenario.def.objective.get("target", 0))


## Steps that need the plain park screen with its top bar and speed buttons.
const LAST_STEPS: PackedStringArray = ["money", "goal"]


func _close_info_panels() -> void:
	if screen == null or not screen.has_method("close_panel"):
		return
	for item: Variant in _panels().duplicate():
		if is_instance_valid(item) and item is UiInfoPanel:
			screen.call("close_panel", item)


## True for the tool bar's Cancel button.
func _is_tool_cancel(control: Control) -> bool:
	if control == null or screen == null:
		return false
	var bar: UiToolBar = screen.get("tool_bar") as UiToolBar
	return bar != null and control == bar.cancel_button


func _fill_card(shown: Dictionary, finished: bool) -> void:
	skip_button.visible = not finished
	done_button.visible = finished
	choice_button.visible = false
	if finished:
		_count_text = "All %d steps done" % Tutorial.count()
		_counter.text = _count_text
		_title.text = "That's the basics!"
		_body.text = "Now grow the park. Have %d guests in it to finish First Gates. More rides bring more guests." % goal_guests(park)
		_stuck_label.text = ""
		return
	_count_text = "Step %d of %d" % [tutorial.current + 1, Tutorial.count()]
	_counter.text = _count_text
	_title.text = str(shown["title"])
	_body.text = _step_words(shown)
	_stuck_label.text = Tutorial.stuck_text(shown, UiScale.is_touch())
	var choice: Dictionary = shown.get("choice", {})
	choice_button.visible = not choice.is_empty()
	if not choice.is_empty():
		choice_button.label = str(choice["label"])


## The word for a press on this device.
static func _tap_word() -> String:
	return "Tap" if UiScale.is_touch() else "Click"


## The step's words for this device: touch words, or the mouse words.
func _step_words(shown: Dictionary) -> String:
	if not UiScale.is_touch() and shown.has("mouse"):
		return str(shown["mouse"])
	return str(shown["text"])


## The choice button of the step: the second way through it.
func _on_choice() -> void:
	if tutorial == null:
		return
	var choice: Dictionary = tutorial.step().get("choice", {})
	match str(choice.get("action", "")):
		"ready_coasters":
			_choice_on = true
			if screen != null and screen.has_method("open_ready_coasters"):
				screen.call("open_ready_coasters")


## One row per part, with a tick or an empty box, so done is not shown by
## color alone.
func _update_parts(shown: Dictionary) -> void:
	var list: Array[Dictionary] = []
	if not shown.is_empty():
		list = tutorial.parts(tutorial.current, park)
	_parts_wanted = list.size() > 1
	if list.size() <= 1:
		_parts_box.visible = false
		return
	_parts_box.visible = not _compact
	var sig: String = ""
	for part: Dictionary in list:
		sig += "%s%d" % [str(part["text"]), int(bool(part["done"]))]
	if _parts_box.get_meta(&"sig", "") == sig:
		return
	_parts_box.set_meta(&"sig", sig)
	UiKit.clear(_parts_box)
	for part: Dictionary in list:
		var row: HBoxContainer = UiKit.hbox(6.0)
		var done: bool = bool(part["done"])
		if done:
			row.add_child(UiIconView.new(&"check", 20.0))
		else:
			var box: Panel = Panel.new()
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.custom_minimum_size = UiScale.dpv(20.0, 20.0)
			box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var style: StyleBoxFlat = StyleBoxFlat.new()
			style.bg_color = UiPal.WHITE
			style.border_color = UiPal.INK
			style.set_border_width_all(maxi(1, roundi(UiScale.dp(2.0))))
			style.set_corner_radius_all(roundi(UiScale.dp(4.0)))
			box.add_theme_stylebox_override(&"panel", style)
			row.add_child(box)
		var words: Label = UiKit.label(("Done: %s" if done else "%s") % str(part["text"]), 14.0, UiPal.SOFT if done else UiPal.INK)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		_parts_box.add_child(row)


## The card hides while the player rides, and while a screen or card that has
## nothing to do with the step is open.
func _should_hide() -> bool:
	if view != null and view.is_riding():
		return true
	if _confirm != null and is_instance_valid(_confirm):
		return false
	# The last card ("Play on") shows over any page.
	if tutorial.finished():
		return false
	var top: Control = _top_layer()
	if top == null:
		return false
	var control: Control = target.get("control") as Control
	return control == null or not top.is_ancestor_of(control)


# Targets ----------------------------------------------------------------------

## Where the finger points for the open part: the first target word that
## resolves to something usable. resolver stands in for resolve() in tests.
func _find_target(part: Dictionary, resolver: Callable = Callable()) -> Dictionary:
	_blocked = ""
	if part.is_empty():
		return {}
	var words: Array = []
	if _choice_on and tutorial != null:
		words.append_array(tutorial.step().get("choice", {}).get("targets", []))
	words.append_array(part["targets"])
	for word: Variant in words:
		var found: Dictionary = resolver.call(str(word)) if resolver.is_valid() else resolve(str(word))
		if not found.is_empty() and is_dead(found):
			# The finger never points at a button that is off (UX 7.x). In the
			# builder the way on is Undo, with the reason on the card; else the
			# next word is tried.
			var out: Dictionary = _way_on(found)
			if not out.is_empty():
				target_word = "undo"
				return out
			continue
		if not found.is_empty():
			target_word = str(word)
			# A spot on the ground needs room: close a side panel first.
			if str(found["kind"]) == "world" and _top_layer() == null:
				var close: Dictionary = _panel_close()
				if not close.is_empty():
					target_word = "panel_close"
					return close
			return found
	return _way_back(part)


## True when a target is a button that is off: a tap on it does nothing.
static func is_dead(found: Dictionary) -> bool:
	var button: UiButton = found.get("control") as UiButton
	return button != null and is_instance_valid(button) and button.disabled


## Where to point instead of a button that is off. In the track builder,
## Build is off because the next piece is refused: Undo takes the last piece
## back, and the card says why in one sentence. {} elsewhere.
func _way_on(found: Dictionary) -> Dictionary:
	if tools == null or tools.track == null or screen == null:
		return {}
	var panel: UiTrackPanel = screen.get("track_panel") as UiTrackPanel
	if panel == null or found.get("control") != panel.controls.get(&"build"):
		return {}
	# Build waits for the search for a way: nothing is refused, so no Undo.
	if tools.track.is_searching():
		return {}
	var undo: UiButton = panel.controls.get(&"undo") as UiButton
	# Build was found on screen, so the panel shows: Undo's own flag decides.
	if undo == null or not is_instance_valid(undo) or undo.disabled or not undo.visible:
		return {}
	var why: String = str(tools.track.info().get("text", ""))
	if why.is_empty():
		why = (found["control"] as UiButton).reason
	# One short sentence: the first one of the refusal.
	var cut: int = why.find(". ")
	_blocked = (why.substr(0, cut + 1) if cut > 0 else why).strip_edges()
	var r: Rect2 = undo.get_global_rect()
	return {"kind": "control", "gesture": "tap", "control": undo, "rect": r, "from": r.get_center(), "to": r.get_center()}


## The close button of the last open side panel, or {}.
func _panel_close() -> Dictionary:
	var list: Array = _panels()
	for i: int in range(list.size() - 1, -1, -1):
		var item: Variant = list[i]
		if not is_instance_valid(item) or not (item is Control) or not (item as Control).is_visible_in_tree():
			continue
		for button: UiButton in _buttons_in(item as Control):
			if button.icon == &"close":
				var r: Rect2 = button.get_global_rect()
				return {"kind": "control", "gesture": "tap", "control": button, "rect": r, "from": r.get_center(), "to": r.get_center()}
	return {}


## Target words for a button that only clears the way.
const WAY_BACK: PackedStringArray = ["back", "cancel", "panel_close"]


## Words that need the plain park screen: no card on top and no tool open.
const NEEDS_MAIN: PackedStringArray = ["hud", "speed", "coaster", "flat_ride", "guest"]


## When the step needs the plain park screen and a card, page or tool is in the
## way, point at its Back, Close or Cancel button.
func _way_back(part: Dictionary) -> Dictionary:
	target_word = ""
	var wants_main: bool = false
	var in_builder: bool = false
	for word: Variant in part["targets"]:
		if NEEDS_MAIN.has(str(word).get_slice(":", 0)):
			wants_main = true
		if str(word).begins_with("track:"):
			in_builder = true
	# The builder open is where a builder step belongs: no Close for it.
	if in_builder and tools != null and tools.track != null:
		wants_main = false
	var top: Control = _top_layer()
	if top != null:
		for button: UiButton in _buttons_in(top):
			if button.icon == &"back" or button.icon == &"close":
				target_word = "back"
				return _control(button, "tap")
		return {}
	if not wants_main or tools == null:
		return {}
	if tools.tool_name().is_empty():
		# No tool in the way: a side panel that has nothing for this step. The
		# step's own ride keeps its panel (a test runs while it is open).
		var own: Ride = _step_ride(str(tutorial.step().get("id", "")))
		for item: Variant in _panels():
			if own != null and is_instance_valid(item) and item is UiRidePanel and (item as UiRidePanel).object_id == own.id:
				return {}
		var shut: Dictionary = _panel_close()
		if not shut.is_empty():
			target_word = "panel_close"
		return shut
	# The right tool is open and only its spot is blocked: no Cancel.
	if tools.placer != null and part["targets"].has("bar:confirm"):
		return {}
	target_word = "cancel"
	if tools.track != null:
		var panel: UiTrackPanel = screen.get("track_panel") as UiTrackPanel
		return _control(panel.controls.get(&"close") if panel != null else null, "tap")
	var bar: UiToolBar = screen.get("tool_bar") as UiToolBar
	return _control(bar.cancel_button if bar != null else null, "tap")


## Where one target word points now, or {} when it does not apply.
func resolve(word: String) -> Dictionary:
	var head: String = word.get_slice(":", 0)
	var arg: String = word.substr(head.length() + 1) if word.contains(":") else ""
	var step_id: String = str(tutorial.step().get("id", ""))
	match head:
		"look":
			var free: Rect2 = _free_rect()
			var pinch: bool = tutorial.notes.has("pan")
			return _off_card({"kind": "gesture", "gesture": "pinch" if pinch else "drag", "rect": Rect2(free.get_center(), Vector2.ZERO),
				"from": free.get_center() + Vector2(-UiScale.dp(60.0), 0.0), "to": free.get_center() + Vector2(UiScale.dp(60.0), 0.0)})
		"hud":
			var hud: UiHud = screen.get("hud") as UiHud
			if hud == null or not hud.is_visible_in_tree() or _top_layer() != null:
				return {}
			return _control(hud.buttons.get(StringName(arg)), "tap")
		"speed":
			var hud2: UiHud = screen.get("hud") as UiHud
			var runner: SimRunner = screen.get("runner") as SimRunner
			var want: int = int(arg)
			if hud2 == null or runner == null or _top_layer() != null or not hud2.is_visible_in_tree():
				return {}
			# 2x is only a nudge while time runs at 1x; 1x only when time is stopped.
			if (want == 2 and runner.speed != 1) or (want == 1 and runner.speed != 0):
				return {}
			return _control(hud2.speed_buttons.get(want), "tap")
		"chip":
			var sheet: UiBuildSheet = _top_layer() as UiBuildSheet
			if sheet == null:
				return {}
			for button: UiButton in _buttons_in(sheet):
				if button.look == UiButton.Look.CHIP and button.label == arg:
					return {} if button.active else _control(button, "tap")
			return {}
		"card":
			var sheet2: UiBuildSheet = _top_layer() as UiBuildSheet
			if sheet2 == null:
				return {}
			var found: Control = _find_meta(sheet2, &"def_id", arg)
			if found == null:
				# The Coasters chip lists its own cards.
				found = _find_meta(sheet2, &"coaster_id", arg)
			if found == null:
				# A card still to come is built now, and laid out by the next frame.
				sheet2.ensure_card(arg)
				return {}
			for button2: UiButton in _buttons_in(found):
				if not button2.disabled:
					_scroll_to(found)
					return _control(button2, "tap")
			return {}
		"popover":
			var pop: UiPopover = _top_layer() as UiPopover
			if pop == null:
				return {}
			for button3: UiButton in _buttons_in(pop):
				if button3.label == arg:
					return _control(button3, "tap")
			return {}
		"bar":
			if _top_layer() != null or tools == null or tools.tool_name().is_empty() or tools.track != null:
				return {}
			# The carousel goes on its marked spot first: point there until it is.
			if step_id == "ride" and tools.placer != null and not Tutorial.RIDE_SPOT.has_point(tools.placer.ghost_tile()):
				return _world_tap(_spot_point(Tutorial.RIDE_SPOT))
			# Holding something else (the burger after it went down): Cancel, so
			# the next card can be picked.
			var wanted: String = _part_card()
			if (step_id == "stalls" or step_id == "tidy") and tools.placer != null and not wanted.is_empty() and tools.placer.def_id != wanted:
				var bar0: UiToolBar = screen.get("tool_bar") as UiToolBar
				return _control(bar0.cancel_button if bar0 != null else null, "tap")
			# Stalls, bins and benches: the marked tile, until the ghost is on it.
			var mark: Vector2i = _part_mark()
			if tools.placer != null and mark.x >= 0 and tools.placer.ghost_tile() != mark:
				var spot: Vector3 = tile_point(mark)
				if step_id == "tidy":
					spot.x += World.TILE * 0.3
				return _world_tap(spot)
			var bar: UiToolBar = screen.get("tool_bar") as UiToolBar
			if bar == null or bar.confirm_button == null or bar.confirm_button.disabled:
				return {}
			return _control(bar.confirm_button, "tap")
		"confirm":
			var card_on_top: UiConfirm = _top_layer() as UiConfirm
			if card_on_top == null:
				return {}
			return _control(card_on_top.accept_button, "tap")
		"ride":
			return _ride_button(arg, step_id)
		"track":
			return _track_target(arg, step_id)
		"manage":
			var manage: UiManageScreen = _top_layer() as UiManageScreen
			if manage == null or manage.tab == arg:
				return {}
			var chips: Dictionary = manage.get("_chips")
			return _control(chips.get(arg) as Control, "tap")
		"hire":
			var manage2: UiManageScreen = _top_layer() as UiManageScreen
			if manage2 == null or manage2.tab != "staff":
				return {}
			for button4: UiButton in _buttons_in(manage2):
				if button4.label == arg.capitalize() and not button4.disabled:
					_scroll_to(button4)
					return _control(button4, "tap")
			return {}
		"design":
			# The ready made coaster in hand: Place.
			if _top_layer() != null or tools == null or tools.designing == null:
				return {}
			var bar3: UiToolBar = screen.get("tool_bar") as UiToolBar
			return _control(bar3.confirm_button if bar3 != null else null, "tap")
		"ready":
			# The first card of the Ready to ride strip, once the player asked.
			var sheet3: UiBuildSheet = _top_layer() as UiBuildSheet
			if sheet3 == null:
				return {}
			var place: UiButton = null
			for ready_button: UiButton in _buttons_in(sheet3):
				if ready_button.name == &"ReadyPlace" and ready_button.is_visible_in_tree():
					place = ready_button
					break
			if place == null or place.disabled:
				return {}
			# The strip's first card can lie below the fold of a short sheet: the
			# list moves to it at once, so no other word is tried meanwhile.
			_reveal_now(place as Control)
			var at: Rect2 = (place as Control).get_global_rect()
			return {"kind": "control", "gesture": "tap", "control": place, "rect": at, "from": at.get_center(), "to": at.get_center()}
		"mark":
			if _top_layer() != null or (tools != null and step_id == "path" and tools.path == null and not tools.tool_name().is_empty()):
				return {}
			if step_id == "path":
				if tools == null or tools.path == null or tools.path.queue:
					return {}
				var from: Vector3 = tile_point(Vector2i(Tutorial.PATH_SPOT.position.x - 1, Tutorial.PATH_SPOT.position.y))
				var to: Vector3 = tile_point(Tutorial.PATH_SPOT.end - Vector2i(1, 1))
				return _world_drag(from, to)
			return {}
		"flat_ride", "coaster":
			if _top_layer() != null or tools == null or not tools.tool_name().is_empty() or not _panels().is_empty():
				return {}
			var r: Ride = Tutorial.flat_ride(park) if head == "flat_ride" else Tutorial.coaster_ride(park)
			# A ride under test has nothing to tap.
			if r == null or r.state == Ride.State.TESTING:
				return {}
			var at: Vector2i = r.tile
			if r.is_tracked() and r.track != null and not r.track.segments.is_empty():
				at = r.track.segments[0].tile_in
			return _world_tap(tile_point(at) + (Vector3(World.TILE, 0, World.TILE) * 0.5 if not r.is_tracked() else Vector3.ZERO))
		"guest":
			if _top_layer() != null or tools == null or not tools.tool_name().is_empty():
				return {}
			return _guest_target()
		"drag":
			# Only while drawing the line by hand, before it reaches a path.
			if _top_layer() != null or tools == null or tools.path == null or not tools.path.queue or tools.path.waiting():
				return {}
			var ride: Ride = Tutorial.flat_ride(park)
			if ride == null or ride.entrance.x < 0 or RideLink.problem(park, ride) != "entrance_not_connected":
				return {}
			var goal: Vector2i = nearest_path(park, ride.entrance)
			if goal.x < 0:
				return {}
			return _world_drag(tile_point(ride.entrance), tile_point(goal))
	return {}


## The ride a step is about: the coaster for the coaster steps, else the carousel.
func _step_ride(step_id: String) -> Ride:
	var coaster_steps: PackedStringArray = ["open_coaster", "ride_along", "test", "close", "lift", "drop", "station"]
	return Tutorial.coaster_ride(park) if coaster_steps.has(step_id) else Tutorial.flat_ride(park)


func _ride_button(name_text: String, step_id: String) -> Dictionary:
	var r: Ride = _step_ride(step_id)
	if r == null or _top_layer() != null:
		return {}
	for panel: Variant in _panels():
		if panel is UiRidePanel and (panel as UiRidePanel).object_id == r.id:
			var button: UiButton = (panel as UiRidePanel).get("_" + name_text) as UiButton
			if button != null and button.is_visible_in_tree() and not button.disabled:
				_scroll_to(button)
				return _control(button, "tap")
	return {}


func _track_target(id: String, step_id: String) -> Dictionary:
	var panel: UiTrackPanel = screen.get("track_panel") as UiTrackPanel
	if panel == null or not panel.visible or tools == null or tools.track == null or _top_layer() != null:
		return {}
	var track: TrackTool = tools.track
	var sel: Dictionary = track.selection
	var coaster: Ride = Tutorial.coaster_ride(park)
	var end: Dictionary = {}
	if coaster != null and coaster.track != null and not track.placing_station:
		end = coaster.track.end_state(true)
	match id:
		"build":
			if track.placing_station and step_id == "station":
				var tiles: Array[Vector2i] = track.station_tiles()
				var on_mark: bool = false
				for t: Vector2i in tiles:
					if Tutorial.STATION_SPOT.has_point(t):
						on_mark = true
				if not on_mark:
					return _world_tap(_spot_point(Tutorial.STATION_SPOT))
				if track.station_dir() != Tutorial.STATION_DIR:
					var right: bool = (Tutorial.STATION_DIR - track.station_dir() + 4) % 4 != 3
					return _control(panel.controls.get(&"t1" if right else &"t-1"), "tap")
			return _control(panel.controls.get(&"build"), "hold" if step_id == "lift" and not track.placing_station else "tap")
		"s1":
			if track.placing_station or int(sel.get("slope", 0)) >= 1:
				return {}
		"lift":
			if track.placing_station or str(sel.get("modifier", "")) == "lift":
				return {}
		"s0":
			if track.placing_station or int(sel.get("slope", 0)) == 0 or end.is_empty():
				return {}
			# Level out after the climb, or just above the ground after the drop.
			if step_id == "drop" and not (int(end["slope"]) < 0 and int(end["z"]) <= coaster.track.station_z + 5):
				return {}
		"t1":
			if track.placing_station or int(sel.get("turn", 0)) == 1 or (coaster != null and Tutorial.turned_back(coaster)):
				return {}
		"t0":
			if track.placing_station or int(sel.get("turn", 0)) == 0:
				return {}
		"s-1":
			if track.placing_station or int(sel.get("slope", 0)) == -1 or end.is_empty():
				return {}
			if int(end["slope"]) < 0 and int(end["z"]) <= coaster.track.station_z + 5:
				return {}
		"context":
			var action: String = track.context_action()
			if action != "close" and action != "test":
				return {}
			if step_id == "close" and action != "close":
				return {}
			if step_id == "test" and action != "test":
				return {}
		"close":
			pass
	return _control(panel.controls.get(StringName(id)), "tap")


## The view picks a guest by the middle of the body, not the feet.
const GUEST_BODY: Vector3 = Vector3(0.0, 0.9, 0.0)


func _guest_target() -> Dictionary:
	var free: Rect2 = _free_rect()
	var best: Dictionary = {}
	var best_d: float = INF
	var cam: CameraRig = view.camera() if view != null else null
	if cam == null:
		return {}
	var shown: int = 0
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		if g == null or not (g.state == Guest.State.WANDERING or g.state == Guest.State.WALKING or g.state == Guest.State.QUEUING):
			continue
		var p: Vector3 = g.position_at(park.clock.tick) + GUEST_BODY
		var at: Vector2 = cam.to_screen(p)
		shown += 1
		if shown > 400:
			break
		if not free.has_point(at):
			continue
		var d: float = at.distance_squared_to(free.get_center())
		if d < best_d:
			best_d = d
			best = {"kind": "world", "gesture": "tap", "world": p, "rect": Rect2(at - UiScale.dpv(22.0, 22.0), UiScale.dpv(44.0, 44.0)),
				"from": at, "to": at, "guest": id}
	return best


func _control(control: Control, gesture: String) -> Dictionary:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		return {}
	var rect: Rect2 = _visible_part(control)
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return {}
	# A side panel over the control (the guest panel over Build on a phone):
	# point at the panel's close button first. Panels sit under the layers, so
	# this is only for the plain park screen.
	for item: Variant in (_panels() if _top_layer() == null else []):
		if not is_instance_valid(item) or not (item is Control):
			continue
		var panel: Control = item
		if not panel.is_visible_in_tree() or panel == control or panel.is_ancestor_of(control):
			continue
		if panel.get_global_rect().intersects(rect.grow(-2.0)):
			for button: UiButton in _buttons_in(panel):
				if button.icon == &"close":
					var r: Rect2 = button.get_global_rect()
					return {"kind": "control", "gesture": "tap", "control": button, "rect": r, "from": r.get_center(), "to": r.get_center()}
	return {"kind": "control", "gesture": gesture, "control": control, "rect": rect, "from": rect.get_center(), "to": rect.get_center()}


## The part of a control that shows: what a scroll list around it does not cut
## off. A chip in a row that scrolls sideways can sit half outside the list at
## large text, and a finger on its middle would land outside the card. The list
## is scrolled so the whole control shows, and the finger points at the part
## that shows now.
func _visible_part(control: Control) -> Rect2:
	var rect: Rect2 = control.get_global_rect()
	var up: Node = control.get_parent()
	while up != null:
		if up is ScrollContainer:
			var area: Rect2 = (up as ScrollContainer).get_global_rect()
			if not area.encloses(rect):
				_scroll_to(control)
				rect = rect.intersection(area)
		up = up.get_parent()
	return rect


func _world_tap(point: Vector3) -> Dictionary:
	var at: Vector2 = _to_screen(point)
	return {"kind": "world", "gesture": "tap", "world": point, "rect": Rect2(at - UiScale.dpv(28.0, 28.0), UiScale.dpv(56.0, 56.0)), "from": at, "to": at}


func _world_drag(from: Vector3, to: Vector3) -> Dictionary:
	var a: Vector2 = _to_screen(from)
	var b: Vector2 = _to_screen(to)
	return {"kind": "world", "gesture": "drag", "world": from.lerp(to, 0.5), "world_from": from, "world_to": to,
		"rect": Rect2(a, Vector2.ZERO).expand(b).grow(UiScale.dp(24.0)), "from": a, "to": b}


## The middle of a tile on the ground, in world meters.
func tile_point(t: Vector2i) -> Vector3:
	var x: float = t.x * World.TILE + World.TILE * 0.5
	var z: float = t.y * World.TILE + World.TILE * 0.5
	return Vector3(x, park.world.ground_at(x, z), z)


## A point on a spot (a block of tiles) that shows in the free view and is not
## under a button or the card, the nearest to the middle of the view. At large
## text the HUD covers more, and the middle of the spot can lie under it. The
## middle of the spot when every tile is covered.
func _spot_point(r: Rect2i) -> Vector3:
	var best: Vector3 = _rect_center(r)
	var free: Rect2 = _free_rect().grow(-UiScale.dp(24.0))
	var best_d: float = INF
	var pad: Vector2 = UiScale.dpv(28.0, 28.0)
	for ty: int in range(r.position.y, r.end.y):
		for tx: int in range(r.position.x, r.end.x):
			var p: Vector3 = tile_point(Vector2i(tx, ty))
			var at: Vector2 = _to_screen(p)
			if not free.has_point(at):
				continue
			if card != null and card.visible and card.get_global_rect().intersects(Rect2(at - pad, pad * 2.0)):
				continue
			if _covered_controls(Rect2(at - pad, pad * 2.0)) > 0.0:
				continue
			var d: float = at.distance_squared_to(free.get_center())
			if d < best_d:
				best_d = d
				best = p
	return best


func _rect_center(r: Rect2i) -> Vector3:
	var x: float = (r.position.x + r.size.x * 0.5) * World.TILE
	var z: float = (r.position.y + r.size.y * 0.5) * World.TILE
	return Vector3(x, park.world.ground_at(x, z), z)


func _to_screen(p: Vector3) -> Vector2:
	if view == null or view.camera() == null:
		return Vector2.ZERO
	return view.camera().to_screen(p)


## The nearest plain path tile that leads to the gate, or (-1, -1).
static func nearest_path(shown: Park, from: Vector2i) -> Vector2i:
	var home: Dictionary[int, bool] = RideLink.reachable(shown)
	var best: Vector2i = Vector2i(-1, -1)
	for id: int in shown.world.paths.ids:
		var n: PathNode = shown.world.paths.node(id)
		if n == null or n.kind != PathNode.KIND_PATH or (not home.is_empty() and not home.has(id)):
			continue
		if best.x < 0 or RideLink.steps(n.tile, from) < RideLink.steps(best, from):
			best = n.tile
	return best


# The screen, read through get() ------------------------------------------------

func _panels() -> Array:
	var list: Variant = screen.get("panels") if screen != null else null
	return list if list is Array else []


func _top_layer() -> Control:
	var list: Variant = screen.get("layers") if screen != null else null
	if not (list is Array):
		return null
	var layers: Array = list
	for i: int in range(layers.size() - 1, -1, -1):
		var item: Variant = layers[i]
		if is_instance_valid(item) and item is Control and (item as Control).visible:
			return item
	# The builder's own cards (a test result) are not layers, but they cover
	# the whole screen on a phone and take every tap.
	var panel: UiTrackPanel = screen.get("track_panel") as UiTrackPanel if screen != null else null
	if panel != null and panel.visible:
		var cards: Array[UiModal] = panel.open_cards()
		for i: int in range(cards.size() - 1, -1, -1):
			if cards[i].visible:
				return cards[i]
	return null


func _free_rect() -> Rect2:
	var safe: Rect2 = UiScale.safe_rect(get_viewport()) if is_inside_tree() else Rect2(0, 0, 1920, 1080)
	if tools == null:
		return safe
	var free: Rect2 = tools.free_view().intersection(safe)
	return free if free.size.x > 0.0 and free.size.y > 0.0 else safe


func _buttons_in(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	_gather(node, out)
	return out


func _gather(node: Node, out: Array[UiButton]) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		_gather(child, out)


func _find_meta(node: Node, key: StringName, value: String) -> Control:
	if node is Control and node.has_meta(key) and str(node.get_meta(key)) == value and (node as Control).is_visible_in_tree():
		return node as Control
	for child: Node in node.get_children():
		var found: Control = _find_meta(child, key, value)
		if found != null:
			return found
	return null


## Scrolls a list to the control now, when it is laid out and not wholly in
## view. A few tries per control (a list that was not settled yet), so the
## finger never fights a player who scrolls away.
func _reveal_now(control: Control) -> void:
	var tries: int = int(control.get_meta(&"tutorial_reveals", 0))
	if control.size.y < 1.0 or tries >= 4:
		return
	var up: Node = control.get_parent()
	while up != null:
		if up is ScrollContainer:
			var scroll: ScrollContainer = up as ScrollContainer
			var area: Rect2 = scroll.get_global_rect()
			var rect: Rect2 = control.get_global_rect()
			if not area.encloses(rect):
				control.set_meta(&"tutorial_reveals", tries + 1)
				scroll.scroll_vertical += roundi(rect.position.y - area.position.y - UiScale.dp(24.0))
			return
		up = up.get_parent()


## Scrolls a list so the control is in view, once per target.
func _scroll_to(control: Control) -> void:
	if control.get_meta(&"tutorial_scrolled", false):
		return
	control.set_meta(&"tutorial_scrolled", true)
	var up: Node = control.get_parent()
	while up != null:
		if up is ScrollContainer:
			(up as ScrollContainer).ensure_control_visible.call_deferred(control)
			return
		up = up.get_parent()


# The card's place -------------------------------------------------------------

## Puts the card where it covers neither the target nor the main controls,
## inside the free view. Tried in order: top middle, bottom middle, the four
## corners of the free view.
func _place_card() -> void:
	if not card.visible or not is_inside_tree():
		return
	_gather_rects(true)
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var free: Rect2 = _free_rect()
	var wide: float = CARD_DP if UiScale.text_scale < 1.5 else CARD_WIDE_DP
	var width: float = minf(UiScale.dp(wide), free.size.x - UiScale.dp(GAP_DP * 2.0))
	width = maxf(width, minf(UiScale.dp(240.0), safe.size.x - UiScale.dp(GAP_DP * 2.0)))
	var dialog: Rect2 = _dialog_rect()
	# The long or the short card is chosen once per target. The long card first
	# gets two frames to lay out its wrapped text at this width, then, if it
	# still covers the target everywhere, the short card (title and Skip) takes
	# its place until the target changes.
	var key: String = "%s|%s|%d|%d" % [_step_key, target_word, int(dialog.size != Vector2.ZERO), roundi(width)]
	if key != _layout_key:
		_layout_key = key
		_layout_wait = 2
		_peek = false
		_compact = false
		_parts_box.visible = _parts_wanted
		_details.visible = dialog.size == Vector2.ZERO
		_short = not _details.visible
		_show_hint()
	var best: Array = _best_spot(safe, free, width, dialog)
	if _layout_wait > 0:
		_layout_wait -= 1
	elif _details.visible and not _peek and _is_bad(best, safe):
		# First the card without its list of parts, then only its title.
		if _parts_box.visible:
			_compact = true
			_parts_box.visible = false
			best = _best_spot(safe, free, width, dialog)
		if _is_bad(best, safe):
			_details.visible = false
			_short = true
			_show_hint()
			best = _best_spot(safe, free, width, dialog)
	card.position = (best[0] as Vector2).round()
	_clear_hinge(safe)
	target = _off_card(target)


## On the open Fold no button of the card lies in the crease (the hinge band):
## the card slides up or down, the least that clears every button, as long as it
## stays on the screen and off the target.
func _clear_hinge(safe: Rect2) -> void:
	var screen_dp: Vector2 = UiScale.size_dp(get_viewport())
	if not UiScale.has_hinge_band(screen_dp):
		return
	var band_dp: Vector2 = UiScale.hinge_band(screen_dp.y)
	var band_top: float = UiScale.dp(band_dp.x)
	var band_end: float = UiScale.dp(band_dp.y)
	var gap: float = UiScale.dp(GAP_DP)
	# The buttons' boxes against the card's own corner (the layout of the last frame).
	var offsets: Array[Vector2] = []
	for button: UiButton in [skip_button, choice_button, done_button]:
		if button != null and is_instance_valid(button) and button.is_visible_in_tree() and button.size.y > 1.0:
			var rect: Rect2 = button.get_global_rect()
			offsets.append(Vector2(rect.position.y - card.global_position.y, rect.end.y - card.global_position.y))
	if offsets.is_empty():
		return
	var top: float = card.position.y
	var candidates: Array[float] = [0.0]
	for pair: Vector2 in offsets:
		candidates.append(band_top - (top + pair.y) - 1.0)
		candidates.append(band_end - (top + pair.x) + 1.0)
	var avoid: Rect2 = (target.get("rect", Rect2()) as Rect2).grow(gap)
	var best_shift: float = INF
	for shift: float in candidates:
		var clear: bool = true
		for pair2: Vector2 in offsets:
			if top + shift + pair2.y > band_top and top + shift + pair2.x < band_end:
				clear = false
		var moved: Rect2 = Rect2(Vector2(card.position.x, top + shift), card.size)
		# Inside the free view: not over the HUD rows at the top or the tool row below.
		var room_top: float = maxf(safe.position.y, maxf(_free_rect().position.y, _hud_top_end())) + gap
		var room_end: float = minf(safe.end.y, minf(_free_rect().end.y, _hud_bottom_start())) - gap
		if not clear or moved.position.y < room_top or moved.end.y > room_end:
			continue
		if avoid.size.x > 0.0 and moved.intersects(avoid):
			continue
		if absf(shift) < absf(best_shift):
			best_shift = shift
	if best_shift != INF and best_shift != 0.0:
		card.position.y = roundf(top + best_shift)


## True when the card, at its best spot, covers its target or a button, or is
## taller than the screen.
func _is_bad(best: Array, safe: Rect2) -> bool:
	return bool(best[2]) or bool(best[3]) or card.get_combined_minimum_size().y > safe.size.y - UiScale.dp(GAP_DP * 2.0)


## A tap on the short card opens the full text; a tap on the open card, when
## it was opened this way, closes it again.
func _on_card_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	toggle_peek()
	card.accept_event()


func toggle_peek() -> void:
	if _peek:
		_peek = false
		_details.visible = false
		_short = true
	elif _short:
		_peek = true
		_short = false
		_compact = false
		_parts_box.visible = _parts_wanted
		_details.visible = true
	else:
		return
	_show_hint()
	_layout_wait = 0
	_place_card()


## Tells the player that the short card can be tapped.
func _show_hint() -> void:
	_counter.text = "%s. %s for the words." % [_count_text, _tap_word()] if _short and not _count_text.is_empty() else _count_text
	if _peek:
		_counter.text = "%s. %s to close." % [_count_text, _tap_word()]


## The screen boxes of the other controls the open part names, when they show:
## the card keeps off them too, though the finger is elsewhere.
func _step_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _part.is_empty():
		return out
	for word: Variant in _part.get("targets", []):
		if str(word) == target_word:
			continue
		var found: Dictionary = resolve(str(word))
		if found.get("kind", "") == "control" and not is_dead(found):
			out.append(found.get("rect", Rect2()) as Rect2)
	return out


## The best spot for a card this wide: [position, score, covers the target].
func _best_spot(safe: Rect2, free: Rect2, width: float, dialog: Rect2) -> Array:
	# The short card is tight on the top and the bottom, to fit a short screen.
	var panel_box: StyleBoxFlat = card.get_theme_stylebox(&"panel") as StyleBoxFlat
	if panel_box != null:
		var pad: float = UiScale.dp(6.0 if _short else 12.0)
		if not is_equal_approx(panel_box.content_margin_top, pad):
			panel_box.content_margin_top = pad
			panel_box.content_margin_bottom = pad
			card.update_minimum_size()
	card.custom_minimum_size.x = width
	card.size = Vector2(width, 0.0)
	var height: float = card.get_combined_minimum_size().y
	var gap: float = UiScale.dp(GAP_DP)
	var top: float = maxf(free.position.y, _hud_top_end()) + gap
	var bottom: float = minf(free.end.y, _hud_bottom_start()) - gap - height
	var left: float = free.position.x + gap
	var right: float = free.end.x - gap - width
	var middle: float = free.get_center().x - width * 0.5
	var spots: Array[Vector2] = [
		Vector2(middle, top), Vector2(middle, bottom), Vector2(left, top), Vector2(right, top),
		Vector2(left, bottom), Vector2(right, bottom), Vector2(left, free.get_center().y - height * 0.5),
		Vector2(right, free.get_center().y - height * 0.5),
		# Last: over the HUD rows, when the free view is too small.
		Vector2(middle, safe.position.y + gap), Vector2(middle, safe.end.y - gap - height),
	]
	var avoid: Rect2 = target.get("rect", Rect2()) as Rect2
	avoid = avoid.grow(gap * 1.5)
	var step_rects: Array[Rect2] = _step_rects()
	var best: Vector2 = spots[0]
	var best_score: float = INF
	var best_covers: bool = false
	var best_buttons: bool = false
	for i: int in spots.size():
		var at: Vector2 = spots[i]
		at.x = clampf(at.x, safe.position.x + gap, safe.end.x - width - gap)
		at.y = clampf(at.y, safe.position.y + gap, maxf(safe.position.y + gap, safe.end.y - height - gap))
		var rect: Rect2 = Rect2(at, Vector2(width, height))
		var score: float = float(i)
		var covers: bool = false
		if avoid.size.x > 0.0 or avoid.size.y > 0.0:
			covers = rect.intersects(avoid)
			# Never over the target, whatever else it covers.
			score += (1.0e9 if covers else 0.0) + rect.intersection(avoid).get_area() * 1000.0
			if avoid.has_point(rect.get_center()):
				score += 1000.0
		var buttons: float = _covered_hud(rect)
		score += _covered_controls(rect) * 10.0
		for need: Rect2 in step_rects:
			score += rect.intersection(need).get_area() * 200.0
		score += rect.intersection(dialog).get_area() * 100.0
		for box: Rect2 in _mark_boxes:
			score += rect.intersection(box).get_area() * 5.0
		if score < best_score:
			best_score = score
			best = at
			best_covers = covers
			# Under a card or sheet on top the park's buttons cannot be reached anyway.
			best_buttons = (buttons > 0.0 and _top_layer() == null) or _covered_modal(rect) > 0.0
	return [best, best_score, best_covers, best_buttons]


## The def the open part asks for, from its "card:" target, or "".
func _part_card() -> String:
	var part: Dictionary = tutorial.open_part(tutorial.current, park) if tutorial.current >= 0 else {}
	for word: Variant in part.get("targets", []):
		if str(word).begins_with("card:"):
			return str(word).trim_prefix("card:")
	return ""


## The marked tile for the open part of the stalls and tidy steps, or (-1, -1).
func _part_mark() -> Vector2i:
	var part: Dictionary = tutorial.open_part(tutorial.current, park) if tutorial.current >= 0 else {}
	match str(part.get("check", "")):
		"food":
			return Tutorial.STALL_TILES[0]
		"drink":
			return Tutorial.STALL_TILES[1]
		"bin":
			return Tutorial.ITEM_TILES[0]
		"bench":
			return Tutorial.ITEM_TILES[1]
	return Vector2i(-1, -1)


## The card of a dialog on top (a question like Connect), or nothing for a
## full page or no layer.
func _dialog_rect() -> Rect2:
	var top: Control = _top_layer()
	if top == null:
		return Rect2()
	var inner: Variant = top.get("card")
	if not (inner is Control) or not is_instance_valid(inner):
		return Rect2()
	var rect: Rect2 = (inner as Control).get_global_rect()
	var view: Rect2 = UiScale.safe_rect(get_viewport())
	if rect.get_area() > view.get_area() * 0.6:
		return Rect2()
	return rect


## A gesture shown in the open (look around) must not run under the card, or
## the card would take the finger. It moves to the biggest free part beside it.
func _off_card(found: Dictionary) -> Dictionary:
	if str(found.get("kind", "")) != "gesture" or card == null or not card.visible:
		return found
	var free: Rect2 = _free_rect()
	var c: Rect2 = card.get_global_rect().grow(UiScale.dp(GAP_DP))
	var parts: Array[Rect2] = [
		Rect2(free.position, Vector2(free.size.x, c.position.y - free.position.y)),
		Rect2(Vector2(free.position.x, c.end.y), Vector2(free.size.x, free.end.y - c.end.y)),
		Rect2(free.position, Vector2(c.position.x - free.position.x, free.size.y)),
		Rect2(Vector2(c.end.x, free.position.y), Vector2(free.end.x - c.end.x, free.size.y)),
	]
	var best: Rect2 = free
	var best_area: float = -1.0
	for part: Rect2 in parts:
		if part.size.x > 0.0 and part.size.y > 0.0 and part.get_area() > best_area:
			best_area = part.get_area()
			best = part
	var center: Vector2 = best.get_center()
	var reach: float = minf(UiScale.dp(60.0), maxf(UiScale.dp(24.0), minf(best.size.x, best.size.y * 2.0) * 0.3))
	found["from"] = center - Vector2(reach, 0.0)
	found["to"] = center + Vector2(reach, 0.0)
	found["rect"] = Rect2(center, Vector2.ZERO)
	return found


## The rectangles the card keeps off, gathered once and read by every spot
## the search tries: a walk of the park screen's buttons costs far more than
## the sums over their boxes. Call _gather_rects(true) when the screen may have
## changed since the last gather.
var _gathered_frame: int = -1
var _hud_rects: Array[Rect2] = []
## The buttons of a page or sheet on top: {"rect", "weight"}.
var _top_buttons: Array[Dictionary] = []
var _top_texts: Array[Rect2] = []
## A dialog or card on top (not a sheet): its buttons are what the player must
## still reach, so the card keeps off them or turns short.
var _top_is_modal: bool = false


func _gather_rects(force: bool = false) -> void:
	var frame: int = Engine.get_process_frames()
	if not force and frame == _gathered_frame:
		return
	_gathered_frame = frame
	_hud_rects.clear()
	_top_buttons.clear()
	_top_texts.clear()
	_top_is_modal = false
	var nodes: Array[Control] = []
	for id: String in ["hud", "track_panel", "tool_bar", "_path_looks", "_set_row"]:
		var node: Control = screen.get(id) as Control if screen != null else null
		if node != null and node.is_visible_in_tree():
			nodes.append(node)
	for item: Variant in _panels():
		if is_instance_valid(item) and item is Control and (item as Control).is_visible_in_tree():
			nodes.append(item as Control)
	for node: Control in nodes:
		for button: UiButton in _buttons_in(node):
			if button.is_visible_in_tree():
				_hud_rects.append(button.get_global_rect())
	# The date chip is a card, not a button, but a tap on it opens a popover: a
	# spot under it is no spot to tap on the ground (a phone's second HUD row).
	var hud: UiHud = screen.get("hud") as UiHud if screen != null else null
	if hud != null and hud.is_visible_in_tree() and hud.date_card != null and hud.date_card.is_visible_in_tree():
		_hud_rects.append(hud.date_card.get_global_rect())
	var top: Control = _top_layer()
	if top != null and top.is_visible_in_tree():
		_top_is_modal = top is UiModal
		for button2: UiButton in _buttons_in(top):
			if button2.is_visible_in_tree() and button2.get_global_rect().get_area() > 0.0:
				# The group chips are how the player finds the card: the
				# active one shows where they are, so they weigh more.
				_top_buttons.append({"rect": button2.get_global_rect(), "weight": 4.0 if button2.look == UiButton.Look.CHIP else 1.0})
		_gather_texts(top)


func _gather_texts(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Label and (child as Label).is_visible_in_tree() and not (child as Label).text.is_empty():
			var r: Rect2 = (child as Label).get_global_rect()
			if r.get_area() > 0.0:
				_top_texts.append(r)
		_gather_texts(child)


## How much of the controls of the step a rectangle would cover: the HUD, the
## builder and the tool bar, the path looks and the set row, an open side
## panel, and on a page on top its buttons and its text (a goal title, the
## hire buttons beside the marked one).
func _covered_controls(rect: Rect2) -> float:
	_gather_rects()
	var total: float = _covered_hud(rect)
	# On a page or sheet on top, every button counts the same, small or big:
	# a chip fully covered (the step's group) costs more than a corner of a
	# large card.
	var unit: float = UiScale.dp(48.0) * UiScale.dp(48.0)
	for item: Dictionary in _top_buttons:
		var r: Rect2 = item["rect"]
		total += rect.intersection(r).get_area() / r.get_area() * unit * float(item["weight"])
	# A page's lines of text, each by the part of it covered (a goal title
	# wholly covered counts 1).
	var lines: float = 0.0
	for t: Rect2 in _top_texts:
		lines += rect.intersection(t).get_area() / t.get_area()
	return total + lines * unit * 0.5


## How much of the buttons of a dialog or card on top a rectangle would cover.
func _covered_modal(rect: Rect2) -> float:
	_gather_rects()
	if not _top_is_modal:
		return 0.0
	var total: float = 0.0
	for item: Dictionary in _top_buttons:
		total += rect.intersection(item["rect"] as Rect2).get_area()
	return total


## How much of the buttons of the park screen a rectangle would cover.
func _covered_hud(rect: Rect2) -> float:
	_gather_rects()
	var total: float = 0.0
	for r: Rect2 in _hud_rects:
		total += rect.intersection(r).get_area()
	return total


## True when a screen point is under one of the game's buttons or the card.
func _under_controls(at: Vector2) -> bool:
	if card.visible and card.get_global_rect().has_point(at):
		return true
	return _covered_controls(Rect2(at - Vector2(1.0, 1.0), Vector2(2.0, 2.0))) > 0.0


## Where the HUD's top rows end, so the top spot sits under them.
func _hud_top_end() -> float:
	var hud: UiHud = screen.get("hud") as UiHud if screen != null else null
	var end: float = 0.0
	if hud == null or not hud.is_visible_in_tree():
		return end
	for button: UiButton in [hud.cash_button, hud.goal_button, hud.bell_button]:
		if button != null and button.is_visible_in_tree():
			var r: Rect2 = button.get_global_rect()
			if r.position.y < get_viewport().get_visible_rect().size.y * 0.5:
				end = maxf(end, r.end.y)
	return end


## Where the HUD's bottom row starts.
func _hud_bottom_start() -> float:
	var full: float = get_viewport().get_visible_rect().size.y
	var hud: UiHud = screen.get("hud") as UiHud if screen != null else null
	if hud == null or not hud.is_visible_in_tree():
		return full
	var start: float = full
	for id: StringName in [&"build", &"undo", &"park"]:
		var button: UiButton = hud.buttons.get(id)
		if button != null and button.is_visible_in_tree():
			start = minf(start, button.get_global_rect().position.y)
	return start


# Skip -------------------------------------------------------------------------

## Skip asks first: this step, the whole tutorial, or keep going.
func ask_skip() -> void:
	if _confirm != null and is_instance_valid(_confirm):
		return
	var modal: UiModal = UiModal.new(420.0)
	modal.add_title("Skip?", false)
	modal.body.add_child(UiKit.label("Skip this step, or end the tutorial and play on your own. Your park stays as it is."))
	var keep: UiButton = UiKit.button("Keep going", UiButton.Look.NORMAL, &"", 120.0, 56.0)
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep.pressed.connect(modal.close)
	var one: UiButton = UiKit.button("Skip this step", UiButton.Look.NORMAL, &"", 120.0, 56.0)
	one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	one.pressed.connect(func() -> void:
		skip_step()
		modal.close())
	var all: UiButton = UiKit.button("End the tutorial", UiButton.Look.DANGER, &"", 120.0, 56.0)
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.pressed.connect(func() -> void:
		end_tutorial()
		modal.close())
	modal.body.add_child(one)
	var row: HBoxContainer = UiKit.hbox(8.0)
	row.add_child(keep)
	row.add_child(all)
	modal.body.add_child(row)
	modal.set_meta(&"skip_one", one)
	modal.set_meta(&"skip_all", all)
	modal.set_meta(&"keep", keep)
	_confirm = modal
	add_child(modal)


func skip_step() -> void:
	tutorial.skip_step()
	refresh()


## True while the tutorial's cards still show: the park's win card waits
## until the last card is closed or the tutorial is skipped (UX 14). The win
## itself is counted and saved at once by the park screen.
func holds_end_card() -> bool:
	return tutorial != null and not tutorial.ended and not _done_closed and visible


func end_tutorial() -> void:
	tutorial.end()
	_save()
	card.visible = false
	visible = false
	set_process(false)


func _close_done() -> void:
	_done_closed = true
	tutorial.end()
	record.completed = true
	_save()
	card.visible = false
	visible = false
	set_process(false)


func _save() -> void:
	if record == null or park == null:
		return
	record.keep(park.park_seed, tutorial)
	var sig: String = JSON.stringify(record.to_dict())
	if sig == _saved_sig:
		return
	_saved_sig = sig
	record.save_file()


func _play(sound: String) -> void:
	var audio: AudioDirector = screen.get("audio") as AudioDirector if screen != null else null
	if audio != null:
		audio.play_ui(sound)


# Drawing ------------------------------------------------------------------------

func _paint() -> void:
	if _hidden or tutorial == null:
		return
	if target.is_empty():
		return
	var motion: bool = not UiSettings.reduce_motion
	var stuck: bool = _stuck_s >= stuck_after_s
	var kind: String = str(target["kind"])
	if kind == "control":
		var held: Variant = target["control"]
		if not is_instance_valid(held):
			return
		var control: Control = held as Control
		var hole: Rect2 = control.get_global_rect().grow(UiScale.dp(6.0))
		target["rect"] = control.get_global_rect()
		# Speed is a nudge while the player watches the park: no dim over it.
		if not target_word.begins_with("speed"):
			_paint_dim(hole)
		var pulse: float = 0.5 + 0.5 * sin(_anim_s * 5.0) if motion else 1.0
		var width: float = UiScale.dp(3.0 + 2.0 * pulse) if motion else UiScale.dp(5.0)
		painter.draw_rect(hole, RING, false, width)
		target["from"] = hole.get_center()
		target["to"] = hole.get_center()
	elif kind == "world":
		if target.has("guest"):
			# Guests walk: the finger follows the one it points at.
			var g: Guest = park.guests.guest(int(target["guest"]))
			if g != null:
				target["world"] = g.position_at(park.clock.tick) + GUEST_BODY
		if target.has("world_from"):
			target["from"] = _to_screen(target["world_from"])
			target["to"] = _to_screen(target["world_to"])
		else:
			var at: Vector2 = _to_screen(target["world"])
			target["from"] = at
			target["to"] = at
			target["rect"] = Rect2(at - UiScale.dpv(28.0, 28.0), UiScale.dpv(56.0, 56.0))
	_paint_finger(str(target["gesture"]), target["from"], target["to"], motion, stuck)


## A soft dim over everything but the hole. It takes no touches.
func _paint_dim(hole: Rect2) -> void:
	var full: Rect2 = painter.get_rect()
	painter.draw_rect(Rect2(full.position, Vector2(full.size.x, hole.position.y)), DIM)
	painter.draw_rect(Rect2(Vector2(0.0, hole.end.y), Vector2(full.size.x, full.size.y - hole.end.y)), DIM)
	painter.draw_rect(Rect2(Vector2(0.0, hole.position.y), Vector2(hole.position.x, hole.size.y)), DIM)
	painter.draw_rect(Rect2(Vector2(hole.end.x, hole.position.y), Vector2(full.size.x - hole.end.x, hole.size.y)), DIM)


## A fingertip: tap pulses, hold fills a ring, drag slides, pinch spreads.
## With reduce motion it stands still with an arrow for the way to move.
func _paint_finger(gesture: String, from: Vector2, to: Vector2, motion: bool, stuck: bool) -> void:
	var r: float = UiScale.dp(16.0 if not stuck else 20.0)
	var t: float = fmod(_anim_s, 1.6) / 1.6
	var line: float = maxf(1.0, UiScale.dp(2.0))
	match gesture:
		"tap":
			var at: Vector2 = from + UiScale.dpv(10.0, 14.0)
			if motion:
				var ripple: float = r * (1.0 + 1.6 * t)
				painter.draw_arc(from, ripple, 0.0, TAU, 40, Color(RING, 1.0 - t), line * 1.5)
				at += Vector2(0.0, -UiScale.dp(6.0) * (1.0 - absf(t * 2.0 - 1.0)))
			_fingertip(at, r)
		"hold":
			var fill: float = t if motion else 0.75
			painter.draw_arc(from, r * 1.9, -PI * 0.5, -PI * 0.5 + TAU * fill, 48, RING, line * 2.5)
			_fingertip(from + UiScale.dpv(8.0, 10.0), r)
		"drag", "look":
			_dashes(from, to)
			_arrow_head(to, (to - from).normalized())
			var along: Vector2 = from.lerp(to, smoothstep(0.0, 1.0, t)) if motion else from
			_fingertip(along, r)
		"pinch":
			var mid: Vector2 = from.lerp(to, 0.5)
			var spread: float = (0.35 + 0.65 * smoothstep(0.0, 1.0, t)) if motion else 1.0
			var half: Vector2 = (to - from) * 0.5 * spread
			if not motion:
				_arrow_head(mid + half * 1.3, half.normalized())
				_arrow_head(mid - half * 1.3, -half.normalized())
			_fingertip(mid + half, r)
			_fingertip(mid - half, r)


func _fingertip(at: Vector2, r: float) -> void:
	painter.draw_circle(at + UiScale.dpv(2.0, 3.0), r, Color(0.0, 0.0, 0.0, 0.25))
	painter.draw_circle(at, r, FINGER)
	painter.draw_arc(at, r, 0.0, TAU, 32, UiPal.INK, maxf(1.0, UiScale.dp(2.5)))


func _dashes(from: Vector2, to: Vector2) -> void:
	var length: float = from.distance_to(to)
	if length < 1.0:
		return
	var step: float = UiScale.dp(14.0)
	var dir: Vector2 = (to - from) / length
	var d: float = 0.0
	while d < length:
		painter.draw_line(from + dir * d, from + dir * minf(d + step * 0.6, length), RING, maxf(2.0, UiScale.dp(4.0)))
		d += step


func _arrow_head(at: Vector2, dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	var size: float = UiScale.dp(14.0)
	var side: Vector2 = dir.orthogonal()
	# The pen in use: painter for the finger, ground for the marks under it.
	# Drawing on the other one is refused outside its own _draw().
	_pen.draw_colored_polygon(PackedVector2Array([at + dir * size * 0.6, at - dir * size * 0.6 + side * size * 0.6, at - dir * size * 0.6 - side * size * 0.6]), RING)


## Marks on the ground for the step: dashed tiles, an arrow for the station's
## way, and dots along the suggested coaster route.
func _paint_ground() -> void:
	if _hidden or tutorial == null:
		return
	_pen = ground
	_mark_boxes.clear()
	_paint_marks()
	_pen = painter


func _paint_marks() -> void:
	var shown: Dictionary = tutorial.step()
	if shown.is_empty():
		return
	match str(shown["marks"]):
		"ride":
			if Tutorial.flat_ride(park) == null:
				_mark_rect(Tutorial.RIDE_SPOT)
		"stalls":
			for t: Vector2i in Tutorial.STALL_TILES:
				_mark_rect(Rect2i(t, Vector2i.ONE))
		"items":
			for t2: Vector2i in Tutorial.ITEM_TILES:
				_mark_edge(t2, 1)
		"path":
			_mark_rect(Tutorial.PATH_SPOT)
		"station":
			if Tutorial.coaster_ride(park) == null:
				_mark_rect(Tutorial.STATION_SPOT)
				var tail: Vector3 = tile_point(Vector2i(Tutorial.STATION_SPOT.position.x, Tutorial.STATION_SPOT.end.y - 1))
				var head: Vector3 = tile_point(Tutorial.STATION_SPOT.position)
				var a: Vector2 = _to_screen(tail)
				var b: Vector2 = _to_screen(head)
				_pen.draw_line(a, b, MARK_LINE, maxf(2.0, UiScale.dp(4.0)))
				_arrow_head(b, (b - a).normalized())
		"route":
			var coaster: Ride = Tutorial.coaster_ride(park)
			if coaster != null and coaster.track != null and coaster.track.station_tile == Vector2i(Tutorial.STATION_SPOT.position.x, Tutorial.STATION_SPOT.end.y - 1) or _near_suggested(coaster):
				_mark_route()


func _near_suggested(coaster: Ride) -> bool:
	if coaster == null or coaster.track == null:
		return false
	var t: Vector2i = coaster.track.station_tile
	return Tutorial.STATION_SPOT.grow(1).has_point(t) and coaster.track.station_dir == Tutorial.STATION_DIR


func _mark_rect(r: Rect2i) -> void:
	var ground: float = float(park.world.tile_top(r.position)) if park.world.in_map(r.position) else 0.0
	var x0: float = r.position.x * World.TILE
	var z0: float = r.position.y * World.TILE
	var x1: float = r.end.x * World.TILE
	var z1: float = r.end.y * World.TILE
	var points: PackedVector2Array = PackedVector2Array([
		_to_screen(Vector3(x0, ground, z0)), _to_screen(Vector3(x1, ground, z0)),
		_to_screen(Vector3(x1, ground, z1)), _to_screen(Vector3(x0, ground, z1)),
	])
	_pen.draw_colored_polygon(points, MARK_FILL)
	var box: Rect2 = Rect2(points[0], Vector2.ZERO)
	for p: Vector2 in points:
		box = box.expand(p)
	_mark_boxes.append(box)
	for i: int in 4:
		_dashes_color(points[i], points[(i + 1) % 4], MARK_LINE)


func _mark_edge(t: Vector2i, dir: int) -> void:
	var ground: float = float(park.world.tile_top(t)) + 0.1
	var c: Vector3 = tile_point(t)
	c.y = ground
	var d: Vector2i = World.DIRS[dir]
	var side: Vector2i = World.DIRS[(dir + 1) % 4]
	var half: float = World.TILE * 0.5
	var edge: Vector3 = c + Vector3(d.x, 0.0, d.y) * half * 0.8
	var a: Vector2 = _to_screen(edge + Vector3(side.x, 0.0, side.y) * half * 0.7)
	var b: Vector2 = _to_screen(edge - Vector3(side.x, 0.0, side.y) * half * 0.7)
	_pen.draw_line(a, b, MARK_LINE, maxf(3.0, UiScale.dp(6.0)))
	_pen.draw_circle(a.lerp(b, 0.5), UiScale.dp(6.0), MARK_FILL)


func _mark_route() -> void:
	var ground: float = float(park.world.tile_top(Tutorial.STATION_SPOT.position))
	for i: int in Tutorial.ROUTE.size() - 1:
		var a: Vector3 = tile_point(Tutorial.ROUTE[i])
		var b: Vector3 = tile_point(Tutorial.ROUTE[i + 1])
		a.y = ground
		b.y = ground
		var steps: int = maxi(1, roundi(a.distance_to(b) / (World.TILE * 0.5)))
		for k: int in steps + 1:
			_pen.draw_circle(_to_screen(a.lerp(b, float(k) / float(steps))), maxf(2.0, UiScale.dp(4.0)), MARK_LINE)


func _dashes_color(from: Vector2, to: Vector2, color: Color) -> void:
	var length: float = from.distance_to(to)
	if length < 1.0:
		return
	var step: float = UiScale.dp(12.0)
	var dir: Vector2 = (to - from) / length
	var d: float = 0.0
	while d < length:
		_pen.draw_line(from + dir * d, from + dir * minf(d + step * 0.55, length), color, maxf(2.0, UiScale.dp(3.0)))
		d += step
