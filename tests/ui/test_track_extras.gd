# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The builder's new buttons (UX 4.12, 4.20, 4.20a): Build tells the hold, the
## rough spots button, the effects card, "Effects on this piece" in the ride
## panel and Edit track in one tap.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")


## A builder that has a list of rough spots to give, and says which way it was
## asked to step.
class RoughTrack extends TrackTool:
	var spots: Array[Dictionary] = []
	var pending: bool = false
	var steps: Array[int] = []

	func rough_spots() -> Array[Dictionary]:
		return spots

	func rough_pending() -> bool:
		return pending

	func next_rough(step: int = 1) -> Dictionary:
		steps.append(step)
		return {}


var park: Park
var rig: Variant
var host: ToolHost
var panel: UiTrackPanel
var nodes: Array[Node] = []
var id: int = 0


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fx.park()
	rig = Rig.new(park)
	host = rig.host
	id = Fx.start(park, 40, 30, 0, 0)
	for i: int in 6:
		assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	TrackTool.hold_told = false


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	TrackTool.hold_told = false
	Probe.reset()


func _panel_with(track: TrackTool) -> UiTrackPanel:
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	var device: Array = Probe.DEVICES[0]
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	return panel


func _segment() -> int:
	return park.rides.ride(id).track.segments.size() - 1


func test_build_told_it_came_from_a_hold() -> void:
	host.edit_track(id)
	var p: UiTrackPanel = _panel_with(host.track)
	host.track.changed.connect(p.refresh)
	var tap: UiButton = UiButton.new()
	nodes.append(tap)
	p._build(tap)
	assert_false(TrackTool.hold_told, "a plain tap is not a hold")
	var held: UiButton = UiButton.new()
	nodes.append(held)
	held.repeat_count = 2
	p._build(held)
	assert_true(TrackTool.hold_told, "a held Build tells the builder")


func test_rough_spots_button_shows_the_count_and_steps_both_ways() -> void:
	var stub: RoughTrack = RoughTrack.new()
	stub.host = host
	var p: UiTrackPanel = _panel_with(stub)
	var rough: UiButton = p.rough_button
	p._refresh_rough(false)
	assert_false(rough.visible, "no spots, nothing to show")
	stub.spots = [{"segment": 2}, {"segment": 4}, {"segment": 5}] as Array[Dictionary]
	p._refresh_rough(false)
	assert_true(rough.visible)
	assert_eq(rough.label, "Rough spots: 3")
	assert_false(rough.disabled)
	assert_eq(rough.icon, &"warn", "a mark, not color alone")
	rough.pressed.emit()
	rough.long_pressed.emit()
	assert_eq(stub.steps, [1, -1] as Array[int], "tap goes on, long press goes back")
	p._refresh_rough(true)
	assert_false(rough.visible, "the context action has the place")


func test_rough_spots_while_the_list_is_worked_out() -> void:
	var stub: RoughTrack = RoughTrack.new()
	stub.host = host
	stub.pending = true
	var p: UiTrackPanel = _panel_with(stub)
	var rough: UiButton = p.rough_button
	p._refresh_rough(false)
	assert_true(rough.visible)
	assert_eq(rough.label, "Rough spots...")
	assert_true(rough.disabled)


func test_rough_button_is_at_least_48_dp_tall_on_each_form() -> void:
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		var stub: RoughTrack = RoughTrack.new()
		stub.host = host
		stub.spots = [{"segment": 1}] as Array[Dictionary]
		if panel != null:
			panel.free()
		var p: UiTrackPanel = _panel_with(stub)
		p._refresh_rough(false)
		var rough: UiButton = p.rough_button
		assert_true(rough.size.y >= UiScale.dp(48.0) - 1.0, "%s: %f" % [str(device[0]), rough.size.y])


func test_the_test_card_has_a_rough_spots_button_that_asks_for_the_next() -> void:
	var ride: Ride = park.rides.ride(id)
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	nodes.append(card)
	var state: Dictionary = {"count": 0, "pending": true}
	card.add_rough(func() -> Dictionary: return state)
	assert_not_null(card.rough_button)
	assert_eq(card.rough_button.label, "Rough spots...")
	assert_true(card.rough_button.disabled)
	state["count"] = 2
	state["pending"] = false
	card._update_rough()
	assert_eq(card.rough_button.label, "Rough spots: 2")
	assert_false(card.rough_button.disabled)
	var asked: Array[int] = []
	card.rough_requested.connect(func(step: int) -> void: asked.append(step))
	card.rough_button.pressed.emit()
	card.rough_button.long_pressed.emit()
	assert_eq(asked, [1, -1] as Array[int])
	state["count"] = 0
	card._update_rough()
	assert_false(card.rough_button.visible, "none left, none shown")


func _fx_card(seg: int) -> UiFxCard:
	var card: UiFxCard = UiFxCard.new(park, host, id, seg, false)
	nodes.append(card)
	return card


func test_the_effects_card_has_five_buttons_of_120_by_64() -> void:
	var card: UiFxCard = _fx_card(_segment())
	assert_eq(card.buttons.size(), 5)
	assert_eq(card._title.text, "Effects: 0 of 4 on this ride.")
	for button: UiButton in card.buttons:
		assert_true(button.custom_minimum_size.x >= UiScale.dp(120.0) - 0.5)
		assert_true(button.custom_minimum_size.y >= UiScale.dp(64.0) - 0.5)
		assert_true(button.sub_label.contains("a month"), button.sub_label)
		assert_false(button.disabled)


func test_a_tap_sets_the_effect_with_one_undo_and_a_second_tap_takes_it_off() -> void:
	var seg: int = _segment()
	var card: UiFxCard = _fx_card(seg)
	var undo_before: int = host._undo.size()
	var fog: UiButton = card.find_child("Fx%d" % TrackSegment.FX_FOG, true, false) as UiButton
	fog.pressed.emit()
	assert_eq(park.rides.ride(id).track.segments[seg].fx, TrackSegment.FX_FOG)
	assert_eq(host._undo.size(), undo_before + 1, "one undo entry")
	assert_eq(card._title.text, "Effects: 1 of 4 on this ride.")
	fog = card.find_child("Fx%d" % TrackSegment.FX_FOG, true, false) as UiButton
	assert_true(fog.active and fog.tick, "on: filled with a check mark")
	assert_true(fog.sub_label.begins_with("On"), fog.sub_label)
	fog.pressed.emit()
	assert_eq(park.rides.ride(id).track.segments[seg].fx, TrackSegment.FX_NONE)
	assert_eq(host._undo.size(), undo_before + 2)


func test_the_station_greys_every_button_and_says_why_under_the_row() -> void:
	var card: UiFxCard = _fx_card(0)
	for button: UiButton in card.buttons:
		assert_true(button.disabled)
		assert_ne(button.reason, "")
	assert_true(card._why.visible)
	assert_true(card._why.text.contains("Not on the station."), card._why.text)


func test_a_sound_cycles_on_a_second_tap_and_the_remove_button_takes_it_off() -> void:
	var seg: int = _segment()
	var card: UiFxCard = _fx_card(seg)
	assert_false(card.remove_button.visible)
	var sound: UiButton = card.find_child("Fx%d" % TrackSegment.FX_SOUND, true, false) as UiButton
	sound.pressed.emit()
	var track: TrackRide = park.rides.ride(id).track
	assert_eq(track.segments[seg].fx, TrackSegment.FX_SOUND)
	assert_true(card.remove_button.visible)
	var first: int = track.segments[seg].fx_sound
	sound = card.find_child("Fx%d" % TrackSegment.FX_SOUND, true, false) as UiButton
	sound.pressed.emit()
	assert_ne(track.segments[seg].fx_sound, first, "the next sound")
	assert_true(card._sound.text.begins_with("Sound: "), card._sound.text)
	assert_true(card.remove_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	card.remove_button.pressed.emit()
	assert_eq(track.segments[seg].fx, TrackSegment.FX_NONE)
	assert_false(card.remove_button.visible)


func test_a_piece_tap_opens_the_card_but_a_rough_spot_does_not() -> void:
	host.edit_track(id)
	var p: UiTrackPanel = _panel_with(host.track)
	host.track.changed.connect(p.refresh)
	p.refresh()
	assert_eq(p.open_cards().size(), 0)
	# A tap on a built piece: the tool sets the piece and says it changed.
	host.track.selected_segment = _segment()
	host.track.changed.emit()
	var cards: Array[UiModal] = p.open_cards()
	assert_eq(cards.size(), 1)
	assert_true(cards[0] is UiFxCard)
	for card: UiModal in cards:
		card.free()
	# The same piece again is not a new tap.
	host.track.changed.emit()
	assert_eq(p.open_cards().size(), 0)
	# A rough spot selects a piece too, and opens nothing.
	p._own_select = true
	host.track.selected_segment = 1
	p._own_select = false
	p._fx_seen = 1
	host.track.changed.emit()
	assert_eq(p.open_cards().size(), 0)


func _ride_panel() -> UiRidePanel:
	# The rig's view is a stand in that cannot answer can_ride.
	host.view = null
	var ride_panel: UiRidePanel = UiRidePanel.new(id, park, host)
	nodes.append(ride_panel)
	ride_panel.refresh()
	return ride_panel


func test_the_ride_panel_offers_effects_on_the_piece_that_was_tapped() -> void:
	host.last_pick_segment = -1
	var plain: UiRidePanel = _ride_panel()
	assert_false(plain._fx_button.visible, "a tap on the ride, not a piece")
	host.last_pick_segment = _segment()
	var tapped: UiRidePanel = _ride_panel()
	assert_true(tapped._fx_button.visible)
	assert_eq(tapped._fx_button.label, "Effects on this piece")
	var layers: Array[Node] = []
	tapped.layer_requested.connect(func(layer: Control) -> void: layers.append(layer))
	tapped._fx_button.pressed.emit()
	assert_eq(layers.size(), 1)
	assert_true(layers[0] is UiFxCard)
	layers[0].free()


func test_edit_track_in_one_tap_closes_an_open_ride_and_opens_the_builder() -> void:
	var ride: Ride = park.rides.ride(id)
	ride.state = Ride.State.OPEN
	var rp: UiRidePanel = _ride_panel()
	assert_true(rp._edit_now.visible)
	var asked: Array[String] = []
	rp.request.connect(func(what: String, who: int) -> void: asked.append("%s %d" % [what, who]))
	rp._edit_now.pressed.emit()
	assert_ne(ride.state, Ride.State.OPEN, "the ride was closed")
	assert_eq(asked, ["edit_track %d" % id] as Array[String])


func test_edit_track_on_a_closed_ride_just_opens_the_builder() -> void:
	var ride: Ride = park.rides.ride(id)
	ride.state = Ride.State.CLOSED
	var rp: UiRidePanel = _ride_panel()
	assert_true(rp._edit_now.visible)
	assert_true(rp._edit_now.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	var asked: Array[String] = []
	rp.request.connect(func(what: String, who: int) -> void: asked.append("%s %d" % [what, who]))
	rp._edit_now.pressed.emit()
	assert_eq(asked, ["edit_track %d" % id] as Array[String])


func _designer_screen() -> UiParkScreen:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	var shell: UiAppShell = UiAppShell.new()
	nodes.append(shell)
	shell.make_audio = false
	shell.defs = DefLoader.new().load_all()
	shell._setup(false)
	shell._begin_new("track_designer")
	return shell.park_screen


func test_the_designer_pause_menu_has_save_design_greyed_until_a_test() -> void:
	var screen: UiParkScreen = _designer_screen()
	assert_true(screen.designer_mode)
	screen.open_pause_menu()
	var found: Array[Node] = screen.layers.back().find_children("PauseSaveDesign", "UiButton", true, false)
	assert_eq(found.size(), 1, "one Save design entry")
	var button: UiButton = found[0] as UiButton
	assert_eq(button.label, "Save design")
	assert_true(button.disabled, "nothing tested yet")
	assert_eq(button.reason, "Test it first.")
	assert_true(button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func test_a_saved_design_says_where_it_went() -> void:
	var screen: UiParkScreen = _designer_screen()
	if screen.hud.toast_label == null:
		screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen.design_saved("slot", "Bumblebee")
	assert_eq(screen.hud.toast_label.text, "Saved design: Bumblebee. It is in Build, Designs, and on the Track designer page.")
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func test_a_stage_on_the_way_says_so() -> void:
	var def: ScenarioDef = ScenarioDef.new()
	def.milestones = [{"kind": "open_rides", "target": 2}, {"kind": "guests", "target": 50, "text": "Reach 50 guests in the park."}]
	var at: int = 1
	var n: int = int(def.milestones[at]["target"])
	var given: String = str(def.milestones[at].get("text", ""))
	assert_eq(UiCampaignBook.stage_words(def, at, given, n * 2), "Halfway: %d guests in the park." % n)
	assert_eq(UiCampaignBook.stage_words(def, at, given, n * 3), "On the way: %d guests in the park." % n)
	assert_eq(UiCampaignBook.stage_words(def, at, given, n), given, "the goal itself keeps its words")
	assert_eq(UiCampaignBook.stage_words(def, at, given, 0), given)


func test_money_is_whole_dollars_from_100_up_and_cents_below() -> void:
	assert_eq(UiKit.money(1784028), "$17,840")
	assert_eq(UiKit.money(10000), "$100")
	assert_eq(UiKit.money(10099), "$100")
	assert_eq(UiKit.money(9999), "$99.99")
	assert_eq(UiKit.money(1250), "$12.50")
	assert_eq(UiKit.money(500), "$5")
	assert_eq(UiKit.money(-1784028), "-$17,840")
	assert_eq(UiKit.money(-906), "-$9.06")
	assert_eq(UiKit.money_exact(1784028), "$17,840.28", "the finance tables keep cents")


func _cars_stepper_changes(ride_panel: UiRidePanel, cars: int) -> void:
	ride_panel._op_cars.changed.emit(cars)


func test_changing_the_cars_on_an_open_track_is_not_refused_by_the_train_count() -> void:
	var track: TrackRide = park.rides.ride(id).track
	assert_false(track.is_circuit_complete(), "an open track")
	track.train_count = 3
	var cars_before: int = track.cars
	var wanted: int = cars_before + 1 if cars_before < 8 else cars_before - 1
	_cars_stepper_changes(_ride_panel(), wanted)
	assert_eq(track.cars, wanted, "the cars changed")
	assert_true(track.train_count >= 1 and track.train_count <= maxi(1, track.max_trains()), "a count the track takes")


func test_longer_trains_leave_a_train_count_that_fits() -> void:
	var closed: Ride = Fx.layout(park, 20, 40, 0, [])
	var ride: Ride = closed if closed != null else park.rides.ride(id)
	var track: TrackRide = ride.track
	track.train_count = track.max_trains()
	host.view = null
	var rp: UiRidePanel = UiRidePanel.new(ride.id, park, host)
	nodes.append(rp)
	rp.refresh()
	var longest: int = int(ride.def.track.get("cars_max", 8))
	_cars_stepper_changes(rp, longest)
	assert_eq(track.cars, longest, "the longer trains were accepted")
	assert_true(track.train_count >= 1 and track.train_count <= maxi(1, track.max_trains()), "%d trains, room for %d" % [track.train_count, track.max_trains()])
	assert_eq(rp._op_trains.value, track.train_count, "the stepper shows the count the track kept")


func test_coaster_goal_reasons_have_plain_words() -> void:
	assert_eq(UiText.coaster_reason_words("", 700, 650), "Counts")
	assert_eq(UiText.coaster_reason_words("needs_test", 0, 650), "Needs a test run")
	assert_eq(UiText.coaster_reason_words("not_open", 700, 650), "Not open yet")
	assert_eq(UiText.coaster_reason_words("too_dull", 410, 650), "Excitement 4.1, needs 6.5")
	assert_eq(UiText.coaster_reason_words("too_short", 700, 650), "Too short")
	assert_eq(UiText.coaster_reason_words("same_type", 700, 650), "You already have one of this type")


func test_the_new_elements_have_icons() -> void:
	for id: String in ["overbank", "outward_bank"]:
		assert_eq(UiTrackPanel.icon_for(id), StringName(id))
		assert_true(UiIcons.NAMES.has(id), "%s is a drawn icon" % id)


func test_trains_that_did_not_fit_are_said() -> void:
	var p: UiTrackPanel = _panel_with(host.track)
	var said: Array[String] = []
	p.hint.connect(func(text: String) -> void: said.append(text))
	p._say_trains_paid_back(0)
	p._say_trains_paid_back(1)
	p._say_trains_paid_back(3)
	assert_eq(said, ["1 train did not fit and was paid back.", "3 trains did not fit and were paid back."] as Array[String])


func test_a_layer_leaves_the_list_by_its_id_and_a_freed_one_does_not_break_it() -> void:
	var screen: UiParkScreen = _designer_screen()
	var before: int = screen.layers.size()
	var card: UiModal = UiModal.new(300.0)
	var other: UiModal = UiModal.new(300.0)
	screen.add_layer(card)
	screen.add_layer(other)
	assert_eq(screen.layers.size(), before + 2)
	screen._layer_gone(card.get_instance_id())
	assert_eq(screen.layers.size(), before + 1, "only the closed one left")
	assert_true(screen.layers.has(other))
	# A layer freed before its signal ran is dropped without touching the node.
	other.free()
	screen._layer_gone(0)
	assert_eq(screen.layers.size(), before)
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func _park_screen(scenario_id: String) -> UiParkScreen:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	var shell: UiAppShell = UiAppShell.new()
	nodes.append(shell)
	shell.make_audio = false
	shell.defs = DefLoader.new().load_all()
	shell._setup(false)
	shell._begin_new(scenario_id)
	return shell.park_screen


func test_a_panel_steps_aside_while_a_tool_is_in_hand_and_comes_back() -> void:
	var screen: UiParkScreen = _park_screen("clover_meadow_slice")
	var panel: UiInfoPanel = UiInfoPanel.new("ride", 1, screen.park, screen.tools)
	nodes.append(panel)
	screen.panels.append(panel)
	assert_true(screen._dock_wanted(), "a panel and no tool: the dock shows")
	screen.tools.start_path(true, "", 0)
	assert_false(screen._dock_wanted(), "the queue tool is in hand: the panel steps aside")
	screen.tools.close_tool()
	assert_true(screen._dock_wanted(), "the tool is put down: it comes back")
	screen.panels.clear()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func test_a_coaster_offers_its_three_extras_with_their_own_prices() -> void:
	var ride: Ride = park.rides.ride(id)
	host.view = null
	var panel_for: UiRidePanel = UiRidePanel.new(id, park, host)
	nodes.append(panel_for)
	var block: UiRideExtras = UiRideExtras.new(panel_for, ride)
	nodes.append(block)
	var ids: PackedStringArray = PackedStringArray()
	for row: Dictionary in block.rows:
		ids.append(str(row["id"]))
	assert_eq(ids, PackedStringArray(["track_lights", "station_front", "photo_plus"]))
	for row: Dictionary in block.rows:
		var button: UiButton = row["button"]
		var cost: int = RideStore.extra_price_for(ride, str(row["id"]))
		assert_true(button.label.contains(UiKit.money_whole(cost)), "%s: %s" % [str(row["id"]), button.label])
		assert_true(cost > 0)


func test_the_test_card_says_how_much_higher_the_hill_before_a_loop_should_start() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(1)
	ids.append("loop_large_r")
	ids.append("straight")
	var ride: Ride = Fx.layout(p, 10, 30, 0, ids, true, false)
	assert_not_null(ride, "built")
	if ride == null:
		return
	Fx.run_test(p, ride.id)
	var want: String = ToolText.cure_words(p, ride.id)
	assert_true(want.begins_with("The train does not get through the loop."), want)
	var card: UiTestCard = UiTestCard.new(p, ride, false)
	nodes.append(card)
	var label: Label = card.find_child("CureWords", true, false) as Label
	assert_not_null(label, "the card has the cure words")
	if label != null:
		assert_eq(label.text, want)


func test_draw_it_myself_before_the_gates_starts_the_queue_with_no_second_card() -> void:
	var screen: UiParkScreen = _park_screen("clover_meadow_slice")
	var ride_id: int = 0
	for at: Vector2i in [Vector2i(30, 30), Vector2i(36, 30), Vector2i(42, 30), Vector2i(30, 38), Vector2i(36, 38), Vector2i(42, 38)]:
		var made: CommandResult = screen.park.execute(RideArea.ride_place("carousel", at.x, at.y, 0))
		if made.ok:
			ride_id = int(made.data.get("id", 0))
			break
	assert_true(ride_id > 0, "a ride to connect")
	if ride_id == 0:
		return
	var ride: Ride = screen.park.rides.ride(ride_id)
	# The gates are placed by hand (what the gates tool does), the choice was made first.
	ride.entrance = Vector2i(ride.tile.x - 1, ride.tile.y)
	ride.exit = Vector2i(ride.tile.x - 1, ride.tile.y + 1)
	assert_false(RideLink.problem(screen.park, ride).is_empty(), "still not joined to a path")
	var layers_before: int = screen.layers.size()
	screen._draw_myself[ride_id] = true
	screen._on_queue_offered(ride_id)
	assert_eq(screen.layers.size(), layers_before, "no card comes up")
	assert_true(screen.tools.path != null and screen.tools.path.queue, "the queue tool is in hand")
	assert_false(screen._draw_myself.has(ride_id), "the choice is used up")
	screen.tools.close_tool()
	# Without the choice, the card is the answer, as before.
	screen._on_queue_offered(ride_id)
	assert_eq(screen.layers.size(), layers_before + 1, "the connect card")
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func test_switch_end_is_hidden_while_the_track_has_a_gap() -> void:
	host.edit_track(id)
	var p: UiTrackPanel = _panel_with(host.track)
	p.refresh()
	assert_true(host.track.can_switch_end(), "a whole track can switch")
	assert_true(p.controls[&"switch"].visible, "Switch end shows")
	park.rides.ride(id).track.loose_count = 1
	assert_false(host.track.can_switch_end())
	p.refresh()
	assert_false(p.controls[&"switch"].visible, "Switch end hides with a gap")


func test_the_ride_panel_says_gap_where_the_track_has_one() -> void:
	var rp: UiRidePanel = _ride_panel()
	var ride: Ride = park.rides.ride(id)
	assert_eq(rp._open_words(ride, "not_complete"), "The track is not finished yet.")
	ride.track.loose_count = 1
	assert_eq(rp._open_words(ride, "not_complete"), "There is a gap in the track. Close it in the builder.")


# Cut out (UX 4.18) ---------------------------------------------------------------

func _cut_panel() -> UiTrackPanel:
	host.edit_track(id)
	var p: UiTrackPanel = _panel_with(host.track)
	host.track.changed.connect(p.refresh)
	p.refresh()
	return p


func _pieces() -> int:
	return park.rides.ride(id).track.segments.size()


func test_the_cut_out_button_stays_off_until_the_second_piece_is_tapped() -> void:
	var p: UiTrackPanel = _cut_panel()
	var build: UiButton = p.controls[&"build"]
	assert_ne(build.label, "Cut out", "building, not cutting")
	host.track.start_cut()
	assert_true(host.track.cutting())
	assert_eq(build.label, "Cut out")
	assert_true(build.disabled, "no piece chosen")
	host.track.cut_tap(2)
	assert_true(build.disabled, "one piece chosen")
	assert_true(build.visible)
	host.track.cut_tap(_pieces() - 1)
	assert_true(host.track.cut_ready(), host.track.readout().get("line1", ""))
	assert_false(build.disabled, "two pieces chosen")
	assert_eq(build.label, "Cut out", "the words stay on the button")
	assert_true(host.track.cut_label().begins_with("Cut out "), host.track.cut_label())
	assert_eq(build.sub_label, host.track.cut_label().trim_prefix("Cut out").strip_edges(), "the count under the words")
	assert_eq(build.icon, &"", "no icon: the word fills the face")
	var cancel: UiButton = p.controls[&"undo"]
	assert_eq(cancel.label, "Cancel")
	assert_true(cancel.visible and not cancel.disabled)
	assert_true(cancel.size.x >= UiScale.dp(48.0) and cancel.size.y >= UiScale.dp(48.0))
	for key: StringName in [&"s1", &"t1", &"b1", &"extras", &"lift", &"demolish_last", &"context", &"switch"]:
		assert_false(p.controls[key].visible, "%s steps away while cutting" % key)
	assert_false(p.rough_button.visible)


func test_one_press_of_cut_out_is_one_command_and_one_undo() -> void:
	var p: UiTrackPanel = _cut_panel()
	var before: int = _pieces()
	assert_false(host.can_undo())
	host.track.start_cut()
	host.track.cut_tap(2)
	host.track.cut_tap(before - 1)
	var span: Vector2i = host.track.cut_span()
	var expect: int = before - (span.y - span.x + 1)
	var press: UiButton = UiButton.new()
	nodes.append(press)
	press.repeat_count = 3
	p._build(press)
	assert_false(host.track.cutting(), "the mode ends")
	assert_eq(_pieces(), expect, "the span is gone")
	assert_eq(p.controls[&"undo"].label, "Undo", "Undo is Undo again")
	assert_true(host.can_undo())
	host.undo()
	assert_eq(_pieces(), before, "one undo puts every piece back")
	assert_false(host.can_undo(), "it was one entry")


func test_cancel_while_cutting_changes_nothing() -> void:
	var p: UiTrackPanel = _cut_panel()
	var before: int = _pieces()
	host.track.start_cut()
	host.track.cut_tap(2)
	host.track.cut_tap(before - 1)
	var cancel: UiButton = p.controls[&"undo"]
	cancel.pressed.emit()
	assert_false(host.track.cutting())
	assert_eq(_pieces(), before)
	assert_false(host.can_undo(), "nothing was done, nothing to undo")
	assert_eq(p.controls[&"undo"].label, "Undo")
	assert_true(p.controls[&"s1"].visible, "the builder is back")
	assert_eq(host.tool_name(), "track", "the builder stays open")


func test_the_extras_tray_has_a_cut_out_button() -> void:
	var p: UiTrackPanel = _cut_panel()
	p.toggle_extras()
	assert_true(p.has_tray())
	var cut: UiButton = p.find_child("CutOut", true, false) as UiButton
	assert_not_null(cut, "Cut out in the tray")
	if cut == null:
		return
	assert_true(cut.custom_minimum_size.y >= UiScale.dp(48.0) - 1.0)
	cut.pressed.emit()
	assert_true(host.track.cutting())
	assert_false(p.has_tray(), "the tray closes")


func test_the_piece_card_starts_cut_out_with_that_piece_as_the_first() -> void:
	host.edit_track(id)
	var piece: int = 3
	var card: UiFxCard = UiFxCard.new(park, host, id, piece, false)
	nodes.append(card)
	assert_true(card.cut_button.visible)
	assert_eq(card.cut_button.label, "Cut out from here to...")
	card.cut_button.pressed.emit()
	assert_true(host.track.cutting())
	assert_eq(host.track.selected_segment, piece)
	assert_eq(host.track.readout().get("line1", ""), "Now tap the last piece to take out, or the same one again for just that piece.")
	var station_card: UiFxCard = UiFxCard.new(park, host, id, 0, false)
	nodes.append(station_card)
	assert_false(station_card.cut_button.visible, "the station stays")


func test_the_goal_chip_says_how_many_types_count() -> void:
	var screen: UiParkScreen = _park_screen("s03_pinecone_hollow")
	var goal: Dictionary = screen.park.scenario.objective(screen.park)
	assert_eq(UiText.goal_chip_line(screen.park, goal), "0 of 3 types at excitement 4.00")
	assert_true(UiText.coaster_goal_alone(screen.park.scenario.def))
	var plain: UiParkScreen = _park_screen("clover_meadow_slice")
	var plain_goal: Dictionary = plain.park.scenario.objective(plain.park)
	assert_eq(UiText.goal_chip_line(plain.park, plain_goal), UiText.goal_line(plain_goal))
	assert_false(UiText.coaster_goal_alone(plain.park.scenario.def))


func test_at_large_text_cut_out_and_cancel_grow_to_hold_their_words_and_shrink_back() -> void:
	UiScale.text_scale = 2.0
	var p: UiTrackPanel = _cut_panel()
	var build: UiButton = p.controls[&"build"]
	var cancel: UiButton = p.controls[&"undo"]
	var plain_build: float = build.size.x
	var plain_cancel: float = cancel.size.x
	host.track.start_cut()
	assert_true(build.size.x > plain_build, "Cut out is wider")
	assert_true(cancel.size.x > plain_cancel, "Cancel is wider")
	var gap: float = absf(build.position.x - cancel.position.x)
	assert_true(Rect2(build.position, build.size).intersection(Rect2(cancel.position, cancel.size)).get_area() <= 0.0, "they stand side by side, gap %f" % gap)
	assert_true(build.size.x >= UiScale.dp(48.0) and cancel.size.x >= UiScale.dp(48.0))
	cancel.pressed.emit()
	assert_false(host.track.cutting())
	assert_eq(build.size.x, plain_build, "back to the plain size")
	assert_eq(cancel.size.x, plain_cancel)
	UiScale.text_scale = 1.0


func test_over_a_gap_the_big_button_follows_the_strip_not_the_gates() -> void:
	var p: UiTrackPanel = _cut_panel()
	# Gates left from before the cut: still missing, but the circuit is open.
	host.track._start_gates()
	assert_true(host.track.gates.pending(), "the gates are missing")
	park.rides.ride(id).track.loose_count = 1
	host.track.refresh()
	p.refresh()
	var build: UiButton = p.controls[&"build"]
	var ok: bool = bool(host.track.readout().get("ok", true))
	assert_eq(build.disabled, not ok, "Build is on exactly when the strip offers a piece: %s" % host.track.readout().get("line1", ""))
	assert_false(build.label.begins_with("Place"), "the label is Build, not '%s'" % build.label)


func test_the_shuttle_context_button_fits_its_words_at_large_text() -> void:
	var shuttle: int = Fx.start(park, 40, 44, 0, 0, 6, "twin_spike")
	assert_true(shuttle > 0, "a shuttle to build")
	if shuttle == 0:
		return
	Fx.build(park, shuttle, 0, 0, 0)
	for scale: float in [1.0, 2.0]:
		UiScale.text_scale = scale
		host.edit_track(shuttle)
		var p: UiTrackPanel = _panel_with(host.track)
		p.refresh()
		var context: UiButton = p.controls[&"context"]
		assert_true(context.visible, "Finish shows from the first piece")
		var room: float = context.size.x - UiScale.dp(24.0)
		assert_true(UiFont.bold().get_string_size(context.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(context.font_sp)).x <= room, "the words fit at %f: %s" % [scale, context.label])
		assert_true(context.font_sp >= 14.0 * 0.7 - 0.01, "never under 70 percent")
		assert_true(host.track.context_label().begins_with(context.label), "the first words of the tool's label")
		if scale == 1.0:
			assert_eq(context.label, host.track.context_label(), "whole at plain size")
		panel.free()
		panel = null
	UiScale.text_scale = 1.0


func test_the_strip_ends_a_long_sentence_at_a_clause_not_in_the_middle_of_a_word() -> void:
	var p: UiTrackPanel = _panel_with(host.track)
	p.strip.size.x = UiScale.dp(260.0)
	var long: String = "Add a spike at this end: Steep up, then build until it climbs steeply."
	var fitted: String = p._strip_fit(long, false)
	assert_true(fitted.ends_with("."), fitted)
	assert_true(long.begins_with(fitted.trim_suffix(".")), "a whole start of the sentence: %s" % fitted)


func test_cards_live_through_a_change_of_shape() -> void:
	host.edit_track(id)
	var p: UiTrackPanel = _panel_with(host.track)
	p.show_result(park.rides.ride(id))
	p._show_stats()
	p.add_child(p._demolish_card("It takes the last piece."))
	assert_eq(p.open_cards().size(), 3)
	var test_card: UiTestCard = null
	for c: UiModal in p.open_cards():
		if c is UiTestCard:
			test_card = c as UiTestCard
	assert_not_null(test_card)
	var phone: Array = Probe.DEVICES[1]
	Probe.use(phone)
	p.rebuild(UiScale.form_of(Vector2(phone[1]) / float(phone[2])), false, Probe.safe(phone))
	# The result card is the same card. The other two were asked again as they were.
	var after: Array[UiModal] = p.open_cards()
	assert_eq(after.size(), 3, "no card was lost")
	assert_true(after.has(test_card), "the result card is kept")
	var confirms: int = 0
	for c2: UiModal in after:
		if c2 is UiConfirm:
			confirms += 1
			assert_true(c2.has_meta(&"reopen"))
	assert_eq(confirms, 1, "the Demolish question is asked again")
	# The cards the panel freed are queued, not counted.
	p.rebuild(UiScale.form_of(Vector2(phone[1]) / float(phone[2])), false, Probe.safe(phone))
	assert_eq(p.open_cards().size(), 3)


func test_a_failed_test_with_the_card_closed_says_where_the_engineer_is() -> void:
	host.edit_track(id)
	var p: UiTrackPanel = _panel_with(host.track)
	assert_false(p._engineer_waiting(), "nothing failed yet")
	assert_true(UiTrackPanel.ENGINEER_WAITS.contains("engineer"))
