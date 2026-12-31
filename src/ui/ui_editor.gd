# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiEditor
extends Control
## The scenario editor's frame on the park screen (DESIGN 4.3, UX 11.2): the
## step rail along the top, the tools of the step under it, the pages for
## Content, Rules and Name, the editor menu, saving and Test play. It reads the
## editing session and sends editor commands. The park screen holds one while
## it shows a session, and nothing else needs to know about it.

const LandGhost = preload("res://src/render/land_ghost.gd")

signal leave_requested
## Test play made a park. The shell shows it and brings the editor back after.
signal test_started(test_park: Park)

const STEP_MAP: int = ScenarioEditor.STEP_MAP
const STEP_PARK: int = ScenarioEditor.STEP_PARK
const STEP_CONTENT: int = ScenarioEditor.STEP_CONTENT
const STEP_RULES: int = ScenarioEditor.STEP_RULES
const STEP_NAME: int = ScenarioEditor.STEP_NAME

var screen: UiParkScreen
var park: Park
var tools: ToolHost
var step: int = STEP_MAP
var page: UiEditorPage = null
var top_box: VBoxContainer
var rail: ScrollContainer
var strip: PanelContainer
var mini: UiEditorMini
## The step chips by step number, and the strip's chips by name, for tests.
var chips: Dictionary[int, UiButton] = {}
var strip_chips: Dictionary[String, UiButton] = {}
var problems: Array[Dictionary] = []
var saved_commands: int = 0
var message: String = ""

var _safe: Rect2 = Rect2()
var _tool: UiEditorTool = null
var _price: UiStepper = null
var _strip_row: HBoxContainer
var _menu: UiModal = null
## The land you mark, drawn on the ground (owned plain, for sale dashed with
## coins, not available hatched). Lives under the park view.
var _ghost: LandGhost = null
## The session is kept every 20 seconds while it changes, and when the app
## pauses (UiParkScreen calls keep_work).
const KEEP_EVERY_MS: int = 20000
var _sig: int = -1
var _kept_commands: int = -1
var _kept_ms: int = 0


func _init(host_screen: UiParkScreen = null, session: Park = null, tool_host: ToolHost = null) -> void:
	screen = host_screen
	park = session
	tools = tool_host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	saved_commands = park.command_log.size() if park != null else 0
	_kept_commands = saved_commands
	_kept_ms = Time.get_ticks_msec()
	set_process(true)


## True when the session changed since it was opened or last saved.
func has_changes() -> bool:
	return park != null and park.command_log.size() != saved_commands


## Keeps the session in its own slot (UiEditorWork), when it changed since the
## last time. force skips the 20 second wait, for a pause of the app.
func keep_work(force: bool = false) -> bool:
	if park == null or park.command_log.size() == _kept_commands:
		return true
	var now: int = Time.get_ticks_msec()
	if not force and now - _kept_ms < KEEP_EVERY_MS:
		return false
	_kept_ms = now
	if UiEditorWork.keep(park):
		_kept_commands = park.command_log.size()
		return true
	return false


func _process(_delta: float) -> void:
	keep_work()


# Layout -------------------------------------------------------------------------

## Builds the rail and the strip again for a window. safe is the safe area in
## this control's own coordinates.
func rebuild(safe: Rect2, form: int) -> void:
	_safe = safe
	UiKit.clear(self)
	chips.clear()
	strip_chips.clear()
	var margin: float = UiScale.dp(6.0)
	var unit: float = 56.0 if form == UiScale.Form.TALL else 48.0
	var left: float = safe.position.x + margin + UiScale.dp(unit + 6.0)
	# The rail and the strip stack in one column, so larger text pushes the
	# strip down instead of over the rail.
	top_box = UiKit.vbox(6.0)
	top_box.position = Vector2(left, safe.position.y + margin)
	top_box.size = Vector2(safe.end.x - left - margin, 0.0)
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_box)
	# The rail: five steps, a mark on each, side to side when they do not fit.
	rail = UiKit.scroll(true)
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_box.add_child(rail)
	var row: HBoxContainer = UiKit.hbox(4.0)
	rail.add_child(row)
	for s: int in range(1, 6):
		var chip: UiButton = UiKit.button("%d %s" % [s, UiEditorWords.step_name(s)], UiButton.Look.CHIP, &"", 112.0 * maxf(1.0, UiScale.text_scale), 56.0)
		chip.stacked = true
		chip.font_sp = 15.0
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.pressed.connect(open_step.bind(s))
		chips[s] = chip
		row.add_child(chip)
	# The strip under it: the tools of the step.
	strip = UiKit.card(UiPal.PAPER, 6.0, UiPal.EDGE, 14.0, false)
	strip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_box.add_child(strip)
	var scroller: ScrollContainer = UiKit.scroll(true)
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.add_child(scroller)
	_strip_row = UiKit.hbox(6.0)
	scroller.add_child(_strip_row)
	mini = UiEditorMini.new(park, 84.0, 116.0)
	mini.size = mini.custom_minimum_size
	add_child(mini)
	_build_strip()
	refresh(true)
	_place_mini()
	if page != null and is_instance_valid(page):
		page.place(page_rect())


## The picture of the map goes under the strip, left.
func _place_mini() -> void:
	if mini == null or top_box == null:
		return
	var below: float = top_box.position.y + top_box.get_combined_minimum_size().y + UiScale.dp(6.0)
	mini.position = Vector2(_safe.position.x + UiScale.dp(6.0), below)


## Where a page goes: the safe area under the rail.
func page_rect() -> Rect2:
	var top: float = top_box.position.y + rail.get_combined_minimum_size().y + UiScale.dp(6.0)
	return Rect2(global_position + Vector2(_safe.position.x, top), Vector2(_safe.size.x, _safe.end.y - top))


# The step ---------------------------------------------------------------------------

func open_step(n: int, tile: Vector2i = Vector2i(-1, -1)) -> void:
	# The step whose page is open, tapped again, closes its page.
	if page != null and is_instance_valid(page) and n == step and tile.x < 0:
		page.close()
		return
	step = clampi(n, STEP_MAP, STEP_NAME)
	_close_page()
	if step == STEP_CONTENT or step == STEP_RULES or step == STEP_NAME:
		if tools != null and not tools.tool_name().is_empty():
			tools.close_tool()
		_open_page()
	elif tile.x >= 0 and screen != null and screen.view != null:
		var x: float = tile.x * World.TILE + World.TILE * 0.5
		var z: float = tile.y * World.TILE + World.TILE * 0.5
		screen.view.camera().focus_on(Vector3(x, park.world.ground_at(x, z), z))
	_build_strip()
	refresh(true)


func _open_page() -> void:
	match step:
		STEP_CONTENT:
			page = UiEditorContentPage.new(park, tools)
		STEP_RULES:
			page = UiEditorRulesPage.new(park, tools)
		_:
			var named: UiEditorNamePage = UiEditorNamePage.new(park, tools)
			named.test_requested.connect(test_play)
			named.save_requested.connect(func() -> void: save())
			named.step_requested.connect(func(s: int, t: Vector2i) -> void: open_step(s, t))
			page = named
	page.closed.connect(_on_page_closed.bind(page))
	screen.add_layer(page)
	page.place(page_rect())


func _on_page_closed(closing: UiEditorPage) -> void:
	if page == closing:
		page = null
		step = STEP_MAP if step > STEP_PARK else step
		_build_strip()
		refresh(true)


func _close_page() -> void:
	if page != null and is_instance_valid(page):
		var old: UiEditorPage = page
		page = null
		old.queue_free()


func _build_strip() -> void:
	if _strip_row == null:
		return
	UiKit.clear(_strip_row)
	strip_chips.clear()
	_price = null
	var on_map: bool = step == STEP_MAP
	var on_park: bool = step == STEP_PARK
	strip.visible = (on_map or on_park) and page == null
	mini.visible = (on_map or on_park) and page == null
	if on_map:
		for s: Array in [["owned", "Owned", 120.0], ["sale", "For sale", 130.0], ["none", "Not available", 190.0]]:
			_strip_chip(str(s[0]), str(s[1]), &"land", _use_land.bind(str(s[0])), float(s[2]))
		_price = UiStepper.new()
		_price.setup(1, 200, 1, (_tool.price if _tool != null else UiEditorTool.DEFAULT_PRICE) / 100, func(v: int) -> String: return "%s a tile" % UiKit.money_whole(v * 100))
		_price.changed.connect(func(v: int) -> void:
			if _tool != null:
				_tool.set_land("sale", v * 100))
		_strip_row.add_child(_price)
		_strip_chip("brush", "Brush", &"", _next_brush, 120.0)
		_strip_chip("gate", "Entrance", &"flag", _use.bind(UiEditorTool.Mode.GATE), 150.0)
		_strip_chip("road", "Road", &"path", _use.bind(UiEditorTool.Mode.ROAD), 120.0)
		_strip_chip("arrival", "Arrival", &"guests", _use.bind(UiEditorTool.Mode.ARRIVAL), 140.0)
	elif on_park:
		var more: UiButton = _strip_chip("more", "Park start", &"gear", _open_park_start, 200.0)
		more.sub_label = ""
		var help: Label = UiKit.label("Build with the tools below. Tap a ride or stall to set how it starts.", 13.0, UiPal.SOFT)
		help.custom_minimum_size.x = UiScale.dp(240.0)
		_strip_row.add_child(help)
	_mark_strip()
	_place_mini.call_deferred()


func _strip_chip(key: String, text: String, icon: StringName, pressed: Callable, width_dp: float = 110.0) -> UiButton:
	# The strip scrolls sideways, so a chip grows with the text instead of cutting it.
	var chip: UiButton = UiKit.button(text, UiButton.Look.CHIP, icon, width_dp * maxf(1.0, UiScale.text_scale), 48.0)
	chip.pressed.connect(pressed)
	strip_chips[key] = chip
	_strip_row.add_child(chip)
	return chip


func _mark_strip() -> void:
	var tool_on: bool = _tool != null and tools != null and tools.tool_name() == "editor"
	for key: String in ["owned", "sale", "none"]:
		if strip_chips.has(key):
			strip_chips[key].active = tool_on and _tool.mode == UiEditorTool.Mode.LAND and _tool.land_state == key
	for pair: Array in [["gate", UiEditorTool.Mode.GATE], ["road", UiEditorTool.Mode.ROAD], ["arrival", UiEditorTool.Mode.ARRIVAL]]:
		if strip_chips.has(pair[0]):
			strip_chips[pair[0]].active = tool_on and _tool.mode == pair[1]
	if strip_chips.has("brush") and _tool != null:
		strip_chips["brush"].label = "Brush %d" % _tool.brush
	elif strip_chips.has("brush"):
		strip_chips["brush"].label = "Brush 3"
	if _price != null:
		_price.visible = tool_on and _tool.mode == UiEditorTool.Mode.LAND and _tool.land_state == "sale"


## Starts the map tool, or turns the one that is open to another job.
func _ensure_tool() -> UiEditorTool:
	if _tool != null and tools.tool_name() == "editor":
		return _tool
	_tool = UiEditorTool.new()
	tools.start_tool(_tool)
	return _tool


func _use_land(state: String) -> void:
	var t: UiEditorTool = _ensure_tool()
	t.set_mode(UiEditorTool.Mode.LAND)
	t.set_land(state)
	_mark_strip()


func _use(mode: UiEditorTool.Mode) -> void:
	_ensure_tool().set_mode(mode)
	_mark_strip()


func _next_brush() -> void:
	var t: UiEditorTool = _ensure_tool()
	t.set_brush(t.next_brush())
	_mark_strip()


# What is missing ---------------------------------------------------------------------

## Reads the problems again and marks each step: done, or needs work.
## Only does the work when the session or the step changed since the last
## time, or when force is true: the park screen calls it a few times a second.
func refresh(force: bool = false) -> void:
	if park == null or chips.is_empty():
		return
	var sig: int = park.command_log.size() * 8 + step
	if not force and sig == _sig:
		if _tool != null and tools != null and tools.tool_name() != "editor":
			_tool = null
		_mark_strip()
		return
	_sig = sig
	problems = ScenarioEditor.problems(park)
	var count: Dictionary[int, int] = {}
	for p: Dictionary in problems:
		count[int(p["step"])] = int(count.get(int(p["step"]), 0)) + 1
	for s: int in chips:
		var chip: UiButton = chips[s]
		var bad: bool = count.has(s)
		chip.sub_label = "Needs work" if bad else "Done"
		chip.badge = &"warn" if bad else &"check"
		chip.active = s == step
	if _tool != null and tools != null and tools.tool_name() != "editor":
		_tool = null
	_mark_strip()
	if mini != null:
		mini.touch()
	_update_ghost()
	if page != null and is_instance_valid(page) and page.has_method(&"refresh"):
		page.call(&"refresh")


func _update_ghost() -> void:
	if screen == null or screen.view == null or park == null:
		return
	if _ghost == null or not is_instance_valid(_ghost):
		_ghost = LandGhost.new()
		_ghost.name = "EditorLand"
		screen.view.add_child(_ghost)
		_ghost.setup(park.world, screen.view.style)
	_ghost.visible = step <= STEP_PARK
	if _ghost.visible:
		_ghost.show_draft(park.scenario.draft)


## The first thing that is missing for a step, in words, or "".
func problem_text(for_step: int) -> String:
	for p: Dictionary in problems:
		if int(p["step"]) == for_step:
			return str(p["text"])
	return ""


# Park start ------------------------------------------------------------------------------

func _open_park_start() -> void:
	var card: UiModal = UiModal.new(480.0)
	card.add_title("Park start")
	var d: ScenarioDraft = park.scenario.draft
	card.body.add_child(UiKit.label("How the park looks on the first day.", 14.0, UiPal.SOFT))
	card.body.add_child(UiKit.label("Litter on the paths", 15.0, UiPal.INK, true))
	var litter: UiStepper = UiStepper.new()
	litter.setup(0, 400, 10, d.litter_count, func(v: int) -> String: return "%d pieces" % v)
	litter.changed.connect(func(v: int) -> void: _send(ScenarioEditArea.litter(v, park.scenario.draft.litter_seed)))
	card.body.add_child(litter)
	card.body.add_child(UiKit.label("Entrance fee, as a share of what guests think it is worth", 15.0, UiPal.INK, true))
	card.body.add_child(UiKit.label("Zero keeps the fee from the Rules page.", 13.0, UiPal.SOFT))
	var fee: UiStepper = UiStepper.new()
	fee.setup(0, 300, 10, d.rule("fee_factor"), func(v: int) -> String: return "Rules page fee" if v == 0 else "%d%% of fair" % v)
	fee.changed.connect(func(v: int) -> void: _send(ScenarioEditArea.rule("fee_factor", v)))
	card.body.add_child(fee)
	UiEditorStartTab.build_guests(card.body, park, _send)
	screen.add_layer(card)


func _send(command: Dictionary) -> bool:
	var made: CommandResult = park.execute(command)
	if not made.ok:
		say(UiText.result(park, made))
	refresh(true)
	return made.ok


func say(text: String) -> void:
	message = text
	if screen != null:
		screen.toast(text)


# Saving, test play and leaving ---------------------------------------------------------

## Saves the scenario. Says why when it cannot. True when it was saved.
func save() -> bool:
	var slot: String = ScenarioStore.save_session(park)
	if slot.is_empty():
		say(ScenarioStore.last_error)
		return false
	saved_commands = park.command_log.size()
	UiEditorWork.discard()
	UiMapArt.cache.erase(ScenarioStore.id_of(slot))
	say("Saved. It is in My scenarios, with Play and Edit.")
	return true


## Starts the scenario as a player gets it, without saving.
func test_play() -> void:
	await UiOpening.run(screen if screen != null else self, _test_play_now)


func _test_play_now() -> void:
	var made: Dictionary = ScenarioEditor.test_play(park)
	var started: Park = made["park"]
	if started == null:
		var why: PackedStringArray = made["errors"]
		say(why[0] if not why.is_empty() else "The scenario could not start.")
		return
	var errors: PackedStringArray = made["errors"]
	if not errors.is_empty():
		say("Something could not be placed: %s" % errors[0])
	test_started.emit(started)


func request_leave() -> void:
	if not has_changes():
		leave_requested.emit()
		return
	var card: UiModal = UiModal.new(460.0)
	card.add_title("Leave the editor?")
	card.body.add_child(UiKit.label("Your changes are not saved.", 15.0))
	var keep: UiButton = UiKit.primary("Keep editing")
	keep.pressed.connect(card.close)
	card.body.add_child(keep)
	var save_leave: UiButton = UiKit.button("Save and leave", UiButton.Look.NORMAL, &"check", 120.0, 56.0)
	save_leave.pressed.connect(func() -> void:
		if save():
			card.close()
			leave_requested.emit())
	card.body.add_child(save_leave)
	var drop: UiButton = UiKit.button("Leave without saving", UiButton.Look.DANGER, &"back", 120.0, 56.0)
	drop.pressed.connect(func() -> void:
		card.close()
		UiEditorWork.discard()
		leave_requested.emit())
	card.body.add_child(drop)
	screen.add_layer(card)


## The menu: Back with nothing open and the Menu button.
func open_menu() -> void:
	if _menu != null and is_instance_valid(_menu):
		return
	var card: UiModal = UiModal.new(420.0)
	card.add_title("Scenario editor", false)
	var resume: UiButton = UiKit.primary("Keep editing", &"build")
	resume.pressed.connect(card.close)
	card.body.add_child(resume)
	var save_button: UiButton = UiKit.button("Save", UiButton.Look.NORMAL, &"check", 120.0, 56.0)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(func() -> void:
		if save():
			card.close())
	var test: UiButton = UiKit.button("Test play", UiButton.Look.NORMAL, &"play", 120.0, 56.0)
	test.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test.pressed.connect(func() -> void:
		card.close()
		test_play())
	var first: HBoxContainer = UiKit.hbox(8.0)
	first.add_child(save_button)
	first.add_child(test)
	card.body.add_child(first)
	var settings: UiButton = UiKit.button("Settings", UiButton.Look.NORMAL, &"gear", 120.0, 56.0)
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(func() -> void:
		card.close()
		screen.open_settings())
	var quit: UiButton = UiKit.button("Leave", UiButton.Look.NORMAL, &"back", 120.0, 56.0)
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func() -> void:
		card.close()
		request_leave())
	var second: HBoxContainer = UiKit.hbox(8.0)
	second.add_child(settings)
	second.add_child(quit)
	card.body.add_child(second)
	_menu = card
	screen.add_layer(card)
