# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Queue screens that do something, first aid, the cash machine and the photo
## booth (DESIGN 7.6, 7.7, 7.9, 7.17, 11.5, 11.6, 11.7, T49, T60, T66).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND
## A carousel with its entrance on the east side and a 14 tile line that runs
## east, down and back west to the main path at (12, 8).
const LINE: Array = [[18, 4], [19, 4], [20, 4], [20, 5], [20, 6], [20, 7], [20, 8], [19, 8], [18, 8],
	[17, 8], [16, 8], [15, 8], [14, 8], [13, 8]]


## [park, ride id]
func _queue_park() -> Array:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 14, 3, 0))
	assert_true(placed.ok, "carousel: %s" % placed.error)
	var ride: int = int(placed.data.get("id", 0))
	assert_true(park.execute(RideArea.ride_gate(ride, "entrance", 17, 4, 1)).ok, "entrance")
	var tiles: Array = []
	for t: Array in LINE:
		tiles.append([t[0], t[1], 0, -1])
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok, "queue")
	park.rides.refresh_links(park, park.rides.ride(ride))
	assert_eq(park.rides.ride(ride).queue_nodes.size(), LINE.size(), "the line reaches the entrance")
	return [park, ride]


func _screen(park: Park, tile: Vector2i) -> int:
	var node: int = Fixture.node_at(park, tile)
	var result: CommandResult = park.execute(WorldArea.item_place(node, 0, "queue_screen"))
	assert_true(result.ok, "screen: %s" % result.error)
	park.services.refresh(park)
	return node


## A guest standing in the line on a tile.
func _queuer(park: Park, ride: int, tile: Vector2i) -> Guest:
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 8))
	g.state = Guest.State.QUEUING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride
	g.seg_a = park.world.paths.node(Fixture.node_at(park, tile)).center()
	g.seg_b = g.seg_a
	g.queue_start_tick = park.clock.tick
	g.patience_s = 200
	return g


func _hold_needs(g: Guest) -> void:
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	g.nausea = 0
	g.energy = 1000000


func test_a_screen_covers_four_tiles_each_way_along_its_line() -> void:
	var s: Array = _queue_park()
	var park: Park = s[0]
	_screen(park, Vector2i(20, 6))
	for i: int in LINE.size():
		var tile: Vector2i = Vector2i(LINE[i][0], LINE[i][1])
		assert_eq(park.services.screen_covers(tile), i >= 0 and i <= 8, "tile %d of the line" % i)
	assert_false(park.services.screen_covers(Vector2i(12, 8)), "the path is not a line tile")


func test_a_broken_or_removed_screen_covers_nothing() -> void:
	var s: Array = _queue_park()
	var park: Park = s[0]
	var node: int = _screen(park, Vector2i(20, 6))
	park.world.break_item(node, 0)
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_false(park.services.screen_covers(Vector2i(20, 6)))
	park.world.repair_item(node, 0, false)
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_true(park.services.screen_covers(Vector2i(20, 6)))
	assert_true(park.execute(WorldArea.item_remove(node, 0)).ok)
	park.services.refresh(park)
	assert_false(park.services.screen_covers(Vector2i(20, 6)), "a command marks it dirty")


func test_queue_patience_and_the_cap() -> void:
	var s: Array = _queue_park()
	var park: Park = s[0]
	_screen(park, Vector2i(20, 6))
	var under: Guest = _queuer(park, s[1], Vector2i(20, 5))
	var away: Guest = _queuer(park, s[1], Vector2i(16, 8))
	assert_eq(park.guests.queue_patience(park, under), 280, "times 1.4")
	assert_eq(park.guests.queue_patience(park, away), 200)
	var hired: CommandResult = park.execute(StaffArea.staff_hire("entertainer"))
	var m: StaffMember = park.staff.member(int(hired.data["id"]))
	park.staff._set_cover(park, m, Vector2i(20, 5))
	assert_eq(park.guests.queue_patience(park, under), 360, "1.4 times 1.3 is capped at 1.8")


func test_queuing_under_a_screen_cheers_and_thinks_t49_once_a_ride() -> void:
	var s: Array = _queue_park()
	var park: Park = s[0]
	_screen(park, Vector2i(20, 6))
	var g: Guest = _queuer(park, s[1], Vector2i(20, 5))
	g.patience_s = 100000
	var gained: PackedInt32Array = PackedInt32Array()
	park.clock.tick += SECOND
	if not GuestStore.on_beat(g, park.clock.tick):
		park.clock.tick += SECOND
	for i: int in 2:
		_hold_needs(g)
		g.happiness = 800000
		g.state = Guest.State.QUEUING
		park.guests._second(park, g, park.clock.tick)
		gained.append(g.happiness - 800000)
		park.clock.tick += GuestStore.BEAT * SECOND
	# Each beat counts two seconds of +0.1.
	assert_eq(gained[0], 200 + 5000, "+0.1 a second and T49 (+5)")
	assert_eq(gained[1], 200, "T49 once for this ride")
	assert_eq(Array(g.screened), [s[1]])
	var t49: int = 0
	for t: Dictionary in g.thoughts:
		if t["id"] == "T49":
			t49 += 1
			assert_eq(int(t["subject"]), s[1])
	assert_eq(t49, 1)


func test_a_sick_guest_goes_to_first_aid_and_feels_better() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.stall_place("first_aid", 13, 10, 3))
	assert_true(placed.ok, placed.error)
	var aid: Stall = park.stalls.stall(int(placed.data["id"]))
	park.tick()
	Fixture.build_fields(park, [aid.node])
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 16))
	# At the seek level, under the level where guests can be sick.
	g.nausea = 700000
	g.happiness = 700000
	assert_true(park.guests._seek(park, g, GuestStore.NEED_NAUSEA, park.clock.tick))
	assert_eq(int(g.goal), int(Guest.Goal.STALL))
	assert_eq(g.goal_id, aid.id, "the first aid room, not a bench")
	var cash: int = park.finance.cash
	park.events.drain()
	var t66: bool = false
	for i: int in 3000:
		park.tick()
		for e: Dictionary in park.events.drain():
			if e["kind"] == "guest.thought" and e["data"]["id"] == "T66" and e["data"]["guest"] == g.id:
				t66 = true
		if t66:
			break
	assert_true(t66, "T66")
	assert_true(g.nausea < 100000, "nausea back to 0 (a little since)")
	assert_true(park.finance.cash >= cash - 1000, "free: only running costs moved cash")


func test_a_guest_short_of_cash_uses_the_cash_machine_twice_at_most() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.stall_place("cash_machine", 13, 10, 3))
	assert_true(placed.ok, placed.error)
	var atm: Stall = park.stalls.stall(int(placed.data["id"]))
	park.tick()
	Fixture.build_fields(park, [atm.node])
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 16))
	g.cash = 1500
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal_id, atm.id, "under $20: the cash machine (7.7 step 4)")
	for i: int in 3000:
		park.tick()
		if g.atm_uses > 0:
			break
	assert_eq(g.atm_uses, 1)
	assert_true(g.cash >= 1500 + GuestStore.ATM_MIN and g.cash <= 1500 + GuestStore.ATM_MAX and g.cash % 100 == 0, "a whole dollar amount: %d" % g.cash)
	# Out of cash with a use left: it goes to the machine, not home.
	g.cash = 500
	g.goal = Guest.Goal.NONE
	g.state = Guest.State.WANDERING
	park.guests._check_leave(park, g, park.clock.tick)
	assert_eq(g.leave_reason, "")
	assert_eq(g.goal_id, atm.id)
	park.guests._check_leave(park, g, park.clock.tick)
	assert_eq(g.leave_reason, "", "still on its way")
	# No uses left: home.
	g.atm_uses = 2
	park.guests._check_leave(park, g, park.clock.tick)
	assert_eq(g.leave_reason, "cash")


func test_no_cash_machine_means_leaving_as_before() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 16))
	g.cash = 500
	park.guests._check_leave(park, g, park.clock.tick)
	assert_eq(g.leave_reason, "cash")


## A tracked ride stand-in with an on-ride photo piece and its exit on a tile.
func _photo_ride(park: Park, exit: Vector2i) -> Ride:
	var r: Ride = Ride.new()
	r.id = park.rides.next_id
	park.rides.next_id += 1
	r.def = park.defs.ride("looping_coaster")
	r.state = Ride.State.OPEN
	r.excitement = 500
	r.exit = exit
	r.track = TrackRide.new()
	var seg: TrackSegment = TrackSegment.new()
	seg.flags = TrackSegment.FLAG_PHOTO
	r.track.segments.append(seg)
	park.rides.by_id[r.id] = r
	park.rides.ids.append(r.id)
	return r


func test_a_photo_booth_links_to_one_ride_near_its_exit() -> void:
	var park: Park = Fixture.make_park()
	var a: Ride = _photo_ride(park, Vector2i(14, 12))
	var b: Ride = _photo_ride(park, Vector2i(14, 13))
	var far: Ride = _photo_ride(park, Vector2i(3, 3))
	var placed: CommandResult = park.execute(RideArea.stall_place("photo_booth", 13, 10, 3))
	assert_true(placed.ok, placed.error)
	var booth: int = int(placed.data["id"])
	park.services.refresh(park)
	assert_eq(park.services.photo_booth(a.id), booth, "the lower ride id takes it")
	assert_eq(park.services.photo_booth(b.id), 0, "a booth links to one ride")
	assert_eq(park.services.photo_booth(far.id), 0, "more than 5 tiles away")
	assert_eq(park.services.photo_ride(booth), a.id)
	# Without the photo piece there is no link.
	a.track.segments[0].flags = 0
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_eq(park.services.photo_booth(b.id), booth, "now the next ride takes it")


func test_riders_buy_photos_at_the_designed_share() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _photo_ride(park, Vector2i(14, 12))
	var placed: CommandResult = park.execute(RideArea.stall_place("photo_booth", 13, 10, 3))
	var booth: Stall = park.stalls.stall(int(placed.data["id"]))
	park.services.refresh(park)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	var bought: int = 0
	for i: int in 2000:
		g.cash = 100000
		g.items = PackedStringArray()
		park.guests._photo(park, g, r, 0)
		if g.items.has("photo_booth"):
			bought += 1
	assert_true(bought > 230 and bought < 370, "15%% at E_app 0: %d of 2000" % bought)
	assert_eq(booth.sold_total, bought)
	park.events.drain()
	g.cash = 100000
	g.items = PackedStringArray()
	park.guests._photo(park, g, r, 2834)
	assert_true(g.items.has("photo_booth"), "15% + 3% x 28.34 is 100%")
	assert_eq(str(g.thoughts[0]["id"]), "T60")
	assert_eq(int(g.thoughts[0]["subject"]), r.id)
	park.guests._photo(park, g, r, 2834)
	assert_eq(g.items.count("photo_booth"), 1, "one photo at most (7.12)")
	# A closed booth sells nothing.
	booth.open = false
	g.items = PackedStringArray()
	park.guests._photo(park, g, r, 2834)
	assert_false(g.items.has("photo_booth"))


func test_facilities_survive_a_load() -> void:
	var s: Array = _queue_park()
	var park: Park = s[0]
	_screen(park, Vector2i(20, 6))
	var g: Guest = _queuer(park, s[1], Vector2i(20, 5))
	g.screened.append(s[1])
	g.state = Guest.State.WANDERING
	g.atm_uses = 1
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	q.tick()
	assert_true(q.services.screen_covers(Vector2i(20, 6)), "rebuilt after the load")
	assert_eq(Array(q.guests.guest(g.id).screened), [s[1]])
	assert_eq(q.guests.guest(g.id).atm_uses, 1)
