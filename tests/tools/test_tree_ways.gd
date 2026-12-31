# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The map's own trees give way to Connect (DESIGN 5.3): the plan may lead
## through them, says how many it clears, and goes round a lone tree when
## that costs about the same.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var park: Park
var rig: Variant
var host: ToolHost
var ride: Ride


## A path along y = 12 and a 3 by 3 ride at (6, 4) with its entrance at (6, 7)
## and its exit at (8, 7), both facing the path, nothing joined yet.
func before_each() -> void:
	RideLink.forget()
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
	var tree: SceneryDef = SceneryDef.new()
	tree.id = "test_oak"
	tree.name = "Oak"
	tree.model = "tree"
	tree.model_params = {"piece": "tree"}
	tree.clearance = 8
	park.defs.scenery["test_oak"] = tree
	var line: Array = []
	for x: int in range(2, 14):
		line.append([x, 12, 4, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, "main path")
	assert_true(park.execute(RideArea.ride_place("spinner", 6, 4, 0)).ok, "ride")
	ride = park.rides.ride(park.rides.ids[0])
	assert_true(park.execute(RideArea.ride_gate(ride.id, "entrance", 6, 7, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(ride.id, "exit", 8, 7, 2)).ok, "exit")
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()
	RideLink.forget()


func _tree(t: Vector2i) -> int:
	return park.world.add_scenery("test_oak", t, 1, 0, 4, 12, 0, 0, 0, true)


func _trees_left(ids: Array[int]) -> int:
	var n: int = 0
	for id: int in ids:
		if not park.world.scenery_item(id).is_empty():
			n += 1
	return n


func test_a_wall_of_map_trees_gives_way_to_connect_and_undo_brings_it_back() -> void:
	var wall: Array[int] = []
	for x: int in 32:
		wall.append(_tree(Vector2i(x, 10)))
	var plan: Dictionary = host.plan_connect(ride.id)
	assert_true(bool(plan["ok"]), str(plan.get("text", "")))
	var clear: Array = plan.get("clear", [])
	assert_true(clear.size() >= 2, "the queue and the exit each pass the wall: %s" % [clear])
	assert_true(str(plan["note"]).contains("Clears %d trees." % clear.size()), str(plan["note"]))
	assert_eq(host.connect_ride(ride.id), "")
	assert_eq(_trees_left(wall), 32 - clear.size(), "only the trees in the way went")
	assert_eq(RideLink.problem(park, ride), "", "joined")
	host.undo()
	assert_eq(_trees_left(wall), 32, "one Undo plants them again")


func test_a_lone_tree_is_walked_round_when_that_costs_about_the_same() -> void:
	var lone: int = _tree(Vector2i(6, 9))
	var plan: Dictionary = host.plan_connect(ride.id)
	assert_true(bool(plan["ok"]), str(plan.get("text", "")))
	assert_eq((plan.get("clear", []) as Array).size(), 0, "a step round beats clearing it")
	assert_eq(host.connect_ride(ride.id), "")
	assert_false(park.world.scenery_item(lone).is_empty(), "the tree stays")


func test_the_trees_a_plan_clears_are_marked_on_their_tiles() -> void:
	var a: int = _tree(Vector2i(3, 3))
	var b: int = _tree(Vector2i(20, 20))
	var tiles: Array[Vector2i] = ToolHost.tree_tiles(park, [a, b, 999])
	assert_eq(tiles, [Vector2i(3, 3), Vector2i(20, 20)] as Array[Vector2i])


func test_planted_scenery_still_stands_in_the_way() -> void:
	# What the player planted never gives way: a wall of it leaves no way.
	for x: int in 32:
		park.world.add_scenery("test_oak", Vector2i(x, 10), 1, 0, 4, 12, 0, 0, 0, false)
	var plan: Dictionary = host.plan_connect(ride.id)
	assert_false(bool(plan["ok"]), "no way through the player's own trees")
