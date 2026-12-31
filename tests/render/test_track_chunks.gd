# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A coaster's track mesh comes in chunks of TrackView.CHUNK segments. In
## total they hold the same triangles as the segments; a change joins only
## the chunks it touches, built on a worker while the old meshes stay on
## show; and a ride taken away leaves nothing behind.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackView = preload("res://src/render/track_view.gd")

var p: Park
var r: Ride
var view: ParkView


func before_each() -> void:
	p = Fx.park(64, 2)
	var pieces: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	pieces.append_array(Fx.times("straight", 26))
	r = Fx.layout(p, 8, 20, 2, pieces, false, true, "looping_coaster")
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(p)
	view.update_view(0.5, [], 1.0 / 60.0)
	view.tracks.finish_now()


func after_each() -> void:
	view.queue_free()
	view.free()


func _v() -> Variant:
	return view.tracks._rides.get(r.id)


func _tris(m: Mesh) -> int:
	if m == null:
		return 0
	var n: int = 0
	for s: int in m.get_surface_count():
		n += int((m as ArrayMesh).surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() / 3.0)
	return n


func _meshes() -> Array[Mesh]:
	var out: Array[Mesh] = []
	for pair: Array in _v().chunks:
		out.append((pair[0] as MeshInstance3D).mesh)
		out.append((pair[1] as MeshInstance3D).mesh)
	return out


## Runs frames until the track is built.
func _settle() -> void:
	for f: int in 600:
		view.update_view(0.5, [], 1.0 / 60.0)
		if not view.tracks.pending():
			return
		OS.delay_msec(2)
	fail("the track never finished")


func test_chunks_hold_the_same_triangles() -> void:
	assert_not_null(r, "the coaster builds")
	if r == null:
		return
	assert_true(r.track.segments.size() > TrackView.CHUNK, "more than one chunk")
	assert_eq(_v().chunks.size(), TrackView._chunk_count(r.track))
	var want: int = 0
	var look: Dictionary = _v().look
	for seg: TrackSegment in r.track.segments:
		if seg.flags & TrackSegment.FLAG_STATION:
			continue
		var parts: Array = view.tracks.cached_parts(seg, look)
		want += (parts[0] as MeshKit).tri_count() + (parts[1] as MeshKit).tri_count()
	var drive: MeshKit = MeshKit.new()
	view.tracks._drive_parts(drive, r.track, look)
	want += drive.tri_count()
	var got: int = 0
	for m: Mesh in _meshes():
		got += _tris(m)
	assert_eq(got, want, "every segment once, and the lift's drive")


func test_a_change_joins_only_its_chunk_on_a_worker() -> void:
	if r == null:
		fail("no coaster")
		return
	var before: Array[Mesh] = _meshes()
	# Raise the ground under the last straight: the last chunk only.
	var seg: TrackSegment = r.track.segments[r.track.segments.size() - 2]
	var o: Vector3 = seg.frame_at(seg.length * 0.5).origin
	var cx: int = floori(o.x / World.TILE)
	var cy: int = floori(o.z / World.TILE)
	p.world.set_corner(cx, cy + 1, p.world.corner(cx, cy + 1) + 1)
	view.update_view(0.5, [], 1.0 / 60.0)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(view.tracks.pending(), "the change is being built")
	assert_eq(_meshes(), before, "the old track stays on show meanwhile")
	_settle()
	var after: Array[Mesh] = _meshes()
	var last: int = after.size() - 2
	for i: int in after.size():
		if i < last:
			assert_true(after[i] == before[i], "chunk %d untouched" % (i / 2))
	assert_true(after[last] != before[last], "the last chunk is joined again")


func test_a_piece_laid_at_the_end_joins_only_the_last_chunk() -> void:
	if r == null:
		fail("no coaster")
		return
	var before: Array[Mesh] = _meshes()
	var v0: int = r.track.version
	var n0: int = r.track.segments.size()
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	_settle()
	var after: Array[Mesh] = _meshes()
	for i: int in before.size() - 2:
		assert_true(after[i] == before[i], "chunk %d untouched" % (i / 2))
	assert_true(after[before.size() - 2] != before[before.size() - 2], "the last chunk has the piece")


func test_taking_the_ride_away_leaves_nothing() -> void:
	if r == null:
		fail("no coaster")
		return
	var keys: PackedStringArray = _v().seg_keys.duplicate()
	var node: Node = _v().node
	# A change on a worker, then the ride goes while it may still run.
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(p.execute(RideArea.ride_demolish(r.id)).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_false(view.tracks._rides.has(r.id), "no view of the ride")
	# Its build was not waited for; it is let go once done.
	for f: int in 300:
		if view.tracks._jobs.is_empty():
			break
		OS.delay_msec(2)
		view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(node.is_queued_for_deletion(), "its meshes go")
	for k: String in keys:
		assert_false(view.tracks._seg_cache.has(k), "no cached segment")
		assert_false(view.tracks._lean_cache.has(k), "no cached shadow corners")
	assert_eq(view.tracks._jobs.size(), 0, "no build left running")
	assert_eq(view.tracks._seg_cache.size(), 0, "nothing of it kept")
	assert_eq(view.tracks._lean_cache.size(), 0, "no shadow corners of it kept")


func test_stations_built_on_a_worker_match_a_build_here() -> void:
	if r == null:
		fail("no coaster")
		return
	# Land moved under the station: the stations are built again, on a worker.
	var st: TrackSegment = null
	for seg: TrackSegment in r.track.segments:
		if seg.flags & TrackSegment.FLAG_STATION:
			st = seg
	var o: Vector3 = st.frame_at(st.length * 0.5).origin
	var cx: int = floori(o.x / World.TILE)
	var cy: int = floori(o.z / World.TILE)
	var old: Mesh = _v().station.mesh
	p.world.set_corner(cx, cy + 1, p.world.corner(cx, cy + 1) - 1)
	view.update_view(0.5, [], 1.0 / 60.0)
	view.update_view(0.5, [], 1.0 / 60.0)
	_settle()
	var worker: Mesh = _v().station.mesh
	assert_true(worker != old, "the stations were built again")
	var got: Array = _station_verts()
	view.tracks._build_stations(_v(), r.track)
	assert_eq(got, _station_verts(), "the same stations, corner for corner")


func _station_verts() -> Array:
	var out: Array = []
	for mi: MeshInstance3D in [_v().station, _v().station_plain, _v().station_far]:
		out.append(null if mi.mesh == null else (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	return out


func _verts() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	for m: Mesh in _meshes():
		out.append(PackedVector3Array() if m == null else (m as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


func test_land_moved_twice_while_building_ends_as_a_whole_build() -> void:
	if r == null:
		fail("no coaster")
		return
	var seg: TrackSegment = r.track.segments[r.track.segments.size() - 3]
	var o: Vector3 = seg.frame_at(seg.length * 0.5).origin
	var cx: int = floori(o.x / World.TILE)
	var cy: int = floori(o.z / World.TILE) + 1
	p.world.set_corner(cx, cy, p.world.corner(cx, cy) + 1)
	view.update_view(0.5, [], 1.0 / 60.0)
	view.update_view(0.5, [], 1.0 / 60.0)
	# The build of the first move finishes while the land moves again.
	var job: Variant = _v().job
	assert_not_null(job, "a build on a worker")
	if job != null:
		while not WorkerThreadPool.is_task_completed(job.task):
			RenderingServer.force_sync()
			OS.delay_msec(1)
	p.world.set_corner(cx + 1, cy, p.world.corner(cx + 1, cy) + 1)
	# What the frame's look under the track does: a new ask, before the
	# finished build is taken.
	view.tracks._ask(_v(), r.track)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(view.tracks.pending(), "the older build shows, the newer one runs")
	_settle()
	assert_eq(_v().seg_keys, view.tracks._keys(_v(), r.track), "built for the land as it is")
	var got: Array[PackedVector3Array] = _verts()
	# The same track built whole, here and now.
	_v().chunk_keys.clear()
	view.tracks._rebuild(_v(), r.track)
	assert_eq(got, _verts(), "the same as a whole build")


## The track as it is now, against the same track built whole here.
func _ends_as_whole(ride: Ride, why: String) -> void:
	var v: Variant = view.tracks._rides[ride.id]
	assert_eq(v.seg_keys, view.tracks._keys(v, ride.track), why + ": built for the track as it is")
	var got: Array = []
	for pair: Array in v.chunks:
		for mi: MeshInstance3D in pair:
			got.append(null if mi.mesh == null else (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	var drawn: int = v.chunks.size()
	v.chunk_keys.clear()
	view.tracks._rebuild(v, ride.track)
	var whole: Array = []
	for pair: Array in v.chunks:
		for mi: MeshInstance3D in pair:
			whole.append(null if mi.mesh == null else (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	assert_eq(drawn, v.chunks.size(), why + ": as many chunks as a whole build")
	assert_eq(got, whole, why + ": the same as a whole build")


## No segment kept in the stores but the ones the tracks use now.
func _stores_hold_only_the_tracks() -> void:
	var used: Dictionary = {}
	for v: Variant in view.tracks._rides.values():
		for k: String in v.seg_keys:
			used[k] = true
	for k: String in view.tracks._seg_cache:
		assert_true(used.has(k), "a segment no track uses is kept: " + k.left(60))
	for k: String in view.tracks._lean_cache:
		assert_true(used.has(k), "shadow corners no track uses are kept")


func _wait_job() -> void:
	var job: Variant = _v().job
	if job == null:
		return
	while not WorkerThreadPool.is_task_completed(job.task):
		RenderingServer.force_sync()
		OS.delay_msec(1)


func test_an_edit_during_a_build_taken_back_leaves_nothing() -> void:
	if r == null:
		fail("no coaster")
		return
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_not_null(_v().job, "piece A builds on a worker")
	# Piece B before A's build is taken: A's build is for an older track.
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	_wait_job()
	var before: Array[Mesh] = _meshes()
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_eq(_meshes(), before, "a build for an older track is not shown")
	# Both taken back before B's build ends.
	assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	_settle()
	_ends_as_whole(r, "after the take back")
	_stores_hold_only_the_tracks()


func test_a_track_made_shorter_during_a_build_frees_its_chunks() -> void:
	if r == null:
		fail("no coaster")
		return
	assert_eq(_v().chunks.size(), 2)
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	# Down to one chunk while that build runs.
	while r.track.segments.size() > TrackView.CHUNK - 2:
		assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	_settle()
	assert_eq(_v().chunks.size(), 1, "the second chunk is gone")
	assert_eq(_v().node.get_children().filter(func(n: Node) -> bool: return n.is_queued_for_deletion()).size(), 2, "its two meshes go")
	_ends_as_whole(r, "shorter")
	_stores_hold_only_the_tracks()


func test_two_rides_build_at_once() -> void:
	if r == null:
		fail("no coaster")
		return
	var pieces: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	pieces.append_array(Fx.times("straight", 8))
	var r2: Ride = Fx.layout(p, 8, 40, 2, pieces, false, true, "wooden_coaster")
	assert_not_null(r2, "a second coaster")
	if r2 == null:
		return
	view.update_view(0.5, [], 1.0 / 60.0)
	view.tracks.finish_now()
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	assert_true(p.execute(TrackArea.track_build(r2.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_eq(view.tracks._jobs.size(), 2, "both build on workers")
	_settle()
	_ends_as_whole(r, "the first")
	_ends_as_whole(r2, "the second")
	_stores_hold_only_the_tracks()


func test_leaving_the_park_or_loading_another_during_a_build() -> void:
	if r == null:
		fail("no coaster")
		return
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_eq(view.tracks._jobs.size(), 1, "a build runs")
	# Another park while it runs.
	var other: Park = Fx.park(64, 2)
	var pieces: Array = ["slope_0_1:lift", "slope_1_0:lift"]
	pieces.append_array(Fx.times("straight", 6))
	var r3: Ride = Fx.layout(other, 8, 20, 2, pieces, false, true, "looping_coaster")
	view.show_park(other)
	assert_eq(view.tracks._jobs.size(), 0, "the old park's build is dropped")
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(view.tracks._rides.has(r3.id), "the new park's coaster shows")
	assert_true(other.execute(TrackArea.track_build(r3.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	# The park is left (the view goes) while that one runs: freeing the view
	# waits for the build, so it has run to its end when free() returns.
	var job: Variant = view.tracks._jobs[0] if not view.tracks._jobs.is_empty() else null
	assert_not_null(job, "a build runs in the new park")
	view.free()
	if job != null:
		assert_true(job.finished, "the build ended before the view was gone")
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(p)


func test_the_stores_stay_small_after_many_edits() -> void:
	if r == null:
		fail("no coaster")
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 29
	for i: int in 200:
		var lay: bool = rng.randf() < 0.55 or r.track.segments.size() < 24
		if lay:
			p.execute(TrackArea.track_build(r.id, true, "straight"))
		else:
			p.execute(TrackArea.track_remove_last(r.id, true))
		# Sometimes two edits in one frame, sometimes a frame or a few between.
		if rng.randf() < 0.3:
			continue
		for f: int in rng.randi_range(1, 3):
			view.update_view(0.5, [], 1.0 / 60.0)
		if rng.randf() < 0.2:
			_wait_job()
	view.update_view(0.5, [], 1.0 / 60.0)
	_settle()
	for f: int in 40:
		view.update_view(0.5, [], 1.0 / 60.0)
	_ends_as_whole(r, "after 200 edits")
	_stores_hold_only_the_tracks()
	assert_true(view.tracks._seg_cache.size() <= r.track.segments.size(), "one stored segment per segment at most")


func test_a_piece_laid_shows_in_its_own_frame() -> void:
	if r == null:
		fail("no coaster")
		return
	for k: int in 10:
		assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
		view.update_view(0.5, [], 1.0 / 60.0)
		var seg: TrackSegment = r.track.segments[r.track.segments.size() - 1]
		var parts: Array = view.tracks.cached_parts(seg, _v().look)
		assert_false(parts.is_empty(), "piece %d is built in its frame" % k)
		var patch: Mesh = _v().patch_solid.mesh if _v().patch_solid != null else null
		var shown: bool = _v().shown.has(seg.get_instance_id())
		assert_true(shown or (patch != null and _tris(patch) >= (parts[0] as MeshKit).tri_count()), "piece %d is drawn in its frame" % k)
	_settle()
	assert_null(_v().patch_solid.mesh, "the patch goes once the chunks have every piece")
	_ends_as_whole(r, "ten pieces")


func test_a_build_shown_after_the_ground_moved_ends_the_patch() -> void:
	if r == null:
		fail("no coaster")
		return
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_not_null(_v().patch_solid.mesh, "the new piece is in the patch")
	_wait_job()
	# The land moves under the coaster before the build is taken.
	var seg: TrackSegment = r.track.segments[r.track.segments.size() - 3]
	var o: Vector3 = seg.frame_at(seg.length * 0.5).origin
	var cx: int = floori(o.x / World.TILE)
	var cy: int = floori(o.z / World.TILE) + 1
	p.world.set_corner(cx, cy, p.world.corner(cx, cy) + 1)
	view.tracks._ask(_v(), r.track)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(view.tracks.pending(), "a newer build runs")
	assert_null(_v().patch_solid.mesh, "the shown build has the piece, so the patch is empty")
	_settle()
	_ends_as_whole(r, "after the ground moved")


## A coaster placed in one tap is built on a worker, with a rough band on
## show meanwhile, not on the main thread in one long frame (QA ninth round).
func test_a_coaster_placed_whole_builds_on_a_worker_with_a_rough_copy() -> void:
	if r == null:
		fail("no coaster")
		return
	var pieces: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	pieces.append_array(Fx.times("straight", 14))
	var r2: Ride = Fx.layout(p, 8, 40, 2, pieces, false, true, "looping_coaster")
	assert_not_null(r2, "a second coaster")
	if r2 == null:
		return
	view.update_view(0.5, [], 1.0 / 60.0)
	var v: Variant = view.tracks._rides[r2.id]
	assert_true(v.pending, "it waits for a worker")
	assert_not_null(v.job, "a worker builds it")
	assert_true(v.seg_keys.is_empty(), "nothing built here yet")
	assert_not_null(v.patch_solid, "the rough copy")
	assert_true(_tris(v.patch_solid.mesh) > 0, "the rough copy has triangles")
	_settle()
	assert_null(v.patch_solid.mesh, "the real track replaces the rough copy")
	_ends_as_whole(r2, "the placed coaster")
	_stores_hold_only_the_tracks()


## A piece laid or taken back while the first worker build runs ("Place and
## edit") keeps the whole rough band on show, not a patch of a few pieces
## (review round 39, L1).
func test_an_edit_during_the_first_build_keeps_the_rough_band() -> void:
	if r == null:
		fail("no coaster")
		return
	var pieces: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	pieces.append_array(Fx.times("straight", 14))
	var r2: Ride = Fx.layout(p, 8, 40, 2, pieces, false, true, "looping_coaster")
	assert_not_null(r2, "a second coaster")
	if r2 == null:
		return
	view.update_view(0.5, [], 1.0 / 60.0)
	var v: Variant = view.tracks._rides[r2.id]
	assert_true(v.pending and v.seg_keys.is_empty(), "the first build runs")
	var whole: float = (v.patch_solid.mesh as Mesh).get_aabb().size.length()
	assert_true(p.execute(TrackArea.track_build(r2.id, true, "straight")).ok, "a piece laid")
	view.update_view(0.5, [], 1.0 / 60.0)
	if v.seg_keys.is_empty() and v.chunk_keys.is_empty():
		assert_not_null(v.patch_solid.mesh, "a band on show after the piece")
		if v.patch_solid.mesh != null:
			assert_true((v.patch_solid.mesh as Mesh).get_aabb().size.length() >= whole * 0.95, "the whole coaster, not a few pieces")
	assert_true(p.execute(TrackArea.track_remove_last(r2.id, true)).ok, "and taken back")
	view.update_view(0.5, [], 1.0 / 60.0)
	if v.seg_keys.is_empty() and v.chunk_keys.is_empty():
		assert_not_null(v.patch_solid.mesh, "a band on show after the undo")
		if v.patch_solid.mesh != null:
			assert_true((v.patch_solid.mesh as Mesh).get_aabb().size.length() >= whole * 0.95, "still the whole coaster")
	_settle()
	assert_null(v.patch_solid.mesh, "the real track replaces the band")
	_ends_as_whole(r2, "after the edits")
	_stores_hold_only_the_tracks()


## The union of what a ride shows: chunks, stations and the patch, in world
## space.
func _shown_box(v: Variant) -> AABB:
	var box: AABB = AABB()
	var any: bool = false
	var parts: Array[MeshInstance3D] = [v.station, v.station_plain]
	for pair: Array in v.chunks:
		parts.append(pair[0] as MeshInstance3D)
		parts.append(pair[1] as MeshInstance3D)
	if v.patch_solid != null:
		parts.append(v.patch_solid)
		parts.append(v.patch_plain)
	for mi: MeshInstance3D in parts:
		if mi.mesh == null or not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if not any else box.merge(b)
		any = true
	return box


## A ride moved: in the same frame nothing stays at the old place, and the
## rough band stands at the new one until the build is done; the same for
## the move's undo (finger_move picture fold100_7_moved).
func test_a_moved_ride_leaves_nothing_at_the_old_place() -> void:
	if r == null:
		fail("no coaster")
		return
	var v: Variant = _v()
	var old: AABB = _shown_box(v)
	assert_true(old.size.length() > 1.0, "the coaster stands")
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, 8, 44, 2, 1))
	assert_true(moved.ok, moved.error)
	if not moved.ok:
		return
	view.update_view(0.5, [], 1.0 / 60.0)
	var now: AABB = _shown_box(v)
	assert_true(now.size.length() > 1.0, "something stands at the new place")
	assert_false(now.intersects(old), "nothing at the old place: %s against %s" % [now, old])
	_settle()
	_ends_as_whole(r, "after the move")
	assert_false(_shown_box(v).intersects(old), "the built track is at the new place")
	_stores_hold_only_the_tracks()
