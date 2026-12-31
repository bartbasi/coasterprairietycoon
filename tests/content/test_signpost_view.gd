# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A signpost beside a path points its arrows at the nearest open rides
## (FEATURES F24). A nearer ride that opens turns the arrow and makes one
## path chunk again; a closed ride is passed over; nothing changes, nothing
## is made again.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const PathViewScript: GDScript = preload("res://src/render/path_view.gd")
const ModelCacheScript: GDScript = preload("res://src/render/model_cache.gd")
## A piece of the cross path on the guest fixture's map.
const SIGN_AT: Vector2i = Vector2i(8, 14)


func _ride(park: Park, x: int, y: int, entrance: Vector2i, open: bool) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", x, y, 0))
	assert_true(placed.ok, placed.error)
	var ride: Ride = park.rides.ride(int(placed.data.get("id", 0)))
	ride.entrance = entrance
	ride.state = Ride.State.OPEN if open else Ride.State.CLOSED
	return ride


func _first(pv: Node3D) -> int:
	var list: Array = (pv.get("_signs") as Dictionary).get(SIGN_AT, [])
	return int((list[0] as Dictionary)["ride"]) if not list.is_empty() else -1


func test_the_arrows_follow_the_nearest_open_rides() -> void:
	var park: Park = Fixture.make_park()
	var node: int = Fixture.node_at(park, SIGN_AT)
	assert_true(park.execute(WorldArea.item_place(node, 0, "signpost")).ok)
	# Distances from the sign: far 136, mid 52, near 8 (squared tiles).
	var far: Ride = _ride(park, 1, 1, Vector2i(2, 4), true)
	var mid: Ride = _ride(park, 16, 4, Vector2i(14, 10), false)
	var near: Ride = _ride(park, 16, 16, Vector2i(10, 16), false)
	var st: ModelStyle = ModelStyle.new()
	var pv: Node3D = PathViewScript.new(st)
	pv.set("threaded", false)
	pv.call("setup", park, st, ModelCacheScript.new(st))
	# Only the far ride is open: the closed ones are passed over, and the
	# arrow still points at the open one behind them.
	assert_eq(_first(pv), far.id, "the one open ride")
	assert_eq(((pv.get("_signs") as Dictionary)[SIGN_AT] as Array).size(), 1)
	var angles0: Array = PathViewScript.call("_sign_sig", (pv.get("_signs") as Dictionary)[SIGN_AT])
	# Nothing changed: nothing is made again.
	pv.call("_check_signs")
	assert_eq(int(pv.get("sign_chunks_rebuilt")), 0, "nothing changed")
	# A nearer ride opens: the arrow turns and one chunk is made again.
	mid.state = Ride.State.OPEN
	pv.call("_check_signs")
	assert_eq(_first(pv), mid.id, "the nearer open ride first")
	assert_eq(int(pv.get("sign_chunks_rebuilt")), 1, "one chunk")
	var angles1: Array = PathViewScript.call("_sign_sig", (pv.get("_signs") as Dictionary)[SIGN_AT])
	assert_ne(angles0[0], angles1[0], "the arrow turned")
	# The nearest ride is still closed: nothing changes.
	pv.call("_check_signs")
	assert_eq(int(pv.get("sign_chunks_rebuilt")), 1, "a closed ride changes nothing")
	# It opens: it comes first, one more chunk.
	near.state = Ride.State.OPEN
	pv.call("_check_signs")
	assert_eq(_first(pv), near.id)
	assert_eq(int(pv.get("sign_chunks_rebuilt")), 2)
	pv.free()


## A poster on a wall is drawn as its own item type with the "face" cut kind (3),
## which the wall shader shrinks to nothing when its wall is cut away, and a wall
## keeps kind 1. Both carry custom data.
func test_face_pieces_have_their_own_cut_kind() -> void:
	var park: Park = Park.new(DefLoader.new().load_all(), 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	park.finance.cash = 10000000
	assert_true(park.execute(WorldArea.scenery_place_edge("wall_brick", 10, 10, 0)).ok)
	var placed: CommandResult = park.execute(WorldArea.scenery_place_face("poster_fair", 10, 10, 0, 0, 0))
	assert_true(placed.ok, placed.error)
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.scenery.cull = false
	view.scenery.call("_gather", true)
	var kinds: Array[int] = []
	var groups: Dictionary = view.scenery.get("_groups")
	for key: String in groups:
		if key.ends_with("|edge"):
			kinds.append(int(groups[key].get("cut")))
	kinds.sort()
	assert_eq(kinds, [1, 3], "the wall and the poster")
	view.queue_free()
	view.free()
