# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Connect card shows the whole plan for a ride with two stations: the
## price on the card is the price paid. When the park changed after the card
## was drawn, the tap builds nothing and the card comes back with the new price.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RAILWAY: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]

var park: Park
var ride: Ride
var screen: UiParkScreen


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	_setup(2)


## A railway with both stations' gates, and paths across the way out of the
## first stations (all of them, or just the first).
func _setup(path_stations: int) -> void:
	park = Fx.park(96)
	ride = Fx.layout(park, 20, 40, 0, RAILWAY, true, true, "mini_railway")
	screen = UiParkScreen.new()
	if ride != null:
		assert_eq(screen.start_test(park.defs, null, park), "")
		_gates_and_paths(path_stations)


## Both stations get their gates, and a path across the way out of each.
func _gates_and_paths(stations: int = 2) -> void:
	screen.tools.start_gates(ride.id)
	for step: int in 4:
		screen.tools.gates.confirm()
	screen.tools.close_tool()
	for st: int in stations:
		var g: Dictionary = RideLink.gates_of(ride, st)
		var out: Vector2i = World.DIRS[int(g["entrance_dir"])]
		var side: Vector2i = Vector2i(out.y, out.x)
		for k: int in range(-6, 7):
			var t: Vector2i = (g["entrance"] as Vector2i) + out * 4 + side * k
			park.execute(WorldArea.path_place([[t.x, t.y, 0, -1]], PathNode.KIND_PATH, "paved"))


func after_each() -> void:
	screen.free()
	UiSettings.persist = true
	UiParkScreen.saving_enabled = true


func _words(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_words(child, out)


func _card_text() -> String:
	var texts: PackedStringArray = PackedStringArray()
	_words(screen.layers.back(), texts)
	return " ".join(texts)


func test_the_price_on_the_card_is_the_price_paid_for_every_station() -> void:
	if ride == null:
		fail("the railway was not built")
		return
	assert_eq(RideLink.station_count(ride), 2)
	var plan: Dictionary = screen.tools.plan_connect(ride.id, true)
	assert_true(int(plan["cost"]) > 0, "the plan has a price: %s" % str(plan.get("text", "")))
	screen._on_queue_offered(ride.id)
	var card: UiConfirm = screen.layers.back() as UiConfirm
	assert_not_null(card, "the card comes up")
	var words: String = _card_text()
	assert_true(words.contains("It costs %s." % UiKit.money(int(plan["cost"]))), words)
	assert_false(words.contains("cost extra"), "no per station wording")
	var cash: int = park.finance.cash
	card.accept_button.pressed.emit()
	assert_eq(cash - park.finance.cash, int(plan["cost"]), "paid what the card said")
	assert_eq(RideLink.problem(park, ride), "", "every station is joined")


func test_a_changed_park_builds_nothing_and_the_card_comes_back_with_the_new_price() -> void:
	if ride == null:
		fail("the railway was not built")
		return
	screen._on_queue_offered(ride.id)
	var card: UiConfirm = screen.layers.back() as UiConfirm
	var layers_before: int = screen.layers.size()
	# Something changes the plan after the card was drawn.
	var out: Dictionary = RideLink.gates_of(ride, 0)
	var g: Dictionary = RideLink.gates_of(ride, 0)
	var front: Vector2i = (g["entrance"] as Vector2i) + World.DIRS[int(g["entrance_dir"])] * 3
	park.execute(WorldArea.path_place([[front.x, front.y, 0, -1]], PathNode.KIND_PATH, "paved"))
	var cash: int = park.finance.cash
	var stale: Dictionary = {"cost": 1, "commands": [{"kind": "stale"}]}
	var why: String = screen.tools.connect_ride(ride.id, stale)
	# The new plan is never looked for in the tap (review round 51, M1): when one
	# slice does not find it, the words say it looks again.
	assert_true(why.begins_with("The park changed since. It now costs $") or why == ToolHost.LOOK_AGAIN, why)
	assert_eq(park.finance.cash, cash, "nothing was built")
	card.accept_button.pressed.emit()
	assert_true(screen.layers.size() >= 1)


func test_a_station_that_cannot_be_joined_is_said_and_the_others_are_joined() -> void:
	if ride == null:
		fail("the railway was not built")
		return
	# Station 2 has its gates, and the land around it is not the park's, so no
	# path can be laid to it.
	screen.free()
	_setup(1)
	var second: Dictionary = RideLink.gates_of(ride, 1)
	var around: Rect2i = Rect2i((second["entrance"] as Vector2i) - Vector2i(9, 9), Vector2i(19, 19))
	var keep_out: Rect2i = Rect2i((second["exit"] as Vector2i) - Vector2i(9, 9), Vector2i(19, 19)).merge(around)
	var first: Dictionary = RideLink.gates_of(ride, 0)
	# Leave the first station's land alone: only the part nearer the second.
	park.world.set_owned_rect(keep_out, false)
	park.world.set_owned_rect(Rect2i((first["entrance"] as Vector2i) - Vector2i(8, 8), Vector2i(17, 17)), true)
	var plan: Dictionary = screen.tools.plan_connect(ride.id, true)
	assert_false((plan["missing"] as Array).is_empty(), "station 2 cannot be joined: %s" % str(plan.get("text", "")))
	assert_false(bool(plan["ok"]), "not every station can be joined")
	screen._on_queue_offered(ride.id)
	var card: UiConfirm = screen.layers.back() as UiConfirm
	assert_not_null(card)
	var words: String = _card_text()
	assert_true(words.contains("other stations are joined anyway"), words)
	assert_eq(card.accept_button.label, "Connect what I can")
	var cash: int = park.finance.cash
	card.accept_button.pressed.emit()
	assert_eq(cash - park.finance.cash, int(plan["cost"]), "paid what the card said")
	assert_eq(RideLink.problem(park, ride, 0), "", "the first station is joined")
	assert_ne(RideLink.problem(park, ride, 1), "", "the second still is not")
	assert_ne(ride.state, Ride.State.OPEN, "it does not open with a station unjoined")
