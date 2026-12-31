# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The goal line, the ride page's way to the goal, the engineer card with the goal and
## the "costs more than guests will pay" line, for the picture and audit run
## (tests/ui/shots.gd).

const TrackFx: GDScript = preload("res://tests/track/track_fixtures.gd")
const EngineerShots: GDScript = preload("res://tests/ui/shots_engineer.gd")


## A watch that always shows the line it is given, so the picture holds still.
class Fixed:
	extends NextStepWatch
	var line: Dictionary = {}

	func update(_park: Park, _now_ms: int, _busy: bool) -> Dictionary:
		return line


static func _begin(host: Object, scenario: String) -> UiParkScreen:
	if host._shell.park_screen != null and is_instance_valid(host._shell.park_screen):
		await host._clear_park_layers(host._shell.park_screen)
	host._shell._free_park()
	await host._frames(3)
	host._shell._begin_new(scenario)
	await host._frames(4)
	var screen: UiParkScreen = host._shell.park_screen
	screen.set_speed(0)
	GoalStep.reset()
	return screen


static func _show(host: Object, screen: UiParkScreen, line: Dictionary) -> void:
	var fixed: Fixed = Fixed.new()
	fixed.line = line
	screen.next_watch = fixed
	# News from the setup (a park record from the test run) goes first, so the goal line
	# has the place.
	await host._frames(4)
	screen.hud.tick_toast(30.0)
	await host._frames(2)


## A coaster that has been tested, counted once and rated low. The station goes on
## the first spot near the gate where one fits.
static func _coaster(screen: UiParkScreen, excitement: int) -> Ride:
	var park: Park = screen.park
	var ride: Ride = null
	var spots: Array[Vector2i] = []
	for y: int in range(0, park.world.height, 2):
		for x: int in range(0, park.world.width, 2):
			var t: Vector2i = Vector2i(x, y)
			if park.world.is_owned(t):
				spots.append(t)
	var types: Array = park.defs.rides.keys()
	types.sort()
	for type_id: Variant in types:
		var def: RideDef = park.defs.rides[type_id]
		if def.category != "coaster" or def.kind == "flat" or not RideArea.is_available(park, def.id):
			continue
		for at: Vector2i in spots:
			if ride != null:
				break
			var cmd: Dictionary = TrackArea.track_start(def.id, at.x, at.y, park.world.ground_piece(at).x, 0, 6)
			if not park.check(cmd).ok or not park.execute(cmd).ok:
				continue
			var made: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
			if TrackFx.layout_more(park, made, TrackFx.hill(5)) != null:
				var route: Dictionary = TrackBuilder.close_circuit(park, made.id)
				if not route.is_empty() and park.execute(route).ok:
					ride = made
					break
			park.execute(RideArea.ride_demolish(made.id))
		if ride != null:
			break
	if ride == null:
		return null
	TrackFx.run_test(park, ride.id)
	ride.goal_counted = true
	ride.needs_test = false
	if ride.excitement >= 400 or ride.excitement < 0:
		ride.excitement = excitement
	return ride


## The goal line for excitement, tickets and guests, each on its own park.
static func goal_lines(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s03_pinecone_hollow")
	var ride: Ride = _coaster(screen, 280)
	if ride == null:
		print("PROBLEM %s goal_lines: the coaster did not build" % device)
	var line: Dictionary = GoalStep._coasters(screen.park, 400, 2, 0, true)
	print("goal line excitement: ", line.get("text", ""), " | ", line.get("button", ""))
	await _show(host, screen, line)
	await host._frames(8)
	await host._snap(device, "goal_excitement")
	# The same goal with a type that cannot make it: the line points to the ready made list.
	screen = await _begin(host, "s02_brookside_commons")
	screen.park.finance.cash = 5_000_000
	var carousel: Ride = _open_ride(screen, "carousel")
	if carousel != null:
		carousel.riders_last_month = 60
		screen.park.execute(RideArea.ride_set(carousel.id, "price", 10))
	line = GoalStep._income(screen.park, 200000, 0, "goal:ride_income")
	print("goal line tickets: ", line.get("text", ""), " | ", line.get("button", ""))
	await _show(host, screen, line)
	await host._frames(8)
	await host._snap(device, "goal_tickets")
	# A dear ride: its own line, with a button that sets the price guests like.
	if carousel != null:
		screen.park.execute(RideArea.ride_set(carousel.id, "price", (screen.park.rides.fair_price(screen.park, carousel) / 10 + 1) * 10))
		var dear: Dictionary = NextStep.ride_step(screen.park, carousel)
		print("dear line: ", dear.get("text", ""), " | ", dear.get("button", ""))
		await _show(host, screen, dear)
		await host._frames(8)
		await host._snap(device, "dear_row")
	screen = await _begin(host, "s03_pinecone_hollow")
	line = GoalStep._guests(screen.park, 150, 40)
	print("goal line guests: ", line.get("text", ""), " | ", line.get("button", ""))
	await _show(host, screen, line)
	await host._frames(8)
	await host._snap(device, "goal_guests")
	await host._clear_park_layers(screen)


static func _open_ride(screen: UiParkScreen, def_id: String) -> Ride:
	var park: Park = screen.park
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	for r: int in range(3, 12):
		for dy: int in range(-r, r + 1):
			for dx: int in [-r, r]:
				var at: Vector2i = gate.tile + Vector2i(dx, dy)
				var before: PackedInt32Array = park.rides.ids.duplicate()
				if park.execute(RideArea.ride_place(def_id, at.x, at.y, 0)).ok:
					for id: int in park.rides.ids:
						if not before.has(id):
							screen.tools.connect_ride(id)
							park.execute(RideArea.ride_open(id))
							return park.rides.ride(id)
	return null


## The ride page of a coaster under the goal: what would raise it.
static func ride_raise(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s03_pinecone_hollow")
	var ride: Ride = _coaster(screen, 280)
	if ride == null:
		print("PROBLEM %s ride_raise: the coaster did not build" % device)
		return
	screen.open_panel("ride", ride.id)
	await host._frames(4)
	for panel: UiInfoPanel in screen.panels:
		if panel is UiRidePanel:
			panel.select_tab(1)
	await host._frames(8)
	screen.hud.tick_toast(30.0)
	await host._frames(2)
	print("ride page words: ", CoasterRaise.words(screen.park, ride, 400))
	await host._snap(device, "ride_raise")
	await host._clear_park_layers(screen)


## The engineer's offer with the goal in its "Then" line: the case park gets the coaster
## goal of Pinecone Hollow, so the card has a goal to name.
static func engineer_goal(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s03_pinecone_hollow")
	var case: Array = EngineerShots.Cases.design_case("no_chain", "chain lift")
	if case.is_empty():
		print("PROBLEM %s engineer_goal: the case did not build" % device)
		return
	var park: Park = case[0]
	var ride: Ride = case[1]
	park.scenario.def = screen.park.scenario.def
	# The case coaster is better than the goal of 4.0, so the goal is raised for the picture
	# (and put back after it): the card then has something to say about it.
	var saved_objective: Dictionary = park.scenario.def.objective.duplicate(true)
	var raised: Dictionary = saved_objective.duplicate(true)
	raised["excitement"] = 900
	for part: Variant in raised.get("parts", []):
		if part is Dictionary and str((part as Dictionary).get("kind", "")) == "coasters":
			(part as Dictionary)["excitement"] = 900
	park.scenario.def.objective = raised
	park.scenario.milestones_done = screen.park.scenario.milestones_done.duplicate()
	UiEngineerDesk.reset()
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	screen.add_layer(card)
	await host._frames(6)
	UiEngineerDesk.work(park, ride.id, true)
	await host._frames(10)
	await host._snap(device, "engineer_goal")
	card.close()
	park.scenario.def.objective = saved_objective
	UiEngineerDesk.reset()
	await host._clear_park_layers(screen)


## Why fewer guests come: the date popover in a winter month with heavy rain, the guests
## graph with its arrivals line, and the rating page with a Litter Warning and dirt.
static func season_words(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s02_brookside_commons")
	var park: Park = screen.park
	park.weather.climate = "temperate"
	park.clock.start_month = 0
	park.weather.kind = Weather.Kind.HEAVY_RAIN
	park.weather.temperature = 2
	park.guests.arrivals_this_month = 16
	park.guests.arrivals_last_month = 52
	park.rating.live = true
	park.rating.awards = [{"id": "litter_warning", "year": 1}]
	park.rating.year_days = 150
	park.rating.year_dirt = 150 * 180
	park.rating.parts[ParkRating.PARTS.find("cleanliness")] = 70
	await host._frames(6)
	screen.hud.tick_toast(30.0)
	screen._open_date()
	await host._frames(8)
	await host._snap(device, "season_popover")
	await host._clear_park_layers(screen)
	screen.open_manage("graphs")
	await host._frames(8)
	for layer: Control in screen.layers:
		if layer is UiManageScreen:
			var page: UiGraphPage = _find(layer, "UiGraphPage") as UiGraphPage
			if page != null:
				page.choose("guests", "month")
	await host._frames(8)
	await host._snap(device, "season_graph")
	await host._clear_park_layers(screen)
	screen.open_manage("rating")
	await host._frames(8)
	await host._snap(device, "season_rating")
	await host._clear_park_layers(screen)


static func _find(node: Node, class_name_text: String) -> Node:
	for child: Node in node.get_children():
		if child.get_script() != null and str(child.get_script().get_global_name()) == class_name_text:
			return child
		var deeper: Node = _find(child, class_name_text)
		if deeper != null:
			return deeper
	return null


## The "came through the gate" graph: a park with a year of points, and a park from an
## older save whose series holds only the last four months.
static func gate_graph(device: String, host: Object) -> void:
	for kind: String in ["year", "old"]:
		var screen: UiParkScreen = await _begin(host, "s02_brookside_commons")
		var park: Park = screen.park
		park.weather.climate = "temperate"
		park.clock.start_month = 5
		for i: int in 13:
			park.guests.arrivals_last_month = 90 + 40 * absi(6 - (i + 5) % 12)
			park.clock.tick = (park.clock.month_count() + 1) * SimClock.TICKS_PER_MONTH - 1
			park.finance.cash += 1000
			park.history.end_month(park)
			park.clock.tick += 1
		if kind == "old":
			park.history._months["arrived"] = park.history.monthly("arrived").slice(9)
		screen.open_manage("graphs")
		await host._frames(8)
		for layer: Control in screen.layers:
			if layer is UiManageScreen:
				var page: UiGraphPage = _find(layer, "UiGraphPage") as UiGraphPage
				if page != null:
					page.choose("arrived", "month")
					await host._frames(4)
					if page.chart != null:
						page.chart.read_at(30.0)
		await host._frames(6)
		await host._snap(device, "gate_graph_" + kind)
		await host._clear_park_layers(screen)


## A broken ride with no mechanic: its page has the hire button with the wage.
static func broken_hire(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s02_brookside_commons")
	var park: Park = screen.park
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var ride: Ride = null
	for r: int in range(3, 10):
		for dx: int in range(-r, r + 1):
			var at: Vector2i = gate.tile + Vector2i(dx, r)
			if ride == null and park.execute(RideArea.ride_place("carousel", at.x, at.y, 0)).ok:
				ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	if ride == null:
		print("PROBLEM %s broken_hire: no ride" % device)
		return
	ride.state = Ride.State.BROKEN
	screen.open_panel("ride", ride.id)
	await host._frames(8)
	screen.hud.tick_toast(30.0)
	await host._snap(device, "broken_hire")
	await host._clear_park_layers(screen)


## The reason of a greyed chip on the Graphs page, over the page.
static func grey_hint(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s02_brookside_commons")
	screen.open_manage("graphs")
	await host._frames(8)
	for layer: Control in screen.layers:
		if layer is UiManageScreen:
			var page: UiGraphPage = _find(layer, "UiGraphPage") as UiGraphPage
			if page != null:
				page.series_id = "arrived"
				page.refresh(true)
				await host._frames(4)
				var chip: UiButton = page._chips.get("range_day") as UiButton
				if chip != null:
					chip.long_pressed.emit()
					screen.hint(chip.reason, 30.0)
	await host._frames(6)
	await host._snap(device, "grey_hint")
	await host._clear_park_layers(screen)


## Every place that hires: the Staff page, a next step line and a goal line, each with the fee.
static func hire_lines(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s02_brookside_commons")
	screen.park.staff.vandalism = true
	var park: Park = screen.park
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var ride: Ride = null
	for r: int in range(3, 10):
		for dx: int in range(-r, r + 1):
			var at: Vector2i = gate.tile + Vector2i(dx, r)
			if ride == null and park.execute(RideArea.ride_place("carousel", at.x, at.y, 0)).ok:
				ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	if ride == null:
		print("PROBLEM %s hire_lines: no ride" % device)
		return
	ride.state = Ride.State.BROKEN
	var broken: Dictionary = NextStep.ride_step(park, ride)
	print("next step line: ", broken.get("text", ""), " | ", broken.get("button", ""))
	await _show(host, screen, broken)
	await host._frames(6)
	await host._snap(device, "hire_line")
	var goal: Dictionary = NextStep.priced(park, NextStep._entry("goal:staff", "Hire a handyman.", "Hire", "hire", 0, "handyman"))
	print("goal line: ", goal.get("text", ""), " | ", goal.get("button", ""))
	await _show(host, screen, goal)
	await host._frames(6)
	await host._snap(device, "hire_goal")
	screen.open_manage("staff")
	await host._frames(10)
	await host._snap(device, "hire_staff")
	await host._clear_park_layers(screen)


## The Connect card for a coaster on a slope: looking, found (levels, price), not found.
static func connect_slope(device: String, host: Object) -> void:
	var screen: UiParkScreen = await _begin(host, "s03_pinecone_hollow")
	var park: Park = screen.park
	RideLink.forget()
	var first: Vector2i = Vector2i(20, 28) - World.DIRS[1] * 2
	var base: int = 0
	for k: int in 6:
		base = maxi(base, park.world.tile_top(first + World.DIRS[1] * k))
	var res: CommandResult = park.execute(TrackArea.track_start("junior_coaster", first.x, first.y, base, 1, 6))
	if not res.ok:
		print("PROBLEM %s connect_slope: station %s" % [device, res.error])
		return
	var ride: Ride = park.rides.ride(int(res.data["id"]))
	var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
	for k: int in 5:
		var c: Dictionary = TrackBuilder.next_piece(park, ride.id, true, sel)
		if not c.is_empty():
			park.execute(c)
	var finisher: TrackFinisher = TrackFinisher.new(park, ride.id, TrackFinisher.Style.SIMPLE)
	while not finisher.step(1000000):
		pass
	if not park.execute(finisher.command()).ok:
		print("PROBLEM %s connect_slope: the coaster did not close" % device)
		return
	park.finance.cash = 5_000_000
	# The look takes a step a frame in the game. For the picture the card is let go of the
	# host while it looks (the plan is the one RideLink gives before the first step).
	RideLink.forget()
	var looking: Dictionary = RideLink.plan_ride(park, ride.id, false)
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id, looking)
	screen.tools.connect_plan_ready.disconnect(card._on_plan_ready)
	card.avoid_hinge = true
	screen.add_layer(card)
	await host._frames(6)
	print("card looking: ", card.message_label.text, " | ", card.accept_button.label, " disabled ", card.accept_button.disabled)
	await host._snap(device, "slope_looking")
	card.apply_plan(RideLink.plan_ride(park, ride.id, true))
	await host._frames(8)
	print("card found: ", card.message_label.text, " | ", card.accept_button.label)
	await host._snap(device, "slope_found")
	card.close()
	await host._frames(3)
	var water: Dictionary = {"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "note": "", "text": RideLink.ground_words("water", ""), "spot": Vector2i(-1, -1),
		"stations": [] as Array[int], "missing": [] as Array[int], "count": 1, "replaced": 0, "levels": 0, "land_cost": 0, "looking": false,
		"ground_why": "water", "ground_name": "", "ground_tile": Vector2i(-1, -1), "ground_help": "move"}
	var lost: UiConnectCard = UiConnectCard.new(screen, ride.id, water)
	lost.avoid_hinge = true
	screen.add_layer(lost)
	await host._frames(8)
	print("card not found: ", lost.message_label.text, " | ", lost.accept_button.label, " / ", lost.cancel_button.label)
	await host._snap(device, "slope_notfound")
	lost.close()
	await host._clear_park_layers(screen)
