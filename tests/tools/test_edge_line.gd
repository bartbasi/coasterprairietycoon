# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A finger drawing walls: shaky straight lines, corners cut short or long,
## slow and fast fingers, going back, and closed loops. Each must give one
## clean row of edges, each beside the one before, with no zigzag, facing
## the right way (UX 5.3 "Walls and fences").


## A finger moving from a to b in steps of step tiles, with a seeded shake of
## up to shake tiles across the way it goes.
func _finger(rng: RandomNumberGenerator, corners: Array[Vector2], step: float, shake: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in range(1, corners.size()):
		var a: Vector2 = corners[i - 1]
		var b: Vector2 = corners[i]
		var n: int = maxi(1, ceili(a.distance_to(b) / step))
		var across: Vector2 = (b - a).normalized().orthogonal()
		for k: int in n + 1:
			if i > 1 and k == 0:
				continue
			out.append(a.lerp(b, float(k) / float(n)) + across * rng.randf_range(-shake, shake))
	return out


func _line(points: Array[Vector2]) -> Array[Vector2i]:
	var line: EdgeLine = EdgeLine.new()
	for f: Vector2 in points:
		line.add(f)
	return line.corners


## The points with steps of a quarter tile between them, as a finger sends.
func _dense(points: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = [points[0]]
	for i: int in range(1, points.size()):
		var n: int = maxi(1, ceili(points[i - 1].distance_to(points[i]) / 0.25))
		for k: int in n:
			out.append(points[i - 1].lerp(points[i], float(k + 1) / float(n)))
	return out


## Every corner beside the one before, and no turn back and forth: the line
## turns at most turns times.
func _clean(corners: Array[Vector2i], turns: int, what: String) -> bool:
	var count: int = 0
	for i: int in range(1, corners.size()):
		var d: Vector2i = corners[i] - corners[i - 1]
		if absi(d.x) + absi(d.y) != 1:
			fail("%s: corners %s and %s are not beside each other" % [what, corners[i - 1], corners[i]])
			return false
		if i >= 2 and d != corners[i - 1] - corners[i - 2]:
			count += 1
	if count > turns:
		fail("%s: %d turns, at most %d: %s" % [what, count, turns, corners])
		return false
	return true


func test_shaky_straight_lines_stay_on_one_row() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var tried: int = 0
	for dir: int in 4:
		var d: Vector2 = Vector2(World.DIRS[dir])
		# Shake: each point up to this far off the line, either way, on its
		# own; 0.5 swings a whole tile from one point to the next.
		for shake: float in [0.0, 0.2, 0.4, 0.5]:
			for step: float in [0.1, 0.5, 1.5, 3.0]:
				for start: Vector2 in [Vector2(10, 10), Vector2(10.3, 10.4), Vector2(10.5, 9.6)]:
					var points: Array[Vector2] = _finger(rng, [start, start + d * 6.0] as Array[Vector2], step, shake)
					var corners: Array[Vector2i] = _line(points)
					var what: String = "dir %d shake %.1f step %.1f from %s" % [dir, shake, step, start]
					tried += 1
					if not _clean(corners, 0, what):
						return
					var edges: Array[Vector3i] = EdgeLine.edges(corners, false)
					# One piece for every tile the finger went along: 6 or 7.
					assert_true(edges.size() >= 6 and edges.size() <= 7, "%s: %d edges" % [what, edges.size()])
	assert_true(tried > 100)


func test_a_corner_turns_once_cut_short_or_long() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for dir: int in 4:
		var d: Vector2 = Vector2(World.DIRS[dir])
		var turn: Vector2 = Vector2(World.DIRS[(dir + 1) % 4])
		for cut: float in [-0.4, 0.0, 0.4]:
			for shake: float in [0.0, 0.3]:
				for step: float in [0.2, 1.0]:
					var a: Vector2 = Vector2(20, 20)
					var c: Vector2 = a + d * 5.0 + turn * cut
					var b: Vector2 = a + d * 5.0 + turn * 5.0
					var corners: Array[Vector2i] = _line(_finger(rng, [a, c, b] as Array[Vector2], step, shake))
					var what: String = "dir %d cut %.1f shake %.1f step %.1f" % [dir, cut, shake, step]
					if not _clean(corners, 1, what):
						return
					assert_eq(corners[corners.size() - 1], Vector2i(b.round()), what)


func test_a_drag_over_tile_middles_gives_one_piece_a_tile() -> void:
	var corners: Array[Vector2i] = _line([Vector2(4.5, 12.5), Vector2(6.5, 12.5), Vector2(8.5, 12.5)] as Array[Vector2])
	assert_eq(EdgeLine.edges(corners, false).size(), 5, "tiles 4 to 8: %s" % [corners])


func test_going_back_takes_the_end_off() -> void:
	var corners: Array[Vector2i] = _line([Vector2(0, 0), Vector2(6, 0), Vector2(3, 0)] as Array[Vector2])
	assert_eq(corners, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)] as Array[Vector2i])


func test_a_closed_loop_keeps_every_edge_once_and_faces_out() -> void:
	var points: Array[Vector2] = [Vector2(5, 5), Vector2(9, 5), Vector2(9, 8), Vector2(5, 8), Vector2(5, 5), Vector2(6, 5)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var corners: Array[Vector2i] = _line(_finger(rng, points, 0.3, 0.2))
	assert_true(_clean(corners, 5, "loop"))
	var edges: Array[Vector3i] = EdgeLine.edges(corners, false)
	assert_eq(edges.size(), 14, "4 + 3 + 4 + 3 edges, the first one not twice: %s" % [edges])
	for e: Vector3i in edges:
		assert_false(e.x >= 5 and e.x <= 8 and e.y >= 5 and e.y <= 7, "a house shows its front to the park: %s" % e)
	for e: Vector3i in EdgeLine.edges(corners, true):
		assert_true(e.x >= 5 and e.x <= 8 and e.y >= 5 and e.y <= 7, "turned, faces in: %s" % e)


func test_a_bend_faces_out_and_a_straight_row_faces_the_viewer() -> void:
	# An L: down the west side, then along the south. Out is west and south.
	var corners: Array[Vector2i] = _line(_dense([Vector2(2, 2), Vector2(2, 6), Vector2(6, 6)] as Array[Vector2]))
	assert_eq(corners[0].x, 2, str(corners))
	for e: Vector3i in EdgeLine.edges(corners, false):
		assert_true(e.x <= 1 or e.y >= 6, "out of the L: %s" % e)
	var row: Array[Vector2i] = _line(_dense([Vector2(2, 3.3), Vector2(7, 3.2)] as Array[Vector2]))
	for e: Vector3i in EdgeLine.edges(row, false, Vector2(0.5, 1.0)):
		assert_eq(e, Vector3i(e.x, 3, 0), "the viewer is south: the south tiles own the fronts")
	for e: Vector3i in EdgeLine.edges(row, false, Vector2(0.5, -1.0)):
		assert_eq(e, Vector3i(e.x, 2, 2), "the viewer is north")
	for e: Vector3i in EdgeLine.edges(row, false, Vector2(0.5, 1.0), [], -1):
		assert_eq(e.y, 2, "a standing wall on the line faces north: the row joins it so")
	# A row added to a standing wall that goes north from its start bends
	# with it: out of the bend is south and west.
	var added: Array[Vector2i] = _line(_dense([Vector2(10, 10), Vector2(14, 10)] as Array[Vector2]))
	for e: Vector3i in EdgeLine.edges(added, false, Vector2(0.5, -1.0), [Vector2i(10, 9)]):
		assert_eq(e, Vector3i(e.x, 10, 0), "out of the bend the standing wall makes: %s" % e)


func test_a_tap_picks_the_nearest_side_of_the_tile() -> void:
	assert_eq(EdgeLine.tap_edge(Vector2(4.5, 7.1), false), Vector3i(4, 7, 0))
	assert_eq(EdgeLine.tap_edge(Vector2(4.9, 7.5), false), Vector3i(4, 7, 1))
	assert_eq(EdgeLine.tap_edge(Vector2(4.5, 7.95), false), Vector3i(4, 7, 2))
	assert_eq(EdgeLine.tap_edge(Vector2(4.05, 7.5), false), Vector3i(4, 7, 3))
	assert_eq(EdgeLine.tap_edge(Vector2(4.5, 7.1), true), Vector3i(4, 6, 2), "turned: the same edge from the tile across")


func test_a_one_tile_drag_gives_one_piece_when_the_finger_lifts() -> void:
	var line: EdgeLine = EdgeLine.new()
	line.add(Vector2(3.0, 4.0))
	line.add(Vector2(3.6, 4.1))
	line.add(Vector2(4.0, 4.0))
	assert_eq(line.corners.size(), 1, "the way is not picked yet")
	line.finish(Vector2(4.0, 4.0))
	assert_eq(EdgeLine.edges(line.corners, false).size(), 1)
