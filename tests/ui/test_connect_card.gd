# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Connect card from the plan of the whole ride (RideLink.plan_ride): the tiles it
## levels, the price, "looking" while the plan looks, and the one help when no way was
## found. The QA steps of the tenth round, finding 2: a coaster on a hill, one tap.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	RideLink.forget()


func _screen_with_ride() -> Array:
	var defs: DefLibrary = DefLoader.new().load_all()
	var screen: UiParkScreen = UiParkScreen.new()
	nodes.append(screen)
	assert_eq(screen.start_new(defs, defs.scenario("s02_brookside_commons"), null), "")
	var park: Park = screen.park
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var ride: Ride = null
	for r: int in range(3, 10):
		for dx: int in range(-r, r + 1):
			var at: Vector2i = gate.tile + Vector2i(dx, r)
			if ride == null and park.execute(RideArea.ride_place("carousel", at.x, at.y, 0)).ok:
				ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	assert_not_null(ride)
	return [screen, ride]


func _plan(extra: Dictionary) -> Dictionary:
	var plan: Dictionary = {"ok": true, "commands": [{"type": "x"}] as Array[Dictionary], "cost": 31800, "note": "", "text": "", "spot": Vector2i(-1, -1),
		"stations": [0] as Array[int], "missing": [] as Array[int], "count": 1, "replaced": 0, "levels": 0, "land_cost": 0, "looking": false,
		"ground_why": "", "ground_name": "", "ground_tile": Vector2i(-1, -1), "ground_help": ""}
	for key: Variant in extra:
		plan[key] = extra[key]
	return plan


func test_a_plan_that_levels_says_how_many_tiles_and_the_price() -> void:
	var made: Array = _screen_with_ride()
	var park: Park = (made[0] as UiParkScreen).park
	var ride: Ride = made[1]
	var six: Dictionary = UiConnectCard.read(park, _plan({"levels": 6, "land_cost": 9000, "note": "Adds a queue and a path."}), ride)
	assert_eq(str(six["words"]), "Levels 6 tiles. Adds a queue and a path. It costs $318. Then it opens.")
	assert_eq(str(six["accept"]), "Connect and open")
	var one: Dictionary = UiConnectCard.read(park, _plan({"levels": 1, "land_cost": 1500}), ride)
	assert_true(str(one["words"]).begins_with("Levels 1 tile. "), str(one["words"]))
	var flat: Dictionary = UiConnectCard.read(park, _plan({}), ride)
	assert_false(str(flat["words"]).contains("Levels"))


func test_while_the_plan_looks_the_card_is_up_with_a_grey_button_and_changes_in_place() -> void:
	var made: Array = _screen_with_ride()
	var screen: UiParkScreen = made[0]
	var ride: Ride = made[1]
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id, _plan({"ok": false, "looking": true, "commands": [] as Array[Dictionary], "cost": 0, "text": "Looking for a way over the ground."}))
	nodes.append(card)
	assert_eq(card.message_label.text, "Looking for a way over the ground.")
	assert_true(card.accept_button.disabled, "a grey button while it looks")
	assert_false(card.accept_button.reason.is_empty())
	var accept: UiButton = card.accept_button
	var cancel: UiButton = card.cancel_button
	card.apply_plan(_plan({"levels": 6, "land_cost": 9000}))
	assert_true(card.accept_button == accept and card.cancel_button == cancel, "the same buttons")
	assert_false(card.accept_button.disabled, "lit when the plan comes")
	assert_true(card.message_label.text.begins_with("Levels 6 tiles."), card.message_label.text)
	assert_eq(card.accept_button.label, "Connect and open")


func test_nothing_found_names_only_the_help_that_is_on_the_card() -> void:
	var made: Array = _screen_with_ride()
	var screen: UiParkScreen = made[0]
	var park: Park = screen.park
	var ride: Ride = made[1]
	var words: String = RideLink.ground_words("water", "")
	var base: Dictionary = {"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "text": words, "ground_why": "water", "ground_help": "move"}
	var move: Dictionary = UiConnectCard.read(park, _plan(base), ride)
	assert_eq(str(move["accept"]), "Move")
	assert_eq(str(move["words"]), words)
	assert_false(str(move["words"]).contains("Land"), "no button that is not there")
	# Land for sale in the way, and no land for sale: the words and the plain button.
	var sale: Vector2i = Vector2i(-1, -1)
	for y: int in park.world.height:
		for x: int in park.world.width:
			if sale.x < 0 and park.world.is_for_sale(Vector2i(x, y)):
				sale = Vector2i(x, y)
	if sale.x >= 0:
		var buy: Dictionary = UiConnectCard.read(park, _plan({"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "text": RideLink.ground_words("owned", ""), "ground_why": "owned", "ground_help": "land", "ground_tile": sale}), ride)
		assert_eq(str(buy["accept"]), "Buy land")
		assert_eq(buy["tile"], sale)
		var card: UiConnectCard = UiConnectCard.new(screen, ride.id, _plan({"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "text": RideLink.ground_words("owned", ""), "ground_why": "owned", "ground_help": "land", "ground_tile": sale}))
		nodes.append(card)
		card.accept_button.pressed.emit()
		assert_not_null(screen.tools.lander, "the Land tool is open")
		assert_eq(screen.tools.lander.mode, LandTool.Mode.BUY)
		assert_true(screen.tools.lander.marked.has(sale), "with the tile marked")
	var none: Dictionary = UiConnectCard.read(park, _plan({"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "text": RideLink.ground_words("path", ""), "ground_why": "path", "ground_help": ""}), ride)
	assert_eq(str(none["accept"]), "Draw it")
	assert_eq(str(none["help"]), "")
	# Move starts the move of this ride.
	var card2: UiConnectCard = UiConnectCard.new(screen, ride.id, _plan(base))
	nodes.append(card2)
	card2.accept_button.pressed.emit()
	assert_true(screen.tools.designing is MoveTool and (screen.tools.designing as MoveTool).ride_id == ride.id, "the move tool is on this ride")


## The QA steps: a coaster on a hill, one tap on the card, joined, and guests can come.
func test_a_coaster_on_a_hill_is_joined_by_one_tap() -> void:
	var lib: DefLibrary = Fx.library()
	var park: Park = Park.new(lib, 1)
	park.scenario.start(park, lib.scenario("s03_pinecone_hollow"))
	RideLink.forget()
	var center: Vector2i = Vector2i(20, 28)
	var first: Vector2i = center - World.DIRS[1] * 2
	var base: int = 0
	for k: int in 6:
		base = maxi(base, park.world.tile_top(first + World.DIRS[1] * k))
	var res: CommandResult = park.execute(TrackArea.track_start("junior_coaster", first.x, first.y, base, 1, 6))
	assert_true(res.ok, res.error)
	var ride: Ride = park.rides.ride(int(res.data["id"]))
	var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
	for k: int in 5:
		var c: Dictionary = TrackBuilder.next_piece(park, ride.id, true, sel)
		if not c.is_empty():
			park.execute(c)
	var finisher: TrackFinisher = TrackFinisher.new(park, ride.id, TrackFinisher.Style.SIMPLE)
	while not finisher.step(1000000):
		pass
	assert_true(park.execute(finisher.command()).ok and ride.track.is_circuit_complete())
	var screen: UiParkScreen = UiParkScreen.new()
	nodes.append(screen)
	assert_eq(screen.start_loaded_park(lib, park, null), "")
	assert_false(RideLink.problem(park, ride).is_empty(), "not joined yet")
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	nodes.append(card)
	screen.add_child(card)
	# The look takes a step a frame (ToolHost): the card is up and grey, then it changes in place.
	assert_true(bool(card.state["looking"]), "looking first")
	assert_true(card.accept_button.disabled)
	var accept: UiButton = card.accept_button
	for i: int in 60:
		if not bool(card.state["looking"]):
			break
		screen.tools._step_look()
	assert_false(bool(card.state["looking"]), "the plan came")
	assert_true(card.accept_button == accept and not accept.disabled)
	assert_true(bool(card.state["easy"]), str(card.state["words"]))
	assert_true(str(card.state["words"]).begins_with("Levels "), str(card.state["words"]))
	var plan_cost: int = int((card.state["made"] as Dictionary)["cost"])
	var cash: int = park.finance.cash
	card.accept_button.pressed.emit()
	assert_eq(RideLink.problem(park, ride), "", "joined")
	assert_eq(cash - park.finance.cash, plan_cost, "it cost what the card said")
	var open_problem: String = park.rides.open_problem(park, ride)
	assert_true(open_problem.is_empty() or open_problem == "needs_test", "guests can come once it passes its test: %s" % open_problem)


## The goal and next step lines' Connect opens the card: no cent and no corner changes until the
## card's own button (review 49).
func test_the_lines_connect_button_opens_the_card_and_changes_nothing_on_a_slope() -> void:
	var lib: DefLibrary = Fx.library()
	var park: Park = Park.new(lib, 1)
	park.scenario.start(park, lib.scenario("s03_pinecone_hollow"))
	RideLink.forget()
	var first: Vector2i = Vector2i(20, 28) - World.DIRS[1] * 2
	var base: int = 0
	for k: int in 6:
		base = maxi(base, park.world.tile_top(first + World.DIRS[1] * k))
	var res: CommandResult = park.execute(TrackArea.track_start("junior_coaster", first.x, first.y, base, 1, 6))
	assert_true(res.ok, res.error)
	var ride: Ride = park.rides.ride(int(res.data["id"]))
	var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
	for k: int in 5:
		var c: Dictionary = TrackBuilder.next_piece(park, ride.id, true, sel)
		if not c.is_empty():
			park.execute(c)
	var finisher: TrackFinisher = TrackFinisher.new(park, ride.id, TrackFinisher.Style.SIMPLE)
	while not finisher.step(1000000):
		pass
	assert_true(park.execute(finisher.command()).ok)
	var screen: UiParkScreen = UiParkScreen.new()
	nodes.append(screen)
	assert_eq(screen.start_loaded_park(lib, park, null), "")
	# The line (the coaster is not tested yet, so its own line says Test first: the Connect
	# line is built the way ride_step builds it).
	var line: Dictionary = NextStep._ride_entry(ride, NextStep.STAGE_CONNECT, "connect", "Connect it.", "Connect", "connect")
	var offered: Array[int] = []
	screen.tools.queue_offered.connect(func(id: int) -> void: offered.append(id))
	var corners: PackedInt32Array = park.world.corners.duplicate()
	var cash: int = park.finance.cash
	assert_eq(NextStep.act(line, screen.tools), "")
	assert_eq(offered, [ride.id], "the card is asked for")
	assert_eq(park.finance.cash, cash, "no cent")
	assert_eq(park.world.corners, corners, "no corner")
	assert_false(RideLink.problem(park, ride).is_empty(), "not joined")
	# The card's button builds it, and pays what the card said.
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	nodes.append(card)
	for i: int in 60:
		if not bool(card.state["looking"]):
			break
		screen.tools._step_look()
	var plan_cost: int = int((card.state["made"] as Dictionary)["cost"])
	card.accept_button.pressed.emit()
	assert_eq(RideLink.problem(park, ride), "")
	assert_eq(cash - park.finance.cash, plan_cost)
	assert_ne(park.world.corners, corners, "the ground was levelled by the card's button")
