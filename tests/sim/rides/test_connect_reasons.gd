# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## When one tap finds no way to join a ride, the words name the most
## frequent reason among the tiles beside it (RideLink._no_way_text).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

const SIZE: int = 64
const BASE: int = 4

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fixture.library()
	return _lib


## A flat park with the gate and a short path at the bottom, and a carousel
## at (x, y). Returns [park, ride].
func _park(x: int, y: int, owned: Rect2i) -> Array:
	var p: Park = Park.new(_defs(), 7)
	var w: World = p.world
	w.setup(SIZE, SIZE, BASE)
	w.set_owned_rect(owned, true)
	p.finance.add(p, "L01", 5000000)
	var gx: int = SIZE / 2
	var order: PackedInt32Array = PackedInt32Array()
	var gate: PathNode = w.add_path(Vector2i(gx, SIZE - 1), BASE, -1, PathNode.KIND_PATH, "paved")
	w.gate_node = gate.id
	w.gate_tile = gate.tile
	w.gate_dir = 2
	order.append(gate.id)
	for py: int in range(SIZE - 2, SIZE - 5, -1):
		order.append(w.add_path(Vector2i(gx, py), BASE, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(order)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", x, y, 0))
	assert_true(placed.ok, "the carousel stands: %s" % placed.error)
	return [p, p.rides.ride(int(placed.data.get("id", 0)))]


func test_steep_ground_beside_the_ride_says_level_it() -> void:
	var made: Array = _park(30, 50, Rect2i(0, 0, SIZE, SIZE))
	var p: Park = made[0]
	var ride: Ride = made[1]
	# Every corner round the ride goes up one step, so the tiles beside it
	# slope, all but one on the west side. That one is free, but its step
	# lies on land the park does not own, so it has no way out either.
	var lo: Vector2i = Vector2i(SIZE, SIZE)
	var hi: Vector2i = Vector2i(-1, -1)
	for b: Vector2i in ride.body_tiles():
		lo = Vector2i(mini(lo.x, b.x), mini(lo.y, b.y))
		hi = Vector2i(maxi(hi.x, b.x), maxi(hi.y, b.y))
	var flat: Vector2i = Vector2i(lo.x - 1, lo.y)
	for cy: int in range(lo.y - 3, hi.y + 5):
		for cx: int in range(lo.x - 3, hi.x + 5):
			if cx >= lo.x and cx <= hi.x + 1 and cy >= lo.y and cy <= hi.y + 1:
				continue
			if cx == flat.x and (cy == flat.y or cy == flat.y + 1):
				continue
			p.world.set_corner(cx, cy, BASE + 1)
	p.world.set_owned_rect(Rect2i(flat.x - 1, flat.y, 1, 1), false)
	assert_true(p.check(RideArea.ride_gate(ride.id, "entrance", flat.x, flat.y, 3)).ok, "the flat spot takes a gate")
	var plan: Dictionary = RideLink.plan(p, ride.id)
	assert_false(bool(plan.get("ok", true)), "no way out on the ground as it is")
	assert_eq(str(plan.get("text", "")), "The ground beside %s is too steep for an entrance. Level it with Land first." % ride.name)
	# The whole ride's plan changes the ground by a gate first (GateGround).
	_joined_with_land(p, ride)


func test_land_that_joins_no_path_says_so_not_too_far() -> void:
	# The path at the bottom is further off than the first try lays
	# (RideLink.MAX_WAY), and only the land round the ride is owned: no way of
	# any length leaves it, so the words say that, not that it is too far.
	var made: Array = _park(30, 4, Rect2i(24, 0, 16, 14))
	var p: Park = made[0]
	var ride: Ride = made[1]
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_false(bool(plan.get("ok", true)), "no way out")
	assert_eq(str(plan.get("text", "")), "The park's own land doesn't join %s to a path that leads to the park gate. Move it, or buy the land between them." % ride.name)


func test_a_path_far_away_on_the_park_land_gets_laid() -> void:
	# The same ride with all the land owned: the long try lays the way.
	var made: Array = _park(30, 4, Rect2i(0, 0, SIZE, SIZE))
	var p: Park = made[0]
	var ride: Ride = made[1]
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_true(bool(plan.get("ok", false)), str(plan.get("text", "")))


func test_a_path_twenty_tiles_away_gets_laid() -> void:
	# Further than the old 15, nearer than MAX_WAY: one tap lays the way.
	var made: Array = _park(30, 36, Rect2i(0, 0, SIZE, SIZE))
	var p: Park = made[0]
	var ride: Ride = made[1]
	var plan: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_true(bool(plan.get("ok", false)), str(plan.get("text", "")))


func test_no_free_spot_on_steep_ground_says_level_it() -> void:
	# The station sits on a block raised 3 m over steep sides, more than a
	# plinth stands (DESIGN 9.1), so no spot is free at all.
	var made: Array = _park(30, 30, Rect2i(0, 0, SIZE, SIZE))
	var p: Park = made[0]
	var ride: Ride = made[1]
	var lo: Vector2i = Vector2i(SIZE, SIZE)
	var hi: Vector2i = Vector2i(-1, -1)
	for b: Vector2i in ride.body_tiles():
		lo = Vector2i(mini(lo.x, b.x), mini(lo.y, b.y))
		hi = Vector2i(maxi(hi.x, b.x), maxi(hi.y, b.y))
	for cy: int in range(lo.y - 1, hi.y + 3):
		for cx: int in range(lo.x - 1, hi.x + 3):
			var inner: bool = cx >= lo.x and cx <= hi.x + 1 and cy >= lo.y and cy <= hi.y + 1
			if not inner:
				p.world.set_corner(cx, cy, BASE - 3)
	var text: String = str(RideLink.plan(p, ride.id).get("text", ""))
	assert_true(text.begins_with("The ground beside %s is too steep" % ride.name), text)
	_joined_with_land(p, ride)


## The whole ride's plan joins it with a land change first, and runs.
func _joined_with_land(p: Park, ride: Ride) -> void:
	var whole: Dictionary = RideLink.plan_ride(p, ride.id)
	assert_true(bool(whole["ok"]), str(whole.get("text", "")))
	if not bool(whole["ok"]):
		return
	assert_eq(str((whole["commands"][0] as Dictionary)["type"]), "land_shape")
	var cash: int = p.finance.cash
	for c: Dictionary in whole["commands"]:
		var r: CommandResult = p.execute(c)
		assert_true(r.ok, "%s: %s" % [c["type"], r.error])
	assert_eq(cash - p.finance.cash, int(whole["cost"]), "the price shown")
	assert_eq(RideLink.problem(p, ride), "")
