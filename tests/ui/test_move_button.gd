# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Move on the ride page and in the builder's Extras (UX 5.11). A closed ride
## asks the screen for the move tool at once. An open ride asks one question
## first: Close and move, or Not now. A ride that can't move says why.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")
const RideFakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	park = Fx.park(96, 12)


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()


func _coaster() -> Ride:
	var d: TrackDesign = park.defs.designs[HOPPER]
	var res: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), 40, 40, 12, 1))
	assert_true(res.ok, "placed")
	return park.rides.ride(int(res.data["id"])) if res.ok else null


func _panel(r: Ride, p: Park = null) -> UiRidePanel:
	var panel: UiRidePanel = UiRidePanel.new(r.id, p if p != null else park, null)
	nodes.append(panel)
	panel.refresh()
	return panel


func test_a_closed_coaster_asks_for_the_tool_at_once() -> void:
	var r: Ride = _coaster()
	if r == null:
		return
	var panel: UiRidePanel = _panel(r)
	assert_true(panel._move.visible, "Move is on the page")
	assert_false(panel._move.disabled)
	assert_true(panel._move.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "48 dp tall")
	var asked: Array = []
	panel.request.connect(func(what: String, id: int) -> void: asked.append([what, id]))
	var layers: Array = []
	panel.layer_requested.connect(func(layer: Control) -> void: layers.append(layer))
	panel._move.pressed.emit()
	assert_eq(asked, [["move", r.id]])
	assert_true(layers.is_empty(), "no question for a closed ride")


func test_an_open_ride_asks_close_and_move_or_not_now() -> void:
	var r: Ride = _coaster()
	if r == null:
		return
	r.state = Ride.State.OPEN
	var panel: UiRidePanel = _panel(r)
	assert_false(panel._move.disabled, "it can be asked")
	var asked: Array = []
	panel.request.connect(func(what: String, id: int) -> void: asked.append([what, id]))
	var layers: Array = []
	panel.layer_requested.connect(func(layer: Control) -> void: layers.append(layer))
	panel._move.pressed.emit()
	assert_eq(layers.size(), 1, "one question")
	var card: UiConfirm = layers[0] as UiConfirm
	assert_not_null(card)
	if card == null:
		return
	nodes.append(card)
	var words: String = ""
	for node: Node in card.find_children("*", "", true, false):
		if node is Label:
			words += (node as Label).text + "|"
		elif node is UiButton:
			words += (node as UiButton).label + "|"
	assert_true(words.contains(UiRidePanel.MOVE_QUESTION), words)
	assert_true(words.contains("Close and move") and words.contains("Not now"), words)
	assert_true(asked.is_empty(), "nothing yet")
	card.accepted.emit()
	assert_ne(r.state, Ride.State.OPEN, "closed")
	assert_eq(asked, [["move", r.id]], "then the tool")


func test_close_and_move_tells_the_tool_to_open_it_again() -> void:
	var r: Ride = _coaster()
	if r == null:
		return
	r.state = Ride.State.OPEN
	var rig: Variant = Rig.new(park)
	var panel: UiRidePanel = UiRidePanel.new(r.id, park, rig.host)
	nodes.append(panel)
	panel.refresh()
	var layers: Array = []
	panel.layer_requested.connect(func(layer: Control) -> void: layers.append(layer))
	panel.request.connect(func(what: String, id: int) -> void:
		if what == "move":
			rig.host.start_move(id))
	panel._move.pressed.emit()
	var card: UiConfirm = layers[0] as UiConfirm if layers.size() == 1 else null
	if card == null:
		fail("one question")
		rig.free_all()
		return
	nodes.append(card)
	card.accepted.emit()
	var tool: MoveTool = rig.host.designing as MoveTool
	assert_not_null(tool, "the move tool is open")
	assert_true(tool != null and tool.reopen, "and opens the ride again after the move")
	assert_eq(rig.host.move_reopen, 0, "taken by that tool")
	rig.host.close_tool()
	assert_eq(r.state, Ride.State.CLOSED, "left at once: it can't open (never tested), so it stays closed")
	rig.free_all()


func test_a_broken_ride_says_why_it_cannot_move() -> void:
	var r: Ride = _coaster()
	if r == null:
		return
	r.state = Ride.State.BROKEN
	var panel: UiRidePanel = _panel(r)
	assert_true(panel._move.disabled)
	assert_eq(panel._move.reason, ToolText.move_reason(park, CommandResult.failure("broken", {"ride": r.id})))


func test_a_flat_ride_has_move_too() -> void:
	var p: Park = RideFakes.park()
	var r: Ride = RideFakes.connected_carousel(p)
	var panel: UiRidePanel = _panel(r, p)
	assert_true(panel._move.visible)
	assert_false(panel._move.disabled)


func test_the_builder_extras_have_move() -> void:
	Probe.use(Probe.DEVICES[0])
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var id: int = Fx.start(park, 40, 30, 12, 0)
	assert_true(id != 0, "a station")
	for i: int in 4:
		Fx.build(park, id, 0, 0, 0)
	host.edit_track(id)
	assert_not_null(host.track, "the builder is open")
	if host.track == null:
		rig.free_all()
		return
	var panel: UiTrackPanel = UiTrackPanel.new()
	nodes.append(panel)
	panel.tools = host
	panel.park = park
	panel.track = host.track
	var device: Array = Probe.DEVICES[0]
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	panel.toggle_extras()
	var move: UiButton = null
	for node: Node in panel.find_children("MoveRide", "", true, false):
		move = node as UiButton
	assert_not_null(move, "Move is in Extras")
	if move != null:
		move.pressed.emit()
		assert_eq(host.tool_name(), "move_ride", "the move tool opens on the coaster")
		var tool: MoveTool = host.designing as MoveTool
		assert_true(tool != null and tool.from_builder and tool.ride_id == id)
	host.close_tool()
	rig.free_all()
