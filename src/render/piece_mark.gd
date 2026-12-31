# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## The piece of track the builder has selected (TrackTool.selected_segment),
## seen at once at any zoom, by day and night, and through anything that
## stands in front of it: a bright sleeve over the piece with a white
## outline and a thin ink rim, and a pin that bobs over it (it stands still
## with Reduce motion). Two looks, told apart by more than color:
## - selected: a sky blue sleeve, a down arrow on the pin;
## - trouble, a piece where the test found something wrong: yellow and ink
##   warning bands on the sleeve, a "!" on the pin.
## Two draws while shown, none when nothing is selected. Both meshes share
## one plain unshaded material that ignores depth, the same kind the Cut out
## overlay uses for its frames. The outline and the pin keep their size on
## screen. Looks only: it reads the park and never changes it.

const Looks = preload("res://src/models/trains/registry.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")

## Sleeve half size across and up close in, meters, and how far below the
## drawn rail frame its middle sits: it covers the rails and the spine.
const SLEEVE: Vector2 = Vector2(0.74, 0.26)
const SLEEVE_DOWN: float = 0.12
## Sizes on screen, dp: the sleeve's least half width far out, the white
## outline round it and the ink rim round that.
const SLEEVE_DP: float = 4.0
const OUTLINE_DP: float = 2.5
const RIM_DP: float = 1.2
const SIDES: int = 12
## Rings along the piece at most this far apart, meters.
const STEP_M: float = 0.5
## Warning bands of the trouble look: a period along the piece, meters, and
## the ink share of it.
const BAND_M: float = 1.0
const BAND_INK: float = 0.4
## The pin, dp: disc radius, the pointer under it, the gap over the sleeve,
## and the bob up and down; one bob takes BOB_S seconds.
const PIN_R_DP: float = 15.0
const PIN_TIP_DP: float = 13.0
const PIN_GAP_DP: float = 6.0
const BOB_DP: float = 5.0
const BOB_S: float = 1.3
## Draws after the Cut out overlay (render priorities 0 to 3).
const PRIORITY: int = 4
## The sleeve is built again when the zoom moves by this ratio.
const ZOOM_STEP: float = 1.12

const SELECTED: String = "selected"
const TROUBLE: String = "trouble"

## The piece shown: ride 0 and segment -1 when none.
var shown_ride: int = 0
var shown_segment: int = -1
## Times the sleeve was built.
var builds: int = 0

var _trouble_ride: int = 0
var _trouble_segment: int = -1
var _trouble_version: int = -1
var _key: String = ""
var _base: String = ""
var _mpd: float = 0.04
var _zoom_q: int = 0
var _bob_t: float = 0.0
var _top: Vector3 = Vector3.ZERO
var _sleeve: MeshInstance3D
var _pin: MeshInstance3D
var _pins: Dictionary[String, ArrayMesh] = {}
var _mat: StandardMaterial3D
## The rail frame lift of the shown ride's look, and its segment.
var _lift: float = TrackLooks.LIFT
var _seg: TrackSegment


func _init() -> void:
	name = "PieceMark"
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.disable_fog = true
	_mat.render_priority = PRIORITY
	_sleeve = MeshInstance3D.new()
	_pin = MeshInstance3D.new()
	for m: MeshInstance3D in [_sleeve, _pin]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override = _mat
		add_child(m)
	# The pin goes over the sleeve: no depth test puts both in the sorted
	# pass, and this sorts the pin last.
	_pin.sorting_offset = 100.0
	_pin.extra_cull_margin = 64.0
	visible = false


## Shows piece segment of a ride's track, or nothing for ride 0 or a piece
## the track does not have. Cheap to call every frame: it builds only when
## the piece, the track or the look changed.
func show_piece(park: Park, ride_id: int, segment: int) -> void:
	var ride: Ride = park.rides.ride(ride_id) if park != null and park.rides != null and ride_id != 0 else null
	if ride == null or ride.track == null or segment < 0 or segment >= ride.track.segments.size():
		_hide()
		return
	var track: TrackRide = ride.track
	if _trouble_ride != 0 and _trouble_version != track.version and _trouble_ride == ride_id:
		# The track changed since the test: the trouble mark is old.
		_trouble_ride = 0
		_trouble_segment = -1
	var look_name: String = TROUBLE if _trouble_ride == ride_id and _trouble_segment == segment else SELECTED
	_base = "%d|%d|%d|%d|%s|%s" % [ride_id, segment, track.version, track.segments.size(), ride.train_look, look_name]
	var key: String = _base + "|" + str(_zoom_q)
	shown_ride = ride_id
	shown_segment = segment
	visible = true
	if key == _key:
		return
	_key = key
	var def: RideDef = track.def if track.def != null else ride.def
	var look: Dictionary = Looks.resolve_ride(def, ride.train_look)
	_lift = float(look.get("lift", TrackLooks.LIFT))
	_seg = track.segments[segment]
	_build(look_name)


## Marks piece segment of a ride as the one the test found wrong: while it is
## the piece shown, it has the trouble look. It lasts until the ride's track
## changes or set_trouble(0, -1).
func set_trouble(park: Park, ride_id: int, segment: int) -> void:
	var ride: Ride = park.rides.ride(ride_id) if park != null and park.rides != null and ride_id != 0 else null
	if ride == null or ride.track == null or segment < 0:
		_trouble_ride = 0
		_trouble_segment = -1
	else:
		_trouble_ride = ride_id
		_trouble_segment = segment
		_trouble_version = ride.track.version
	if shown_ride != 0:
		_key = ""
		show_piece(park, shown_ride, shown_segment)


## Per frame while shown: meters per dp at the zoom, the camera (the pin
## faces it) and the frame time for the bob.
func update_frame(m_per_dp: float, cam: Camera3D, delta: float) -> void:
	if not visible or m_per_dp <= 0.0:
		return
	_mpd = m_per_dp
	var q: int = roundi(log(m_per_dp) / log(ZOOM_STEP))
	if q != _zoom_q:
		_zoom_q = q
		if _seg != null:
			_build(shown_look())
			_key = _base + "|" + str(q)
	_bob_t = fmod(_bob_t + maxf(delta, 0.0), BOB_S)
	var bob: float = (0.5 - 0.5 * cos(TAU * _bob_t / BOB_S)) * BOB_DP * ModelStyle.motion()
	var up: float = (PIN_GAP_DP + bob) * m_per_dp
	var b: Basis = cam.global_transform.basis.orthonormalized() if cam != null and cam.is_inside_tree() else Basis.IDENTITY
	_pin.transform = Transform3D(b.scaled(Vector3.ONE * m_per_dp), _top + Vector3.UP * up)


func is_shown() -> bool:
	return visible and shown_ride != 0


## "selected", "trouble", or "" when nothing is shown.
func shown_look() -> String:
	if not is_shown():
		return ""
	return TROUBLE if _trouble_ride == shown_ride and _trouble_segment == shown_segment else SELECTED


func sleeve_mesh() -> ArrayMesh:
	return _sleeve.mesh as ArrayMesh


func pin_mesh() -> ArrayMesh:
	return _pin.mesh as ArrayMesh


## Where the pin's tip is (before the gap and the bob), for tests.
func pin_anchor() -> Vector3:
	return _top


func _hide() -> void:
	visible = false
	shown_ride = 0
	shown_segment = -1


func _build(look_name: String) -> void:
	builds += 1
	var seg: TrackSegment = _seg
	var trouble: bool = look_name == TROUBLE
	var spread: float = SLEEVE_DP * _mpd
	var half: Vector2 = Vector2(maxf(SLEEVE.x, spread), maxf(SLEEVE.y, spread))
	var out_m: float = OUTLINE_DP * _mpd
	var rim_m: float = (OUTLINE_DP + RIM_DP) * _mpd
	var kit: MeshKit = MeshKit.new()
	var ink: Color = ModelStyle.lin("ink")
	var white: Color = ModelStyle.lin("white")
	# The rim first and the sleeve last: with no depth test, later triangles
	# of one draw go over earlier ones.
	_tube(kit, seg, half + Vector2(rim_m, rim_m), rim_m, ink, ink, false)
	_tube(kit, seg, half + Vector2(out_m, out_m), out_m, white, white, false)
	if trouble:
		_tube(kit, seg, half, 0.0, ModelStyle.lin("sun"), ink, true)
	else:
		_tube(kit, seg, half, 0.0, ModelStyle.lin("sky"), ModelStyle.lin("sky"), true)
	_sleeve.mesh = kit.build(false)
	var mid: Transform3D = _frame(seg, seg.length * 0.5)
	_top = mid.origin + Vector3.UP * (half.y + out_m + rim_m - SLEEVE_DOWN)
	if not _pins.has(look_name):
		_pins[look_name] = _pin_mesh(trouble)
	_pin.mesh = _pins[look_name]


func _frame(seg: TrackSegment, d: float) -> Transform3D:
	var f: Transform3D = seg.frame_at(d).orthonormalized()
	f.origin += f.basis.y * _lift
	return f


## A tube with an oval cut along the piece, longer by grow at both ends and
## closed there. col_b is the color of the warning bands, shaded is the
## sleeve itself (lighter on top, so the shape reads).
func _tube(kit: MeshKit, seg: TrackSegment, half: Vector2, grow: float, col_a: Color, col_b: Color, shaded: bool) -> void:
	var length: float = maxf(seg.length, 0.01)
	var ds: PackedFloat32Array = PackedFloat32Array()
	var n: int = maxi(2, ceili(length / STEP_M) + 1)
	for i: int in n:
		ds.append(length * float(i) / float(n - 1))
	if col_a != col_b:
		# A ring on every band edge, so the bands are sharp.
		var e: float = 0.0
		while e < length:
			for cut: float in [e + BAND_M * BAND_INK, e + BAND_M]:
				if cut > 0.0 and cut < length:
					ds.append(cut)
			e += BAND_M
		ds.sort()
	var frames: Array[Transform3D] = []
	for d: float in ds:
		frames.append(_frame(seg, d))
	if grow > 0.0:
		var first: Transform3D = frames[0]
		first.origin += first.basis.z * grow
		var last: Transform3D = frames[frames.size() - 1]
		last.origin -= last.basis.z * grow
		frames.insert(0, first)
		frames.append(last)
		ds.insert(0, -grow)
		ds.append(length + grow)
	var rings: Array[PackedVector3Array] = []
	var norms: Array[PackedVector3Array] = []
	for f: Transform3D in frames:
		var ring: PackedVector3Array = PackedVector3Array()
		var nr: PackedVector3Array = PackedVector3Array()
		for j: int in SIDES:
			var a: float = TAU * float(j) / float(SIDES)
			ring.append(f * Vector3(cos(a) * half.x, sin(a) * half.y - SLEEVE_DOWN, 0.0))
			nr.append((f.basis * Vector3(cos(a) / half.x, sin(a) / half.y, 0.0)).normalized())
		rings.append(ring)
		norms.append(nr)
	for i: int in rings.size() - 1:
		var mid: float = (ds[i] + ds[i + 1]) * 0.5
		var col: Color = col_a
		if col_a != col_b and fposmod(mid, BAND_M) < BAND_M * BAND_INK:
			col = col_b
		for j: int in SIDES:
			var j2: int = (j + 1) % SIDES
			var c: Array[Color] = [col, col, col, col]
			if shaded:
				c = [_shade(col, norms[i][j]), _shade(col, norms[i + 1][j]), _shade(col, norms[i + 1][j2]), _shade(col, norms[i][j2])]
			kit.quad(rings[i][j], rings[i + 1][j], rings[i + 1][j2], rings[i][j2], norms[i][j], norms[i + 1][j], norms[i + 1][j2], norms[i][j2], c[0], c[1], c[2], c[3])
	# Closed ends.
	for k: int in [0, rings.size() - 1]:
		var f: Transform3D = frames[k]
		var center: Vector3 = f * Vector3(0.0, -SLEEVE_DOWN, 0.0)
		var nz: Vector3 = f.basis.z if k == 0 else -f.basis.z
		var col: Color = _shade(col_a, nz) if shaded else col_a
		for j: int in SIDES:
			var j2: int = (j + 1) % SIDES
			kit.tri(center, rings[k][j], rings[k][j2], nz, nz, nz, col, col, col)


## Baked light from above: the sleeve is plain unshaded, so its top is
## lighter and its underside darker.
static func _shade(col: Color, n: Vector3) -> Color:
	var s: float = lerpf(0.72, 1.08, clampf(n.y * 0.5 + 0.5, 0.0, 1.0))
	return Color(minf(col.r * s, 1.0), minf(col.g * s, 1.0), minf(col.b * s, 1.0), col.a)


## The pin in dp, its tip at the origin, facing +z: a round marker with an
## ink rim and a white ring, and a down arrow (selected) or a "!" (trouble)
## in ink.
func _pin_mesh(trouble: bool) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var r: float = PIN_R_DP
	var cy: float = PIN_TIP_DP + r
	var fill: Color = ModelStyle.lin("sun") if trouble else ModelStyle.lin("sky")
	var ink: Color = ModelStyle.lin("ink")
	_marker(kit, cy, r + 3.4, -3.6, ink)
	_marker(kit, cy, r + 1.6, -1.4, ModelStyle.lin("white"))
	_marker(kit, cy, r - 0.6, 1.4, fill)
	var n: Vector3 = Vector3(0, 0, 1)
	if trouble:
		# "!": a bar narrowing to the bottom and a dot.
		var top: float = cy + r * 0.62
		var low: float = cy - r * 0.22
		kit.quad_flat(Vector3(-r * 0.17, top, 0), Vector3(-r * 0.11, low, 0), Vector3(r * 0.11, low, 0), Vector3(r * 0.17, top, 0), ink, n)
		_disc(kit, Vector2(0, cy - r * 0.52), r * 0.15, ink)
	else:
		# A thick down chevron.
		var w: float = r * 0.55
		var t: float = r * 0.2
		var tip: Vector2 = Vector2(0, cy - r * 0.42)
		var up: float = r * 0.62
		var left: PackedVector2Array = [Vector2(-w, tip.y + up), Vector2(-w + t * 1.4, tip.y + up), Vector2(0, tip.y + t * 1.8), Vector2(0, tip.y)]
		var right: PackedVector2Array = [Vector2(w, tip.y + up), Vector2(0, tip.y), Vector2(0, tip.y + t * 1.8), Vector2(w - t * 1.4, tip.y + up)]
		for side: PackedVector2Array in [left, right]:
			kit.quad_flat(Vector3(side[0].x, side[0].y, 0), Vector3(side[1].x, side[1].y, 0), Vector3(side[2].x, side[2].y, 0), Vector3(side[3].x, side[3].y, 0), ink, n)
	return kit.build(false)


## A disc of radius rad centered cy over the origin with a pointer down to tip.
static func _marker(kit: MeshKit, cy: float, rad: float, tip: float, col: Color) -> void:
	_disc(kit, Vector2(0, cy), rad, col)
	var a: float = deg_to_rad(42.0)
	var n: Vector3 = Vector3(0, 0, 1)
	var l: Vector3 = Vector3(-sin(a) * rad, cy - cos(a) * rad, 0)
	var r: Vector3 = Vector3(sin(a) * rad, cy - cos(a) * rad, 0)
	kit.tri(l, Vector3(0, tip, 0), r, n, n, n, col, col, col)
	kit.tri(l, r, Vector3(0, cy, 0), n, n, n, col, col, col)


static func _disc(kit: MeshKit, c: Vector2, rad: float, col: Color) -> void:
	var n: Vector3 = Vector3(0, 0, 1)
	var steps: int = 24
	for i: int in steps:
		var a0: float = TAU * float(i) / float(steps)
		var a1: float = TAU * float(i + 1) / float(steps)
		kit.tri(Vector3(c.x, c.y, 0), Vector3(c.x + cos(a0) * rad, c.y + sin(a0) * rad, 0), Vector3(c.x + cos(a1) * rad, c.y + sin(a1) * rad, 0), n, n, n, col, col, col)
