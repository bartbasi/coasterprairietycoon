# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A plan in slices dropped half way lets go of everything it held (review
## R50-M1): the chain of waiting levels is stopped, not left waiting, so the
## park can be freed. The start is the hill start of test_ride_link_ground,
## whose look over the ground takes many slices.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## Slices by work, not by the clock (RideLink.pause_every): the same slices on
## a busy machine. The time a slice takes is the bench's to measure.
const PAUSE_EVERY: int = 20
## A drop takes well under a millisecond (the bench); this ceiling only
## catches one that runs the plan to its end on a busy machine.
const DROP_US: int = 50000


func before_each() -> void:
	RideLink.pause_every = PAUSE_EVERY


func after_each() -> void:
	RideLink.pause_every = 0
	RideLink.forget()


## The hill start, built and closed: [park, ride], or [] after failing.
func _hill() -> Array:
	var lib: DefLibrary = Fx.library()
	var p: Park = Park.new(lib, 1)
	p.scenario.start(p, lib.scenario("s03_pinecone_hollow"))
	RideLink.forget()
	var dir: int = 1
	var first: Vector2i = Vector2i(20, 28) - World.DIRS[dir] * 2
	var base: int = 0
	for k: int in 6:
		base = maxi(base, p.world.tile_top(first + World.DIRS[dir] * k))
	var res: CommandResult = p.execute(TrackArea.track_start("junior_coaster", first.x, first.y, base, dir, 6))
	if not res.ok:
		fail("station: %s" % res.error)
		return []
	var r: Ride = p.rides.ride(int(res.data["id"]))
	var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
	for k: int in 5:
		var c: Dictionary = TrackBuilder.next_piece(p, r.id, true, sel)
		if not c.is_empty():
			p.execute(c)
	var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
	while not f.step(1000000):
		pass
	if f.route.is_empty() or not p.execute(f.command()).ok or not r.track.is_circuit_complete():
		fail("finished: %s" % f.why)
		return []
	return [p, r]


## How many slices the hill start's plan takes to the end.
func _slices() -> int:
	var made: Array = _hill()
	if made.is_empty():
		return 0
	var p: Park = made[0]
	var id: int = (made[1] as Ride).id
	var n: int = 1
	var plan: Dictionary = RideLink.plan_ride(p, id, false)
	while bool(plan.get("looking", false)) and n < 5000:
		plan = RideLink.plan_ride(p, id, false)
		n += 1
	RideLink.forget()
	return n


## The hill start's plan taken for slices, then dropped: a weak reference to
## its park, and how long the drop took (microseconds). The park goes out of
## scope here.
func _drop_after(slices: int, how: String) -> Array:
	var made: Array = _hill()
	if made.is_empty():
		return [null, 0]
	var p: Park = made[0]
	var id: int = (made[1] as Ride).id
	made.clear()
	var plan: Dictionary = RideLink.plan_ride(p, id, false)
	for k: int in slices - 1:
		plan = RideLink.plan_ride(p, id, false)
	assert_true(bool(plan.get("looking", false)), "still looking after %d slices" % slices)
	assert_true(RideLink.looking(p, id))
	var t0: int = Time.get_ticks_usec()
	match how:
		"forget":
			RideLink.forget()
		"moved":
			# A path piece laid moves the key: look_on drops the plan.
			assert_true(_lay_somewhere(p), "a path piece")
			t0 = Time.get_ticks_usec()
			assert_false(RideLink.look_on(p))
		"other":
			# A plan in slices for another ride drops this one.
			var other: CommandResult = null
			for y: int in range(10, p.world.height - 10, 3):
				other = p.execute(RideArea.ride_place("carousel", 10, y, 0))
				if other.ok:
					break
			assert_true(other.ok, other.error)
			t0 = Time.get_ticks_usec()
			RideLink.plan_ride(p, int(other.data["id"]), false)
	var us: int = Time.get_ticks_usec() - t0
	assert_false(RideLink.looking(p, id), "dropped")
	RideLink.forget()
	return [weakref(p), us]


## Lays one path piece on the first tile that takes it.
func _lay_somewhere(p: Park) -> bool:
	for y: int in range(2, p.world.height - 2, 3):
		for x: int in range(2, p.world.width - 2, 3):
			var t: Vector2i = Vector2i(x, y)
			if p.execute(WorldArea.path_place([[x, y, p.world.tile_top(t), -1]], PathNode.KIND_PATH, "paved")).ok:
				return true
	return false


func test_a_finished_plan_lets_go_of_its_park() -> void:
	# The control: a plan let run to the end keeps nothing.
	var wr: WeakRef = _finished()
	assert_null(wr.get_ref(), "the park is freed")


func _finished() -> WeakRef:
	var made: Array = _hill()
	if made.is_empty():
		return weakref(RefCounted.new())
	var p: Park = made[0]
	var id: int = (made[1] as Ride).id
	made.clear()
	var plan: Dictionary = RideLink.plan_ride(p, id, false)
	var n: int = 0
	while bool(plan.get("looking", false)) and n < 5000:
		plan = RideLink.plan_ride(p, id, false)
		n += 1
	RideLink.forget()
	return weakref(p)


func test_a_plan_dropped_at_the_first_a_middle_and_a_late_slice_lets_go() -> void:
	var n: int = _slices()
	assert_true(n >= 6, "the plan takes slices: %d" % n)
	for at: int in [1, int(n / 2.0), int(n * 0.75)]:
		var got: Array = _drop_after(at, "forget")
		var wr: WeakRef = got[0]
		assert_not_null(wr)
		if wr != null:
			assert_null(wr.get_ref(), "the park is freed after a drop at slice %d of %d" % [at, n])
		# A far ceiling: a drop stops the chain, it never runs the plan on.
		assert_true(int(got[1]) < DROP_US, "the drop at slice %d took %d us" % [at, int(got[1])])


func test_a_plan_dropped_by_look_on_after_a_change_lets_go() -> void:
	var n: int = _slices()
	var got: Array = _drop_after(maxi(1, int(n / 2.0)), "moved")
	var wr: WeakRef = got[0]
	assert_not_null(wr)
	if wr != null:
		assert_null(wr.get_ref(), "the park is freed")
	assert_true(int(got[1]) < DROP_US, "the drop took %d us" % int(got[1]))


func test_a_plan_dropped_for_another_ride_lets_go() -> void:
	var n: int = _slices()
	var got: Array = _drop_after(maxi(1, int(n / 2.0)), "other")
	var wr: WeakRef = got[0]
	assert_not_null(wr)
	if wr != null:
		assert_null(wr.get_ref(), "the park is freed")


func test_fifty_dropped_looks_leave_no_objects_behind() -> void:
	var made: Array = _hill()
	if made.is_empty():
		return
	var p: Park = made[0]
	var id: int = (made[1] as Ride).id
	# One round first, so whatever is made once and kept is made.
	RideLink.plan_ride(p, id, false)
	RideLink.plan_ride(p, id, false)
	RideLink.forget()
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for k: int in 50:
		RideLink.plan_ride(p, id, false)
		RideLink.plan_ride(p, id, false)
		RideLink.forget()
	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_true(after - before < 10.0, "objects grew by %d over 50 drops" % int(after - before))
