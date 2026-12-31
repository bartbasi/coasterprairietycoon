# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Track effects, tipping pieces and turning seats
## (src/render/track_extras.gd): an effect goes off when a train comes onto
## its piece, light rings light round the train, a covered piece shows
## nothing, seats face back and turn head over heels, and a tipping piece
## turns with its arms following.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackExtras = preload("res://src/render/track_extras.gd")

var park: Park
var view: ParkView


## Turns seats like a type with the fields set would.
class _Turned extends TrackRide:
	var back: bool = false
	var angle: float = 0.0
	var tip: float = 0.0

	func backwards() -> bool:
		return back

	func seat_angle(_train: int, _car: int, _fraction: float = 0.0) -> float:
		return angle

	func tip_transform(index: int, _fraction: float = 0.0) -> Transform3D:
		var f: Transform3D = segments[index].frame_at(0.0)
		var b: Basis = Basis(f.basis.x.normalized(), tip)
		return Transform3D(Basis.IDENTITY, f.origin) * Transform3D(b, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -f.origin)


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
	return Fx.layout(park, 6, 30, 0, ids)


func _show(r: Ride) -> void:
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	park.rides.start_test(park, r, false)


func _frames(n: int) -> void:
	for i: int in n:
		park.tick()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


## The first piece after the station that is not a lift, so trains reach it.
func _piece_after_station(r: Ride) -> int:
	for i: int in r.track.segments.size():
		var s: TrackSegment = r.track.segments[i]
		if s.flags & (TrackSegment.FLAG_STATION | TrackSegment.FLAG_LIFT) == 0 and i > 2:
			return i
	return -1


func test_an_effect_goes_off_when_a_train_comes() -> void:
	var r: Ride = _coaster()
	var i: int = _piece_after_station(r)
	assert_true(i >= 0, "a piece for the effect")
	r.track.segments[i].fx = TrackSegment.FX_CONFETTI
	r.track.fx_version += 1
	_show(r)
	var extras: TrackExtras = view.tracks._extras
	_frames(2)
	var f: RefCounted = extras._rides[r.id].fx[0]
	assert_eq(int(f.shots), 0, "not yet")
	assert_not_null(extras._rides[r.id].fixtures, "the cannons stand by the track")
	var went: bool = false
	for k: int in 4000:
		_frames(1)
		if int(f.shots) > 0:
			went = true
			break
	assert_true(went, "the train set it off")
	assert_true(extras._bits.visible, "bits fly")
	# One go per pass, not one per frame.
	var shots: int = int(f.shots)
	_frames(30)
	assert_eq(int(f.shots), shots, "once a pass")


func test_light_rings_light_round_the_train() -> void:
	var r: Ride = _coaster()
	var i: int = _piece_after_station(r)
	r.track.segments[i].fx = TrackSegment.FX_RINGS
	r.track.fx_version += 1
	_show(r)
	var extras: TrackExtras = view.tracks._extras
	_frames(2)
	assert_true(extras._ring_xfs.size() >= 2, "rings along the piece")
	assert_not_null(extras._rings.multimesh, "drawn")
	var lit_most: float = 0.0
	for k: int in 4000:
		_frames(1)
		for c: Color in extras._ring_cols:
			lit_most = maxf(lit_most, c.a)
		if lit_most > 0.5:
			break
	assert_true(lit_most > 0.5, "lit as the train passed: %.2f" % lit_most)
	# A new layout of effects takes the rings away.
	r.track.segments[i].fx = TrackSegment.FX_NONE
	r.track.fx_version += 1
	_frames(1)
	assert_eq(extras._ring_xfs.size(), 0, "gone with the effect")


func test_a_covered_piece_shows_nothing() -> void:
	var r: Ride = _coaster()
	var i: int = _piece_after_station(r)
	r.track.segments[i].fx = TrackSegment.FX_FOG
	r.track.fx_version += 1
	_show(r)
	var extras: TrackExtras = view.tracks._extras
	_frames(1)
	assert_false(bool(extras._rides[r.id].fx[0].covered), "open to the sky")
	# Raise the ground over it.
	var mid: Vector3 = r.track.segments[i].frame_at(r.track.segments[i].length * 0.5).origin
	var tile: Vector2i = Vector2i(floori(mid.x / World.TILE), floori(mid.z / World.TILE))
	var high: int = mini(int(ceil(mid.y)) + 4, World.MAX_HEIGHT)
	for dy: int in range(0, 2):
		for dx: int in range(0, 2):
			park.world.set_corner(tile.x + dx, tile.y + dy, high)
	r.track.fx_version += 1
	_frames(1)
	if park.world.ground_at(mid.x, mid.z) > mid.y + TrackExtras.COVER_M:
		assert_true(bool(extras._rides[r.id].fx[0].covered), "under the ground")
		assert_null(extras._rides[r.id].fixtures, "no vents shown")


func test_seats_face_back_and_turn_over() -> void:
	var t: _Turned = _Turned.new()
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(5, 2, 7))
	assert_eq(TrackExtras.seat_turn(xf, t, 0, 0, 0.0), xf, "plain types stay as they are")
	t.back = true
	var back: Transform3D = TrackExtras.seat_turn(xf, t, 0, 0, 0.0)
	assert_near(back.basis.z.dot(Vector3.BACK), -1.0, 0.001, "faces back")
	assert_eq(back.origin, xf.origin, "in the same place")
	t.back = false
	t.angle = 0.6
	var over: Transform3D = TrackExtras.seat_turn(xf, t, 0, 0, 0.0)
	assert_true(over.basis.y.z > 0.4, "heads go back: %s" % over.basis.y)
	var cam: Transform3D = TrackExtras.seat_turn(xf, t, 0, 0, 0.0, TrackExtras.CAM_SEAT)
	assert_near(cam.basis.y.angle_to(Vector3.UP), 0.5 * sin(0.6), 0.001, "the ride camera turns about half the way")
	t.angle = 2.9
	var flipped: Transform3D = TrackExtras.seat_turn(xf, t, 0, 0, 0.0, TrackExtras.CAM_SEAT)
	assert_true(flipped.basis.y.angle_to(Vector3.UP) <= TrackExtras.CAM_SEAT_MAX + 0.001, "a seat nearly over: the camera stays near level")
	assert_eq(TrackExtras.seat_turn(xf, t, 0, 0, 0.0, 0.0), xf, "with Reduce motion not at all")


func test_a_tipping_piece_turns_and_its_arms_follow() -> void:
	park = Fx.park(64)
	var t: _Turned = _Turned.new()
	var r: Ride = _coaster()
	var extras: TrackExtras = TrackExtras.new()
	var holder: Node3D = Node3D.new()
	holder.add_child(extras)
	extras.setup(park, ModelStyle.new())
	var i: int = _piece_after_station(r)
	t.segments = r.track.segments
	var kit: MeshKit = MeshKit.new()
	var frame: MeshKit = MeshKit.new()
	var parts: Array = [[i, kit, MeshKit.new()]]
	kit.box(Transform3D(Basis.IDENTITY, r.track.segments[i].frame_at(1.0).origin), Vector3(0.5, 0.1, 0.5), ModelStyle.gloss(Color.RED))
	extras.build_tips(7, t, parts, frame, holder)
	assert_true(frame.tri_count() > 0, "a frame with towers and a hinge")
	var tip: RefCounted = extras._rides[7].tips[0]
	extras._pose_tip(tip, t, 0.0)
	var rest: Vector3 = (tip.rods[0] as MeshInstance3D).transform.origin
	t.tip = 0.8
	extras._pose_tip(tip, t, 0.0)
	assert_true((tip.piece as MeshInstance3D).transform != Transform3D.IDENTITY, "the piece turned")
	assert_true((tip.rods[0] as MeshInstance3D).transform.origin.distance_to(rest) > 0.3, "the arm went with it")
	holder.free()


func test_tips_knows_the_piece() -> void:
	var s: TrackSegment = TrackSegment.new()
	s.piece = "tilt_drop"
	assert_true(TrackExtras.tips(s))
	s.piece = "straight"
	assert_false(TrackExtras.tips(s))
