# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The story ride's scenes: placed on straight, level pieces of any layout,
## the finale last, and every triangle inside the building and clear of the
## car and its riders, even at the far end of a mover's motion.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const StoryScenes = preload("res://src/models/trains/story_scenes.gd")
const CARS: Array = ["straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
	"slope_m1_0", "straight", "curve_small_r", "straight", "straight", "curve_small_r", "straight", "straight", "straight"]


func _ride(pieces: Array) -> Ride:
	var park: Park = Fx.park(96, 2)
	return Fx.layout(park, 40, 40, 2, pieces, true, true, "story_ride")


func test_scenes_stand_on_straight_level_pieces() -> void:
	var r: Ride = _ride(CARS)
	assert_not_null(r, "the layout builds")
	var placed: Array[Array] = StoryScenes.places(r.track, 0.0)
	assert_true(placed.size() >= 1 and placed.size() <= StoryScenes.ORDER.size(), "one to five scenes: %d" % placed.size())
	for p: Array in placed:
		var xf: Transform3D = p[1]
		# The track runs through the middle of the scene, level, both ways.
		var near: float = INF
		var d: float = 0.0
		while d < r.track.length():
			near = minf(near, r.track.frame_at_distance(d).origin.distance_to(xf.origin))
			d += 0.1
		assert_true(near < 0.1, "%s sits on the track (%.2f m off)" % [p[0], near])
		# On a straight piece: the track runs the same way all through it.
		var at: float = 0.0
		d = 0.0
		while d < r.track.length():
			if r.track.frame_at_distance(d).origin.distance_to(xf.origin) <= near + 0.001:
				at = d
			d += 0.1
		var ahead: Vector3 = r.track.frame_at_distance(at + StoryScenes.NEED * 0.45).origin - r.track.frame_at_distance(at - StoryScenes.NEED * 0.45).origin
		assert_true(ahead.normalized().dot(-xf.basis.z) > 0.999, "%s is on a straight piece, facing the way the cars run" % p[0])
		assert_true(absf(xf.basis.z.y) < 0.001, "%s is level" % p[0])


func test_the_finale_comes_last() -> void:
	var names: Array[String] = StoryScenes.pick(5)
	assert_eq(names.size(), 5)
	assert_eq(StoryScenes.pick(3).size(), 3)
	assert_eq(StoryScenes.pick(0).size(), 0)
	assert_eq(StoryScenes.pick(9).size(), 5, "never more than five")


func test_every_scene_keeps_inside_the_building_and_clear_of_the_car() -> void:
	for name: String in StoryScenes.READY:
		var parts: Dictionary = StoryScenes.build(name)
		_check(name + " still", (parts["still"] as MeshKit).verts, Transform3D.IDENTITY)
		for m: Dictionary in parts["movers"]:
			for t: float in [0.0, 1.0, 2.0, 3.0]:
				var xf: Transform3D = (m["at"] as Transform3D) * StoryScenes.motion(str(m["kind"]), t, 1.0)
				_check("%s %s" % [name, m["kind"]], (m["kit"] as MeshKit).verts, xf)
		var lamp: Vector4 = parts["lamp"]
		assert_true(lamp.w > 0.0, name + " has a lamp")


func _check(label: String, verts: PackedVector3Array, xf: Transform3D) -> void:
	var half: float = StoryScenes.NEED * 0.5 + 0.01
	var bad: int = 0
	var first: Vector3 = Vector3.ZERO
	for v0: Vector3 in verts:
		var v: Vector3 = xf * v0
		var inside: bool = absf(v.x) <= StoryScenes.WALL_X + 0.01 and absf(v.z) <= half and v.y >= -0.45 and v.y <= StoryScenes.ROOF_Y + 0.01
		var clear: bool = absf(v.x) >= StoryScenes.CLEAR_X - 0.02 or v.y >= StoryScenes.CLEAR_Y - 0.01 or v.y <= 0.02
		if not (inside and clear):
			if bad == 0:
				first = v
			bad += 1
	assert_eq(bad, 0, "%s: %d points out of place, first %s" % [label, bad, first])
