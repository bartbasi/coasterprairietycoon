# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A button the player can see and press must do something. This walks every
## page and tab of the ride panel (a coaster, a flat ride, a stall), the
## finance and the other manage pages, and the test card, and fails on any
## visible, enabled UiButton with nothing connected to its pressed signal.
## It also presses the Listen button of the compact music row.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Carry: GDScript = preload("res://tests/track/test_track_block_carry.gd")

var park: Park
var rig: Variant
var host: ToolHost
var nodes: Array[Node] = []
var shell: UiAppShell


func before_each() -> void:
	park = Fx.park(96)
	rig = Rig.new(park)
	host = rig.host
	UiScale.text_scale = 1.0


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	rig.free_all()
	if shell != null and is_instance_valid(shell):
		shell.free()
	shell = null
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiScale.text_scale = 1.0


## Every visible, enabled UiButton under root with no listener, as a path.
static func dead_buttons(root: Node, path: String = "") -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for child: Node in root.get_children():
		var item: CanvasItem = child as CanvasItem
		if item != null and not item.visible:
			continue
		var here: String = path + "/" + String(child.name)
		var button: UiButton = child as UiButton
		if button != null and not button.disabled and button.pressed.get_connections().is_empty():
			out.append("%s (%s)" % [here, button.label])
		out.append_array(dead_buttons(child, here))
	return out


func _walk_panel(p: UiInfoPanel, what: String) -> void:
	nodes.append(p)
	for i: int in p.pages.size():
		p.select_tab(i)
		var dead: PackedStringArray = dead_buttons(p)
		assert_eq(dead.size(), 0, "%s, page %d has buttons that do nothing: %s" % [what, i, ", ".join(dead)])


func _ride_panel(id: int) -> UiRidePanel:
	host.view = null
	return UiRidePanel.new(id, park, host)


func test_a_coaster_panel_has_no_dead_buttons() -> void:
	var r: Ride = Fx.layout(park, 30, 30, 0, ["straight", "straight", "straight"], true)
	assert_not_null(r)
	if r != null:
		_walk_panel(_ride_panel(r.id), "closed coaster")


func test_a_coaster_that_failed_its_test_has_no_dead_buttons() -> void:
	var carry: Variant = Carry.new()
	var r: Ride = carry._hill_ride(park, "block", 0)
	assert_eq(carry.failures.size(), 0, str(carry.failures))
	if r != null:
		_walk_panel(_ride_panel(r.id), "failed coaster")


func test_a_flat_ride_panel_has_no_dead_buttons() -> void:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
	assert_true(made.ok)
	if made.ok:
		var id: int = int(made.data.get("id", 0))
		park.execute(RideArea.ride_set(id, "music", 1))
		_walk_panel(_ride_panel(id), "carousel")


func test_a_stall_panel_has_no_dead_buttons() -> void:
	var placed: bool = false
	for y: int in range(10, 50, 3):
		for x: int in range(5, 50, 3):
			if not placed and park.execute(RideArea.stall_place("burger_stall", x, y, 0)).ok:
				placed = true
	assert_true(placed)
	if placed:
		host.view = null
		_walk_panel(UiStallPanel.new(park.stalls.ids[0], park, host), "stall")


func test_the_test_cards_have_no_dead_buttons() -> void:
	var carry: Variant = Carry.new()
	var failed: Ride = carry._hill_ride(park, "block", 0)
	if failed != null:
		var card: UiTestCard = UiTestCard.new(park, failed, false)
		nodes.append(card)
		var dead: PackedStringArray = dead_buttons(card)
		assert_eq(dead.size(), 0, "failed card: " + ", ".join(dead))
	var good: Ride = Fx.layout(park, 30, 60, 0, ["straight", "straight", "straight"], true)
	if good != null:
		Fx.run_test(park, good.id)
		var card2: UiTestCard = UiTestCard.new(park, good, false)
		nodes.append(card2)
		var dead2: PackedStringArray = dead_buttons(card2)
		assert_eq(dead2.size(), 0, "card after a test: " + ", ".join(dead2))


func test_the_manage_pages_have_no_dead_buttons() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	var defs: DefLibrary = DefLoader.new().load_all()
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)
	shell._begin_new("clover_meadow_slice")
	var screen: UiParkScreen = shell.park_screen
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	var live: Park = screen.park
	live.finance.enabled = true
	live.finance.max_loan = 5000000
	live.finance.cash = -20300
	screen.open_manage("finance")
	var manage: UiManageScreen = null
	for layer: Control in screen.layers:
		if layer is UiManageScreen and is_instance_valid(layer):
			manage = layer as UiManageScreen
	assert_not_null(manage)
	if manage == null:
		return
	for entry: Array in UiManageScreen.TABS:
		manage.show_tab(str(entry[0]))
		var dead: PackedStringArray = dead_buttons(manage)
		assert_eq(dead.size(), 0, "manage page %s: %s" % [entry[0], ", ".join(dead)])


func test_listen_on_the_compact_row_plays_and_stops_on_a_ride_and_a_stall() -> void:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
	assert_true(made.ok)
	if not made.ok:
		return
	var id: int = int(made.data.get("id", 0))
	park.execute(RideArea.ride_set(id, "music", 2))
	var audio: AudioDirector = AudioDirector.new()
	nodes.append(audio)
	var holder: HolderWithAudio = HolderWithAudio.new()
	holder.audio = audio
	nodes.append(holder)
	var ride: Ride = park.rides.ride(id)
	var style: UiRideStyle = UiRideStyle.new(ride, ride.def, Callable(), park)
	holder.add_child(style)
	_press_listen(style, audio, 2, "ride")
	# A stall's tune sits in the same row.
	var stall_placed: bool = false
	for y: int in range(10, 50, 3):
		for x: int in range(5, 50, 3):
			if not stall_placed and park.execute(RideArea.stall_place("burger_stall", x, y, 0)).ok:
				stall_placed = true
	assert_true(stall_placed)
	if not stall_placed:
		return
	var stall: Stall = park.stalls.stall(park.stalls.ids[0])
	stall.music = 3
	var holder2: HolderWithAudio = HolderWithAudio.new()
	holder2.audio = audio
	nodes.append(holder2)
	var style2: UiRideStyle = UiRideStyle.new(stall, null, Callable(), park, "music")
	holder2.add_child(style2)
	_press_listen(style2, audio, 3, "stall")


func _press_listen(style: UiRideStyle, audio: AudioDirector, tune: int, what: String) -> void:
	var listen: UiButton = style.find_child("MusicListen", true, false) as UiButton
	assert_not_null(listen, what + ": the row has Listen")
	if listen == null:
		return
	assert_true(listen.visible)
	assert_eq(audio.auditioning(), -1)
	listen.pressed.emit()
	assert_eq(audio.auditioning(), tune, what + ": Listen plays the chosen tune")
	assert_eq(listen.label, "Stop", what + ": it says Stop while it plays")
	listen.pressed.emit()
	assert_eq(audio.auditioning(), -1, what + ": a second press stops it")
	assert_eq(listen.label, "Listen")


class HolderWithAudio extends Control:
	var audio: AudioDirector


func test_the_walker_finds_a_button_with_nothing_connected() -> void:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
	assert_true(made.ok)
	if not made.ok:
		return
	var id: int = int(made.data.get("id", 0))
	park.execute(RideArea.ride_set(id, "music", 2))
	var p: UiRidePanel = _ride_panel(id)
	nodes.append(p)
	p.select_tab(2)
	assert_eq(dead_buttons(p).size(), 0)
	var listen: UiButton = p.find_child("MusicListen", true, false) as UiButton
	assert_not_null(listen)
	if listen == null:
		return
	for connection: Dictionary in listen.pressed.get_connections():
		listen.pressed.disconnect(connection["callable"])
	var found: PackedStringArray = dead_buttons(p)
	assert_eq(found.size(), 1, "the walker sees the dead Listen: " + str(found))


func test_the_better_camera_says_it_waits_for_a_photo_piece() -> void:
	var r: Ride = Fx.layout(park, 30, 30, 0, ["straight", "straight", "straight"], true)
	assert_not_null(r)
	if r == null:
		return
	assert_false(RideStore.has_photo_piece(r), "no photo piece on this track")
	var p: UiRidePanel = _ride_panel(r.id)
	nodes.append(p)
	p.select_tab(2)
	var note: Label = p.find_child("PhotoNote", true, false) as Label
	assert_not_null(note, "the camera row has a note")
	if note == null:
		return
	assert_false(note.visible, "nothing to say before it is bought")
	r.extras |= RideStore.extra_bit("photo_plus")
	p.refresh()
	for extras: Node in p.find_children("*", "UiRideExtras", true, false):
		(extras as UiRideExtras).refresh()
	assert_true(note.visible, "bought, no photo piece")
	assert_eq(note.text, "Waits for a photo piece on the track.")
	assert_eq(RideStore.photo_extra(r), 0, "it does nothing yet")
