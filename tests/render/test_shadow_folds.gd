# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Small moving parts share the shadow of what carries them when they are
## small on screen (RideView FOLD_REACH), and a ride's gates cast one shadow.

const RideViewScript = preload("res://src/render/ride_view.gd")

var park: Park
var view: ParkView


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _park() -> void:
	park = Park.new(DefLoader.new().load_all(), 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	park.finance.cash = 100000000


func _show() -> void:
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


func _frame() -> void:
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


## A frame, then the widest fold again (each frame the view picks the fold
## for the camera's zoom).
func _small_frame() -> void:
	_frame()
	view.rides.set_shadow_scale(RideViewScript.FOLD_PX / RideViewScript.FOLD_REACH[RideViewScript.FOLD_REACH.size() - 1])


func _wait_for_merges() -> void:
	var t0: int = Time.get_ticks_msec()
	while view.rides.call("merges_pending") > 0 and Time.get_ticks_msec() - t0 < 20000:
		OS.delay_msec(5)
		_frame()
	assert_eq(view.rides.call("merges_pending"), 0, "merges done")


## [visible shadow casters (rough copies, or meshes that cast), folded parts]
## of a drawn ride.
func _casters(node: Node3D) -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = found as MeshInstance3D
		if not _shown(mi, node) or mi.mesh == null:
			continue
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			out.x += 1
	return out


## n and every node above it up to top are visible (the test's view need not
## be in a tree, where is_visible_in_tree() cannot tell).
func _shown(n: Node, top: Node) -> bool:
	while n != null and n != top.get_parent():
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


func test_round_and_off_axis_parts() -> void:
	var ring: PackedVector3Array = PackedVector3Array()
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0
		ring.append(Vector3(cos(a), 0.2, sin(a)) * 1.5)
	assert_true(RideViewScript._spin_wobble(Vector3.UP, ring) < 0.1, "a ring turning on its axis looks the same")
	var off: PackedVector3Array = PackedVector3Array([Vector3(2, 0.2, 0), Vector3(2.5, 0.2, 0), Vector3(2.2, 0.2, 0.3)])
	assert_true(RideViewScript._spin_wobble(Vector3.UP, off) > 2.0, "a part off the axis sweeps round")
	assert_near(RideViewScript.reach_of({"anim": "bob", "amount": 0.3}, ring), 0.3, 0.0001, "a bob moves by its amount")
	assert_near(RideViewScript.reach_of({}, ring), 0.0, 0.0001, "a part that does not move")
	assert_eq(RideViewScript.reach_of({"anim": "bob", "boat": 0}, ring), INF, "a boat's hull roams")
	assert_eq(RideViewScript.reach_of({"anim": "loop"}, ring), INF, "a loop goes far")


func test_carousel_horses_fold_into_the_platform() -> void:
	var m: ModelResult = ModelRegistry.build("carousel", {}, ModelStyle.new())
	var near: Array = RideViewScript._merge(m, false)
	var folds: Array = near[3]
	assert_eq(folds.size(), RideViewScript.FOLD_REACH.size() - 1, "one entry per fold past 0")
	var widest: Array = folds[folds.size() - 1]
	assert_not_null(widest, "something folds at the widest fold")
	var folded: PackedByteArray = widest[2]
	var count: int = 0
	for i: int in folded.size():
		if folded[i] == 1:
			count += 1
			assert_true(str(m.parts[i].get("anim", "")) != "", "only moving parts fold")
			assert_true(near[1][i] != null, "and only parts drawn on their own")
	assert_true(count >= 8, "the horses fold: %d" % count)


func test_a_ride_casts_fewer_shadows_when_small_and_all_when_close() -> void:
	_park()
	assert_true(park.execute(RideArea.ride_place("carousel", 10, 10, 0)).ok, "placed")
	_show()
	_wait_for_merges()
	var node: Node3D = view.rides.get_node("Ride_%d" % park.rides.ids[0]) as Node3D
	view.rides.set_shadow_scale(INF)
	assert_eq(view.rides.shadow_fold(), 0, "close up nothing folds")
	var close: int = _casters(node).x
	view.rides.set_shadow_scale(RideViewScript.FOLD_PX / RideViewScript.FOLD_REACH[RideViewScript.FOLD_REACH.size() - 1])
	assert_eq(view.rides.shadow_fold(), RideViewScript.FOLD_REACH.size() - 1, "small on screen: the widest fold")
	var small: int = _casters(node).x
	assert_true(small < close, "fewer shadow casters: %d < %d" % [small, close])
	# Every part still casts somewhere: a folded part's mesh casts none and
	# has no rough copy of its own showing.
	for found: Node in node.find_children("Shadow", "MeshInstance3D", true, false):
		var proxy: MeshInstance3D = found as MeshInstance3D
		if _shown(proxy, node):
			assert_eq((proxy.get_parent() as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a caster's mesh casts none")
	view.rides.set_shadow_scale(INF)
	assert_eq(_casters(node).x, close, "back close: every part casts again")


func test_folds_hold_through_a_breakdown_a_new_color_and_a_rebuild() -> void:
	_park()
	assert_true(park.execute(RideArea.ride_place("carousel", 10, 10, 0)).ok, "placed")
	var id: int = park.rides.ids[0]
	_show()
	_wait_for_merges()
	view.rides.set_shadow_scale(RideViewScript.FOLD_PX / RideViewScript.FOLD_REACH[RideViewScript.FOLD_REACH.size() - 1])
	var node: Node3D = view.rides.get_node("Ride_%d" % id) as Node3D
	var small: int = _casters(node).x
	var ride: Ride = park.rides.ride(id)
	ride.state = Ride.State.BROKEN
	_small_frame()
	# The smoke over it (four puffs) casts its own; the sign is drawn by
	# BrokenSigns and casts none.
	assert_eq(_casters(node).x, small + 4, "broken down: the same casters, and the smoke's")
	ride.state = Ride.State.OPEN
	ride.paint = PackedInt32Array([3, 5, 7, 1])
	_small_frame()
	assert_eq(_casters(node).x, small, "a new color: the same casters")
	ride.state = Ride.State.CLOSED
	assert_true(park.execute(RideArea.ride_demolish(id)).ok, "demolished")
	for k: int in 200:
		if park.rides.ride(id) == null:
			break
		park.tick()
	assert_null(park.rides.ride(id), "the ride is gone")
	_frame()
	var old: Node = view.rides.get_node_or_null("Ride_%d" % id)
	assert_true(old == null or old.is_queued_for_deletion(), "gone with its shadows")
	assert_true(park.execute(RideArea.ride_place("carousel", 10, 10, 0)).ok, "placed again")
	_frame()
	_wait_for_merges()
	_small_frame()
	var again: Node3D = view.rides.get_node("Ride_%d" % park.rides.ids[0]) as Node3D
	assert_eq(_casters(again).x, small, "a new one folds the same")
	var proxies: int = 0
	for found: Node in view.rides.find_children("Shadow", "MeshInstance3D", true, false):
		if not again.is_ancestor_of(found) and not _going(found) and not str(found.get_parent().get_parent().name).begins_with("Gates_"):
			proxies += 1
	assert_eq(proxies, 0, "no caster left behind")


## True when n or a node above it is to be freed at the end of the frame.
func _going(n: Node) -> bool:
	while n != null:
		if n.is_queued_for_deletion():
			return true
		n = n.get_parent()
	return false


func test_a_rides_gates_cast_one_shadow() -> void:
	_park()
	var r: CommandResult = park.execute(RideArea.ride_place("carousel", 18, 18, 0))
	assert_true(r.ok)
	var ride: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	ride.entrance = Vector2i(18, 17)
	ride.entrance_dir = 0
	ride.exit = Vector2i(19, 17)
	ride.exit_dir = 0
	_show()
	var gates: Node3D = view.rides.get_node("Gates_%d" % ride.id) as Node3D
	assert_eq(gates.get_child_count(), 2, "the two gates")
	var casters: int = 0
	for found: Node in gates.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = found as MeshInstance3D
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			casters += 1
		else:
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a gate casts through the shared caster")
	assert_eq(casters, 1, "one shadow for both gates")
	var box: AABB = AABB()
	for found: Node in gates.find_children("Shadow", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = found as MeshInstance3D
		box = mi.global_transform * mi.mesh.get_aabb()
	assert_true(box.grow(0.5).has_point(Vector3(18 * World.TILE + 2.0, box.get_center().y, 17 * World.TILE + 2.0)), "over the entrance")
	assert_true(box.grow(0.5).has_point(Vector3(19 * World.TILE + 2.0, box.get_center().y, 17 * World.TILE + 2.0)), "and the exit")
	# Moving a gate makes the shadow again, where the gate is now.
	ride.exit = Vector2i(17, 17)
	_frame()
	gates = view.rides._gates[ride.id][1]
	for found: Node in gates.find_children("Shadow", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = found as MeshInstance3D
		box = mi.global_transform * mi.mesh.get_aabb()
	assert_true(box.grow(0.5).has_point(Vector3(17 * World.TILE + 2.0, box.get_center().y, 17 * World.TILE + 2.0)), "the moved exit's shadow moved")
