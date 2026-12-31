# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## The pieces chosen for Cut out (UX 4.18), drawn over the built track: the
## rails and supports of just those pieces again, in bold red and cream
## stripes over everything (shaders/track_span.gdshader), with a frame
## round the track at both ends and a bracket mark over each. Only the
## chosen pieces are built, never the whole track. Pieces under the ground
## are drawn without supports and bed (those would stand on the hill above
## the tunnel). Far out, a striped line of a few pixels runs along the
## span and the marks keep their size on screen. Looks only: it reads the
## park and never changes it.

const SPAN_SHADER: Shader = preload("res://shaders/track_span.gdshader")
const Looks = preload("res://src/models/trains/registry.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrackExtras = preload("res://src/render/track_extras.gd")
const TrackView = preload("res://src/render/track_view.gd")
## The end frame round the track, in the end piece's frame: half width,
## bottom and top (the rails sit about 0.4 m over the frame).
const FRAME_HALF: float = 1.5
const FRAME_LOW: float = -0.6
const FRAME_HIGH: float = 1.9
## Bar half thickness of the frame: ink outside, cream inside.
const BAR: float = 0.14
const BAR_IN: float = 0.06
## The bracket marks stand this far over the end frames, and this big.
const MARK_UP: float = 1.4
const MARK_SCALE: float = 1.7
## The marks are never smaller than this on screen, pixels across.
const MARK_PX: float = 44.0
## A striped line runs along the span under the rails' stripes, so thin
## rails (a junior coaster) read close up too: LINE_NEAR_M across close up,
## and never thinner than LINE_PX on screen far out.
const LINE_PX: float = 9.0
const LINE_NEAR_M: float = 0.5
## The line's own tube, before the shader pushes it out.
const LINE_BASE_M: float = 0.05
## A piece is under the ground when the ground over its middle is this much
## higher than its rail.
const BURIED_M: float = 1.0

## What is shown: the ride and the first and last piece; ride 0 when nothing.
var shown_ride: int = 0
var shown_from: int = -1
var shown_to: int = -1
## Times the overlay mesh was built (a repeated call reuses it).
var builds: int = 0
## The palette for the marks (the park view's).
var style: ModelStyle = ModelStyle.new()

var _key: String = ""
var _rails: MeshInstance3D
var _ends: MeshInstance3D
var _marks: Array[MeshInstance3D] = []
var _line: MeshInstance3D
var _span_mat: ShaderMaterial
var _line_mat: ShaderMaterial
var _end_mat: StandardMaterial3D
var _mark_mat: StandardMaterial3D


func _init() -> void:
	name = "TrackSpan"
	_rails = MeshInstance3D.new()
	_rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rails)
	_ends = MeshInstance3D.new()
	_ends.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ends)
	for i: int in 2:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.scale = Vector3.ONE * MARK_SCALE
		add_child(m)
		_marks.append(m)
	_line = MeshInstance3D.new()
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	visible = false


## Shows pieces from to to (in ride order, either way round) of a ride's
## track. The same span of the same track again only shows it.
func show_span(park: Park, ride_id: int, from: int, to: int, tracks: TrackView = null) -> void:
	var ride: Ride = park.rides.ride(ride_id) if park != null and park.rides != null else null
	if ride == null or ride.track == null or ride.track.segments.is_empty():
		clear()
		return
	var count: int = ride.track.segments.size()
	var a: int = clampi(mini(from, to), 0, count - 1)
	var b: int = clampi(maxi(from, to), 0, count - 1)
	var key: String = "%d|%d|%d|%d|%d|%d|%s" % [ride_id, a, b, ride.track.version, count, park.world.shape_version, ride.train_look]
	shown_ride = ride_id
	shown_from = a
	shown_to = b
	visible = true
	if key == _key:
		return
	_key = key
	builds += 1
	var segs: Array[TrackSegment] = []
	for k: int in range(a, b + 1):
		segs.append(ride.track.segments[k])
	# The ride's own look, as the track view draws it.
	var def: RideDef = ride.track.def if ride.track.def != null else ride.def
	var look: Dictionary = Looks.resolve_ride(def, ride.train_look)
	var kit: MeshKit = MeshKit.new()
	var line: MeshKit = MeshKit.new()
	for seg: TrackSegment in segs:
		var bare: bool = TrackExtras.tips(seg) or _buried(park.world, seg)
		# The track view's own built parts when it has them (cheap).
		var parts: Array = tracks.cached_parts(seg, look) if tracks != null and not bare else []
		if parts.size() < 2:
			parts = TrackLooks.build_segment(seg, look, park.world, bare)
		kit.append_kit(parts[0] as MeshKit)
		kit.append_kit(parts[1] as MeshKit)
		# The line runs at the look's rail height (build_segment() sets it,
		# cached parts do not).
		TrackLooks.build_lock.lock()
		TrackLooks.lift_now = float(look.get("lift", TrackLooks.LIFT))
		_line_along(line, seg)
		TrackLooks.build_lock.unlock()
	_rails.mesh = kit.build(false)
	_rails.material_override = _span_material()
	_line.mesh = line.build(false)
	_line.material_override = _line_material()
	var first: Transform3D = segs[0].frame_at(0.0).orthonormalized()
	var last_seg: TrackSegment = segs[segs.size() - 1]
	var last: Transform3D = last_seg.frame_at(last_seg.length).orthonormalized()
	var ends: MeshKit = MeshKit.new()
	_end_frame(ends, first)
	_end_frame(ends, last)
	_ends.mesh = ends.build(false)
	_ends.material_override = _end_material()
	_marks[0].mesh = _bracket_mesh(true)
	_marks[1].mesh = _bracket_mesh(false)
	_marks[0].position = first * Vector3(0, FRAME_HIGH + MARK_UP, 0)
	_marks[1].position = last * Vector3(0, FRAME_HIGH + MARK_UP, 0)
	for m: MeshInstance3D in _marks:
		m.material_override = _mark_material()


## Sizes the far out parts for the zoom: the camera's pixels per meter.
func set_px_per_m(px: float) -> void:
	if px <= 0.0:
		return
	var grow: float = maxf(LINE_NEAR_M * 0.5, LINE_PX * 0.5 / px) - LINE_BASE_M
	_line.visible = true
	if _line_mat != null:
		_line_mat.set_shader_parameter("grow", grow)
	var sc: float = maxf(MARK_SCALE, MARK_PX / (1.24 * px))
	for m: MeshInstance3D in _marks:
		m.scale = Vector3.ONE * sc


## True when the ground over the middle of a piece is well above its rail:
## in a tunnel.
static func _buried(w: World, seg: TrackSegment) -> bool:
	if w == null:
		return false
	var mid: Vector3 = seg.position_at(seg.length * 0.5)
	return w.ground_at(mid.x, mid.z) > mid.y + BURIED_M


## A thin six sided tube along the rail line of a piece. Its normals point
## out, and the shader pushes it out by "grow", so far out it is a line of
## a few pixels.
func _line_along(kit: MeshKit, seg: TrackSegment) -> void:
	var n: int = maxi(2, ceili(seg.length / 1.0) + 1)
	var rings: Array[PackedVector3Array] = []
	var norms: Array[PackedVector3Array] = []
	for i: int in n:
		var f: Transform3D = TrackLooks.frame(seg, seg.length * float(i) / float(n - 1))
		var ring: PackedVector3Array = PackedVector3Array()
		var nr: PackedVector3Array = PackedVector3Array()
		for j: int in 6:
			var a: float = TAU * float(j) / 6.0
			var d: Vector3 = (f.basis.x * cos(a) + f.basis.y * sin(a)).normalized()
			ring.append(f.origin + d * LINE_BASE_M)
			nr.append(d)
		rings.append(ring)
		norms.append(nr)
	var col: Color = Color.WHITE
	for i: int in n - 1:
		for j: int in 6:
			var j2: int = (j + 1) % 6
			kit.tri(rings[i][j], rings[i + 1][j], rings[i + 1][j2], norms[i][j], norms[i + 1][j], norms[i + 1][j2], col, col, col)
			kit.tri(rings[i][j], rings[i + 1][j2], rings[i][j2], norms[i][j], norms[i + 1][j2], norms[i][j2], col, col, col)


## Hides the overlay. The built mesh stays for a repeat of the same span.
func clear() -> void:
	visible = false
	shown_ride = 0
	shown_from = -1
	shown_to = -1


func is_shown() -> bool:
	return visible and shown_ride != 0


## The overlay's triangles, for tests.
func span_mesh() -> ArrayMesh:
	return _rails.mesh as ArrayMesh


## A square frame round the track at f, across the way it runs: ink bars,
## then cream bars drawn over their middle.
func _end_frame(kit: MeshKit, f: Transform3D) -> void:
	var ink: Color = style.color("ink")
	var cream: Color = style.color("cream")
	for pass_i: int in 2:
		var t: float = BAR if pass_i == 0 else BAR_IN
		var col: Color = ink if pass_i == 0 else cream
		var lo: float = FRAME_LOW
		var hi: float = FRAME_HIGH
		var w: float = FRAME_HALF
		# Bottom, top, left, right.
		_bar(kit, f, Vector3(-w - BAR, lo, 0), Vector3(w + BAR, lo, 0), t, col)
		_bar(kit, f, Vector3(-w - BAR, hi, 0), Vector3(w + BAR, hi, 0), t, col)
		_bar(kit, f, Vector3(-w, lo, 0), Vector3(-w, hi, 0), t, col)
		_bar(kit, f, Vector3(w, lo, 0), Vector3(w, hi, 0), t, col)


static func _bar(kit: MeshKit, f: Transform3D, a: Vector3, b: Vector3, t: float, col: Color) -> void:
	var mid: Vector3 = (a + b) * 0.5
	var half: Vector3 = ((b - a) * 0.5).abs() + Vector3(t, t, t)
	kit.box(f * Transform3D(Basis.IDENTITY, mid), half, col, 0.0)


## A round mark facing the camera: an ink ring, a cream disc and a red
## bracket, opening toward the span ("[" at the first piece, "]" at the last).
func _bracket_mesh(opening: bool) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var n: Vector3 = Vector3(0, 0, 1)
	var rings: Array = [[0.62, style.color("ink")], [0.5, style.color("cream")]]
	for ring: Array in rings:
		var r: float = float(ring[0])
		var col: Color = ring[1]
		for i: int in 20:
			var a0: float = TAU * float(i) / 20.0
			var a1: float = TAU * float(i + 1) / 20.0
			kit.tri(Vector3.ZERO, Vector3(cos(a0) * r, sin(a0) * r, 0), Vector3(cos(a1) * r, sin(a1) * r, 0), n, n, n, col, col, col)
	var red: Color = style.color("red")
	var s: float = -1.0 if opening else 1.0
	# The upright and its two feet.
	kit.quad_flat(Vector3(s * 0.12 - 0.07, -0.34, 0), Vector3(s * 0.12 + 0.07, -0.34, 0), Vector3(s * 0.12 + 0.07, 0.34, 0), Vector3(s * 0.12 - 0.07, 0.34, 0), red, n)
	for y: float in [-0.34, 0.34]:
		var x0: float = s * 0.12
		var x1: float = s * 0.12 - s * 0.22
		kit.quad_flat(Vector3(minf(x0, x1) - 0.07, y - 0.07, 0), Vector3(maxf(x0, x1) + 0.07, y - 0.07, 0), Vector3(maxf(x0, x1) + 0.07, y + 0.07, 0), Vector3(minf(x0, x1) - 0.07, y + 0.07, 0), red, n)
	return kit.build(false)


func _span_material() -> ShaderMaterial:
	if _span_mat == null:
		_span_mat = ShaderMaterial.new()
		_span_mat.shader = SPAN_SHADER
		_span_mat.set_shader_parameter("red", _v3(ModelStyle.lin("red")))
		_span_mat.set_shader_parameter("cream", _v3(ModelStyle.lin("cream")))
		_span_mat.set_shader_parameter("ink", _v3(ModelStyle.lin("ink")))
		_span_mat.render_priority = 1
	return _span_mat


func _line_material() -> ShaderMaterial:
	if _line_mat == null:
		_line_mat = _span_material().duplicate() as ShaderMaterial
		_line_mat.set_shader_parameter("grow", LINE_NEAR_M * 0.5 - LINE_BASE_M)
		# Drawn first: the rails' stripes go over it.
		_line_mat.render_priority = 0
	return _line_mat


func _end_material() -> StandardMaterial3D:
	if _end_mat == null:
		_end_mat = _flat_material(2)
	return _end_mat


func _mark_material() -> StandardMaterial3D:
	if _mark_mat == null:
		_mark_mat = _flat_material(3)
		_mark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_mark_mat.billboard_keep_scale = true
	return _mark_mat


static func _flat_material(priority: int) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = priority
	return m


static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)
