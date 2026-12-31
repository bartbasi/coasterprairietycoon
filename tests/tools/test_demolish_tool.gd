# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Demolish (UX 5.8).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

var rig: Variant
var host: ToolHost


func before_each() -> void:
	rig = Rig.new()
	host = rig.host
	host.start_demolish()


func after_each() -> void:
	rig.free_all()


func test_tap_marks_and_tap_again_unmarks() -> void:
	rig.view.things[Vector2i(3, 3)] = {"kind": "scenery", "id": 5}
	rig.tap(Vector2i(3, 3))
	assert_eq(host.demolisher.marks.size(), 1)
	assert_eq(host.info()["label"], "Demolish 1, refund $0.50")
	rig.tap(Vector2i(3, 3))
	assert_eq(host.demolisher.marks.size(), 0)


func test_drag_marks_paths_and_scenery_but_not_rides() -> void:
	for x: int in range(2, 6):
		var node: PathNode = rig.park.add_path(Vector2i(x, 4))
		rig.view.things[Vector2i(x, 4)] = {"kind": "path", "id": node.id}
	rig.view.things[Vector2i(6, 4)] = {"kind": "ride", "id": 77}
	rig.drag([Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)])
	assert_eq(host.demolisher.marks.size(), 4)
	host.confirm()
	var cmds: Array[Dictionary] = rig.park.commands_of("path_remove")
	assert_eq(cmds.size(), 1, "one command for all the path tiles")
	assert_eq((cmds[0]["nodes"] as Array).size(), 4)
	assert_true(host.can_undo())


func test_a_marked_ride_asks_with_a_card() -> void:
	var ride: Ride = Ride.new()
	ride.id = 77
	ride.name = "Spinner"
	ride.state = Ride.State.CLOSED
	rig.park.rides.by_id[77] = ride
	rig.view.things[Vector2i(6, 4)] = {"kind": "ride", "id": 77}
	rig.tap(Vector2i(6, 4))
	var info: Dictionary = host.info()
	assert_true(info["card"])
	assert_eq(str(info["text"]), "Demolish Spinner? Refund $0.50.")
	host.confirm()
	assert_eq(rig.park.commands_of("ride_demolish").size(), 1)
	assert_eq(rig.notices[rig.notices.size() - 1], "Demolished Spinner.")
	assert_false(host.info()["can_confirm"])


## A busy ride closes and goes by itself (DESIGN 9.13), and the tool says so.
func test_a_busy_ride_closes_and_goes_by_itself() -> void:
	rig.free_all()
	var p: Park = Fakes.park()
	rig = Rig.new(p)
	host = rig.host
	host.start_demolish()
	var ride: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	assert_true(p.execute(RideArea.ride_open(ride.id)).ok)
	for id: int in fake.make(6):
		p.rides.join_queue(p, ride, id)
	Fakes.run_until(p, func() -> bool: return ride.phase == Ride.Phase.RUNNING, 2000)
	host.demolisher._mark("ride", ride.id, {})
	host.demolisher._update()
	var info: Dictionary = host.info()
	assert_true(info["can_confirm"])
	assert_true(str(info["text"]).begins_with("%s closes now and goes when its riders have left." % ride.name), str(info["text"]))
	host.confirm()
	assert_true(ride.demolish_pending)
	assert_eq(host.demolisher.marks.size(), 0, "nothing left to do for it")
	assert_eq(rig.notices[rig.notices.size() - 1], "%s is closed and goes when its riders have left." % ride.name)


func test_nothing_there_says_so() -> void:
	rig.tap(Vector2i(9, 9))
	assert_eq(rig.notices[rig.notices.size() - 1], "Nothing to demolish there.")


func test_the_gate_path_refusal_reads_plainly() -> void:
	var removed: CommandResult = CommandResult.failure("gate", {"id": 4, "tile": Vector2i(3, 0)})
	assert_eq(ToolText.reason(rig.park, removed), "The park gate has to stay.")
	var blocked: CommandResult = CommandResult.failure("gate", {"tile": Vector2i(3, 0), "blocker": {"kind": World.EL_GATE, "id": 0, "from": 4}})
	assert_eq(ToolText.reason(rig.park, blocked), "The park gate is in the way.")


## Review L4: what was refused stays marked, with the reason; a scenery mark
## whose item is gone drops out instead of blocking confirm.
func test_refused_marks_stay_and_gone_scenery_drops_out() -> void:
	var node: PathNode = rig.park.add_path(Vector2i(3, 3))
	rig.view.things[Vector2i(3, 3)] = {"kind": "path", "id": node.id}
	rig.tap(Vector2i(3, 3))
	rig.park.refused_types.append("path_remove")
	host.confirm()
	assert_eq(host.demolisher.marks.size(), 1, "still marked")
	assert_eq(str(host.info()["text"]), "Blocked by scenery at 4 m.")
	host.cancel()
	rig.view.things[Vector2i(6, 6)] = {"kind": "scenery", "id": 5}
	rig.tap(Vector2i(6, 6))
	assert_eq(host.demolisher.marks.size(), 1)
	host.demolisher.refresh()
	assert_eq(host.demolisher.marks.size(), 0, "no scenery 5 in this world")
