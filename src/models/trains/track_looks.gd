# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Track geometry for every track look: rails, spine, ties, troughs, the lift
## chain with its catwalk, brakes, launch fins, the photo camera and the
## supports. One segment at a time, so the track view can cache segments.
##
## Frames: the simulation's rail frame lifted by LIFT along its up, x right,
## y up, -z the way trains run. Cars ride the same lifted frame, except that
## hanging cars hang TrainCars.HANG below it. For a hanging type the
## simulation's line is the rail itself, raised over the station platform.

const Palette = preload("res://src/models/trains/train_palette.gd")
const Station = preload("res://src/models/trains/station_house.gd")
const Shapes = preload("res://src/models/trains/shapes.gd")
const RideTracks = preload("res://src/models/trains/ride_tracks.gd")
const Registry = preload("res://src/models/trains/registry.gd")
const LeanKit = preload("res://src/models/trains/lean_kit.gd")

const STEP: float = 0.8
const GAUGE: float = 0.55
const LIFT: float = 0.42
## Inverted track: rail height above the drawn frame. The rail is the
## simulation's line, so 0; kept as a name for the parts placed from it.
const HANG: float = 0.0
## Track whose underside is this close to the ground gets a gravel bed.
const BED_GAP: float = 0.6
const BED_HALF: float = 0.95


## How far the segment being built is lifted (the look's "lift"). Set by
## build_segment. Every build that sets it holds build_lock, so the design
## pictures (UiThumbs) may build track on a worker while the park builds its
## own on the main thread. The lock is reentrant.
static var lift_now: float = LIFT
static var build_lock: Mutex = Mutex.new()


## The drawn frame at a distance along a segment.
static func frame(seg: TrackSegment, d: float) -> Transform3D:
	var f: Transform3D = seg.frame_at(d)
	f = f.orthonormalized()
	f.origin += f.basis.y * lift_now
	return f


## Triangles for one segment: [main kit, small parts kit].
## bare: no supports and no bed (a tipping piece, which stands in its own
## frame). lean: the shadow only copy (LeanKit), the same shapes with far
## fewer triangles.
static func build_segment(seg: TrackSegment, look: Dictionary, world: World, bare: bool = false, lean: bool = false) -> Array:
	build_lock.lock()
	var out: Array = _build_segment(seg, look, world, bare, lean)
	build_lock.unlock()
	return out


static func _build_segment(seg: TrackSegment, look: Dictionary, world: World, bare: bool, lean: bool) -> Array:
	var solid: MeshKit = LeanKit.new() if lean else MeshKit.new()
	var plain: MeshKit = LeanKit.new() if lean else MeshKit.new()
	lift_now = float(look.get("lift", LIFT))
	var length: float = maxf(seg.length, 0.01)
	var n: int = maxi(2, ceili(length / STEP) + 1)
	var frames: Array[Transform3D] = []
	for i: int in n:
		frames.append(frame(seg, length * float(i) / float(n - 1)))
	var kind: String = str(look.get("track", "steel_tube"))
	match kind:
		"wood":
			_wood(solid, plain, seg, frames, look)
		"mine":
			_mine(solid, plain, seg, frames, look)
		"mouse":
			_mouse(solid, plain, seg, frames, look)
		"inverted":
			_inverted(solid, plain, seg, frames, look)
		"bobsled":
			_bobsled(solid, plain, seg, frames, look)
		"flume":
			_flume(solid, plain, seg, frames, look)
		"hybrid":
			_hybrid(solid, plain, seg, frames, look)
		"launch":
			_launch(solid, plain, seg, frames, look)
		_:
			var pack: GDScript = Registry.pack_of_track(kind)
			if pack != null:
				pack.call("build_track", kind, solid, plain, seg, frames, look)
			elif RideTracks.handles(kind):
				RideTracks.build(kind, solid, plain, seg, frames, look)
			else:
				_steel(solid, plain, seg, frames, look)
	var top: float = HANG if kind == "inverted" else 0.0
	var packed: Dictionary = Registry.pack_track_info(kind)
	if seg.flags & TrackSegment.FLAG_LIFT:
		_lift(solid, plain, seg, look, top)
	if seg.flags & (TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK):
		_brakes(solid, plain, seg, look, top, seg.flags & TrackSegment.FLAG_BLOCK != 0)
	if seg.flags & TrackSegment.FLAG_LAUNCH and kind != "launch":
		_launch_fins(solid, plain, seg, top)
	if seg.flags & TrackSegment.FLAG_PHOTO:
		_photo(solid, seg, look, world, top)
	if seg.flags & TrackSegment.FLAG_STATION:
		Station.build(solid, plain, seg, look, world)
	elif not bare:
		if not packed.is_empty():
			var own: bool = bool(Registry.pack_of_track(kind).call("build_supports", kind, solid, plain, seg, look, world))
			if bool(packed.get("bed", false)):
				_bed(plain, frames, world, float(packed.get("underside", -0.5)))
			if not own:
				_supports(solid, plain, seg, look, world)
		elif RideTracks.handles(kind):
			if RideTracks.wants_bed(kind):
				_bed(plain, frames, world, RideTracks.underside(kind))
			RideTracks.supports(kind, solid, plain, seg, look, world)
		else:
			if kind != "inverted":
				_bed(plain, frames, world, _underside(kind))
			_supports(solid, plain, seg, look, world)
	return [solid, plain]


## How far below the frame the lowest part of each look sits.
static func _underside(kind: String) -> float:
	match kind:
		"steel_tube":
			return -0.7
		"launch":
			return -0.55
		"bobsled":
			return -0.4
		"flume":
			return -0.4
		"wood", "hybrid":
			return -0.3
		"mine":
			return -0.4
		"mouse":
			return -0.3
	return -0.5


# Shapes ----------------------------------------------------------------------

static func rect(hw: float, hh: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)])


## Sweeps a closed shape along the frames, moved by offset in (right, up).
static func sweep(kit: MeshKit, frames: Array[Transform3D], shape: PackedVector2Array, offset: Vector2, col: Color, smooth: bool = true) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for f: Transform3D in frames:
		pts.append(f.origin + f.basis.x * offset.x + f.basis.y * offset.y)
		rights.append(f.basis.x)
		ups.append(f.basis.y)
	kit.sweep(pts, rights, ups, shape, Vector2.ZERO, col, smooth)


## Sweeps an open strip: points and their normals in (right, up).
static func sweep_strip(kit: MeshKit, frames: Array[Transform3D], pts: PackedVector2Array, nrm: PackedVector2Array, col: Color) -> void:
	for i: int in frames.size() - 1:
		var a: Transform3D = frames[i]
		var b: Transform3D = frames[i + 1]
		for k: int in pts.size() - 1:
			var p0: Vector2 = pts[k]
			var p1: Vector2 = pts[k + 1]
			var n0: Vector2 = nrm[k]
			var n1: Vector2 = nrm[k + 1]
			kit.quad(
				a.origin + a.basis.x * p0.x + a.basis.y * p0.y,
				a.origin + a.basis.x * p1.x + a.basis.y * p1.y,
				b.origin + b.basis.x * p1.x + b.basis.y * p1.y,
				b.origin + b.basis.x * p0.x + b.basis.y * p0.y,
				(a.basis.x * n0.x + a.basis.y * n0.y).normalized(),
				(a.basis.x * n1.x + a.basis.y * n1.y).normalized(),
				(b.basis.x * n1.x + b.basis.y * n1.y).normalized(),
				(b.basis.x * n0.x + b.basis.y * n0.y).normalized(),
				col, col, col, col)


static func beam(kit: MeshKit, a: Vector3, b: Vector3, w: float, col: Color, side: Vector3 = Vector3.UP) -> void:
	Shapes.beam(kit, a, b, w, col, side)


## The runs of at least two frames in a row whose up points up at least
## min_up, for parts that only belong on upright track.
static func upright_runs(frames: Array[Transform3D], min_up: float) -> Array[Array]:
	var out: Array[Array] = []
	var run: Array[Transform3D] = []
	for f: Transform3D in frames:
		if f.basis.y.y >= min_up:
			run.append(f)
			continue
		if run.size() >= 2:
			out.append(run)
		run = []
	if run.size() >= 2:
		out.append(run)
	return out


## Places a small box in a frame.
static func fbox(kit: MeshKit, f: Transform3D, at: Vector3, half: Vector3, col: Color, r: float = 0.0) -> void:
	kit.box(f * Transform3D(Basis.IDENTITY, at), half, col, r)


static func _count(length: float, every: float) -> int:
	return maxi(1, int(round(length / every)))


static func _at(seg: TrackSegment, length: float, k: int, count: int) -> Transform3D:
	return frame(seg, (float(k) + 0.5) * length / float(count))


# Looks -----------------------------------------------------------------------

## Round painted rails over a round spine, with C shaped ties.
static func _steel(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var tie: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.78))
	var round_r: PackedVector2Array = MeshKit.ring_shape(0.12, 6)
	for side: float in [-GAUGE, GAUGE]:
		sweep(kit, frames, round_r, Vector2(side, 0.0), rail)
	# The spine is paint slot 1, the rails slot 0 (TrackPaint).
	var spine_at: int = kit.size()
	sweep(kit, frames, MeshKit.ring_shape(0.2, 8, PI / 8.0), Vector2(0.0, -0.48), rail)
	kit.paint_from(spine_at, 1, rail)
	var count: int = _count(seg.length, 1.2)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		for side: float in [-1.0, 1.0]:
			beam(small, f * Vector3(side * GAUGE, -0.06, 0.0), f * Vector3(side * 0.12, -0.42, 0.0), 0.045, tie, f.basis.z)


## Laminated timber rails with a steel strap, heavy ties and walkways with
## handrails on both sides.
static func _wood(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var timber: Color = look["rail"] as Color
	var rail: Color = ModelStyle.matte(timber)
	var strap: Color = ModelStyle.metal(Palette.color("steel"))
	var tie: Color = ModelStyle.matte(Palette.shade(timber, 0.72))
	var walk: Color = ModelStyle.matte(Palette.shade(timber, 0.9))
	var hand: Color = ModelStyle.gloss(look["support"] as Color)
	for side: float in [-GAUGE, GAUGE]:
		sweep(kit, frames, rect(0.11, 0.08), Vector2(side, -0.05), rail, false)
		# The steel strap lies on the rail: no shadow of its own.
		if not small is LeanKit:
			sweep(small, frames, rect(0.1, 0.018), Vector2(side, 0.045), strap, false)
	for run: Array[Transform3D] in upright_runs(frames, 0.6):
		for side: float in [-1.0, 1.0]:
			sweep(kit, run, rect(0.22, 0.03), Vector2(side * 1.08, -0.16), walk, false)
			sweep(small, run, rect(0.03, 0.03), Vector2(side * 1.3, 0.55), hand, false)
	var count: int = _count(seg.length, 0.8)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		fbox(small, f, Vector3(0.0, -0.2, 0.0), Vector3(1.32, 0.06, 0.09), tie)
	var posts: int = _count(seg.length, 2.0)
	for k: int in posts:
		var f: Transform3D = _at(seg, seg.length, k, posts)
		for side: float in [-1.0, 1.0]:
			beam(small, f * Vector3(side * 1.3, -0.14, 0.0), f * Vector3(side * 1.3, 0.55, 0.0), 0.03, hand, f.basis.x)


## Rusty rails on a rusty underframe, with wooden ties.
static func _mine(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rust: Color = look["rail"] as Color
	var rail: Color = ModelStyle.metal(rust)
	var frame_col: Color = ModelStyle.metal(Palette.shade(rust, 0.7))
	var tie: Color = ModelStyle.matte(Palette.color("timber_dark"))
	for side: float in [-GAUGE, GAUGE]:
		sweep(kit, frames, rect(0.05, 0.06), Vector2(side, 0.0), rail, false)
		sweep(kit, frames, rect(0.06, 0.12), Vector2(side * 0.8, -0.28), frame_col, false)
	var count: int = _count(seg.length, 0.7)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		fbox(small, f, Vector3(0.0, -0.1, 0.0), Vector3(0.82, 0.05, 0.1), tie)


## Thin flat rails on a light ladder frame.
static func _mouse(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var side_col: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.82))
	var g: float = 0.45
	for side: float in [-g, g]:
		sweep(kit, frames, rect(0.04, 0.05), Vector2(side, 0.0), rail, false)
		sweep(kit, frames, rect(0.035, 0.08), Vector2(side, -0.2), side_col, false)
	var count: int = _count(seg.length, 1.1)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		fbox(small, f, Vector3(0.0, -0.22, 0.0), Vector3(g, 0.03, 0.04), side_col)
		for side: float in [-1.0, 1.0]:
			beam(small, f * Vector3(side * g, -0.04, 0.0), f * Vector3(side * g, -0.2, 0.0), 0.025, side_col, f.basis.z)


## Rails high above the car line, with a box spine over them.
static func _inverted(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var tie: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.78))
	for side: float in [-GAUGE, GAUGE]:
		sweep(kit, frames, MeshKit.ring_shape(0.12, 6), Vector2(side, HANG), rail)
	var spine_at: int = kit.size()
	sweep(kit, frames, rect(0.2, 0.2), Vector2(0.0, HANG + 0.55), rail, false)
	kit.paint_from(spine_at, 1, rail)
	var count: int = _count(seg.length, 1.2)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		for side: float in [-1.0, 1.0]:
			beam(small, f * Vector3(side * GAUGE, HANG + 0.06, 0.0), f * Vector3(side * 0.14, HANG + 0.4, 0.0), 0.045, tie, f.basis.z)


## A half pipe: glossy inside, white outside, round lips and outer ribs.
static func _bobsled(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var inner: Color = ModelStyle.gloss(look["rail"] as Color)
	var outer: Color = ModelStyle.gloss(Palette.color("white"))
	var lip: Color = ModelStyle.gloss(look["support"] as Color)
	var c: Vector2 = Vector2(0.0, 0.72)
	var r: float = 1.02
	var ins: PackedVector2Array = PackedVector2Array()
	var ins_n: PackedVector2Array = PackedVector2Array()
	var outs: PackedVector2Array = PackedVector2Array()
	var outs_n: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		var a: float = deg_to_rad(lerpf(200.0, 340.0, float(i) / 8.0))
		var dir: Vector2 = Vector2(cos(a), sin(a))
		ins.append(c + dir * r)
		ins_n.append(-dir)
		outs.append(c + dir * (r + 0.1))
		outs_n.append(dir)
	sweep_strip(kit, frames, ins, ins_n, inner)
	sweep_strip(kit, frames, outs, outs_n, outer)
	for k: int in [0, 8]:
		var p: Vector2 = (ins[k] + outs[k]) * 0.5
		sweep(kit, frames, MeshKit.ring_shape(0.08, 6), p, lip)
	var count: int = _count(seg.length, 1.6)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		var prev: Vector3 = Vector3.ZERO
		for i: int in 5:
			var a: float = deg_to_rad(lerpf(200.0, 340.0, float(i) / 4.0))
			var p: Vector2 = c + Vector2(cos(a), sin(a)) * (r + 0.14)
			var q: Vector3 = f * Vector3(p.x, p.y, 0.0)
			if i > 0:
				beam(small, prev, q, 0.045, lip, f.basis.z)
			prev = q


## A square channel with water in it.
static func _flume(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var piece: TrackPiece = TrackCatalog.piece(seg.piece)
	if piece != null and piece.family == "splash_pool":
		_basin(kit, small, seg, frames, look)
		return
	var wall: Color = ModelStyle.gloss(look["rail"] as Color)
	var trim: Color = ModelStyle.gloss(look["support"] as Color)
	var water: Color = ModelStyle.gloss(Palette.shade(Palette.color("water_shallow"), 0.8))
	var w: float = 1.0
	# Inside walls face in, outside walls face out, a white cap on top.
	sweep_strip(kit, frames, PackedVector2Array([Vector2(-w, 0.55), Vector2(-w, -0.32)]), PackedVector2Array([Vector2(1, 0), Vector2(1, 0)]), wall)
	sweep_strip(kit, frames, PackedVector2Array([Vector2(w, -0.32), Vector2(w, 0.55)]), PackedVector2Array([Vector2(-1, 0), Vector2(-1, 0)]), wall)
	sweep_strip(kit, frames, PackedVector2Array([Vector2(-w - 0.12, -0.42), Vector2(-w - 0.12, 0.55)]), PackedVector2Array([Vector2(-1, 0), Vector2(-1, 0)]), wall)
	sweep_strip(kit, frames, PackedVector2Array([Vector2(w + 0.12, 0.55), Vector2(w + 0.12, -0.42)]), PackedVector2Array([Vector2(1, 0), Vector2(1, 0)]), wall)
	sweep_strip(kit, frames, PackedVector2Array([Vector2(w + 0.12, -0.42), Vector2(-w - 0.12, -0.42)]), PackedVector2Array([Vector2(0, -1), Vector2(0, -1)]), wall)
	for side: float in [-1.0, 1.0]:
		sweep(kit, frames, rect(0.09, 0.05), Vector2(side * (w + 0.06), 0.58), trim, false)
	sweep_strip(kit, frames, PackedVector2Array([Vector2(-w, -0.08), Vector2(w, -0.08)]), PackedVector2Array([Vector2(0, 1), Vector2(0, 1)]), water)
	# Ribs on the outside.
	var count: int = _count(seg.length, 2.0)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		for side: float in [-1.0, 1.0]:
			fbox(small, f, Vector3(side * (w + 0.17), 0.05, 0.0), Vector3(0.05, 0.45, 0.07), trim)


## A splash pool: the flume opens out into a wide oval basin with a thick
## rim, a white cap, moving water and foam where the boat comes in and goes
## out. The walls start at the channel's width and swell out over the first
## and last quarter of the piece, so the corners are round, not square.
static func _basin(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var wall: Color = ModelStyle.gloss(look["rail"] as Color)
	var trim: Color = ModelStyle.gloss(look["support"] as Color)
	var white: Color = ModelStyle.gloss(Palette.color("white"))
	var water: Color = ModelStyle.flow(Palette.color("water_shallow"))
	var foam: Color = ModelStyle.flow(Color(0.95, 0.99, 1.0))
	var n: int = 14
	var fr: Array[Transform3D] = []
	var wd: PackedFloat32Array = PackedFloat32Array()
	for i: int in n + 1:
		var t: float = float(i) / float(n)
		fr.append(frame(seg, seg.length * t))
		var e: float = smoothstep(0.0, 0.3, minf(t, 1.0 - t))
		wd.append(1.0 + 1.6 * sqrt(e))
	for i: int in n:
		var fa: Transform3D = fr[i]
		var fb: Transform3D = fr[i + 1]
		var wa: float = wd[i]
		var wb: float = wd[i + 1]
		for sd: float in [-1.0, 1.0]:
			# Inner wall, outer wall, white cap and trim on the rim.
			var ia0: Vector3 = fa * Vector3(sd * wa, -0.32, 0.0)
			var ia1: Vector3 = fa * Vector3(sd * wa, 0.55, 0.0)
			var ib0: Vector3 = fb * Vector3(sd * wb, -0.32, 0.0)
			var ib1: Vector3 = fb * Vector3(sd * wb, 0.55, 0.0)
			kit.quad_flat(ia0, ia1, ib1, ib0, wall, -sd * fa.basis.x)
			var oa0: Vector3 = fa * Vector3(sd * (wa + 0.2), -0.42, 0.0)
			var oa1: Vector3 = fa * Vector3(sd * (wa + 0.2), 0.55, 0.0)
			var ob0: Vector3 = fb * Vector3(sd * (wb + 0.2), -0.42, 0.0)
			var ob1: Vector3 = fb * Vector3(sd * (wb + 0.2), 0.55, 0.0)
			kit.quad_flat(oa0, oa1, ob1, ob0, wall, sd * fa.basis.x)
			kit.quad_flat(ia1, oa1, ob1, ib1, white, fa.basis.y)
			# One continuous trim band on the cap, from the same points as the
			# wall: a top and an outside and an inside face.
			var ta0: Vector3 = fa * Vector3(sd * (wa + 0.02), 0.64, 0.0)
			var ta1: Vector3 = fa * Vector3(sd * (wa + 0.18), 0.64, 0.0)
			var tb0: Vector3 = fb * Vector3(sd * (wb + 0.02), 0.64, 0.0)
			var tb1: Vector3 = fb * Vector3(sd * (wb + 0.18), 0.64, 0.0)
			kit.quad_flat(ta0, ta1, tb1, tb0, trim, fa.basis.y)
			kit.quad_flat(fa * Vector3(sd * (wa + 0.02), 0.55, 0.0), ta0, tb0, fb * Vector3(sd * (wb + 0.02), 0.55, 0.0), trim, -sd * fa.basis.x)
			kit.quad_flat(fa * Vector3(sd * (wa + 0.18), 0.55, 0.0), ta1, tb1, fb * Vector3(sd * (wb + 0.18), 0.55, 0.0), trim, sd * fa.basis.x)
		# Floor and water.
		kit.quad_flat(fa * Vector3(-wa - 0.2, -0.42, 0.0), fa * Vector3(wa + 0.2, -0.42, 0.0), fb * Vector3(wb + 0.2, -0.42, 0.0), fb * Vector3(-wb - 0.2, -0.42, 0.0), wall, -fa.basis.y)
		kit.quad_flat(fa * Vector3(-wa, -0.08, 0.0), fa * Vector3(wa, -0.08, 0.0), fb * Vector3(wb, -0.08, 0.0), fb * Vector3(-wb, -0.08, 0.0), water, fa.basis.y)
	# Foam: ragged strips along the walls (some gaps) and a few soft, uneven
	# patches where the boat comes in and goes out, in the moving water
	# finish, just over the water.
	for i: int in n:
		for sd2: float in [-1.0, 1.0]:
			var h: float = _hash2(float(i) * 3.7, sd2 + 5.0)
			if h > 0.78:
				continue
			var inner_a: float = 0.12 + 0.3 * _hash2(float(i), sd2)
			var inner_b: float = 0.12 + 0.3 * _hash2(float(i + 1), sd2)
			kit.quad_flat(fr[i] * Vector3(sd2 * wd[i], -0.065, 0.0), fr[i] * Vector3(sd2 * (wd[i] - inner_a), -0.065, 0.0), fr[i + 1] * Vector3(sd2 * (wd[i + 1] - inner_b), -0.065, 0.0), fr[i + 1] * Vector3(sd2 * wd[i + 1], -0.065, 0.0), foam, fr[i].basis.y)
	for edge: int in 2:
		var t0: float = 0.1 if edge == 0 else 0.9
		for k: int in 4:
			var cx: float = (float(k) - 1.5) * 0.85 + (_hash2(float(k), float(edge)) - 0.5) * 0.5
			var ct: float = t0 + (_hash2(float(k) + 9.0, float(edge)) - 0.5) * 0.08
			var rx: float = 0.35 + 0.4 * _hash2(float(k) + 3.0, float(edge) + 1.0)
			var rt: float = 0.03 + 0.03 * _hash2(float(k) + 6.0, float(edge) + 2.0)
			var ring: PackedVector3Array = PackedVector3Array()
			for j: int in 9:
				var ang: float = TAU * float(j) / 9.0
				var jag: float = 0.6 + 0.4 * _hash2(float(j) + float(k) * 7.0, float(edge) + 4.0)
				var px: float = cx + cos(ang) * rx * jag
				var pt: float = clampf(ct + sin(ang) * rt * jag, 0.01, 0.99)
				ring.append(frame(seg, seg.length * pt) * Vector3(px, -0.06, 0.0))
			var mid: Vector3 = frame(seg, seg.length * ct) * Vector3(cx, -0.06, 0.0)
			for j: int in 9:
				kit.tri_flat(mid, ring[j], ring[(j + 1) % 9], foam, Vector3.UP)


static func _hash2(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.547, 1.0)


## Box steel rails on steel ties over a timber deck.
static func _hybrid(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var tie: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.75))
	var deck: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.92))
	for side: float in [-GAUGE, GAUGE]:
		sweep(kit, frames, rect(0.08, 0.11), Vector2(side, -0.03), rail, false)
	# The timber deck stops where the track rolls over: a twisting plank
	# band looks wrong.
	for run: Array[Transform3D] in upright_runs(frames, 0.8):
		sweep(kit, run, rect(0.85, 0.05), Vector2(0.0, -0.32), deck, false)
	var count: int = _count(seg.length, 0.9)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		fbox(small, f, Vector3(0.0, -0.2, 0.0), Vector3(0.68, 0.05, 0.07), tie)


## Flat box rails on a wide flat spine, with fins and glow strips where the
## launch is.
static func _launch(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var spine: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.85))
	for side: float in [-GAUGE, GAUGE]:
		sweep(kit, frames, rect(0.07, 0.07), Vector2(side, 0.0), rail, false)
	sweep(kit, frames, rect(0.36, 0.09), Vector2(0.0, -0.44), spine, false)
	var count: int = _count(seg.length, 1.0)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		for side: float in [-1.0, 1.0]:
			beam(small, f * Vector3(side * GAUGE, -0.06, 0.0), f * Vector3(side * 0.3, -0.36, 0.0), 0.04, spine, f.basis.z)
	if seg.flags & TrackSegment.FLAG_LAUNCH:
		_launch_fins(kit, small, seg, 0.0)


# Special pieces -------------------------------------------------------------

## The chain between the rails, and a catwalk with steps and a yellow
## handrail beside the track.
static func _lift(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, top: float) -> void:
	var length: float = seg.length
	var chain: Color = ModelStyle.metal(Palette.color("steel_dark"))
	var link: Color = ModelStyle.metal(Palette.color("steel"))
	var grate: Color = ModelStyle.metal(Palette.color("steel"))
	var hand: Color = ModelStyle.gloss(Palette.color("yellow"))
	var n: int = maxi(2, ceili(length / STEP) + 1)
	var frames: Array[Transform3D] = []
	for i: int in n:
		frames.append(frame(seg, length * float(i) / float(n - 1)))
	sweep(small, frames, rect(0.06, 0.02), Vector2(0.0, top - 0.06), chain, false)
	var links: int = maxi(1, int(length / 0.32))
	for k: int in links:
		var f: Transform3D = _at(seg, length, k, links)
		fbox(small, f, Vector3(0.0, top - 0.02, 0.0), Vector3(0.05, 0.035, 0.09), link)
	var side: float = 1.0
	var x: float = 1.35
	var y: float = top - 0.28
	sweep(kit, frames, rect(0.34, 0.03), Vector2(side * x, y), grate, false)
	sweep(small, frames, rect(0.03, 0.03), Vector2(side * (x + 0.32), y + 0.95), hand, false)
	sweep(small, frames, rect(0.025, 0.025), Vector2(side * (x + 0.32), y + 0.5), hand, false)
	var posts: int = _count(length, 1.6)
	for k: int in posts:
		var f: Transform3D = _at(seg, length, k, posts)
		beam(small, f * Vector3(side * (x + 0.32), y, 0.0), f * Vector3(side * (x + 0.32), y + 0.95, 0.0), 0.03, hand, f.basis.x)
		# A bracket back to the track.
		beam(small, f * Vector3(side * (x - 0.34), y - 0.02, 0.0), f * Vector3(side * GAUGE, top - 0.2, 0.0), 0.035, grate, f.basis.z)
	# Steps where the lift is steep: level treads in world space.
	var steps: int = maxi(1, int(length / 0.42))
	for k: int in steps:
		var f: Transform3D = _at(seg, length, k, steps)
		var fwd: Vector3 = -f.basis.z
		if absf(fwd.y) < 0.18 or f.basis.y.y < 0.4:
			continue
		var flat_fwd: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized()
		if flat_fwd.length_squared() < 0.5:
			continue
		var right: Vector3 = Vector3.UP.cross(-flat_fwd).normalized()
		var b: Basis = Basis(right, Vector3.UP, -flat_fwd)
		var c: Vector3 = f * Vector3(side * x, y + 0.06, 0.0)
		small.box(Transform3D(b, c), Vector3(0.32, 0.03, 0.1), grate, 0.0)


## The lift's drive past the chain (TrackRide.lift_driven(), DESIGN 9.14),
## up to upto meters along the piece: the chain goes on between the rails
## where the piece climbs or dips, and pairs of black drive tyres push the
## train along level track and curves. Not cached with the piece: the track
## view adds it over the cached parts.
static func drive(small: MeshKit, seg: TrackSegment, look: Dictionary, upto: float) -> void:
	build_lock.lock()
	_drive(small, seg, look, upto)
	build_lock.unlock()


static func _drive(small: MeshKit, seg: TrackSegment, look: Dictionary, upto: float) -> void:
	lift_now = float(look.get("lift", LIFT))
	var length: float = clampf(upto, 0.0, seg.length)
	if length < 0.05:
		return
	var n: int = maxi(2, ceili(length / STEP) + 1)
	if seg.slope_in != 0 or seg.slope_out != 0:
		var frames: Array[Transform3D] = []
		for i: int in n:
			frames.append(frame(seg, length * float(i) / float(n - 1)))
		sweep(small, frames, rect(0.06, 0.02), Vector2(0.0, -0.06), ModelStyle.metal(Palette.color("steel_dark")), false)
		var links: int = maxi(1, int(length / 0.32))
		var link: Color = ModelStyle.metal(Palette.color("steel"))
		for k: int in links:
			fbox(small, _at(seg, length, k, links), Vector3(0.0, -0.02, 0.0), Vector3(0.05, 0.035, 0.09), link)
		return
	var tyre: Color = ModelStyle.matte(Color(0.025, 0.025, 0.03))
	var hub: Color = ModelStyle.metal(Palette.color("steel"))
	var count: int = _count(length, 1.1)
	for k: int in count:
		var f: Transform3D = _at(seg, length, k, count)
		for side: float in [-0.13, 0.13]:
			small.cylinder(f * Vector3(side - 0.04, -0.1, 0.0), f * Vector3(side + 0.04, -0.1, 0.0), 0.13, 0.13, 10, tyre)
			small.cylinder(f * Vector3(side - 0.05, -0.1, 0.0), f * Vector3(side + 0.05, -0.1, 0.0), 0.05, 0.05, 6, hub)
		# The tyres' frame, down onto the spine or the ties.
		fbox(small, f, Vector3(0.0, -0.24, 0.0), Vector3(0.2, 0.1, 0.07), hub)


## How far along a piece the lift's drive reaches when the train goes down
## after it: its highest point (0 for a piece that only goes down).
static func crest(seg: TrackSegment) -> float:
	var best: float = 0.0
	var high: float = seg.height_at(0.0)
	var d: float = 0.25
	while d < seg.length:
		var y: float = seg.height_at(d)
		if y > high:
			high = y
			best = d
		d += 0.25
	return best


## Copper colored fins in pairs under the middle; block brakes also get a
## yellow sensor box.
static func _brakes(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, top: float, block: bool) -> void:
	var fin: Color = ModelStyle.metal(Palette.color("orange"))
	var count: int = maxi(1, int(seg.length / 0.7))
	var y: float = top + (0.22 if top > 0.0 else -0.16)
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		for side: float in [-0.11, 0.11]:
			fbox(small, f, Vector3(side, y, 0.0), Vector3(0.025, 0.11, 0.26), fin)
	if block:
		var f: Transform3D = _at(seg, seg.length, 0, 1)
		fbox(kit, f, Vector3(0.95, top - 0.05, 0.0), Vector3(0.14, 0.14, 0.2), ModelStyle.gloss(Palette.color("yellow")))
		fbox(small, f, Vector3(0.95, top + 0.13, 0.0), Vector3(0.07, 0.05, 0.07), ModelStyle.glow(Palette.color("red")))


## A row of steel fins down the middle and two glowing strips.
static func _launch_fins(kit: MeshKit, small: MeshKit, seg: TrackSegment, top: float) -> void:
	var fin: Color = ModelStyle.metal(Palette.color("steel"))
	var glow: Color = ModelStyle.glow(Palette.color("sky"))
	var n: int = maxi(2, ceili(seg.length / STEP) + 1)
	var frames: Array[Transform3D] = []
	for i: int in n:
		frames.append(frame(seg, seg.length * float(i) / float(n - 1)))
	var y: float = top + (0.28 if top > 0.0 else -0.2)
	for side: float in [-1.0, 1.0]:
		sweep(small, frames, rect(0.035, 0.02), Vector2(side * 0.3, y), glow, false)
	var count: int = maxi(1, int(seg.length / 0.4))
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		fbox(small, f, Vector3(0.0, y, 0.0), Vector3(0.02, 0.12, 0.15), fin)


## A camera box on a post beside the track, with a flash that glows.
static func _photo(kit: MeshKit, seg: TrackSegment, look: Dictionary, world: World, top: float) -> void:
	var f: Transform3D = frame(seg, seg.length * 0.5)
	var right: Vector3 = Vector3(f.basis.x.x, 0.0, f.basis.x.z).normalized()
	if right.length_squared() < 0.5:
		return
	var head: Vector3 = f.origin + right * 2.3 + Vector3(0.0, top + 0.9, 0.0)
	var g: float = _ground(world, head.x, head.z, head.y - 2.0)
	if g > head.y - 0.5:
		# In a tunnel: no booth, its post would come up through the hill.
		return
	var body: Color = ModelStyle.gloss(Palette.color("navy"))
	var post: Color = ModelStyle.gloss(Palette.color("white"))
	beam(kit, Vector3(head.x, g, head.z), head, 0.06, post, right)
	# Box looks at the track (its -Z toward -right).
	var xf: Transform3D = Transform3D(Basis.looking_at(-right, Vector3.UP), head + Vector3(0.0, 0.2, 0.0))
	kit.box(xf, Vector3(0.3, 0.22, 0.26), body)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.3)), Vector3(0.14, 0.14, 0.06), ModelStyle.metal(Palette.color("steel")))
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.37)), Vector3(0.1, 0.1, 0.02), ModelStyle.glass(Palette.color("glass")))
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, -0.12)), Vector3(0.2, 0.08, 0.08), ModelStyle.glow(Palette.color("white")))


## A light gravel bed under track that runs close to the ground, so low track
## reads as track.
static func _bed(kit: MeshKit, frames: Array[Transform3D], world: World, under: float) -> void:
	if world == null or world.width <= 0:
		return
	var bed: Color = ModelStyle.matte(Palette.color("gravel"))
	var edge: Color = ModelStyle.matte(Palette.color("concrete"))
	for i: int in frames.size() - 1:
		var a: Transform3D = frames[i]
		var b: Transform3D = frames[i + 1]
		if a.basis.y.y < 0.7 or b.basis.y.y < 0.7:
			continue
		var low_a: float = a.origin.y + under
		var low_b: float = b.origin.y + under
		# Only where the track lies on the ground: not high over it, and not
		# far under it in a tunnel (the bed would lie on the hill above).
		if absf(low_a - world.ground_at(a.origin.x, a.origin.z)) > BED_GAP or absf(low_b - world.ground_at(b.origin.x, b.origin.z)) > BED_GAP:
			continue
		var ra: Vector3 = Vector3(a.basis.x.x, 0.0, a.basis.x.z).normalized()
		var rb: Vector3 = Vector3(b.basis.x.x, 0.0, b.basis.x.z).normalized()
		for layer: int in 2:
			var half: float = BED_HALF + (0.16 if layer == 0 else 0.0)
			var lift: float = 0.04 if layer == 0 else 0.07
			var col: Color = edge if layer == 0 else bed
			var p: Array[Vector3] = []
			for c: Vector3 in [a.origin - ra * half, a.origin + ra * half, b.origin + rb * half, b.origin - rb * half]:
				p.append(Vector3(c.x, world.ground_at(c.x, c.z) + lift, c.z))
			kit.quad_flat(p[0], p[1], p[2], p[3], col, Vector3.UP)


static func _ground(world: World, x: float, z: float, fallback: float) -> float:
	if world == null or world.width <= 0:
		return fallback
	return world.ground_at(x, z)


# Supports --------------------------------------------------------------------

## Supports stand under track up to this tilt: banking b2 leans 60 degrees.
const MIN_UP: float = 0.45
## How far beside the track a post may stand, m, where something lies under
## the track's own spot (about two tiles).
const REACH: float = 8.0
## How far in a support's head sits on track rolled 60 degrees and more, as a
## share of its usual depth under the track (seat()).
const SEAT_IN: float = 0.6


static func _supports(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var kind: String = str(look.get("track", "steel_tube"))
	var col: Color = look["support"] as Color
	match kind:
		"wood", "hybrid":
			_lattice(kit, small, seg, ModelStyle.matte(col), world, -0.26 if kind == "wood" else -0.38)
		"mine":
			_trestle(kit, small, seg, ModelStyle.matte(col), world)
		"mouse":
			_light_frame(kit, small, seg, ModelStyle.gloss(col), world)
		"inverted":
			_gallows(kit, small, seg, ModelStyle.gloss(col), world)
		_:
			_columns(kit, small, seg, ModelStyle.gloss(col), world, _underside(kind))


## True when nothing built stands under a support at this point: no other
## track, path, ride or scenery whose top is below the track there.
static func _under_clear(world: World, at: Vector3, ground: float, top_y: float) -> bool:
	if world == null or world.width <= 0:
		return true
	var tile: Vector2i = Vector2i(floori(at.x / World.TILE), floori(at.z / World.TILE))
	for e: Dictionary in world.elements_at(tile):
		var to: float = float(e["to"])
		if to <= top_y - 0.3 and to > ground + 0.2:
			return false
	return true


## The frame for support k of count along a segment, nudged along the track
## when something is built under the even spot. Null when the track is not
## upright enough there or no spot nearby is clear.
static func _pick(seg: TrackSegment, world: World, k: int, count: int, under: float, min_up: float) -> Variant:
	var base: float = (float(k) + 0.5) * seg.length / float(count)
	for off: float in [0.0, 1.2, -1.2, 2.4, -2.4]:
		var d: float = base + off
		if d < 0.0 or d > seg.length:
			continue
		var f: Transform3D = frame(seg, d)
		if f.basis.y.y < min_up:
			continue
		if _spot_clear(world, seat(f, under)):
			return f
	return null


## How far a post's pad and flange reach out from its middle, m.
const FOOT_REACH: float = 0.6


## True when nothing built lies under a support's head at top, nor under
## its pad's reach (FOOT_REACH) where that crosses into the next tile, so a
## post beside a path does not lap over the path's edge.
static func _spot_clear(world: World, top: Vector3) -> bool:
	var g: float = _ground(world, top.x, top.z, top.y - 3.0)
	if not _under_clear(world, top, g, top.y):
		return false
	var own: Vector2i = _tile_of(top)
	for o: Vector3 in [Vector3(FOOT_REACH, 0, 0), Vector3(-FOOT_REACH, 0, 0), Vector3(0, 0, FOOT_REACH), Vector3(0, 0, -FOOT_REACH)]:
		if _tile_of(top + o) != own and not _under_clear(world, top + o, g, top.y):
			return false
	return true


## Where a support's head meets the track: under by under along the
## track's up. Steeply rolled track turns its underside to the side, so the
## head moves in toward the middle of the track there, from 20 degrees of
## roll on to SEAT_IN of the way at 60, into the spine or the underframe, and
## the post stays joined to the track.
static func seat(f: Transform3D, under: float) -> Vector3:
	return f.origin + f.basis.y * under * lerpf(1.0, SEAT_IN, roll_share(f))


## How steeply a frame is rolled for the support heads: 0 up to 20 degrees,
## 1 from 60 degrees on.
static func roll_share(f: Transform3D) -> float:
	return clampf((absf(f.basis.x.y) - 0.34) / (0.87 - 0.34), 0.0, 1.0)


## The tile a point stands over.
static func _tile_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / World.TILE), floori(at.z / World.TILE))


## True when a post from the ground at foot up to top_y passes nothing
## built: no track's clearance, path, ride, station roof or scenery on the
## foot's tile reaches into it.
static func _post_clear(world: World, foot: Vector3, ground: float, top_y: float) -> bool:
	if world == null or world.width <= 0:
		return true
	var tile: Vector2i = _tile_of(foot)
	if not world.in_map(tile):
		return false
	for e: Dictionary in world.elements_at(tile):
		if float(e["from"]) < top_y + 0.3 and float(e["to"]) > ground + 0.2:
			return false
	return true


## True when an arm level with top, from above foot across to top, passes
## nothing built. The tile under top is the track's own and is skipped:
## track under it lies lower than the arm, or the two would collide.
static func _arm_clear(world: World, foot: Vector3, top: Vector3) -> bool:
	if world == null or world.width <= 0:
		return true
	var own: Vector2i = _tile_of(top)
	var a: Vector3 = Vector3(foot.x, top.y, foot.z)
	var n: int = maxi(2, ceili(a.distance_to(top)))
	for i: int in n:
		var tile: Vector2i = _tile_of(a.lerp(top, float(i) / float(n)))
		if tile == own:
			continue
		# Down to the knee brace under the arm, a meter below it.
		for e: Dictionary in world.elements_at(tile):
			if float(e["from"]) < top.y + 0.25 and float(e["to"]) > top.y - 1.05:
				return false
	return true


## Feet beside the track for a support whose own spot is taken, nearest
## first out to REACH: one, or two at the same distance on both sides when
## pair is set and both are clear. Each foot is on the ground.
static func _side_feet(world: World, f: Transform3D, top: Vector3, pair: bool) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var right: Vector3 = _flat_right(f)
	if right == Vector3.ZERO:
		return out
	var reach: float = 1.6
	while reach <= REACH + 0.01:
		for s: float in [1.0, -1.0]:
			var foot: Vector3 = top + right * s * reach
			var g: float = _ground(world, foot.x, foot.z, top.y - 3.0)
			if top.y - g > 1.0 and _post_clear(world, foot, g, top.y) and _arm_clear(world, foot, top):
				out.append(Vector3(foot.x, g, foot.z))
		if not out.is_empty():
			if out.size() > 1 and not pair:
				out.resize(1)
			return out
		reach += 0.8
	return out


## Support k of count where track, a path or anything else lies under its
## own spot: {"f": frame, "top": point under the spine, "feet": [...]}, the
## post or posts standing beside what is underneath. Slides along the track
## past its share by up to a tile when nothing near is clear. Empty when
## nothing is.
static func _side_spot(seg: TrackSegment, world: World, k: int, count: int, under: float, min_up: float, pair: bool) -> Dictionary:
	var share: float = seg.length / float(count)
	var base: float = (float(k) + 0.5) * share
	var off: float = 0.0
	while off <= 0.5 * share + World.TILE:
		for s: float in [1.0, -1.0]:
			if off == 0.0 and s < 0.0:
				continue
			var d: float = base + off * s
			if d < 0.0 or d > seg.length:
				continue
			var f: Transform3D = frame(seg, d)
			if f.basis.y.y < min_up:
				continue
			var top: Vector3 = seat(f, under)
			var feet: Array[Vector3] = _side_feet(world, f, top, pair)
			if not feet.is_empty():
				return {"f": f, "top": top, "feet": feet}
		off += 1.2
	return {}


## A post standing beside other track with an arm across to the spine:
## round and flanged for steel, square for timber.
static func _side_post(kit: MeshKit, small: MeshKit, foot: Vector3, top: Vector3, col: Color, timber: bool) -> void:
	var post_top: Vector3 = Vector3(foot.x, top.y, foot.z)
	var h: float = top.y - foot.y
	if timber:
		beam(kit, foot, post_top, 0.09, col, (top - post_top).normalized())
		small.block(foot + Vector3(-0.18, -0.1, -0.18), foot + Vector3(0.18, 0.12, 0.18), ModelStyle.matte(Palette.color("concrete")), 0.0)
	else:
		var r0: float = clampf(0.15 + h * 0.008, 0.15, 0.26)
		kit.cylinder(Vector3(foot.x, foot.y + 0.36, foot.z), post_top + Vector3(0.0, -0.1, 0.0), r0, r0 * 0.72, 8, col, false)
		footing(kit, foot, r0 * 2.3)
	beam(kit, post_top + Vector3(0.0, -0.08, 0.0), top + Vector3(0.0, -0.08, 0.0), 0.11, col, Vector3.UP)
	# A knee under a long arm, short enough to stay clear of the track below.
	if post_top.distance_to(top) > 2.3 and h > 1.6:
		beam(small, post_top + Vector3(0.0, -1.0, 0.0), post_top.lerp(top, 0.3) + Vector3(0.0, -0.1, 0.0), 0.05, col)


## Timber over other track: two posts either side of what is underneath
## with a cap beam across under the spine, or one post and an arm.
static func _portal(kit: MeshKit, small: MeshKit, feet: Array[Vector3], top: Vector3, col: Color) -> void:
	if feet.size() < 2:
		_side_post(kit, small, feet[0], top, col, true)
		return
	var tops: Array[Vector3] = []
	for foot: Vector3 in feet:
		var t: Vector3 = Vector3(foot.x, top.y, foot.z)
		tops.append(t)
		beam(kit, foot, t, 0.085, col, (top - t).normalized())
		small.block(foot + Vector3(-0.16, -0.1, -0.16), foot + Vector3(0.16, 0.12, 0.16), ModelStyle.matte(Palette.color("concrete")), 0.0)
		if t.y - foot.y > 1.6:
			beam(small, t + Vector3(0.0, -1.0, 0.0), t.lerp(top, 0.3) + Vector3(0.0, -0.1, 0.0), 0.05, col)
	beam(kit, tops[0] + Vector3(0.0, -0.08, 0.0), tops[1] + Vector3(0.0, -0.08, 0.0), 0.1, col, Vector3.UP)


## Horizontal right of a frame, or zero when the track points straight up.
static func _flat_right(f: Transform3D) -> Vector3:
	var r: Vector3 = Vector3(f.basis.x.x, 0.0, f.basis.x.z)
	return r.normalized() if r.length_squared() > 0.01 else Vector3.ZERO


## A tapered concrete pad.
static func footing(kit: MeshKit, at: Vector3, r: float) -> void:
	var pad: Color = ModelStyle.matte(Palette.color("concrete"))
	var prof: PackedVector2Array = PackedVector2Array([Vector2(r, -0.2), Vector2(r, 0.18), Vector2(r * 0.62, 0.36), Vector2(0.0, 0.36)])
	kit.lathe(Transform3D(Basis.IDENTITY, at), prof, 4, pad, false, PI * 0.25)


## Tapered round columns with flanges on concrete pads. Tall track gets an A
## frame with cross bracing instead.
static func _columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, col: Color, world: World, under: float) -> void:
	var count: int = _count(seg.length, 8.0)
	var flange: Color = ModelStyle.metal(Palette.shade(col, 0.85))
	for k: int in count:
		var picked: Variant = _pick(seg, world, k, count, under, MIN_UP)
		if picked == null:
			var side: Dictionary = _side_spot(seg, world, k, count, under, MIN_UP, false)
			if not side.is_empty():
				_side_post(kit, small, (side["feet"] as Array[Vector3])[0], side["top"] as Vector3, col, false)
			continue
		var f: Transform3D = picked
		var top: Vector3 = seat(f, under)
		var g: float = _ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var right: Vector3 = _flat_right(f)
		# A saddle under the spine; narrower on steep roll, where it sits
		# in the spine's side.
		kit.box(Transform3D(f.basis, top + Vector3(0.0, -0.08, 0.0)), Vector3(lerpf(0.34, 0.13, roll_share(f)), 0.08, 0.22), col)
		var spread: float = clampf(h * 0.2, 1.4, 4.5)
		if h > 10.0 and right != Vector3.ZERO and _under_clear(world, top + right * spread, g, top.y) and _under_clear(world, top - right * spread, g, top.y):
			var feet: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + right * s * spread
				foot.y = _ground(world, foot.x, foot.z, g)
				feet.append(foot)
				kit.cylinder(foot, top + Vector3(0.0, -0.12, 0.0), 0.24, 0.17, 6, col, false)
				footing(kit, foot, 0.42)
			# Ties across the A, then an X above the first tie.
			var t1: float = 0.38
			var t2: float = 0.72
			var a1: Vector3 = feet[0].lerp(top, t1)
			var b1: Vector3 = feet[1].lerp(top, t1)
			var a2: Vector3 = feet[0].lerp(top, t2)
			var b2: Vector3 = feet[1].lerp(top, t2)
			beam(small, a1, b1, 0.07, col)
			beam(small, a1, b2, 0.055, col)
			beam(small, b1, a2, 0.055, col)
			beam(small, a2, b2, 0.06, col)
			continue
		var r0: float = clampf(0.15 + h * 0.008, 0.15, 0.26)
		var r1: float = r0 * 0.72
		var base: Vector3 = Vector3(top.x, g + 0.36, top.z)
		kit.cylinder(base, top + Vector3(0.0, -0.14, 0.0), r0, r1, 8, col, false)
		kit.cylinder(base, base + Vector3(0.0, 0.1, 0.0), r0 * 1.55, r0 * 1.55, 8, flange, true, false)
		kit.cylinder(top + Vector3(0.0, -0.26, 0.0), top + Vector3(0.0, -0.14, 0.0), r1 * 1.6, r1 * 1.6, 8, flange, true, false)
		footing(kit, Vector3(top.x, g, top.z), r0 * 2.3)
		# Mid height track gets a knee brace each side so it is not a pole.
		if h > 4.5 and right != Vector3.ZERO:
			for s: float in [-1.0, 1.0]:
				beam(small, top + f.basis.x * s * 0.32 + Vector3(0.0, -0.12, 0.0), Vector3(top.x, top.y - minf(2.2, h * 0.3), top.z), 0.05, col)


## A timber lattice: bents of two splayed posts with ledgers and X braces,
## joined along the track by stringers.
static func _lattice(kit: MeshKit, small: MeshKit, seg: TrackSegment, col: Color, world: World, under: float) -> void:
	var count: int = _count(seg.length, 3.0)
	var dark: Color = Color(col.r * 0.82, col.g * 0.82, col.b * 0.82, col.a)
	var bents: Array = []
	for k: int in count:
		var picked: Variant = _pick(seg, world, k, count, under, MIN_UP)
		if picked == null:
			bents.append(null)
			var side: Dictionary = _side_spot(seg, world, k, count, under, MIN_UP, true)
			if not side.is_empty():
				_portal(kit, small, side["feet"] as Array[Vector3], side["top"] as Vector3, col)
			continue
		var f: Transform3D = picked
		var right: Vector3 = _flat_right(f)
		if right == Vector3.ZERO:
			bents.append(null)
			continue
		var top: Vector3 = seat(f, under)
		var g: float = _ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.4:
			bents.append(null)
			continue
		# Narrower on steep roll, so the cap stays under the deck.
		var half_top: float = lerpf(0.95, 0.55, roll_share(f))
		var half_low: float = half_top + h * 0.09
		# Splayed feet stay off anything built beside the track (a path, a
		# queue): the bent stands straight there, or not at all.
		if not _feet_clear(world, top, right, half_low, g):
			half_low = half_top
			if not _feet_clear(world, top, right, half_low, g):
				bents.append(null)
				continue
		var tops: Array[Vector3] = []
		var lows: Array[Vector3] = []
		for s: float in [-1.0, 1.0]:
			# The cap follows the roll, so both posts reach the deck.
			var t: Vector3 = top + f.basis.x * s * half_top
			var l: Vector3 = top + right * s * half_low
			l.y = _ground(world, l.x, l.z, g)
			tops.append(t)
			lows.append(l)
			beam(kit, l, t, 0.075, col, right)
			small.block(l + Vector3(-0.16, -0.1, -0.16), l + Vector3(0.16, 0.12, 0.16), ModelStyle.matte(Palette.color("concrete")), 0.0)
		beam(kit, tops[0], tops[1], 0.09, col, f.basis.y)
		var levels: Array[float] = []
		var y: float = top.y - 2.4
		while y > g + 0.8:
			levels.append(y)
			y -= 2.4
		var prev_l: Vector3 = tops[0]
		var prev_r: Vector3 = tops[1]
		var flip: bool = false
		for ly: float in levels:
			var t: float = clampf((top.y - ly) / maxf(h, 0.01), 0.0, 1.0)
			var pl: Vector3 = tops[0].lerp(lows[0], t)
			var pr: Vector3 = tops[1].lerp(lows[1], t)
			beam(small, pl, pr, 0.065, col, Vector3.UP)
			if flip:
				beam(small, prev_l, pr, 0.055, dark, f.basis.z)
			else:
				beam(small, prev_r, pl, 0.055, dark, f.basis.z)
			flip = not flip
			prev_l = pl
			prev_r = pr
		if levels.is_empty() and h > 1.0:
			beam(small, lows[0].lerp(tops[0], 0.08), tops[1], 0.05, dark, f.basis.z)
			beam(small, lows[1].lerp(tops[1], 0.08), tops[0], 0.05, dark, f.basis.z)
		bents.append({"tops": tops, "lows": lows, "top_y": top.y, "levels": levels})
	# Stringers between neighbor bents at each shared level, and a brace.
	for k: int in bents.size() - 1:
		if bents[k] == null or bents[k + 1] == null:
			continue
		var a: Dictionary = bents[k]
		var b: Dictionary = bents[k + 1]
		var la: Array[float] = a["levels"]
		var lb: Array[float] = b["levels"]
		for s: int in 2:
			var ta: Vector3 = (a["tops"] as Array[Vector3])[s]
			var lo_a: Vector3 = (a["lows"] as Array[Vector3])[s]
			var tb: Vector3 = (b["tops"] as Array[Vector3])[s]
			var lo_b: Vector3 = (b["lows"] as Array[Vector3])[s]
			var shared: int = mini(la.size(), lb.size())
			for i: int in shared:
				var pa: Vector3 = ta.lerp(lo_a, clampf((float(a["top_y"]) - la[i]) / maxf(float(a["top_y"]) - lo_a.y, 0.01), 0.0, 1.0))
				var pb: Vector3 = tb.lerp(lo_b, clampf((float(b["top_y"]) - lb[i]) / maxf(float(b["top_y"]) - lo_b.y, 0.01), 0.0, 1.0))
				# No stringer through a path's walking space between two
				# bents that stand either side of it.
				if not _clear_of_paths(world, pa, pb):
					continue
				beam(small, pa, pb, 0.05, col, Vector3.UP)
				if i == 0:
					beam(small, ta, pb, 0.045, dark, Vector3.UP)


## True when a beam from a to b passes through no path's box (its deck up
## to its clearance).
static func _clear_of_paths(world: World, a: Vector3, b: Vector3) -> bool:
	if world == null or world.width <= 0:
		return true
	var n: int = maxi(2, ceili(a.distance_to(b)))
	for i: int in n + 1:
		var p: Vector3 = a.lerp(b, float(i) / float(n))
		for e: Dictionary in world.elements_at(_tile_of(p)):
			if int(e["kind"]) == World.EL_PATH and float(e["from"]) < p.y + 0.1 and float(e["to"]) > p.y - 0.1:
				return false
	return true


## True when both feet of a splayed pair, half apart beside top along
## right, stand clear of anything built (_under_clear, pad reach included).
static func _feet_clear(world: World, top: Vector3, right: Vector3, half: float, g: float) -> bool:
	for s: float in [-1.0, 1.0]:
		for reach: float in [0.0, 0.25]:
			var at: Vector3 = top + right * s * (half + reach)
			if not _under_clear(world, at, g, top.y):
				return false
	return true


## Mine trestles: two square posts with a cap and an X brace, every 4 m.
static func _trestle(kit: MeshKit, small: MeshKit, seg: TrackSegment, col: Color, world: World) -> void:
	var count: int = _count(seg.length, 4.0)
	for k: int in count:
		var picked: Variant = _pick(seg, world, k, count, -0.4, MIN_UP)
		if picked == null:
			var side: Dictionary = _side_spot(seg, world, k, count, -0.4, MIN_UP, false)
			if not side.is_empty():
				_side_post(kit, small, (side["feet"] as Array[Vector3])[0], side["top"] as Vector3, col, true)
			continue
		var f: Transform3D = picked
		var right: Vector3 = _flat_right(f)
		if right == Vector3.ZERO:
			continue
		var top: Vector3 = seat(f, -0.4)
		var g: float = _ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.4:
			continue
		var spread: float = 0.75 + h * 0.06
		if not _feet_clear(world, top, right, spread, g):
			spread = 0.75
			if not _feet_clear(world, top, right, spread, g):
				continue
		# The cap follows the roll, so both posts reach the track, and is
		# narrower on steep roll, so it stays under it.
		var cap: float = lerpf(0.75, 0.42, clampf(absf(f.basis.x.y) / 0.4, 0.0, 1.0))
		var tl: Vector3 = top - f.basis.x * cap
		var tr: Vector3 = top + f.basis.x * cap
		var bl: Vector3 = top - right * spread
		var br: Vector3 = top + right * spread
		bl.y = _ground(world, bl.x, bl.z, g)
		br.y = _ground(world, br.x, br.z, g)
		beam(kit, bl, tl, 0.09, col, right)
		beam(kit, br, tr, 0.09, col, right)
		var lip: float = lerpf(0.15, 0.0, roll_share(f))
		beam(kit, tl - f.basis.x * lip, tr + f.basis.x * lip, 0.08, col, f.basis.y)
		if h > 1.2:
			beam(small, bl.lerp(tl, 0.1), tr.lerp(br, 0.1), 0.05, col, f.basis.z)
			beam(small, br.lerp(tr, 0.1), tl.lerp(bl, 0.1), 0.05, col, f.basis.z)


## Mouse track: one thin square column with a T bar and knee braces.
static func _light_frame(kit: MeshKit, small: MeshKit, seg: TrackSegment, col: Color, world: World) -> void:
	var count: int = _count(seg.length, 4.5)
	# Column feet and tops, for the ties between neighbors.
	var prev: Array[Vector3] = []
	for k: int in count:
		var picked: Variant = _pick(seg, world, k, count, -0.26, MIN_UP)
		if picked == null:
			var side: Dictionary = _side_spot(seg, world, k, count, -0.26, MIN_UP, false)
			if not side.is_empty():
				_side_post(kit, small, (side["feet"] as Array[Vector3])[0], side["top"] as Vector3, col, false)
			continue
		var f: Transform3D = picked
		var right: Vector3 = _flat_right(f)
		if right == Vector3.ZERO:
			continue
		var top: Vector3 = seat(f, -0.26)
		var g: float = _ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		beam(kit, Vector3(top.x, g, top.z), top, 0.08, col, right)
		# The T bar follows the roll, under the track.
		var bar: float = lerpf(0.5, 0.3, roll_share(f))
		beam(small, top - f.basis.x * bar, top + f.basis.x * bar, 0.05, col, f.basis.y)
		# Tall neighbors get a tie and a diagonal, so they read as one frame.
		var foot: Vector3 = Vector3(top.x, g, top.z)
		if not prev.is_empty() and h > 3.0 and prev[0].distance_to(foot) < 7.0:
			var mid_a: Vector3 = prev[0].lerp(prev[1], 0.5)
			var mid_b: Vector3 = foot.lerp(top, 0.5)
			beam(small, mid_a, mid_b, 0.035, col)
			beam(small, prev[0].lerp(prev[1], 0.12), mid_b, 0.03, col)
		prev = [foot, top]
		if h > 2.5:
			var knee: Vector3 = top + Vector3(0.0, -1.0, 0.0)
			for s: float in [-1.0, 1.0]:
				beam(small, knee, top + f.basis.x * s * bar * 0.9, 0.035, col)
		footing(kit, Vector3(top.x, g, top.z), 0.3)


## Inverted track: a column beside the track with an arm over the spine.
static func _gallows(kit: MeshKit, small: MeshKit, seg: TrackSegment, col: Color, world: World) -> void:
	var count: int = _count(seg.length, 8.0)
	var flange: Color = ModelStyle.metal(Palette.shade(col, 0.85))
	for k: int in count:
		var f: Transform3D = _at(seg, seg.length, k, count)
		var right: Vector3 = _flat_right(f)
		if f.basis.y.y < MIN_UP or right == Vector3.ZERO:
			continue
		var spine_top: Vector3 = f.origin + f.basis.y * (HANG + 0.75)
		# The column stands on the inside of a bank or turn, where hanging
		# cars do not swing; on straight track the sides take turns.
		var side: float = 1.0 if (k + int(absf(spine_top.x * 0.25))) % 2 == 0 else -1.0
		var lean: float = f.basis.y.dot(right)
		var fa: Vector3 = -frame(seg, maxf(0.0, seg.length * (float(k) + 0.5) / float(count) - 1.0)).basis.z
		var fb: Vector3 = -frame(seg, minf(seg.length, seg.length * (float(k) + 0.5) / float(count) + 1.0)).basis.z
		var turn: float = (fb - fa).dot(right)
		if absf(lean) > 0.08:
			side = signf(lean)
		elif absf(turn) > 0.02:
			side = signf(turn)
		var arm_y: float = spine_top.y + 0.35
		# Farther out, or on the other side, where something stands at the
		# usual spot; the arm then has to pass clear as well.
		var foot: Vector3 = Vector3.ZERO
		var g: float = 0.0
		var found: bool = false
		var reach: float = 2.2
		var own: Vector2i = _tile_of(spine_top)
		while reach <= REACH + 0.01 and not found:
			for s: float in [side, -side]:
				var at: Vector3 = spine_top + right * s * reach
				var ga: float = _ground(world, at.x, at.z, spine_top.y - 6.0)
				# On the track's own tile nothing else may stand in its
				# clearance, so only what lies under the cars matters. On
				# another tile the column and its arm must pass clear of all.
				if _tile_of(at) == own:
					if not _under_clear(world, at, ga, arm_y - 3.5):
						continue
				elif not _post_clear(world, at, ga, arm_y) or not _arm_clear(world, at, Vector3(spine_top.x, arm_y, spine_top.z)):
					continue
				foot = at
				g = ga
				side = s
				found = true
				break
			reach += 0.8
		if not found:
			continue
		foot.y = g
		var h: float = arm_y - g
		if h < 1.0:
			continue
		var r0: float = clampf(0.18 + h * 0.008, 0.18, 0.3)
		kit.cylinder(Vector3(foot.x, g + 0.36, foot.z), Vector3(foot.x, arm_y + 0.1, foot.z), r0, r0 * 0.75, 8, col, true)
		kit.cylinder(Vector3(foot.x, g + 0.36, foot.z), Vector3(foot.x, g + 0.46, foot.z), r0 * 1.55, r0 * 1.55, 8, flange, true, false)
		footing(kit, foot, r0 * 2.3)
		var over: Vector3 = Vector3(spine_top.x, arm_y, spine_top.z)
		beam(kit, Vector3(foot.x, arm_y, foot.z), over - right * side * 0.2, 0.15, col, Vector3.UP)
		beam(small, over, spine_top + Vector3(0.0, -0.05, 0.0), 0.1, col, right)
		# A knee brace under the arm.
		beam(small, Vector3(foot.x, arm_y - 1.1, foot.z), Vector3(foot.x, arm_y, foot.z).lerp(over, 0.55), 0.06, col)
