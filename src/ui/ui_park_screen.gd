# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiParkScreen
extends Control
## The play screen. It makes or loads the park, runs it, shows the world, and
## holds the HUD, the build menus, the tool bar, the track builder, the info
## panels and the management screens. It reads the simulation and sends
## commands through ToolHost or Park.execute(). It never writes simulation
## state itself.
##
## Whatever sits on top of the world has mouse_filter IGNORE, so a tap on empty
## world reaches _unhandled_input and goes to the tool host.

signal leave_requested
## Test play (a scenario being edited) was started: the shell shows this park.
signal editor_test_requested(test_park: Park)
## Test play is over: the shell shows the editor again.
signal test_back_requested
## Back to the campaign list, saved first. next_id is a park to open the details
## of, or "" for the plain list.
signal campaign_requested(next_id: String)
## Start this park again from the beginning (the shell asks before it deletes a save).
signal retry_requested(scenario_id: String)
signal info_requested
## A saved park was chosen in the save list. The shell opens it.
signal load_requested(slot: String)
signal settings_changed

## The save name when a park has no scenario (a bug guard). Normally the save
## name is the scenario id, so each scenario keeps its own park.
const SLOT: String = "park"

## Tests and the screenshot tool turn this off so they never write a real save.
static var saving_enabled: bool = true
const REFRESH_S: float = 0.25
const NEWS_KEPT: int = 30
const PHONE_PANEL_DP: float = 320.0
const FOLD_PANEL_DP: float = 360.0
const WIDE_PANEL_DP: float = 400.0

var park: Park
var defs: DefLibrary
var runner: SimRunner = SimRunner.new()
var view: ParkView
var tools: ToolHost
var audio: AudioDirector

var frame: Control
## The Views popover's extra views and the overlay legend (UX 7.6).
var extras: UiViewExtras
var hud: UiHud
var tool_bar: UiToolBar
var zone_bar: UiZoneBar
var land_bar: UiLandBar
var track_panel: UiTrackPanel
var dock: BoxContainer
var panels: Array[UiInfoPanel] = []
var layers: Array[Control] = []

var form: int = UiScale.Form.COMPACT
var _safe: Rect2 = Rect2()
var _timer: float = 0.0
var _last_month: int = 0
var _news: Array[String] = []
## The day the cash was last looked at, and the month it was last mentioned.
var _cash_day: int = -1
var _cash_month: int = -1
## What a tap on a news line does, line for line with _news (empty: nothing).
var _news_taps: Array[Callable] = []
var _unread: int = 0
var _end_shown: bool = false
## How many milestones the campaign record already holds for this park.
var _milestones_noted: int = 0
## The group the last recorded win opened, for the end card. "" when none.
var _opened_group: String = ""
var _pause_menu: UiModal
var _speed_before_menu: int = 1
## The next step line (UX 7.7): the calm rules, and the step on show.
var next_watch: NextStepWatch = NextStepWatch.new()
var _next_step: Dictionary = {}
var _demolish_card: Control
var _height_chips: HBoxContainer
var _path_looks: UiPathLooks
## The row over the strip while scenery is open: the sheet chip, Look inside and the set's pieces.
var _set_row: UiSetRow
var _set_row_item: String = ""
var _ready_done: bool = false
var _closing: bool = false
## The tutorial's step card, in First Gates only. Null elsewhere.
var tutorial: UiTutorial
## The line a button's words go in while a page is open (hint).
var _hint_panel: PanelContainer
var _hint_label: Label
var _hint_timer: Timer
## The clock of the next step line in ms. Empty means the real one (the flicker recorder sets it).
var next_clock: Callable = Callable()
## Counts the hint cards shown.
var hint_serial: int = 0
const HINT_PAD_DP: float = 12.0
const HINT_SP: float = 14.0
const HINT_MIN_DP: float = 48.0
## True in the track designer's field (UX 11.1): a reduced HUD, tracked rides
## only, and a Save design button once a test has passed.
var designer_mode: bool = false
## True while a scenario is being made (DESIGN 4.3): the step rail and its
## tools, no money, no guests, time stands still.
var editor_mode: bool = false
var editor: UiEditor = null
## True when this park is a test play of the scenario being edited: it never
## saves, and Back to editor leaves it.
var test_mode: bool = false
## This park is never saved: an editing session or a test play.
var volatile: bool = false
## The saved design this field was opened from, and its name. Saving a design
## with the same name replaces that file.
var design_origin: String = ""
var design_origin_name: String = ""
var _save_chip: UiDesignSaveButton
var _design_chips: HBoxContainer
var _was_testing: bool = false
## A design was just placed: open its ride panel once the tools are done.
var _open_after_design: int = 0
## Ready made coasters: after the second Place the game joins, tests and
## opens the ride by itself (UiReadyRide). Place and edit goes to the builder.
var ready_way: UiReadyRide = UiReadyRide.new()
var _ready_auto: bool = false
var _ready_edit: bool = false
## Broken path items, told as one notice at a time (UX 7.5).
var _broken: UiBrokenNotes = UiBrokenNotes.new()
## Build actions since the last save, and when the newest happened (ms).
var _builds_since_save: int = 0
var _last_build_ms: int = 0
## What the park looked like at the last good save, so the second notification
## of one pause or window switch does not save again.
var _saved_tick: int = -1
var _saved_commands: int = -1
var _saved_ms: int = -1000000
## Two saves closer than this, with nothing run between them, are one pause.
const SAME_PAUSE_MS: int = 1000


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## A new park from a scenario. It starts running at 1x with the gate open, so
## the first guests arrive within about a minute. Returns "" or a reason.
## key: the park's own save name, or "" for the scenario id.
func start_new(library: DefLibrary, scenario: ScenarioDef, audio_director: AudioDirector, key: String = "") -> String:
	if library == null or scenario == null:
		return "That park could not be made."
	defs = library
	var made: Park = Park.new(library, int(Time.get_unix_time_from_system()) & 0x7fffffff)
	made.park_name = scenario.name
	made.save_key = key if SaveStore.good_slot(key) else ""
	made.scenario.start(made, scenario)
	made.execute(ParkArea.park_open(true))
	_begin(made, audio_director, 1)
	# Save at once, so a start over replaces the old park for good.
	save_now()
	return ""


## A scenario editing session (ScenarioEditor): it starts paused and is never
## saved as a park. Returns "" or a reason.
func start_editor(library: DefLibrary, audio_director: AudioDirector, session: Park) -> String:
	if library == null or session == null:
		return "The editor could not be made."
	defs = library
	volatile = true
	_begin(session, audio_director, 0)
	return ""


## Test play of the scenario being edited: a normal park that never saves,
## with a Back to editor button.
func start_test(library: DefLibrary, audio_director: AudioDirector, test_park: Park) -> String:
	if library == null or test_park == null:
		return "The test could not start."
	defs = library
	volatile = true
	test_mode = true
	test_park.execute(ParkArea.park_open(true))
	_begin(test_park, audio_director, 1)
	return ""


## The track designer's field, empty, or with a saved design opened in it
## (UX 11.1). It starts paused. Returns "" or a reason.
func start_designer(library: DefLibrary, audio_director: AudioDirector, design: TrackDesign = null, slot: String = "") -> String:
	if library == null:
		return "The designer could not be made."
	defs = library
	var made: Park = Park.new(library, int(Time.get_unix_time_from_system()) & 0x7fffffff)
	var field: ScenarioDef = library.designer()
	if design != null:
		# A long track gets a longer field.
		var foot: Rect2i = design.footprint(Vector2i.ZERO, 0)
		field = library.designer_for(maxi(foot.size.x, foot.size.y))
	made.park_name = field.name
	made.scenario.start(made, field)
	_begin(made, audio_director, 0)
	if design != null:
		var why: String = open_design(design, slot)
		if not why.is_empty():
			return why
	save_now()
	return ""


## Puts a saved design on the field and opens it in the builder. Returns "" or a reason.
func open_design(design: TrackDesign, slot: String) -> String:
	var spot: Dictionary = DesignArea.edit_spot(park, design)
	if spot.is_empty():
		return "This design does not fit on the field."
	var placed: CommandResult = park.execute(DesignArea.design_place(design.to_dict(), int(spot["x"]), int(spot["y"]), int(spot["z"]), int(spot["rot"])))
	if not placed.ok:
		return ToolText.reason(park, placed)
	design_origin = slot
	design_origin_name = design.name
	tools.edit_track(int(placed.data["id"]))
	return ""


## A saved park. It starts paused so the player can look first.
func start_loaded(library: DefLibrary, slot: String, audio_director: AudioDirector) -> String:
	defs = library
	var loaded: Park = SaveStore.open_save(slot, library)
	if loaded == null:
		return SaveStore.last_error if not SaveStore.last_error.is_empty() else "That park could not be loaded."
	return start_loaded_park(library, loaded, audio_director)


## A park that was already read (a named save opened under a key of its own).
## It starts paused.
func start_loaded_park(library: DefLibrary, loaded: Park, audio_director: AudioDirector) -> String:
	defs = library
	if loaded == null:
		return "That park could not be loaded."
	_begin(loaded, audio_director, 0)
	# What was loaded is what is on disk, so nothing is waiting to be saved.
	_mark_saved()
	return ""


func _begin(shown: Park, audio_director: AudioDirector, first_speed: int) -> void:
	# Nothing of another park's engineer work carries over.
	UiEngineerDesk.forget_all()
	UiTestCard.forget_engineered()
	park = shown
	audio = audio_director
	runner.park = park
	runner.speed = first_speed
	view = ParkView.new()
	add_child(view)
	view.show_park(park)
	view.set_quality(UiSettings.graphics)
	tools = ToolHost.new()
	add_child(tools)
	tools.setup(park, view)
	tools.reduce_motion = UiSettings.reduce_motion
	view.camera().reduce_motion = UiSettings.reduce_motion
	tools.is_paused = first_speed == 0
	tools.picked.connect(_on_picked)
	tools.tool_changed.connect(_on_tool_changed)
	tools.notice.connect(_on_notice)
	view.scenery_poked.connect(_on_scenery_poked)
	tools.info_changed.connect(_on_info_changed)
	tools.info_changed.connect(func() -> void: _place_chip_rows.call_deferred())
	tools.undo_changed.connect(_refresh)
	# The engineer's job stands only while it is the newest thing to undo.
	tools.undo_changed.connect(UiEngineerDesk.lose_fixes)
	tools.undo_changed.connect(_count_build)
	tools.action_key.connect(_on_action_key)
	tools.queue_offered.connect(_on_queue_offered)
	tools.ride_connected.connect(_on_ride_connected)
	tools.underground_changed.connect(func(_on: bool) -> void: _refresh_height_chips())
	frame = Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	designer_mode = park.scenario.def != null and park.scenario.def.designer
	hud = UiHud.new()
	hud.designer = designer_mode
	editor_mode = park.scenario.def != null and park.scenario.def.editor
	hud.editor = editor_mode
	hud.action.connect(_on_hud_action)
	hud.speed_chosen.connect(set_speed)
	hud.next_acted.connect(_on_next_acted)
	hud.next_closed.connect(func() -> void: next_watch.dismiss())
	hud.next_located.connect(_locate_next)
	frame.add_child(hud)
	tool_bar = UiToolBar.new()
	tool_bar.confirm_pressed.connect(func() -> void: tools.confirm())
	tool_bar.rotate_pressed.connect(func() -> void: tools.rotate_ghost())
	tool_bar.cancel_pressed.connect(func() -> void: tools.cancel())
	tool_bar.extra_pressed.connect(func() -> void:
		if tools.designing != null:
			tools.designing.confirm_and_edit())
	tool_bar.paint_toggled.connect(func(on: bool) -> void: tools.set_painting(on))
	frame.add_child(tool_bar)
	zone_bar = UiZoneBar.new()
	zone_bar.follow(tool_bar)
	frame.add_child(zone_bar)
	land_bar = UiLandBar.new()
	land_bar.designer = designer_mode or editor_mode
	land_bar.follow(tool_bar)
	frame.add_child(land_bar)
	_height_chips = HBoxContainer.new()
	_height_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_height_chips)
	extras = UiViewExtras.new(view, tools)
	extras.hud = hud
	frame.add_child(extras)
	extras.refresh()
	dock = HBoxContainer.new()
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dock)
	track_panel = UiTrackPanel.new()
	track_panel.tools = tools
	track_panel.park = park
	track_panel.action.connect(_on_track_action)
	track_panel.ride_panel_requested.connect(func(ride_id: int) -> void:
		tools.close_tool()
		open_panel("ride", ride_id))
	track_panel.hint.connect(toast)
	track_panel.fix_requested.connect(fix_and_test)
	track_panel.engineer_requested.connect(engineer_fix)
	track_panel.undo_fix_requested.connect(undo_engineer_fix)
	track_panel.connect_requested.connect(_on_queue_offered)
	track_panel.visible = false
	add_child(track_panel)
	if editor_mode:
		editor = UiEditor.new(self, park, tools)
		editor.leave_requested.connect(func() -> void:
			_closing = true
			leave_requested.emit())
		editor.test_started.connect(func(started: Park) -> void: editor_test_requested.emit(started))
		frame.add_child(editor)
	if designer_mode:
		_save_chip = UiDesignSave.make_button(park, 0, 56.0)
		_save_chip.visible = false
		add_child(_save_chip)
	_last_month = park.clock.month_count()
	# A park that was already won or lost has shown its end card before.
	_end_shown = park.scenario.outcome != ScenarioState.Outcome.PLAYING
	# A won park that was loaded counts too: it may never have been recorded.
	_record_progress()
	UiSettings.apply_audio(audio)
	if audio != null:
		audio.show_park(park)
		audio.set_paused(first_speed == 0)
		audio.set_game_speed(first_speed)
	UiButton.hint_sink = hint
	_ready_done = true
	rebuild_ui()
	frame_start()
	if first_speed > 0:
		toast("Your park is open. Guests are on their way.", 6.0)
	_tell_gate_fee()
	# First Gates shows its step card on top of everything (UX 14).
	if UiTutorial.wanted(park):
		tutorial = UiTutorial.new()
		add_child(tutorial)
		tutorial.bind(self)


## The first time a park with a gate fee opens: one news line, with a tap that
## opens the fee. Once for each park (the park saves it), and once for each screen
## where the park cannot save it (a sandbox or a test that is not told). Not in the
## tutorial, the editor or the track designer.
var _gate_told: bool = false


func _tell_gate_fee() -> void:
	if _gate_told or editor_mode or designer_mode or UiTutorial.wanted(park) or not UiEntranceFee.news_due(park):
		return
	_gate_told = true
	park.submit(ParkArea.hint_told(UiEntranceFee.HINT_ID))
	add_news(UiEntranceFee.news_words(park), true, _open_park)


## How close the park opens, in dp per tile edge (the camera starts at 24).
const START_ZOOM_DP: float = 34.0
## How far inland of the gate the view centers, in tiles: the road, the gate
## and the start path all show.
const START_INLAND_TILES: int = 5
## HUD rows at the top and the tool row at the bottom, in dp, that the opening
## view keeps clear.
const START_TOP_DP: float = 128.0
const START_BOTTOM_DP: float = 76.0


## Opens the camera on the gate and the start path, closer in than the default
## and centered in the part of the screen the HUD leaves free. The camera does
## not save where the player left it, so a loaded park opens the same way.
func frame_start() -> void:
	if view == null or park == null or park.world.width <= 0:
		return
	var rig: CameraRig = view.camera()
	if rig == null or rig.camera() == null or not rig.camera().is_inside_tree():
		return
	var w: World = park.world
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * START_INLAND_TILES
	if designer_mode:
		@warning_ignore("integer_division")
		tile = Vector2i(w.width / 2, w.height / 2)
	tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
	var x: float = tile.x * World.TILE + World.TILE * 0.5
	var z: float = tile.y * World.TILE + World.TILE * 0.5
	var point: Vector3 = Vector3(x, w.ground_at(x, z), z)
	rig.set_zoom(START_ZOOM_DP)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var free_center: Vector2 = Vector2(_safe.get_center().x, (_safe.position.y + UiScale.dp(START_TOP_DP) + _safe.end.y - UiScale.dp(START_BOTTOM_DP)) * 0.5)
	var offset: Vector3 = rig.ground_point(screen * 0.5, point.y) - rig.ground_point(free_center, point.y)
	rig.focus_on(point + offset, true)


func _exit_tree() -> void:
	# The engineer's work and notes belong to this park only.
	UiEngineerDesk.forget_all()
	UiTestCard.forget_engineered()
	# A save that is still writing finishes before the park goes.
	SaveStore.finish_saves()
	if audio != null:
		audio.show_park(null)
	if UiButton.hint_sink.is_valid():
		UiButton.hint_sink = Callable()


# Layout ---------------------------------------------------------------------

## Builds every control for the current window, text size and form. Called at
## the start and when the window, the text size or a setting changes.
func rebuild_ui() -> void:
	if not _ready_done or not is_inside_tree():
		return
	UiScale.measure(get_viewport())
	form = UiScale.form(get_viewport())
	_safe = UiScale.safe_rect(get_viewport())
	frame.position = _safe.position
	frame.size = _safe.size
	var mirror: bool = UiSettings.mirror
	hud.rebuild(form, mirror)
	tool_bar.rebuild(form, mirror)
	tool_bar.visible = false
	_watch_bar_for_speed()
	zone_bar.rebuild(form, mirror)
	land_bar.avoid(hud.speed_panel)
	land_bar.rebuild(form, mirror)
	track_panel.rebuild(form, mirror, _safe)
	tools.set_px_per_dp(UiScale.k)
	if view != null:
		view.camera().px_per_dp = UiScale.k
	_rebuild_height_chips()
	_rebuild_design_chips()
	_rebuild_set_row()
	_set_toast_avoid()
	if editor != null:
		editor.rebuild(Rect2(Vector2.ZERO, _safe.size), form)
	_place_back_chip()
	_rebuild_panels()
	if form == UiScale.Form.WIDE:
		_dock_on_right = true
	_layout_dock()
	_on_tool_changed(tools.tool_name())
	# The ride camera stays open through a change of shape.
	# The cards and sheets that stand over the park come to the new scale where
	# they stand (UiModal, UiBuildSheet; UiConfirm and UiTestCard build again).
	for layer: Control in layers:
		if not is_instance_valid(layer):
			continue
		if layer is UiRideView:
			(layer as UiRideView).relayout()
		elif layer.has_method(&"relayout"):
			layer.call(&"relayout")
		else:
			UiRescale.again(layer)
	_refresh()
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.relayout()


func _layout_dock() -> void:
	var width: float = PHONE_PANEL_DP
	if form == UiScale.Form.TALL:
		width = FOLD_PANEL_DP
	elif form == UiScale.Form.WIDE:
		width = WIDE_PANEL_DP
	# Bigger text needs a wider panel (UX 8.1 gives 380 dp for the phone).
	var ts: float = UiScale.text_scale
	if form == UiScale.Form.COMPACT:
		if ts >= 1.5:
			width = 380.0
	elif ts >= 1.5:
		width += 60.0 if ts < 1.75 else (100.0 if ts < 2.0 else 140.0)
	dock.add_theme_constant_override(&"separation", roundi(UiScale.dp(6.0)))
	var vertical: bool = form != UiScale.Form.COMPACT
	if vertical != (dock is VBoxContainer):
		var fresh: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
		fresh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for panel: UiInfoPanel in panels:
			panel.reparent(fresh, false)
		dock.queue_free()
		dock = fresh
		add_child(dock)
	var margin: float = UiScale.dp(6.0)
	var side_right: bool = _dock_on_right
	var w: float = UiScale.dp(width)
	# The panels' own width comes first. A container never shrinks back by
	# itself: if the dock is sized while a panel still holds the width of the
	# last shape (the cover's 320 dp is 1004 px), the dock grows to that and
	# stays there when the screen goes back to the inner shape.
	for panel2: UiInfoPanel in panels:
		panel2.custom_minimum_size.x = w
		panel2.size_flags_horizontal = Control.SIZE_FILL
		panel2.size.x = w
	dock.custom_minimum_size = Vector2.ZERO
	dock.size = Vector2(w, _safe.size.y - margin * 2.0)
	dock.position = Vector2(_safe.end.x - w - margin if side_right else _safe.position.x + margin, _safe.position.y + margin)
	_dock_width_px = w
	dock.visible = _dock_wanted()
	_update_free_view()


var _dock_on_right: bool = false
## The top of the tool bar and the chip rows over it, in pixels, or -1 while a
## tool has not been laid out. The free view of a placed design ends there.
var _tool_free_bottom: float = -1.0
## Which panel asked for each box (layer instance id to panel). A panel made
## again for a new screen shape cannot be freed while a box it opened is on
## screen, because the box's buttons act through it. Such a panel waits in
## _retired, out of the dock; _successor says which panel replaced it.
var _layer_owner: Dictionary[int, int] = {}
var _retired: Array[UiInfoPanel] = []
var _successor: Dictionary[int, int] = {}
## The docked panel's width in pixels. A dock that is still holding a closing
## panel can be wider for a frame, so nothing reads dock.size.x for this.
var _dock_width_px: float = 0.0


## While a ghost is placed (a ready made coaster, a ride being moved) the
## message line is one line, with "..." at its end when it is too long, and the
## ghost starts clear of it. The whole text stays under the bell.
func _fit_message_line(one_line: bool) -> void:
	if hud.toast_label == null:
		return
	hud.toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF if one_line else TextServer.AUTOWRAP_WORD_SMART
	hud.toast_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS if one_line else TextServer.OVERRUN_NO_TRIMMING


func _update_free_view() -> void:
	if tools == null:
		return
	_fit_message_line(tools.designing != null and not track_panel.visible)
	if track_panel.visible:
		tools.set_free_view(track_panel.free_view())
		hud.set_free_rect(track_panel.free_view())
		return
	var rect: Rect2 = _safe
	if not panels.is_empty():
		var covered: float = _dock_width_px + UiScale.dp(12.0)
		if _dock_on_right:
			rect.size.x -= covered
		else:
			rect.position.x += covered
			rect.size.x -= covered
		# A dock wider than the screen leaves no room, not a negative one.
		rect.size = rect.size.max(Vector2.ZERO)
	var fit: Rect2 = rect
	var design: DesignTool = tools.designing
	var exact: bool = false
	if hud.toast_panel != null and not hud.toast_panel.visibility_changed.is_connected(_update_free_view):
		hud.toast_panel.visibility_changed.connect(_update_free_view)
	if design != null and _tool_free_bottom > 0.0 and tool_bar.visible:
		# A ghost is placed in the gap between the top rows and the bar's top,
		# so no row or strip lies over it (UX 5.10).
		var top: float = fit.position.y
		if hud.visible:
			top = maxf(top, hud.top_end() + UiScale.dp(4.0))
			if hud.toast_panel != null and hud.toast_panel.visible and hud.toast_panel.modulate.a > 0.0:
				hud.place_toast()
				top = maxf(top, hud.toast_panel.get_global_rect().end.y + UiScale.dp(4.0))
		var bottom: float = minf(fit.end.y, _tool_free_bottom)
		if bottom - top > UiScale.dp(60.0):
			fit = Rect2(fit.position.x, top, fit.size.x, bottom - top)
			exact = true
	tools.set_free_view(fit)
	hud.set_free_rect(rect)
	if exact:
		design.use_exact_view()


## The messages at the top of the screen wait while they would lie under the
## tool bar or the chip rows over it.
## The speed buttons stand above the tool bar when it is taller than one row.
func _watch_bar_for_speed() -> void:
	for c: Control in tool_bar.watched():
		if c != null and is_instance_valid(c) and not c.item_rect_changed.is_connected(_speed_clear_soon):
			c.item_rect_changed.connect(_speed_clear_soon)
	if not tool_bar.visibility_changed.is_connected(_speed_clear_soon):
		tool_bar.visibility_changed.connect(_speed_clear_soon)
	_speed_clear_soon()


func _speed_clear_soon() -> void:
	if is_inside_tree() and not _speed_clear_queued:
		_speed_clear_queued = true
		_speed_clear.call_deferred()


var _speed_clear_queued: bool = false


func _speed_clear() -> void:
	_speed_clear_queued = false
	if hud == null or tool_bar == null or frame == null:
		return
	hud.clear_of(tool_bar.low_top(frame.get_global_rect()) if tool_bar.visible else -1.0)


func _set_toast_avoid() -> void:
	var list: Array[Control] = tool_bar.solid_parts()
	for row: Control in [_height_chips, _design_chips, _set_row]:
		if row != null and is_instance_valid(row):
			list.append(row)
	# The Land tool's chip rows too: a message line never lies over them.
	if land_bar != null:
		list.append_array(land_bar.rows())
	if zone_bar != null and zone_bar.row() != null:
		list.append(zone_bar.row())
	hud.avoid = list


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			save_if_changed()
		NOTIFICATION_PREDELETE:
			for waiting: UiInfoPanel in _retired:
				if is_instance_valid(waiting):
					waiting.free()
			_retired.clear()
	# Android Back is not handled here. The app shell gets it and calls
	# handle_back() once (a second call would undo the first).


# The frame -------------------------------------------------------------------

func _process(delta: float) -> void:
	if park == null or _closing:
		return
	var events: Array[Dictionary] = runner.advance(delta)
	view.update_view(runner.fraction(), events, delta)
	var rig: CameraRig = view.camera()
	if audio != null and rig != null:
		audio.set_ride_view(view.is_riding(), view.ride_camera().eye().origin, view.ride_camera().speed_mps, view.ride_camera().ride_id)
		audio.update_audio(events, rig.focus, rig.zoom_dp, delta)
	if not events.is_empty():
		_take_events(events)
	_work_engineer()
	hud.toast_covered = has_layer()
	hud.tick_toast(delta)
	_update_next()
	_watch_cash()
	_poll_background_save()
	_build_autosave()
	_timer += delta
	if _timer >= REFRESH_S:
		_timer = 0.0
		_refresh()
		_slow_checks()


func _unhandled_input(event: InputEvent) -> void:
	if tools == null or _closing:
		return
	if event is InputEventKey:
		var key: InputEventKey = event
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE and not layers.is_empty():
			handle_back()
			get_viewport().set_input_as_handled()
			return
	tools.handle_input(event)


## The repair a failed test offers (TrackArea.repair): runs it as one undo step,
## then starts a new test at once, at 1x when the game was paused. A test that
## fails again brings its own repair, or none.
func fix_and_test(ride_id: int) -> void:
	var fix: Dictionary = TrackArea.repair(park, ride_id)
	if fix.is_empty():
		return
	var done: CommandResult = tools.run(fix["command"], str(fix["label"]), ride_id)
	if not done.ok:
		toast(ToolText.reason(park, done))
		return
	var test: CommandResult = park.execute(RideArea.ride_test(ride_id, false))
	if not test.ok:
		toast(ToolText.reason(park, test))
		return
	if runner.speed == 0:
		set_speed(1)
	toast("%s. Testing again." % str(fix["label"]))
	next_watch.poke()


# The park engineer -----------------------------------------------------------

## Rides the engineer just fixed, whose test result card this screen shows
## when the builder is not open to show it.
var _engineered_rides: Array[int] = []
## Rides whose test just failed: the engineer's search runs for them from now,
## a slice each frame, until it has a plan or none.
var _engineer_looking: Array[int] = []


## One frame's share of every search that waits: 6 ms, and 12 ms while a failed
## card is open and no tool is in use (the player is only waiting for it).
func _work_engineer() -> void:
	if _engineer_looking.is_empty() or park == null:
		return
	var waiting: bool = tools.tool_name().is_empty() and _failed_card_open()
	for i: int in range(_engineer_looking.size() - 1, -1, -1):
		var id: int = _engineer_looking[i]
		if UiEngineerDesk.state(park, id) != UiEngineerDesk.State.LOOKING:
			_engineer_looking.remove_at(i)
			continue
		UiEngineerDesk.work(park, id, false, UiEngineerDesk.FAST_SLICE_US if waiting else UiEngineerDesk.SLICE_US)
		break


func _failed_card_open() -> bool:
	for layer: Control in layers:
		if is_instance_valid(layer) and layer is UiTestCard and (layer as UiTestCard).offer != null:
			return true
	return false


## The hint line while an engineered ride is under test and nothing else is
## said: that the test runs, and how long the track is.
func _testing_line() -> Dictionary:
	if has_layer() or park == null:
		return {}
	var ready_line: Dictionary = ready_way.testing_line(park)
	if not ready_line.is_empty():
		return ready_line
	for id: int in _engineered_rides:
		var ride: Ride = park.rides.ride(id)
		if ride != null and ride.track != null and ride.state == Ride.State.TESTING:
			return {"id": "testing:%d" % id, "text": "Testing %s. The track has %d pieces." % [ride.name, ride.track.segments.size()],
				"button": "", "action": "", "target": id, "def": "", "stage": 3}
	return {}


## The engineer's plan (UiEngineerDesk) as one action and one undo, then a
## new test at once, at 1x when the game was paused. A toast says what was
## done and what it cost.
func engineer_fix(ride_id: int) -> void:
	var the_plan: Dictionary = UiEngineerDesk.plan(park, ride_id)
	if the_plan.is_empty():
		var why: String = UiEngineerDesk.why(park, ride_id)
		toast(why if not why.is_empty() else UiEngineerWords.STALE)
		return
	# A plan is for the track and the money as they were: when either changed it
	# is refused, and the engineer looks again.
	var checked: CommandResult = park.check(the_plan["command"])
	if not checked.ok and checked.error == "engineer_stale":
		UiEngineerDesk.forget(ride_id)
		if not _engineer_looking.has(ride_id):
			_engineer_looking.append(ride_id)
		toast(UiEngineerWords.STALE)
		return
	var done: CommandResult = tools.run(the_plan["command"], "Park engineer", ride_id)
	if not done.ok:
		toast(ToolText.reason(park, done))
		UiEngineerDesk.forget(ride_id)
		return
	# The job is one undo step now, the newest: Undo the fix takes all of it back.
	UiEngineerDesk.note_fix(park, ride_id, int(the_plan.get("cost", 0)), int(the_plan.get("fee", 0)), UiEngineerDesk.fee_back_of(done))
	var lines: PackedStringArray = UiEngineerDesk.lines(the_plan, true)
	var test: CommandResult = park.execute(RideArea.ride_test(ride_id, false))
	if not test.ok:
		toast(ToolText.reason(park, test))
		return
	UiTestCard.note_engineered(park, ride_id, lines)
	UiEngineerDesk.note_calmed(park, ride_id)
	if not _engineered_rides.has(ride_id):
		_engineered_rides.append(ride_id)
	if runner.speed == 0:
		set_speed(1)
	toast(UiEngineerWords.done(park, lines, int(the_plan.get("cost", 0))), 6.0)
	next_watch.poke()


## Undo the fix: the engineer's whole job taken back in one step, only while it
## is still the newest thing to undo (UiEngineerDesk.fix_of). A test the job
## started is stopped first, since a track cannot change under a train that runs.
## Every cent comes back, the fee too, like any undo.
func undo_engineer_fix(ride_id: int) -> void:
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null or UiEngineerDesk.fix_of(park, ride_id).is_empty():
		toast(UiEngineerWords.UNDO_GONE)
		return
	# Asked before the test is stopped, so a refusal does not cost the test.
	if not tools.can_undo():
		toast(UiUndoState.OTHER_RIDE)
		return
	if ride.state == Ride.State.TESTING:
		var stopped: CommandResult = park.execute(RideArea.ride_close(ride_id))
		if not stopped.ok:
			toast(ToolText.reason(park, stopped))
			return
	tools.undo()
	# A taken back job leaves the stack: its entry is gone with it.
	if UiEngineerDesk.fix_of(park, ride_id).is_empty():
		UiTestCard.engineered.erase(ride_id)
		UiTestCard.engineered_keys.erase(ride_id)
		_engineered_rides.erase(ride_id)
		UiEngineerDesk.forget(ride_id)
		toast(UiEngineerWords.UNDO_DONE, 5.0)
	next_watch.poke()


## Fix it myself from outside the builder: opens it with the piece in view
## and marked, and says the reason in one line.
func fix_myself(ride_id: int) -> void:
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		return
	var segment: int = UiTestCard.piece_to_show(park, ride)
	for open_one: UiInfoPanel in panels.duplicate():
		close_panel(open_one)
	if tools.track == null or tools.track.ride_id != ride_id:
		# The track alone, also for a ride with no gates yet.
		tools.edit_track(ride_id, false)
	track_panel.show_piece(ride_id, segment)
	var reason: String = UiEngineerWords.myself_line(ride) if ride.track == null or ride.track.test_state != TrackRide.TestState.PASSED else UiEngineerWords.CALM_MYSELF
	# The builder's own strip says it too, on its main line, until the track changes.
	toast(reason, 6.0)


## A ride the engineer fixed has its test result shown here when the builder
## is not open (the builder shows it itself).
func _watch_engineered() -> void:
	for i: int in range(_engineered_rides.size() - 1, -1, -1):
		var id: int = _engineered_rides[i]
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.track == null:
			_engineered_rides.remove_at(i)
			UiTestCard.engineered.erase(id)
			UiTestCard.engineered_keys.erase(id)
			continue
		var state: int = ride.track.test_state
		if state != TrackRide.TestState.PASSED and state != TrackRide.TestState.FAILED:
			continue
		_engineered_rides.remove_at(i)
		if track_panel != null and track_panel.visible:
			continue
		_show_result_card(ride)


func _show_result_card(ride: Ride) -> void:
	var card: UiTestCard = UiTestCard.new(park, ride, form == UiScale.Form.TALL)
	card.ride_it_requested.connect(func(id: int) -> void: open_panel("ride", id))
	card.open_requested.connect(func(id: int) -> void:
		var opened: CommandResult = park.execute(RideArea.ride_open(id))
		toast(ToolText.reason(park, opened) if not opened.ok else "%s is open." % ride.name))
	card.panel_requested.connect(func(id: int) -> void: open_panel("ride", id))
	card.show_piece_requested.connect(func(id: int, _segment: int) -> void: fix_myself(id))
	card.fix_requested.connect(fix_and_test)
	card.engineer_requested.connect(engineer_fix)
	card.undo_fix_requested.connect(undo_engineer_fix)
	card.myself_requested.connect(func(id: int, _segment: int) -> void: fix_myself(id))
	card.connect_requested.connect(_on_queue_offered)
	add_layer(card)


# The next step line -----------------------------------------------------------

## True when a new line must wait: a finger on the park, a tool, a card or
## sheet, or the tutorial.
func _next_busy() -> bool:
	return tools.gestures.is_busy() or not tools.tool_name().is_empty() or has_layer() or tutorial != null


func _update_next() -> void:
	if hud == null or hud.next_line == null:
		return
	if volatile or test_mode:
		hud.show_next({})
		return
	next_watch.enabled = UiSettings.show_next_steps
	_next_step = next_watch.update(park, next_clock.call() if next_clock.is_valid() else Time.get_ticks_msec(), _next_busy())
	# "Try 2x" is no use to a player who is already fast, and a pause is a choice.
	if str(_next_step.get("id", "")) == "faster" and runner.speed != 1:
		_next_step = {}
	hud.show_next(_next_step if not _next_step.is_empty() else _testing_line())


func _on_next_acted() -> void:
	act_on_step(_next_step)


## Runs the button of a step (the line or the bell's first row). The words
## NextStep.act gives back are things only the screen can do.
func act_on_step(step: Dictionary) -> void:
	if step.is_empty():
		return
	var said: String = NextStep.act(step, tools)
	next_watch.poke()
	match said:
		"":
			pass
		"build":
			_open_build()
		"finance":
			open_manage("finance")
		"paths":
			_open_paths()
		"ready":
			open_ready_coasters()
		"faster":
			set_speed(2)
		"panel":
			open_panel("ride", int(step.get("target", 0)))
		"speed":
			if runner.speed == 0:
				set_speed(1)
		"land":
			tools.start_land()
		_:
			if said.begins_with("manage:"):
				open_manage(said.trim_prefix("manage:"))
			else:
				toast(said)


## A tap on the line's text moves the camera to the ride it names.
func _locate_next() -> void:
	var r: Ride = park.rides.ride(int(_next_step.get("target", 0)))
	if r != null and view.camera() != null:
		view.camera().focus_on(park.rides.position_of(park, r))


## Prices are set in the panels, so when a panel covers the HUD's cash it shows
## the cash itself.
func _show_cash_in_panels() -> void:
	var cash_button: UiButton = hud.cash_button
	var covered: bool = false
	if cash_button != null and cash_button.is_visible_in_tree() and dock != null and dock.visible:
		var dock_rect: Rect2 = Rect2(dock.global_position, Vector2(_dock_width_px, dock.size.y))
		covered = dock_rect.intersects(cash_button.get_global_rect())
	var text: String = UiKit.money_whole(park.finance.cash) if covered and park.finance.enabled else ""
	for panel: UiInfoPanel in panels:
		panel.set_cash(text)


## Updates every number a few times a second.
## Whether a press on Undo would work, and if not what to do (UiUndoState).
var _undo_state: UiUndoState = UiUndoState.new()


## How many refreshes ran, for tests/ui/bench_track_tap.gd.
static var stat_refreshes: int = 0


func _refresh() -> void:
	if park == null or hud == null:
		return
	stat_refreshes += 1
	_show_cash_in_panels()
	_watch_engineered()
	var goal: Dictionary = park.scenario.objective(park) if park.scenario.has_objective() else {}
	var goal_text: String = ""
	var goal_sub: String = ""
	if not goal.is_empty():
		# A coaster goal alone says how many types count, the goal page says which.
		goal_text = UiText.goal_chip_line(park, goal)
		goal_sub = str(goal.get("deadline", ""))
	var undo_now: Dictionary = _undo_state.state(tools, park)
	if not bool(undo_now["ok"]) and ready_way.closable_for_undo(self) != 0:
		undo_now = {"ok": true, "reason": ""}
	hud.show_numbers({
		"money_on": park.finance.enabled, "cash": park.finance.cash, "guests": park.guests.in_park,
		"date": UiKit.short_date(park.clock), "phase": _phase_id(), "rating": park.rating.value if park.rating.live else -1, "goal": goal_text, "goal_sub": goal_sub,
		"speed": runner.speed, "can_undo": bool(undo_now["ok"]), "undo_reason": str(undo_now["reason"]), "unread": _unread,
		"weather": UiHud.weather_data(park),
	})
	track_panel.speed_running = runner.speed > 0
	if editor != null:
		editor.refresh()
	if designer_mode:
		_designer_step()
	if track_panel.visible:
		track_panel.request_refresh()
	for panel: UiInfoPanel in panels.duplicate():
		if panel.gone():
			close_panel(panel)
		else:
			panel.refresh()
	_update_cash_chip()


func _slow_checks() -> void:
	_tell_broken()
	var month: int = park.clock.month_count()
	if month != _last_month:
		_last_month = month
		autosave_now()
	if park.scenario.milestones_done.count(true) > _milestones_noted:
		_record_progress()
	if park.scenario.has_objective() and park.scenario.outcome != ScenarioState.Outcome.PLAYING and not _end_shown:
		# First Gates: the win counts and is saved at once; its card waits
		# for the tutorial's last card (UX 14).
		if tutorial != null and is_instance_valid(tutorial) and tutorial.holds_end_card():
			if not _win_kept:
				_win_kept = true
				_record_progress()
				autosave_now()
			return
		_end_shown = true
		_record_progress()
		if park.scenario.outcome == ScenarioState.Outcome.WON and is_inside_tree() and view != null:
			_win_moment()
		else:
			_show_end_card()


## Rides that have had their first opening, so the happy moment comes once.
var _celebrated: Dictionary[int, bool] = {}
## The win was counted and saved while the tutorial's cards still showed.
var _win_kept: bool = false
## The park's own celebration has been started (the scenario.won event does it).
var _win_celebrated: bool = false
## The speed the park had when the win moment began, for the card to give back.
var _win_resume: int = -1
## True during the win moment. Back then means "go on", not the pause menu.
var _win_active: bool = false
var _win_skipped: bool = false
## A snapshot of the park at its best moment, for the win card.
var _win_picture: Texture2D = null
var _test_celebrated: Dictionary[int, bool] = {}
var _joined_celebrated: Dictionary[int, bool] = {}


func _take_events(events: Array[Dictionary]) -> void:
	for e: Dictionary in events:
		var kind: String = str(e.get("kind", ""))
		var data: Dictionary = e.get("data", e)
		# The engineer starts looking the moment a test fails, not when the card
		# opens, even when the news is muted.
		if kind == "ride.test_failed":
			var failed_id: int = int(data.get("ride", 0))
			if not _engineer_looking.has(failed_id):
				_engineer_looking.append(failed_id)
		# A ready made coaster on its way to opening says its own words.
		if ready_way.on_event(self, kind, data):
			continue
		# Pause on breakdown (DESIGN 21.5) works even when the news is muted.
		if kind == "ride.broke" and UiSettings.pause_on_breakdown and runner.speed > 0:
			set_speed(0)
			var broke: Ride = park.rides.ride(int(data.get("ride", 0)))
			toast("%s broke down. The game is paused." % (broke.name if broke != null else "A ride"), 6.0)
		if UiNewsKinds.is_muted(kind):
			# Muting silences the news line. The cash chip stays all the same.
			continue
		match kind:
			"ride.broke":
				var r: Ride = park.rides.ride(int(data.get("ride", 0)))
				if r != null:
					add_news(UiNewsWords.broke(r.name, park.clock.tick), true)
			"ride.test_passed":
				var r2: Ride = park.rides.ride(int(data.get("ride", 0)))
				if r2 != null:
					add_news(UiNewsWords.test_passed(r2.name, park.clock.tick), false)
					# The first pass of each coaster is a happy moment.
					if not _test_celebrated.has(r2.id):
						_test_celebrated[r2.id] = true
						hud.celebrate("%s passed its test. It is ready to open." % r2.name)
			"ride.test_failed":
				var r3: Ride = park.rides.ride(int(data.get("ride", 0)))
				if r3 != null:
					add_news(UiNewsWords.test_failed(r3.name), true, open_panel.bind("ride", r3.id))
			"ride.crashed":
				_on_crash(data)
			"ride.cut_off":
				var cut_id: int = int(data.get("ride", 0))
				var cut: Ride = park.rides.ride(cut_id)
				if cut != null:
					var cut_text: String = ToolText.ride_cut_off_news(cut.name, str(data.get("problem", "")), int(data.get("station", 0)))
					add_news("%s Tap to see." % cut_text, true, open_panel.bind("ride", cut_id))
			"fireworks.started":
				add_news("The fireworks have started: %s." % str(data.get("name", "")), runner.speed <= 1)
				if runner.speed > 1:
					toast("Fireworks! Tap to watch at 1x.", 8.0, func() -> void:
						if runner.speed > 1:
							set_speed(1))
			"fireworks.cancelled":
				add_news(str(data.get("text", "Tonight's fireworks could not run.")), true)
			"vip.announced":
				add_news("A VIP is coming to your park soon. Tap to see the wishes.", true, open_manage.bind("vip"))
			"vip.arrived":
				add_news("The VIP is here. Tap to see the wishes.", true, open_manage.bind("vip"))
			"vip.cancelled":
				add_news("The VIP visit is off.", true)
			"vip.left":
				add_news(_vip_verdict(int(data.get("met", 0)), (data.get("demands", []) as Array).size()), true, open_manage.bind("vip"))
			"ride.dropped", "stall.dropped":
				# A saved ride or stall this version no longer has: the sim removed it and refunded the cost.
				var gone_name: String = str(data.get("name", "A ride" if kind == "ride.dropped" else "A stall"))
				var refund: int = int(data.get("refund", 0))
				var line: String = "%s could not be loaded, so it was removed." % gone_name
				if refund > 0:
					line += " You got %s back." % UiKit.money_whole(refund)
				add_news(line, true)
				toast(line, 8.0)
			"ride.trains_cut":
				# A save of an older build had more trains than fit: the load took some off.
				var cut_line: String = trains_cut_words(str(data.get("name", "A ride")), int(data.get("left", 0)), int(data.get("trains", 0)), int(data.get("refund", 0)))
				add_news(cut_line, true)
				toast(cut_line, 8.0)
			"scenario.won":
				view.celebrate()
				_win_celebrated = true
				add_news("You won. %s" % UiCampaignBook.goal_long(park.scenario.def), false)
			"scenario.lost":
				add_news("The goal was missed. %s" % str(data.get("text", "")), false)
			"scenario.milestone":
				add_news("Done: %s" % UiCampaignBook.milestone_words(park.scenario.def, int(data.get("index", -1)), str(data.get("text", ""))), true)
				if audio != null:
					audio.play_ui("cash")
			"ride.opened":
				# The first time a ride opens is a happy moment. After that it is news.
				var opened: Ride = park.rides.ride(int(data.get("ride", 0)))
				if opened != null:
					var first: bool = not _celebrated.has(opened.id)
					_celebrated[opened.id] = true
					if first:
						hud.celebrate("%s is open! Guests can ride it now." % opened.name)
					add_news(UiNewsWords.opened(opened.name, park.clock.tick), false)
			"park.research_done":
				add_news(UiNewsWords.research_done(str(data.get("name", "an item")), park.clock.tick), true)
			"park.rating_live":
				# Said once in a park, when the park rating starts to count.
				add_news(str(data.get("text", "")), false)
			"park.award":
				add_news(UiNewsWords.award(str(data.get("kind", "award")), str(data.get("name", "")), str(data.get("text", ""))), true)
			"world.item_broken":
				_broken.add(int(data.get("node", 0)) * 4 + int(data.get("edge", 0)), park.clock.tick)
			"finance.cash_negative":
				# Every month end below zero says how many are left; a tap opens
				# the way out. The month end that loses the park says nothing
				# here: the loss does.
				if int(data.get("left", -1)) != 0:
					add_news(UiCashWatch.warning_line(park), true, open_cash_card)
			"world.scenery_built":
				# The first sign of a run offers its box, once.
				if str(data.get("def", "")) == "text_sign" and not UiSignSheet.offered:
					UiSignSheet.offered = true
					_offer_sign_box.call_deferred(int(data.get("id", 0)))
			"park.record":
				add_news(str(data.get("text", "")), true, open_manage.bind("records"))
				# The first record of a park also says where the page is, once.
				if UiFeatureGate.records_are_new(park) and str(data.get("kind", "")) == str(park.records.entries[0]["kind"]):
					add_news(UiFeatureGate.RECORDS_NEWS, false, open_manage.bind("records"))
			"finance.month_closed":
				# The busy park hint, once for each park (the park remembers it, saved).
				if UiFeatureGate.busy_park_hint_due(park):
					park.submit(ParkArea.hint_told(UiFeatureGate.BUSY_HINT_ID))
					add_news(UiFeatureGate.BUSY_PARK_HINT, true, _on_panel_request.bind("staff_page", 0))
				add_news(UiNewsWords.month_closed(int(data.get("month", 0)), int(data.get("profit", 0))), false)
				# A month that lost money with little cash left: one calm line.
				var hint: String = UiCashWatch.early_hint(park)
				if not hint.is_empty():
					add_news(hint, true, open_manage.bind("finance"))
					# One cash line a month: the low cash line waits for the next.
					_cash_month = park.clock.month_count()
				# What first shows in the month that begins now (UiFeatureGate), said once.
				for line: String in UiFeatureGate.news_at_month_end(park):
					add_news(line, false)


## The VIP's verdict in words. The effect is DESIGN 7.19.
static func _vip_verdict(met: int, wishes: int) -> String:
	if met >= wishes:
		return "The VIP loved your park. More guests will come for a while."
	if met == 0:
		return "The VIP left unhappy. Fewer guests will come for a while."
	return "The VIP has left. %d of %d wishes came true." % [met, wishes]


## Once a day, looks at the cash. When it is low and the bank would still lend,
## says so once a month, with a tap that opens the loan controls. Never borrows.
func _watch_cash(force: bool = false) -> void:
	if park == null:
		return
	var day: int = park.clock.day_count()
	if day == _cash_day and not force:
		return
	_cash_day = day
	var month: int = park.clock.month_count()
	if month == _cash_month:
		return
	var line: String = UiCashWatch.words(park)
	if line.is_empty():
		return
	_cash_month = month
	add_news(line, true, open_manage.bind("finance"))


## The chip that stays while cash is below zero or a month end below zero
## still counts, in the bottom row after Undo, Park and Views (the rows at the
## top are full on a phone). A tap opens the cash card.
var _cash_chip: UiButton = null
## The chip stays this long after the last time it was warranted.
const CASH_CHIP_HOLD_MS: int = 3000
var _cash_on_ms: int = 0


## The clock of the screen in ms. The flicker recorder and tests set next_clock.
func _now_ms() -> int:
	return int(next_clock.call()) if next_clock.is_valid() else Time.get_ticks_msec()


## The row the chip sits in, or null before the HUD is built.
func _cash_chip_row() -> Container:
	var views: Control = hud.buttons.get(&"views") as Control if hud != null else null
	if views != null and is_instance_valid(views) and views.get_parent() is Container:
		return views.get_parent() as Container
	return null


func _update_cash_chip() -> void:
	if park == null or hud == null:
		return
	var row: Container = _cash_chip_row()
	if row == null:
		return
	var on: bool = UiCashWatch.warning_on(park) and not designer_mode and (editor == null)
	if on:
		_cash_on_ms = _now_ms()
	elif not designer_mode and editor == null and _cash_chip != null and is_instance_valid(_cash_chip) and _cash_chip.visible and _now_ms() - _cash_on_ms < CASH_CHIP_HOLD_MS:
		# Cash went above zero for a moment: the chip stays, as it is, so a
		# balance that crosses zero back and forth does not blink it.
		return
	if not on:
		if _cash_chip != null and is_instance_valid(_cash_chip):
			_cash_chip.visible = false
		if tool_bar != null:
			tool_bar.make_room(0.0)
		return
	# The HUD frees its rows when it is built again: the chip comes back.
	if _cash_chip == null or not is_instance_valid(_cash_chip) or _cash_chip.get_parent() != row:
		if _cash_chip != null and is_instance_valid(_cash_chip):
			_cash_chip.queue_free()
		_cash_chip = UiKit.button(UiCashWatch.chip_words(park), UiButton.Look.NORMAL, &"warn", 120.0, 56.0)
		_cash_chip.name = &"CashChip"
		_cash_chip.tone = &"white"
		_cash_chip.inline = true
		_cash_chip.size_flags_vertical = Control.SIZE_SHRINK_END
		_cash_chip.pressed.connect(open_cash_card)
		row.add_child(_cash_chip)
	_cash_chip.visible = true
	var words: String = UiCashWatch.chip_words(park)
	if _cash_chip.label != words:
		_cash_chip.label = words
	_cash_chip.tooltip_text = UiCashWatch.warning_line(park)
	# The tool strip starts after the chip, not over it.
	if tool_bar != null:
		var chip_w: float = maxf(_cash_chip.size.x, _cash_chip.get_combined_minimum_size().x)
		tool_bar.make_room(chip_w + UiScale.dp(8.0))


## The cash card: the warning in words and up to three steps out, each a tap
## that opens the right page.
func open_cash_card() -> void:
	if park == null:
		return
	var card: UiModal = UiModal.new(460.0)
	card.avoid_hinge = true
	card.add_title("Cash")
	var row: HBoxContainer = UiKit.hbox(10.0)
	var sign_icon: UiIconView = UiIconView.new(&"warn", 32.0)
	sign_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(sign_icon)
	var line: String = UiCashWatch.warning_line(park)
	var words: Label = UiKit.label(line if not line.is_empty() else "Cash is fine.", 16.0, UiPal.INK, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	card.body.add_child(row)
	# Up to three ways out, biggest first.
	var steps: Array[Dictionary] = UiCashWatch.steps(park)
	if steps.is_empty():
		card.body.add_child(UiKit.label("Close rides that lose money, or let go of staff the park does not need.", 14.0))
	# The steps wrap at any text size: the room is the card's width less its
	# padding and the step's icon.
	var screen_w: float = UiScale.safe_rect(get_viewport()).size.x if is_inside_tree() else UiScale.dp(476.0)
	var room: float = minf(UiScale.dp(460.0), screen_w - UiScale.dp(16.0)) - UiScale.dp(32.0 + 36.0)
	for step: Dictionary in steps:
		var button: UiButton = UiKit.button(str(step["text"]), UiButton.Look.NORMAL, _step_icon(str(step["open"])), 200.0, 56.0)
		button.align_left = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiKit.fit_wrapped(button, room)
		button.pressed.connect(func() -> void:
			card.close()
			_open_cash_step(step))
		card.body.add_child(button)
	add_layer(card)


static func _step_icon(open: String) -> StringName:
	match open:
		"staff":
			return &"staff"
		"ride":
			return &"coaster"
		"stall":
			return &"cash"
	return &"cash"


func _open_cash_step(step: Dictionary) -> void:
	match str(step["open"]):
		"finance":
			open_manage("finance")
		"staff":
			open_manage("staff")
		"ride":
			open_panel("ride", int(step["id"]))
		"stall":
			open_panel("stall", int(step["id"]))


## A crash with riders stops the clock and shows the place (DESIGN 9.12).
## An empty train only makes news. A crash in a test also gets the news line
## of the failed test, so it adds nothing here.
func _on_crash(data: Dictionary) -> void:
	var r: Ride = park.rides.ride(int(data.get("ride", 0)))
	if r == null or bool(data.get("test", false)):
		return
	if not bool(data.get("pause", false)):
		add_news("An empty train crashed on %s. It needs a new test." % r.name, true)
		return
	add_news(str(data.get("text", "%s crashed." % r.name)), false)
	toast(str(data.get("text", "%s crashed." % r.name)), 10.0)
	if runner.speed > 0:
		_speed_before_menu = runner.speed
		set_speed(0)
	if data.get("pos") is Vector3 and view.camera() != null:
		view.camera().focus_on(data["pos"])


## What the news says when a load took trains off a coaster: how many fit, how
## many came off, and the money back when there is some (refund in cents).
static func trains_cut_words(ride_name: String, left: int, cut: int, refund: int) -> String:
	var room: String = "no room for a train" if left <= 0 else ("room for %d train%s" % [left, "" if left == 1 else "s"])
	var took: String = "%d was" % cut if cut == 1 else "%d were" % cut
	var line: String = "%s has %s, so %s taken off." % [ride_name, room, took]
	if refund > 0:
		line += " You got %s back." % UiKit.money_whole(refund)
	return line


## A news line. on_tap, when given, runs when the player taps the line in the
## News list or its toast.
func add_news(text: String, toast_it: bool, on_tap: Callable = Callable()) -> void:
	_news.push_front(text)
	_news_taps.push_front(on_tap)
	if _news.size() > NEWS_KEPT:
		_news.resize(NEWS_KEPT)
		_news_taps.resize(NEWS_KEPT)
	_unread += 1
	if toast_it and hud != null:
		hud.show_toast(text, 4.0, on_tap, false)


func toast(text: String, seconds: float = 4.0, on_tap: Callable = Callable()) -> void:
	if hud != null:
		hud.show_toast(text, seconds, on_tap)


# Speed and saving -------------------------------------------------------------

func set_speed(speed: int) -> void:
	runner.speed = speed
	tools.is_paused = speed == 0
	if audio != null:
		audio.set_paused(speed == 0)
		audio.set_game_speed(speed)
	_refresh()


func toggle_pause() -> void:
	if runner.speed > 0:
		_speed_before_menu = runner.speed
		set_speed(0)
	else:
		set_speed(maxi(1, _speed_before_menu))


## True when this park may be written to disk: saving is on and it is not an
## editing session or a test play.
func _may_save() -> bool:
	return saving_enabled and not volatile


## The Back to editor chip of a test play.
var _back_chip: UiButton = null


## Back to editor sits in the HUD's second row, left of the goal.
func _place_back_chip() -> void:
	if not test_mode or hud == null or hud._below == null:
		return
	if _back_chip != null and is_instance_valid(_back_chip):
		_back_chip.queue_free()
	_back_chip = UiKit.button("Back to editor" if UiScale.text_scale <= 1.25 else "Editor", UiButton.Look.PRIMARY, &"back", 160.0 if UiScale.text_scale <= 1.25 else 120.0, 48.0)
	_back_chip.tooltip_text = "Back to the scenario editor"
	_back_chip.pressed.connect(func() -> void:
		_closing = true
		test_back_requested.emit())
	hud._below.add_child(_back_chip)
	hud._below.move_child(_back_chip, 0)


## The name this park saves under: its own key when it has one, else its
## scenario id (every park made before parks had keys).
func save_key() -> String:
	if park != null and park.scenario != null and SaveStore.good_slot(SaveStore.key_of(park)):
		return SaveStore.key_of(park)
	if park != null and park.scenario != null and park.scenario.def != null and SaveStore.good_slot(park.scenario.def.id):
		return park.scenario.def.id
	return SLOT


## Why the last save failed, in plain words. Empty when it worked.
var save_problem: String = ""


## The speed the pause menu took away while it is open, else 0.
var _menu_took_speed: int = 0


## The speed a save remembers for Continue: the speed from before the menu when
## the menu paused the game, 0 only when the player paused with the pause
## button. It goes into the save's meta file, never into the park or its hash.
func saved_speed() -> int:
	if _menu_took_speed > 0 and runner.speed == 0:
		return _menu_took_speed
	return runner.speed


## Saves the park under its scenario id. Says so on screen when it fails.
func save_now() -> bool:
	if park == null or _closing or not _may_save():
		return false
	finish_background_save()
	var saved: bool = _report_save(SaveStore.save_park(park, save_key(), {"speed": saved_speed()}), "save")
	if saved:
		_mark_saved()
	return saved


## The save for a focus loss or a pause of the app. Android sends two
## notifications for one pause, so a second one with nothing new is skipped.
func save_if_changed() -> bool:
	if editor != null:
		return editor.keep_work(true)
	if save_is_redundant(Time.get_ticks_msec()):
		return true
	return save_now()


## True only for the second notification of one pause: the last good save was
## under a second ago and nothing ran since (no tick, no command, no build).
## When that cannot be told, for example the command log is full, it is false
## and the park is saved. Saving twice is fine. Losing a change is not.
func save_is_redundant(now_ms: int) -> bool:
	if park == null or now_ms - _saved_ms >= SAME_PAUSE_MS or now_ms < _saved_ms:
		return false
	if park.log_full or _builds_since_save != 0:
		return false
	return park.clock.tick == _saved_tick and park.command_log.size() == _saved_commands


func _mark_saved() -> void:
	_builds_since_save = 0
	_saved_tick = park.clock.tick
	_saved_commands = park.command_log.size()
	_saved_ms = Time.get_ticks_msec()


## The month end save: one of three rotating saves, so a bad one never costs
## the whole park.
func autosave_now() -> bool:
	if park == null or _closing or not _may_save():
		return false
	# One at a time: when the next moment comes while one is writing, skip it.
	if _job != null:
		return false
	var job: SaveJob = SaveStore.autosave_background(park, save_key())
	_job_marks = {"tick": park.clock.tick, "commands": park.command_log.size(), "builds": _builds_since_save}
	if job.is_done():
		return _finish_job(job)
	_job = job
	return true


## The autosave that is writing on a worker thread, or null.
var _job: SaveJob = null
## What the park looked like when that save started (see _mark_saved).
var _job_marks: Dictionary = {}


## True while an autosave is still writing.
func is_saving_in_background() -> bool:
	return _job != null


## Looks at the running autosave once a frame. When it is over, a failure is
## shown the way a failed save always is.
func _poll_background_save() -> void:
	if _job != null and _job.is_done():
		var job: SaveJob = _job
		_job = null
		_finish_job(job)


## Waits for the running autosave and reports how it went. Used before a save
## that must be on disk (pause, focus loss, leaving, the save button).
func finish_background_save() -> void:
	if _job == null:
		return
	SaveStore.finish_saves()
	_poll_background_save()


func _finish_job(job: SaveJob) -> bool:
	var saved: bool = _report_save(job.problem, "autosave")
	if saved:
		# The marks are from the moment the save started: what ran since is not in it.
		_builds_since_save = maxi(0, _builds_since_save - int(_job_marks.get("builds", 0)))
		_saved_tick = int(_job_marks.get("tick", -1))
		_saved_commands = int(_job_marks.get("commands", -1))
		_saved_ms = Time.get_ticks_msec()
	return saved


## One build action happened (DESIGN 21.1: autosave after 20).
const BUILDS_PER_AUTOSAVE: int = 20
## The autosave waits this long after the newest build, so it never lands in
## the middle of a stroke.
const BUILD_QUIET_MS: int = 800


func _count_build() -> void:
	_builds_since_save += 1
	_last_build_ms = Time.get_ticks_msec()


## Saves once 20 build actions have piled up, when no finger or mouse button
## is down and the building has paused for a moment.
func _build_autosave() -> void:
	if _may_save() and autosave_due(Time.get_ticks_msec()):
		autosave_now()


## True when 20 build actions are waiting to be saved, nothing is touching the
## screen and the building has paused for a moment.
func autosave_due(now_ms: int) -> bool:
	if _builds_since_save < BUILDS_PER_AUTOSAVE or tools == null:
		return false
	if tools.gestures.is_busy() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return false
	return now_ms - _last_build_ms >= BUILD_QUIET_MS


func _report_save(problem: String, what: String) -> bool:
	save_problem = problem
	if problem.is_empty():
		return true
	toast("The park was not %sd. %s" % [what, _plain(problem)], 8.0)
	return false


## A save problem as one plain sentence ending in a full stop.
func _plain(problem: String) -> String:
	var text: String = problem.strip_edges()
	if text.is_empty():
		return "The device would not take the file. Free some space and try again."
	return text if text.ends_with(".") else text + "."


# Input from the tools and HUD -------------------------------------------------

func _on_notice(text: String, good: bool) -> void:
	toast(text)
	if audio != null:
		audio.notice(text, good)


## A poked bit of scenery reacts; the sound comes from where it stands.
func _on_scenery_poked(_id: int, reaction: String, at: Vector3) -> void:
	if audio != null:
		audio.play_alive(reaction, at)


func _on_info_changed() -> void:
	if tools == null or tool_bar == null:
		return
	if track_panel.visible:
		track_panel.request_refresh()
		return
	var info: Dictionary = tools.info()
	# A good spot: the strip says what it is, not the price the button has.
	if tools.tool_name().begins_with("place_") and tools.placer != null and bool(info.get("ok", false)):
		var cost: int = int(info.get("cost", 0))
		var said: String = str(info.get("text", ""))
		if said.is_empty() or (cost > 0 and said == UiKit.money(cost)):
			var words: String = UiCatalog.placing_words(park.defs, tools.placer.kind, tools.placer.def_id)
			if not words.is_empty():
				info["text"] = words
	if bool(info.get("painting", false)) and tools.placer != null:
		info["text"] = paint_words(park.defs, tools.placer.def_id, int(info.get("cost", 0)), park.finance.enabled)
	tool_bar.show_info(info, "Place")
	_refresh_set_row()
	_place_chip_rows.call_deferred()
	if bool(info.get("card", false)) and _demolish_card == null:
		_ask_demolish(info)
	elif not bool(info.get("card", false)) and _demolish_card != null and is_instance_valid(_demolish_card):
		_demolish_card.queue_free()
		_demolish_card = null


## The strip while painting: what is painted and its price, and the running
## total once a drag has put some down ("Oak, $10 each. Total $90.").
static func paint_words(defs: DefLibrary, id: String, total: int, priced: bool = true) -> String:
	var item: SceneryDef = defs.scenery_item(id) if defs != null else null
	if item == null:
		return ""
	if not priced:
		return "%s." % item.name
	var words: String = "%s, %s each." % [item.name, UiKit.money(item.build_cost)]
	if total > item.build_cost:
		words += " Total %s." % UiKit.money(total)
	return words


func _ask_demolish(info: Dictionary) -> void:
	var card: UiConfirm = UiConfirm.new("Demolish?", str(info.get("text", "")), "Demolish", "Keep it", true)
	card.accepted.connect(func() -> void:
		_demolish_card = null
		tools.confirm()
		if audio != null:
			audio.play_ui("demolish"))
	card.closed.connect(func() -> void:
		if _demolish_card != null:
			_demolish_card = null
			tools.cancel())
	_demolish_card = card
	add_layer(card)


func _on_tool_changed(tool_name: String) -> void:
	if tools == null:
		return
	var in_track: bool = tools.track != null
	track_panel.visible = in_track
	hud.visible = not in_track
	tool_bar.visible = not tool_name.is_empty() and not in_track
	hud.set_tools_hidden(not tool_name.is_empty())
	_tool_free_bottom = -1.0
	_sync_strip_row()
	# At large text the row under the cash chip (goal, date, weather) gives its
	# place to a tool that needs the room.
	var needs_room: bool = tools.designing != null or tools.zoner != null
	hud.set_below_hidden(needs_room and UiScale.text_scale > (1.2 if tool_bar.placing else 1.3))
	_height_chips.visible = tools.path != null and not in_track
	_refresh_height_chips()
	if tools.placer != null and (tools.placer.kind == "scenery" or tools.placer.kind == "item"):
		UiCatalog.note_recent(tools.placer.def_id)
	_refresh_set_row()
	if _design_chips != null:
		_design_chips.visible = tools.designing != null and tools.designing.can_lift()
	if tools.designing != null and not tools.designing.placed.is_connected(_on_design_placed):
		tools.designing.placed.connect(_on_design_placed)
	if tool_name.is_empty() and _open_after_design != 0:
		var shown: int = _open_after_design
		_open_after_design = 0
		if _ready_auto:
			_ready_auto = false
			ready_way.finish.call_deferred(self, shown, _ready_edit)
		else:
			open_panel.call_deferred("ride", shown)
	zone_bar.bind(tools.zoner)
	land_bar.bind(tools.lander)
	if tools.zoner != null and not tools.zoner.finished.is_connected(_on_zone_finished):
		tools.zoner.finished.connect(_on_zone_finished)
	if in_track and track_panel.track != tools.track:
		track_panel.free_cards()
		track_panel.track = tools.track
		track_panel.park = park
		tools.track.changed.connect(track_panel.request_refresh)
	elif not in_track:
		track_panel.free_cards()
		track_panel.track = null
	if in_track:
		for panel: UiInfoPanel in panels.duplicate():
			close_panel(panel)
		track_panel.close_tray()
		track_panel.refresh()
	if not tool_name.is_empty():
		# A guest's card would sit over the build row the tool needs.
		for panel2: UiInfoPanel in panels.duplicate():
			if panel2 is UiGuestPanel:
				close_panel(panel2)
	dock.visible = _dock_wanted()
	_on_info_changed()
	_update_free_view()
	# The chip rows sit on the strip, which only has its size once it shows.
	_place_chip_rows.call_deferred()


## A patrol zone was saved: leave the tool and show the staff panel again.
## Tells the player about broken path items, grouped. A tap goes to the first one.
func _tell_broken() -> void:
	var now: int = park.clock.tick
	if not _broken.due(now):
		return
	var note: Dictionary = _broken.make(park, now)
	if note.is_empty():
		return
	var text: String = str(note["text"])
	add_news(text, false)
	toast("%s Tap to see." % text, 8.0, show_path_item.bind(int(note["node"])))


## Moves the camera to a path piece and opens its panel.
func show_path_item(node_id: int) -> void:
	var n: PathNode = park.world.paths.node(node_id)
	if n == null or view == null or tools == null or tools.track != null:
		return
	view.camera().focus_on(n.center())
	open_panel("path", node_id)


func _on_zone_finished(staff_id: int) -> void:
	tools.close_tool.call_deferred()
	open_panel.call_deferred("staff", staff_id)


func _on_picked(kind: String, id: int) -> void:
	if kind.is_empty() or id == 0:
		for panel: UiInfoPanel in panels.duplicate():
			close_panel(panel)
		return
	# A tap on scenery with no tool open: it reacts (a fountain bursts, a tree
	# shakes) and its panel opens, with the colors to change. This is the one
	# way to the panel; the scenery sheet only picks what to place.
	if kind == "scenery" and view != null:
		view.poke_scenery(id)
	open_panel(kind, id)


## Rides whose player chose "Draw it myself" and is placing the gates first.
var _draw_myself: Dictionary = {}


func _on_queue_offered(ride_id: int) -> void:
	# The designer's field has no paths and no guests, so no queue to connect.
	if designer_mode:
		return
	var r: Ride = park.rides.ride(ride_id)
	if r == null:
		return
	# "Draw it myself" was chosen before the gates: with the gates in place the
	# queue tool starts, with no second card to tap.
	var drawing: bool = _draw_myself.has(ride_id)
	_draw_myself.erase(ride_id)
	if drawing and r.entrance.x >= 0 and r.exit.x >= 0 and not RideLink.problem(park, r).is_empty():
		tools.start_queue(ride_id)
		return
	var link: String = RideLink.problem(park, r)
	if link.is_empty():
		_on_ride_connected(ride_id)
		return
	# The whole ride in one plan, every station, and the price of all of it. The tap
	# builds exactly this plan, or nothing if the park changed (UiConnectCard).
	var card: UiConnectCard = UiConnectCard.new(self, ride_id)
	card.avoid_hinge = true
	let_undo_through(card)
	add_layer(card)


## The Connect card lets a tap on Undo through (UX 5.11): the card goes and
## the undo runs, in one tap, after placing or moving a ride. Only this card: a
## card that asks a question keeps the tap beside it for itself. The card's
## gui_input signal comes before its own _gui_input, which closes it.
func let_undo_through(card: UiModal) -> void:
	card.gui_input.connect(func(event: InputEvent) -> void:
		var press: InputEventMouseButton = event as InputEventMouseButton
		if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
			return
		var undo: UiButton = hud.buttons.get(&"undo") if hud != null else null
		if undo == null or not undo.is_visible_in_tree():
			return
		if undo_goes_through(press.global_position, card.card.get_global_rect(), undo.get_global_rect(), not undo.disabled):
			_on_hud_action(&"undo"))


## True when a press at a point beside a card is on the Undo button, and Undo
## is on. Pure.
static func undo_goes_through(at: Vector2, card_rect: Rect2, undo_rect: Rect2, undo_on: bool) -> bool:
	return undo_on and not card_rect.has_point(at) and undo_rect.has_point(at)


## A ride was just joined to the paths. If it only waits to be opened, offer it.
func _on_ride_connected(ride_id: int) -> void:
	var r: Ride = park.rides.ride(ride_id)
	if audio != null and r != null:
		audio.play_ui("connect")
	if r != null and not _joined_celebrated.has(ride_id) and RideLink.problem(park, r).is_empty():
		_joined_celebrated[ride_id] = true
		hud.celebrate("%s is connected. Guests will queue for it." % r.name)
	if r == null or r.state != Ride.State.CLOSED or not park.check(RideArea.ride_open(ride_id)).ok:
		return
	var card: UiConfirm = UiConfirm.new("Open %s?" % r.name, "It is connected and ready for guests.", "Open it", "Not yet")
	card.accepted.connect(func() -> void:
		if park.execute(RideArea.ride_open(ride_id)).ok:
			toast("%s is open." % r.name))
	# Saying no once is not asking never to hear of it: the line comes back later.
	card.cancel_button.pressed.connect(func() -> void: next_watch.snooze("ready:%d" % ride_id, Time.get_ticks_msec()))
	add_layer(card)


func _on_track_action(what: StringName) -> void:
	match what:
		&"close":
			tools.close_tool()
		&"pause_toggle":
			toggle_pause()
		&"rot_l":
			view.camera().rotate_quarter(-1)
		&"rot_r":
			view.camera().rotate_quarter(1)


func _on_action_key(action: String) -> void:
	match action:
		"pause":
			toggle_pause()
		"speed_1":
			set_speed(1)
		"speed_2":
			set_speed(2)
		"speed_4":
			set_speed(4)
		"quick_save":
			toast("Saved." if save_now() else "Could not save.")
		"back":
			handle_back()
		"build_menu":
			_open_build()
		"paths":
			_open_paths()
		"scenery":
			_open_scenery()
		"land":
			tools.start_land()
		"demolish":
			tools.start_demolish()
		"views":
			_open_views()
		"finance", "guests", "staff", "rides":
			open_manage(action)
		"objective":
			open_manage("goal")
		"news":
			_open_news()


func _on_hud_action(action: StringName) -> void:
	match action:
		&"menu":
			open_pause_menu()
		&"cash":
			open_manage("finance")
		&"guests":
			open_manage("guests")
		&"rating":
			open_manage("rating")
		&"date":
			_open_date()
		&"objective":
			open_manage("goal")
		&"bell":
			_open_news()
		&"build":
			_open_build()
		&"paths":
			_open_paths()
		&"scenery":
			_open_scenery()
		&"land":
			tools.start_land()
		&"demolish":
			tools.start_demolish()
		&"undo":
			ready_way.undo(self)
		&"park":
			_open_park()
		&"views":
			_open_views()
		&"rot_l":
			view.camera().rotate_quarter(-1)
		&"rot_r":
			view.camera().rotate_quarter(1)


# Layers ----------------------------------------------------------------------

func add_layer(layer: Control) -> void:
	layers.append(layer)
	UiRescale.stamp(layer)
	# Bound to the id, not the node: a lambda that holds the node can outlive it.
	layer.tree_exited.connect(_layer_gone.bind(layer.get_instance_id()))
	add_child(layer)


## What a button says about itself ("Undo", or why it is off). The message line of the HUD
## lies under every page that is open, so with a layer open the words go in a line of their
## own at the bottom, above all the layers.
func hint(text: String, seconds: float = 3.0) -> void:
	var open: bool = false
	for layer: Variant in layers:
		if is_instance_valid(layer):
			open = true
	if not open:
		toast(text, seconds)
		return
	hint_serial += 1
	if _hint_panel == null or not is_instance_valid(_hint_panel):
		_hint_panel = UiKit.card(UiPal.PAPER, HINT_PAD_DP, UiPal.EDGE, 20.0)
		_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint_label = UiKit.label("", HINT_SP, UiPal.INK, true)
		_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_hint_panel.add_child(_hint_label)
		add_child(_hint_panel)
	var safe: Rect2 = UiScale.safe_rect(get_viewport()) if is_inside_tree() else Rect2(Vector2.ZERO, Vector2(1000.0, 600.0))
	fit_hint(text, safe)
	_hint_panel.visible = true
	# One timer, a child of this screen: it dies with the screen, and a second hint restarts it.
	if _hint_timer == null:
		_hint_timer = Timer.new()
		_hint_timer.one_shot = true
		_hint_timer.timeout.connect(func() -> void:
			if _hint_panel != null and is_instance_valid(_hint_panel):
				_hint_panel.visible = false)
		add_child(_hint_timer)
	move_child(_hint_panel, get_child_count() - 1)
	if is_inside_tree():
		_hint_timer.start(maxf(seconds, 0.05))


## Sizes the hint card to its words and puts it at the bottom of the safe area. The size
## is measured from the font, so it is right at once and does not wait for a frame.
func fit_hint(text: String, safe: Rect2) -> void:
	var pad: float = UiScale.dp(HINT_PAD_DP)
	var most: float = minf(UiScale.dp(440.0), safe.size.x - UiScale.dp(24.0))
	var inner_most: float = most - 2.0 * pad
	var font: Font = UiFont.bold()
	var font_px: int = UiScale.sp(HINT_SP)
	var one_line: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px)
	var words: Vector2 = one_line
	if one_line.x > inner_most:
		words = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner_most, font_px, -1, TextServer.BREAK_WORD_BOUND | TextServer.BREAK_MANDATORY)
		words.x = inner_most
	_hint_label.text = text
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF if one_line.x <= inner_most else TextServer.AUTOWRAP_WORD_SMART
	var inner: Vector2 = Vector2(minf(ceilf(words.x) + 2.0, inner_most), ceilf(words.y))
	_hint_label.custom_minimum_size = inner
	_hint_label.size = inner
	# The size is set here, not read back from the container: a container's minimum size is
	# brought up to date at the end of the frame.
	var card: Vector2 = Vector2(inner.x + 2.0 * pad, maxf(inner.y + 2.0 * pad, UiScale.dp(HINT_MIN_DP)))
	_hint_panel.custom_minimum_size = card
	_hint_panel.size = card
	_hint_panel.position = Vector2(safe.get_center().x - _hint_panel.size.x * 0.5, safe.end.y - _hint_panel.size.y - UiScale.dp(16.0))


## A layer left the tree: drop it, and any that were freed, from the list.
func _layer_gone(id: int) -> void:
	_box_left(id)
	for i: int in range(layers.size() - 1, -1, -1):
		var held: Variant = layers[i]
		if not is_instance_valid(held) or (held as Object).get_instance_id() == id:
			layers.remove_at(i)


## Back closes the tray, the top layer, a panel, or the tool, in that order.
## With nothing open it opens the pause menu. Returns true when it did something.
func handle_back() -> bool:
	if park == null or _closing:
		return false
	if _win_active:
		_win_skipped = true
		return true
	if track_panel.visible and track_panel.has_tray():
		track_panel.close_tray()
		return true
	var top: Control = null
	for i: int in range(layers.size() - 1, -1, -1):
		if is_instance_valid(layers[i]):
			top = layers[i]
			break
	if top != null:
		if top is UiPage:
			top.queue_free()
		elif top.has_method(&"close"):
			top.call(&"close")
		else:
			top.queue_free()
		return true
	if not panels.is_empty() and tools.tool_name().is_empty():
		close_panel(panels[panels.size() - 1])
		return true
	if not tools.tool_name().is_empty():
		tools.cancel()
		if not tools.tool_name().is_empty():
			tools.close_tool()
		return true
	open_pause_menu()
	return true


func has_layer() -> bool:
	for layer: Control in layers:
		if is_instance_valid(layer):
			return true
	return false


# Panels ----------------------------------------------------------------------

func panel_limit() -> int:
	match form:
		UiScale.Form.TALL:
			return 2
		UiScale.Form.WIDE:
			return 3
	return 1


## Opens the panel of a sign just placed, and its box for the words.
func _offer_sign_box(id: int) -> void:
	open_panel("scenery", id)
	for panel: UiInfoPanel in panels:
		if panel is UiSceneryPanel and panel.object_id == id:
			(panel as UiSceneryPanel).write_words()


## A panel for something, wired to this screen, or null when there is nothing
## to show. Not in the dock yet.
func _make_panel(kind: String, id: int) -> UiInfoPanel:
	var panel: UiInfoPanel = null
	match kind:
		"ride":
			panel = UiRidePanel.new(id, park, tools)
		"stall":
			panel = UiStallPanel.new(id, park, tools)
		"guest":
			panel = UiGuestPanel.new(id, park, tools)
		"staff":
			panel = UiStaffPanel.new(id, park, tools)
		"path":
			panel = UiPathPanel.new(id, park, tools)
		"scenery":
			panel = UiSceneryPanel.new(id, park, tools)
		_:
			return null
	if panel.gone():
		panel.free()
		return null
	panel.close_requested.connect(_on_panel_close.bind(panel))
	panel.layer_requested.connect(_on_panel_layer.bind(panel))
	panel.locate_requested.connect(func() -> void:
		view.camera().focus_on(panel.position_in_world())
		tools.follow_to(panel.position_in_world(), kind == "guest" or kind == "staff"))
	panel.message.connect(func(text: String, good: bool) -> void:
		toast(text)
		if audio != null:
			audio.play_ui("build" if good else "refuse"))
	panel.request.connect(_on_panel_request)
	return panel


func open_panel(kind: String, id: int) -> void:
	if park == null or tools == null or tools.track != null:
		return
	var panel: UiInfoPanel = _make_panel(kind, id)
	if panel == null:
		return
	for old: UiInfoPanel in panels.duplicate():
		if old.kind == kind and old.object_id == id:
			close_panel(old)
	while panels.size() >= panel_limit():
		close_panel(panels[0])
	# Dock away from the thing it describes (UX 8.1).
	var screen_x: float = _screen_x_of(panel.position_in_world())
	_dock_on_right = form == UiScale.Form.WIDE or screen_x < _safe.get_center().x
	panels.append(panel)
	dock.add_child(panel)
	_layout_dock()
	panel.refresh()
	_show_cash_in_panels()
	if kind == "guest" or kind == "staff":
		tools.follow_to(panel.position_in_world())
	else:
		tools.keep_in_view(panel.position_in_world())
		if not _free_view_has(panel.position_in_world()):
			view.camera().focus_on(panel.position_in_world())


## The window changed shape or size: every panel is made again for it. A panel
## holds sizes in pixels from the shape it was built in (a 48 dp button built
## at the inner screen's scale is 35 dp on the cover), so it cannot be kept.
## Over the new limit (UX 2.6) the oldest close, the newest stay, and a closed
## panel stays closed. Each one opens on the tab it was on.
func _rebuild_panels() -> void:
	if panels.is_empty():
		return
	var keep: Array[Dictionary] = []
	for old: UiInfoPanel in panels:
		if is_instance_valid(old) and not old.is_queued_for_deletion():
			keep.append({"old_id": old.get_instance_id(), "kind": old.kind, "id": old.object_id, "tab": old.current_tab(), "scroll": old.scroll_place(), "follow": old.is_following()})
	while keep.size() > panel_limit():
		keep.remove_at(0)
	var waiting: Dictionary[int, bool] = {}
	for old2: UiInfoPanel in panels.duplicate():
		panels.erase(old2)
		if not is_instance_valid(old2):
			continue
		var holder: Node = old2.get_parent()
		if holder != null:
			holder.remove_child(old2)
		if _owns_layer(old2.get_instance_id()):
			# A box it opened is still on screen and acts through it: the old
			# panel waits out of the dock until the box goes.
			_retired.append(old2)
			waiting[old2.get_instance_id()] = true
		else:
			old2.free()
	for entry: Dictionary in keep:
		var old_id: int = int(entry["old_id"])
		var fresh: UiInfoPanel = _make_panel(str(entry["kind"]), int(entry["id"]))
		if fresh == null:
			continue
		# What a waiting panel's box does goes on to the new panel.
		for key: int in _successor.keys():
			if _successor[key] == old_id:
				_successor[key] = fresh.get_instance_id()
		if waiting.has(old_id):
			_successor[old_id] = fresh.get_instance_id()
		panels.append(fresh)
		dock.add_child(fresh)
		if int(entry["tab"]) > 0 and int(entry["tab"]) < fresh.pages.size():
			fresh.select_tab(int(entry["tab"]))
		fresh.refresh()
		fresh.restore_scroll(int(entry["scroll"]))
		if bool(entry["follow"]):
			fresh.resume_follow()


## A panel asked for a box. The box is a layer; its owner is remembered.
func _on_panel_layer(layer: Control, panel: UiInfoPanel) -> void:
	_layer_owner[layer.get_instance_id()] = panel.get_instance_id()
	add_layer(layer)


func _owns_layer(panel_id: int) -> bool:
	for id: int in _layer_owner.keys():
		if _layer_owner[id] == panel_id and is_instance_valid(instance_from_id(id)):
			return true
	return false


## The panel now in the dock for this one, or null: the panel itself, or the one
## made after it, or null when it was closed or dropped.
func _current_of(panel: UiInfoPanel) -> UiInfoPanel:
	var id: int = panel.get_instance_id()
	var hops: int = 0
	while _successor.has(id) and hops < 16:
		id = _successor[id]
		hops += 1
	var now: UiInfoPanel = instance_from_id(id) as UiInfoPanel
	return now if now != null and panels.has(now) else null


## close_requested of a panel, old or new: the panel in the dock closes.
func _on_panel_close(panel: UiInfoPanel) -> void:
	var now: UiInfoPanel = _current_of(panel)
	if now != null:
		close_panel(now)


## A box left. When it was the last of a waiting old panel, the panel goes and
## the new one shows what the box did.
func _box_left(id: int) -> void:
	if not _layer_owner.has(id):
		return
	var owner_id: int = _layer_owner[id]
	_layer_owner.erase(id)
	var owner: UiInfoPanel = instance_from_id(owner_id) as UiInfoPanel
	if owner == null or not _retired.has(owner) or _owns_layer(owner_id):
		return
	var now: UiInfoPanel = _current_of(owner)
	_retired.erase(owner)
	_successor.erase(owner_id)
	# Not freed at once: the button that closed the box may still be running.
	owner.queue_free()
	if now != null:
		now.refresh()
		if now.gone():
			close_panel(now)


func _free_view_has(point: Vector3) -> bool:
	var cam: Camera3D = view.camera().camera()
	if cam == null or not cam.is_inside_tree() or cam.is_position_behind(point):
		return true
	var free: Rect2 = tools.free_view()
	# A free view with no room (a very small window, large text, the cover screen
	# with the rows at the top and the tool row at the bottom meeting) has a
	# negative size, and has_point() on it is an error: the point counts as in view.
	if free.size.x <= 0.0 or free.size.y <= 0.0:
		return true
	return free.has_point(cam.unproject_position(point))


func _screen_x_of(point: Vector3) -> float:
	var cam: Camera3D = view.camera().camera() if view != null else null
	if cam == null or not cam.is_inside_tree() or cam.is_position_behind(point):
		return _safe.get_center().x
	return cam.unproject_position(point).x


## The docked panels show when there is one, the track builder is not open and
## no tool is in hand. A tool needs the left edge for Undo, the height chips and
## Cancel, so the panel steps aside while it is held and comes back after.
func _dock_wanted() -> bool:
	if panels.is_empty() or track_panel.visible:
		return false
	return tools == null or tools.tool_name().is_empty()


func close_panel(panel: UiInfoPanel) -> void:
	if not is_instance_valid(panel) or _retired.has(panel):
		return
	panels.erase(panel)
	panel.queue_free()
	dock.visible = _dock_wanted()
	_update_free_view()


func _on_panel_request(what: String, id: int) -> void:
	match what:
		"connect":
			_on_queue_offered(id)
		"fix":
			fix_and_test(id)
		"staff_page":
			for open_one: UiInfoPanel in panels.duplicate():
				close_panel(open_one)
			open_manage("staff")
		"engineer":
			engineer_fix(id)
		"fix_myself":
			fix_myself(id)
		"zone":
			for panel3: UiInfoPanel in panels.duplicate():
				close_panel(panel3)
			tools.start_zone(id)
		"edit_track":
			for panel: UiInfoPanel in panels.duplicate():
				close_panel(panel)
			tools.edit_track(id)
		"move":
			for panel5: UiInfoPanel in panels.duplicate():
				close_panel(panel5)
			tools.start_move(id)
		"gates":
			for panel2: UiInfoPanel in panels.duplicate():
				close_panel(panel2)
			tools.start_gates(id)
		"entrance_fee":
			# The ride page's own way to the fee, in a park where guests pay at the gate.
			for panel6: UiInfoPanel in panels.duplicate():
				close_panel(panel6)
			_open_park()
		"stall":
			open_panel("stall", id)
		"guest":
			for panel4: UiInfoPanel in panels.duplicate():
				if panel4.kind == "guest":
					close_panel(panel4)
			find_guest(id)


# Menus -----------------------------------------------------------------------

func _open_build() -> void:
	var entries: Array[Dictionary] = UiCatalog.build_entries(park, defs)
	var provider: Callable = Callable()
	if designer_mode:
		# Only tracked rides, all open (UX 11.1).
		var tracked: Array[Dictionary] = []
		for entry: Dictionary in entries:
			if bool(entry.get("tracked", false)):
				entry["locked"] = false
				tracked.append(entry)
		entries = tracked
	else:
		provider = func() -> Array[Dictionary]: return UiDesignWords.rows(park, defs)
	if not designer_mode and not _has_open_ride():
		# A first ride that is placed in one tap brings guests sooner than a coaster (UX 4.2).
		UiBuildSheet.prefer_group("Build", "Gentle")
	var sheet: UiBuildSheet = UiBuildSheet.new("Build", entries, UiCatalog.BUILD_GROUPS, provider)
	_wire_sheet(sheet)


## The tutorial's Ready to ride button: the Build menu on its Coasters chip,
## where the strip of ready made coasters is at the top.
func open_ready_coasters() -> void:
	if park == null or designer_mode:
		return
	# Put everything away first: cancel() may only step back inside a tool.
	if not tools.tool_name().is_empty():
		tools.close_tool()
	for panel: UiInfoPanel in panels.duplicate():
		close_panel(panel)
	for i: int in range(layers.size() - 1, -1, -1):
		if is_instance_valid(layers[i]):
			if layers[i] is UiBuildSheet and (layers[i] as UiBuildSheet).title_text() == "Build":
				(layers[i] as UiBuildSheet).show_group("Coasters")
				return
			break
	UiBuildSheet.open_on("Build", "Coasters")
	_open_build()


func _has_open_ride() -> bool:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN:
			return true
	return false


## A saved design was picked in the Build list: its whole layout becomes the ghost.
func _place_design(slot: String) -> void:
	var design: TrackDesign = DesignStore.load_design(slot, defs)
	if not design.problem.is_empty():
		toast(design.problem)
		return
	for panel: UiInfoPanel in panels.duplicate():
		close_panel(panel)
	tools.start_design(design, true)
	# Every design is placed the easy way: the second Place goes on by itself.
	if tools.designing != null and not designer_mode:
		tools.designing.auto = true
		_say_design_lead(design)
		_sync_strip_row()
		tools.designing.changed.emit()


## The strip of a ready made coaster has a row of its own (see UiToolBar.placing).
## The bar is built again, a frame later, when that changes.
func _sync_strip_row() -> void:
	var own: bool = tools != null and tools.designing != null and tools.designing.auto and form != UiScale.Form.WIDE
	if own == tool_bar.placing:
		return
	tool_bar.placing = own
	rebuild_ui.call_deferred()


## The words the strip of a ghost coaster says first: its excitement from the
## last test, and that it counts for the park's goal when it does.
func _say_design_lead(design: TrackDesign) -> void:
	var counts: bool = GoalStep.design_counts(park, design)
	var lead: String = UiDesignWords.excitement_short(design)
	if counts:
		lead = "%s, counts for your goal." % lead if not lead.is_empty() else "Counts for your goal."
	elif not lead.is_empty():
		lead += "."
	tools.designing.lead = lead
	tools.designing.lead_goal = counts


func _on_design_placed(ride_id: int) -> void:
	_open_after_design = ride_id
	_ready_auto = tools.designing != null and tools.designing.auto
	_ready_edit = _ready_auto and tools.designing.edit_after


## A design was saved from the Save design sheet.
func design_saved(slot: String, name_text: String) -> void:
	design_origin = slot
	design_origin_name = name_text
	toast("Saved design: %s. It is in Build, Designs, and on the Track designer page." % name_text)


func _open_scenery() -> void:
	var sheet: UiBuildSheet = UiBuildSheet.new("Scenery", UiCatalog.scenery_entries(park, defs), UiCatalog.SCENERY_GROUPS)
	_wire_sheet(sheet)


func _wire_sheet(sheet: UiBuildSheet) -> void:
	sheet.picked.connect(func(kind: String, id: String, _tracked: bool) -> void:
		tools.start_place(kind, id))
	sheet.design_picked.connect(_place_design)
	add_layer(sheet)


func _open_paths() -> void:
	var rows: Array[Dictionary] = [
		{"label": "Path", "icon": "path", "call": func() -> void: tools.start_path(false, "")},
		{"label": "Queue", "icon": "queue", "call": func() -> void: tools.start_path(true, "")},
	]
	var popover: UiPopover = UiPopover.new(hud.rect_of(&"paths"), rows)
	add_layer(popover)


## The light phase id for the date chip, or "" in a park that has no night.
func _phase_id() -> String:
	if park == null or park.day_night == null or not park.day_night.enabled:
		return ""
	return DayNight.phase_id(DayNight.phase_at(park.clock.tick))


## The date popover (UX 7.1): the full date, the light phase and the weather in
## words, and a row that opens the objective.
func _open_date() -> void:
	var rows: Array[Dictionary] = [{"label": UiKit.long_date(park.clock), "icon": "", "call": Callable()}]
	var phase: String = _phase_id()
	if not phase.is_empty():
		rows.append({"label": UiHud.phase_word(phase), "icon": str(UiHud.phase_icon_name(phase)), "call": Callable()})
	if park.weather.is_on():
		var now: Dictionary = park.weather.state()
		rows.append({"label": "%s, %s" % [str(now["name"]), UiHud.degrees(int(now["temperature"]))],
			"icon": str(UiHud.weather_icon_for(str(now["kind"]), int(now["temperature"]))), "call": Callable()})
		var tomorrow: String = str(UiHud.weather_data(park).get("next", ""))
		if not tomorrow.is_empty():
			rows.append({"label": tomorrow, "note": true})
		# Why fewer guests come: the season and the weather, from the factors the sim uses.
		for why: String in [UiSeasonWords.season_line(park), UiSeasonWords.weather_line(park)]:
			if not why.is_empty():
				rows.append({"label": why, "note": true})
	if park.scenario.has_objective():
		rows.append({"label": "Objective", "icon": "flag", "call": func() -> void: open_manage("goal")})
	add_layer(UiPopover.new(hud.rect_of(&"date"), rows, 300.0))


func _open_views() -> void:
	var rows: Array[Dictionary] = []
	# Underground (UX 3.3 and 7.6), in parks that allow digging. Key U too.
	if tools.underground_allowed():
		rows.append({"label": "Underground", "icon": "land", "active": tools.underground_on(),
			"call": func() -> void: tools.toggle_underground()})
	rows.append_array(extras.rows())
	var inside: bool = tools.see_inside()
	rows.append({"label": "Look inside: on" if inside else "Look inside: off", "icon": "views", "active": inside,
		"call": func() -> void: tools.set_see_inside(not tools.see_inside())})
	rows.append({"label": "Look left", "icon": "rot_l", "call": func() -> void: view.camera().rotate_quarter(-1)})
	rows.append({"label": "Look right", "icon": "rot_r", "call": func() -> void: view.camera().rotate_quarter(1)})
	var popover: UiPopover = UiPopover.new(hud.rect_of(&"views"), rows)
	add_layer(popover)


func open_manage(tab: String) -> void:
	for layer: Control in layers:
		if layer is UiManageScreen and is_instance_valid(layer):
			(layer as UiManageScreen).show_tab(tab)
			return
	var screen: UiManageScreen = UiManageScreen.new(park, tab)
	screen.back_requested.connect(screen.queue_free)
	screen.ride_requested.connect(func(id: int) -> void:
		screen.queue_free()
		open_panel("ride", id))
	screen.stall_requested.connect(func(id: int) -> void:
		screen.queue_free()
		open_panel("stall", id))
	screen.staff_requested.connect(func(id: int) -> void:
		screen.queue_free()
		open_panel("staff", id))
	screen.zone_requested.connect(func(id: int) -> void:
		screen.queue_free()
		tools.start_zone(id))
	screen.guest_hint.connect(toast)
	screen.fireworks_requested.connect(func(slot: int) -> void:
		screen.queue_free()
		open_fireworks(slot))
	screen.launch_pad_requested.connect(func() -> void:
		screen.queue_free()
		place_launch_pad())
	screen.guest_requested.connect(func(id: int) -> void:
		screen.queue_free()
		find_guest(id))
	add_layer(screen)


## Shows a guest: the panel opens and the view follows them.
func find_guest(id: int) -> void:
	open_panel("guest", id)
	for panel: UiInfoPanel in panels:
		if panel.kind == "guest" and panel.object_id == id:
			panel.locate_requested.emit()


## Starts the launch pad tool, so a park with no pad can place one.
func place_launch_pad() -> void:
	tools.start_place("scenery", Fireworks.LAUNCH_PAD)


## Opens the fireworks show editor on a slot (0 for a new show). The game
## pauses and the HUD hides until the editor closes.
func open_fireworks(slot: int = 0) -> void:
	for layer: Control in layers:
		if layer is UiShowEditor and is_instance_valid(layer):
			return
	if park == null or tools == null or tools.track != null:
		return
	tools.close_tool()
	for panel: UiInfoPanel in panels.duplicate():
		close_panel(panel)
	var first_speed: int = runner.speed
	set_speed(0)
	frame.visible = false
	dock.visible = false
	var editor: UiShowEditor = UiShowEditor.new(park, view, slot)
	if audio != null:
		editor.sound_hook.connect(audio.on_show_hook)
	editor.pad_requested.connect(func() -> void:
		editor.close()
		place_launch_pad())
	editor.layer_requested.connect(add_layer)
	editor.tree_exited.connect(func() -> void:
		if _closing or park == null:
			return
		frame.visible = true
		dock.visible = _dock_wanted()
		if first_speed > 0 and runner.speed == 0:
			set_speed(first_speed))
	add_layer(editor)


func _open_news() -> void:
	_unread = 0
	var card: UiModal = UiModal.new(480.0)
	# As tall as the news needs, not a tall empty card.
	var rows: int = _news.size() + (2 if not next_watch.current().is_empty() else 0) + 2 * next_watch.dismissed_steps(park).size()
	card.fill_height_dp = clampf(90.0 + 52.0 * float(maxi(rows, 1)), 180.0, 420.0)
	card.add_title("News")
	var scroller: ScrollContainer = UiKit.scroll()
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.custom_minimum_size.y = UiScale.dp(96.0)
	card.body.add_child(scroller)
	var lines: VBoxContainer = UiKit.vbox(8.0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.add_child(lines)
	var next: Dictionary = next_watch.current()
	var closed: Array[Dictionary] = next_watch.dismissed_steps(park)
	if not next.is_empty():
		lines.add_child(_step_row(card, next, "Next: ", &"NextStepBellButton", UiButton.Look.PRIMARY))
	# Hints the player closed stay here, each with its button (UX 7.7).
	if not closed.is_empty():
		lines.add_child(UiKit.label("Hints you closed", 12.0, UiPal.SOFT))
		for step: Dictionary in closed:
			lines.add_child(_step_row(card, step, "", &"NextStepClosedButton", UiButton.Look.NORMAL))
	if _news.is_empty() and next.is_empty() and closed.is_empty():
		lines.add_child(UiKit.label("Nothing yet.", 14.0, UiPal.SOFT))
	for i: int in _news.size():
		var line: String = _news[i]
		var tap: Callable = _news_taps[i] if i < _news_taps.size() else Callable()
		if tap.is_valid():
			var row: UiButton = UiKit.button(line, UiButton.Look.QUIET, news_icon(line), 200.0, 56.0)
			row.align_left = true
			row.fit_text = false
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.pressed.connect(func() -> void:
				card.close()
				tap.call())
			lines.add_child(row)
		else:
			lines.add_child(_news_row(line))
	add_layer(card)
	_refresh()


## The little picture for a news line, so a glance tells good news from bad.
## The word still says it too.
static func news_icon(line: String) -> StringName:
	var low: String = line.to_lower()
	for bad: String in ["broke", "failed", "crashed", "below zero", "unhappy", "warning", "missed", "closed", "cut costs"]:
		if low.contains(bad):
			return &"warn"
	for good: String in ["done:", "passed", "won", "award", "profit", "research done", "open"]:
		if low.contains(good):
			return &"check"
	return &"info"


## One line of news on its own small card, with its picture.
func _news_row(line: String) -> PanelContainer:
	var holder: PanelContainer = PanelContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER_DIM, 10.0, Color(0, 0, 0, 0), 8.0))
	var row: HBoxContainer = UiKit.hbox(8.0)
	holder.add_child(row)
	var picture: UiIconView = UiIconView.new(news_icon(line), 24.0)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var words: Label = UiKit.label(line, 14.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	return holder


## One hint in the bell: its words, and under them its button, as wide as the
## card, so a long button never squeezes the words into a narrow column.
func _step_row(card: UiModal, step: Dictionary, prefix: String, button_name: StringName, look: int) -> VBoxContainer:
	var row: VBoxContainer = UiKit.vbox(6.0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(UiKit.label("%s%s" % [prefix, str(step["text"])], 14.0, UiPal.INK, true))
	if not str(step.get("button", "")).is_empty():
		var go: UiButton = UiKit.button(str(step["button"]), look, &"", 72.0, 48.0)
		go.name = button_name
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiKit.fit_wrapped(go, UiScale.dp(300.0))
		go.pressed.connect(func() -> void:
			card.close()
			act_on_step(step))
		row.add_child(go)
	return row


func _open_park() -> void:
	var card: UiModal = UiModal.new(440.0)
	# The fee stepper and Suggest are buttons: the card stands clear of the Fold's hinge.
	card.avoid_hinge = true
	card.add_title("Your park")
	var name_label: Label = UiKit.heading(park.park_name)
	card.body.add_child(name_label)
	var open_button: UiButton = UiKit.primary("Close the park" if park.scenario.park_open else "Open the park")
	open_button.pressed.connect(func() -> void:
		var outcome: CommandResult = park.execute(ParkArea.park_open(not park.scenario.park_open))
		if outcome.ok:
			toast("The park is open." if park.scenario.park_open else "The park is closed. No new guests come in.")
		card.close())
	card.body.add_child(open_button)
	if park.finance.admission != "rides":
		UiEntranceFee.add_to(card.body, park)
	card.body.add_child(UiKit.pair("Guests inside", UiKit.number(park.guests.in_park)))
	card.body.add_child(UiKit.pair("Rides", str(park.rides.ids.size())))
	card.body.add_child(UiKit.pair("Date", UiKit.long_date(park.clock)))
	if UiShowWords.usable(park):
		var shows: UiButton = UiKit.button("Fireworks", UiButton.Look.NORMAL, &"fireworks", 120.0, 56.0)
		shows.pressed.connect(func() -> void:
			card.close()
			open_manage("fireworks"))
		card.body.add_child(shows)
	if UiShowWords.vip_relevant(park):
		var vip: UiButton = UiKit.button("VIP visit", UiButton.Look.NORMAL, &"vip", 120.0, 56.0)
		vip.pressed.connect(func() -> void:
			card.close()
			open_manage("vip"))
		card.body.add_child(vip)
	add_layer(card)


func open_pause_menu() -> void:
	if editor != null:
		editor.open_menu()
		return
	if _pause_menu != null and is_instance_valid(_pause_menu):
		return
	_speed_before_menu = maxi(1, runner.speed) if runner.speed > 0 else _speed_before_menu
	var was_running: bool = runner.speed > 0
	if was_running:
		_menu_took_speed = runner.speed
		set_speed(0)
	# On the open Fold a little less height lets the card stand under the crease with the usual margin.
	var row_h: float = 52.0 if is_inside_tree() and UiScale.has_hinge_band(UiScale.size_dp(get_viewport())) else 56.0
	var card: UiModal = UiModal.new(420.0)
	# Its buttons never sit on the fold's crease (UX 2.6).
	card.avoid_hinge = true
	card.add_title("Paused", false)
	var resume: UiButton = UiKit.primary("Resume", &"play")
	resume.pressed.connect(card.close)
	card.body.add_child(resume)
	var save: UiButton = UiKit.button("Save", UiButton.Look.NORMAL, &"check", 120.0, row_h)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The card hides the message line, so the button itself says how it went.
	save.pressed.connect(func() -> void:
		var saved: bool = save_now()
		save.label = "Saved" if saved else "Not saved"
		save.icon = &"check" if saved else &"warn"
		toast("Saved." if saved else "Could not save."))
	var settings: UiButton = UiKit.button("Settings", UiButton.Look.NORMAL, &"gear", 120.0, row_h)
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(open_settings)
	var first: BoxContainer = UiKit.button_row(8.0)
	if not volatile:
		first.add_child(save)
	first.add_child(settings)
	card.body.add_child(first)
	if designer_mode:
		card.body.add_child(_pause_save_design())
	if not volatile and not designer_mode:
		var named: UiButton = UiKit.button("Save as", UiButton.Look.NORMAL, &"check", 120.0, row_h)
		named.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		named.pressed.connect(open_save_list.bind(UiSaveList.Kind.SAVE))
		var load_button: UiButton = UiKit.button("Load", UiButton.Look.NORMAL, &"park", 120.0, row_h)
		load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		load_button.pressed.connect(open_save_list.bind(UiSaveList.Kind.LOAD))
		var named_row: BoxContainer = UiKit.button_row(8.0)
		named_row.add_child(named)
		named_row.add_child(load_button)
		card.body.add_child(named_row)
	var info: UiButton = UiKit.button("Help", UiButton.Look.NORMAL, &"help", 120.0, row_h)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.pressed.connect(func() -> void: info_requested.emit())
	var quit: UiButton = UiKit.button("Save and leave", UiButton.Look.NORMAL, &"back", 120.0, row_h)
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(leave)
	if test_mode:
		quit.label = "Back to editor"
		quit.pressed.disconnect(leave)
		quit.pressed.connect(func() -> void:
			_closing = true
			test_back_requested.emit())
	var second: BoxContainer = UiKit.button_row(8.0)
	# A test play has no Help page to go to and come back from.
	if not test_mode:
		second.add_child(info)
	else:
		info.free()
	second.add_child(quit)
	card.body.add_child(second)
	card.closed.connect(func() -> void:
		_menu_took_speed = 0
		if was_running and runner.speed == 0 and not _closing:
			set_speed(_speed_before_menu))
	_pause_menu = card
	add_layer(card)


## The designer's pause menu entry "Save design". A coaster that has passed its
## test saves; an untested one shows the button greyed and says "Test it first."
func _pause_save_design() -> UiButton:
	var ride_id: int = 0
	if tools != null and tools.track != null:
		ride_id = tools.track.ride_id
	elif not park.rides.ids.is_empty():
		ride_id = int(park.rides.ids[0])
	var button: UiButton = UiDesignSave.make_button(park, ride_id, 56.0)
	button.name = &"PauseSaveDesign"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if button.disabled:
		var problem: String = UiDesignSave.quick_problem(park, ride_id)
		if ride_id == 0 or problem.begins_with("Test"):
			button.reason = "Test it first."
	else:
		button.pressed.connect(func() -> void:
			if _pause_menu != null and is_instance_valid(_pause_menu):
				(_pause_menu as UiModal).close())
	return button


## Save as and Load (UX 10.4a): the list of saves, over the pause menu.
func open_save_list(kind: UiSaveList.Kind) -> void:
	if park == null or volatile or designer_mode:
		return
	var list: UiSaveList = UiSaveList.new(kind, park, defs, has_unsaved_changes())
	list.layer_opener = add_layer
	list.can_save_first = _may_save()
	list.saved.connect(func(_slot: String, name_text: String) -> void: toast("Saved as %s." % name_text))
	list.open_requested.connect(func(slot: String, save_first: bool) -> void:
		if save_first and not save_now():
			list.show_problem("The park was not saved. %s Nothing was opened." % _plain(save_problem))
			return
		load_requested.emit(slot))
	add_layer(list)


## True when the park changed since it was last saved: a new tick, a command or
## a build action. Opening another park then asks first.
func has_unsaved_changes() -> bool:
	if park == null or not _may_save():
		return false
	if park.log_full or _builds_since_save != 0:
		return true
	return park.clock.tick != _saved_tick or park.command_log.size() != _saved_commands


func open_settings() -> void:
	var panel: UiSettingsPanel = UiSettingsPanel.new(audio)
	panel.changed.connect(func() -> void:
		UiSettings.apply_scale()
		UiSettings.apply_audio(audio)
		tools.reduce_motion = UiSettings.reduce_motion
		view.camera().reduce_motion = UiSettings.reduce_motion
		view.set_quality(UiSettings.graphics)
		extras.refresh()
		settings_changed.emit()
		rebuild_ui()
		panel.close()
		open_settings.call_deferred())
	# The settings that do not reopen the panel take effect when it closes.
	panel.closed.connect(func() -> void:
		if extras != null and is_instance_valid(extras):
			extras.refresh())
	add_layer(panel)


## Saves and tells the shell to go back to the menu.
func leave() -> void:
	_leave_then(func() -> void: leave_requested.emit())


## Saves, then goes to the campaign list, with the details of next_id open.
func leave_to_campaign(next_id: String = "") -> void:
	_leave_then(func() -> void: campaign_requested.emit(next_id))


func _leave_then(done: Callable) -> void:
	if _closing:
		return
	finish_background_save()
	if _may_save() and not save_now():
		_ask_leave_unsaved(done)
		return
	_closing = true
	done.call()


## The park could not be saved. Leaving would lose what changed since the last
## save, so the player decides.
func _ask_leave_unsaved(done: Callable) -> void:
	set_speed(0)
	var card: UiConfirm = UiConfirm.new("The park was not saved", "%s Leave anyway? You lose what you did since the last save." % _plain(save_problem), "Leave anyway", "Stay", true)
	card.accepted.connect(func() -> void:
		_closing = true
		done.call())
	add_layer(card)


## Writes this park's progress to the campaign record: a win (also for a park
## that was loaded after it was won) and the most milestones done. Never removes
## anything. Sets _opened_group when the win opened a group.
func _record_progress() -> void:
	if park == null or park.scenario == null or park.scenario.def == null or not _may_save():
		return
	var state: ScenarioState = park.scenario
	var id: String = state.def.id
	var done: int = state.milestones_done.count(true)
	_milestones_noted = maxi(_milestones_noted, done)
	if UiCampaignBook.number_of(id) <= 0:
		return
	var record: CampaignProgress = CampaignProgress.load_file()
	var changed: bool = false
	if state.outcome == ScenarioState.Outcome.WON:
		var before: UiCampaignBook = UiCampaignBook.new(defs, record)
		var was_open: Array[bool] = []
		for group: int in UiCampaignBook.GROUPS.size():
			was_open.append(before.is_group_open(group))
		var clock: SimClock = SimClock.new()
		clock.start_month = park.clock.start_month
		clock.tick = maxi(0, state.end_tick)
		changed = record.record_win(id, clock.year(), clock.month(), clock.month_count(), state.won_value, done)
		var after: UiCampaignBook = UiCampaignBook.new(defs, record)
		for group: int in UiCampaignBook.GROUPS.size():
			if after.is_group_open(group) and not was_open[group]:
				_opened_group = UiCampaignBook.group_name(group)
	else:
		changed = record.record_milestones(id, done)
	if changed:
		var problem: String = record.save_file()
		if not problem.is_empty():
			toast(problem, 6.0)


## One kind sentence for a miss: what to try next time.
static func _try_next_time(reason: String) -> String:
	match reason:
		"deadline":
			return "Next time, start on what the goal asks for early, and check the goal tracker often."
		"rating":
			return "Next time, keep rides repaired, paths clean and prices fair."
	return "Next time, take smaller loans, keep prices fair and build one thing at a time."


## One line of the win card: a small picture and a sentence.
func _end_row(icon: StringName, text: String, bold: bool) -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox(8.0)
	var picture: UiIconView = UiIconView.new(icon, 24.0)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	row.add_child(UiKit.label(text, 14.0, UiPal.INK, bold))
	return row


## About three seconds in which the park itself celebrates (the camera stays,
## the renderer's confetti and balloons play). A tap skips it. With reduce
## motion on it is shorter and the renderer plays its calm version. Then a
## snapshot of the park is taken without the buttons and the card comes up.
func _win_moment() -> void:
	_win_resume = runner.speed
	set_speed(0)
	if not _win_celebrated:
		view.celebrate()
		_win_celebrated = true
	_win_active = true
	_win_skipped = false
	var skipped: Array[bool] = [false]
	# Everything but the park goes away for the moment: the bars, the toast, the buttons.
	var hidden: Array[Control] = []
	for layer: Control in layers + [frame]:
		if is_instance_valid(layer) and layer.visible:
			layer.visible = false
			hidden.append(layer)
	var catcher: Control = Control.new()
	catcher.name = &"WinMoment"
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
				or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
			skipped[0] = true)
	var hint: Label = UiKit.label("Tap to go on", 13.0, UiPal.INK, true, false)
	var plate: PanelContainer = PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER, 6.0, Color(0, 0, 0, 0), 12.0, false))
	plate.add_child(hint)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, roundi(UiScale.dp(120.0)))
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	catcher.add_child(plate)
	add_child(catcher)
	var left: float = 1.5 if UiScale.reduce_motion else 3.0
	while left > 0.0 and not skipped[0] and not _win_skipped and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()
	# The snapshot: the park alone, then the buttons come back with the card.
	if not is_instance_valid(catcher) or not is_inside_tree():
		_win_active = false
		return
	# Only its words go: it keeps catching taps until the picture is in.
	plate.visible = false
	_win_picture = null
	if is_inside_tree():
		await get_tree().process_frame
		await get_tree().process_frame
		# Read back without waiting for the graphics chip (get_image() held
		# the frame about 35 ms here), shrunk on a worker. The buttons stay
		# hidden until the picture is in. No picture when the screen's format
		# cannot be read that way, or it takes too long: the card then shows
		# the map instead.
		var got: Array = [null, false]
		if is_inside_tree():
			_win_read_back(func(img: Image) -> void:
				got[0] = img
				got[1] = true)
		var waited: int = 0
		while not bool(got[1]) and waited < WIN_READ_FRAMES and is_inside_tree():
			await get_tree().process_frame
			waited += 1
		var image: Image = got[0] as Image
		if image != null and not image.is_empty():
			var task: int = WorkerThreadPool.add_task(_win_shrink.bind(image), false, "Win picture")
			while not WorkerThreadPool.is_task_completed(task) and is_inside_tree():
				await get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(task)
			_win_picture = ImageTexture.create_from_image(image)
		for layer: Control in hidden:
			if is_instance_valid(layer):
				layer.visible = true
	if is_instance_valid(catcher):
		catcher.queue_free()
	# Back does nothing else until the card is up.
	_win_active = false
	_show_end_card()


## Frames the win snapshot may take to come back from the graphics chip.
const WIN_READ_FRAMES: int = 30
## The win snapshot's width, pixels.
const WIN_PICTURE_W: int = 720


## Reads the screen's last picture back and hands it to done a few frames
## later, without the main thread waiting for the graphics chip
## (RenderingDevice.texture_get_data_async). Does nothing when the screen's
## texture is not 8 bit RGBA, so done is never called and no picture is made.
func _win_read_back(done: Callable) -> void:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	if rd == null:
		return
	var tex: RID = RenderingServer.texture_get_rd_texture(get_viewport().get_texture().get_rid())
	if not tex.is_valid():
		return
	var fmt: RDTextureFormat = rd.texture_get_format(tex)
	if fmt.format != RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM and fmt.format != RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB:
		return
	var w: int = int(fmt.width)
	var h: int = int(fmt.height)
	rd.texture_get_data_async(tex, 0, func(data: PackedByteArray) -> void:
		var img: Image = null
		if w > 0 and h > 0 and data.size() == w * h * 4:
			img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
		done.call(img))


## Shrinks the win snapshot to WIN_PICTURE_W wide, on a worker. The image is
## the worker's alone until it is done.
static func _win_shrink(image: Image) -> void:
	if image.get_width() > WIN_PICTURE_W:
		image.resize(WIN_PICTURE_W, maxi(1, image.get_height() * WIN_PICTURE_W / image.get_width()), Image.INTERPOLATE_BILINEAR)


## "Won in 3 months and 7 days." from the tick the goal was reached.
static func took_words(end_tick: int) -> String:
	var days_all: int = maxi(0, end_tick) / SimClock.TICKS_PER_DAY
	var months: int = days_all / SimClock.DAYS_PER_MONTH
	var days: int = days_all % SimClock.DAYS_PER_MONTH
	var parts: PackedStringArray = PackedStringArray()
	if months > 0:
		parts.append("%d month%s" % [months, "" if months == 1 else "s"])
	if days > 0 or months == 0:
		parts.append("%d day%s" % [days, "" if days == 1 else "s"])
	return "Won in %s." % " and ".join(parts)


## One proud fact out of the park's own numbers: the best rated coaster, else
## the most ridden ride, else the guests in the park. Empty when none fits.
func proud_fact() -> String:
	var best: Ride = null
	var busiest: Ride = null
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		if r.is_tracked() and r.excitement >= 0 and (best == null or r.excitement > best.excitement):
			best = r
		if r.riders_total > 0 and (busiest == null or r.riders_total > busiest.riders_total):
			busiest = r
	if best != null:
		return "Best rated coaster: %s, excitement %s." % [best.name, UiKit.rating(best.excitement)]
	if busiest != null:
		return "Most ridden: %s, %s rides." % [busiest.name, UiKit.number(busiest.riders_total)]
	if park.guests.in_park > 0:
		return "%s guests in the park at the end." % UiKit.number(park.guests.in_park)
	return ""


func _show_end_card() -> void:
	var resume_speed: int = _win_resume if _win_resume >= 0 else runner.speed
	_win_resume = -1
	set_speed(0)
	var won: bool = park.scenario.outcome == ScenarioState.Outcome.WON
	var card: UiModal = UiModal.new(460.0)
	card.tap_outside_closes = false
	if won:
		# One line to open with: the banner. The park, its name and what it did follow.
		card.body.add_child(UiEndBanner.new("Goal reached"))
		# A short screen (the inner Fold is 690 dp) takes the small picture, so the
		# card and its buttons fit the frame without a scroll.
		var short_screen: bool = is_inside_tree() and UiScale.size_dp(get_viewport()).y < 720.0
		var small: bool = UiScale.text_scale > 1.3 or short_screen
		var shot: Control
		if _win_picture != null:
			var rect: TextureRect = TextureRect.new()
			rect.texture = _win_picture
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			rect.custom_minimum_size.y = UiScale.dp(96.0 if small else 150.0)
			rect.clip_contents = true
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shot = rect
		elif park.scenario.def != null:
			shot = UiMapPicture.new(park.scenario.def, 96.0 if small else 150.0)
		if shot != null:
			shot.name = &"ParkPicture"
			card.body.add_child(shot)
		if park.scenario.def != null:
			var big: Label = UiKit.label(park.scenario.def.name, 24.0, UiPal.INK, true)
			big.name = &"ParkName"
			card.body.add_child(big)
		card.body.add_child(UiKit.label(took_words(park.scenario.end_tick if park.scenario.end_tick >= 0 else park.clock.tick), 14.0, UiPal.SOFT))
		var proud: String = proud_fact()
		if not proud.is_empty():
			card.body.add_child(_end_row(&"star", proud, true))
	else:
		card.add_title("The goal was missed", false)
	var text: String = UiCampaignBook.goal_long(park.scenario.def) if park.scenario.def != null else ""
	if not won:
		match park.scenario.lost_reason:
			"deadline":
				text = "The goal was not met in time."
			"rating":
				text = "The park rating was below 150 at the end of four months in a row."
			_:
				text = "Cash was below zero at the end of three months in a row."
		text += " The park stays open. You can keep playing it, but it is not scored."
	var tip: String = ""
	if not won:
		tip = _try_next_time(park.scenario.lost_reason)
	# A win says what was done with a tick, a miss stays plain words.
	card.body.add_child(_end_row(&"check", text, false) if won else UiKit.label(text))
	if not tip.is_empty():
		card.body.add_child(_end_row(&"info", tip, false))
	card.body.add_child(UiKit.pair("Guests in the park", UiKit.number(park.guests.in_park)))
	if not won:
		card.body.add_child(UiKit.pair("Cash", UiKit.money(park.finance.cash)))
	if won and park.scenario.won_value > 0:
		card.body.add_child(UiKit.pair("Company value", UiKit.money(park.scenario.won_value)))
	var id: String = park.scenario.def.id if park.scenario.def != null else ""
	var in_campaign: bool = UiCampaignBook.number_of(id) > 0
	var next_id: String = ""
	if in_campaign or (won and id == UiCampaignBook.TUTORIAL_ID):
		var book: UiCampaignBook = UiCampaignBook.new(defs, CampaignProgress.load_file())
		if won:
			# The one answer shared with the front door; a win that is still being recorded falls back.
			next_id = book.next_park(id)
			if next_id.is_empty():
				next_id = book.next_after(id)
		if won and not _opened_group.is_empty():
			card.body.add_child(_end_row(&"star", "%s is open now." % _opened_group, true))
		if not next_id.is_empty():
			var next_entry: Dictionary = book.entry(next_id)
			var next_row: HBoxContainer = _end_row(&"flag", "Next: %s." % str(next_entry.get("name", "")), false)
			# The next park's little picture, so the way on is something to look at.
			if next_entry.get("def") is ScenarioDef:
				var little: UiMapPicture = UiMapPicture.new(next_entry["def"] as ScenarioDef, 56.0, 96.0)
				little.name = &"NextPicture"
				little.size_flags_horizontal = Control.SIZE_SHRINK_END
				# Not shown as a blank square: it comes in when it is painted.
				little.visible = false
				little.painted.connect(func() -> void: little.visible = true)
				next_row.add_child(little)
			card.body.add_child(next_row)
	# Closing the card (Keep playing, Back) lets the park run on at the speed it had.
	card.closed.connect(func() -> void:
		if runner.speed == 0 and not _closing and resume_speed > 0:
			set_speed(resume_speed))
	var main_button: UiButton = null
	var keep: UiButton = UiKit.button("Keep playing", UiButton.Look.NORMAL, &"play", 120.0, 56.0)
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep.pressed.connect(card.close)
	var again: UiButton = UiKit.button("Try again", UiButton.Look.NORMAL, &"undo", 120.0, 56.0)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.pressed.connect(func() -> void:
		card.close()
		retry_requested.emit(id))
	if won:
		# Starting over is the small choice after a win.
		again.font_sp = 13.0
		# Wide enough for its icon and its words at the text size the player chose.
		var again_words: float = UiFont.bold().get_string_size(again.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(again.font_sp)).x
		again.custom_minimum_size = Vector2(maxf(UiScale.dp(96.0), again_words + UiScale.dp(64.0)), UiScale.dp(48.0))
		again.size_flags_horizontal = Control.SIZE_SHRINK_END
	var menu_text: String = "Back to the campaign" if in_campaign else "Go to the menu"
	if test_mode:
		menu_text = "Back to editor"
	var menu: UiButton = UiKit.button(menu_text, UiButton.Look.NORMAL, &"back", 120.0, 56.0)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Close first: closing starts the park again, and a failed save pauses it.
	menu.pressed.connect(func() -> void:
		card.close()
		if in_campaign:
			leave_to_campaign()
		else:
			leave())
	# A button of this card may wrap its words to two lines: tall enough for them.
	for wrapper: UiButton in [keep, menu]:
		wrapper.custom_minimum_size.y = maxf(wrapper.custom_minimum_size.y, UiFont.bold().get_height(UiScale.sp(16.0)) * 2.0 + UiScale.dp(22.0))
	var row: BoxContainer = UiKit.button_row(8.0)
	if not next_id.is_empty():
		var next_name: String = str(UiCampaignBook.new(defs, CampaignProgress.load_file()).entry(next_id).get("name", ""))
		var next: UiButton = UiKit.primary("Next park: %s" % next_name, &"flag")
		next.name = &"NextPark"
		next.pressed.connect(func() -> void:
			card.close()
			leave_to_campaign(next_id))
		card.body.add_child(next)
		main_button = next
		row.add_child(keep)
		row.add_child(menu)
		card.body.add_child(row)
		card.body.add_child(again)
	elif won:
		menu.look = UiButton.Look.PRIMARY
		menu.font_sp = 16.0
		card.body.add_child(menu)
		main_button = menu
		row.add_child(keep)
		# A test play cannot start over from here: Back to editor is the way.
		if not test_mode:
			row.add_child(again)
		card.body.add_child(row)
	else:
		if test_mode:
			menu.look = UiButton.Look.PRIMARY
			menu.font_sp = 16.0
			card.body.add_child(menu)
			main_button = menu
			card.body.add_child(keep)
		else:
			again.look = UiButton.Look.PRIMARY
			again.font_sp = 16.0
			card.body.add_child(again)
			main_button = again
			row.add_child(keep)
			row.add_child(menu)
			card.body.add_child(row)
	# At large text the card scrolls: the main button goes up under the banner
	# or the title so it is on screen without scrolling.
	if main_button != null and UiScale.text_scale > 1.3 and main_button.get_parent() == card.body:
		card.body.move_child(main_button, 1)
	if again.get_parent() == null:
		again.free()
	if row.get_parent() == null:
		row.free()
	add_layer(card)
	if audio != null:
		audio.play_ui("win" if won else "refuse")


# Path height chips (UX 5.2) ---------------------------------------------------

func _rebuild_height_chips() -> void:
	UiKit.clear(_height_chips)
	_height_chips.add_theme_constant_override(&"separation", roundi(UiScale.dp(4.0)))
	var modes: Array[Array] = [
		["Ground", PathTool.Height.FOLLOW_GROUND], ["Level", PathTool.Height.KEEP_LEVEL],
		["Up", PathTool.Height.RAMP_UP], ["Down", PathTool.Height.RAMP_DOWN],
	]
	for entry: Array in modes:
		var chip: UiButton = UiKit.button(str(entry[0]), UiButton.Look.CHIP, &"", 64.0, 48.0)
		var mode: int = int(entry[1])
		chip.pressed.connect(func() -> void:
			if tools.path != null:
				tools.path.set_height_mode(mode as PathTool.Height)
				_refresh_height_chips())
		_height_chips.add_child(chip)
	# The Underground view (UX 5.2), shown in parks that allow digging.
	var below: UiButton = UiKit.button("Underground", UiButton.Look.CHIP, &"", 112.0, 48.0)
	below.name = "Underground"
	below.pressed.connect(func() -> void:
		if tools != null:
			tools.toggle_underground()
			_refresh_height_chips())
	_height_chips.add_child(below)
	# The path looks sit in the same row and scroll sideways: no second row over the map.
	_path_looks = UiPathLooks.new()
	_path_looks.name = &"PathLooks"
	_path_looks.picked.connect(func(id: String) -> void:
		tools.set_path_style(id)
		_path_looks.select(tools.path_style()))
	_height_chips.add_child(_path_looks)
	_height_chips.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, roundi(UiScale.dp(6.0)))
	_height_chips.position.y -= UiScale.dp(76.0)
	_place_chip_rows.call_deferred()
	_refresh_height_chips()


## The chip rows (path heights, Higher and Lower) sit on the tool bar's strip.
## At large text the strip grows to three lines, so the rows follow its top edge
## and never cover its words.
## tries counts the frames it may still wait for the bar to be laid out: a big
## text size on a short screen can take more than one.
func _place_chip_rows(tries: int = 4) -> void:
	if tool_bar == null or not is_instance_valid(tool_bar) or frame == null:
		return
	var strip: Control = tool_bar.strip
	if strip == null or not is_instance_valid(strip):
		return
	# The strip shows its words a frame or more after the tool starts: with a tool
	# in hand, look again a frame later. The rows stood at their first guess when
	# this gave up at the first look.
	var hand: bool = tools != null and not tools.tool_name().is_empty()
	if not strip.is_visible_in_tree() or strip.size.y <= 0.0:
		if tries > 0 and hand and is_inside_tree():
			await get_tree().process_frame
			_place_chip_rows(tries - 1)
		return
	_fit_path_looks()
	_fit_set_row()
	var frame_box: Rect2 = frame.get_global_rect()
	var strip_box: Rect2 = strip.get_global_rect()
	# On a wide screen the strip sits at the top: only a low strip counts, but the
	# rows still keep clear of the Undo, Park and Views buttons below them.
	var strip_low: bool = strip_box.get_center().y >= frame_box.get_center().y
	if not strip_low:
		# A strip as tall as half the screen is its first layout, before its words
		# have their width: it stands off the top for a few frames. Look again then.
		if strip_box.size.y > frame_box.size.y * 0.5 and tries > 0 and is_inside_tree():
			await get_tree().process_frame
			_place_chip_rows(tries - 1)
			return
	# The rows sit over the whole bottom bar: its text strip, the Undo, Park and
	# Views buttons and the Turn and Cancel buttons, whichever reaches highest.
	var bar_top: float = strip_box.position.y if strip_low else frame_box.end.y - UiScale.dp(6.0)
	var bar_parts: Array[Control] = [tool_bar.rotate_button, tool_bar.cancel_button, tool_bar.confirm_button]
	for key: StringName in [&"undo", &"park", &"views"]:
		bar_parts.append(hud.buttons.get(key) as Control)
	for part: Control in bar_parts:
		if part != null and is_instance_valid(part) and part.is_visible_in_tree() and part.get_global_rect().get_center().y > frame_box.get_center().y:
			bar_top = minf(bar_top, part.get_global_rect().position.y)
	for row: Control in [_height_chips, _design_chips, _set_row]:
		if row == null or not is_instance_valid(row) or not row.visible:
			continue
		# The row's own height, not a size it grew to once and kept.
		row.reset_size()
		row.position.y = bar_top - UiScale.dp(6.0) - row.size.y - frame_box.position.y
		# Too little room under the top rows (large text on a short screen): the
		# set row shows only its two buttons, and a row of looks scrolls as before.
		if row == _set_row and not _set_row.compact and row.global_position.y < hud.top_end() + UiScale.dp(4.0):
			_set_row.set_compact(true)
			row.reset_size()
			row.position.y = bar_top - UiScale.dp(6.0) - row.size.y - frame_box.position.y
	# Where the bar and the rows over it end the free view.
	var rows_top: float = bar_top
	for row2: Control in [_height_chips, _design_chips, _set_row]:
		if row2 != null and is_instance_valid(row2) and row2.visible:
			rows_top = minf(rows_top, row2.get_global_rect().position.y)
	_tool_free_bottom = rows_top - UiScale.dp(4.0)
	_update_free_view()
	# The strip may change its height with its words: look again two frames later.
	if tries > 0 and is_inside_tree():
		await get_tree().process_frame
		await get_tree().process_frame
		_place_chip_rows(0)


## The looks fill what is left of the chip row to the screen's edge, and scroll.
func _fit_path_looks() -> void:
	if _path_looks == null or not _path_looks.visible or frame == null:
		return
	var used: float = 0.0
	for chip: Node in _height_chips.get_children():
		if chip is Control and chip != _path_looks and (chip as Control).visible:
			used += (chip as Control).get_combined_minimum_size().x + UiScale.dp(4.0)
	var limit: float = frame.get_global_rect().end.x
	# The speed buttons ride above the tool row on the tall form: stop short of them.
	if hud.speed_panel != null and is_instance_valid(hud.speed_panel) and hud.speed_panel.is_visible_in_tree():
		limit = minf(limit, hud.speed_panel.get_global_rect().position.x - UiScale.dp(6.0))
	var room: float = limit - _height_chips.get_global_rect().position.x - used - UiScale.dp(12.0)
	_path_looks.custom_minimum_size.x = clampf(room, UiScale.dp(120.0), UiScale.dp(520.0))


## The row of the scenery tool: built once, filled when the open item or its set changes.
func _rebuild_set_row() -> void:
	if _set_row != null and is_instance_valid(_set_row):
		frame.remove_child(_set_row)
		_set_row.free()
	_set_row = UiSetRow.new()
	_set_row_item = ""
	_set_row.visible = false
	_set_row.sheet_requested.connect(_open_scenery)
	_set_row.look_toggled.connect(func(on: bool) -> void: tools.set_see_inside(on))
	_set_row.piece_picked.connect(func(id: String) -> void: tools.switch_piece(id))
	frame.add_child(_set_row)
	_set_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, roundi(UiScale.dp(6.0)))
	# _place_chip_rows puts it over the bar's real top; this is only the first guess.
	_set_row.position.y -= UiScale.dp(76.0)


## Shows the set row while a scenery or path item tool is open, with Look inside
## where it applies and the pieces of the item's set.
func _refresh_set_row() -> void:
	if _set_row == null or not is_instance_valid(_set_row) or tools == null:
		return
	var open: bool = tools.placer != null and (tools.placer.kind == "scenery" or tools.placer.kind == "item") and tools.track == null
	_set_row.visible = open
	if not open:
		_set_row_item = ""
		return
	# The set of pieces is looked up again only when another item opens: the info
	# changes many times a second while a finger drags.
	if _set_row_item == tools.placer.def_id:
		_set_row.set_looking(tools.see_inside())
		return
	_set_row_item = tools.placer.def_id
	var item: SceneryDef = park.defs.scenery_item(tools.placer.def_id)
	_set_row.fill(item.name if item != null else "", tools.can_see_inside(), tools.see_inside(), tools.set_pieces(), park.defs)
	_fit_set_row()


## The row fills what is left to the screen's edge, and scrolls.
func _fit_set_row() -> void:
	if _set_row == null or not is_instance_valid(_set_row) or not _set_row.visible or frame == null:
		return
	var limit: float = frame.get_global_rect().end.x
	if hud.speed_panel != null and is_instance_valid(hud.speed_panel) and hud.speed_panel.is_visible_in_tree():
		limit = minf(limit, hud.speed_panel.get_global_rect().position.x - UiScale.dp(6.0))
	var room: float = limit - _set_row.get_global_rect().position.x - UiScale.dp(12.0)
	_set_row.custom_minimum_size.x = clampf(room, UiScale.dp(120.0), UiScale.dp(900.0))


## Higher and Lower for a design's ghost, where the path's height chips sit.
func _rebuild_design_chips() -> void:
	if _design_chips == null:
		_design_chips = HBoxContainer.new()
		_design_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_design_chips.visible = false
		frame.add_child(_design_chips)
	UiKit.clear(_design_chips)
	_design_chips.add_theme_constant_override(&"separation", roundi(UiScale.dp(4.0)))
	var steps: Array[Array] = [["Lower", &"down", -1], ["Higher", &"up", 1]]
	for entry: Array in steps:
		var chip: UiButton = UiKit.button(str(entry[0]), UiButton.Look.CHIP, StringName(entry[1]), 88.0, 48.0)
		var delta: int = int(entry[2])
		chip.inline = true
		chip.pressed.connect(func() -> void:
			if tools.designing != null:
				tools.designing.move_height(delta))
		_design_chips.add_child(chip)
	_design_chips.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, roundi(UiScale.dp(6.0)))
	_design_chips.position.y -= UiScale.dp(76.0)
	_place_chip_rows.call_deferred()
	_design_chips.visible = tools != null and tools.designing != null and tools.designing.can_lift()


## The Save design button sits at the top of the free part of the screen while
## a tested ride is open in the designer's builder.
func _update_save_chip() -> void:
	if _save_chip == null:
		return
	var ride_id: int = tools.track.ride_id if tools != null and tools.track != null else 0
	_save_chip.ride_id = ride_id
	var show: bool = ride_id != 0 and UiDesignSave.quick_problem(park, ride_id).is_empty() and track_panel.visible \
		and not _track_card_open() and not has_layer()
	_save_chip.visible = show
	if not show:
		return
	_save_chip.update_state()
	var free: Rect2 = track_panel.free_view()
	var words: float = UiFont.bold().get_string_size(_save_chip.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(14.0)).x
	var wide: float = maxf(_save_chip.get_combined_minimum_size().x, words + UiScale.dp(88.0))
	_save_chip.size = Vector2(minf(wide, free.size.x), maxf(_save_chip.get_combined_minimum_size().y, UiScale.dp(56.0)))
	_save_chip.position = free.position + Vector2(UiScale.dp(8.0), UiScale.dp(8.0))


## True while a card (the test result, a tray) sits over the builder.
func _track_card_open() -> bool:
	if track_panel.has_tray():
		return true
	for child: Node in track_panel.get_children():
		if child is UiModal and is_instance_valid(child) and not child.is_queued_for_deletion():
			return true
	return false


## The designer runs time for tests only: a test starts at 4x when the game is
## paused, and the game pauses again when the test ends.
func _designer_step() -> void:
	var testing: bool = tools.track != null and tools.track.context_action() == "stop_test"
	if testing and not _was_testing and runner.speed == 0:
		set_speed(4)
	elif _was_testing and not testing and runner.speed > 0:
		set_speed(0)
	_was_testing = testing
	_update_save_chip()


func _refresh_height_chips() -> void:
	# The row is built by _rebuild_height_chips: before that (a screen that never
	# laid itself out) there is nothing to refresh.
	if tools == null or tools.path == null or _path_looks == null or not is_instance_valid(_path_looks):
		return
	var i: int = 0
	var looks_on: bool = tools.path != null and not tools.path.queue and tools.path_styles().size() > 0
	_path_looks.visible = looks_on
	if looks_on:
		_path_looks.fill(tools.path_styles(), tools.path_style())
		_fit_path_looks()
	for chip: Node in _height_chips.get_children():
		if not (chip is UiButton):
			continue
		if chip.name == &"Underground":
			(chip as UiButton).active = tools.underground_on()
			(chip as UiButton).visible = tools.underground_allowed()
			continue
		(chip as UiButton).active = int(tools.path.height_mode) == i
		i += 1
