# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Folding and unfolding with info panels open (UX 2.6, 8.1). What can be proved
## without a running screen: after every change of shape the dock is as wide as
## the panel should be (never wider, the bug of the fourth finger round), no
## panel asks for more than the panel width, every button in a panel asks for at
## least 48 dp at the new scale (panels are made again, because their sizes are
## pixels from the shape they were built in), panels over the Compact limit
## close with the newest kept, and a closed one stays closed. Where the panel
## and its Close really lie on screen is checked by tests/ui/finger_fold.gd in a
## window. The shapes are the inner screen 829 x 690 dp (2.316 px per dp) and
## the cover 881 x 344 dp (3.136).

const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

const SHAPES: Dictionary = {
	"inner": {"k": 2.316, "px": Vector2(1920.0, 1598.0)},
	"cover": {"k": 3.136, "px": Vector2(2765.0, 1080.0)},
}
const KINDS: Array[String] = ["ride", "stall", "guest", "staff", "scenery"]

var defs: DefLibrary
var screen: UiParkScreen
var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	UiScale.touch_override = 1
	UiScale.text_scale = 1.0
	defs = DefLoader.new().load_all()
	_fresh()


func _fresh() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiScale.k = 2.316
	UiScale.density_override = 2.316
	screen = UiParkScreen.new()
	nodes.append(screen)
	assert_eq(screen.start_new(defs, defs.scenario("sandbox_meadow"), null), "", "starts")
	park = screen.park
	park.finance.cash = 50_000_000
	_shape("inner")


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	Probe.reset()
	UiScale.k = 1.0


## Puts the screen in a shape and does what a fold does to the panels.
func _shape(name_text: String) -> void:
	var spec: Dictionary = SHAPES[name_text]
	UiScale.k = float(spec["k"])
	UiScale.density_override = float(spec["k"])
	var px: Vector2 = spec["px"]
	screen._safe = Rect2(Vector2.ZERO, px)
	screen.form = UiScale.form_of(px / UiScale.k)
	screen._rebuild_panels()
	if screen.form == UiScale.Form.WIDE:
		screen._dock_on_right = true
	screen._layout_dock()


func _make(kind: String) -> int:
	match kind:
		"ride":
			var made: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
			return int(made.data.get("id", 0)) if made.ok else 0
		"stall":
			for y: int in range(10, 50, 3):
				for x: int in range(5, 50, 3):
					var placed: CommandResult = park.execute(RideArea.stall_place("burger_stall", x, y, 0))
					if placed.ok:
						return int(placed.data.get("id", 0))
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
			for x: int in range(10, 40, 3):
				var tree: CommandResult = park.execute(WorldArea.scenery_place("tree_birch", x, 20, 0))
				if tree.ok:
					return int(tree.data.get("id", 0))
	return 0


func _check_panels(what: String) -> void:
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
	var width: float = screen._dock_width_px
	assert_true(screen.dock.visible, what + ": the dock shows")
	assert_true(screen.dock.size.x <= width + 1.0, "%s: the dock is %.0f dp wide, not %.0f" % [what, screen.dock.size.x / UiScale.k, width / UiScale.k])
	var box: Rect2 = Rect2(screen.dock.position, Vector2(width, screen.dock.size.y))
	assert_true(screen._safe.grow(0.5).encloses(box), "%s: the dock %s lies inside the safe area %s" % [what, box, screen._safe])
	for panel: UiInfoPanel in screen.panels:
		assert_true(panel.get_combined_minimum_size().x <= width + 1.0, "%s: the %s panel asks for %.0f dp" % [what, panel.kind, panel.get_combined_minimum_size().x / UiScale.k])
		var closes: int = 0
		for i: int in maxi(1, panel.pages.size()):
			if not panel.pages.is_empty():
				panel.select_tab(i)
			for button: UiButton in Probe.buttons(panel):
				var name_text: String = button.label if not button.label.is_empty() else str(button.icon)
				assert_true(button.custom_minimum_size.x >= minimum and button.custom_minimum_size.y >= minimum,
					"%s: %s panel, tab %d: '%s' asks for %s px, wants %.0f" % [what, panel.kind, i, name_text, str(button.custom_minimum_size), minimum])
				if i == 0 and button.tooltip_text == "Close":
					closes += 1
		assert_eq(closes, 1, "%s: the %s panel has its Close" % [what, panel.kind])
		if not panel.pages.is_empty():
			panel.select_tab(0)


func _walk(kind: String, on_right: bool, route: Array[String]) -> void:
	_fresh()
	_shape(route[0])
	var id: int = _make(kind)
	assert_true(id != 0, "a %s to show" % kind)
	if id == 0:
		return
	screen.open_panel(kind, id)
	assert_eq(screen.panels.size(), 1, "the panel opens")
	screen._dock_on_right = on_right
	screen._layout_dock()
	_check_panels("%s %s, first" % [kind, route[0]])
	for i: int in range(1, route.size()):
		_shape(route[i])
		assert_eq(screen.panels.size(), 1, "%s stays open through the change to %s" % [kind, route[i]])
		_check_panels("%s on the %s, to the %s" % [kind, "right" if on_right else "left", route[i]])


func test_every_kind_of_panel_survives_inner_then_cover_then_inner() -> void:
	for kind: String in KINDS:
		for on_right: bool in [true, false]:
			_walk(kind, on_right, ["inner", "cover", "inner"])


func test_every_kind_of_panel_survives_cover_then_inner_then_cover() -> void:
	for kind: String in KINDS:
		for on_right: bool in [true, false]:
			_walk(kind, on_right, ["cover", "inner", "cover"])


func test_the_dock_is_the_panel_width_after_going_back_to_the_inner_screen() -> void:
	# The bug: the dock was sized while a panel still held the cover's width.
	screen.open_panel("ride", _make("ride"))
	_shape("cover")
	_shape("inner")
	var most: float = UiScale.dp(UiParkScreen.FOLD_PANEL_DP) + 1.0
	assert_true(screen.dock.size.x <= most, "dock %.0f dp" % (screen.dock.size.x / UiScale.k))
	assert_true(screen.panels[0].custom_minimum_size.x <= most, "panel %.0f dp" % (screen.panels[0].custom_minimum_size.x / UiScale.k))


func test_a_panel_keeps_its_tab_through_a_change_of_shape() -> void:
	screen.open_panel("ride", _make("ride"))
	screen.panels[0].select_tab(2)
	_shape("cover")
	assert_eq(screen.panels[0].current_tab(), 2)
	_shape("inner")
	assert_eq(screen.panels[0].current_tab(), 2)


func test_folding_closes_the_older_panels_and_unfolding_does_not_bring_them_back() -> void:
	screen.open_panel("ride", _make("ride"))
	screen.open_panel("stall", _make("stall"))
	assert_eq(screen.panels.size(), 2, "the inner screen holds two")
	_shape("cover")
	assert_eq(screen.panels.size(), 1, "the cover holds one")
	assert_eq(screen.panels[0].kind, "stall", "the newest stays")
	_shape("inner")
	assert_eq(screen.panels.size(), 1, "closed stays closed")
	assert_eq(screen.panels[0].kind, "stall")
	_check_panels("after the round trip")


func test_the_ride_camera_buttons_are_made_again_at_the_new_scale() -> void:
	var cam: UiRideView = UiRideView.new(null)
	nodes.append(cam)
	var heights: Array[float] = []
	for name_text: String in ["inner", "cover", "inner"]:
		UiScale.k = float(SHAPES[name_text]["k"])
		var safe: Rect2 = Rect2(Vector2.ZERO, SHAPES[name_text]["px"])
		cam._build_row(safe)
		var need: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
		for button: UiButton in [cam._leave, cam._seat]:
			assert_true(button.custom_minimum_size.x >= need and button.custom_minimum_size.y >= need,
				"%s: '%s' asks for %s px, wants %.0f" % [name_text, button.label, str(button.custom_minimum_size), need])
		assert_true(safe.encloses(Rect2(cam._row.position, cam._row.get_combined_minimum_size())), "%s: the buttons lie inside the screen" % name_text)
		assert_eq(cam.get_child_count(), 1, "one row, the old one is gone")
		heights.append(cam._leave.custom_minimum_size.y)
	assert_true(heights[1] > heights[0], "the cover's buttons are bigger in pixels")


# Boxes a panel opened, kept through a change of shape ----------------------------------------
# A box (rename, sign words, demolish, fire, overhaul) acts through the panel that opened
# it. When the screen changes shape the panel is made again, and the old one waits out of
# the dock until the box leaves. A box leaving the tree is what _layer_gone hears, so the
# tests call it where a running screen would.

## The newest box on the screen.
func _box() -> Control:
	return screen.layers[screen.layers.size() - 1] as Control


func _confirm_accept(card: Control) -> void:
	(card as UiConfirm).accept_button.pressed.emit()


## The box has left: what a running screen does when its tree_exited fires.
func _box_leaves(box: Control) -> void:
	screen._layer_gone(box.get_instance_id())


func _find_button(root: Node, label: String) -> UiButton:
	for button: UiButton in Probe.buttons(root):
		if button.label == label:
			return button
	return null


## Opens a panel, lets open_box open a box from it, changes the shape. Returns
## [old panel, box].
func _box_then_fold(kind: String, id: int, open_box: Callable) -> Array:
	screen.open_panel(kind, id)
	var old: UiInfoPanel = screen.panels[0]
	open_box.call(old)
	var box: Control = _box()
	_shape("cover")
	assert_eq(screen.panels.size(), 1, "one new panel in the dock")
	assert_ne(screen.panels[0], old, "the panel was made again")
	assert_true(is_instance_valid(old), "the old panel waits, it is not freed")
	assert_true(screen._retired.has(old), "and is kept out of the dock")
	assert_null(old.get_parent(), "not in the dock")
	assert_true(is_instance_valid(box) and box.get_parent() == screen, "the box stays")
	return [old, box]


func _settled(old: UiInfoPanel, what: String) -> void:
	assert_true(old.is_queued_for_deletion(), what + ": the old panel is let go")
	assert_true(screen._retired.is_empty(), what + ": nothing waits")
	assert_true(screen._layer_owner.is_empty(), what + ": no box is remembered")
	assert_true(screen._successor.is_empty(), what + ": no successor is remembered")
	old.free()


func test_rename_through_a_fold_keeps_the_text_and_renames() -> void:
	var id: int = _make("ride")
	var held: Array = _box_then_fold("ride", id, func(panel: UiInfoPanel) -> void:
		for pencil: Node in panel.find_children("*", "Control", true, false):
			if pencil is UiRenameSheet.Pencil:
				(pencil as UiButton).pressed.emit())
	var old: UiInfoPanel = held[0]
	var sheet: UiRenameSheet = held[1] as UiRenameSheet
	assert_not_null(sheet, "the rename box is open")
	sheet.field.text = "Wild Ride"
	_shape("inner")
	assert_eq(sheet.field.text, "Wild Ride", "the typed text is kept through another change")
	sheet.accept_button.pressed.emit()
	assert_eq(park.rides.ride(id).name, "Wild Ride", "the ride has the new name")
	_box_leaves(sheet)
	assert_eq(screen.panels[0].title_label.text, "Wild Ride", "the new panel shows it")
	_settled(old, "rename")


func test_sign_words_through_a_fold() -> void:
	var made: CommandResult = park.execute(WorldArea.scenery_place("text_sign", 12, 20, 0))
	assert_true(made.ok)
	var id: int = int(made.data.get("id", 0))
	var held: Array = _box_then_fold("scenery", id, func(panel: UiInfoPanel) -> void: (panel as UiSceneryPanel).write_words())
	var old: UiInfoPanel = held[0]
	var sheet: UiSignSheet = held[1] as UiSignSheet
	assert_not_null(sheet)
	sheet.field.text = "Rides this way"
	sheet.accept_button.pressed.emit()
	_box_leaves(sheet)
	assert_eq((screen.panels[0] as UiSceneryPanel).words(), "Rides this way", "the new panel has the words")
	_settled(old, "sign words")


func test_demolish_a_ride_through_a_fold() -> void:
	var id: int = _make("ride")
	var held: Array = _box_then_fold("ride", id, func(panel: UiInfoPanel) -> void: (panel as UiRidePanel)._ask_demolish())
	var old: UiInfoPanel = held[0]
	_confirm_accept(held[1])
	assert_null(park.rides.ride(id), "the ride is gone")
	assert_true(screen.panels.is_empty(), "the new panel closed, as the old one would have")
	_box_leaves(held[1])
	_settled(old, "demolish ride")


func test_demolish_a_stall_through_a_fold() -> void:
	var id: int = _make("stall")
	var held: Array = _box_then_fold("stall", id, func(panel: UiInfoPanel) -> void: _find_button(panel, "Demolish").pressed.emit())
	var old: UiInfoPanel = held[0]
	_confirm_accept(held[1])
	assert_null(park.stalls.stall(id), "the stall is gone")
	assert_true(screen.panels.is_empty(), "the new panel closed")
	_box_leaves(held[1])
	_settled(old, "demolish stall")


func test_fire_through_a_fold() -> void:
	var id: int = _make("staff")
	var held: Array = _box_then_fold("staff", id, func(panel: UiInfoPanel) -> void: _find_button(panel, "Fire").pressed.emit())
	var old: UiInfoPanel = held[0]
	_confirm_accept(held[1])
	assert_null(park.staff.member(id), "they left the park")
	assert_true(screen.panels.is_empty(), "the new panel closed")
	_box_leaves(held[1])
	_settled(old, "fire")


func test_overhaul_through_a_fold() -> void:
	var id: int = _make("ride")
	var ride: Ride = park.rides.ride(id)
	ride.state = Ride.State.CLOSED
	ride.opened_tick = 0
	park.clock.tick = 25 * SimClock.TICKS_PER_MONTH
	var held: Array = _box_then_fold("ride", id, func(panel: UiInfoPanel) -> void:
		for block: Node in panel.find_children("*", "VBoxContainer", true, false):
			if block is UiRideOverhaul:
				(block as UiRideOverhaul).button.pressed.emit())
	var old: UiInfoPanel = held[0]
	assert_true(held[1] is UiConfirm, "the overhaul asks first")
	_confirm_accept(held[1])
	assert_true(ride.overhaul_until > 0, "the overhaul is under way")
	_box_leaves(held[1])
	for block2: Node in screen.panels[0].find_children("*", "VBoxContainer", true, false):
		if block2 is UiRideOverhaul:
			(block2 as UiRideOverhaul).refresh()
			assert_true((block2 as UiRideOverhaul).note.text.begins_with("Under overhaul"), (block2 as UiRideOverhaul).note.text)
	_settled(old, "overhaul")


func test_a_box_that_closes_without_acting_lets_the_old_panel_go() -> void:
	var id: int = _make("ride")
	var held: Array = _box_then_fold("ride", id, func(panel: UiInfoPanel) -> void: (panel as UiRidePanel)._ask_demolish())
	var old: UiInfoPanel = held[0]
	# Cancel: the box leaves and nothing happens.
	_box_leaves(held[1])
	assert_not_null(park.rides.ride(id), "the ride stays")
	assert_eq(screen.panels.size(), 1, "so does its panel")
	_settled(old, "cancel")


func test_the_screen_going_away_frees_a_panel_that_still_waits() -> void:
	var id: int = _make("ride")
	var held: Array = _box_then_fold("ride", id, func(panel: UiInfoPanel) -> void: (panel as UiRidePanel)._ask_demolish())
	var old: UiInfoPanel = held[0]
	nodes.erase(screen)
	screen.free()
	assert_false(is_instance_valid(old), "no panel is left behind")


func test_a_panel_made_again_while_the_camera_follows_says_so() -> void:
	var id: int = _make("staff")
	screen.open_panel("staff", id)
	var old: UiInfoPanel = screen.panels[0]
	old.toggle_follow()
	assert_true(old.is_following())
	_shape("cover")
	var fresh: UiInfoPanel = screen.panels[0]
	assert_ne(fresh, old)
	assert_true(fresh.is_following(), "the new panel follows")
	assert_eq(fresh.follow_button.label, "Follow: on")
	assert_true(screen.tools.follow, "and so does the camera")
	# One that did not follow stays off.
	fresh.stop_follow()
	_shape("inner")
	assert_false(screen.panels[0].is_following())
	assert_eq(screen.panels[0].follow_button.label, "Follow: off")


func test_the_ride_camera_a_panel_asked_for_does_not_hold_it_back() -> void:
	var id: int = _make("ride")
	screen.open_panel("ride", id)
	var old: UiInfoPanel = screen.panels[0]
	var cam: UiRideView = UiRideView.new(null)
	old.layer_requested.emit(cam)
	assert_true(screen.layers.has(cam))
	_shape("cover")
	_shape("inner")
	assert_eq(screen.panels.size(), 1, "one ride panel")
	assert_eq(screen.panels[0].object_id, id)
	assert_true(screen._retired.size() <= 1, "at most the first old panel waits")
	# Leave.
	_box_leaves(cam)
	assert_true(screen._retired.is_empty(), "nothing waits after Leave")
	assert_true(screen._layer_owner.is_empty())
	assert_true(screen._successor.is_empty())
	assert_eq(screen.panels.size(), 1, "still one ride panel")
	assert_true(old.is_queued_for_deletion())
	old.free()
	cam.free()


func test_a_dock_wider_than_the_screen_leaves_no_room_not_a_negative_one() -> void:
	screen.open_panel("ride", _make("ride"))
	screen._dock_width_px = screen._safe.size.x * 2.0
	screen._update_free_view()
	var free: Rect2 = screen.tools.free_view()
	assert_true(free.size.x >= 0.0 and free.size.y >= 0.0, "the free view is %s" % str(free.size))
	# The point of a ride in a view with no room counts as in view and is no error.
	assert_true(screen._free_view_has(screen.panels[0].position_in_world()))
	screen.tools.set_free_view(Rect2(10.0, 10.0, -20.0, -20.0))
	assert_true(screen._free_view_has(screen.panels[0].position_in_world()), "a negative free view is no error either")
