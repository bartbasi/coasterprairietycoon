# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Rails and supports of the pack m track looks: the twin spike shuttle, the
## trapdoor, the somersault and the moonwalk coasters. pack_l.gd lists them
## in its tables and calls these functions. Frames as in track_looks.gd: the
## drawn rail frame, x right, y up, -z the way trains run.

const T = preload("res://src/models/trains/track_looks.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")
const PackL = preload("res://src/models/trains/pack_l_tracks.gd")

const GAUGE: float = 0.55
## Twin spike: how far the mast stands behind the vertical track, its half
## width, and the turns of the screw thread per meter.
const SPIKE_BACK: float = 1.0
const SPIKE_HALF: float = 0.5
const SPIKE_TURNS: float = 0.25
## The track looks drawn here.
const KINDS: PackedStringArray = ["twin_spike_rail", "trapdoor_rail", "somersault_rail", "moonwalk_rail"]
## A piece counts as vertical where its direction is this close to straight
## up or down.
const VERTICAL: float = 0.97


static func build_track(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	match kind:
		"twin_spike_rail":
			_twin(kit, small, seg, frames, look)
		"trapdoor_rail":
			_trap(kit, small, seg, frames, look)
		"somersault_rail":
			_somer(kit, small, seg, frames, look)
		"moonwalk_rail":
			_moon(kit, small, seg, frames, look)


static func build_supports(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> bool:
	match kind:
		"twin_spike_rail":
			return _spike_mast(kit, small, seg, look, world)
		"trapdoor_rail":
			_trap_columns(kit, small, seg, look, world)
			return true
		"somersault_rail":
			_somer_columns(kit, small, seg, look, world)
			return true
		"moonwalk_rail":
			_moon_columns(kit, small, seg, look, world)
			return true
	return false


# Twin spike ------------------------------------------------------------------

## Twin spike: two square rails over a slim spine with a glowing line down
## each side, ties every meter. The launch pieces get two wide glowing
## strips between the rails, so the launch reads as a runway of light.
static func _twin(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var spine: Color = ModelStyle.gloss(Palette.shade(base, 0.8))
	var tie: Color = ModelStyle.gloss(Palette.shade(base, 0.62))
	var glow: Color = ModelStyle.glow(look["train_color"] as Color)
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, T.rect(0.075, 0.075), Vector2(side, 0.0), rail, false)
	T.sweep(kit, frames, PackL.cut_rect(0.3, 0.14, 0.05), Vector2(0.0, -0.32), spine, false)
	for s: float in [-1.0, 1.0]:
		PackL.side_strip(small, frames, s * 0.305, -0.36, -0.28, glow)
	if seg.flags & TrackSegment.FLAG_LAUNCH:
		for s: float in [-1.0, 1.0]:
			T.sweep_strip(small, frames, PackedVector2Array([Vector2(s * 0.2, 0.05), Vector2(s * 0.46, 0.05)]), PackedVector2Array([Vector2(0, 1), Vector2(0, 1)]), glow)
	var count: int = T._count(seg.length, 1.0)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, -0.12, 0.0), Vector3(0.64, 0.035, 0.07), tie, 0.0)


## The vertical stretch of a piece as [d0, d1, d_best] distances along it
## (d_best where it points most nearly straight), or an empty array when it
## never points straight up or down.
static func _vertical_run(seg: TrackSegment) -> Array[float]:
	var out: Array[float] = []
	var n: int = maxi(2, ceili(seg.length / 0.5))
	var d0: float = -1.0
	var d1: float = -1.0
	var best: float = 0.0
	var best_d: float = 0.0
	for i: int in n + 1:
		var d: float = seg.length * float(i) / float(n)
		var v: float = absf(T.frame(seg, d).basis.z.y)
		if v >= VERTICAL:
			if d0 < 0.0:
				d0 = d
			d1 = d
			if v > best + 0.0005:
				best = v
				best_d = d
	if d0 >= 0.0:
		out.append(d0)
		out.append(d1)
		out.append(best_d)
	return out


## A tall mast behind the vertical stretch of a piece, from the ground (or
## from where the piece below it ends) up to the top of the stretch. The
## pieces built forward of the station (the first spike) get a lattice
## tower, the ones built backward (the second) a round pole with a screw
## thread round it. Both glow along their whole height. False for a piece
## with no vertical stretch, which stands on the usual columns.
static func _spike_mast(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> bool:
	var run: Array[float] = _vertical_run(seg)
	if run.is_empty():
		return false
	var f0: Transform3D = T.frame(seg, run[2])
	var f1: Transform3D = T.frame(seg, run[1])
	var f_start: Transform3D = T.frame(seg, 0.0)
	var f_end: Transform3D = T.frame(seg, seg.length)
	var rising: bool = f_end.origin.y > f_start.origin.y
	var low_vertical: bool = run[0] <= 0.01 if rising else run[1] >= seg.length - 0.01
	var back: Vector3 = Vector3(f0.basis.y.x, 0.0, f0.basis.y.z)
	if back.length_squared() < 0.01:
		return false
	back = back.normalized()
	var at: Vector3 = f0.origin - back * SPIKE_BACK
	var y_lo: float = minf(f0.origin.y, f1.origin.y)
	var y_hi: float = maxf(f0.origin.y, f1.origin.y)
	var g: float = T._ground(world, at.x, at.z, y_lo - 3.0)
	var bottom: float = y_lo if low_vertical else g
	if y_hi - bottom < 0.5:
		return true
	var twisted: bool = seg.reversed
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var deep: Color = ModelStyle.gloss(Palette.shade(look["support"] as Color, 0.7))
	var glow: Color = ModelStyle.glow(look["train_color"] as Color)
	var capped: bool = not _continues(world, f0.origin, y_hi)
	if twisted:
		_screw(kit, small, at, bottom, y_hi, col, deep, glow, capped)
	else:
		_lattice(kit, small, at, bottom, y_hi, col, deep, glow, capped)
	if not low_vertical:
		T.footing(kit, Vector3(at.x, g, at.z), 1.1)
		_foot_lights(small, at, g, glow)
	return true


## A square tower: four corner posts, a ring and a cross brace every 2 m,
## and a line of light up each corner.
static func _lattice(kit: MeshKit, small: MeshKit, at: Vector3, y0: float, y1: float, col: Color, deep: Color, glow: Color, capped: bool) -> void:
	var h: float = SPIKE_HALF
	var corners: Array[Vector2] = [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]
	for c: Vector2 in corners:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(at.x + c.x, (y0 + y1) * 0.5, at.z + c.y)), Vector3(0.07, (y1 - y0) * 0.5, 0.07), col, 0.0)
		small.box(Transform3D(Basis.IDENTITY, Vector3(at.x + c.x * 1.18, (y0 + y1) * 0.5, at.z + c.y * 1.18)), Vector3(0.03, (y1 - y0) * 0.5, 0.03), glow, 0.0)
	var bays: int = maxi(1, roundi((y1 - y0) / 2.0))
	var step: float = (y1 - y0) / float(bays)
	for k: int in bays + 1:
		var y: float = y0 + step * float(k)
		for i: int in 4:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i + 1) % 4]
			T.beam(small, Vector3(at.x + a.x, y, at.z + a.y), Vector3(at.x + b.x, y, at.z + b.y), 0.04, deep, Vector3.UP)
			if k < bays:
				var flip: bool = (k + i) % 2 == 0
				var lo: Vector3 = Vector3(at.x + (a.x if flip else b.x), y, at.z + (a.y if flip else b.y))
				var hi: Vector3 = Vector3(at.x + (b.x if flip else a.x), y + step, at.z + (b.y if flip else a.y))
				T.beam(small, lo, hi, 0.03, deep, Vector3.UP)
	if not capped:
		return
	# A pyramid cap with a bulb on it.
	var prof: PackedVector2Array = PackedVector2Array([Vector2(h * 1.5, 0.0), Vector2(h * 1.5, 0.1), Vector2(0.08, 0.9)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(at.x, y1, at.z)), prof, 4, deep, false, PI * 0.25)
	small.sphere(Vector3(at.x, y1 + 1.0, at.z), 0.13, glow, 6, 4, true)


## A round pole with two ribbons of screw thread wound round it, a turn every
## 4 m, and a glowing edge on each ribbon.
static func _screw(kit: MeshKit, small: MeshKit, at: Vector3, y0: float, y1: float, col: Color, deep: Color, glow: Color, capped: bool) -> void:
	kit.cylinder(Vector3(at.x, y0, at.z), Vector3(at.x, y1, at.z), 0.24, 0.24, 8, deep, false)
	var steps: int = maxi(2, ceili((y1 - y0) * SPIKE_TURNS * 10.0))
	var dy: float = (y1 - y0) / float(steps)
	var inner: float = 0.22
	var outer: float = 0.9
	for strand: int in 2:
		var shift: float = PI * float(strand)
		for k: int in steps:
			var ya: float = y0 + dy * float(k)
			var yb: float = ya + dy
			var aa: float = TAU * SPIKE_TURNS * ya + shift
			var ab: float = TAU * SPIKE_TURNS * yb + shift
			var ia: Vector3 = Vector3(at.x + cos(aa) * inner, ya, at.z + sin(aa) * inner)
			var oa: Vector3 = Vector3(at.x + cos(aa) * outer, ya, at.z + sin(aa) * outer)
			var ob: Vector3 = Vector3(at.x + cos(ab) * outer, yb, at.z + sin(ab) * outer)
			var ib: Vector3 = Vector3(at.x + cos(ab) * inner, yb, at.z + sin(ab) * inner)
			kit.quad_flat(ia, oa, ob, ib, col, Vector3.UP)
			kit.quad_flat(ia, oa, ob, ib, col, Vector3.DOWN)
			var ra: Vector3 = Vector3(at.x + cos(aa) * (outer + 0.03), ya, at.z + sin(aa) * (outer + 0.03))
			var rb: Vector3 = Vector3(at.x + cos(ab) * (outer + 0.03), yb, at.z + sin(ab) * (outer + 0.03))
			small.quad_flat(ra, rb, rb + Vector3(0.0, 0.1, 0.0), ra + Vector3(0.0, 0.1, 0.0), glow, Vector3(cos(aa), 0.0, sin(aa)))
	if not capped:
		return
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.5, 0.1), Vector2(0.06, 1.0)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(at.x, y1, at.z)), prof, 8, deep, true)
	small.sphere(Vector3(at.x, y1 + 1.05, at.z), 0.13, glow, 6, 4, true)


## True when track of the same ride goes on above this point: a box over
## the tile that reaches well past the top of this piece.
static func _continues(world: World, at: Vector3, y_top: float) -> bool:
	if world == null or world.width <= 0:
		return false
	for e: Dictionary in world.elements_at(T._tile_of(at)):
		if int(e["kind"]) == World.EL_TRACK and float(e["to"]) > y_top + 5.0:
			return true
	return false


## Four low lamps round the foot of a spike, shining up it.
static func _foot_lights(small: MeshKit, at: Vector3, g: float, glow: Color) -> void:
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		small.box(Transform3D(Basis(Vector3.UP, -a), Vector3(at.x + cos(a) * 1.3, g + 0.3, at.z + sin(a) * 1.3)), Vector3(0.14, 0.1, 0.14), glow, 0.0)


# Bold track ------------------------------------------------------------------

## The bold track at middle and far zoom, as pack_l_tracks.gd does it. True
## when the look drew its own, false for the usual one.
static func build_far(kind: String, kit: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary, world: World, level: int) -> bool:
	var far: bool = level >= 2
	var rail_c: Color = PackL._bold(look["rail"] as Color)
	var bright: Color = ModelStyle.gloss(rail_c)
	var deep: Color = ModelStyle.gloss(Palette.shade(rail_c, 0.42))
	var shine: Color = ModelStyle.glow(rail_c.lerp(Color.WHITE, 0.45))
	var glow: Color = ModelStyle.glow(look["train_color"] as Color)
	match kind:
		"twin_spike_rail":
			_lean_rails(kit, frames, far, [-GAUGE, GAUGE], 0.0, bright, deep, shine)
			T.sweep(kit, frames, T.rect(0.34, 0.18), Vector2(0.0, -0.34), deep, false)
			if far:
				PackL.side_strip(kit, frames, 0.345, -0.4, -0.28, glow)
				PackL.side_strip(kit, frames, -0.345, -0.4, -0.28, glow)
			_far_mast(kit, seg, look, world, far)
		"trapdoor_rail":
			_lean_rails(kit, frames, far, [-0.6, 0.6], 0.0, bright, deep, shine)
			T.sweep(kit, frames, T.rect(0.52, 0.2), Vector2(0.0, -0.34), deep, false)
			var yellow: Color = ModelStyle.gloss(PackL._bold(look["train_color"] as Color))
			PackL.side_strip(kit, frames, 0.525, -0.5, -0.2, yellow)
			PackL.side_strip(kit, frames, -0.525, -0.5, -0.2, yellow)
		"somersault_rail":
			_lean_rails(kit, frames, far, [-0.4, 0.4], 0.0, bright, deep, shine)
			T.sweep(kit, frames, MeshKit.ring_shape(0.52 if far else 0.46, 6), Vector2(0.0, -0.52), ModelStyle.gloss(Palette.shade(rail_c, 0.6)), false)
			T.sweep(kit, frames, T.rect(0.12, 0.03), Vector2(0.0, -0.02), glow, false)
		"moonwalk_rail":
			_lean_rails(kit, frames, far, [-GAUGE, GAUGE], 0.0, bright, deep, shine)
			T.sweep(kit, frames, T.rect(0.22, 0.14), Vector2(0.0, -0.5), deep, false)
			var lamp: Color = ModelStyle.glow(Palette.color("violet").lerp(Color.WHITE, 0.2))
			PackL.side_strip(kit, frames, 0.82, 0.0, 0.14, lamp)
			PackL.side_strip(kit, frames, -0.82, 0.0, 0.14, lamp)
		_:
			return false
	if kind != "twin_spike_rail" or _vertical_run(seg).is_empty():
		PackL._bold_columns(kit, seg, look, world, true, 0.4 if far else 0.32)
	return true


## The spike masts at a distance: a fat column in the support color with a
## band of light up each side; the screw one has slanting bands on it, so the
## two read as different from far away.
static func _far_mast(kit: MeshKit, seg: TrackSegment, look: Dictionary, world: World, far: bool) -> void:
	var run: Array[float] = _vertical_run(seg)
	if run.is_empty():
		return
	var f0: Transform3D = T.frame(seg, run[2])
	var f1: Transform3D = T.frame(seg, run[1])
	var f_end: Transform3D = T.frame(seg, seg.length)
	var rising: bool = f_end.origin.y > T.frame(seg, 0.0).origin.y
	var low_vertical: bool = run[0] <= 0.01 if rising else run[1] >= seg.length - 0.01
	var back: Vector3 = Vector3(f0.basis.y.x, 0.0, f0.basis.y.z)
	if back.length_squared() < 0.01:
		return
	var at: Vector3 = f0.origin - back.normalized() * SPIKE_BACK
	var y_lo: float = minf(f0.origin.y, f1.origin.y)
	var y_hi: float = maxf(f0.origin.y, f1.origin.y)
	var g: float = T._ground(world, at.x, at.z, y_lo - 3.0)
	var bottom: float = y_lo if low_vertical else g
	var w: float = 0.62 if far else 0.55
	var col: Color = ModelStyle.gloss(PackL._bold(look["support"] as Color))
	var glow: Color = ModelStyle.glow(PackL._bold(look["train_color"] as Color))
	kit.block(Vector3(at.x - w, bottom, at.z - w), Vector3(at.x + w, y_hi, at.z + w), col, 0.0)
	var band: float = w + 0.03
	for s: float in [-1.0, 1.0]:
		kit.block(Vector3(at.x + s * band - 0.07, bottom, at.z - 0.2), Vector3(at.x + s * band + 0.07, y_hi, at.z + 0.2), glow, 0.0)
		kit.block(Vector3(at.x - 0.2, bottom, at.z + s * band - 0.07), Vector3(at.x + 0.2, y_hi, at.z + s * band + 0.07), glow, 0.0)
	if seg.reversed:
		var y: float = bottom + 1.0
		var k: int = 0
		while y < y_hi - 0.4:
			var o: float = (-1.0 if k % 2 == 0 else 1.0) * 0.25
			kit.block(Vector3(at.x - w - 0.12, y, at.z - w - 0.12 + o), Vector3(at.x + w + 0.12, y + 0.5, at.z + w + 0.12 + o), glow, 0.0)
			y += 1.6
			k += 1
	if not _continues(world, f0.origin, y_hi):
		kit.block(Vector3(at.x - 0.2, y_hi, at.z - 0.2), Vector3(at.x + 0.2, y_hi + 1.6, at.z + 0.2), glow, 0.0)


# Shapes ----------------------------------------------------------------------

## A crescent (a smile) in (x, y): the outer edge a half circle of radius r
## about (0, 0) going down, the inner edge a shallower curve between the same
## tips, so the thickest part is at the bottom and the tips are sharp.
static func crescent(r: float, depth: float, steps: int = 6) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in steps + 1:
		var a: float = PI + PI * float(i) / float(steps)
		out.append(Vector2(cos(a) * r, sin(a) * r))
	for i: int in range(steps - 1, 0, -1):
		var x: float = lerpf(-r, r, float(i) / float(steps))
		var u: float = x / r
		out.append(Vector2(x, -depth * (1.0 - u * u)))
	return out


## A crescent plate standing in a frame, across the track.
static func frame_crescent(kit: MeshKit, f: Transform3D, at: Vector3, r: float, depth: float, thick: float, col: Color) -> void:
	kit.plate(Transform3D(f.basis, f * at), crescent(r, depth), thick, col)


# Moonwalk --------------------------------------------------------------------

## Moonwalk: two round silver rails on a slim spine, a crescent bracket every
## 1.6 m holding them, and a violet lamp on a slender stalk beside each
## rail every 3.2 m.
static func _moon(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.metal(base)
	var spine: Color = ModelStyle.gloss(Palette.shade(base, 0.72))
	var lamp: Color = ModelStyle.glow(Palette.color("violet").lerp(Color.WHITE, 0.2))
	var stalk: Color = ModelStyle.gloss(Palette.shade(base, 0.6))
	for side: float in [-GAUGE, GAUGE]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.09, 6), Vector2(side, 0.0), rail)
	T.sweep(kit, frames, MeshKit.ring_shape(0.14, 6), Vector2(0.0, -0.52), spine)
	var count: int = T._count(seg.length, 3.2)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		frame_crescent(small, f, Vector3(0.0, 0.0, 0.0), 0.66, 0.2, 0.05, spine)
	var lamps: int = T._count(seg.length, 4.8)
	for k: int in lamps:
		var f: Transform3D = T._at(seg, seg.length, k, lamps)
		for s: float in [-1.0, 1.0]:
			var foot: Vector3 = f * Vector3(s * 0.74, -0.04, 0.0)
			var head: Vector3 = f * Vector3(s * 0.78, 0.34, 0.0)
			T.beam(small, foot, head, 0.025, stalk, f.basis.z)
			small.sphere(head + f.basis.y * 0.07, 0.085, lamp, 6, 4, true)


## Moonwalk supports: a slim round mast with a crescent cradle under the
## spine and a violet lamp on each horn. Tall track stands on two leaning
## legs with a crescent between them.
static func _moon_columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -0.7
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var cap: Color = ModelStyle.metal(look["rail"] as Color)
	var lamp: Color = ModelStyle.glow(Palette.color("violet").lerp(Color.WHITE, 0.2))
	var count: int = T._count(seg.length, 8.0)
	for k: int in count:
		var picked: Variant = PackL._spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var b: Basis = PackL.heading(f)
		var right: Vector3 = T._flat_right(f)
		# The cradle: a crescent plate across the track under the spine.
		kit.plate(Transform3D(b, top + Vector3(0.0, 0.02, 0.0)), crescent(0.5, 0.2, 5), 0.1, cap)
		for s: float in [-1.0, 1.0]:
			if right != Vector3.ZERO:
				small.sphere(top + right * s * 0.5 + Vector3(0.0, 0.08, 0.0), 0.08, lamp, 6, 4, true)
		var spread: float = clampf(h * 0.06, 1.0, 2.6)
		if h > 14.0 and right != Vector3.ZERO and T._under_clear(world, top + right * spread, g, top.y) and T._under_clear(world, top - right * spread, g, top.y):
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + right * s * spread
				foot.y = T._ground(world, foot.x, foot.z, g)
				kit.cylinder(foot + Vector3(0.0, 0.2, 0.0), top + right * s * 0.3 + Vector3(0.0, -0.3, 0.0), 0.17, 0.12, 8, col, false)
				T.footing(kit, foot, 0.5)
			var y: float = top.y - 6.0
			while y > g + 3.0:
				var t: float = (y - g) / (top.y - g)
				T.beam(small, Vector3(top.x - right.x * spread * t, y, top.z - right.z * spread * t), Vector3(top.x + right.x * spread * t, y, top.z + right.z * spread * t), 0.06, col, Vector3.UP)
				y -= 6.0
			continue
		var r0: float = clampf(0.14 + h * 0.004, 0.14, 0.22)
		kit.cylinder(Vector3(top.x, g + 0.3, top.z), top + Vector3(0.0, -0.1, 0.0), r0, r0 * 0.7, 8, col, false)
		kit.cylinder(Vector3(top.x, g, top.z), Vector3(top.x, g + 0.3, top.z), r0 * 1.8, r0 * 1.2, 8, cap, true, false)
		T.footing(kit, Vector3(top.x, g, top.z), r0 * 2.6)


# Trapdoor --------------------------------------------------------------------

## Trapdoor: flat topped rails on a wide steel girder with hazard blocks
## (yellow and black) down both sides every 0.7 m. The tipping piece gets a
## wide deck with striped kerbs, big hinge knuckles at its first end and two
## counterweights on arms behind the hinge, which swing up as it tips.
static func _trap(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var girder: Color = ModelStyle.gloss(Palette.shade(base, 0.8))
	var dark: Color = ModelStyle.gloss(Palette.shade(base, 0.55))
	var yellow: Color = ModelStyle.gloss(look["train_color"] as Color)
	var black: Color = ModelStyle.gloss(Palette.color("navy"))
	for side: float in [-0.6, 0.6]:
		T.sweep(kit, frames, T.rect(0.1, 0.09), Vector2(side, 0.0), rail, false)
	T.sweep(kit, frames, T.rect(0.5, 0.17), Vector2(0.0, -0.34), girder, false)
	var count: int = T._count(seg.length, 0.7)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var col: Color = yellow if k % 2 == 0 else black
		for s: float in [-1.0, 1.0]:
			T.fbox(small, f, Vector3(s * 0.515, -0.34, 0.0), Vector3(0.02, 0.14, 0.25), col, 0.0)
	var ties: int = T._count(seg.length, 1.4)
	for k: int in ties:
		var f: Transform3D = T._at(seg, seg.length, k, ties)
		T.fbox(small, f, Vector3(0.0, -0.1, 0.0), Vector3(0.74, 0.03, 0.08), dark, 0.0)
	if seg.piece == "tilt_drop":
		_trap_platform(kit, small, seg, frames, look, girder, dark, yellow, black)


static func _trap_platform(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary, girder: Color, dark: Color, yellow: Color, black: Color) -> void:
	var steel: Color = ModelStyle.metal(Palette.color("steel_dark"))
	T.sweep(kit, frames, T.rect(1.42, 0.07), Vector2(0.0, -0.2), girder, false)
	for s: float in [-1.0, 1.0]:
		T.sweep(kit, frames, T.rect(0.1, 0.15), Vector2(s * 1.42, -0.06), dark, false)
	var blocks: int = T._count(seg.length, 0.6)
	for k: int in blocks:
		var f: Transform3D = T._at(seg, seg.length, k, blocks)
		var col: Color = yellow if k % 2 == 0 else black
		for s: float in [-1.0, 1.0]:
			T.fbox(small, f, Vector3(s * 1.42, 0.1, 0.0), Vector3(0.11, 0.02, 0.15), col, 0.0)
	var f0: Transform3D = T.frame(seg, 0.0)
	var drop: Vector3 = Vector3(0.0, -T.lift_now, 0.0)
	# Hinge knuckles on the line the piece turns about, and the counterweight
	# arms back from them.
	for s: float in [-1.0, 1.0]:
		var a: Vector3 = f0 * (Vector3(s * 0.9, 0.0, 0.0) + drop)
		var b: Vector3 = f0 * (Vector3(s * 1.6, 0.0, 0.0) + drop)
		kit.cylinder(a, b, 0.27, 0.27, 12, steel, true, false)
		kit.cylinder(a + (b - a) * 0.5, a + (b - a) * 0.5 + (b - a).normalized() * 0.1, 0.34, 0.34, 12, yellow, true, false)
		var arm_a: Vector3 = f0 * (Vector3(s * 1.66, 0.0, 0.0) + drop)
		var arm_b: Vector3 = f0 * (Vector3(s * 1.66, 0.0, 3.6) + drop)
		T.beam(kit, arm_a, arm_b, 0.13, dark, f0.basis.x)
		var w: Transform3D = Transform3D(f0.basis, f0 * (Vector3(s * 1.66, -0.35, 3.9) + drop))
		kit.box(w, Vector3(0.34, 0.5, 0.5), yellow)
		for j: int in 3:
			kit.box(w * Transform3D(Basis.IDENTITY, Vector3(s * 0.345, -0.3 + 0.3 * float(j), 0.0)), Vector3(0.02, 0.07, 0.5), black, 0.0)


## Trapdoor supports: steel legs with a yellow band under the rail, and X
## braces on a tall twin tower. Where a vertical drop ends close to the
## ground it goes into a pit: a dark hole with a hazard kerb and four
## amber lamps.
static func _trap_columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -0.55
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var cap: Color = ModelStyle.gloss(Palette.shade(look["support"] as Color, 0.6))
	var band: Color = ModelStyle.gloss(look["train_color"] as Color)
	var count: int = T._count(seg.length, 7.0)
	for k: int in count:
		var picked: Variant = PackL._spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var b: Basis = PackL.heading(f)
		var right: Vector3 = T._flat_right(f)
		kit.box(Transform3D(b, top + Vector3(0.0, -0.1, 0.0)), Vector3(0.62, 0.1, 0.36), cap, 0.0)
		var spread: float = clampf(h * 0.07, 1.2, 3.0)
		if h > 12.0 and right != Vector3.ZERO and T._under_clear(world, top + right * spread, g, top.y) and T._under_clear(world, top - right * spread, g, top.y):
			var legs: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + right * s * spread
				foot.y = T._ground(world, foot.x, foot.z, g)
				legs.append(foot)
				kit.box(Transform3D(b, Vector3(foot.x, (foot.y + top.y - 0.2) * 0.5, foot.z)), Vector3(0.26, (top.y - 0.2 - foot.y) * 0.5, 0.26), col, 0.0)
				kit.box(Transform3D(b, Vector3(foot.x, top.y - 1.4, foot.z)), Vector3(0.3, 0.2, 0.3), band, 0.0)
				T.footing(kit, foot, 0.7)
			var y: float = top.y - 5.0
			var flip: bool = false
			while y > g + 3.0:
				var y2: float = maxf(g + 0.5, y - 5.0)
				var a0: Vector3 = Vector3(legs[0].x, y, legs[0].z)
				var a1: Vector3 = Vector3(legs[1].x, y, legs[1].z)
				T.beam(small, a0, a1, 0.09, cap, Vector3.UP)
				T.beam(small, a0 if flip else a1, Vector3(legs[1].x if flip else legs[0].x, y2, legs[1].z if flip else legs[0].z), 0.07, cap, Vector3.UP)
				flip = not flip
				y -= 5.0
			continue
		var half: float = clampf(0.28 + h * 0.006, 0.28, 0.42)
		kit.box(Transform3D(b, Vector3(top.x, (g + top.y - 0.2) * 0.5, top.z)), Vector3(half, (top.y - 0.2 - g) * 0.5, half), col, 0.0)
		if h > 2.0:
			kit.box(Transform3D(b, Vector3(top.x, top.y - 0.9, top.z)), Vector3(half + 0.04, 0.16, half + 0.04), band, 0.0)
		T.footing(kit, Vector3(top.x, g, top.z), half * 2.6)
	_pit(kit, small, seg, look, world)


## The pit under the foot of a vertical drop, when the drop ends within 3 m
## of the ground.
static func _pit(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var run: Array[float] = _vertical_run(seg)
	if run.is_empty():
		return
	var f0: Transform3D = T.frame(seg, run[2])
	var f1: Transform3D = T.frame(seg, run[1])
	var low: Transform3D = f0 if f0.origin.y < f1.origin.y else f1
	var at: Vector3 = low.origin
	var g: float = T._ground(world, at.x, at.z, at.y - 6.0)
	if at.y - g > 3.0 or at.y - g < -0.5:
		return
	var yellow: Color = ModelStyle.gloss(look["train_color"] as Color)
	var black: Color = ModelStyle.gloss(Palette.color("navy"))
	var amber: Color = ModelStyle.glow(Palette.color("orange"))
	var hole: Color = ModelStyle.matte(Palette.color("rubber"))
	var c: Vector3 = Vector3(at.x, g + 0.05, at.z)
	kit.pool(c, 2.1, hole, 12)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var p: Vector3 = Vector3(c.x + cos(a) * 2.3, g + 0.12, c.z + sin(a) * 2.3)
		kit.box(Transform3D(Basis(Vector3.UP, -a - PI * 0.5), p), Vector3(0.52, 0.14, 0.2), yellow if i % 2 == 0 else black, 0.0)
	for i: int in 4:
		var a: float = TAU * (float(i) + 0.5) / 4.0
		var p: Vector3 = Vector3(c.x + cos(a) * 2.75, g, c.z + sin(a) * 2.75)
		kit.cylinder(p, p + Vector3(0.0, 0.9, 0.0), 0.05, 0.05, 6, black, false)
		small.sphere(p + Vector3(0.0, 1.0, 0.0), 0.14, amber, 6, 4, true)


# Somersault ------------------------------------------------------------------

## Somersault: one thick round spine under two slim rails, a deck across
## between them, and a band in the train color round the spine every 2.4 m,
## so the track reads as a fat barber pole the wing seats straddle.
static func _somer(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var base: Color = look["rail"] as Color
	var rail: Color = ModelStyle.gloss(base)
	var spine: Color = ModelStyle.gloss(Palette.shade(base, 0.8))
	var deck: Color = ModelStyle.gloss(Palette.shade(base, 0.62))
	var band: Color = ModelStyle.gloss(look["train_color"] as Color)
	for side: float in [-0.4, 0.4]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.07, 6), Vector2(side, 0.0), rail)
	T.sweep(kit, frames, T.rect(0.46, 0.035), Vector2(0.0, -0.14), deck, false)
	T.sweep(kit, frames, MeshKit.ring_shape(0.36, 10), Vector2(0.0, -0.52), spine)
	var bands: int = T._count(seg.length, 2.4)
	for k: int in bands:
		var f: Transform3D = T._at(seg, seg.length, k, bands)
		small.cylinder(f * Vector3(0.0, -0.52, 0.16), f * Vector3(0.0, -0.52, -0.16), 0.385, 0.385, 10, band, false)


## Somersault supports: a tall narrow frame, two slim legs close together at
## the top that spread a little toward the ground, with a rung every 2.5 m
## and a cradle under the spine. Low track stands on one slim post.
static func _somer_columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var under: float = -0.88
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var cradle: Color = ModelStyle.gloss(look["rail"] as Color)
	var band: Color = ModelStyle.gloss(look["train_color"] as Color)
	var count: int = T._count(seg.length, 7.0)
	for k: int in count:
		var picked: Variant = PackL._spot(kit, small, seg, world, k, count, under, col)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, under)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.5:
			continue
		var b: Basis = PackL.heading(f)
		var right: Vector3 = T._flat_right(f)
		kit.box(Transform3D(b, top + Vector3(0.0, -0.1, 0.0)), Vector3(0.5, 0.1, 0.3), cradle, 0.0)
		if h > 4.0 and right != Vector3.ZERO:
			var feet: Array[Vector3] = []
			var spread: float = clampf(0.4 + h * 0.025, 0.5, 1.5)
			for s: float in [-1.0, 1.0]:
				var foot: Vector3 = top + right * s * spread
				foot.y = T._ground(world, foot.x, foot.z, g)
				feet.append(foot)
				kit.cylinder(foot + Vector3(0.0, 0.2, 0.0), top + right * s * 0.34 + Vector3(0.0, -0.2, 0.0), 0.13, 0.1, 8, col, false)
				T.footing(kit, foot, 0.4)
			var y: float = top.y - 2.0
			while y > g + 1.5:
				var t: float = (y - g) / (top.y - g)
				var a: Vector3 = feet[0].lerp(top + right * -0.34, t)
				var c: Vector3 = feet[1].lerp(top + right * 0.34, t)
				T.beam(small, a, c, 0.05, col, Vector3.UP)
				y -= 2.5
			kit.cylinder(Vector3(top.x - right.x * 0.4, top.y - 1.0, top.z - right.z * 0.4), Vector3(top.x + right.x * 0.4, top.y - 1.0, top.z + right.z * 0.4), 0.1, 0.1, 8, band, true, false)
			continue
		var r0: float = clampf(0.13 + h * 0.01, 0.13, 0.2)
		kit.cylinder(Vector3(top.x, g + 0.25, top.z), top + Vector3(0.0, -0.1, 0.0), r0, r0 * 0.8, 8, col, false)
		T.footing(kit, Vector3(top.x, g, top.z), r0 * 2.6)


## The shared bold rails, less the light line on top at the middle level, so
## a middle bold track weighs under a quarter of the full one.
static func _lean_rails(kit: MeshKit, frames: Array[Transform3D], far: bool, xs: Array, y: float, bright: Color, deep: Color, shine: Color) -> void:
	var r: float = 0.27
	for x: Variant in xs:
		var side: float = float(x)
		T.sweep(kit, frames, T.rect(r, 0.14), Vector2(side, y), deep, false)
		PackL._top(kit, frames, side - r, side + r, y + 0.15, bright)
		if far:
			PackL._top(kit, frames, side - r * 0.3, side + r * 0.45, y + 0.16, shine)
