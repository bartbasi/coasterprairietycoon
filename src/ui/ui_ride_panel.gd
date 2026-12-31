# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiRidePanel
extends UiInfoPanel
## The ride panel (UX 8.2): Status, Ratings, Operation and Upkeep. A value the
## simulation does not know yet shows as a dash with the reason under it. The
## panel sends commands through Park.execute() and reads everything else.

const LOAD_RULES: PackedStringArray = ["Any number", "A quarter full", "Half full", "Three quarters full", "Full"]

var _ride: Ride
var _state_icon: UiIconView
var _state_label: Label
var _note: Label
var _open: UiButton
var _close: UiButton
var _test: UiButton
## The repair a failed test offers (TrackArea.repair).
var _fix: UiButton
## The park engineer and Fix it myself, above the one tap repair.
var engineer_offer: UiEngineerOffer
var _keep: UiButton
## Cars in a train. The train count that goes with the new number is the one
## the ride has now, or the most the track takes with that many cars
## (TrackRide.max_trains_with, the number track_trains checks against),
## whichever is smaller. An open track takes one train, so a count it cannot
## hold would refuse the whole change. Asked once per tap.
func _change_cars(cars: int) -> void:
	if _ride == null or _ride.track == null:
		return
	var trains: int = mini(_ride.track.train_count, _ride.track.max_trains_with(cars))
	run(TrackArea.track_trains(object_id, trains, cars))
	# The Trains stepper shows the count the track kept.
	refresh()


## Edit track in one tap: closes the ride, then opens the builder.
var _edit_now: UiButton
var _edit_hint: Label
## Move the whole ride (UX 5.11). An open ride asks first.
var _move: UiButton
const MOVE_QUESTION: String = "It closes first, and its guests leave."
## Effects on this piece: shown when the panel opened from a tap on a built piece.
var _fx_button: UiButton
var _pick_segment: int = -1
## Rides along in the perspective ride camera (UX 12). Shown while the ride
## can be ridden: open or testing, with a train or seats.
var _ride_it: UiButton
var _entrance: UiButton
var _exit: UiButton
var _problem: Label
## Joins the ride to the paths with one tap (RideLink). Shown whenever guests
## cannot get in or out, open or not.
var _connect: UiButton
var _link_problem: String = ""
var _link_lines: String = ""
var _link_key: Array = []
## The tiles of an exit path that only touches the queue, lit while its words show.
var _queue_only_tiles: Array[Vector2i] = []
var _lit: bool = false
var _price_box: VBoxContainer
var _price: UiStepper
var _suggest: UiButton
var _price_hint: Label
## Where guests pay at the gate: the page says so in place of the price (gate only)
## or under it (both), and the button goes to the entrance fee.
var _gate_box: VBoxContainer
var _gate_words: Label
var _gate_button: UiButton
var _also_gate: Label
var _queue: Label
var _wait: Label
var _riders: Label
## "Not for small children", for a ride whose definition says so.
var _small_note: Label
var _last_month: Label
var _income: Label
var _profit: Label
var _suits: Label
## A transport ride's stations, one line each, and what is missing at each.
var _stations_box: VBoxContainer
var _stations_key: String = ""
var _place_gates: UiButton
## The photo section's booth: a line, and a button that opens the booth.
var _photo_note: Label
var _photo_button: UiButton
var _photo_stall: int = 0
## Scenery and theme bonus lines on the Ratings page.
var _bonus_note: Label
var _theme_note: Label
var _goal_note: Label
## What would raise this coaster to the goal, kept for the numbers it came from.
var _raise_key: String = ""
var _raise_text: String = ""
var _min_label: Label
## A chairlift's cable never stops: the three waiting settings mean nothing.
var _cable_ride: bool = false
var _cable_labels: Array[Label] = []
var _op_laps: UiStepper
var _laps_note: Label
var _ratings: Dictionary[String, Dictionary] = {}
var _appeal: Label
var _why_box: VBoxContainer
var _why_key: String = ""
var _reasons_box: VBoxContainer
var _reasons_key: String = ""
var _measure_box: VBoxContainer
var _unknown_note: Label
var _op_duration: UiStepper
var _op_boats: UiStepper
## Shown while the ride waits to be demolished.
var _demolish: UiButton
var _spare: UiButton
## Shown on a crashed ride: replaces the trains at their price (DESIGN 9.12).
var _clear: UiButton
var _op_load: UiStepper
var _op_min: UiStepper
var _op_max: UiStepper
var _op_trains: UiStepper
## Why Plus is grey on the trains stepper, in words.
var _trains_note: Label
var _op_cars: UiStepper
var _speed_steppers: Dictionary[String, UiStepper] = {}
var _speed_note: Label
var _edit_track: UiButton
var _reliability: Label
var _condition: Dictionary
var _inspected: Label
var _interval: UiStepper
var _breakdowns: Label
var _hire: UiButton
var _hire_then: Label
var _running_cost: Label
var _age: Label


func _init(ride_id: int = 0, shown_park: Park = null, tool_host: ToolHost = null) -> void:
	super("ride", ride_id, shown_park, tool_host, &"ride")
	_ride = park.rides.ride(ride_id) if park != null else null
	if _ride == null:
		return
	title_icon.icon = UiCatalog.ride_icon(_ride.def)
	# The piece the tap that opened this panel landed on (-1 when it was not a piece).
	if tools != null and _ride.is_tracked() and not TrackFx.options(park, ride_id, tools.last_pick_segment).is_empty():
		_pick_segment = tools.last_pick_segment
	_build_status(add_tab("Status"))
	_build_ratings(add_tab("Ratings"))
	_build_operation(add_tab("Operation"))
	_build_upkeep(add_tab("Upkeep"))
	if UiEditorStartTab.wanted(park):
		UiEditorStartTab.build_ride(self, add_tab("Start"), _ride)
	UiLookPage.attach(self, "ride")
	UiRenameSheet.attach(self, func(new_name: String) -> Dictionary: return RideArea.ride_rename(object_id, new_name), RideArea.NAME_MAX, _ride.is_tracked())
	refresh()


func gone() -> bool:
	return park == null or park.rides.ride(object_id) == null


func position_in_world() -> Vector3:
	return park.rides.position_of(park, _ride) if _ride != null else Vector3.ZERO


## A row that drops its last item under the others when the panel is narrow
## (large text on a phone), as the stall panel does for its price row.
func _flow_row() -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	return row


func _build_status(page: VBoxContainer) -> void:
	UiRecordBadge.add_to(page, park, object_id)
	var head: HBoxContainer = UiKit.hbox(8.0)
	_state_icon = UiIconView.new(&"check", 28.0, UiPal.INK)
	head.add_child(_state_icon)
	_state_label = UiKit.heading("")
	head.add_child(_state_label)
	page.add_child(head)
	_note = UiKit.label("", 13.0, UiPal.SOFT)
	page.add_child(_note)
	# One tap hires a mechanic (the wage is in the button); mechanics go to a broken ride on their own.
	_hire = UiKit.button("Hire a mechanic", UiButton.Look.PRIMARY, &"staff", 120.0, 48.0)
	_hire.visible = false
	_hire.pressed.connect(func() -> void:
		if run(StaffArea.staff_hire("mechanic")):
			say("Hired a mechanic. They will go to %s." % _ride.name, true)
		refresh())
	page.add_child(_hire)
	_hire_then = UiKit.label("", 13.0, UiPal.SOFT)
	_hire_then.visible = false
	page.add_child(_hire_then)
	_spare = UiKit.primary("Keep this ride")
	_spare.visible = false
	_spare.pressed.connect(func() -> void:
		if run(RideArea.ride_demolish_cancel(object_id)):
			say("%s stays. Open it again when you like." % _ride.name, true)
		refresh())
	page.add_child(_spare)
	var buttons: HBoxContainer = UiKit.hbox(6.0)
	_open = UiKit.primary("Open")
	_open.pressed.connect(func() -> void:
		if run(RideArea.ride_open(object_id)):
			say("%s is open." % _ride.name, true)
		refresh())
	buttons.add_child(_open)
	_close = UiKit.button("Close", UiButton.Look.NORMAL, &"", 88.0, 56.0)
	_close.pressed.connect(func() -> void:
		run(RideArea.ride_close(object_id))
		refresh())
	buttons.add_child(_close)
	_test = UiKit.button("Test", UiButton.Look.NORMAL, &"test", 88.0, 56.0)
	_test.pressed.connect(func() -> void:
		if run(RideArea.ride_test(object_id, false)):
			say("Test starts when the game runs." if tools != null and tools.paused() else "Test started.", true)
		refresh())
	buttons.add_child(_test)
	page.add_child(buttons)
	_fix = UiKit.primary("Fix it")
	_fix.name = &"FixButton"
	_fix.fit_text = false
	_fix.visible = false
	_fix.pressed.connect(func() -> void: request.emit("fix", object_id))
	page.add_child(_fix)
	# Above Open and Test: the repair is the next thing to do after a failed test.
	page.move_child(_fix, buttons.get_index())
	if _ride.is_tracked():
		engineer_offer = UiEngineerOffer.new(park, object_id, 330.0, true)
		# For a ride that passed but few would ride, the engineer's button is
		# quiet here: the card is where the player is steered to him.
		engineer_offer.quiet = true
		engineer_offer.engineer_requested.connect(func(id: int) -> void: request.emit("engineer", id))
		engineer_offer.myself_requested.connect(func(id: int, _segment: int) -> void: request.emit("fix_myself", id))
		page.add_child(engineer_offer)
		page.move_child(engineer_offer, _fix.get_index())
	_clear = UiKit.button("Clear", UiButton.Look.PRIMARY, &"build", 160.0, 56.0)
	_clear.visible = false
	_clear.pressed.connect(func() -> void:
		if run(RideArea.ride_clear(object_id)):
			say("%s has new trains. Test it before it opens." % _ride.name, true)
		refresh())
	page.add_child(_clear)
	_ride_it = UiKit.button("Ride it", UiButton.Look.NORMAL, &"coaster" if _ride.is_tracked() else &"ride", 120.0, 56.0)
	_ride_it.pressed.connect(_ride_along)
	_ride_it.visible = false
	page.add_child(_ride_it)
	_problem = UiKit.label("", 13.0, UiPal.RED)
	page.add_child(_problem)
	_connect = UiKit.primary("Connect for me")
	_connect.pressed.connect(_connect_ride)
	page.add_child(_connect)
	_keep = UiKit.primary("Keep building")
	_keep.pressed.connect(func() -> void: request.emit("edit_track", object_id))
	page.add_child(_keep)
	_edit_now = UiKit.button("Edit track", UiButton.Look.NORMAL, &"build", 120.0, 48.0)
	_edit_now.name = &"EditNow"
	_edit_now.pressed.connect(_close_and_edit)
	page.add_child(_edit_now)
	_edit_hint = UiKit.label("Edit track closes the ride. Take pieces off the end, build on, then tap Finish it for me and test again.", 12.0, UiPal.SOFT)
	_edit_hint.name = &"EditHint"
	_edit_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_edit_hint)
	_move = UiKit.button("Move", UiButton.Look.NORMAL, &"move", 120.0, 48.0)
	_move.name = &"MoveRide"
	_move.pressed.connect(_ask_move)
	page.add_child(_move)
	_fx_button = UiKit.button("Effects on this piece", UiButton.Look.NORMAL, &"star", 120.0, 48.0)
	_fx_button.name = &"FxButton"
	_fx_button.pressed.connect(func() -> void:
		var tall: bool = is_inside_tree() and UiScale.form(get_viewport()) == UiScale.Form.TALL
		layer_requested.emit(UiFxCard.new(park, tools, object_id, _pick_segment, tall)))
	page.add_child(_fx_button)
	var gates: HFlowContainer = _flow_row()
	_entrance = UiKit.button("Place entrance", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	_entrance.pressed.connect(func() -> void: request.emit("gates", object_id))
	gates.add_child(_entrance)
	_exit = UiKit.button("Place exit", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	_exit.pressed.connect(func() -> void: request.emit("gates", object_id))
	gates.add_child(_exit)
	page.add_child(gates)
	page.add_child(UiKit.divider())
	_price_box = UiKit.vbox(4.0)
	_price_box.add_child(UiKit.label("Ticket price", 14.0, UiPal.SOFT))
	var price_row: HFlowContainer = _flow_row()
	_price = UiStepper.new()
	_price.setup(0, RideArea.RIDE_PRICE_MAX, 10, _ride.price, UiKit.price)
	_price.changed.connect(func(cents: int) -> void:
		run(RideArea.ride_set(object_id, "price", cents))
		refresh())
	price_row.add_child(_price)
	_suggest = UiKit.button("Suggest", UiButton.Look.NORMAL, &"", 96.0, 48.0)
	_suggest.pressed.connect(func() -> void:
		var cents: int = park.rides.suggested_price(park, _ride)
		run(RideArea.ride_set(object_id, "price", cents))
		refresh())
	price_row.add_child(_suggest)
	_price_box.add_child(price_row)
	_price_hint = UiKit.label("", 13.0, UiPal.SOFT)
	_price_box.add_child(_price_hint)
	_also_gate = UiKit.label("", 13.0, UiPal.SOFT)
	_also_gate.name = &"AlsoGate"
	_price_box.add_child(_also_gate)
	page.add_child(_price_box)
	_gate_box = UiKit.vbox(6.0)
	_gate_box.name = &"GateBox"
	_gate_box.add_child(UiKit.label("Ticket price", 14.0, UiPal.SOFT))
	_gate_words = UiKit.label("", 14.0, UiPal.INK)
	_gate_words.name = &"GateWords"
	_gate_box.add_child(_gate_words)
	_gate_button = UiKit.button("Change entrance fee", UiButton.Look.NORMAL, &"", 160.0, 48.0)
	_gate_button.name = &"GateFee"
	UiKit.fit_wrapped(_gate_button, UiScale.dp(260.0))
	_gate_button.pressed.connect(func() -> void: request.emit("entrance_fee", 0))
	_gate_box.add_child(_gate_button)
	_gate_box.visible = false
	page.add_child(_gate_box)
	page.add_child(UiKit.divider())
	_small_note = UiKit.label("Not for small children", 14.0, UiPal.INK, true)
	_small_note.visible = _ride != null and _ride.def != null and not _ride.def.small_riders
	page.add_child(_small_note)
	_queue = value_row(page, "In the queue")
	_wait = value_row(page, "Wait")
	_riders = value_row(page, "Riders this month")
	_last_month = value_row(page, "Riders last month")
	_income = value_row(page, "Income this month")
	_profit = value_row(page, "Profit this month")
	_suits = value_row(page, "Right thrill for")
	_stations_box = UiKit.vbox(4.0)
	page.add_child(_stations_box)
	_place_gates = UiKit.button("Place gates", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	_place_gates.pressed.connect(func() -> void: request.emit("gates", object_id))
	page.add_child(_place_gates)
	_photo_note = UiKit.label("", 13.0, UiPal.SOFT)
	page.add_child(_photo_note)
	_photo_button = UiKit.button("Show photo booth", UiButton.Look.NORMAL, &"photo", 160.0, 48.0)
	_photo_button.pressed.connect(func() -> void:
		if _photo_stall != 0:
			request.emit("stall", _photo_stall))
	page.add_child(_photo_button)
	_demolish = UiKit.button("Demolish", UiButton.Look.DANGER, &"trash", 120.0, 48.0)
	_demolish.pressed.connect(_ask_demolish)
	page.add_child(_demolish)


## Edit track in one tap: an open or testing ride is closed first, then the
## builder opens. A refusal is said in words and nothing else happens.
func _close_and_edit() -> void:
	if _ride == null:
		return
	if _ride.state == Ride.State.OPEN or _ride.state == Ride.State.TESTING:
		if not run(RideArea.ride_close(object_id)):
			refresh()
			return
	request.emit("edit_track", object_id)


## Move: the move tool opens on the ride. An open ride is closed first,
## after one question; riders still aboard are waited for by the tool. A
## ride that can't move now says why.
func _ask_move() -> void:
	if _ride == null:
		return
	var why: String = RideMove.busy(park, _ride)
	if why.is_empty() or why == "not_empty" or why == "testing":
		request.emit("move", object_id)
		return
	if why == "not_closed" and _ride.state == Ride.State.OPEN:
		var card: UiConfirm = UiConfirm.new("Move %s?" % _ride.name, MOVE_QUESTION, "Close and move", "Not now")
		card.name = &"MoveQuestion"
		card.accepted.connect(func() -> void:
			if run(RideArea.ride_close(object_id)):
				# The move tool opens it again once it has moved.
				if tools != null:
					tools.move_reopen = object_id
				request.emit("move", object_id)
			else:
				refresh())
		layer_requested.emit(card)
		return
	say(ToolText.move_reason(park, CommandResult.failure(why, {"ride": object_id, "index": -1})))


## What Move says when it can't start now, "" when it can (an open ride
## asks, riders and a test are waited for). Pure.
static func move_block(p: Park, r: Ride) -> String:
	var why: String = RideMove.busy(p, r)
	if why.is_empty() or why == "not_empty" or why == "testing" or (why == "not_closed" and r.state == Ride.State.OPEN):
		return ""
	return ToolText.move_reason(p, CommandResult.failure(why, {"ride": r.id, "index": -1}))


## Switches the park view to the ride camera and puts its controls on top.
func _ride_along() -> void:
	var v: ParkView = tools.view if tools != null else null
	if v == null or not v.can_ride(object_id):
		say("%s cannot be ridden right now." % _ride.name)
		return
	v.ride_camera().reduce_motion = UiSettings.reduce_motion
	if v.start_ride_view(object_id):
		layer_requested.emit(UiRideView.new(v))


## What the Demolish card says and does. An open or busy ride closes and goes
## by itself once its riders and line have left (DESIGN 9.13).
func demolish_card_text() -> String:
	var outcome: CommandResult = park.check(RideArea.ride_demolish(object_id))
	if outcome.ok and bool(outcome.data.get("waits", false)):
		return "%s closes now and goes when its riders have left. You get %s back." % [_ride.name, ToolText.money(outcome.refund)]
	if outcome.ok:
		return "%s will be demolished. You get %s back." % [_ride.name, ToolText.money(outcome.refund)]
	if outcome.error == "not_empty":
		return "There are still riders aboard or in the line. It can be demolished when they have left."
	return UiText.result(park, outcome)


## The line under the price: the Suggest price is what guests like, a little
## under the fair price, and the fair price is where they start to refuse. One
## line says both, so the two numbers never look like two answers.
static func price_words(suggested: int, fair: int) -> String:
	if suggested <= 0 or suggested >= fair:
		return "Fair price %s. Guests may refuse above that." % UiKit.price(fair)
	return "Guests like %s. Above %s they may refuse." % [UiKit.price(suggested), UiKit.price(fair)]


func _ask_demolish() -> void:
	var text: String = demolish_card_text()
	var card: UiConfirm = UiConfirm.new("Demolish %s?" % _ride.name, text, "Demolish", "Cancel", true)
	card.accepted.connect(func() -> void:
		if run(RideArea.ride_demolish(object_id)):
			# One that still has riders stays on screen with Keep this ride.
			if gone():
				close_requested.emit()
			else:
				refresh())
	layer_requested.emit(card)


## Builds the missing queue and exit path, and opens a ride that was only
## waiting for them.
## The words on the Connect button can be long ("Place entrance and exit,
## connect, open"). The button wraps them and is tall enough for every line,
## at any text size.
func _fit_connect() -> void:
	UiKit.fit_wrapped(_connect, _connect.size.x if _connect.size.x > UiScale.dp(120.0) else UiScale.dp(260.0))


## The button never pays on its own: the screen shows the Connect card first,
## with what it does, what it replaces and the price (UiParkScreen).
func _connect_ride() -> void:
	request.emit("connect", object_id)


## The words for a reason the ride cannot open. A cut off exit names its
## station on a transport ride.
func _open_words(r: Ride, problem: String) -> String:
	if problem == "exit_cut_off":
		var station: int = int(park.rides.exit_problem(park, r).get("station", 0))
		if _exit_touches_queue_only(r, station):
			return UiText.QUEUE_ONLY
		return ToolText.exit_cut_off_text(station)
	if problem == "not_complete" and r.track != null and r.track.loose_count > 0:
		return UiText.problem("track_gap")
	return UiText.problem(problem)


## True when the exit path of a station reaches the park gate only by a queue it
## touches: the one reason that has its own words and lit tiles.
func _exit_touches_queue_only(r: Ride, station: int) -> bool:
	var exit_id: int = int(park.rides.find_links(park, r, station)["exit"])
	if exit_id == 0 or park.rides.leads_to_gate(park, exit_id):
		return false
	return park.world.paths.island_touches_queue_only(exit_id)


## Adds the tiles of the path island an exit piece is on.
func _collect_island_tiles(exit_id: int) -> void:
	var graph: PathGraph = park.world.paths
	for id: int in graph.nodes:
		var node: PathNode = graph.nodes[id]
		if node.kind != PathNode.KIND_QUEUE and graph.same_area(exit_id, id) and not _queue_only_tiles.has(node.tile):
			_queue_only_tiles.append(node.tile)


## Lights the tiles of a queue-only exit path in the park while the words show,
## and puts them out when they stop showing or the panel closes.
func _light_tiles(on: bool) -> void:
	if tools == null or tools.view == null:
		return
	if on and not _queue_only_tiles.is_empty():
		tools.view.show_tiles(_queue_only_tiles, false)
		_lit = true
	elif _lit:
		tools.view.show_tiles([] as Array[Vector2i], true)
		_lit = false


func _exit_tree() -> void:
	_light_tiles(false)
	super()


## What keeps guests away, worked out again only when a path or a gate changed.
func _find_link_problem(r: Ride) -> String:
	if r.state == Ride.State.BUILDING or not _gates_all_placed(r):
		_queue_only_tiles.clear()
		_link_key = []
		return ""
	var key: Array = [park.world.paths.version, r.entrance, r.exit, r.entrance_dir, r.exit_dir, r.platforms.size()]
	for s: int in range(1, RideLink.station_count(r)):
		var g: Dictionary = RideLink.gates_of(r, s)
		key.append([g["entrance"], g["exit"], g["entrance_dir"], g["exit_dir"]])
	if key != _link_key:
		_link_key = key
		_link_problem = RideLink.problem(park, r)
		var lines: PackedStringArray = PackedStringArray()
		_queue_only_tiles.clear()
		for entry: Dictionary in RideLink.problems(park, r):
			var code: String = str(entry["problem"])
			var station: int = int(entry["station"])
			if code == "exit_cut_off" and _exit_touches_queue_only(r, station):
				var exit_id: int = int(park.rides.find_links(park, r, station)["exit"])
				_collect_island_tiles(exit_id)
				lines.append(("Station %d: %s" % [station + 1, UiText.QUEUE_ONLY]) if RideLink.station_count(r) > 1 else UiText.QUEUE_ONLY)
			else:
				lines.append(UiText.link_line(code, station, RideLink.station_count(r)))
		_link_lines = "\n".join(lines)
	return _link_problem


## True when every station has its entrance and its exit.
func _gates_all_placed(r: Ride) -> bool:
	for s: int in RideLink.station_count(r):
		var g: Dictionary = RideLink.gates_of(r, s)
		if (g["entrance"] as Vector2i).x < 0 or (g["exit"] as Vector2i).x < 0:
			return false
	return true


func _build_ratings(page: VBoxContainer) -> void:
	for key: String in ["Excitement", "Intensity", "Nausea"]:
		_ratings[key] = bar_row(page, key)
	_unknown_note = UiKit.label("Not known yet: run a test.", 13.0, UiPal.SOFT)
	page.add_child(_unknown_note)
	_appeal = UiKit.label("", 13.0, UiPal.SOFT)
	page.add_child(_appeal)
	_bonus_note = UiKit.label("", 13.0, UiPal.SOFT)
	page.add_child(_bonus_note)
	_theme_note = UiKit.label("", 13.0, UiPal.SOFT)
	page.add_child(_theme_note)
	# For a park whose goal is coasters of some excitement: does this one count.
	_goal_note = UiKit.label("", 13.0, UiPal.INK, true)
	_goal_note.name = &"GoalNote"
	page.add_child(_goal_note)
	page.add_child(UiKit.divider())
	_why_box = UiKit.vbox(4.0)
	page.add_child(_why_box)
	# Why guests ride it or skip it (UiRideReasons). Hidden while there is nothing to say.
	_reasons_box = UiKit.vbox(4.0)
	_reasons_box.name = &"GuestReasons"
	_reasons_box.visible = false
	page.add_child(_reasons_box)
	_measure_box = UiKit.vbox(4.0)
	page.add_child(_measure_box)


func _build_operation(page: VBoxContainer) -> void:
	var def: RideDef = _ride.def
	if not _ride.is_tracked() and def.mode == "timed":
		page.add_child(UiKit.label("Ride time", 14.0, UiPal.SOFT))
		_op_duration = UiStepper.new()
		_op_duration.setup(def.duration_min, def.duration_max, 5, _ride.duration_s, func(v: int) -> String: return "%d s" % v)
		_op_duration.changed.connect(func(v: int) -> void: run(RideArea.ride_set(object_id, "duration_s", v)))
		page.add_child(_op_duration)
	if def.mode == "boat_hire":
		page.add_child(UiKit.label("Hire time", 14.0, UiPal.SOFT))
		_op_duration = UiStepper.new()
		_op_duration.setup(def.duration_min, def.duration_max, 30, _ride.duration_s, func(v: int) -> String: return UiKit.duration(v))
		_op_duration.changed.connect(func(v: int) -> void: run(RideArea.ride_set(object_id, "duration_s", v)))
		page.add_child(_op_duration)
		page.add_child(UiKit.label("Boats. Close the ride to change this.", 14.0, UiPal.SOFT))
		_op_boats = UiStepper.new()
		_op_boats.setup(def.boats_min, def.boats_max, 1, park.rides.boat_count(_ride))
		_op_boats.changed.connect(func(v: int) -> void:
			run(RideArea.ride_set(object_id, "boats", v))
			refresh())
		page.add_child(_op_boats)
	_cable_ride = _ride.is_tracked() and def.track.get("line", false) == true
	if _cable_ride:
		page.add_child(UiKit.label("The chairs keep moving. They do not wait in the stations, so there is no waiting to set.", 14.0, UiPal.SOFT))
	var load_label: Label = UiKit.label("Leave when the ride is at least", 14.0, UiPal.SOFT)
	page.add_child(load_label)
	_op_load = UiStepper.new()
	_op_load.setup(0, 4, 1, _ride.load_rule, func(v: int) -> String: return LOAD_RULES[v])
	_op_load.changed.connect(func(v: int) -> void: run(RideArea.ride_set(object_id, "load_rule", v)))
	page.add_child(_op_load)
	_min_label = UiKit.label("Wait at stations" if def.mode == "transport" else "Shortest wait", 14.0, UiPal.SOFT)
	page.add_child(_min_label)
	_op_min = UiStepper.new()
	_op_min.setup(0, 60, 5, _ride.min_wait_s, func(v: int) -> String: return "%d s" % v)
	_op_min.changed.connect(func(v: int) -> void: run(RideArea.ride_set(object_id, "min_wait_s", v)))
	page.add_child(_op_min)
	var max_label: Label = UiKit.label("Longest wait", 14.0, UiPal.SOFT)
	page.add_child(max_label)
	_cable_labels = [load_label, _min_label, max_label]
	_op_max = UiStepper.new()
	_op_max.setup(0, 120, 10, _ride.max_wait_s, func(v: int) -> String: return "2 min at most" if v == 0 else "%d s" % v)
	_op_max.changed.connect(func(v: int) -> void: run(RideArea.ride_set(object_id, "max_wait_s", v)))
	page.add_child(_op_max)
	if _cable_ride:
		for hidden: Control in [load_label, _op_load, _min_label, _op_min, max_label, _op_max]:
			hidden.visible = false
	if _ride.is_tracked() and def.mode == "race":
		# Karts race for a number of laps (DESIGN 9.5), set with the ride closed.
		page.add_child(UiKit.label("Race laps", 14.0, UiPal.SOFT))
		_op_laps = UiStepper.new()
		_op_laps.setup(maxi(1, def.duration_min), clampi(def.duration_max, 1, 8), 1, _ride.laps, func(v: int) -> String: return "%d lap%s" % [v, "" if v == 1 else "s"])
		_op_laps.changed.connect(func(v: int) -> void:
			run(RideArea.ride_set(object_id, "laps", v))
			refresh())
		page.add_child(_op_laps)
		_laps_note = UiKit.label("Close the ride to change the laps.", 12.0, UiPal.SOFT)
		page.add_child(_laps_note)
	if _ride.is_tracked():
		var limits: Dictionary = def.track
		page.add_child(UiKit.label("Trains", 14.0, UiPal.SOFT))
		_op_trains = UiStepper.new()
		_op_trains.setup(1, maxi(1, int(limits.get("trains_max", 1))), 1, _ride.track.train_count)
		_op_trains.changed.connect(func(v: int) -> void: run(TrackArea.track_trains(object_id, v, _ride.track.cars)))
		page.add_child(_op_trains)
		_trains_note = UiKit.label("", 12.0, UiPal.SOFT)
		_trains_note.name = &"TrainsNote"
		_trains_note.visible = false
		page.add_child(_trains_note)
		page.add_child(UiKit.label("Cars in a train", 14.0, UiPal.SOFT))
		_op_cars = UiStepper.new()
		_op_cars.setup(maxi(1, int(limits.get("cars_min", 1))), maxi(1, int(limits.get("cars_max", 8))), 1, _ride.track.cars)
		_op_cars.changed.connect(_change_cars)
		page.add_child(_op_cars)
		# Lift, launch and drive speeds, where the type has them. The ride must be
		# closed, and needs a new test after a change.
		for which: String in ["lift", "launch", "drive"]:
			var range: Vector2i = TrackArea.speed_limits(def, which)
			if range.y <= 0:
				continue
			page.add_child(UiKit.label(UiSpeeds.name_of(which, def), 14.0, UiPal.SOFT))
			var speed: UiStepper = UiStepper.new()
			speed.setup(range.x, range.y, UiSpeeds.step_of(range.x, range.y), TrackArea.speed_of(_ride.track, which), UiSpeeds.text)
			speed.changed.connect(func(v: int) -> void:
				run(TrackArea.track_speed(object_id, which, v))
				refresh())
			page.add_child(speed)
			var words: Label = UiKit.label(UiSpeeds.effect(which, def), 12.0, UiPal.SOFT)
			page.add_child(words)
			_speed_steppers[which] = speed
		if not _speed_steppers.is_empty():
			_speed_note = UiKit.label("Close the ride to change speeds. A new test is needed after.", 12.0, UiPal.SOFT)
			page.add_child(_speed_note)
		_edit_track = UiKit.button("Edit track", UiButton.Look.NORMAL, &"build", 120.0, 48.0)
		_edit_track.pressed.connect(func() -> void: request.emit("edit_track", object_id))
		page.add_child(_edit_track)
		page.add_child(UiDesignSave.make_button(park, object_id, 48.0))
	# How it runs comes first. The program, the extras and the music follow.
	UiRideStyle.add_to(page, self, _ride)


func _build_upkeep(page: VBoxContainer) -> void:
	_reliability = value_row(page, "Reliability")
	_condition = bar_row(page, "Condition")
	_inspected = value_row(page, "Since inspection")
	page.add_child(UiKit.label("Inspect every", 14.0, UiPal.SOFT))
	_interval = UiStepper.new()
	_interval.setup(0, RideStore.INSPECT_CHOICES.size() - 1, 1, RideStore.INSPECT_CHOICES.find(_ride.inspect_days), _inspect_text)
	_interval.changed.connect(func(v: int) -> void: run(RideArea.ride_set(object_id, "inspect_days", RideStore.INSPECT_CHOICES[v])))
	page.add_child(_interval)
	_breakdowns = value_row(page, "Breakdowns this year")
	_running_cost = value_row(page, "Running cost this month")
	_age = value_row(page, "Age")
	UiRideOverhaul.add_to(page, self, _ride)


func refresh() -> void:
	if _ride == null or gone():
		return
	var r: Ride = _ride
	title_label.text = r.name
	_state_icon.icon = UiText.state_icon(r.state)
	_state_label.text = UiText.state_word(r.state)
	var tracked: bool = r.is_tracked()
	var broken: bool = r.state == Ride.State.BROKEN
	var mechanic: bool = UiText.has_mechanic(park)
	if broken:
		_note.text = UiText.breakdown_word(r.breakdown) + (" A mechanic is on the way." if mechanic else "")
	else:
		if r.state == Ride.State.TESTING and tracked:
			_note.text = "The test is running."
		else:
			_note.text = "Needs a new test." if r.needs_test and tracked else ""
	if r.demolish_pending:
		_note.text = "It goes when its riders have left."
	_spare.visible = r.demolish_pending
	_demolish.visible = not r.demolish_pending
	_note.visible = not _note.text.is_empty()
	_hire.visible = broken and not mechanic
	# The fee the tap takes is on the button, the wage after it right under. Both from the sim.
	_hire.label = NextStep.hire_button(park, "mechanic")
	_hire_then.text = NextStep.hire_then(park, "mechanic")
	_hire_then.visible = _hire.visible and not _hire_then.text.is_empty()
	var hiring: CommandResult = park.check(StaffArea.staff_hire("mechanic"))
	_hire.disabled = not hiring.ok
	_hire.badge = &"no"
	_hire.reason = ToolText.reason(park, hiring) if not hiring.ok else ""
	# Buttons.
	var problem: String = park.rides.open_problem(park, r)
	_open.visible = r.state != Ride.State.OPEN and r.state != Ride.State.BUILDING and not r.demolish_pending
	_open.disabled = not problem.is_empty()
	_open.reason = _open_words(r, problem)
	_open.badge = &"no"
	# A broken ride says so once, in the note over the Hire button. The Open reason stays on its tap.
	_problem.text = _open_words(r, problem) if _open.visible and not problem.is_empty() and problem != "needs_test" and not broken else ""
	var link: String = _find_link_problem(r)
	if not link.is_empty():
		# Both ends when both are missing; Connect for me joins both.
		_problem.text = _link_lines if not _link_lines.is_empty() else UiText.problem(link)
	# The tiles are collected only for a queue-only exit, whichever problem comes first.
	_light_tiles(not link.is_empty() and not _queue_only_tiles.is_empty())
	# A ride with no gates gets the same one tap: the game places them (RideLink.plan).
	var no_gates: bool = r.state != Ride.State.BUILDING and not _gates_all_placed(r)
	_connect.visible = (not link.is_empty() or no_gates) and not r.demolish_pending
	var opens: bool = r.state == Ride.State.CLOSED and not (tracked and (r.needs_test or r.excitement < 0))
	_connect.label = ToolText.connect_label(park, r) if opens and _connect.visible else "Connect for me"
	_fit_connect()
	# A block brake too short for the trains it holds stops them hard
	# (TrackRide.hard_stop_g, read here on refresh only).
	var hard: String = hard_stop_text(r)
	if not hard.is_empty():
		_problem.text = hard if _problem.text.is_empty() else "%s\n%s" % [_problem.text, hard]
	_problem.visible = not _problem.text.is_empty()
	_close.visible = r.state == Ride.State.OPEN or r.state == Ride.State.TESTING
	_test.visible = tracked and (r.state == Ride.State.CLOSED)
	var fix: Dictionary = TrackArea.repair(park, object_id) if tracked and r.state == Ride.State.CLOSED else {}
	_fix.visible = not fix.is_empty()
	_fix_price = int(park.check(fix["command"]).cost) if not fix.is_empty() else 0
	if engineer_offer != null:
		engineer_offer.refresh()
		# The engineer's plan is the same change, or cheaper: one paid button, his.
		if _fix.visible and engineer_offer.visible and not UiEngineerDesk.repair_stands(park, object_id, fix):
			_fix.visible = false
		# With the engineer's two choices shown, the repair is a suggestion.
		_fix.look = UiButton.Look.NORMAL if engineer_offer.visible else UiButton.Look.PRIMARY
		# To calm a passed ride comes after everything else on the page, to mend a
		# failed test before it.
		var here: int = engineer_offer.get_index()
		var want: int = engineer_offer.get_parent().get_child_count() - 1
		if not engineer_offer.calm:
			want = _fix.get_index() - (1 if here < _fix.get_index() else 0)
		if here != want:
			engineer_offer.get_parent().move_child(engineer_offer, want)
	if _fix.visible:
		_fix.label = UiTestCard.fix_label(park, fix)
		UiKit.fit_wrapped(_fix, _fix.size.x if _fix.size.x > UiScale.dp(120.0) else UiScale.dp(260.0))
		var priced: CommandResult = park.check(fix["command"])
		_fix.disabled = not priced.ok
		_fix.reason = ToolText.reason(park, priced) if not priced.ok else ""
	_clear.visible = r.state == Ride.State.CRASHED
	if _clear.visible:
		var clearing: CommandResult = park.check(RideArea.ride_clear(object_id))
		_clear.label = "Clear for %s" % UiKit.money(park.rides.clear_cost(r))
		_clear.disabled = not clearing.ok
		_clear.reason = UiText.problem(clearing.error)
		_note.text = UiText.CRASH_NOTE
		_note.visible = true
	_keep.visible = r.state == Ride.State.BUILDING
	_edit_now.visible = r.is_tracked() and r.state != Ride.State.BUILDING
	_edit_hint.visible = _edit_now.visible
	_move.visible = r.boats == null and not r.demolish_pending and (r.track != null or not r.is_tracked())
	if _move.visible:
		var block: String = move_block(park, r)
		_move.disabled = not block.is_empty()
		_move.reason = block
	_fx_button.visible = _pick_segment >= 0
	_ride_it.visible = tools != null and tools.view != null and tools.view.can_ride(object_id)
	var stations: int = RideLink.station_count(r)
	_entrance.visible = r.entrance.x < 0 and r.state != Ride.State.BUILDING and stations == 1
	_exit.visible = r.exit.x < 0 and r.state != Ride.State.BUILDING and stations == 1
	_refresh_stations(r, stations)
	_refresh_photo(r)
	# Price.
	var fee_mode: bool = UiEntranceFee.gate_only(park)
	_price_box.visible = not fee_mode
	_gate_box.visible = fee_mode
	if fee_mode:
		_gate_words.text = UiEntranceFee.rides_free_words(park)
	_also_gate.visible = UiEntranceFee.gate_and_rides(park)
	if _also_gate.visible:
		_also_gate.text = UiEntranceFee.also_words(park)
	var known: bool = r.excitement >= 0
	_price.set_value(r.price)
	var suggested: int = park.rides.suggested_price(park, r) if known else 0
	_suggest.label = "Suggest %s" % UiKit.price(suggested) if known else "Suggest"
	_suggest.disabled = not known
	_suggest.reason = "Not known yet: run a test."
	if known:
		_price_hint.text = price_words(suggested, park.rides.fair_price(park, r))
	else:
		_price_hint.text = "Fair price: not known yet. Run a test."
	_queue.text = str(r.queue.size())
	_wait.text = UiKit.duration(park.rides.expected_wait(park, r)) if r.state == Ride.State.OPEN else "-"
	var capacity: int = park.rides.capacity_per_month(park, r) if known else -1
	_riders.text = "%s of %s" % [UiKit.number(r.riders_this_month), UiKit.number(capacity)] if capacity >= 0 else str(r.riders_this_month)
	_last_month.text = UiKit.number(r.riders_last_month)
	var income: int = park.finance.source_total("L11", r.id, 0)
	var cost: int = park.finance.source_total("L25", r.id, 0)
	_income.text = UiKit.money(income)
	_profit.text = UiKit.money(income + cost)
	var suits: int = park.rides.suits_percent(r)
	_suits.text = "%d%%" % suits if suits >= 0 else "-"
	_refresh_ratings(r)
	_refresh_operation(r)
	_refresh_upkeep(r)


## One line for each station of a transport ride, with its line and what it
## lacks: a gate, a queue or a path.
func _refresh_stations(r: Ride, stations: int) -> void:
	var rows: PackedStringArray = PackedStringArray()
	var missing: bool = false
	if stations > 1 and r.state != Ride.State.BUILDING:
		for s: int in stations:
			var g: Dictionary = RideLink.gates_of(r, s)
			var words: String = ""
			var bad: bool = true
			var entrance_x: int = (g["entrance"] as Vector2i).x
			var exit_x: int = (g["exit"] as Vector2i).x
			if entrance_x < 0 and exit_x < 0:
				words = "needs an entrance and an exit"
				missing = true
			elif entrance_x < 0:
				words = "needs an entrance"
				missing = true
			elif exit_x < 0:
				words = "needs an exit"
				missing = true
			else:
				var code: String = RideLink.problem(park, r, s)
				bad = not code.is_empty()
				words = UiText.problem(code) if bad else "ready, %d in line" % park.rides.station_queue(r, s).size()
			rows.append("%s|%s|%s" % ["warn" if bad else "check", "Station %d: %s" % [s + 1, words], "1"])
	var key: String = "\n".join(rows)
	if key != _stations_key:
		_stations_key = key
		UiKit.clear(_stations_box)
		for row: String in rows:
			var parts: PackedStringArray = row.split("|")
			var line: HBoxContainer = UiKit.hbox(6.0)
			var bad_row: bool = parts[0] == "warn"
			line.add_child(UiIconView.new(&"warn" if bad_row else &"check", 20.0, UiPal.RED if bad_row else UiPal.TEAL))
			var text: Label = UiKit.label(parts[1], 13.0)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(text)
			_stations_box.add_child(line)
	_stations_box.visible = not rows.is_empty()
	_place_gates.visible = missing and r.state != Ride.State.OPEN


## The photo section: whether a booth near the exit is linked to it.
func _refresh_photo(r: Ride) -> void:
	var has_photo: bool = false
	if r.track != null:
		for seg: TrackSegment in r.track.segments:
			if seg.flags & TrackSegment.FLAG_PHOTO != 0:
				has_photo = true
				break
	_photo_stall = park.services.photo_booth(r.id) if has_photo else 0
	_photo_note.visible = has_photo
	_photo_button.visible = _photo_stall != 0
	if has_photo:
		if _photo_stall != 0:
			_photo_note.text = "Photo section: a photo booth by the exit sells guests their photo."
		elif r.exit.x < 0:
			_photo_note.text = "Photo section: place the exit first. A photo booth sells the photos."
		else:
			_photo_note.text = "Photo section: no photo booth within 5 tiles of the exit. Build one from the Shops list."


## " To get to 4.0: a drop 10 m taller (+0.4), ..." for a coaster under the goal.
## Worked out again only when the ride's numbers change.
func _raise_words(r: Ride) -> String:
	var wanted: int = UiText.goal_excitement(park)
	if wanted <= 0 or r.def == null or r.def.category != "coaster" or r.excitement < 0 or r.excitement >= wanted:
		return ""
	var key: String = "%d|%d|%d|%d" % [r.id, r.excitement, r.bonus, wanted]
	if key != _raise_key:
		_raise_key = key
		_raise_text = CoasterRaise.words(park, r, wanted)
	return " " + _raise_text if not _raise_text.is_empty() else ""


func _refresh_ratings(r: Ride) -> void:
	var values: Dictionary = {"Excitement": r.excitement, "Intensity": r.intensity, "Nausea": r.nausea}
	var known: bool = r.excitement >= 0
	for key: String in values:
		var row: Dictionary = _ratings[key]
		var v: int = int(values[key])
		(row["bar"] as UiBar).value = clampf(float(v) / 1000.0, 0.0, 1.0)
		(row["bar"] as UiBar).dim = r.needs_test
		(row["text"] as Label).text = "%s %s" % [UiKit.rating(v), UiKit.rating_word(v)] if v >= 0 else "-"
	_unknown_note.visible = not known
	if known:
		var appeal: int = park.rides.appeal(park, r)
		_appeal.text = "Guests see %s. Ride age %d months." % [UiKit.rating(appeal), r.age_months(park.clock.tick)]
		if r.needs_test:
			_appeal.text += " From the last test."
	else:
		_appeal.text = ""
	# What the scenery and the theme add to the excitement (RATINGS 9).
	if known and r.bonus > 0:
		_bonus_note.text = "Scenery, tunnels and water add %s excitement." % UiKit.rating(r.bonus)
	elif known:
		_bonus_note.text = "Scenery near the ride adds excitement. None yet."
	else:
		_bonus_note.text = ""
	_bonus_note.visible = not _bonus_note.text.is_empty()
	if known and not r.bonus_theme.is_empty():
		var theme_part: int = r.bonus_parts[3] if r.bonus_parts.size() > 3 else 0
		_theme_note.text = "Themed: %s%s." % [UiText.theme_name(r.bonus_theme), " (adds %s)" % UiKit.rating(theme_part) if theme_part > 0 else ""]
	elif known:
		_theme_note.text = "Not themed. Scenery of one theme around the ride gives a bonus."
	else:
		_theme_note.text = ""
	_theme_note.visible = not _theme_note.text.is_empty()
	_goal_note.text = UiText.coaster_goal_note(park, r) if known else ""
	_goal_note.text += _raise_words(r) if known and not _goal_note.text.is_empty() else ""
	_goal_note.visible = not _goal_note.text.is_empty()
	var key_text: String = "|".join(r.why)
	if key_text != _why_key:
		_why_key = key_text
		UiKit.clear(_why_box)
		for line: String in r.why:
			var bad: bool = _is_warning(line)
			var row2: HBoxContainer = UiKit.hbox(6.0)
			row2.add_child(UiIconView.new(&"warn" if bad else &"check", 20.0, UiPal.RED if bad else UiPal.TEAL))
			row2.add_child(UiKit.label(line, 13.0))
			_why_box.add_child(row2)
	_refresh_reasons(r)
	UiKit.clear(_measure_box)
	if r.is_tracked() and r.track.measurements != null and known:
		var m: RideMeasurements = r.track.measurements
		_measure_box.add_child(UiKit.divider())
		_measure_box.add_child(UiKit.pair("Top speed", "%.1f m/s" % m.top_speed))
		_measure_box.add_child(UiKit.pair("Length", "%d m" % roundi(m.length)))
		_measure_box.add_child(UiKit.pair("Lap time", "%d s" % roundi(m.lap_time)))
		_measure_box.add_child(UiKit.pair("Biggest drop", "%d m" % roundi(m.biggest_drop)))
		_measure_box.add_child(UiKit.pair("Inversions", str(m.inversions)))
		_measure_box.add_child(UiKit.pair("Airtime", "%.1f s" % m.airtime))
		_measure_box.add_child(UiKit.pair("Highest g", "%.1f g" % m.g_vertical_max))


## While the guests are being counted the panel looks again every frame, so
## the slices come one a frame and the answer shows as soon as it is whole.
func _process(delta: float) -> void:
	super._process(delta)
	if park == null:
		return
	var r: Ride = park.rides.ride(object_id)
	if r != null:
		# A test that ends, a ride that opens or closes: the page changes with
		# the news, not on the next slow refresh.
		var key: Array = _live_key(r)
		if key != _page_key:
			_page_key = key
			refresh()
	if not is_visible_in_tree():
		return
	if r != null and UiRideReasons.counting(park, r):
		_refresh_reasons(r)


## What the page's state words depend on: when it changes the page looks again at once.
var _page_key: Array = []
## The price of the one tap repair as the page last read it.
var _fix_price: int = 0


static func page_key(r: Ride) -> Array:
	return [r.state, r.needs_test, r.excitement < 0, r.track.test_state if r.track != null else -1]


## page_key and what the engineer's offer and the money say: the engineer's plan
## coming in, and whether his plan and the one tap repair can be paid (so the
## repair shows or goes while the panel is open, UiEngineerDesk.repair_stands).
func _live_key(r: Ride) -> Array:
	var key: Array = page_key(r)
	if engineer_offer != null and engineer_offer.visible:
		var asked: int = int(UiEngineerDesk.plan(park, object_id).get("cost", 0))
		key.append_array([UiEngineerDesk.state(park, object_id), asked, park.finance.can_pay(asked), park.finance.can_pay(_fix_price)])
	return key


## The "why guests ride it or skip it" lines, rebuilt only when they change.
func _refresh_reasons(r: Ride) -> void:
	var reasons: Array[Dictionary] = UiRideReasons.lines(park, r)
	var parts: PackedStringArray = PackedStringArray()
	for reason: Dictionary in reasons:
		parts.append("%s%s" % ["+" if bool(reason["good"]) else "-", str(reason["text"])])
	for reason: Dictionary in reasons:
		parts.append("p%d" % int(reason.get("price", -1)))
	if reasons.size() == 1 and bool(reasons[0].get("quiet", false)):
		parts.append("quiet")
	var key_text: String = "|".join(parts)
	_reasons_box.visible = not reasons.is_empty()
	if key_text == _reasons_key:
		return
	_reasons_key = key_text
	UiKit.clear(_reasons_box)
	if reasons.is_empty():
		return
	_reasons_box.add_child(UiKit.heading("Why guests ride it or skip it"))
	for reason: Dictionary in reasons:
		if bool(reason.get("quiet", false)):
			var quiet: Label = UiKit.label(str(reason["text"]), 13.0, UiPal.SOFT)
			quiet.name = &"Asking"
			_reasons_box.add_child(quiet)
			continue
		var good: bool = bool(reason["good"])
		var row: HBoxContainer = UiKit.hbox(6.0)
		row.add_child(UiIconView.new(&"check" if good else &"warn", 20.0, UiPal.TEAL if good else UiPal.RED))
		var words: Label = UiKit.label(str(reason["text"]), 13.0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var cure: int = int(reason.get("price", -1))
		if cure > 0:
			# The button sets the price. At large text it goes on its own line.
			var set_it: UiButton = UiKit.button("Set %s" % UiKit.price(cure), UiButton.Look.NORMAL, &"", 96.0, 48.0)
			set_it.name = &"SetPrice"
			set_it.pressed.connect(func() -> void:
				run(RideArea.ride_set(object_id, "price", cure))
				UiRideReasons.forget(park, _ride)
				refresh())
			if UiScale.text_scale > 1.3:
				var column: VBoxContainer = UiKit.vbox(4.0)
				column.add_child(row)
				column.add_child(set_it)
				_reasons_box.add_child(column)
				continue
			row.add_child(set_it)
		_reasons_box.add_child(row)


## The warning for a block brake that stopped a train hard, or "".
static func hard_stop_text(r: Ride) -> String:
	if r == null or not r.is_tracked() or r.track == null or r.track.hard_stop_g <= 0.0:
		return ""
	return "A block brake stops trains hard (%.1f g). Make it longer." % r.track.hard_stop_g


## Why lines name a problem in words such as "too", "short" or "sick".
func _is_warning(line: String) -> bool:
	var text: String = line.to_lower()
	for word: String in ["too ", "short", "sick", "nothing", "daredevil", "intense for"]:
		if text.contains(word):
			return true
	return false


## Greys Plus on the trains stepper when the track takes no more trains, with
## the reason beside it. The limit is the sim's own (TrackRide.max_trains).
func _limit_trains(r: Ride) -> void:
	var words: String = trains_block_words(park, r, r.track.train_count + 1)
	_op_trains.block(true, words)
	_trains_note.text = words
	_trains_note.visible = not words.is_empty()


## Why one more train (count) is refused, in words, or "" when it is not.
## The sim's check says no; its own code is put into words by UiText, and the
## generic "not allowed" gets the plain reason for trains.
static func trains_block_words(park: Park, r: Ride, count: int) -> String:
	if r == null or r.track == null or count > r.track.type_trains_max():
		return ""
	var res: CommandResult = park.check(TrackArea.track_trains(r.id, count, r.track.cars))
	if res.ok:
		return ""
	if res.error != "bad_value" and res.error != "trains_need_block":
		return UiText.result(park, res)
	# The tool's own words for the sim's code win once it has them (they name
	# the block brake). Until then, and for the generic code, the plain reason.
	var said: String = ToolText.reason(park, res)
	if res.error == "trains_need_block" and said.to_lower().contains("brake"):
		return said
	var t: TrackRide = r.track
	if t.shuttle():
		return "A shuttle runs one train."
	var most: int = int(res.data.get("max", t.max_trains()))
	if t.spacing > 0.0:
		return "The track has no room for another train. The most it can run now is %d." % most
	return "More trains need a block brake. The most it can run now is %d." % most


func _refresh_operation(r: Ride) -> void:
	var editable: bool = r.state == Ride.State.CLOSED or r.state == Ride.State.BUILDING
	for stepper: UiStepper in [_op_duration, _op_load, _op_min, _op_max, _op_trains, _op_cars]:
		if stepper != null:
			stepper.visible = not (_cable_ride and (stepper == _op_load or stepper == _op_min or stepper == _op_max))
	for label: Label in _cable_labels:
		label.visible = not _cable_ride
	if _op_duration != null:
		_op_duration.set_value(r.duration_s)
	if _op_boats != null:
		_op_boats.set_value(park.rides.boat_count(r))
	_op_load.set_value(r.load_rule)
	_op_min.set_value(r.min_wait_s)
	_op_max.set_value(r.max_wait_s)
	if _op_trains != null:
		_op_trains.set_value(r.track.train_count)
		_op_cars.set_value(r.track.cars)
		_limit_trains(r)
	if _op_laps != null:
		_op_laps.set_value(r.laps)
		_op_laps.set_enabled(editable)
		_laps_note.visible = not editable
	for which: String in _speed_steppers:
		var stepper: UiStepper = _speed_steppers[which]
		stepper.set_value(TrackArea.speed_of(r.track, which))
		stepper.set_enabled(editable)
	if _speed_note != null:
		_speed_note.visible = not editable
	if _edit_track != null:
		_edit_track.disabled = not editable
		_edit_track.reason = "Close the ride to edit its track."
		_edit_track.badge = &"no"


func _refresh_upkeep(r: Ride) -> void:
	_reliability.text = "%d%%" % park.rides.reliability(park, r)
	(_condition["bar"] as UiBar).value = float(r.condition) / 100.0
	(_condition["text"] as Label).text = "%d%%" % r.condition
	var since: int = (park.clock.tick - r.last_inspection_tick) / SimClock.TICKS_PER_DAY
	_inspected.text = "%d days" % since if r.opened_tick >= 0 else "-"
	_interval.set_value(maxi(0, RideStore.INSPECT_CHOICES.find(r.inspect_days)))
	_breakdowns.text = str(r.breakdowns_this_year)
	_running_cost.text = UiKit.money(-park.finance.source_total("L25", r.id, 0))
	_age.text = "%d months" % r.age_months(park.clock.tick) if r.opened_tick >= 0 else "Not opened"


func _inspect_text(index: int) -> String:
	var days: int = RideStore.INSPECT_CHOICES[clampi(index, 0, RideStore.INSPECT_CHOICES.size() - 1)]
	if days == 0:
		return "Never"
	return "%d day" % days if days == 1 else "%d days" % days
