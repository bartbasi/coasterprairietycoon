# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Misters on a hot day (FEATURES F10): patience times 1.2 inside the cap of
## times 1.8, and thirst rising at 70%, from 24 C up.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## The fixture park with a carousel, a four piece line and a mister on the
## piece at (15, 8). Returns [park, ride id, mister node].
func _setup(with_screen: bool = false) -> Array:
	var park: Park = Fixture.make_park()
	var ride: int = int(park.execute(RideArea.ride_place("carousel", 14, 3, 0)).data.get("id", 0))
	assert_true(park.execute(RideArea.ride_gate(ride, "entrance", 15, 6, 2)).ok, "entrance")
	var tiles: Array = [[15, 7, 0, -1], [15, 8, 0, -1], [14, 8, 0, -1], [13, 8, 0, -1]]
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok, "queue")
	var node: int = Fixture.node_at(park, Vector2i(15, 8))
	assert_true(park.execute(WorldArea.item_place(node, 1, "queue_mister")).ok, "mister")
	if with_screen:
		assert_true(park.execute(WorldArea.item_place(node, 3, "queue_screen")).ok, "screen")
	park.rides.refresh_links(park, park.rides.ride(ride))
	park.services.mark_dirty()
	park.services.refresh(park)
	return [park, ride, node]


func _queuer(park: Park, ride: int, node: int) -> Guest:
	var g: Guest = Fixture.guest_on(park, Vector2i(15, 8))
	g.state = Guest.State.QUEUING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride
	g.seg_a = park.world.paths.node(node).center()
	g.seg_b = g.seg_a
	g.patience_s = 1000
	return g


func test_a_mister_on_a_hot_day_adds_patience() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var g: Guest = _queuer(park, s[1], s[2])
	park.weather.temperature = 26
	assert_eq(park.guests.queue_patience(park, g), 1200)
	park.weather.temperature = 20
	assert_eq(park.guests.queue_patience(park, g), 1000, "nothing below 24 C")


func test_screen_and_mister_make_1_68() -> void:
	var s: Array = _setup(true)
	var park: Park = s[0]
	var g: Guest = _queuer(park, s[1], s[2])
	park.weather.temperature = 26
	assert_eq(park.guests.queue_patience(park, g), 1680)


func test_screen_entertainer_and_mister_stop_at_the_cap() -> void:
	var s: Array = _setup(true)
	var park: Park = s[0]
	var g: Guest = _queuer(park, s[1], s[2])
	park.weather.temperature = 26
	var hired: CommandResult = park.execute(StaffArea.staff_hire("entertainer"))
	assert_true(hired.ok)
	var m: StaffMember = park.staff.member(int(hired.data["id"]))
	m.node = s[2]
	for i: int in 40:
		park.tick()
		if park.staff.cheer_level(Vector2i(15, 8)) > 0:
			break
	if park.staff.cheer_level(Vector2i(15, 8)) == 0:
		fail("the entertainer never cheered the line")
		return
	g.state = Guest.State.QUEUING
	g.patience_s = 1000
	assert_eq(park.guests.queue_patience(park, g), GuestStore.PATIENCE_CAP)


func test_a_broken_mister_does_nothing() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var g: Guest = _queuer(park, s[1], s[2])
	park.weather.temperature = 26
	assert_true(park.world.break_item(int(s[2]), 1))
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_eq(park.guests.queue_patience(park, g), 1000)


func test_thirst_rises_slower_under_a_mister_in_the_heat() -> void:
	var rises: Array[int] = []
	# 25 C and 20 C share one thirst factor (Weather.thirst_factor), so only
	# the mister differs.
	for temp: int in [25, 20]:
		var s: Array = _setup()
		var park: Park = s[0]
		park.weather.temperature = temp
		var g: Guest = _queuer(park, s[1], s[2])
		g.thirst = 0
		park.guests._tick_reads(park)
		park.guests._second(park, g, park.clock.tick)
		rises.append(g.thirst)
	assert_true(rises[1] > 0, "thirst rises")
	assert_eq(rises[0], rises[1] * GuestStore.MISTER_THIRST / 1000, "70% under the mister at 25 C")
