# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## What a coaster's track does beyond carrying trains, drawn by the track
## view (src/render/track_view.gd), which owns this node:
## - Track effects (FEATURES F20): water jets, fog, confetti, light rings and
##   sound boxes on single pieces. Each has a small fixture by the track,
##   built again when TrackRide.fx_version changes. It goes off when a train
##   comes onto its piece: the bits are written once into one MultiMesh for
##   the whole park and fly in the shader (shaders/track_fx.gdshader). Light
##   rings light up in a running wave round the train. Far out nothing shows,
##   and a piece the ground covers shows nothing.
## - Tipping pieces (the piece family "tilt"): the piece is its own mesh,
##   turned by TrackRide.tip_transform(), in a frame with a hinge and two
##   hydraulic arms that follow it.
## - Seats: seat_turn() puts the turn of seats that face back
##   (TrackRide.backwards()) and seats that turn head over heels
##   (TrackRide.seat_angle()) on a car, for the cars, the riders and the ride
##   camera alike.
## Reads the simulation, never changes it. Effects go off from the trains'
## places alone, so the same park shows the same effects.

const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrackPaint = preload("res://src/models/trains/track_paint.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")
const CoasterExtras = preload("res://src/render/coaster_extras.gd")
const FX_SHADER: Shader = preload("res://shaders/track_fx.gdshader")
const RING_SHADER: Shader = preload("res://shaders/track_ring.gdshader")

## Bits in flight at once in the whole park; the oldest give way.
const BITS_MAX: int = 3072
## Bits per effect going off.
const JET_BITS: int = 140
const FOG_BITS: int = 48
const CONFETTI_BITS: int = 180
const SOUND_BITS: int = 6
## Seconds an effect's bits fly, the longest of each kind (the shader's
## timings), so the view knows when the sky is clear.
const FLY_S: PackedFloat32Array = [0.0, 2.3, 4.0, 3.0, 0.0, 3.6]
## Light rings: meters apart, ring radius and tube, how far round the train
## the wave reaches, and how low they glow at night with no train.
const RING_STEP: float = 1.5
const RING_RADIUS: float = 1.7
const RING_TUBE: float = 0.08
const RING_WAVE_M: float = 6.0
const RING_NIGHT: float = 0.22
## A piece counts as covered when the ground at its middle is this far over
## its rail.
const COVER_M: float = 0.5
## An effect goes off this long before the front of a train gets to its
## piece (between LEAD_MIN_M and LEAD_MAX_M ahead), so the riders see the
## water arch or the cloud form ahead of them and go through it.
const LEAD_S: float = 0.8
const LEAD_MIN_M: float = 2.0
const LEAD_MAX_M: float = 20.0
## The fixtures' colors.
const STEEL: String = "steel"
const DARK: String = "steel_dark"
## Where a seat turns head over heels: this high over the rail.
const SEAT_PIVOT: float = 0.7
## The ride camera turns about this much of the seat's turn (none with
## Reduce motion), and never more than CAM_SEAT_MAX radians: free seats can
## keep flipping right over on the flat after a drop, and the horizon has to
## stay in view.
const CAM_SEAT: float = 0.5
const CAM_SEAT_MAX: float = 0.4
## Tipping piece: the frame's towers stand this far out from the rail and
## rise this high over the hinge; the arms hold the piece this far along.
const TIP_SIDE: float = 1.45
const TIP_RISE: float = 3.2
const TIP_HOLD: float = 0.55

var park: Park
var style: ModelStyle


class _Fx:
	var seg: int = 0
	var kind: int = 0
	var a: float = 0.0
	var b: float = 0.0
	var frame: Transform3D = Transform3D.IDENTITY
	var covered: bool = false
	var inside: bool = false
	var shots: int = 0
	var rings: PackedInt32Array = PackedInt32Array()


class _Tip:
	var seg: int = 0
	var piece: MeshInstance3D
	var plain: MeshInstance3D
	## The hinge's frame (the piece's first point), the arms' fixed ends and
	## where they hold the piece drawn flat.
	var hinge: Transform3D = Transform3D.IDENTITY
	var bases: PackedVector3Array = PackedVector3Array()
	var holds: PackedVector3Array = PackedVector3Array()
	var outer: Array[MeshInstance3D] = []
	var rods: Array[MeshInstance3D] = []


class _Ride:
	var fx_version: int = -1
	var version: int = -1
	var fixtures: MeshInstance3D
	var fx: Array[_Fx] = []
	var tips: Array[_Tip] = []
	var tip_node: Node3D
	var primed: bool = false


var _rides: Dictionary[int, _Ride] = {}
var _bits: MultiMeshInstance3D
var _bit_mat: ShaderMaterial
var _next_bit: int = 0
## Bits written since the clock last started over: only these are drawn,
## so a bit from before never flies again on the new clock.
var _high: int = 0
var _clear_at: float = -1.0
var _epoch: float = 0.0
var _rings: MultiMeshInstance3D
var _ring_mat: ShaderMaterial
var _ring_xfs: Array[Transform3D] = []
var _ring_cols: PackedColorArray = PackedColorArray()
var _ring_d: PackedFloat32Array = PackedFloat32Array()
var _rings_dirty: bool = false
var _rod_mesh: ArrayMesh
var _tube_mesh: ArrayMesh
## Track lights and the better ride camera (FEATURES F27), drawn by coaster_extras.gd.
var _coaster: CoasterExtras = CoasterExtras.new()


func _init() -> void:
	name = "TrackExtras"
	_bit_mat = ShaderMaterial.new()
	_bit_mat.shader = FX_SHADER
	_bits = MultiMeshInstance3D.new()
	_bits.name = "EffectBits"
	_bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bits.material_override = _bit_mat
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _bit_quad()
	mm.instance_count = BITS_MAX
	mm.visible_instance_count = 0
	_bits.multimesh = mm
	# The bits fly far from their instances' places: never culled.
	_bits.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	_bits.visible = false
	add_child(_bits)
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = RING_SHADER
	_rings = MultiMeshInstance3D.new()
	_rings.name = "LightRings"
	_rings.material_override = _ring_mat
	_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rings)


func setup(p: Park, s: ModelStyle) -> void:
	park = p
	style = s
	_coaster.setup(s)


## Per ride and frame, from the track view. far: zoomed far out (TrackFar's
## far level); now the game seconds, fraction the tick fraction.
func update_ride(id: int, ride: Ride, look: Dictionary, far: bool, now: float, fraction: float, node: Node3D) -> void:
	var track: TrackRide = ride.track
	_coaster.update_ride(id, ride, look, far, now, fraction, node)
	var r: _Ride = _rides.get(id)
	if r == null:
		r = _Ride.new()
		_rides[id] = r
	if r.fx_version != track.fx_version or r.version != track.version:
		_build_fx(r, ride, look, node)
		r.fx_version = track.fx_version
		r.version = track.version
	if r.fixtures != null:
		r.fixtures.visible = not far
	for tip: _Tip in r.tips:
		_pose_tip(tip, track, fraction)
	if r.fx.is_empty():
		return
	var total: float = track.length()
	var spans: Array[Vector2] = []
	var leads: Array[Vector2] = []
	for t: int in track.trains.size():
		var train: TrackTrain = track.trains[t]
		var front: float = train.front
		if not train.frozen and train.phase != TrackTrain.Phase.STATION:
			front += train.speed * TrackRide.TICK * clampf(fraction, 0.0, 1.0)
		spans.append(Vector2(front - track.train_length(), front))
		var lead: float = 0.0
		if train.phase != TrackTrain.Phase.STATION:
			lead = clampf(absf(train.speed) * LEAD_S, LEAD_MIN_M, LEAD_MAX_M)
		leads.append(Vector2(front - track.train_length(), front + lead))
	for f: _Fx in r.fx:
		if f.covered:
			continue
		var inside: bool = false
		for s: Vector2 in leads:
			if _overlaps(s, f.a, f.b, total):
				inside = true
				break
		if inside and not f.inside and r.primed and not far and f.kind != TrackSegment.FX_RINGS:
			_fire(f, ride, look, now)
		f.inside = inside
		if f.kind == TrackSegment.FX_RINGS:
			_light_rings(f, spans, total, now, far)
	r.primed = true


## Once per frame after every ride: the shader's clock and the rings.
func end_frame(now: float) -> void:
	_coaster.end_frame(now)
	var night: float = ModelStyle.night()
	if _bits.visible and now > _clear_at:
		_bits.visible = false
		_bits.multimesh.visible_instance_count = 0
	_bit_mat.set_shader_parameter("now", now - _epoch)
	_bit_mat.set_shader_parameter("night", night)
	_bit_mat.set_shader_parameter("motion", ModelStyle.motion())
	_ring_mat.set_shader_parameter("night", night)
	if _rings_dirty:
		_rings_dirty = false
		_write_rings()
	elif _rings.multimesh != null:
		var mm: MultiMesh = _rings.multimesh
		for i: int in mini(_ring_cols.size(), mm.instance_count):
			mm.set_instance_color(i, _ring_cols[i])


## A ride is gone.
func drop(id: int) -> void:
	_coaster.drop(id)
	var r: _Ride = _rides.get(id)
	if r == null:
		return
	_clear(r)
	build_tips(id, null, [], null, null)
	_rides.erase(id)


## True when the piece at this index tips (drawn by this node, not merged
## into the ride's track mesh).
static func tips(seg: TrackSegment) -> bool:
	if seg.piece == "tilt_drop":
		return true
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	return p != null and p.family == "tilt"


## The car's transform with its seats turned: half round for riders who face
## back, and head over heels about the side axis by seat_angle(). A share
## under 1 is for the ride camera (CAM_SEAT, or 0 with Reduce motion): it
## turns share x sin(angle), at most CAM_SEAT_MAX, which is about share of a
## small turn and goes smoothly back to level as a seat flips right over.
static func seat_turn(xf: Transform3D, track: TrackRide, t: int, c: int, fraction: float, share: float = 1.0) -> Transform3D:
	if track == null:
		return xf
	var a: float = track.seat_angle(t, c, fraction)
	if share < 1.0:
		a = clampf(share * sin(a), -CAM_SEAT_MAX, CAM_SEAT_MAX)
	if a != 0.0:
		# About the car frame's own side axis (basis.x), as the simulation
		# gives it, round a point over the rail.
		var pivot: Vector3 = Vector3(0.0, SEAT_PIVOT, 0.0)
		xf = xf * Transform3D(Basis.IDENTITY, pivot) * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)
	if track.backwards():
		xf = xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	return xf


# Effects ----------------------------------------------------------------------

func _build_fx(r: _Ride, ride: Ride, look: Dictionary, node: Node3D) -> void:
	_clear(r)
	var track: TrackRide = ride.track
	var kit: MeshKit = MeshKit.new()
	var hang: bool = Looks.hangs(look)
	var w: World = park.world if park != null else null
	for i: int in track.segments.size():
		var seg: TrackSegment = track.segments[i]
		if seg.fx == TrackSegment.FX_NONE or seg.length <= 0.0:
			continue
		var f: _Fx = _Fx.new()
		f.seg = i
		f.kind = seg.fx
		f.a = track.segment_start(i)
		f.b = f.a + seg.length
		f.frame = seg.frame_at(seg.length * 0.5).orthonormalized()
		if w != null:
			f.covered = w.ground_at(f.frame.origin.x, f.frame.origin.z) > f.frame.origin.y + COVER_M
		r.fx.append(f)
		if f.covered:
			continue
		match f.kind:
			TrackSegment.FX_JETS:
				_jet_fixture(kit, seg, hang)
			TrackSegment.FX_FOG:
				_fog_fixture(kit, seg, hang)
			TrackSegment.FX_CONFETTI:
				_confetti_fixture(kit, seg, hang)
			TrackSegment.FX_RINGS:
				_ring_fixture(kit, f, seg, hang, look, r.fx.size())
			TrackSegment.FX_SOUND:
				_sound_fixture(kit, seg, hang)
	if kit.tri_count() > 0:
		r.fixtures = MeshInstance3D.new()
		r.fixtures.name = "EffectFixtures"
		r.fixtures.mesh = kit.build()
		r.fixtures.material_override = style.material() if style != null else ModelStyle.shared("solid")
		node.add_child(r.fixtures)
	r.primed = false


func _clear(r: _Ride) -> void:
	if r.fixtures != null:
		r.fixtures.queue_free()
		r.fixtures = null
	for f: _Fx in r.fx:
		if not f.rings.is_empty():
			_rings_dirty = true
	r.fx.clear()
	if _rings_dirty:
		_gather_rings()


## The two rails' sides of a piece's frame and the way down to the ground
## side of the track (up for hanging trains, whose track is above them).
static func _sides(f: Transform3D, hang: bool) -> Array[Vector3]:
	var out: Array[Vector3] = [f.basis.x.normalized(), f.basis.y.normalized() * (-1.0 if hang else 1.0)]
	return out


func _jet_fixture(kit: MeshKit, seg: TrackSegment, hang: bool) -> void:
	var steel: Color = ModelStyle.metal(Palette.color(STEEL))
	var blue: Color = ModelStyle.gloss(Palette.color("sky"))
	var f: Transform3D = seg.frame_at(seg.length * 0.5).orthonormalized()
	var su: Array[Vector3] = _sides(f, hang)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = f.origin + su[0] * side * 1.45 - su[1] * 0.35
		var tip: Vector3 = foot + su[1] * 0.55 - su[0] * side * 0.12
		kit.cylinder(foot, tip, 0.07, 0.05, 8, steel)
		kit.cylinder(tip, tip + (su[1] * 0.12 - su[0] * side * 0.1), 0.05, 0.035, 8, blue)
		kit.cylinder(f.origin + su[0] * side * 0.4 - su[1] * 0.35, foot, 0.035, 0.035, 6, steel)


func _fog_fixture(kit: MeshKit, seg: TrackSegment, hang: bool) -> void:
	var dark: Color = ModelStyle.gloss(Palette.color(DARK))
	var grille: Color = ModelStyle.metal(Palette.color(STEEL))
	for at: float in [0.3, 0.7]:
		var f: Transform3D = seg.frame_at(seg.length * at).orthonormalized()
		var su: Array[Vector3] = _sides(f, hang)
		for side: float in [-1.0, 1.0]:
			var c: Vector3 = f.origin + su[0] * side * 1.3 - su[1] * 0.3
			var b: Basis = Basis(su[0], su[1], su[0].cross(su[1]))
			kit.box(Transform3D(b, c), Vector3(0.22, 0.16, 0.3), dark)
			for k: int in 3:
				kit.box(Transform3D(b, c + su[1] * 0.17 + b.z * (float(k) - 1.0) * 0.18), Vector3(0.18, 0.012, 0.04), grille, 0.0)


func _confetti_fixture(kit: MeshKit, seg: TrackSegment, hang: bool) -> void:
	var steel: Color = ModelStyle.metal(Palette.color(STEEL))
	var f: Transform3D = seg.frame_at(seg.length * 0.5).orthonormalized()
	var su: Array[Vector3] = _sides(f, hang)
	var cols: Array[Color] = [ModelStyle.gloss(Palette.color("pink")), ModelStyle.gloss(Palette.color("gold"))]
	for k: int in 2:
		var side: float = -1.0 if k == 0 else 1.0
		var foot: Vector3 = f.origin + su[0] * side * 1.4 - su[1] * 0.3
		var mouth: Vector3 = foot + su[1] * 0.6 + su[0] * side * 0.2
		kit.cylinder(foot - su[1] * 0.1, foot + su[1] * 0.1, 0.18, 0.18, 10, steel)
		kit.cylinder(foot, mouth, 0.13, 0.17, 10, cols[k])
		kit.torus(Transform3D(Basis(su[0], su[1], su[0].cross(su[1])), mouth), 0.17, 0.03, steel, 10, 5)


func _sound_fixture(kit: MeshKit, seg: TrackSegment, hang: bool) -> void:
	var dark: Color = ModelStyle.gloss(Palette.color(DARK))
	var cone: Color = ModelStyle.matte(Color(0.05, 0.05, 0.06))
	var gold: Color = ModelStyle.metal(Palette.color("gold"))
	var f: Transform3D = seg.frame_at(seg.length * 0.5).orthonormalized()
	var su: Array[Vector3] = _sides(f, hang)
	var c: Vector3 = f.origin + su[0] * 1.5 - su[1] * 0.1
	var face: Vector3 = -su[0]
	var b: Basis = Basis(su[1].cross(face), su[1], -face)
	kit.box(Transform3D(b, c), Vector3(0.3, 0.42, 0.26), dark)
	for y: float in [0.15, -0.18]:
		var at: Vector3 = c + su[1] * y + face * 0.26
		kit.cylinder(at - face * 0.02, at + face * 0.03, 0.15 if y < 0.0 else 0.09, 0.15 if y < 0.0 else 0.09, 12, gold)
		kit.cylinder(at + face * 0.03, at + face * 0.05, 0.11 if y < 0.0 else 0.06, 0.05, 12, cone)
	kit.cylinder(c - su[1] * 0.42, f.origin - su[1] * 0.6 + su[0] * 1.5, 0.04, 0.04, 6, gold)


func _ring_fixture(kit: MeshKit, f: _Fx, seg: TrackSegment, hang: bool, look: Dictionary, count: int) -> void:
	var steel: Color = ModelStyle.metal(Palette.color(STEEL))
	var n: int = maxi(2, int(floor(seg.length / RING_STEP)) + 1)
	var colors: Array[Color] = [look.get("rail", Color(1.0, 0.4, 0.2)) as Color, look.get("train_color", Color(0.3, 0.6, 1.0)) as Color]
	for k: int in n:
		var d: float = seg.length * (float(k) + 0.5) / float(n)
		var fr: Transform3D = seg.frame_at(d).orthonormalized()
		var su: Array[Vector3] = _sides(fr, hang)
		var center: Vector3 = fr.origin + su[1] * 0.85
		var b: Basis = Basis(fr.basis.x, -fr.basis.z, fr.basis.y)
		_ring_xfs.append(Transform3D(b.scaled(Vector3.ONE * RING_RADIUS), center))
		var col: Color = colors[(k + count) % 2]
		col = Color(minf(col.r * 1.2 + 0.15, 1.0), minf(col.g * 1.2 + 0.15, 1.0), minf(col.b * 1.2 + 0.15, 1.0), 0.0)
		_ring_cols.append(col)
		_ring_d.append(f.a + d)
		f.rings.append(_ring_xfs.size() - 1)
		# Two brackets from the ring's foot to the ties.
		for side: float in [-1.0, 1.0]:
			var on_ring: Vector3 = center + (su[0] * side * 0.7 - su[1] * 0.85).normalized() * RING_RADIUS
			kit.cylinder(fr.origin + su[0] * side * 0.45 - su[1] * 0.25, on_ring, 0.035, 0.035, 6, steel)
	_rings_dirty = true


## The ring table again from every ride's light tunnels, after one went.
func _gather_rings() -> void:
	var xfs: Array[Transform3D] = []
	var cols: PackedColorArray = PackedColorArray()
	var ds: PackedFloat32Array = PackedFloat32Array()
	for id: int in _rides:
		for f: _Fx in _rides[id].fx:
			var fresh: PackedInt32Array = PackedInt32Array()
			for i: int in f.rings:
				if i < _ring_xfs.size():
					xfs.append(_ring_xfs[i])
					cols.append(_ring_cols[i])
					ds.append(_ring_d[i])
					fresh.append(xfs.size() - 1)
			f.rings = fresh
	_ring_xfs = xfs
	_ring_cols = cols
	_ring_d = ds


func _write_rings() -> void:
	if _ring_xfs.is_empty():
		_rings.multimesh = null
		return
	if _tube_mesh == null:
		var kit: MeshKit = MeshKit.new()
		kit.torus(Transform3D.IDENTITY, 1.0, RING_TUBE / RING_RADIUS, Color(1, 1, 1, 1), 20, 6)
		_tube_mesh = kit.build(false)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _tube_mesh
	mm.instance_count = _ring_xfs.size()
	for i: int in _ring_xfs.size():
		mm.set_instance_transform(i, _ring_xfs[i])
		mm.set_instance_color(i, _ring_cols[i])
	_rings.multimesh = mm


## How lit each ring of a light tunnel is: a wave that runs along with each
## train, brightest round it and fading over RING_WAVE_M; a low glow at
## night with no train near; nothing far out.
func _light_rings(f: _Fx, spans: Array[Vector2], total: float, now: float, far: bool) -> void:
	var night: float = ModelStyle.night()
	for i: int in f.rings:
		if i >= _ring_d.size():
			continue
		var d: float = _ring_d[i]
		var lit: float = 0.0
		if not far:
			for s: Vector2 in spans:
				var gap: float = _gap(s, d, total)
				if gap < RING_WAVE_M:
					var near: float = 1.0 - gap / RING_WAVE_M
					var wave: float = 0.55 + 0.45 * sin(d * 1.9 - now * 16.0 * ModelStyle.motion())
					lit = maxf(lit, near * near * wave)
			lit = maxf(lit, RING_NIGHT * night)
		var c: Color = _ring_cols[i]
		c.a = clampf(lit, 0.0, 1.0)
		_ring_cols[i] = c
	_rings.visible = not far


## How far the distance d is from a train's span, 0 inside it, the whole
## way round on a closed track.
static func _gap(s: Vector2, d: float, total: float) -> float:
	var best: float = INF
	for shift: float in [-total, 0.0, total] if total > 0.0 else [0.0]:
		var x: float = d + shift
		var g: float = 0.0 if x >= s.x and x <= s.y else minf(absf(x - s.x), absf(x - s.y))
		best = minf(best, g)
	return best


static func _overlaps(s: Vector2, a: float, b: float, total: float) -> bool:
	for shift: float in [-total, 0.0, total] if total > 0.0 else [0.0]:
		if s.y + shift >= a and s.x + shift <= b:
			return true
	return false


## Writes an effect's bits into the park's MultiMesh, from the piece and how
## many times it went off (the same park, the same bits).
func _fire(f: _Fx, ride: Ride, look: Dictionary, now: float) -> void:
	var count: int = 0
	match f.kind:
		TrackSegment.FX_JETS:
			count = JET_BITS
		TrackSegment.FX_FOG:
			count = FOG_BITS
		TrackSegment.FX_CONFETTI:
			count = CONFETTI_BITS
		TrackSegment.FX_SOUND:
			count = SOUND_BITS
	if count <= 0:
		return
	if not _bits.visible:
		# Nothing flies: the clock starts over here, so the times stay
		# small and precise in 32 bit floats.
		_epoch = now
		_next_bit = 0
		_high = 0
	f.shots += 1
	var seg: TrackSegment = ride.track.segments[f.seg]
	var hang: bool = Looks.hangs(look)
	var colors: Array[Color] = _confetti_colors(ride, look)
	var water: Color = Color(0.55, 0.8, 1.0)
	var fog: Color = Color(0.93, 0.95, 1.0)
	var gold: Color = Palette.color("gold")
	var mm: MultiMesh = _bits.multimesh
	var t0: float = now - _epoch
	for k: int in count:
		var u: float = float(k) / float(count)
		var h: float = fposmod(sin(float(f.seg) * 12.9898 + float(f.shots) * 78.233 + float(k) * 37.719) * 43758.547, 1.0)
		var along: float = 0.5
		var col: Color = water
		match f.kind:
			TrackSegment.FX_FOG:
				along = fposmod(h * 7.31, 1.0)
				col = fog
			TrackSegment.FX_CONFETTI:
				col = colors[k % colors.size()]
			TrackSegment.FX_SOUND:
				col = gold
			TrackSegment.FX_JETS:
				# From the two nozzles in the middle (_jet_fixture), so each
				# reads as one arch of water.
				along = 0.5
		var fr: Transform3D = seg.frame_at(seg.length * along).orthonormalized()
		if hang:
			# Under hanging track the riders are below: the bits work there.
			fr.origin -= fr.basis.y * 2.2
		if f.kind == TrackSegment.FX_SOUND:
			fr.origin += fr.basis.x * 1.5 + fr.basis.y * 0.1
		var i: int = _next_bit
		_next_bit = (_next_bit + 1) % BITS_MAX
		_high = maxi(_high, i + 1)
		mm.set_instance_transform(i, fr)
		mm.set_instance_color(i, col)
		mm.set_instance_custom_data(i, Color(t0, float(f.kind), h, u))
	mm.visible_instance_count = _high
	_bits.visible = true
	_clear_at = maxf(_clear_at, now + FLY_S[f.kind] + 0.2)


## Confetti in the ride's player colors (F1), else the look's own.
static func _confetti_colors(ride: Ride, look: Dictionary) -> Array[Color]:
	var out: Array[Color] = []
	var palette: PackedVector3Array = ModelStyle.paint_colors()
	for slot: int in ride.paint.size():
		var p: int = ride.paint[slot]
		if p >= 0 and p < palette.size():
			out.append(Color(palette[p].x, palette[p].y, palette[p].z))
	if out.is_empty():
		for key: String in ["rail", "support", "train_color"]:
			out.append(look.get(key, Color.WHITE) as Color)
	out.append(Color(1.0, 1.0, 1.0))
	return out


static func _bit_quad() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	var uvs: PackedVector2Array = PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


# Tipping pieces -----------------------------------------------------------------

## The tipping pieces of a ride, built by the track view: [index, solid kit,
## plain kit] each. The frame (towers, hinge, the arms' fixed ends) goes in
## the solid kit given, which stands still, in the look's support color.
func build_tips(id: int, track: TrackRide, parts: Array, frame_kit: MeshKit, node: Node3D, look: Dictionary = {}) -> void:
	var r: _Ride = _rides.get(id)
	if r == null:
		r = _Ride.new()
		_rides[id] = r
	for tip: _Tip in r.tips:
		tip.piece.queue_free()
		tip.plain.queue_free()
		for m: MeshInstance3D in tip.outer + tip.rods:
			m.queue_free()
	r.tips.clear()
	if parts.is_empty() or track == null:
		return
	var steel: Color = ModelStyle.gloss(look.get("support", Palette.color(STEEL)) as Color)
	var dark: Color = ModelStyle.gloss(Palette.color(DARK))
	var yellow: Color = ModelStyle.gloss(Palette.color("sun"))
	var w: World = park.world if park != null else null
	for p: Array in parts:
		var i: int = int(p[0])
		var seg: TrackSegment = track.segments[i]
		var tip: _Tip = _Tip.new()
		tip.seg = i
		tip.piece = MeshInstance3D.new()
		tip.piece.mesh = (p[1] as MeshKit).build() if (p[1] as MeshKit).tri_count() > 0 else null
		tip.piece.material_override = style.material()
		node.add_child(tip.piece)
		tip.plain = MeshInstance3D.new()
		tip.plain.mesh = (p[2] as MeshKit).build(false) if (p[2] as MeshKit).tri_count() > 0 else null
		tip.plain.material_override = style.material_plain()
		node.add_child(tip.plain)
		var h: Transform3D = seg.frame_at(0.0).orthonormalized()
		tip.hinge = h
		var x: Vector3 = h.basis.x.normalized()
		var up: Vector3 = Vector3.UP
		var hold: Vector3 = seg.frame_at(seg.length * TIP_HOLD).origin
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = h.origin + x * side * TIP_SIDE
			var ground: float = w.ground_at(at.x, at.z) if w != null else at.y - 6.0
			var top: Vector3 = at + up * TIP_RISE
			# A tower from the ground past the hinge, braced, with the hinge
			# drum and a cross beam over the track at the top.
			frame_kit.box(Transform3D(Basis.IDENTITY, Vector3(at.x, (ground + top.y) * 0.5, at.z)), Vector3(0.32, (top.y - ground) * 0.5, 0.32), steel)
			frame_kit.box(Transform3D(Basis.IDENTITY, Vector3(at.x, ground + 0.15, at.z)), Vector3(0.4, 0.15, 0.4), dark)
			frame_kit.cylinder(at - x * side * 0.25, at + x * side * 0.3, 0.3, 0.3, 14, dark)
			frame_kit.cylinder(h.origin + x * side * 0.55, at, 0.09, 0.09, 10, steel)
			# A brace back to the ground behind the hinge.
			var back: Vector3 = h.basis.z.normalized()
			back = Vector3(back.x, 0.0, back.z).normalized() if Vector3(back.x, 0.0, back.z).length_squared() > 0.01 else Vector3.BACK
			var brace_foot: Vector3 = Vector3(at.x, ground, at.z) + back * maxf(1.5, (top.y - ground) * 0.35)
			frame_kit.cylinder(brace_foot, top - up * 0.3, 0.1, 0.1, 8, steel)
			tip.bases.append(top + x * side * 0.05)
			tip.holds.append(hold + x * side * TIP_SIDE)
			# The arm: a yellow cylinder from the tower top and a bright rod
			# out of it to the piece.
			var outer: MeshInstance3D = MeshInstance3D.new()
			outer.mesh = _tube(yellow, 0.22)
			outer.material_override = style.material()
			node.add_child(outer)
			tip.outer.append(outer)
			var rod: MeshInstance3D = MeshInstance3D.new()
			rod.mesh = _rod()
			rod.material_override = style.material()
			node.add_child(rod)
			tip.rods.append(rod)
		frame_kit.box(Transform3D(Basis(x, up, x.cross(up)), h.origin + up * TIP_RISE), Vector3(TIP_SIDE + 0.15, 0.16, 0.16), steel)
		# Lugs on the piece where the arms hold it.
		for side: float in [-1.0, 1.0]:
			(p[1] as MeshKit).cylinder(hold + x * side * 0.4, hold + x * side * (TIP_SIDE + 0.1), 0.08, 0.08, 8, steel)
		tip.piece.mesh = (p[1] as MeshKit).build() if (p[1] as MeshKit).tri_count() > 0 else null
		r.tips.append(tip)


func _pose_tip(tip: _Tip, track: TrackRide, fraction: float) -> void:
	var turn: Transform3D = track.tip_transform(tip.seg, fraction)
	tip.piece.transform = turn
	tip.plain.transform = turn
	for k: int in tip.bases.size():
		var base: Vector3 = tip.bases[k]
		var hold: Vector3 = turn * tip.holds[k]
		var span: float = base.distance_to(hold)
		if span < 0.01:
			continue
		# The cylinder keeps its length; the rod slides out of it.
		var case_len: float = minf(span, maxf(1.2, base.distance_to(tip.holds[k]) * 0.6))
		tip.outer[k].transform = _along(base, hold, case_len)
		tip.rods[k].transform = _along(hold, base, maxf(0.1, span - case_len * 0.5))


## A unit mesh along +y from 0 to 1 placed from a toward b, length long.
static func _along(a: Vector3, b: Vector3, length: float) -> Transform3D:
	var dir: Vector3 = (b - a).normalized()
	var side: Vector3 = dir.cross(Vector3.UP)
	if side.length_squared() < 1e-6:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var fwd: Vector3 = side.cross(dir).normalized()
	return Transform3D(Basis(side, dir * length, fwd), a)


func _tube(col: Color, r: float) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(Vector3.ZERO, Vector3.UP, r, r, 10, col)
	return kit.build()


func _rod() -> ArrayMesh:
	if _rod_mesh == null:
		var kit: MeshKit = MeshKit.new()
		kit.cylinder(Vector3.ZERO, Vector3.UP, 0.11, 0.11, 8, ModelStyle.metal(Color(0.85, 0.87, 0.9)))
		_rod_mesh = kit.build()
	return _rod_mesh
