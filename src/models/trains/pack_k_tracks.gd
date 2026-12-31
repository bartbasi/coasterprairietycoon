# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Track looks of pack k, the eight medium tracked rides: a low steel trough
## (toboggan), a slim rail between tree trunks (treetop cycles), four rails
## between hedges (steeple chase), a plank road with hay bales (soapbox
## derby), a spine with fins (dragon), a road beside a side rail (sidecar),
## a timber yardarm with masts (longboats) and a bamboo channel (bamboo
## rapids). Paint slots: 0 the main body of the track, 1 rails or ties,
## 2 the supports.

const T = preload("res://src/models/trains/track_looks.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")
const Far = preload("res://src/models/trains/track_far.gd")

const TROUGH_R: float = 1.5
const TROUGH_CY: float = 1.44


static func build(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	match kind:
		"toboggan_trough":
			_trough(kit, small, seg, frames, look)
		"treetop_rail":
			_treetop(kit, small, seg, frames, look)
		"steeple_rails":
			_steeple(kit, small, seg, frames, look)
		"soapbox_road":
			_soapbox(kit, small, seg, frames, look)
		"dragon_spine":
			_dragon(kit, small, seg, frames, look)
		"sidecar_track":
			_sidecar(kit, small, seg, frames, look)
		"longboat_rail":
			_longboat(kit, small, seg, frames, look)
		"bamboo_channel":
			_bamboo(kit, small, seg, frames, look)


## True when the look draws its own supports.
static func supports(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> bool:
	match kind:
		"treetop_rail":
			_trunks(kit, small, seg, look, world)
			return true
		"soapbox_road":
			var s: int = kit.size()
			T._trestle(kit, small, seg, ModelStyle.matte(look["support"] as Color), world)
			kit.paint_from(s, 2, ModelStyle.matte(look["support"] as Color))
			return true
		"longboat_rail":
			_masts(kit, small, seg, look, world)
			return true
		"bamboo_channel":
			_tripods(kit, small, seg, look, world)
			return true
		"dragon_spine":
			_claw_columns(kit, small, seg, look, world)
			return true
	return false


# Helpers ---------------------------------------------------------------------

static func _flat(kit: MeshKit, frames: Array[Transform3D], x0: float, x1: float, y: float, col: Color) -> void:
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(x0, y), Vector2(x1, y)]), PackedVector2Array([Vector2(0, 1), Vector2(0, 1)]), col)


## A wall across the frames at x from y0 to y1, facing out (dir 1 right, -1 left).
static func _wall(kit: MeshKit, frames: Array[Transform3D], x: float, y0: float, y1: float, dir: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(x, y1), Vector2(x, y0)]) if dir > 0.0 else PackedVector2Array([Vector2(x, y0), Vector2(x, y1)])
	T.sweep_strip(kit, frames, pts, PackedVector2Array([Vector2(dir, 0), Vector2(dir, 0)]), col)


static func _pairs(frames: Array[Transform3D], i: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = [frames[i], frames[i + 1]]
	return out


## An arc of a trough as points and outward normals, angles in degrees.
static func _arc(cx: float, cy: float, r: float, a0: float, a1: float, n: int) -> Array[PackedVector2Array]:
	var pts: PackedVector2Array = PackedVector2Array()
	var nrm: PackedVector2Array = PackedVector2Array()
	for i: int in n:
		var a: float = deg_to_rad(lerpf(a0, a1, float(i) / float(n - 1)))
		var dir: Vector2 = Vector2(cos(a), sin(a))
		pts.append(Vector2(cx, cy) + dir * r)
		nrm.append(dir)
	return [pts, nrm]


# Toboggan --------------------------------------------------------------------

## A shallow trough of brushed steel with a red rolled rim and red bands.
static func _trough(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var steel: Color = ModelStyle.metal(Palette.color("steel"))
	var outer: Color = ModelStyle.gloss(Palette.shade(Palette.color("steel"), 0.62))
	var rim: Color = ModelStyle.gloss(look["rail"] as Color)
	var s: int = kit.size()
	var inner: Array[PackedVector2Array] = _arc(0.0, TROUGH_CY, TROUGH_R, 230.0, 310.0, 9)
	var outs: Array[PackedVector2Array] = _arc(0.0, TROUGH_CY, TROUGH_R + 0.07, 230.0, 310.0, 9)
	var flipped: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in inner[1]:
		flipped.append(-p)
	T.sweep_strip(kit, frames, inner[0], flipped, steel)
	T.sweep_strip(kit, frames, outs[0], outs[1], outer)
	kit.paint_from(s, 0, steel)
	s = kit.size()
	for k: int in [0, 8]:
		var p: Vector2 = (inner[0][k] + outs[0][k]) * 0.5
		T.sweep(kit, frames, MeshKit.ring_shape(0.09, 6), p, rim)
	kit.paint_from(s, 1, rim)
	var count: int = T._count(seg.length, 3.2)
	var ss: int = small.size()
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var prev: Vector3 = Vector3.ZERO
		for i: int in 5:
			var a: float = deg_to_rad(lerpf(230.0, 310.0, float(i) / 4.0))
			var q: Vector3 = f * Vector3(cos(a) * (TROUGH_R + 0.11), TROUGH_CY + sin(a) * (TROUGH_R + 0.11), 0.0)
			if i > 0:
				T.beam(small, prev, q, 0.05, rim, f.basis.z)
			prev = q
	small.paint_from(ss, 1, rim)


# Treetop ---------------------------------------------------------------------

## A slim round rail with a top plate and a leaf green pennant every 18 m.
static func _treetop(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var plate: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.6))
	var s: int = kit.size()
	T.sweep(kit, frames, MeshKit.ring_shape(0.2, 8), Vector2(0.0, 0.0), rail)
	kit.paint_from(s, 0, rail)
	s = kit.size()
	T.sweep(kit, frames, T.rect(0.3, 0.04), Vector2(0.0, 0.21), plate, false)
	kit.paint_from(s, 1, plate)
	var count: int = T._count(seg.length, 1.6)
	var gold: Color = ModelStyle.metal(Palette.color("gold"))
	var ss: int = small.size()
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, 0.0, 0.0), Vector3(0.24, 0.24, 0.05), gold)
	small.paint_from(ss, 1, gold)
	var flags: int = T._count(seg.length, 18.0)
	var leaf: Color = ModelStyle.gloss(Palette.color("leaf"))
	for k: int in flags:
		var f: Transform3D = T._at(seg, seg.length, k, flags)
		if f.basis.y.y < 0.7:
			continue
		small.cylinder(f.origin + f.basis.y * 0.15, f.origin + f.basis.y * 0.85, 0.025, 0.02, 4, plate, false)
		var tip: Vector3 = f.origin + f.basis.y * 0.7 + f.basis.z * 0.55
		small.tri_flat(f.origin + f.basis.y * 0.85, f.origin + f.basis.y * 0.55, tip, leaf, f.basis.x)
		small.tri_flat(f.origin + f.basis.y * 0.85, tip, f.origin + f.basis.y * 0.55, leaf, -f.basis.x)


## Tree trunks beside the rail with a green crown and a branch to the rail.
static func _trunks(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var count: int = T._count(seg.length, 9.0)
	var bark: Color = ModelStyle.matte(look["support"] as Color)
	var bark_dark: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.7))
	var leaf_a: Color = ModelStyle.matte(Palette.color("leaf"))
	var leaf_b: Color = ModelStyle.matte(Palette.shade(Palette.color("leaf"), 1.12))
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var right: Vector3 = T._flat_right(f)
		if right == Vector3.ZERO or f.basis.y.y < 0.6:
			continue
		var side: float = 1.0 if k % 2 == 0 else -1.0
		var foot: Vector3 = f.origin + right * side * 2.1
		var g: float = T._ground(world, foot.x, foot.z, f.origin.y - 6.0)
		var arm_y: float = f.origin.y + 0.5
		if arm_y - g < 1.0 or not T._post_clear(world, foot, g, arm_y):
			continue
		var s: int = kit.size()
		kit.cylinder(Vector3(foot.x, g, foot.z), Vector3(foot.x, g + 0.7, foot.z), 0.5, 0.34, 7, bark_dark, false)
		kit.cylinder(Vector3(foot.x, g + 0.6, foot.z), Vector3(foot.x, arm_y, foot.z), 0.32, 0.2, 7, bark, false)
		var hold: Vector3 = f.origin + f.basis.y * 0.2
		kit.cylinder(Vector3(foot.x, arm_y - 0.7, foot.z), hold + right * side * 0.2, 0.15, 0.1, 6, bark, false)
		kit.box(Transform3D(f.basis, hold + f.basis.y * -0.02), Vector3(0.3, 0.09, 0.3), bark_dark, 0.0)
		kit.paint_from(s, 2, bark)
		kit.sphere(Vector3(foot.x, arm_y + 0.7, foot.z) + right * side * 0.25, 1.3, leaf_a, 8, 5, true, Vector3(1.0, 0.85, 1.0))
		kit.sphere(Vector3(foot.x, arm_y + 0.2, foot.z) + right * side * 0.9, 0.85, leaf_b, 7, 4, true)


# Steeple chase ---------------------------------------------------------------

## Four slim rails, light sleepers and a clipped hedge along each side.
static func _steeple(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var deck: Color = ModelStyle.matte(Palette.shade(Palette.color("timber"), 0.9))
	var hedge: Color = ModelStyle.matte(Palette.color("leaf"))
	var s: int = kit.size()
	for hx: float in [-2.12, 2.12]:
		T.sweep(kit, frames, T.rect(0.3, 0.3), Vector2(hx, 0.1), hedge, false)
	kit.paint_from(s, 0, hedge)
	s = kit.size()
	T.sweep(kit, frames, T.rect(1.8, 0.05), Vector2(0.0, -0.14), deck, false)
	for rx: float in [-1.35, -0.45, 0.45, 1.35]:
		T.sweep(kit, frames, T.rect(0.065, 0.075), Vector2(rx, 0.0), rail, false)
	kit.paint_from(s, 1, rail)
	var count: int = T._count(seg.length, 1.4)
	var white: Color = ModelStyle.gloss(Palette.color("white"))
	var ss: int = small.size()
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, -0.07, 0.0), Vector3(1.78, 0.03, 0.09), white)
	small.paint_from(ss, 1, white)
	var blooms: int = T._count(seg.length, 1.3)
	var pink: Color = ModelStyle.gloss(Palette.color("pink"))
	for k: int in blooms:
		var f: Transform3D = T._at(seg, seg.length, k, blooms)
		var hx2: float = 2.12 if k % 2 == 0 else -2.12
		T.fbox(small, f, Vector3(hx2 + (0.1 if k % 4 < 2 else -0.1), 0.42, 0.0), Vector3(0.07, 0.07, 0.07), pink)
	var posts: int = T._count(seg.length, 4.8)
	var gold: Color = ModelStyle.metal(Palette.color("gold"))
	ss = small.size()
	for k: int in posts:
		var f: Transform3D = T._at(seg, seg.length, k, posts)
		if f.basis.y.y < 0.8:
			continue
		for sx: float in [-1.0, 1.0]:
			var base: Vector3 = f * Vector3(sx * 2.45, 0.0, 0.0)
			small.cylinder(base, base + f.basis.y * 0.9, 0.07, 0.06, 5, white, false)
			small.sphere(base + f.basis.y * 0.98, 0.12, gold, 6, 4, true)
	small.paint_from(ss, 2, white)


# Soapbox ---------------------------------------------------------------------

## A road of mismatched planks, a log kerb in red and white, hay bales.
static func _soapbox(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var plank_a: Color = ModelStyle.matte(look["rail"] as Color)
	var plank_b: Color = ModelStyle.matte(Palette.shade(look["rail"] as Color, 0.84))
	var base: Color = ModelStyle.matte(look["support"] as Color)
	var s: int = kit.size()
	T.sweep(kit, frames, T.rect(1.55, 0.1), Vector2(0.0, -0.13), base, false)
	var edges: Array[float] = [-1.5, -0.9, -0.3, 0.3, 0.9, 1.5]
	for i: int in 5:
		_flat(kit, frames, edges[i] + (0.02 if i > 0 else 0.0), edges[i + 1] - (0.02 if i < 4 else 0.0), 0.0, plank_a if i % 2 == 0 else plank_b)
	kit.paint_from(s, 0, plank_a)
	var red: Color = ModelStyle.gloss(Palette.color("red"))
	var white: Color = ModelStyle.gloss(Palette.color("white"))
	s = kit.size()
	for i: int in frames.size() - 1:
		var pair: Array[Transform3D] = _pairs(frames, i)
		var col: Color = red if i % 2 == 0 else white
		for sx: float in [-1.68, 1.68]:
			T.sweep(kit, pair, MeshKit.ring_shape(0.17, 6), Vector2(sx, 0.08), col)
	kit.paint_from(s, 1, red)
	var count: int = T._count(seg.length, 1.6)
	var cleat: Color = ModelStyle.matte(Palette.shade(look["rail"] as Color, 0.55))
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, 0.012, 0.0), Vector3(1.5, 0.012, 0.045), cleat)
	var hay: Color = ModelStyle.matte(Palette.color("gold"))
	var hay_band: Color = ModelStyle.matte(Palette.shade(Palette.color("gold"), 0.7))
	var bales: int = T._count(seg.length, 7.0)
	for k: int in bales:
		var f: Transform3D = T._at(seg, seg.length, k, bales)
		if f.basis.y.y < 0.85:
			continue
		var sx: float = 2.25 if k % 2 == 0 else -2.25
		T.fbox(small, f, Vector3(sx, 0.22, 0.0), Vector3(0.38, 0.28, 0.5), hay, 0.04)
		T.fbox(small, f, Vector3(sx, 0.22, 0.0), Vector3(0.39, 0.29, 0.06), hay_band, 0.0)
	var flags: int = T._count(seg.length, 14.0)
	var pole: Color = ModelStyle.gloss(Palette.color("white"))
	var flag: Color = ModelStyle.gloss(look["train_color"] as Color)
	for k: int in flags:
		var f: Transform3D = T._at(seg, seg.length, k, flags)
		if f.basis.y.y < 0.85:
			continue
		var base_p: Vector3 = f * Vector3(-1.85 if k % 2 == 0 else 1.85, 0.0, 0.0)
		small.cylinder(base_p, base_p + f.basis.y * 1.5, 0.03, 0.025, 4, pole, false)
		var tip: Vector3 = base_p + f.basis.y * 1.2 + f.basis.z * 0.6
		small.tri_flat(base_p + f.basis.y * 1.5, base_p + f.basis.y * 0.9, tip, flag, f.basis.x)
		small.tri_flat(base_p + f.basis.y * 1.5, tip, base_p + f.basis.y * 0.9, flag, -f.basis.x)


# Dragon ----------------------------------------------------------------------

## Round green rails over a spine with gold fins standing up the middle, like
## the ridge of a dragon's back, and gold clasps every 6 m.
static func _dragon(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var rail: Color = ModelStyle.gloss(look["rail"] as Color)
	var spine: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.55))
	var gold: Color = ModelStyle.metal(look["support"] as Color)
	var s: int = kit.size()
	for sx: float in [-0.56, 0.56]:
		T.sweep(kit, frames, MeshKit.ring_shape(0.12, 6), Vector2(sx, 0.0), rail)
	kit.paint_from(s, 0, rail)
	s = kit.size()
	T.sweep(kit, frames, MeshKit.ring_shape(0.22, 8, PI / 8.0), Vector2(0.0, -0.46), spine)
	kit.paint_from(s, 1, spine)
	var count: int = T._count(seg.length, 0.9)
	var ss: int = small.size()
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		small.cylinder(f * Vector3(0.0, -0.18, 0.0), f * Vector3(0.0, 0.2, 0.0), 0.13, 0.0, 4, gold, false)
		for sx: float in [-1.0, 1.0]:
			T.beam(small, f * Vector3(sx * 0.55, -0.06, 0.0), f * Vector3(sx * 0.12, -0.4, 0.0), 0.04, spine, f.basis.z)
	small.paint_from(ss, 1, gold)
	var clasps: int = T._count(seg.length, 6.0)
	for k: int in clasps:
		var f: Transform3D = T._at(seg, seg.length, k, clasps)
		T.fbox(small, f, Vector3(0.0, 0.0, 0.0), Vector3(0.72, 0.15, 0.07), gold)


## Round columns on a clawed foot: three toes in the ground around the base.
static func _claw_columns(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var s: int = kit.size()
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	T._columns(kit, small, seg, col, world, -0.7)
	kit.paint_from(s, 2, col)
	var count: int = T._count(seg.length, 8.0)
	var claw: Color = ModelStyle.gloss(Palette.color("white"))
	for k: int in count:
		var picked: Variant = T._pick(seg, world, k, count, -0.7, T.MIN_UP)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, -0.7)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		if top.y - g < 0.5 or top.y - g > 10.0:
			continue
		for i: int in 3:
			var a: float = TAU * float(i) / 3.0 + 0.5
			var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
			kit.cylinder(Vector3(top.x, g + 0.3, top.z) + d * 0.2, Vector3(top.x, g + 0.02, top.z) + d * 0.75, 0.13, 0.0, 4, claw, false)


# Sidecar ---------------------------------------------------------------------

## A tarmac road: bike strip on the left, a side rail on the right, red and
## white kerb, yellow dashes, over a box spine.
static func _sidecar(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var tarmac: Color = ModelStyle.matte(look["rail"] as Color)
	var deep: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.6))
	var red: Color = ModelStyle.gloss(look["support"] as Color)
	var white: Color = ModelStyle.gloss(Palette.color("white"))
	var yellow: Color = ModelStyle.glow(Palette.color("yellow"))
	var s: int = kit.size()
	T.sweep(kit, frames, T.rect(0.8, 0.26), Vector2(0.15, -0.38), deep, false)
	_flat(kit, frames, -0.95, 1.2, -0.04, tarmac)
	_wall(kit, frames, -0.95, -0.14, -0.04, -1.0, tarmac)
	_wall(kit, frames, 1.2, -0.14, -0.04, 1.0, tarmac)
	kit.paint_from(s, 0, tarmac)
	s = kit.size()
	for i: int in frames.size() - 1:
		var pair: Array[Transform3D] = _pairs(frames, i)
		var col: Color = red if i % 2 == 0 else white
		T.sweep(kit, pair, T.rect(0.08, 0.06), Vector2(1.17, 0.0), col, false)
		_flat(kit, pair, -0.9, -0.84, -0.035, white)
	kit.paint_from(s, 1, red)
	var dashes: int = T._count(seg.length, 1.6)
	var ss: int = small.size()
	for k: int in dashes:
		var f: Transform3D = T._at(seg, seg.length, k, dashes)
		T.fbox(small, f, Vector3(-0.35, -0.025, 0.0), Vector3(0.04, 0.012, 0.35), yellow)
	small.paint_from(ss, 1, yellow)


# Longboat ---------------------------------------------------------------------

## A timber yardarm: a square beam with iron straps every 3 m and a pennant
## on a short mast every 14 m.
static func _longboat(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var beam: Color = ModelStyle.matte(look["rail"] as Color)
	var strap: Color = ModelStyle.metal(Palette.color("steel_dark"))
	var s: int = kit.size()
	T.sweep(kit, frames, T.rect(0.2, 0.17), Vector2(0.0, 0.05), beam, false)
	kit.paint_from(s, 0, beam)
	var count: int = T._count(seg.length, 3.0)
	var ss: int = small.size()
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, 0.05, 0.0), Vector3(0.215, 0.185, 0.07), strap)
		T.fbox(small, f, Vector3(0.0, -0.17, 0.0), Vector3(0.05, 0.06, 0.05), strap)
	small.paint_from(ss, 1, strap)
	var flags: int = T._count(seg.length, 14.0)
	var cloth: Color = ModelStyle.gloss(look["train_color"] as Color)
	var mast: Color = ModelStyle.matte(Palette.shade(look["rail"] as Color, 0.7))
	for k: int in flags:
		var f: Transform3D = T._at(seg, seg.length, k, flags)
		if f.basis.y.y < 0.7:
			continue
		small.cylinder(f.origin + f.basis.y * 0.2, f.origin + f.basis.y * 1.3, 0.04, 0.03, 4, mast, false)
		var top: Vector3 = f.origin + f.basis.y * 1.3
		var tip: Vector3 = top + f.basis.z * 0.9 + f.basis.y * -0.15
		small.tri_flat(top, top + f.basis.y * -0.4, tip, cloth, f.basis.x)
		small.tri_flat(top, tip, top + f.basis.y * -0.4, cloth, -f.basis.x)


## Ship masts beside the rail: a pole, a crow's nest ring, a yardarm over the
## rail, and a rope down from the arm's end.
static func _masts(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var count: int = T._count(seg.length, 9.0)
	var pole: Color = ModelStyle.matte(look["support"] as Color)
	var ring: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.75))
	var rope: Color = ModelStyle.matte(Palette.color("paving"))
	var cloth: Color = ModelStyle.gloss(look["train_color"] as Color)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var right: Vector3 = T._flat_right(f)
		if right == Vector3.ZERO or f.basis.y.y < 0.6:
			continue
		var side: float = 1.0 if k % 2 == 0 else -1.0
		var foot: Vector3 = f.origin + right * side * 2.0
		var g: float = T._ground(world, foot.x, foot.z, f.origin.y - 6.0)
		var arm_y: float = f.origin.y + 0.65
		if arm_y - g < 1.0 or not T._post_clear(world, foot, g, arm_y):
			continue
		var s: int = kit.size()
		kit.cylinder(Vector3(foot.x, g, foot.z), Vector3(foot.x, arm_y + 0.6, foot.z), 0.26, 0.18, 7, pole, false)
		kit.cylinder(Vector3(foot.x, arm_y - 0.05, foot.z), Vector3(f.origin.x, arm_y - 0.05, f.origin.z) - right * side * 0.12, 0.1, 0.08, 6, pole, false)
		kit.cylinder(Vector3(foot.x, arm_y + 0.25, foot.z), Vector3(foot.x, arm_y + 0.4, foot.z), 0.5, 0.5, 8, ring, true, false)
		kit.paint_from(s, 2, pole)
		T.footing(kit, Vector3(foot.x, g, foot.z), 0.45)
		# A rope from the mast's lower part up to the arm's end.
		var low: Vector3 = Vector3(foot.x, maxf(g + 1.2, arm_y - 3.0), foot.z)
		small.cylinder(low, Vector3(f.origin.x, arm_y - 0.05, f.origin.z) - right * side * 0.3, 0.025, 0.025, 4, rope, false)
		var top: Vector3 = Vector3(foot.x, arm_y + 0.6, foot.z)
		var tip: Vector3 = top + f.basis.z * 0.8 + Vector3(0.0, -0.1, 0.0)
		small.tri_flat(top, top + Vector3(0.0, -0.35, 0.0), tip, cloth, right)
		small.tri_flat(top, tip, top + Vector3(0.0, -0.35, 0.0), cloth, -right)


# Bamboo ----------------------------------------------------------------------

## A half pipe of bamboo: green inside, yellow outside, rings at every node
## and water in the bottom.
static func _bamboo(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var inner_col: Color = ModelStyle.gloss(look["rail"] as Color)
	var outer_col: Color = ModelStyle.gloss(Palette.shade(look["rail"] as Color, 0.78))
	var node: Color = ModelStyle.matte(look["support"] as Color)
	var water: Color = ModelStyle.gloss(Palette.shade(Palette.color("water_shallow"), 0.8))
	var cy: float = 0.55
	var r: float = 1.02
	var s: int = kit.size()
	var inner: Array[PackedVector2Array] = _arc(0.0, cy, r, 195.0, 345.0, 11)
	var outs: Array[PackedVector2Array] = _arc(0.0, cy, r + 0.1, 195.0, 345.0, 11)
	var flipped: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in inner[1]:
		flipped.append(-p)
	T.sweep_strip(kit, frames, inner[0], flipped, inner_col)
	T.sweep_strip(kit, frames, outs[0], outs[1], outer_col)
	kit.paint_from(s, 0, inner_col)
	s = kit.size()
	var wy: float = cy - r + 0.2
	var wx: float = sqrt(maxf(r * r - (cy - wy) * (cy - wy), 0.01)) - 0.02
	_flat(kit, frames, -wx, wx, wy, water)
	for k: int in [0, 10]:
		var p: Vector2 = (inner[0][k] + outs[0][k]) * 0.5
		T.sweep(kit, frames, MeshKit.ring_shape(0.09, 6), p, node)
	kit.paint_from(s, 1, node)
	var count: int = T._count(seg.length, 2.4)
	var ss: int = small.size()
	var rope: Color = ModelStyle.matte(Palette.color("gold"))
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var prev: Vector3 = Vector3.ZERO
		for i: int in 6:
			var a: float = deg_to_rad(lerpf(195.0, 345.0, float(i) / 5.0))
			var q: Vector3 = f * Vector3(cos(a) * (r + 0.15), cy + sin(a) * (r + 0.15), 0.0)
			if i > 0:
				T.beam(small, prev, q, 0.09, node, f.basis.z)
				T.beam(small, prev, q, 0.03, rope, f.basis.z)
			prev = q
	small.paint_from(ss, 1, node)


## Bamboo A frames: two lashed poles under each node, with a cross pole.
static func _tripods(kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var count: int = T._count(seg.length, 4.8)
	var pole: Color = ModelStyle.gloss(look["rail"] as Color)
	var ring: Color = ModelStyle.matte(look["support"] as Color)
	for k: int in count:
		var picked: Variant = T._pick(seg, world, k, count, -0.55, 0.7)
		if picked == null:
			continue
		var f: Transform3D = picked
		var right: Vector3 = T._flat_right(f)
		if right == Vector3.ZERO:
			continue
		var top: Vector3 = T.seat(f, -0.5)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		var h: float = top.y - g
		if h < 0.6:
			continue
		var s: int = kit.size()
		var spread: float = 1.0 + h * 0.07
		var feet: Array[Vector3] = []
		for sx: float in [-1.0, 1.0]:
			var foot: Vector3 = top + right * sx * spread
			foot.y = T._ground(world, foot.x, foot.z, g)
			feet.append(foot)
			var from: Vector3 = top + right * sx * 0.7
			kit.cylinder(foot, from, 0.15, 0.12, 6, pole, false)
			var mid: Vector3 = foot.lerp(from, 0.5)
			kit.cylinder(mid - Vector3(0.0, 0.05, 0.0), mid + Vector3(0.0, 0.05, 0.0), 0.2, 0.2, 6, ring, false)
		kit.cylinder(feet[0].lerp(top, 0.62), feet[1].lerp(top, 0.62), 0.09, 0.09, 5, pole, false)
		kit.paint_from(s, 2, pole)
		T.footing(kit, feet[0], 0.3)
		T.footing(kit, feet[1], 0.3)


# Bold track ------------------------------------------------------------------

## The bold track of the two single rail looks at middle (level 1) and far
## (level 2) zoom: one thick beam with a bright top, so they do not turn into
## the two rail strip the shared far track draws. True when drawn here.
static func build_far(kind: String, kit: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary, world: World, level: int) -> bool:
	if kind != "treetop_rail" and kind != "longboat_rail":
		return false
	var far: bool = level >= 2
	var rail_c: Color = Far.bold(look["rail"] as Color)
	var half: float = 0.62 if far else 0.42
	T.sweep(kit, frames, T.rect(half, 0.24), Vector2(0.0, 0.0), ModelStyle.gloss(Palette.shade(rail_c, 0.7)), false)
	Far._top(kit, frames, -half, half, 0.25, ModelStyle.gloss(rail_c))
	if not far:
		Far._top(kit, frames, -half * 0.3, half * 0.3, 0.26, ModelStyle.glow(rail_c.lerp(Color.WHITE, 0.45)))
	Far._columns(kit, seg, look, world, far)
	return true
