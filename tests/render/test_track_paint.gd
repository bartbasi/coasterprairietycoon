# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Player colors on coasters (FEATURES F1, src/models/trains/track_paint.gd):
## the track, rails, supports and train each carry their paint slot, an
## unpainted coaster is vertex for vertex the same color, and a new color is
## an instance value on the track and a custom value per car, with nothing
## built again.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackPaint = preload("res://src/models/trains/track_paint.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const Looks = preload("res://src/models/trains/registry.gd")

var park: Park
var view: ParkView


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _coaster() -> Ride:
	park = Fx.park(64)
	var ids: Array = Fx.hill(5)
	ids.append_array(["straight", "curve_medium_r", "curve_medium_r", "straight"])
	ids.append_array(Fx.times("straight", 10))
	var r: Ride = Fx.layout(park, 6, 30, 0, ids)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	park.rides.start_test(park, r, false)
	for i: int in 3:
		park.tick()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	return r


static func _slots(mesh: Mesh) -> Dictionary:
	var out: Dictionary = {}
	if mesh == null:
		return out
	for s: int in mesh.get_surface_count():
		var cols: PackedColorArray = mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
		for c: Color in cols:
			var slot: int = MeshKit.slot_of(c.a)
			out[slot] = int(out.get(slot, 0)) + 1
	return out


func test_each_part_carries_its_slot() -> void:
	var r: Ride = _coaster()
	var v: RefCounted = view.tracks._rides[r.id]
	var track: Dictionary = _slots(v.solid.mesh)
	var small: Dictionary = _slots(v.plain.mesh)
	assert_true(int(track.get(TrackPaint.RAILS, 0)) > 0, "rails marked: %s" % track)
	assert_true(int(track.get(TrackPaint.SPINE, 0)) > 0, "the spine marked: %s" % track)
	assert_true(int(small.get(TrackPaint.SPINE, 0)) > 0, "the ties marked as the spine: %s" % small)
	assert_true(int(track.get(TrackPaint.SUPPORTS, 0)) + int(small.get(TrackPaint.SUPPORTS, 0)) > 0, "supports marked")
	var cars: int = 0
	for pool: RefCounted in view.tracks._pools.values():
		cars += int(_slots(pool.mmi.multimesh.mesh).get(TrackPaint.TRAIN, 0))
	assert_true(cars > 0, "the train marked")


func test_unpainted_it_looks_the_same() -> void:
	park = Fx.park(64)
	var r: Ride = Fx.layout(park, 6, 30, 0, Fx.hill(4) + Fx.times("straight", 8))
	var look: Dictionary = Looks.resolve(r.def)
	for seg: TrackSegment in r.track.segments:
		var parts: Array = TrackLooks.build_segment(seg, look, park.world)
		for kit: MeshKit in [parts[0], parts[1]]:
			var before: PackedColorArray = kit.cols.duplicate()
			TrackPaint.mark_track(kit, look)
			for i: int in before.size():
				var a: Color = before[i]
				var b: Color = kit.cols[i]
				if a.r != b.r or a.g != b.g or a.b != b.b or MeshKit.finish_of(a.a) != MeshKit.finish_of(b.a):
					fail("vertex %d changed: %s to %s" % [i, a, b])
					return


## Every color is judged once and used again: the same marks as vertex by vertex, to
## the bit, for every train look there is, and from a vertex in the middle on.
func test_marking_by_color_is_the_same_as_vertex_by_vertex() -> void:
	park = Fx.park(64)
	var r: Ride = Fx.layout(park, 6, 30, 0, Fx.hill(4) + Fx.times("straight", 4))
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	var looks: int = 0
	for id: Variant in ids:
		var def: RideDef = park.defs.rides[id]
		if def.kind == "flat":
			continue
		looks += 1
		var look: Dictionary = Looks.resolve(def)
		var rail: Color = look.get("rail", Color.WHITE) as Color
		var support: Color = look.get("support", Color.WHITE) as Color
		for n: int in [0, 3]:
			var parts: Array = TrackLooks.build_segment(r.track.segments[n], look, park.world)
			for kit: MeshKit in [parts[0], parts[1]]:
				var from: int = kit.cols.size() / 3 if n == 3 else 0
				var want: PackedColorArray = kit.cols.duplicate()
				for i: int in range(from, want.size()):
					want[i] = TrackPaint._marked(want[i], rail, support)
				TrackPaint.mark_track(kit, look, from)
				if kit.cols != want:
					fail("%s, piece %d: other marks" % [def.id, n])
					return
	assert_true(looks > 20, "%d tracked rides looked at" % looks)


func test_a_new_color_rebuilds_nothing() -> void:
	var r: Ride = _coaster()
	var v: RefCounted = view.tracks._rides[r.id]
	var mesh: Mesh = v.solid.mesh
	assert_eq(float(v.solid.get_instance_shader_parameter("paint_code")), 0.0, "no paint yet")
	r.paint = PackedInt32Array([3, 5, -1, 7])
	r.paint_version += 1
	park.tick()
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var code: float = ModelStyle.paint_code(r.paint)
	assert_eq(float(v.solid.get_instance_shader_parameter("paint_code")), code, "the track takes the code")
	assert_eq(float(v.far.get_instance_shader_parameter("paint_code")), code, "far out too")
	assert_true(v.solid.mesh == mesh, "the same mesh")
	var seen: int = 0
	for pool: RefCounted in view.tracks._pools.values():
		var mm: MultiMesh = pool.mmi.multimesh
		assert_true(mm.use_custom_data, "cars carry custom data")
		# What was last written to each drawn car (a headless run keeps no
		# MultiMesh data to read back).
		for i: int in mm.visible_instance_count:
			assert_eq(pool.written[i], code, "each car takes the code")
			seen += 1
	assert_true(seen > 0, "cars drawn")


func test_slots_match_the_palette_names() -> void:
	var names: PackedStringArray = PaintPalette.TRACK_SLOTS
	assert_eq(names.size(), 4, "four slots")
	assert_eq(names[TrackPaint.RAILS], "Rails")
	assert_eq(names[TrackPaint.SPINE], "Spine")
	assert_eq(names[TrackPaint.SUPPORTS], "Supports")
	assert_eq(names[TrackPaint.TRAIN], "Train")


func test_a_steel_spine_is_the_spine_slot() -> void:
	park = Fx.park(64)
	var r: Ride = Fx.layout(park, 6, 30, 0, Fx.hill(4) + Fx.times("straight", 8))
	var look: Dictionary = Looks.resolve(r.def)
	assert_eq(str(look["track"]), "steel_tube", "the fixture coaster is steel")
	var seg: TrackSegment = r.track.segments[r.track.segments.size() - 2]
	var kit: MeshKit = TrackLooks.build_segment(seg, look, park.world)[0]
	TrackPaint.mark_track(kit, look)
	var seen: Dictionary = {}
	for c: Color in kit.cols:
		seen[MeshKit.slot_of(c.a)] = true
	assert_true(seen.has(TrackPaint.SPINE) and seen.has(TrackPaint.RAILS), "both on the main kit: %s" % seen)
