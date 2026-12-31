# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The tracks' lean shadow copies (TrackView.lean_shadows): a lean segment
## has under half the triangles and the same size; once built, the copy
## casts and the shown track does not; an edit gives the shadow back to the
## shown track in the same frame (never a gap), and a new copy follows;
## demolishing forgets the copies; with the copies off nothing changes.
## Then the player's colors, marked once per segment, mark the ride as
## marking the whole ride did.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackView = preload("res://src/render/track_view.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrackPaint = preload("res://src/models/trains/track_paint.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const HILL: Array = ["straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "curve_medium_r", "slope_0_m1", "slope_m1_m1",
	"slope_m1_m1", "slope_m1_0", "straight", "curve_medium_r", "straight", "straight"]

var park: Park
var view: ParkView


func before_each() -> void:
	TrackView.lean_shadows = true
	park = Fx.park(64, 2)
	park.finance.cash = 50_000_000
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.camera().set_zoom(40.0)


func after_each() -> void:
	TrackView.lean_shadows = true
	view.queue_free()
	view.free()


func _ride(def_id: String) -> Ride:
	var id: int = Fx.start(park, 20, 20, 2, 1, 4, def_id)
	for piece: String in HILL:
		assert_true(park.execute(TrackArea.track_build(id, true, piece)).ok, piece)
	return park.rides.ride(id)


func _tracks() -> TrackView:
	return view.tracks as TrackView


## Frames until no copy waits (at most 400).
func _settle() -> void:
	for f: int in 400:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		if _tracks()._shade_queue.is_empty() and not _tracks().pending():
			return
	fail("the shadow copies never finished")


func _tris(mesh: Mesh) -> int:
	var n: int = 0
	if mesh == null:
		return 0
	for s: int in mesh.get_surface_count():
		n += (mesh as ArrayMesh).surface_get_array_len(s) / 3
	return n


func test_lean_segment_is_lighter_and_as_big() -> void:
	for def_id: String in ["looping_coaster", "wooden_coaster", "inverted_coaster"]:
		park = Fx.park(64, 2)
		var r: Ride = _ride(def_id)
		var look: Dictionary = Looks.resolve_ride(r.def, r.train_look)
		var seg: TrackSegment = r.track.segments[r.track.segments.size() - 11]
		var full: Array = TrackLooks.build_segment(seg, look, park.world)
		var lean: Array = TrackLooks.build_segment(seg, look, park.world, false, true)
		var nf: int = (full[0] as MeshKit).tri_count() + (full[1] as MeshKit).tri_count()
		var nl: int = (lean[0] as MeshKit).tri_count() + (lean[1] as MeshKit).tri_count()
		assert_true(nl > 0 and nl * 2 < nf, "%s: lean %d of %d" % [def_id, nl, nf])
		var bf: AABB = _bounds(full)
		var bl: AABB = _bounds(lean)
		assert_true(bf.grow(0.2).encloses(bl), "%s: lean inside the full one" % def_id)
		assert_true(bl.size.x > bf.size.x * 0.9 and bl.size.y > bf.size.y * 0.9 and bl.size.z > bf.size.z * 0.9, "%s: lean as big" % def_id)


func _bounds(parts: Array) -> AABB:
	var b: AABB = AABB()
	var first: bool = true
	for k: MeshKit in [parts[0] as MeshKit, parts[1] as MeshKit]:
		for p: Vector3 in k.verts:
			if first:
				b = AABB(p, Vector3.ZERO)
				first = false
			else:
				b = b.expand(p)
	return b


func test_copy_casts_and_track_does_not() -> void:
	var r: Ride = _ride("looping_coaster")
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var v: Variant = _tracks()._rides[r.id]
	assert_eq(v.solid.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "full shadow until the copy is ready")
	assert_null(_tracks().lean_shadow_of(r.id))
	_settle()
	var m: ArrayMesh = _tracks().lean_shadow_of(r.id)
	assert_not_null(m)
	assert_eq(v.shade.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert_eq(v.solid.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(v.plain.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(v.station.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_true(v.shade_station.visible, "the stations' copy casts")
	var full: int = _tris(v.solid.mesh) + _tris(v.plain.mesh)
	assert_true(_tris(m) * 2 < full, "copy %d of %d" % [_tris(m), full])


func test_edit_gives_the_shadow_back_at_once() -> void:
	var r: Ride = _ride("looping_coaster")
	_settle()
	var before: int = _tris(_tracks().lean_shadow_of(r.id))
	assert_true(park.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	# The new track is built over a few frames; once it shows, it casts.
	_tracks().finish_now()
	var v: Variant = _tracks()._rides[r.id]
	assert_eq(v.solid.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "the shown track casts in the frame it shows")
	assert_false(v.shade.visible)
	_settle()
	assert_true(_tris(_tracks().lean_shadow_of(r.id)) > before, "the new copy has the new piece")
	assert_true(park.execute(TrackArea.track_remove_last(r.id, true)).ok)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	_tracks().finish_now()
	assert_eq(v.solid.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_settle()
	assert_eq(_tris(_tracks().lean_shadow_of(r.id)), before, "undo brings back the same copy")


## The towers a trapdoor hangs from are in no segment: the copy has them too.
func test_a_trapdoors_towers_cast() -> void:
	var ids: Array = ["straight", "slope_0_1:lift", "slope_1_2:lift", "slope_2_2:lift", "slope_2_2:lift", "slope_2_2:lift", "slope_2_2:lift",
		"slope_2_1:lift", "slope_1_0"]
	var r: Ride = Fx.layout(park, 10, 30, 2, ids, false, true, "trapdoor_coaster")
	assert_not_null(r)
	if r == null:
		return
	var res: CommandResult = park.execute(TrackArea.track_build(r.id, true, "tilt_drop"))
	assert_true(res.ok, res.error)
	_settle()
	var v: Variant = _tracks()._rides[r.id]
	assert_eq(v.solid.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_true(v.tip_frames.size() > 0, "the towers are built")
	var m: ArrayMesh = _tracks().lean_shadow_of(r.id)
	assert_not_null(m)
	if m == null:
		return
	var corners: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_true(corners.size() >= v.tip_frames.size() and corners.slice(corners.size() - v.tip_frames.size()) == v.tip_frames, "the copy casts them")
	assert_near(m.get_aabb().end.y, (v.solid.mesh as ArrayMesh).get_aabb().end.y, 0.2, "as high as the shown track and its towers")


func test_far_out_the_bold_meshes_cast() -> void:
	var r: Ride = _ride("looping_coaster")
	_settle()
	view.camera().set_zoom(8.0)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var v: Variant = _tracks()._rides[r.id]
	assert_false(v.shade.visible)
	assert_false(v.shade_station.visible)
	assert_eq(v.station.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_demolish_forgets_the_copies() -> void:
	var r: Ride = _ride("looping_coaster")
	_settle()
	assert_true(_tracks()._lean_cache.size() > 0)
	assert_true(park.execute(RideArea.ride_demolish(r.id)).ok)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	assert_eq(_tracks()._lean_cache.size(), 0)
	assert_true(_tracks()._shade_queue.is_empty())


func test_copies_off_keeps_the_full_shadow() -> void:
	TrackView.lean_shadows = false
	var r: Ride = _ride("looping_coaster")
	for f: int in 60:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var v: Variant = _tracks()._rides[r.id]
	assert_null(_tracks().lean_shadow_of(r.id))
	assert_eq(_tracks()._lean_cache.size(), 0)
	assert_eq(v.solid.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func test_colors_marked_once_match_marking_the_ride() -> void:
	var r: Ride = _ride("wooden_coaster")
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var v: Variant = _tracks()._rides[r.id]
	var look: Dictionary = Looks.resolve_ride(r.def, r.train_look)
	# The old way: every segment built, joined, then the ride marked.
	var solid: MeshKit = MeshKit.new()
	for seg: TrackSegment in r.track.segments:
		if seg.flags & TrackSegment.FLAG_STATION:
			continue
		solid.append_kit(TrackLooks.build_segment(seg, look, park.world)[0] as MeshKit)
	TrackPaint.mark_track(solid, look)
	# Both read back from a mesh, which stores colors in 8 bits.
	var shown: PackedColorArray = (v.solid.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var old: PackedColorArray = solid.build().surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_eq(shown.size(), old.size())
	assert_true(shown == old, "same marks")
	assert_eq((v.solid.mesh as ArrayMesh).get_meta("paint_lum", Vector4.ZERO), solid.paint_lum)
