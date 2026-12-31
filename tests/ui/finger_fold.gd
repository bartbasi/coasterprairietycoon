# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Folding and unfolding with panels open, in a real window on the real shell.
## Opens each kind of panel (ride, stall, guest, staff, scenery) docked on each
## side, changes the screen inner, cover, inner and cover, inner, cover the way
## a fold does (density and window size, then the shell measures again), and
## after every change checks where things really lie: the panel inside the
## screen, Close on the screen and at least 48 dp, every visible button of the
## panel at least 48 dp, and the ride camera's Leave and Next seat as well.
##     bash scripts/gpu.sh 600 --path . --script res://tests/ui/finger_fold.gd
## Add -- --pictures to save a picture after each change (user://fold/).
## Exit code 0 means every check passed.

## Logical pixels of the window and px per dp: the inner screen is 829 x 690 dp,
## the cover 881 x 344 dp (the shapes of the fourth finger round).
const SHAPES: Dictionary = {
	"inner": {"size": Vector2i(1920, 1598), "density": 2.316},
	"cover": {"size": Vector2i(2765, 1080), "density": 3.136},
}
const KINDS: Array[String] = ["ride", "stall", "guest", "staff", "scenery"]

var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
var _checks: int = 0
var _pictures: bool = false
var _step: int = 0


func _initialize() -> void:
	_pictures = OS.get_cmdline_user_args().has("--pictures")
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("fold FAIL: ", what)


func _shape(name_text: String) -> void:
	UiScale.density_override = float(SHAPES[name_text]["density"])
	_sub.size = SHAPES[name_text]["size"]
	await create_timer(0.7).timeout
	await _frames(4)


func _make(park: Park, kind: String) -> int:
	match kind:
		"ride":
			var made: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
			return int(made.data.get("id", 0)) if made.ok else 0
		"stall":
			var s: CommandResult = park.execute(RideArea.stall_place("burger_stall", 36, 30, 0))
			return int(s.data.get("id", 0)) if s.ok else 0
		"guest":
			var g: Guest = Guest.new()
			g.id = park.guests.next_id
			park.guests.next_id += 1
			g.name = "Guest %d" % g.id
			g.inside = true
			park.guests.by_id[g.id] = g
			park.guests.ids.append(g.id)
			return g.id
		"staff":
			var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
			return int(hired.data.get("id", 0)) if hired.ok else 0
		"scenery":
			var tree: CommandResult = park.execute(WorldArea.scenery_place("tree_birch", 40, 36, 0))
			return int(tree.data.get("id", 0)) if tree.ok else 0
	return 0


func _check(screen: UiParkScreen, what: String) -> void:
	var view: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size))
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
	for panel: UiInfoPanel in screen.panels:
		var box: Rect2 = panel.get_global_rect()
		_say(view.grow(0.5).encloses(box), "%s: the %s panel %s is not inside the screen %s" % [what, panel.kind, box, view])
		_say(box.size.x <= UiScale.dp(400.0) + 1.0, "%s: the %s panel is %.0f dp wide" % [what, panel.kind, box.size.x / UiScale.k])
		var close: UiButton = null
		for button: UiButton in _buttons(panel):
			if button.tooltip_text == "Close":
				close = button
		_say(close != null, "%s: the %s panel has Close" % [what, panel.kind])
		if close != null:
			_say(view.grow(0.5).encloses(close.get_global_rect()), "%s: Close of the %s panel is off the screen %s" % [what, panel.kind, close.get_global_rect()])
		for i: int in maxi(1, panel.pages.size()):
			if not panel.pages.is_empty():
				panel.select_tab(i)
				await _frames(2)
			for button2: UiButton in _buttons(panel):
				var name_text: String = button2.label if not button2.label.is_empty() else str(button2.icon)
				var rect: Rect2 = button2.get_global_rect()
				if rect.size.x < 1.0:
					continue
				_say(rect.size.x >= minimum and rect.size.y >= minimum, "%s: %s panel, tab %d: '%s' is %.0f x %.0f dp" % [what, panel.kind, i, name_text, rect.size.x / UiScale.k, rect.size.y / UiScale.k])
		if not panel.pages.is_empty():
			panel.select_tab(0)
	if _pictures:
		_step += 1
		var image: Image = _sub.get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://fold/"))
		image.save_png(ProjectSettings.globalize_path("user://fold/%02d_%s.png" % [_step, what.replace(" ", "_").replace(",", "")]))


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return out
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		out.append_array(_buttons(child))
	return out


func _begin(shape: String) -> UiParkScreen:
	if _shell != null:
		_shell.queue_free()
		await _frames(2)
	await _shape(shape)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(6)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	screen.park.finance.cash = 50_000_000
	return screen


func _walk(kind: String, on_right: bool, route: Array[String]) -> void:
	var screen: UiParkScreen = await _begin(route[0])
	var id: int = _make(screen.park, kind)
	_say(id != 0, "a %s to show" % kind)
	if id == 0:
		return
	screen.open_panel(kind, id)
	screen._dock_on_right = on_right
	screen._layout_dock()
	await _frames(4)
	var label: String = "%s %s" % [kind, "right" if on_right else "left"]
	await _check(screen, "%s first on the %s" % [label, route[0]])
	for i: int in range(1, route.size()):
		await _shape(route[i])
		_say(screen.panels.size() == 1, "%s: still open on the %s" % [label, route[i]])
		await _check(screen, "%s to the %s" % [label, route[i]])


func _camera() -> void:
	var screen: UiParkScreen = await _begin("inner")
	var id: int = _make(screen.park, "ride")
	screen.open_panel("ride", id)
	await _frames(4)
	var cam: UiRideView = UiRideView.new(null)
	screen.add_layer(cam)
	await _frames(2)
	cam._hide_park_controls()
	for name_text: String in ["cover", "inner", "cover", "inner"]:
		await _shape(name_text)
		var view: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size))
		var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
		for button: UiButton in [cam._leave, cam._seat]:
			var rect: Rect2 = button.get_global_rect()
			_say(view.grow(0.5).encloses(rect), "camera on the %s: '%s' %s is off the screen" % [name_text, button.label, rect])
			_say(rect.size.x >= minimum and rect.size.y >= minimum, "camera on the %s: '%s' is %.0f x %.0f dp" % [name_text, button.label, rect.size.x / UiScale.k, rect.size.y / UiScale.k])
		_say(not screen.dock.is_visible_in_tree(), "camera on the %s: the panels stay hidden while riding" % name_text)
		_say(not screen.hud.is_visible_in_tree(), "camera on the %s: the HUD stays hidden while riding" % name_text)
		_say(screen.get_child(screen.get_child_count() - 1) == cam, "camera on the %s: the camera layer is on top" % name_text)
		if _pictures:
			_step += 1
			_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("user://fold/%02d_camera_%s.png" % [_step, name_text]))
	# A card over the ride camera (the end card) stays over it and visible.
	var card: UiConfirm = UiConfirm.new("The park is full", "A card over the camera.", "OK", "Later")
	screen.add_layer(card)
	await _frames(2)
	for name2: String in ["cover", "inner", "cover"]:
		await _shape(name2)
		_say(card.is_visible_in_tree(), "the card over the camera shows on the %s" % name2)
		_say(screen.get_child(screen.get_child_count() - 1) == card, "the card is on top on the %s" % name2)
		_say(screen.get_child(screen.get_child_count() - 2) == cam, "the camera is just under the card on the %s" % name2)
		_say(not screen.hud.is_visible_in_tree(), "the HUD is still hidden on the %s" % name2)
	card.queue_free()
	await _frames(2)
	cam.close()
	await _frames(3)
	_say(screen.dock.is_visible_in_tree() and screen.hud.is_visible_in_tree(), "after leaving, the panels and the HUD are back")


## Boxes a panel opened stay alive and work after a change of shape, in a real
## tree and with the park paused.
## The park engineer's card open through folds: both choices on screen, the
## same size, at least 48 dp.
func _engineer() -> void:
	var Shots: GDScript = preload("res://tests/ui/shots_engineer.gd")
	var screen: UiParkScreen = await _begin("cover")
	var ride: Ride = Shots.TrackFx.layout(screen.park, 30, 30, 0, Shots.IDS.duplicate(), false)
	_say(ride != null, "a failed coaster to show")
	if ride == null:
		return
	Shots.TrackFx.run_test(screen.park, ride.id)
	UiEngineerDesk.reset()
	UiEngineerDesk.factory = Shots.make
	Shots.set(&"long_search", false)
	screen._show_result_card(ride)
	await _frames(6)
	for name_text: String in ["cover", "inner", "cover", "inner"]:
		await _shape(name_text)
		await _frames(6)
		var card: UiTestCard = null
		for layer: Control in screen.layers:
			if layer is UiTestCard:
				card = layer as UiTestCard
		_say(card != null and card.offer != null, "the failed card is open on the %s" % name_text)
		if card == null or card.offer == null:
			continue
		var view: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size))
		var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
		var a: Rect2 = card.offer.engineer_button.get_global_rect()
		var b: Rect2 = card.offer.myself_button.get_global_rect()
		for rect: Rect2 in [a, b]:
			_say(view.grow(0.5).encloses(rect), "engineer card on the %s: a button %s is off the screen" % [name_text, rect])
			_say(rect.size.x >= minimum and rect.size.y >= minimum, "engineer card on the %s: a button is %.0f x %.0f dp" % [name_text, rect.size.x / UiScale.k, rect.size.y / UiScale.k])
		if not card.offer.stacked:
			_say(absf(a.size.x - b.size.x) < 2.0 and absf(a.size.y - b.size.y) < 2.0, "engineer card on the %s: the two buttons match (%s, %s)" % [name_text, a.size, b.size])
		if _pictures:
			_step += 1
			_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("user://fold/%02d_engineer_%s.png" % [_step, name_text]))
	# Fix it myself on a coaster above the ground and one that runs under it.
	for under: bool in [false, true]:
		for name2: String in ["cover", "inner"]:
			var screen2: UiParkScreen = await _begin(name2)
			var z: int = 0 if under else Shots.clear_z(screen2.park)
			var ride2: Ride = Shots.TrackFx.layout(screen2.park, 30, 30, z, Shots.IDS.duplicate(), false)
			var label: String = "%s coaster on the %s" % ["underground" if under else "surface", name2]
			_say(ride2 != null, "%s builds" % label)
			if ride2 == null:
				continue
			screen2.tools.connect_ride(ride2.id)
			Shots.TrackFx.run_test(screen2.park, ride2.id)
			UiEngineerDesk.reset()
			UiEngineerDesk.factory = Shots.make
			screen2._show_result_card(ride2)
			await _frames(4)
			var piece: int = UiTestCard.piece_to_show(screen2.park, ride2)
			screen2.fix_myself(ride2.id)
			await _frames(30)
			var tool: TrackTool = screen2.tools.track
			_say(tool != null, "%s: the builder is open" % label)
			if tool == null:
				continue
			_say(tool.gates == null, "%s: the builder, not gate placement" % label)
			_say(tool.selected_segment == piece and piece >= 0, "%s: the piece is marked (%d)" % [label, tool.selected_segment])
			var origin: Vector3 = ride2.track.segments[piece].frame_at(0.0).origin
			_say(screen2._free_view_has(origin), "%s: the piece lies in the free part of the view" % label)
			if screen2.tools.underground_allowed():
				_say(screen2.tools.underground_on() == under, "%s: the underground view is %s" % [label, "on" if under else "off"])
			_say(tool.failed_words() == ride2.test_fail and not ride2.test_fail.is_empty(), "%s: the strip keeps saying why it failed" % label)
			_say(screen2.track_panel.strip.icon == &"warn", "%s: the strip has the warning mark, not the check (%s)" % [label, screen2.track_panel.strip.icon])
			_say(screen2.track_panel.strip.label == ride2.test_fail or ride2.test_fail.begins_with(screen2.track_panel.strip.label.trim_suffix("...")), "%s: the strip's main line is the reason" % label)
			screen2.tools.close_tool()
			await _frames(3)
			_say(not screen2.tools.build_point_below(), "%s: closing the builder puts the view back" % label)
	UiEngineerDesk.reset()
	Shots.set(&"long_search", true)


## The main (orange) button of every kind of test card is inside the visible
## part of the card, with no scrolling, on the cover screen at normal and large
## text.
func _primaries() -> void:
	var Shots: GDScript = preload("res://tests/ui/shots_engineer.gd")
	var screen: UiParkScreen = await _begin("cover")
	var ride: Ride = Shots.TrackFx.layout(screen.park, 30, 30, Shots.clear_z(screen.park), Shots.IDS.duplicate(), false)
	_say(ride != null, "a coaster for the cards")
	if ride == null:
		return
	Shots.TrackFx.run_test(screen.park, ride.id)
	var failed_words: String = ride.test_fail
	var kinds: Array = [
		["failed, the engineer found a plan", "failed", false, false],
		["good, not connected", "good", false, false],
		["too intense, not connected", "wild", false, false],
		["too intense, not connected, fixed by the engineer", "wild", false, true],
		["good, connected", "good", true, false],
		["too intense, connected", "wild", true, false],
		["fixed by the engineer, connected", "good", true, true],
		["too intense, connected, fixed by the engineer", "wild", true, true]]
	for percent: int in [100, 200]:
		UiSettings.text_percent = percent
		UiSettings.apply_scale()
		await _frames(3)
		var connected: bool = false
		for entry: Array in kinds:
			var kind: String = str(entry[1])
			if bool(entry[2]) and not connected:
				screen.tools.connect_ride(ride.id)
				connected = true
			UiEngineerDesk.reset()
			UiEngineerDesk.factory = Shots.make
			Shots.set(&"long_search", false)
			if kind == "failed":
				ride.track.test_state = TrackRide.TestState.FAILED
				ride.test_fail = failed_words
			else:
				ride.track.test_state = TrackRide.TestState.PASSED
				ride.state = Ride.State.CLOSED
				ride.excitement = 700 if kind == "good" else 224
				ride.intensity = 500 if kind == "good" else 1000
				ride.nausea = 300 if kind == "good" else 1000
			if bool(entry[3]):
				UiTestCard.note_engineered(screen.park, ride.id, PackedStringArray(["Added brakes before the station."]))
			screen._show_result_card(ride)
			await _frames(4)
			UiEngineerDesk.work(screen.park, ride.id, true)
			await _frames(6)
			var card: UiTestCard = null
			for layer: Control in screen.layers:
				if layer is UiTestCard:
					card = layer as UiTestCard
			var what: String = "%s at %d%% on the cover" % [entry[0], percent]
			_say(card != null, "%s: the card is open" % what)
			if card == null:
				continue
			var view: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size)).grow(0.5)
			var found: int = 0
			for button: UiButton in _buttons(card):
				if button.look != UiButton.Look.PRIMARY or button.label.is_empty():
					continue
				found += 1
				var rect: Rect2 = button.get_global_rect()
				_say(view.encloses(rect), "%s: the main button '%s' is on the screen %s" % [what, button.label, rect])
				var up: Node = button.get_parent()
				while up != null and up != card:
					var scroller: ScrollContainer = up as ScrollContainer
					if scroller != null:
						_say(scroller.get_global_rect().grow(0.5).encloses(rect), "%s: '%s' is in the visible part, with no scrolling" % [what, button.label])
					up = up.get_parent()
			_say(found == 1, "%s: one main button (%d)" % [what, found])
			card.close()
			await _frames(3)
	UiSettings.text_percent = 100
	UiSettings.apply_scale()
	UiTestCard.forget_engineered()
	UiEngineerDesk.reset()
	Shots.set(&"long_search", true)


## A coaster that passed but suits almost nobody: its card's one main button (the
## engineer's, or Fix it myself when he has no plan) is in the visible part on
## the cover screen at normal and large text.
func _calm_card() -> void:
	var Shots: GDScript = preload("res://tests/ui/shots_engineer.gd")
	var screen: UiParkScreen = await _begin("cover")
	var ids: Array = ["straight"] + Shots.TrackFx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
	var ride: Ride = Shots.TrackFx.layout(screen.park, 30, 30, Shots.clear_z(screen.park), ids, true, true, "looping_coaster")
	_say(ride != null, "a calm coaster for the card")
	if ride == null:
		return
	Shots.TrackFx.run_test(screen.park, ride.id)
	for percent: int in [100, 200]:
		UiSettings.text_percent = percent
		UiSettings.apply_scale()
		await _frames(3)
		for with_plan: bool in [true, false]:
			UiEngineerDesk.reset()
			if not with_plan:
				UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer:
					return Shots.Silent.new(park_in, id, "No change would suit 10 points more guests.")
			screen._show_result_card(ride)
			await _frames(4)
			UiEngineerDesk.work(screen.park, ride.id, true)
			await _frames(6)
			var card: UiTestCard = null
			for layer: Control in screen.layers:
				if layer is UiTestCard:
					card = layer as UiTestCard
			var what: String = "calm card, %s, %d%% on the cover" % ["with a plan" if with_plan else "no plan", percent]
			_say(card != null and card.offer != null, "%s: the card has the engineer's offer" % what)
			if card == null:
				continue
			var view: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size)).grow(0.5)
			var found: int = 0
			for button: UiButton in _buttons(card):
				if button.look != UiButton.Look.PRIMARY or button.label.is_empty():
					continue
				found += 1
				var rect: Rect2 = button.get_global_rect()
				_say(view.encloses(rect), "%s: the main button '%s' is on the screen" % [what, button.label])
				var up: Node = button.get_parent()
				while up != null and up != card:
					var scroller: ScrollContainer = up as ScrollContainer
					if scroller != null:
						_say(scroller.get_global_rect().grow(0.5).encloses(rect), "%s: '%s' is in the visible part" % [what, button.label])
					up = up.get_parent()
			_say(found == 1, "%s: one main button (%d)" % [what, found])
			card.close()
			await _frames(3)
	UiSettings.text_percent = 100
	UiSettings.apply_scale()
	UiEngineerDesk.reset()


func _scroll() -> void:
	var screen: UiParkScreen = await _begin("cover")
	var id: int = _make(screen.park, "ride")
	screen.open_panel("ride", id)
	await _frames(4)
	var panel: UiInfoPanel = screen.panels[0]
	var tall: int = int(panel._scroller.get_v_scroll_bar().max_value - panel._scroller.get_v_scroll_bar().page)
	_say(tall > 40, "the ride page on the cover is long enough to scroll (%d)" % tall)
	panel._scroller.scroll_vertical = 40
	await _frames(2)
	_say(panel.scroll_place() == 40, "scrolled to 40 (%d)" % panel.scroll_place())
	# A window dragged on Windows: same shape, panels made again.
	screen._rebuild_panels()
	await _frames(6)
	_say(screen.panels[0] != panel, "the panel was made again")
	_say(screen.panels[0].scroll_place() == 40, "and keeps its place (%d)" % screen.panels[0].scroll_place())
	await _shape("inner")
	await _frames(6)
	_say(screen.panels[0].scroll_place() >= 0, "folding open does not fail")


func _boxes() -> void:
	var screen: UiParkScreen = await _begin("inner")
	var park: Park = screen.park
	var id: int = _make(park, "ride")
	screen.open_panel("ride", id)
	await _frames(3)
	for pencil: Node in screen.panels[0].find_children("*", "Control", true, false):
		if pencil is UiRenameSheet.Pencil:
			(pencil as UiButton).pressed.emit()
	await _frames(3)
	var sheet: UiRenameSheet = screen.layers[screen.layers.size() - 1] as UiRenameSheet
	_say(sheet != null, "the rename box opens")
	if sheet != null:
		sheet.field.text = "Wild Ride"
		await _shape("cover")
		_say(sheet.field.text == "Wild Ride", "the typed text is kept through a fold")
		sheet.accept_button.pressed.emit()
		await _frames(6)
		_say(park.rides.ride(id).name == "Wild Ride", "the ride is renamed after a fold")
		_say(screen.panels.size() == 1 and screen.panels[0].title_label.text == "Wild Ride", "the new panel shows the name")
		_say(screen._retired.is_empty() and screen._layer_owner.is_empty() and screen._successor.is_empty(), "nothing waits after the box left")
	# Demolish through a fold, with the park paused.
	var id2: int = _make(park, "ride")
	if id2 == 0:
		id2 = int(park.execute(RideArea.ride_place("carousel", 44, 30, 0)).data.get("id", 0))
	for open_one: UiInfoPanel in screen.panels.duplicate():
		screen.close_panel(open_one)
	await _frames(2)
	screen.open_panel("ride", id2)
	await _frames(3)
	(screen.panels[0] as UiRidePanel)._ask_demolish()
	await _frames(3)
	var card: UiConfirm = screen.layers[screen.layers.size() - 1] as UiConfirm
	_say(card != null, "the demolish box opens")
	await _shape("inner")
	if card != null:
		card.accept_button.pressed.emit()
		await _frames(6)
		_say(park.rides.ride(id2) == null, "the ride is demolished after a fold")
		_say(screen.panels.is_empty(), "its new panel closed")
		_say(screen._retired.is_empty() and screen._layer_owner.is_empty(), "nothing waits after the demolish")
	# Fire through a fold.
	var staff_id: int = _make(park, "staff")
	screen.open_panel("staff", staff_id)
	await _frames(3)
	for button: UiButton in _buttons(screen.panels[0]):
		if button.label == "Fire":
			button.pressed.emit()
	await _frames(3)
	var fire: UiConfirm = screen.layers[screen.layers.size() - 1] as UiConfirm
	_say(fire != null, "the fire box opens")
	await _shape("cover")
	if fire != null:
		fire.accept_button.pressed.emit()
		await _frames(6)
		_say(park.staff.member(staff_id) == null, "they are gone after a fold")
		_say(screen.panels.is_empty(), "their new panel closed")
		_say(screen._retired.is_empty() and screen._layer_owner.is_empty(), "nothing waits after the firing")


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	UiScale.touch_override = 1
	UiSettings.text_percent = 100
	UiSettings.apply_scale()
	_sub = SubViewport.new()
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub.size = SHAPES["inner"]["size"]
	UiScale.density_override = float(SHAPES["inner"]["density"])
	root.add_child(_sub)
	await _frames(1)
	for kind: String in KINDS:
		for on_right: bool in [true, false]:
			await _walk(kind, on_right, ["inner", "cover", "inner"])
			await _walk(kind, on_right, ["cover", "inner", "cover"])
	await _camera()
	await _boxes()
	await _scroll()
	await _primaries()
	await _calm_card()
	await _engineer()
	print("fold: %d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)
