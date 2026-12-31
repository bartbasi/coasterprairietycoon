# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## An entrance never opens onto another ride's line (DESIGN 5.7, review
## 2026-12-23 second, L1).

var park: Park
var a: Ride
var c: Ride


## A path along y = 12. Ride A at (6, 4) with its entrance at (6, 7), ride C
## at (11, 4) with its entrance at (12, 7) and a queue down to the path,
## and an exit path beside it.
func before_each() -> void:
	park = Park.new(DefLibrary.new(), 3)
	park.world.setup(32, 32, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	park.finance.cash = 5_000_000
	var def: RideDef = RideDef.new()
	def.id = "spinner"
	def.name = "Spinner"
	def.kind = "flat"
	def.footprint = Vector2i(3, 3)
	def.clearance = 8
	def.build_cost = 300_000
	park.defs.rides["spinner"] = def
	var line: Array = []
	for x: int in range(2, 16):
		line.append([x, 12, 4, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, "main path")
	assert_true(park.execute(RideArea.ride_place("spinner", 6, 4, 0)).ok, "ride A")
	assert_true(park.execute(RideArea.ride_place("spinner", 11, 4, 0)).ok, "ride C")
	a = park.rides.ride(park.rides.ids[0])
	c = park.rides.ride(park.rides.ids[1])
	a.name = "Ride A"
	c.name = "Ride C"
	assert_true(park.execute(RideArea.ride_gate(a.id, "entrance", 6, 7, 2)).ok, "A entrance")
	assert_true(park.execute(RideArea.ride_gate(a.id, "exit", 8, 7, 2)).ok, "A exit")
	assert_true(park.execute(RideArea.ride_gate(c.id, "entrance", 12, 7, 2)).ok, "C entrance")
	assert_true(park.execute(RideArea.ride_gate(c.id, "exit", 13, 7, 2)).ok, "C exit")
	var queue: Array = []
	for y: int in range(8, 12):
		queue.append([12, y, 4, -1])
	assert_true(park.execute(WorldArea.path_place(queue, PathNode.KIND_QUEUE, "paved")).ok, "C queue")
	var out: Array = []
	for y: int in range(8, 12):
		out.append([13, y, 4, -1])
	assert_true(park.execute(WorldArea.path_place(out, PathNode.KIND_PATH, "paved")).ok, "C exit path")
	assert_eq(RideLink.problem(park, c), "", "C starts connected")


func _node_at(tile: Vector2i) -> int:
	for n: PathNode in park.world.paths.nodes_at(tile):
		return n.id
	return 0


func test_an_entrance_put_back_onto_another_rides_line_is_refused() -> void:
	assert_true(park.execute(RideArea.ride_gate_remove(c.id, "entrance")).ok, "C entrance removed")
	var tiles: Array = [[6, 8, 4, -1], [6, 9, 4, -1], [6, 10, 4, -1], [7, 10, 4, -1], [7, 11, 4, -1]]
	for x: int in range(8, 13):
		tiles.append([x, 11, 4, -1])
	tiles.append_array([[12, 10, 4, -1], [12, 9, 4, -1], [12, 8, 4, -1]])
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok, "A queue over C's old line")
	var a_line: PackedInt32Array = park.rides.find_links(park, a)["queue"]
	assert_true(a_line.has(_node_at(Vector2i(12, 8))), "A's line now ends in front of C's old door")
	var version: int = park.world.paths.version
	var r: CommandResult = park.execute(RideArea.ride_gate(c.id, "entrance", 12, 7, 2))
	assert_false(r.ok, "the entrance is refused")
	assert_eq(r.error, "other_queue")
	assert_eq(str(r.data.get("name", "")), "Ride A")
	assert_true(c.entrance.x < 0, "C has no entrance")
	assert_eq(park.world.paths.version, version)
	# Somewhere clear of A's line it may go back.
	assert_true(park.execute(RideArea.ride_gate(c.id, "entrance", 11, 7, 2)).ok, "elsewhere is fine")


func test_its_own_line_is_fine_and_a_gate_move_undoes_and_redoes() -> void:
	# Move C's entrance off its line and back onto it, then undo and redo.
	var away: CommandResult = park.execute(RideArea.ride_gate(c.id, "entrance", 11, 7, 2))
	assert_true(away.ok, "moved away")
	assert_false(away.inverse.is_empty())
	for command: Dictionary in away.inverse:
		assert_true(park.execute(command).ok, "undo of the move")
	assert_eq(c.entrance, Vector2i(12, 7))
	assert_eq(RideLink.problem(park, c), "", "connected again after undo")
	assert_true(park.execute(RideArea.ride_gate(c.id, "entrance", 11, 7, 2)).ok, "redo")
	assert_eq(c.entrance, Vector2i(11, 7))
	assert_true(park.execute(RideArea.ride_gate(c.id, "entrance", 12, 7, 2)).ok, "back onto its own free line")


func test_an_exit_is_not_held_by_the_line_rule() -> void:
	# Exits never join a line, so the rule is for entrances only.
	assert_true(park.execute(RideArea.ride_gate_remove(c.id, "entrance")).ok)
	assert_true(park.execute(RideArea.ride_gate(c.id, "exit", 12, 7, 2)).ok, "C's exit may face its old queue")
