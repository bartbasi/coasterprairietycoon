# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride panel names both missing joins, and one plan builds both.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _bare_ride(p: Park) -> int:
	var id: int = int(p.execute(RideArea.ride_place("carousel", 10, 10, 0)).data["id"])
	p.execute(RideArea.ride_gate(id, "entrance", 11, 13, 2))
	p.execute(RideArea.ride_gate(id, "exit", 13, 11, 1))
	return id


func test_both_missing_joins_are_named() -> void:
	var p: Park = Fakes.park()
	var id: int = _bare_ride(p)
	var found: Array[Dictionary] = RideLink.problems(p, p.rides.ride(id))
	assert_eq(found.size(), 2, "the entrance and the exit")
	assert_eq(str(found[0]["problem"]), "entrance_not_connected")
	assert_eq(str(found[1]["problem"]), "exit_not_connected")
	assert_eq(UiText.link_line("exit_not_connected", 0, 1), "Guests can't get out: the exit is not joined to a path.")


func test_one_plan_builds_the_queue_and_the_exit_path() -> void:
	var p: Park = Fakes.park()
	var id: int = _bare_ride(p)
	# A path to join.
	Fakes.lay(p, [Vector2i(11, 20), Vector2i(11, 21)], PathNode.KIND_PATH)
	var made: Dictionary = RideLink.plan(p, id)
	assert_true(bool(made["ok"]), str(made["text"]))
	assert_false((made["queue"] as Array).is_empty(), "a queue")
	assert_false((made["exit"] as Array).is_empty(), "and an exit path")


func test_only_the_exit_missing_names_only_the_exit() -> void:
	var p: Park = Fakes.park()
	var id: int = _bare_ride(p)
	Fakes.lay(p, [Vector2i(11, 14), Vector2i(11, 15)], PathNode.KIND_QUEUE)
	Fakes.lay(p, [Vector2i(11, 16)], PathNode.KIND_PATH)
	var found: Array[Dictionary] = RideLink.problems(p, p.rides.ride(id))
	assert_eq(found.size(), 1)
	assert_eq(str(found[0]["problem"]), "exit_not_connected")


func test_a_transport_station_is_named() -> void:
	assert_eq(UiText.link_line("entrance_not_connected", 1, 2), "Station 2: Guests can't get in: no queue joins the entrance to a path.")
