# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Connect card with the far reach of RideLink: the note of a long way and its
## price, too little money said as the planner says it with a grey button, the two new
## refusals (water beside the station: Move; one free tile for two gates), the moving
## dots of a long look, and Not now that drops the look. Built on the tester's coaster
## by the pond (test_ride_link_far).

const Far: GDScript = preload("res://tests/tools/test_ride_link_far.gd")

var far: Variant
var screen: UiParkScreen
var park: Park


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	far = Far.new()


func after_each() -> void:
	if screen != null:
		screen.free()
	screen = null
	RideLink.forget()
	UiSettings.persist = true
	UiParkScreen.saving_enabled = true


func _open(p: Park) -> void:
	park = p
	screen = UiParkScreen.new()
	assert_eq(screen.start_test(park.defs, null, park), "")


func _comet() -> Ride:
	var p: Park = far._meadow()
	var r: Ride = far._coaster(p, Vector2i(42, 20), 1, Far.COMET)
	if r == null:
		fail("the coaster by the pond")
		return null
	_open(p)
	return r


func test_a_long_way_shows_its_note_then_its_price() -> void:
	var r: Ride = _comet()
	if r == null:
		return
	var plan: Dictionary = screen.tools.plan_connect(r.id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	var card: UiConnectCard = UiConnectCard.new(screen, r.id, plan)
	screen.add_layer(card)
	var words: String = str(card.state["words"])
	assert_eq(words, "%s It costs %s." % [str(plan["note"]), UiKit.money(int(plan["cost"]))])
	assert_true(words.contains("12 queue tiles and"), words)
	assert_false(card.accept_button.disabled)


func test_too_little_money_is_said_as_the_planner_says_it_with_a_grey_button() -> void:
	var r: Ride = _comet()
	if r == null:
		return
	var price: int = int(screen.tools.plan_connect(r.id, true)["cost"])
	RideLink.forget()
	park.finance.cash = price - 37400
	var plan: Dictionary = screen.tools.plan_connect(r.id, true)
	var card: UiConnectCard = UiConnectCard.new(screen, r.id, plan)
	screen.add_layer(card)
	assert_eq(str(card.state["words"]), str(plan["text"]), "as it is")
	assert_true(str(card.state["words"]).ends_with("$374 short."), str(card.state["words"]))
	assert_true(card.accept_button.disabled, "grey")
	assert_eq(card.accept_button.badge, &"no", "with the sign")
	assert_eq(card.accept_button.reason, str(plan["text"]), "and the reason")
	var cash: int = park.finance.cash
	card.accepted.emit()
	assert_eq(park.finance.cash, cash, "nothing paid")


## Review round 51, L1: a card short of money looks at the cash again when it
## changes, with the kept plan (no new search), and wakes once there is enough.
func test_a_card_short_of_money_wakes_when_the_cash_comes() -> void:
	var r: Ride = _comet()
	if r == null:
		return
	var price: int = int(screen.tools.plan_connect(r.id, true)["cost"])
	park.finance.cash = price - 37400
	var card: UiConnectCard = UiConnectCard.new(screen, r.id, screen.tools.plan_connect(r.id))
	screen.add_layer(card)
	assert_true(bool(card.state.get("short", false)), str(card.state["words"]))
	assert_true(card.accept_button.disabled)
	var asks: int = screen.tools.plain_asks
	# Still short, by less: the numbers change.
	park.finance.cash = price - 10000
	card.short_watch(100000)
	assert_true(str(card.state["words"]).ends_with("$100 short."), str(card.state["words"]))
	assert_true(card.accept_button.disabled)
	# Nothing new within CASH_MS.
	park.finance.cash = price + 5000
	card.short_watch(100000 + UiConnectCard.CASH_MS - 1)
	assert_true(card.accept_button.disabled, "not looked at yet")
	card.short_watch(100000 + UiConnectCard.CASH_MS)
	assert_false(bool(card.state.get("short", false)), str(card.state["words"]))
	assert_false(bool(card.state["looking"]), "the kept plan, no new look")
	assert_false(card.accept_button.disabled, "blue now")
	assert_eq(card.accept_button.badge, &"")
	assert_eq(screen.tools.plain_asks, asks, "no plan asked for whole")


func test_the_line_after_a_ready_made_place_says_how_much_is_short() -> void:
	var r: Ride = _comet()
	if r == null:
		return
	var price: int = int(screen.tools.plan_connect(r.id, true)["cost"])
	RideLink.forget()
	park.finance.cash = price - 37400
	screen.tools.plan_connect(r.id, true)
	var why: String = screen.ready_way._join(screen, r)
	assert_eq(why, "Joining it to the paths costs %s. You have %s, $374 short." % [UiKit.money(price), UiKit.money(price - 37400)])


func test_water_beside_the_station_offers_move() -> void:
	var p: Park = far._meadow()
	var first: Ride = far._coaster(p, Vector2i(42, 20), 1, Far.COMET)
	if first == null:
		fail("the first coaster")
		return
	var res: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 42, 19, 12, 1, 6))
	if not res.ok:
		fail("station: %s" % res.error)
		return
	var r: Ride = p.rides.ride(int(res.data["id"]))
	var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
	while not f.step(1000000):
		pass
	if f.route.is_empty() or not p.execute(f.command()).ok:
		fail("closed")
		return
	_open(p)
	var plan: Dictionary = screen.tools.plan_connect(r.id, true)
	var card: UiConnectCard = UiConnectCard.new(screen, r.id, plan)
	screen.add_layer(card)
	assert_eq(str(card.state["words"]), str(plan["text"]))
	assert_true(str(card.state["words"]).begins_with("Water lies beside"))
	assert_eq(card.accept_button.label, "Move")
	assert_eq(str(card.state["help"]), "move")


func test_one_free_tile_is_said_alone() -> void:
	var p: Park = far._meadow()
	var w: World = p.world
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 30, 40, 0))
	if not placed.ok:
		fail(placed.error)
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	var body: Array[Vector2i] = r.body_tiles()
	var keep: Vector2i = Vector2i(-1, -1)
	for b: Vector2i in body:
		var t: Vector2i = b + World.DIRS[2]
		if not body.has(t):
			keep = t
			break
	for b: Vector2i in body:
		for d: int in 4:
			var t: Vector2i = b + World.DIRS[d]
			if not body.has(t) and t != keep and t != keep + World.DIRS[2]:
				w.owned[t.y * w.width + t.x] = 0
	_open(p)
	var plan: Dictionary = screen.tools.plan_connect(r.id, true)
	var card: UiConnectCard = UiConnectCard.new(screen, r.id, plan)
	screen.add_layer(card)
	assert_eq(str(card.state["words"]), str(plan["text"]), "the planner's sentence alone")
	assert_true(str(card.state["words"]).begins_with("Only one tile beside"))


func test_a_long_look_shows_moving_dots_and_not_now_drops_it() -> void:
	var r: Ride = _comet()
	if r == null:
		return
	RideLink.forget()
	screen.tools.offer_now = r.id
	var card: UiConnectCard = UiConnectCard.new(screen, r.id)
	screen.tools.offer_now = 0
	screen.add_layer(card)
	if not bool(card.state["looking"]):
		fail("the far plan should take several slices")
		return
	var t0: int = Time.get_ticks_msec()
	card._look_since = t0
	card.living(t0 + 500)
	assert_true(card.living_bar == null or not card.living_bar.visible, "nothing before a second")
	card.living(t0 + UiConnectCard.LIVING_MS)
	assert_true(card.living_bar != null and card.living_bar.visible, "a bar after a second")
	var one: float = card.bar_block.position.x
	card.living(t0 + UiConnectCard.LIVING_MS + UiConnectCard.SWING_MS / 4)
	assert_ne(card.bar_block.position.x, one, "its block moves")
	assert_true(card.bar_block.position.x + card.bar_block.size.x <= card.living_bar.custom_minimum_size.x + 0.5, "inside its track")
	assert_true(screen.tools._waiting_plans.has(r.id))
	card.cancel_button.pressed.emit()
	assert_true(card.is_queued_for_deletion(), "Not now works while it looks")
	assert_false(screen.tools._waiting_plans.has(r.id), "and drops the look")


func test_a_long_look_that_ends_changes_the_card_and_its_button_in_place() -> void:
	var r: Ride = _comet()
	if r == null:
		return
	RideLink.forget()
	screen.tools.offer_now = r.id
	var card: UiConnectCard = UiConnectCard.new(screen, r.id)
	screen.tools.offer_now = 0
	screen.add_layer(card)
	if not bool(card.state["looking"]):
		fail("the far plan should take several slices")
		return
	card.living(card._look_since + UiConnectCard.LIVING_MS)
	assert_true(card.accept_button.disabled)
	var frames: int = 0
	while bool(card.state["looking"]) and frames < 5000:
		screen.tools.now_override = frames + 1
		screen.tools.step()
		frames += 1
	assert_false(bool(card.state["looking"]), "the plan came after %d frames" % frames)
	assert_false(card.accept_button.disabled, "the button with it")
	assert_true(str(card.state["words"]).contains("It costs"), str(card.state["words"]))
	card._process(0.0)
	assert_false(card.living_bar.visible, "the bar goes")
	assert_eq(screen.layers.back(), card)
