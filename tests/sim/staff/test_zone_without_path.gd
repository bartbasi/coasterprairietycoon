# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A member whose patrol zone has no path it can walk walks to the path piece
## nearest to the zone and stays by it (QA 2026-12-23 finding 8).
##
## The fixture map: the main path runs along x = 12 from the gate at y = 20 up
## to y = 8, and a cross path along y = 14 from x = 4 to x = 20.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _hire(park: Park, kind: String) -> StaffMember:
	var result: CommandResult = park.execute(StaffArea.staff_hire(kind))
	assert_true(result.ok, "hired: %s" % result.error)
	return park.staff.member(int(result.data.get("id", 0))) if result.ok else null


func _tile(park: Park, m: StaffMember) -> Vector2i:
	return park.world.paths.node(m.node).tile


func test_a_zone_with_no_path_sends_the_member_to_the_nearest_piece() -> void:
	var park: Park = Fixture.make_park()
	park.staff.vandalism = true
	var guard: StaffMember = _hire(park, "security")
	if guard == null:
		return
	# Cell (0, 0) is tiles 0 to 3 across and down: no path. The nearest piece
	# is the top of the main path, (12, 8).
	assert_true(park.execute(StaffArea.staff_zone(guard.id, [[0, 0]])).ok)
	var post: Vector2i = Vector2i(12, 8)
	var arrived: int = -1
	var farthest: int = 0
	for i: int in 8000:
		park.tick()
		var at: Vector2i = _tile(park, guard)
		if arrived < 0 and at == post:
			arrived = i
		elif arrived >= 0:
			farthest = maxi(farthest, maxi(absi(at.x - post.x), absi(at.y - post.y)))
	assert_true(arrived >= 0, "got to the piece nearest the zone")
	assert_true(farthest <= 3, "stays by it, went %d tiles away" % farthest)


func test_a_lone_zone_piece_does_not_hold_the_member_for_good() -> void:
	var park: Park = Fixture.make_park()
	var m: StaffMember = _hire(park, "mechanic")
	if m == null:
		return
	# Cell (2, 2) is tiles 8 to 11 across, 8 to 11 down, with no path. A lone
	# piece at (11, 8), joined to the top of the main path, is the only zone
	# piece, and it leads nowhere in the zone.
	var lone: PathNode = park.world.add_path(Vector2i(11, 8), 0, -1, PathNode.KIND_PATH, "paved")
	park.world.link_paths(PackedInt32Array([lone.id, Fixture.node_at(park, Vector2i(12, 8))]))
	assert_true(park.execute(StaffArea.staff_zone(m.id, [[2, 2]])).ok)
	var visits: int = 0
	var was_there: bool = false
	var still: int = 0
	var longest_still: int = 0
	var last: int = m.node
	for i: int in 8000:
		park.tick()
		var there: bool = m.node == lone.id
		if there and not was_there:
			visits += 1
		was_there = there
		if m.node == last:
			still += 1
			longest_still = maxi(longest_still, still)
		else:
			still = 0
			last = m.node
	assert_true(visits >= 2, "comes back to its zone piece again and again (%d)" % visits)
	assert_true(longest_still < 20 * 20, "never stands still for long (%d ticks)" % longest_still)
