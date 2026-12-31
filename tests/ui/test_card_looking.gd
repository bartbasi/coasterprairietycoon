# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Connect card and the line after a ready made Place while the plan
## still looks (RideLink plans in slices): the card stays unseen for a short
## look and comes up with the plan, or past ToolHost.LOOK_QUIET_MS saying it
## looks with a grey button; it changes in place when the plan comes. The
## line never says no path reaches the ride while the plan is not done.

const Ground: GDScript = preload("res://tests/tools/test_ride_link_ground.gd")

var screen: UiParkScreen
var park: Park
var ride: Ride


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false


func after_each() -> void:
	if screen != null:
		screen.free()
	screen = null
	RideLink.forget()
	UiSettings.persist = true
	UiParkScreen.saving_enabled = true


func _start() -> bool:
	var made: Array = Ground.new()._hill(Vector2i(20, 28), 1)
	if made.is_empty():
		fail("the hill start")
		return false
	park = made[0]
	ride = made[1]
	screen = UiParkScreen.new()
	assert_eq(screen.start_test(park.defs, null, park), "")
	RideLink.forget()
	return true


## Frames of the tool host, a ms each, until the plan is no longer looked for.
func _until_done(most: int) -> int:
	var frames: int = 0
	while RideLink.looking(park, ride.id) and frames < most:
		screen.tools.now_override = frames + 1
		screen.tools.step()
		frames += 1
	return frames


func test_a_short_look_keeps_the_card_unseen_and_it_comes_up_with_the_plan() -> void:
	if not _start():
		return
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.add_layer(card)
	assert_true(bool(card.state["looking"]), "the plan looks")
	assert_true(card.quiet, "unseen while it looks")
	assert_false(card.visible, "hidden: it takes no touch")
	assert_true(card.accept_button.disabled, "nothing to tap without a price")
	var frames: int = _until_done(2000)
	assert_true(frames >= 2, "several slices: %d" % frames)
	screen.tools.step()
	assert_false(bool(card.state["looking"]), "the plan came")
	assert_false(card.quiet, "and the card with it")
	assert_true(card.visible)
	assert_false(card.accept_button.disabled)
	assert_true(str(card.state["words"]).contains("Levels"), str(card.state["words"]))
	assert_eq(screen.layers.back(), card, "the same card, changed in place")


func test_past_the_quiet_time_the_card_says_it_looks() -> void:
	if not _start():
		return
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.add_layer(card)
	card._process(0.0)
	assert_true(card.quiet, "within the quiet time")
	card.quiet_since = Time.get_ticks_msec() - ToolHost.LOOK_QUIET_MS - 1
	card._process(0.0)
	assert_false(card.quiet, "shown, looking")
	assert_true(card.visible)
	assert_true(str(card.state["words"]).begins_with("Looking for a way"), str(card.state["words"]))
	assert_true(card.accept_button.disabled)
	card.accepted.emit()
	assert_ne(RideLink.problem(park, ride), "", "a tap while it looks builds nothing")


func test_the_line_after_a_ready_made_place_never_says_no_path_while_it_looks() -> void:
	if not _start():
		return
	var made: Dictionary = screen.tools.plan_connect(ride.id)
	assert_true(bool(made["looking"]))
	var why: String = screen.ready_way._join(screen, ride)
	assert_eq(why, UiReadyRide.LOOKING_JOIN)
	var line: String = UiReadyRide._words(ride, false, why, CommandResult.success(), park)
	assert_false(line.contains("No path"), line)
	assert_false(line.contains("can't"), line)
	assert_true(line.contains("Testing it now."), line)
	assert_ne(RideLink.problem(park, ride), "", "nothing built unseen")


func test_a_card_after_the_hosts_quiet_time_shows_at_once() -> void:
	if not _start():
		return
	screen.tools.offer_now = ride.id
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.tools.offer_now = 0
	screen.add_layer(card)
	assert_true(bool(card.state["looking"]))
	assert_false(card.quiet, "no second wait")
	assert_true(card.visible)


func test_an_unseen_card_is_not_closed_it_shows() -> void:
	if not _start():
		return
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.add_layer(card)
	assert_true(card.quiet)
	card.close()
	assert_false(card.is_queued_for_deletion(), "not closed unseen")
	assert_true(card.visible, "it shows instead")
	card.close()
	assert_true(card.is_queued_for_deletion(), "seen, it closes")


func test_an_unseen_card_goes_with_its_ride() -> void:
	if not _start():
		return
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.add_layer(card)
	assert_true(park.execute(RideArea.ride_demolish(ride.id)).ok)
	card._process(0.0)
	assert_true(card.is_queued_for_deletion())


## Review round 51: a join the tapped button showed comes by itself once its plan is
## there. Until then the card says it connects, with its bar and no button to press,
## and it goes when the join is done.
func test_a_promised_join_says_connecting_and_the_card_goes_when_it_is_done() -> void:
	if not _start():
		return
	screen.tools.plan_connect(ride.id)
	screen.tools._join_later(ride.id, 0, ToolHost.MOST_ANY)
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.add_layer(card)
	assert_true(bool(card.state["joining"]))
	assert_eq(str(card.state["words"]), ToolHost.CONNECTING % ride.name)
	assert_false(card.accept_button.visible, "no button to press")
	card._show_now()
	card.living(card._look_since)
	assert_true(card.living_bar != null and card.living_bar.visible, "the bar at once")
	_until_done(4000)
	screen.tools.step()
	assert_eq(RideLink.problem(park, ride), "", "joined by itself")
	assert_true(card.is_queued_for_deletion(), "the card goes")
	assert_true(bool(screen.tools.last_join["ok"]))


func test_putting_the_connecting_card_away_keeps_the_join() -> void:
	if not _start():
		return
	var said: Array[String] = []
	screen.tools.notice.connect(func(text: String, _good: bool) -> void: said.append(text))
	screen.tools.plan_connect(ride.id)
	screen.tools._join_later(ride.id, 0, ToolHost.MOST_ANY)
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.add_layer(card)
	card._show_now()
	# Closed (a tap beside it, Back, Not now): put away, not refused.
	card.close()
	assert_true(card.is_queued_for_deletion())
	assert_true(screen.tools.joining(ride.id), "the join goes on")
	_until_done(4000)
	screen.tools.step()
	assert_eq(RideLink.problem(park, ride), "", "joined by itself")
	assert_true(said.has("%s is joined to the paths." % ride.name), str(said))


func test_a_put_away_card_comes_back_when_the_join_asks_after_all() -> void:
	if not _start():
		return
	var offered: Array[int] = []
	screen.tools.queue_offered.connect(func(id: int) -> void: offered.append(id))
	screen.tools.plan_connect(ride.id)
	# The button showed less than the join costs.
	screen.tools._join_later(ride.id, 0, 1)
	var card: UiConnectCard = UiConnectCard.new(screen, ride.id)
	screen.add_layer(card)
	card._show_now()
	card.close()
	_until_done(4000)
	screen.tools.step()
	assert_ne(RideLink.problem(park, ride), "", "nothing built: dearer")
	assert_false(screen.tools.joining(ride.id))
	assert_true(str(screen.tools.last_join.get("why", "")).begins_with("dearer"), str(screen.tools.last_join))
	assert_eq(offered, [ride.id], "the card comes back and asks")
