# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A gate over ground up to 2 m lower stands on a masonry plinth that follows
## the ground; higher it keeps its legs, on its ground it has neither. The
## plinth is built again when the ground under it changes.

const StationStyles = preload("res://src/models/trains/station_styles.gd")

var park: Park
var view: ParkView
var ride: Ride


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 3)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	assert_true(park.execute(RideArea.ride_place("carousel", 18, 18, 0)).ok)
	ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	ride.entrance = Vector2i(18, 17)
	ride.entrance_dir = 0
	ride.exit = Vector2i(-1, -1)


func after_each() -> void:
	view.queue_free()
	view.free()


## Sets the four corners of the entrance tile.
func _ground(nw: int, ne: int, se: int, sw: int) -> void:
	var w: World = park.world
	w.set_corner(18, 17, nw)
	w.set_corner(19, 17, ne)
	w.set_corner(19, 18, se)
	w.set_corner(18, 18, sw)
	view.update_view(0.0, [], 0.016)


## The ride's gates node now (an old one may wait to be freed under the
## same name).
func _gates() -> Node3D:
	var held: Array = view.rides._gates.get(ride.id, [])
	return held[1] as Node3D if held.size() > 1 else null


func _plinth() -> MeshInstance3D:
	var g: Node3D = _gates()
	return g.get_node_or_null("Plinths") as MeshInstance3D if g != null else null


func _has_legs() -> bool:
	for c: Node in _gates().get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi != null and c.name != "Plinths" and not view.rides._gate_meshes.has(mi.mesh):
			return true
	return false


func test_plinth_follows_the_ground_and_is_built_again() -> void:
	var z: int = ride.base_z
	_ground(z, z, z, z)
	assert_null(_plinth(), "on its ground: no plinth")
	assert_false(_has_legs())
	# A slope from 2 m down to level, on the path side.
	_ground(z - 2, z - 2, z, z)
	var p: MeshInstance3D = _plinth()
	assert_not_null(p, "over lower ground: a plinth")
	assert_false(_has_legs(), "no legs under a plinth")
	var box: AABB = p.get_aabb()
	assert_true(box.position.y <= float(z - 2) - 0.2, "its foot goes into the low side")
	assert_true(box.end.y <= float(z) + 0.001, "its top stays under the gate's deck")
	# Flat 1 m lower: a new mesh, its foot higher.
	_ground(z - 1, z - 1, z - 1, z - 1)
	var q: MeshInstance3D = _plinth()
	assert_not_null(q)
	assert_ne(q, p, "the ground changed: built again")
	assert_true(q.get_aabb().position.y > box.position.y, "a shorter plinth")
	assert_true(q.get_aabb().position.y <= float(z - 1) - 0.2, "sunk into the ground, no gap")
	# A new train look: the station style is in the gate key, so the gates
	# are looked at again (the carousel keeps the plain stone).
	ride.train_look = "mine"
	view.update_view(0.0, [], 0.016)
	assert_eq(view.rides._gates[ride.id][2][6], "mine", "the quick key holds the train look")
	assert_eq(view.rides._gates[ride.id][0][0], view.rides._station_style(ride).hash(), "the full key holds the station style")
	# More than 2 m: legs again.
	_ground(z - 4, z - 4, z - 4, z - 4)
	assert_null(_plinth(), "too high for a plinth")
	assert_true(_has_legs(), "legs instead")


func test_each_station_front_has_its_own_masonry() -> void:
	assert_eq(view.rides._station_style(ride), "", "a flat ride: the plain stone")
	var seen: Dictionary[String, bool] = {}
	for s: String in StationStyles.PLINTHS:
		var cols: Array[Color] = StationStyles.plinth_colors(s)
		assert_eq(cols.size(), 4)
		seen[cols[0].to_html()] = true
	assert_eq(seen.size(), StationStyles.PLINTHS.size(), "every front its own face color")
	for s: String in ["cabin", "garage", "boathouse", "country", "hangar", "treehouse", "skilodge", "ironworks", "terminal"]:
		assert_true(StationStyles.PLINTHS.has(s), s)
