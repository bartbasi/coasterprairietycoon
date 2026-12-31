# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The placement ghost stands and faces exactly where the park view draws the
## built thing (review M1 and M2). Built through the real simulation.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const RideViewScript = preload("res://src/render/ride_view.gd")
const SceneryViewScript = preload("res://src/render/scenery_view.gd")

## Where the ghost is tapped to.
const SPOT: Vector2i = Vector2i(12, 12)


## A fresh park with one ride def and one stall def, and a rig on it.
func _rig(ride_size: Vector2i) -> Variant:
	var park: Park = Park.new(DefLibrary.new(), 3)
	park.world.setup(32, 32, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	park.finance.cash = 50_000_000
	var def: RideDef = RideDef.new()
	def.id = "box"
	def.name = "Box"
	def.kind = "flat"
	def.footprint = ride_size
	def.clearance = 8
	def.build_cost = 100_000
	def.model = "test_box"
	park.defs.rides["box"] = def
	var stall: StallDef = StallDef.new()
	stall.id = "kiosk"
	stall.name = "Kiosk"
	stall.build_cost = 50_000
	stall.model = "test_kiosk"
	park.defs.stalls["kiosk"] = stall
	return Rig.new(park)


## Same place and same turn, to a millimetre.
func _same(ghost: Transform3D, built: Transform3D, what: String) -> void:
	assert_true(ghost.origin.distance_to(built.origin) < 0.001,
		"%s: ghost at %s, built at %s" % [what, ghost.origin, built.origin])
	for axis: int in 3:
		assert_true(ghost.basis[axis].distance_to(built.basis[axis]) < 0.001,
			"%s: ghost turned %s, built turned %s" % [what, ghost.basis, built.basis])


func _ride_case(size: Vector2i, turns: int) -> void:
	var rig: Variant = _rig(size)
	var host: ToolHost = rig.host
	var park: Park = rig.park
	host.start_place("ride", "box")
	for i: int in turns:
		host.rotate_ghost()
	rig.tap(SPOT)
	var what: String = "%dx%d turned %d" % [size.x, size.y, turns]
	var ghost: Transform3D = rig.view.ghost_model_xf
	assert_eq(rig.view.ghost_model, "test_box", what)
	host.confirm()
	assert_eq(park.rides.ids.size(), 1, what)
	if park.rides.ids.is_empty():
		rig.free_all()
		return
	var ride: Ride = park.rides.ride(park.rides.ids[0])
	assert_eq(ride.rot, turns, what)
	# What the park view draws (ride_view.gd _make_ride).
	var built: Transform3D = Transform3D(Basis(Vector3.UP, SceneryViewScript.rot_yaw(ride.rot)), RideViewScript.ride_center(ride))
	_same(ghost, built, what)
	# And, apart from the view's own math, the ghost sits in the middle of the
	# tiles the ride really covers.
	var middle: Vector2 = Vector2.ZERO
	var tiles: Array[Vector2i] = ride.body_tiles()
	for t: Vector2i in tiles:
		middle += (Vector2(t) + Vector2(0.5, 0.5)) * World.TILE
	middle /= float(tiles.size())
	assert_true(Vector2(ghost.origin.x, ghost.origin.z).distance_to(middle) < 0.001,
		"%s: ghost at %s, ride covers tiles around %s" % [what, ghost.origin, middle])
	rig.free_all()


func test_a_3x3_ride_ghost_matches_the_built_ride_in_all_four_turns() -> void:
	for turns: int in 4:
		_ride_case(Vector2i(3, 3), turns)


func test_a_2x4_ride_ghost_matches_the_built_ride_in_all_four_turns() -> void:
	for turns: int in 4:
		_ride_case(Vector2i(2, 4), turns)


func test_a_6x6_ride_ghost_matches_the_built_ride_in_all_four_turns() -> void:
	for turns: int in 4:
		_ride_case(Vector2i(6, 6), turns)


func test_a_stall_ghost_faces_where_the_built_stall_faces() -> void:
	for turns: int in 4:
		var rig: Variant = _rig(Vector2i(3, 3))
		var host: ToolHost = rig.host
		var park: Park = rig.park
		host.start_place("stall", "kiosk")
		for i: int in turns:
			host.rotate_ghost()
		rig.tap(SPOT)
		var what: String = "stall turned %d" % turns
		var ghost: Transform3D = rig.view.ghost_model_xf
		assert_eq(rig.view.ghost_model, "test_kiosk", what)
		host.confirm()
		assert_eq(park.stalls.ids.size(), 1, what)
		if park.stalls.ids.is_empty():
			rig.free_all()
			continue
		var stall: Stall = park.stalls.stall(park.stalls.ids[0])
		# What the park view draws (ride_view.gd, stalls).
		var c: Vector3 = Vector3(stall.tile.x * World.TILE + 2.0, float(stall.base_z), stall.tile.y * World.TILE + 2.0)
		var built: Transform3D = Transform3D(Basis(Vector3.UP, RideViewScript.facing_yaw(stall.rot)), c)
		_same(ghost, built, what)
		# The model's front is +Z. It must point the way the stall serves.
		var front: Vector3 = ghost.basis * Vector3(0, 0, 1)
		var serves: Vector2i = World.DIRS[stall.rot]
		assert_true(front.distance_to(Vector3(serves.x, 0, serves.y)) < 0.001,
			"%s: counter faces %s, serves toward %s" % [what, front, serves])
		rig.free_all()
