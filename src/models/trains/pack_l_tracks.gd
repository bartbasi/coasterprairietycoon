# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Rails and supports of the pack l track looks (pack_l.gd lists them).
## Frames as in track_looks.gd: the drawn rail frame, x right, y up, -z the way
## trains run. Supports use the shared helpers of track_looks.gd to step aside
## from anything built under the track, so only their shapes are new.

const T = preload("res://src/models/trains/track_looks.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

const GAUGE: float = 0.55
## Pipeline: the side rails the cars run between, and the spine under them.
const PIPE_X: float = 0.95
const PIPE_Y: float = 0.42
const PIPE_SPINE: float = -0.42
## Pipeline hoops: half width and height over the side rails.
const HOOP_W: float = 1.05
const HOOP_H: float = 1.85
## Skyline: the lower chords of the box girder.
const SKY_CHORD: float = 0.3
const SKY_LOW: float = -0.74
## Cloud: the big round spine.
const CLOUD_SPINE_R: float = 0.3
const CLOUD_SPINE_Y: float = -0.66
## Superbike launch tube: arch radius and the height of its center over the
## rail, and its floor. The crown stays under the 3 m the type keeps clear.
const TUBE_R: float = 1.6
const TUBE_Y: float = 1.2
const TUBE_FLOOR: float = -1.0
## Blade: how far each foot of the legs over a crossing stands from the
## middle, along the blade, so both feet clear the tile under it.
const STRADDLE: float = 3.2


static func build_track(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	match kind:
		"floorless_spine":
			_floorless(kit, small, seg, frames, look)
		"blade_rail":
			_blade(kit, small, seg, frames, look)
		"superbike_track":
			_superbike(kit, small, seg, frames, look)
		"pipeline_rings":
			_pipeline(kit, small, seg, frames, look)
		"storm_rail":
			_storm(kit, small, seg, frames, look)
		"skyline_girder":
			_skyline(kit, small, seg, frames, look)
		"iron_timber":
			_iron_timber(kit, small, seg, frames, look)
		"cloud_spine":
			_cloud(kit, small, seg, frames, look)


static func build_supports(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> bool:
	match kind:
		"floorless_spine":
			_box_columns(kit, small, seg, look, world)
		"blade_rail":
			_slim_posts(kit, small, seg, look, world)
		"superbike_track":
			_fork_columns(kit, small, seg, look, world)
		"pipeline_rings":
			_cradle_columns(kit, small, seg, look, world)
		"storm_rail":
			_pylons(kit, small, seg, look, world)
		"skyline_girder":
			_towers(kit, small, seg, look, world)
		"iron_timber":
			_bents(kit, small, seg, look, world)
		"cloud_spine":
			_masts(kit, small, seg, look, world)
		_:
			return false
	return true


# Shapes ----------------------------------------------------------------------

## A rectangle with cut corners: half sizes hw and hh, corners cut by c.
static func cut_rect(hw: float, hh: float, c: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-hw + c, -hh), Vector2(hw - c, -hh), Vector2(hw, -hh + c), Vector2(hw, hh - c),
		Vector2(hw - c, hh), Vector2(-hw + c, hh), Vector2(-hw, hh - c), Vector2(-hw, -hh + c),
	])


## A flat face along the frames on one side, from (x, y0) to (x, y1),
## facing out along x's sign.
static func side_strip(kit: MeshKit, frames: Array[Transform3D], x: float, y0: float, y1: float, col: Color) -> void:
	var n: Vector2 = Vector2(signf(x), 0.0)
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(x, y0), Vector2(x, y1)]), PackedVector2Array([n, n]), col)


## Horizontal forward of a frame (square to its flat right), or zero.
static func flat_forward(f: Transform3D) -> Vector3:
	var right: Vector3 = T._flat_right(f)
	if right == Vector3.ZERO:
		return Vector3.ZERO
	return Vector3.UP.cross(right).normalized()


## A basis turned to the track's heading: x right, y up, z backward.
static func heading(f: Transform3D) -> Basis:
	var right: Vector3 = T._flat_right(f)
	if right == Vector3.ZERO:
		return Basis.IDENTITY
	return Basis(right, Vector3.UP, right.cross(Vector3.UP).normalized())


# Track -----------------------------------------------------------------------

## Floorless: two round rails on plate ties over a tall box spine a shade
## darker, a stripe of the support color down its sides and a collar at
## every joint.
static func _floorless(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var spine: Color = ModelStyle.gloss(Palette.shade(base, 0.8))
	var tie: Color = ModelStyle.gloss(Palette.shade(base, 0.62))
	var band: Color = ModelStyle.gloss(look["support"] as Color)
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.11, 6), Vector2(side, 0.0), rail)
	T.sweep(kit, frames, cut_rect(0.24, 0.3, 0.07), Vector2(0.0, -0.74), spine, false)
	for s: float in [-1.0, 1.0]:
		side_strip(small, frames, s * 0.246, -0.68, -0.56, band)
	var count: int = T._count(seg.length, 1.2)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		for s: float in [-1.0, 1.0]:
			T.beam(small, f * Vector3(s * GAUGE, -0.07, 0.0), f * Vector3(s * 0.16, -0.45, 0.0), 0.05, tie, f.basis.z)
	var joints: int = T._count(seg.length, 4.0)
	for k: int in joints:
		var f: Transform3D = T._at(seg, seg.length, k, joints)
		T.fbox(small, f, Vector3(0.0, -0.74, 0.0), Vector3(0.27, 0.33, 0.05), tie, 0.0)


## Blade: one narrow I beam. A bright running flange on top, the web in a
## dark shade with stiffener plates every meter, a bottom flange in the rail
## color.
static func _blade(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var flange: Color = ModelStyle.gloss(base)
	var web: Color = ModelStyle.gloss(Palette.shade(base, 0.7))
	var steel: Color = ModelStyle.metal(Palette.color("steel"))
	T.sweep(kit, frames, T.rect(0.15, 0.045), Vector2(0.0, -0.045), flange, false)
	T.sweep(small, frames, T.rect(0.1, 0.012), Vector2(0.0, 0.006), steel, false)
	T.sweep(kit, frames, T.rect(0.035, 0.2), Vector2(0.0, -0.29), web, false)
	T.sweep(kit, frames, T.rect(0.12, 0.04), Vector2(0.0, -0.53), flange, false)
	var count: int = T._count(seg.length, 1.0)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, -0.29, 0.0), Vector3(0.11, 0.2, 0.014), web, 0.0)


## Superbike: two rails over a third tube, laced together in a zigzag so the
## track reads as a triangle of steel; ties across the rails.
static func _superbike(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var chord: Color = ModelStyle.gloss(Palette.shade(base, 0.6))
	var lace: Color = ModelStyle.gloss(Palette.shade(base, 0.8))
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.1, 6), Vector2(side, 0.0), rail)
	T.sweep(kit, frames, MeshKit.ring_shape(0.14, 6), Vector2(0.0, -0.78), chord)
	var count: int = T._count(seg.length, 1.0)
	var step: float = seg.length / float(count)
	for k: int in count:
		var d0: float = float(k) * step
		var fa: Transform3D = T.frame(seg, d0)
		var fm: Transform3D = T.frame(seg, d0 + step * 0.5)
		var fb: Transform3D = T.frame(seg, d0 + step)
		var low: Vector3 = fm * Vector3(0.0, -0.7, 0.0)
		for s: float in [-1.0, 1.0]:
			T.beam(small, fa * Vector3(s * GAUGE, -0.08, 0.0), low, 0.035, lace, fm.basis.z)
			T.beam(small, low, fb * Vector3(s * GAUGE, -0.08, 0.0), 0.035, lace, fm.basis.z)
		T.fbox(small, fm, Vector3(0.0, -0.1, 0.0), Vector3(GAUGE, 0.03, 0.05), chord, 0.0)
	if seg.flags & TrackSegment.FLAG_LAUNCH:
		_launch_tube(kit, small, seg, frames, look)


## Superbike launch track runs in a tube, so the train bursts out of it into
## daylight: an arched shell with a floor, black inside, ribs in the rail
## color, and a lit strip along the crown outside and in.
static func _launch_tube(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var shell: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.55))
	var inside: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.12))
	var rib: Color = ModelStyle.gloss(look["rail"] as Color)
	var lit: Color = ModelStyle.glow(look["rail"] as Color)
	var outer: PackedVector2Array = PackedVector2Array([Vector2(TUBE_R, TUBE_FLOOR)])
	var out_n: PackedVector2Array = PackedVector2Array([Vector2(1.0, 0.0)])
	var inner: PackedVector2Array = PackedVector2Array([Vector2(TUBE_R - 0.12, TUBE_FLOOR + 0.05)])
	var in_n: PackedVector2Array = PackedVector2Array([Vector2(-1.0, 0.0)])
	for k: int in 7:
		var a: float = PI * float(k) / 6.0
		var n: Vector2 = Vector2(cos(a), sin(a))
		outer.append(Vector2(0.0, TUBE_Y) + n * TUBE_R)
		out_n.append(n)
		inner.append(Vector2(0.0, TUBE_Y) + n * (TUBE_R - 0.12))
		in_n.append(-n)
	outer.append(Vector2(-TUBE_R, TUBE_FLOOR))
	out_n.append(Vector2(-1.0, 0.0))
	inner.append(Vector2(-TUBE_R + 0.12, TUBE_FLOOR + 0.05))
	in_n.append(Vector2(1.0, 0.0))
	T.sweep_strip(kit, frames, outer, out_n, shell)
	T.sweep_strip(kit, frames, inner, in_n, inside)
	var down: PackedVector2Array = PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.0, -1.0)])
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(-TUBE_R, TUBE_FLOOR), Vector2(TUBE_R, TUBE_FLOOR)]), down, shell)
	var crown: float = TUBE_Y + TUBE_R
	_top(small, frames, -0.16, 0.16, crown + 0.02, lit)
	var lamp_n: PackedVector2Array = PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.0, -1.0)])
	T.sweep_strip(small, frames, PackedVector2Array([Vector2(-0.12, crown - 0.14), Vector2(0.12, crown - 0.14)]), lamp_n, lit)
	var ribs: int = T._count(seg.length, 2.0)
	for k: int in ribs:
		var f: Transform3D = T._at(seg, seg.length, k, ribs)
		var prev: Vector3 = f * Vector3(TUBE_R + 0.05, TUBE_FLOOR, 0.0)
		for i: int in 7:
			var a: float = PI * float(i) / 6.0
			var q: Vector3 = f * Vector3(cos(a) * (TUBE_R + 0.05), TUBE_Y + sin(a) * (TUBE_R + 0.05), 0.0)
			T.beam(small, prev, q, 0.09, rib, f.basis.z)
			prev = q
		T.beam(small, prev, f * Vector3(-TUBE_R - 0.05, TUBE_FLOOR, 0.0), 0.09, rib, f.basis.z)


## Pipeline: two side rails at the height of the cars' wheels, a spine under
## them, a U shaped cradle every 1.6 m and a hoop over the cars every 3.2 m,
## so the train runs through a pipe. Every other hoop has a lamp at its top.
static func _pipeline(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var deep: Color = ModelStyle.gloss(Palette.shade(base, 0.62))
	var hoop: Color = rail
	var lamp: Color = ModelStyle.glow(Palette.color("bulb"))
	for side: float in [-PIPE_X, PIPE_X]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.1, 6), Vector2(side, PIPE_Y), rail)
	T.sweep(kit, frames, MeshKit.ring_shape(0.15, 6), Vector2(0.0, PIPE_SPINE), deep)
	var count: int = T._count(seg.length, 1.6)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var prev: Vector3 = f * Vector3(-PIPE_X, PIPE_Y, 0.0)
		for i: int in range(1, 7):
			var a: float = PI + PI * float(i) / 6.0
			var q: Vector3 = f * Vector3(cos(a) * PIPE_X, PIPE_Y + sin(a) * (PIPE_Y - PIPE_SPINE), 0.0)
			T.beam(small, prev, q, 0.045, deep, f.basis.z)
			prev = q
	var hoops: int = T._count(seg.length, 3.2)
	for k: int in hoops:
		var f: Transform3D = T._at(seg, seg.length, k, hoops)
		var prev: Vector3 = f * Vector3(HOOP_W, PIPE_Y, 0.0)
		for i: int in range(1, 9):
			var a: float = PI * float(i) / 8.0
			var q: Vector3 = f * Vector3(cos(a) * HOOP_W, PIPE_Y + sin(a) * HOOP_H, 0.0)
			T.beam(kit, prev, q, 0.055, hoop, f.basis.z)
			prev = q
		if (k + int(seg.length)) % 2 == 0:
			T.fbox(small, f, Vector3(0.0, PIPE_Y + HOOP_H - 0.1, 0.0), Vector3(0.09, 0.05, 0.09), lamp, 0.0)


# Supports --------------------------------------------------------------------

## Where support k of count stands: the frame, or null after drawing the
## shared side post when something lies under the track's own spot.
static func _spot(kit: MeshKit, small: MeshKit, seg: TrackSegment, world: World, k: int, count: int, under: float, col: Color) -> Variant:
	var picked: Variant = T._pick(seg, world, k, count, under, T.MIN_UP)
	if picked == null:
		var side: Dictionary = T._side_spot(seg, world, k, count, under, T.MIN_UP, false)
		if not side.is_empty():
			T._side_post(kit, small, (side["feet"] as Array[Vector3])[0], side["top"] as Vector3, col, false)
	return picked


## Floorless: square columns with a dark collar and a broad cap under the
## spine. Tall track stands on a portal of two square legs with ties.
static func _box_columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -1.06
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var cap: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.6))
	var count: int = T._count(seg.length, 8.0)
	for k: int in count:
		var picked: Variant = _spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var b: Basis = heading(f)
		var right: Vector3 = T._flat_right(f)
		kit.box(Transform3D(b, top + Vector3(0.0, -0.1, 0.0)), Vector3(0.44, 0.1, 0.34), cap)
		var spread: float = clampf(h * 0.07, 1.3, 3.2)
		if h > 14.0 and right != Vector3.ZERO and T._under_clear(world, top + right * spread, g, top.y) and T._under_clear(world, top - right * spread, g, top.y):
			var legs: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + right * s * spread
				foot.y = T._ground(world, foot.x, foot.z, g)
				legs.append(foot)
				var leg_top: float = top.y - 0.3
				kit.box(Transform3D(b, Vector3(foot.x, (foot.y + leg_top) * 0.5, foot.z)), Vector3(0.24, (leg_top - foot.y) * 0.5, 0.24), col, 0.0)
				T.footing(kit, foot, 0.6)
			kit.box(Transform3D(b, top + Vector3(0.0, -0.38, 0.0)), Vector3(spread + 0.26, 0.16, 0.24), col, 0.0)
			var y: float = top.y - 6.0
			while y > g + 3.0:
				var a: Vector3 = Vector3(legs[0].x, y, legs[0].z)
				var c: Vector3 = Vector3(legs[1].x, y, legs[1].z)
				T.beam(small, a, c, 0.1, cap, Vector3.UP)
				y -= 6.0
			continue
		var half: float = clampf(0.2 + h * 0.006, 0.2, 0.34)
		var post_top: float = top.y - 0.2
		kit.box(Transform3D(b, Vector3(top.x, (g + post_top) * 0.5, top.z)), Vector3(half, (post_top - g) * 0.5, half), col, 0.0)
		if h > 2.0:
			kit.box(Transform3D(b, Vector3(top.x, post_top - minf(1.0, h * 0.3), top.z)), Vector3(half + 0.04, 0.08, half + 0.04), cap, 0.0)
		T.footing(kit, Vector3(top.x, g, top.z), half * 2.4)


## Blade: slim round posts with a hazard band in the rail color and a
## saddle under the beam. Tall track gets two posts splayed along the track,
## an upside down V seen from the side.
static func _slim_posts(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -0.58
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var band: Color = ModelStyle.gloss(look["rail"] as Color)
	var count: int = T._count(seg.length, 6.0)
	for k: int in count:
		if _blade_straddle(kit, small, seg, world, k, count, under, col, band):
			continue
		var picked: Variant = T._pick(seg, world, k, count, under, T.MIN_UP)
		if picked == null:
			_blade_gate(kit, small, seg, world, k, count, under, col, band)
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var b: Basis = heading(f)
		kit.box(Transform3D(b, top + Vector3(0.0, -0.06, 0.0)), Vector3(0.16, 0.06, 0.22), col, 0.0)
		var r0: float = clampf(0.11 + h * 0.004, 0.11, 0.19)
		var fwd: Vector3 = flat_forward(f)
		var spread: float = clampf(h * 0.12, 1.2, 4.0)
		if h > 12.0 and fwd != Vector3.ZERO and T._under_clear(world, top + fwd * spread, g, top.y) and T._under_clear(world, top - fwd * spread, g, top.y):
			var feet: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + fwd * s * spread
				foot.y = T._ground(world, foot.x, foot.z, g)
				feet.append(foot)
				kit.cylinder(foot + Vector3(0.0, 0.2, 0.0), top + Vector3(0.0, -0.12, 0.0), r0, r0 * 0.8, 6, col, false)
				T.footing(kit, foot, r0 * 2.6)
			var ty: float = g + h * 0.45
			var t: float = (ty - g) / maxf(0.1, h - 0.12)
			T.beam(small, feet[0].lerp(top, t), feet[1].lerp(top, t), 0.06, col, Vector3.UP)
			continue
		kit.cylinder(Vector3(top.x, g + 0.25, top.z), top + Vector3(0.0, -0.12, 0.0), r0, r0 * 0.78, 6, col, false)
		if h > 3.0:
			var by: float = g + minf(h * 0.35, 2.4)
			kit.cylinder(Vector3(top.x, by, top.z), Vector3(top.x, by + 0.3, top.z), r0 + 0.02, r0 + 0.02, 6, band, false, false)
		T.footing(kit, Vector3(top.x, g, top.z), r0 * 2.6)


## Blade over other track or a path crossing under its even spot: two posts
## splayed along the blade, feet a tile apart either side of what is under,
## so the lower train runs between the legs. False when the spot is clear
## (the usual post stands there) or a foot has no room.
static func _blade_straddle(kit: MeshKit, small: MeshKit, seg: TrackSegment, world: World, k: int, count: int, under: float, col: Color, band: Color) -> bool:
	var f: Transform3D = T.frame(seg, (float(k) + 0.5) * seg.length / float(count))
	if f.basis.y.y < T.MIN_UP:
		return false
	var top: Vector3 = T.seat(f, under)
	var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
	var h: float = top.y - g
	var fwd: Vector3 = flat_forward(f)
	if h < 4.0 or fwd == Vector3.ZERO or T._under_clear(world, top, g, top.y):
		return false
	var spread: float = STRADDLE
	for s: float in [-1.0, 1.0]:
		if not T._under_clear(world, top + fwd * s * spread, g, top.y):
			return false
	var r0: float = clampf(0.12 + h * 0.004, 0.12, 0.2)
	for s: float in [-1.0, 1.0]:
		var foot: Vector3 = top + fwd * s * spread
		foot.y = T._ground(world, foot.x, foot.z, g)
		kit.cylinder(foot + Vector3(0.0, 0.2, 0.0), top + Vector3(0.0, -0.12, 0.0), r0, r0 * 0.8, 6, col, false)
		T.footing(kit, foot, r0 * 2.6)
		var band_at: Vector3 = foot.lerp(top, 0.25)
		kit.cylinder(band_at, foot.lerp(top, 0.25 + 0.3 / maxf(1.0, h)), r0 + 0.02, r0 + 0.02, 6, band, false, false)
	kit.box(Transform3D(heading(f), top + Vector3(0.0, -0.06, 0.0)), Vector3(0.16, 0.06, 0.3), band, 0.0)
	return true


## Blade over other track or a path: a gate of two slim posts either side of
## what is underneath, a cross beam under the blade and the hazard band on
## both posts, so the lower track threads through it. One post and an arm
## when only one side is clear.
static func _blade_gate(kit: MeshKit, small: MeshKit, seg: TrackSegment, world: World, k: int, count: int, under: float, col: Color, band: Color) -> void:
	var side: Dictionary = T._side_spot(seg, world, k, count, under, T.MIN_UP, true)
	if side.is_empty():
		return
	var feet: Array[Vector3] = side["feet"]
	var top: Vector3 = side["top"]
	if feet.size() < 2:
		T._side_post(kit, small, feet[0], top, col, false)
		return
	var tops: Array[Vector3] = []
	for foot: Vector3 in feet:
		var t: Vector3 = Vector3(foot.x, top.y - 0.1, foot.z)
		tops.append(t)
		var h: float = t.y - foot.y
		var r0: float = clampf(0.12 + h * 0.004, 0.12, 0.2)
		kit.cylinder(foot + Vector3(0.0, 0.25, 0.0), t, r0, r0 * 0.8, 6, col, false)
		T.footing(kit, foot, r0 * 2.6)
		if h > 3.0:
			var by: float = foot.y + minf(h * 0.35, 2.4)
			kit.cylinder(Vector3(foot.x, by, foot.z), Vector3(foot.x, by + 0.3, foot.z), r0 + 0.02, r0 + 0.02, 6, band, false, false)
		if h > 2.0:
			T.beam(small, t + Vector3(0.0, -0.9, 0.0), t.lerp(top, 0.3), 0.05, col)
	T.beam(kit, tops[0], tops[1], 0.12, col, Vector3.UP)
	var f: Transform3D = side["f"]
	kit.box(Transform3D(heading(f), top + Vector3(0.0, -0.06, 0.0)), Vector3(0.16, 0.06, 0.22), band, 0.0)


## Superbike: round columns that fork into a Y under the rails. Track close
## to the ground sits on a race kerb striped red and white instead, and tall
## track gets two braces down to the ground.
static func _fork_columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -0.92
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var red: Color = ModelStyle.gloss(Palette.color("red"))
	var white: Color = ModelStyle.gloss(Palette.color("white"))
	var count: int = T._count(seg.length, 6.0)
	for k: int in count:
		var picked: Variant = _spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.3:
			continue
		var b: Basis = heading(f)
		if h < 1.4:
			# A kerb block: four stripes along the track.
			for i: int in 4:
				var z: float = (float(i) - 1.5) * 0.5
				kit.box(Transform3D(b, Vector3(top.x, (g + top.y) * 0.5, top.z) + b.z * z), Vector3(0.42, (top.y - g) * 0.5, 0.25), red if i % 2 == 0 else white, 0.0)
			continue
		var right: Vector3 = T._flat_right(f)
		var fork: float = top.y - minf(1.0, h * 0.4)
		kit.cylinder(Vector3(top.x, g + 0.3, top.z), Vector3(top.x, top.y - 0.05, top.z), 0.18, 0.15, 8, col, false)
		if right != Vector3.ZERO:
			for s: float in [-1.0, 1.0]:
				var arm_top: Vector3 = f * Vector3(s * GAUGE, -0.12, 0.0)
				T.beam(small, Vector3(top.x, fork, top.z), arm_top, 0.06, col, f.basis.z)
		T.footing(kit, Vector3(top.x, g, top.z), 0.42)
		if h > 12.0 and right != Vector3.ZERO:
			var spread: float = clampf(h * 0.18, 2.0, 5.0)
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = Vector3(top.x, g, top.z) + right * s * spread
				foot.y = T._ground(world, foot.x, foot.z, g)
				if not T._under_clear(world, foot, foot.y, top.y):
					continue
				T.beam(kit, foot + Vector3(0.0, 0.2, 0.0), Vector3(top.x, g + h * 0.5, top.z), 0.09, col, Vector3.UP)
				T.footing(kit, foot, 0.3)


## Pipeline: round columns with a flared head under the spine and two arms
## out to the side rails. Tall track gets a portal of two round legs.
static func _cradle_columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = PIPE_SPINE - 0.16
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var dark: Color = ModelStyle.gloss(Palette.shade(look["support"] as Color, 0.7))
	var count: int = T._count(seg.length, 7.0)
	for k: int in count:
		var picked: Variant = _spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var right: Vector3 = T._flat_right(f)
		var spread: float = clampf(h * 0.07, 1.4, 3.0)
		if h > 14.0 and right != Vector3.ZERO and T._under_clear(world, top + right * spread, g, top.y) and T._under_clear(world, top - right * spread, g, top.y):
			var legs: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + right * s * spread
				foot.y = T._ground(world, foot.x, foot.z, g)
				legs.append(foot)
				kit.cylinder(foot + Vector3(0.0, 0.3, 0.0), Vector3(foot.x, top.y - 0.3, foot.z), 0.22, 0.17, 8, col, false)
				T.footing(kit, foot, 0.55)
			T.beam(kit, Vector3(legs[0].x, top.y - 0.25, legs[0].z), Vector3(legs[1].x, top.y - 0.25, legs[1].z), 0.16, col, Vector3.UP)
			var y: float = top.y - 7.0
			while y > g + 3.0:
				T.beam(small, Vector3(legs[0].x, y, legs[0].z), Vector3(legs[1].x, y, legs[1].z), 0.09, dark, Vector3.UP)
				y -= 7.0
		else:
			var head: float = top.y - minf(0.7, h * 0.4)
			kit.cylinder(Vector3(top.x, g + 0.3, top.z), Vector3(top.x, head, top.z), 0.2, 0.17, 8, col, false)
			kit.cylinder(Vector3(top.x, head, top.z), Vector3(top.x, top.y, top.z), 0.17, 0.34, 8, col, true)
			T.footing(kit, Vector3(top.x, g, top.z), 0.48)
		if right != Vector3.ZERO and h > 1.2:
			for s: float in [-1.0, 1.0]:
				T.beam(small, Vector3(top.x, top.y - 0.1, top.z), f * Vector3(s * PIPE_X, PIPE_Y - 0.14, 0.0), 0.06, dark, f.basis.z)


# Bold track ------------------------------------------------------------------

## The bold track of a look at middle (level 1) or far (level 2) zoom, in the
## style of track_far.gd: bright tops, dark sides and a glowing edge line, so
## each look keeps its own outline when the camera pulls back (one beam for
## the blade, hoops for the pipeline). True when the look draws its own bold
## track and columns, false for the usual one. Called from pack_l.gd's
## build_far(), which track_far.gd calls.
static func build_far(kind: String, kit: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary, world: World, level: int) -> bool:
	var far: bool = level >= 2
	var rail_c: Color = _bold(look["rail"] as Color)
	var bright: Color = ModelStyle.gloss(rail_c)
	var dark: Color = ModelStyle.gloss(Palette.shade(rail_c, 0.78))
	var deep: Color = ModelStyle.gloss(Palette.shade(rail_c, 0.42))
	var shine: Color = ModelStyle.glow(rail_c.lerp(Color.WHITE, 0.45))
	var half: float = 0.4 if far else 0.32
	match kind:
		"floorless_spine":
			if far:
				_band(kit, frames, dark, bright)
			else:
				_bold_rails(kit, frames, [-GAUGE, GAUGE], 0.0, bright, deep, shine)
			T.sweep(kit, frames, T.rect(0.34, 0.38), Vector2(0.0, -0.74), deep, false)
			for s: float in [-1.0, 1.0]:
				side_strip(kit, frames, s * 0.345, -0.72, -0.52, ModelStyle.gloss(_bold(look["support"] as Color)))
		"blade_rail":
			# The one beam drawn big in the rail color: a broad top flange with a
			# bright top, the web, and the bottom flange, so the line reads as
			# boldly as the floorless one and still as one I beam.
			var fw: float = 0.75 if far else 0.4
			var web_h: float = 0.42 if far else 0.32
			T.sweep(kit, frames, T.rect(fw, 0.13), Vector2(0.0, -0.13), dark, false)
			_top(kit, frames, -fw, fw, 0.005, bright)
			T.sweep(kit, frames, T.rect(fw * 0.4, web_h), Vector2(0.0, -0.26 - web_h), dark, false)
			T.sweep(kit, frames, T.rect(fw * 0.8, 0.1), Vector2(0.0, -0.36 - 2.0 * web_h), bright, false)
			_top(kit, frames, -0.14, 0.18, 0.015, shine)
			half = 0.28 if far else 0.2
		"superbike_track":
			if far:
				_band(kit, frames, dark, bright)
			else:
				_bold_rails(kit, frames, [-GAUGE, GAUGE], 0.0, bright, deep, shine)
			T.sweep(kit, frames, MeshKit.ring_shape(0.26, 6), Vector2(0.0, -0.78), deep, false)
			if seg.flags & TrackSegment.FLAG_LAUNCH:
				var tube: Color = ModelStyle.gloss(Palette.shade(_bold(look["support"] as Color), 0.55))
				var crown: float = TUBE_Y + TUBE_R
				T.sweep(kit, frames, T.rect(TUBE_R, (crown - TUBE_FLOOR) * 0.5), Vector2(0.0, (crown + TUBE_FLOOR) * 0.5), tube, false)
				_top(kit, frames, -0.3, 0.3, crown + 0.01, shine)
		"pipeline_rings":
			if far:
				T.sweep(kit, frames, T.rect(PIPE_X + 0.2, 0.2), Vector2(0.0, PIPE_Y - 0.12), dark, false)
				_top(kit, frames, -PIPE_X - 0.2, PIPE_X + 0.2, PIPE_Y + 0.09, bright)
			else:
				_bold_rails(kit, frames, [-PIPE_X, PIPE_X], PIPE_Y, bright, deep, shine)
			var hoops: int = T._count(seg.length, 3.2)
			var w: float = 0.16 if far else 0.11
			for k: int in hoops:
				var f: Transform3D = T._at(seg, seg.length, k, hoops)
				var steps: int = 4 if far else 6
				var prev: Vector3 = f * Vector3(HOOP_W, PIPE_Y, 0.0)
				for i: int in range(1, steps + 1):
					var a: float = PI * float(i) / float(steps)
					var q: Vector3 = f * Vector3(cos(a) * HOOP_W, PIPE_Y + sin(a) * HOOP_H, 0.0)
					T.beam(kit, prev, q, w, bright, f.basis.z)
					prev = q
		"storm_rail":
			var fin: Color = ModelStyle.gloss(_bold(look["train_color"] as Color))
			if far:
				# Far out the fin shows as a charged stripe down each side.
				_band(kit, frames, dark, bright)
				for s: float in [-1.0, 1.0]:
					side_strip(kit, frames, s * 0.955, -0.27, -0.03, fin)
			else:
				_bold_rails(kit, frames, [-GAUGE, GAUGE], 0.0, bright, deep, shine)
				T.sweep(kit, frames, T.rect(0.06, 0.2), Vector2(0.0, -0.28), fin, false)
			T.sweep(kit, frames, T.rect(0.3, 0.26), Vector2(0.0, -0.68), deep, false)
		"skyline_girder":
			if far:
				_band(kit, frames, dark, bright)
			else:
				_bold_rails(kit, frames, [-GAUGE, GAUGE], 0.0, bright, deep, shine)
				_top(kit, frames, -0.2, 0.2, -0.36, deep)
			T.sweep(kit, frames, T.rect(0.48, 0.2), Vector2(0.0, SKY_LOW), dark, false)
		"iron_timber":
			T.sweep(kit, frames, T.rect(0.95 if far else 0.85, 0.1), Vector2(0.0, -0.1), dark, false)
			_top(kit, frames, -0.95 if far else -0.85, 0.95 if far else 0.85, 0.005, bright)
			if not far:
				for x: float in [-GAUGE, GAUGE]:
					_top(kit, frames, x - 0.1, x + 0.1, 0.01, shine)
			T.sweep(kit, frames, T.rect(0.24, 0.22), Vector2(0.0, -0.38), ModelStyle.gloss(Palette.shade(_bold(look["support"] as Color), 0.8)), false)
		"cloud_spine":
			if far:
				_band(kit, frames, dark, bright)
			else:
				_bold_rails(kit, frames, [-GAUGE, GAUGE], 0.0, bright, deep, shine)
			T.sweep(kit, frames, MeshKit.ring_shape(0.46 if far else 0.4, 8), Vector2(0.0, CLOUD_SPINE_Y), ModelStyle.gloss(_bold(look["support"] as Color)), false)
			half = 0.5 if far else 0.4
		_:
			return false
	_bold_columns(kit, seg, look, world, far, half)
	return true


## A color pushed brighter and more saturated, as track_far.gd's bold().
static func _bold(c: Color) -> Color:
	if c.s < 0.12:
		return c
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.2 + 0.08), minf(1.0, c.v * 1.05), 1.0)


## The one band of the shared far track (track_far.gd), as wide: dark sides
## and a bright top.
static func _band(kit: MeshKit, frames: Array[Transform3D], dark: Color, bright: Color) -> void:
	T.sweep(kit, frames, T.rect(0.95, 0.2), Vector2(0.0, -0.1), dark, false)
	_top(kit, frames, -0.95, 0.95, 0.11, bright)


## A flat face on top, across the frames from x0 to x1 at height y.
static func _top(kit: MeshKit, frames: Array[Transform3D], x0: float, x1: float, y: float, col: Color) -> void:
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(x0, y), Vector2(x1, y)]), PackedVector2Array([Vector2(0, 1), Vector2(0, 1)]), col)


## Bold rails at xs and height y: dark sides, a bright top and a line of light.
static func _bold_rails(kit: MeshKit, frames: Array[Transform3D], xs: Array, y: float, bright: Color, deep: Color, shine: Color) -> void:
	var r: float = 0.27
	for x: Variant in xs:
		var side: float = float(x)
		T.sweep(kit, frames, T.rect(r, 0.14), Vector2(side, y), deep, false)
		_top(kit, frames, side - r, side + r, y + 0.15, bright)
		_top(kit, frames, side - r * 0.3, side + r * 0.45, y + 0.16, shine)


## Plain square columns half wide, in the support color with a cap in the
## rail's dark shade and a grey foot; none where something lies under the
## track (the full look steps aside there, this one leaves a gap).
static func _bold_columns(kit: MeshKit, seg: TrackSegment, look: Dictionary, world: World, far: bool, half: float) -> void:
	var col: Color = ModelStyle.gloss(_bold(look["support"] as Color))
	var cap: Color = ModelStyle.gloss(Palette.shade(_bold(look["rail"] as Color), 0.42))
	var foot_col: Color = ModelStyle.matte(Palette.color("concrete"))
	var count: int = T._count(seg.length, 10.0 if far else 8.0)
	for k: int in count:
		var picked: Variant = T._pick(seg, world, k, count, -0.5, T.MIN_UP)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, -0.4)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		if top.y - g < 0.6:
			continue
		var cap_h: float = minf(0.5, (top.y - g) * 0.3)
		kit.block(Vector3(top.x - half, g, top.z - half), Vector3(top.x + half, top.y - cap_h, top.z + half), col, 0.0)
		kit.block(Vector3(top.x - half * 1.25, top.y - cap_h, top.z - half * 1.25), Vector3(top.x + half * 1.25, top.y, top.z + half * 1.25), cap, 0.0)
		var fh: float = half * 1.7
		var fy: float = g + 0.06
		kit.quad_flat(Vector3(top.x - fh, fy, top.z - fh), Vector3(top.x + fh, fy, top.z - fh), Vector3(top.x + fh, fy, top.z + fh), Vector3(top.x - fh, fy, top.z + fh), foot_col, Vector3.UP)


# Track, second four ----------------------------------------------------------

## Storm: two rails over a dark square spine, and down the
## middle the launch fin: a plate in the train color standing on the spine
## the whole way round, with a line of light along each side, so every
## stretch looks charged. On launch pieces the shared launch fins take its
## place. V ties every 1.2 m.
static func _storm(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var spine: Color = ModelStyle.gloss(Palette.shade(base, 0.6))
	var fin: Color = ModelStyle.gloss(look["train_color"] as Color)
	var spark: Color = ModelStyle.glow(Palette.color("sky").lerp(Color.WHITE, 0.35))
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.1, 6), Vector2(side, 0.0), rail)
	T.sweep(kit, frames, cut_rect(0.2, 0.2, 0.05), Vector2(0.0, -0.68), spine, false)
	if seg.flags & TrackSegment.FLAG_LAUNCH == 0:
		T.sweep(kit, frames, T.rect(0.03, 0.15), Vector2(0.0, -0.33), fin, false)
		for s: float in [-1.0, 1.0]:
			side_strip(small, frames, s * 0.032, -0.26, -0.22, spark)
	var count: int = T._count(seg.length, 1.2)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		for s: float in [-1.0, 1.0]:
			T.beam(small, f * Vector3(s * GAUGE, -0.07, 0.0), f * Vector3(s * 0.12, -0.5, 0.0), 0.05, spine, f.basis.z)


## Skyline: a box girder. Two rails over two lower chords, a square frame
## every 1.2 m and a zigzag across the bottom, so the long hills read as
## light steel bridges.
static func _skyline(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var chord: Color = ModelStyle.gloss(Palette.shade(base, 0.72))
	var web: Color = ModelStyle.gloss(Palette.shade(base, 0.88))
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.1, 6), Vector2(side, 0.0), rail)
	for side: float in [-SKY_CHORD, SKY_CHORD]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.08, 6), Vector2(side, SKY_LOW), chord)
	var count: int = T._count(seg.length, 1.2)
	var step: float = seg.length / float(count)
	for k: int in count + 1:
		var f: Transform3D = T.frame(seg, float(k) * step)
		if k < count:
			var fn: Transform3D = T.frame(seg, float(k + 1) * step)
			var s0: float = -1.0 if k % 2 == 0 else 1.0
			T.beam(small, f * Vector3(s0 * SKY_CHORD, SKY_LOW, 0.0), fn * Vector3(-s0 * SKY_CHORD, SKY_LOW, 0.0), 0.03, web, f.basis.y)
		if k == count:
			break
		var fm: Transform3D = T.frame(seg, (float(k) + 0.5) * step)
		for s: float in [-1.0, 1.0]:
			T.beam(small, fm * Vector3(s * GAUGE, -0.08, 0.0), fm * Vector3(s * SKY_CHORD, SKY_LOW + 0.06, 0.0), 0.035, web, fm.basis.z)
		T.fbox(small, fm, Vector3(0.0, -0.1, 0.0), Vector3(GAUGE, 0.03, 0.045), chord, 0.0)


## Iron timber: two flat topped steel rails in a dark shade of the rail
## color on a steel ribbon in the rail color itself, laid on timber ties that stick out past it every 0.8 m, over a
## timber stringer. The ribbon reads as a colored band from above.
static func _iron_timber(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var ribbon: Color = ModelStyle.gloss(look["rail"] as Color)
	var steel: Color = ModelStyle.metal(Palette.shade(look["rail"] as Color, 0.55))
	var wood: Color = ModelStyle.matte(look["support"] as Color)
	var wood_dark: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.72))
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, T.rect(0.075, 0.05), Vector2(side, -0.02), steel, false)
	T.sweep(kit, frames, T.rect(0.7, 0.045), Vector2(0.0, -0.115), ribbon, false)
	T.sweep(kit, frames, T.rect(0.13, 0.13), Vector2(0.0, -0.34), wood_dark, false)
	var count: int = T._count(seg.length, 0.8)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, -0.2, 0.0), Vector3(0.86, 0.045, 0.09), wood, 0.0)


## Cloud: rails in the rail color on darker gull wing brackets over one big round
## spine in the support color, with a band of the rail color round the
## spine every 4 m.
static func _cloud(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var spine: Color = ModelStyle.gloss(look["support"] as Color)
	var wing: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.7))
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.1, 6), Vector2(side, 0.0), rail)
	T.sweep(kit, frames, MeshKit.ring_shape(CLOUD_SPINE_R, 10), Vector2(0.0, CLOUD_SPINE_Y), spine)
	var count: int = T._count(seg.length, 1.2)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		for s: float in [-1.0, 1.0]:
			var root: Vector3 = f * Vector3(s * 0.2, CLOUD_SPINE_Y + 0.2, 0.0)
			var knee: Vector3 = f * Vector3(s * 0.42, -0.3, 0.0)
			T.beam(small, root, knee, 0.045, wing, f.basis.z)
			T.beam(small, knee, f * Vector3(s * GAUGE, -0.07, 0.0), 0.045, wing, f.basis.z)
	var bands: int = T._count(seg.length, 4.0)
	for k: int in bands:
		var f: Transform3D = T._at(seg, seg.length, k, bands)
		var a: Vector3 = f * Vector3(0.0, CLOUD_SPINE_Y, 0.12)
		var b: Vector3 = f * Vector3(0.0, CLOUD_SPINE_Y, -0.12)
		small.cylinder(a, b, CLOUD_SPINE_R + 0.03, CLOUD_SPINE_R + 0.03, 10, rail, false)


# Supports, second four -------------------------------------------------------

## Storm: lattice pylons like the ones that carry power lines, four legs
## leaning in to a cap under the spine and a zigzag brace up each face. Low
## track stands on one square post.
static func _pylons(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -0.9
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var dark: Color = ModelStyle.gloss(Palette.shade(look["support"] as Color, 0.72))
	var count: int = T._count(seg.length, 8.0)
	for k: int in count:
		var picked: Variant = _spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var b: Basis = heading(f)
		kit.box(Transform3D(b, top + Vector3(0.0, -0.08, 0.0)), Vector3(0.32, 0.08, 0.32), dark, 0.0)
		var wide: float = clampf(h * 0.09, 0.9, 4.0)
		var feet: Array[Vector3] = []
		if h >= 6.0:
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var foot: Vector3 = top + b.x * corner.x * wide + b.z * corner.y * wide
				if not T._under_clear(world, foot, g, top.y):
					feet.clear()
					break
				foot.y = T._ground(world, foot.x, foot.z, g)
				feet.append(foot)
		if feet.size() < 4:
			kit.box(Transform3D(b, Vector3(top.x, (g + top.y - 0.16) * 0.5, top.z)), Vector3(0.17, (top.y - 0.16 - g) * 0.5, 0.17), col, 0.0)
			T.footing(kit, Vector3(top.x, g, top.z), 0.45)
			continue
		var heads: Array[Vector3] = []
		for i: int in 4:
			var corner: Vector3 = feet[i] - Vector3(top.x, feet[i].y, top.z)
			var head: Vector3 = Vector3(top.x, top.y - 0.16, top.z) + corner.normalized() * 0.3
			heads.append(head)
			T.beam(kit, feet[i], head, 0.09, col, b.x)
			T.footing(kit, feet[i], 0.32)
		var levels: int = maxi(1, int(h / 4.0))
		for face: int in 4:
			var j: int = (face + 1) % 4
			for i: int in levels:
				var t0: float = float(i) / float(levels)
				var t1: float = float(i + 1) / float(levels)
				var from: Vector3 = feet[face].lerp(heads[face], t0) if i % 2 == 0 else feet[j].lerp(heads[j], t0)
				var to: Vector3 = feet[j].lerp(heads[j], t1) if i % 2 == 0 else feet[face].lerp(heads[face], t1)
				T.beam(small, from, to, 0.045, dark, Vector3.UP)


## Skyline: tall A frames across the track that open wider the higher they
## stand, a tie every 8 m and a cross in every other bay. Past 40 m a second
## A frame stands behind the first and ties join them, so the highest hills
## sit on towers. Low track sits on one round column.
static func _towers(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = SKY_LOW - 0.14
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var dark: Color = ModelStyle.gloss(Palette.shade(look["support"] as Color, 0.8))
	var count: int = T._count(seg.length, 9.0)
	for k: int in count:
		var picked: Variant = _spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var right: Vector3 = T._flat_right(f)
		var fwd: Vector3 = flat_forward(f)
		var b: Basis = heading(f)
		kit.box(Transform3D(b, top + Vector3(0.0, -0.1, 0.0)), Vector3(0.55, 0.1, 0.2), dark, 0.0)
		var spread: float = clampf(h * 0.15, 1.6, 12.0)
		var deep: float = clampf(h * 0.05, 2.0, 4.5) if h > 40.0 else 0.0
		var ok: bool = h >= 8.0 and right != Vector3.ZERO
		var rows: Array[float] = [0.0]
		if deep > 0.0:
			rows = [-deep, deep]
		if ok:
			for dz: float in rows:
				for s: float in [-1.0, 1.0]:
					if not T._under_clear(world, top + right * s * spread + fwd * dz, g, top.y):
						ok = false
		if not ok:
			kit.cylinder(Vector3(top.x, g + 0.3, top.z), top + Vector3(0.0, -0.15, 0.0), 0.26, 0.19, 8, col, false)
			T.footing(kit, Vector3(top.x, g, top.z), 0.6)
			continue
		var r: float = clampf(0.12 + h * 0.003, 0.12, 0.38)
		var tie_y: Array[float] = []
		var y: float = top.y - 8.0
		while y > g + 4.0:
			tie_y.append(y)
			y -= 8.0
		var frame_legs: Array = []
		for dz: float in rows:
			var legs: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + right * s * spread + fwd * dz
				foot.y = T._ground(world, foot.x, foot.z, g)
				var head: Vector3 = Vector3(top.x, top.y - 0.15, top.z) + right * s * 0.45 + fwd * dz * 0.25
				T.beam(kit, foot, head, r, col, fwd)
				T.footing(kit, foot, r * 2.8)
				legs.append(foot)
				legs.append(head)
			frame_legs.append(legs)
			var prev: Array[Vector3] = []
			for i: int in tie_y.size():
				var tl: float = (tie_y[i] - legs[0].y) / maxf(0.1, legs[1].y - legs[0].y)
				var tr: float = (tie_y[i] - legs[2].y) / maxf(0.1, legs[3].y - legs[2].y)
				var pl: Vector3 = legs[0].lerp(legs[1], tl)
				var pr: Vector3 = legs[2].lerp(legs[3], tr)
				T.beam(small, pl, pr, r * 0.55, dark, Vector3.UP)
				if i % 2 == 1 and prev.size() == 2:
					T.beam(small, prev[0], pr, r * 0.4, dark, fwd)
					T.beam(small, prev[1], pl, r * 0.4, dark, fwd)
				prev = [pl, pr]
		if frame_legs.size() == 2:
			for i: int in tie_y.size():
				if i % 2 == 1:
					continue
				for side: int in 2:
					var a: Array[Vector3] = frame_legs[0]
					var c: Array[Vector3] = frame_legs[1]
					var ta: float = (tie_y[i] - a[side * 2].y) / maxf(0.1, a[side * 2 + 1].y - a[side * 2].y)
					var tc: float = (tie_y[i] - c[side * 2].y) / maxf(0.1, c[side * 2 + 1].y - c[side * 2].y)
					T.beam(small, a[side * 2].lerp(a[side * 2 + 1], ta), c[side * 2].lerp(c[side * 2 + 1], tc), r * 0.5, dark, Vector3.UP)


## Iron timber: timber bents every 4 m as on a wooden coaster, two posts
## that lean out more the higher they stand, a ledger every 4 m and a steel
## rod across each bay, one way then the other, so a tall stretch stands on
## a wall of timber crosses. Light track sits on one post.
static func _bents(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -0.48
	var wood: Color = ModelStyle.matte(look["support"] as Color)
	var ledger: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.8))
	var rod: Color = ModelStyle.metal(Palette.color("steel_dark"))
	var count: int = T._count(seg.length, 4.0)
	for k: int in count:
		var picked: Variant = _spot(kit, small, seg, world, k, count, under, wood)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.4:
			continue
		var right: Vector3 = T._flat_right(f)
		var fwd: Vector3 = flat_forward(f)
		var spread: float = clampf(0.75 + h * 0.11, 0.75, 8.5)
		var ok: bool = h >= 2.0 and right != Vector3.ZERO
		if ok:
			for s: float in [-1.0, 1.0]:
				if not T._under_clear(world, top + right * s * spread, g, top.y):
					ok = false
		if not ok:
			kit.box(Transform3D(heading(f), Vector3(top.x, (g + top.y) * 0.5, top.z)), Vector3(0.14, (top.y - g) * 0.5, 0.14), wood, 0.0)
			continue
		var feet: Array[Vector3] = []
		var heads: Array[Vector3] = []
		for s: float in [-1.0, 1.0]:
			var foot: Vector3 = top + right * s * spread
			foot.y = T._ground(world, foot.x, foot.z, g)
			var head: Vector3 = top + right * s * 0.72
			T.beam(kit, foot, head, 0.12, wood, fwd)
			feet.append(foot)
			heads.append(head)
		T.beam(kit, heads[0] + Vector3(0.0, -0.06, 0.0) - right * 0.12, heads[1] + Vector3(0.0, -0.06, 0.0) + right * 0.12, 0.1, ledger, fwd)
		var levels: int = maxi(1, int(round(h / 4.0)))
		var prev_l: Vector3 = heads[0]
		var prev_r: Vector3 = heads[1]
		for i: int in range(1, levels + 1):
			var t: float = float(i) / float(levels)
			var pl: Vector3 = heads[0].lerp(feet[0], t)
			var pr: Vector3 = heads[1].lerp(feet[1], t)
			if i < levels:
				T.beam(small, pl, pr, 0.08, ledger, fwd)
			if i % 2 == 1:
				T.beam(small, prev_l, pr, 0.03, rod, fwd)
			else:
				T.beam(small, prev_r, pl, 0.03, rod, fwd)
			prev_l = pl
			prev_r = pr


## Cloud: tapered round masts in the support color with a band of the rail
## color every 12 m. Over 30 m two masts lean in from both sides to meet
## under the track, with a tie between them every 24 m.
static func _masts(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = CLOUD_SPINE_Y - CLOUD_SPINE_R - 0.05
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var band: Color = ModelStyle.gloss(look["rail"] as Color)
	var count: int = T._count(seg.length, 9.0)
	for k: int in count:
		var picked: Variant = _spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var right: Vector3 = T._flat_right(f)
		var spread: float = clampf(h * 0.13, 2.0, 14.0)
		var twin: bool = h > 30.0 and right != Vector3.ZERO
		if twin:
			for s: float in [-1.0, 1.0]:
				if not T._under_clear(world, top + right * s * spread, g, top.y):
					twin = false
		var r0: float = clampf(0.24 + h * 0.006, 0.24, 1.1)
		var saddle: Vector3 = top + Vector3(0.0, -0.1, 0.0)
		kit.box(Transform3D(heading(f), saddle), Vector3(0.4, 0.1, 0.32), col, 0.0)
		if not twin:
			var foot: Vector3 = Vector3(top.x, g, top.z)
			kit.cylinder(foot + Vector3(0.0, 0.2, 0.0), saddle, r0, 0.2, 10, col, false)
			_bands(small, foot, saddle, r0, 0.2, band)
			T.footing(kit, foot, r0 * 2.2)
			continue
		var feet: Array[Vector3] = []
		for s: float in [-1.0, 1.0]:
			var foot: Vector3 = top + right * s * spread
			foot.y = T._ground(world, foot.x, foot.z, g)
			var head: Vector3 = saddle + right * s * 0.3
			kit.cylinder(foot + Vector3(0.0, 0.2, 0.0), head, r0 * 0.8, 0.2, 10, col, false)
			_bands(small, foot, head, r0 * 0.8, 0.2, band)
			T.footing(kit, foot, r0 * 1.8)
			feet.append(foot)
		var y: float = top.y - 24.0
		while y > g + 8.0:
			var tl: float = (y - feet[0].y) / maxf(0.1, saddle.y - feet[0].y)
			var tr: float = (y - feet[1].y) / maxf(0.1, saddle.y - feet[1].y)
			T.beam(small, feet[0].lerp(saddle + right * -0.3, tl), feet[1].lerp(saddle + right * 0.3, tr), 0.16, col, Vector3.UP)
			y -= 24.0


## Bands of color round a mast from a (radius r0) to b (radius r1), one every
## 12 m, the first 6 m up.
static func _bands(kit: MeshKit, a: Vector3, b: Vector3, r0: float, r1: float, col: Color) -> void:
	var length: float = a.distance_to(b)
	var d: float = 6.0
	while d < length - 2.0:
		var t: float = d / length
		var r: float = lerpf(r0, r1, t) + 0.03
		var dir: Vector3 = (b - a) / length
		kit.cylinder(a + dir * (d - 0.35), a + dir * (d + 0.35), r, r, 10, col, false)
		d += 12.0
