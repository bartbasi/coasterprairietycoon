# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Handymen sweep queue tiles, reached along the line from either end
## (DESIGN 12.1, 12.2).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


## The fixture park with no guests and a queue line that snakes east from
## the main path on row 9, down one tile at x 22 and back west on row 11. Its
## west end on row 11 meets the main path too, so both ends are open. 21 tiles.
func _park_with_queue() -> Park:
	var park: Park = Fixture.make_park()
	park.guests = Fakes.FakeGuests.new()
	var tiles: Array = []
	for x: int in range(13, 23):
		tiles.append([x, 9, 0, -1])
	tiles.append([22, 10, 0, -1])
	for x: int in range(22, 12, -1):
		tiles.append([x, 11, 0, -1])
	var placed: CommandResult = park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved"))
	assert_true(placed.ok, "queue placed: %s" % placed.error)
	return park


func _queue_nodes(park: Park) -> Array[PathNode]:
	var out: Array[PathNode] = []
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_QUEUE:
			out.append(n)
	return out


func _dirt(nodes: Array[PathNode]) -> int:
	var total: int = 0
	for n: PathNode in nodes:
		total += n.litter + n.vomit
	return total


func _hire(park: Park) -> StaffMember:
	var result: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	assert_true(result.ok, "hired: %s" % result.error)
	return park.staff.member(int(result.data.get("id", 0)))


func test_a_handyman_empties_a_long_dirty_queue() -> void:
	var park: Park = _park_with_queue()
	var line: Array[PathNode] = _queue_nodes(park)
	assert_eq(line.size(), 21)
	for n: PathNode in line:
		park.world.add_litter(n.id, PathNode.MAX_LITTER)
	park.world.add_vomit(line[10].id, 2)
	assert_eq(_dirt(line), 21 * PathNode.MAX_LITTER + 2)
	var m: StaffMember = _hire(park)
	var ticks: int = 0
	while _dirt(line) > 0 and ticks < 40000:
		park.tick()
		ticks += 1
	assert_eq(_dirt(line), 0, "every queue tile swept, after %d ticks" % ticks)
	assert_true(m.jobs_done >= 21, "one job per tile at least")
	# With no work left it walks back off the line onto an ordinary path.
	for i: int in 3000:
		park.tick()
		if park.world.paths.node(m.node).kind == PathNode.KIND_PATH and m.seg_t1 <= park.clock.tick:
			break
	assert_eq(park.world.paths.node(m.node).kind, PathNode.KIND_PATH, "off the queue")


func test_the_search_reaches_a_queue_tile_from_its_far_end() -> void:
	# Litter only at the west end of row 11, which is nearer the main path by
	# that end than by the line from row 9. The route goes in from row 11.
	var park: Park = _park_with_queue()
	var target: PathNode = park.world.paths.nodes_at(Vector2i(14, 11))[0]
	park.world.add_litter(target.id, 3)
	var m: StaffMember = _hire(park)
	for i: int in 200:
		park.tick()
		if m.job != "":
			break
	assert_eq(m.job, "sweep")
	assert_eq(m.job_target, target.id)
	var path_steps: int = 0
	for step: int in m.route:
		if park.world.paths.node(step).kind == PathNode.KIND_QUEUE:
			path_steps += 1
	assert_eq(path_steps, 2, "in at (13, 11), then (14, 11): the short way")


func test_the_search_never_uses_a_queue_as_a_short_cut() -> void:
	# Litter on the main path at (12, 11) is reached along the main path, never
	# through the line, even though the line joins both rows.
	var park: Park = _park_with_queue()
	var m: StaffMember = _hire(park)
	var spot: int = Fixture.node_at(park, Vector2i(12, 8))
	park.world.add_litter(spot, 1)
	for i: int in 200:
		park.tick()
		if m.job != "":
			break
	assert_eq(m.job_target, spot)
	for step: int in m.route:
		assert_eq(park.world.paths.node(step).kind, PathNode.KIND_PATH, "no queue tile on the way")


func test_a_queue_line_with_a_ride_at_its_end_is_swept() -> void:
	# The usual shape: one end at the path, the other at a ride's entrance.
	var park: Park = Fixture.make_park()
	park.guests = Fakes.FakeGuests.new()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 14, 3, 0))
	assert_true(placed.ok, "carousel: %s" % placed.error)
	var ride: int = int(placed.data.get("id", 0))
	assert_true(park.execute(RideArea.ride_gate(ride, "entrance", 15, 6, 2)).ok, "entrance")
	var tiles: Array = [[15, 7, 0, -1], [15, 8, 0, -1], [14, 8, 0, -1], [13, 8, 0, -1]]
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok, "queue")
	var line: Array[PathNode] = _queue_nodes(park)
	for n: PathNode in line:
		park.world.add_litter(n.id, PathNode.MAX_LITTER)
	_hire(park)
	for i: int in 8000:
		park.tick()
		if _dirt(line) == 0:
			break
	assert_eq(_dirt(line), 0, "the line to the ride is clean")


func test_a_handyman_without_the_sweep_duty_leaves_the_queue() -> void:
	var park: Park = _park_with_queue()
	var line: Array[PathNode] = _queue_nodes(park)
	park.world.add_litter(line[0].id, 5)
	var m: StaffMember = _hire(park)
	assert_true(park.execute(StaffArea.staff_duty(m.id, "sweep_litter", false)).ok)
	Fixture.run(park, 2000)
	assert_eq(line[0].litter, 5, "not its job")
