# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Track looks of the tracked rides that are not coasters: a go-kart circuit
## with curbs and tire walls, a vintage car road with a guide rail and
## hedges, the story ride's show building, a miniature railway, a monorail
## beam, a chairlift cable, and three water channels (log flume, rapids,
## splash boats). Same frames and kits as track_looks.gd.

const T = preload("res://src/models/trains/track_looks.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")
const StoryScenes = preload("res://src/models/trains/story_scenes.gd")

const LOOKS: Array[String] = ["kart_track", "guide_rail", "show_tunnel", "railway", "monorail_beam", "cable", "log_channel", "rapids_channel", "splash_channel"]


static func handles(kind: String) -> bool:
	return LOOKS.has(kind)


## The gravel bed under low track: only the water channels want one.
static func wants_bed(kind: String) -> bool:
	return kind in ["log_channel", "rapids_channel", "splash_channel"]


static func underside(kind: String) -> float:
	match kind:
		"rapids_channel":
			return -0.6
		"splash_channel":
			return -0.55
	return -0.45


static func build(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	match kind:
		"kart_track":
			_kart(kit, small, seg, frames, look)
		"guide_rail":
			_guide(kit, small, seg, frames, look)
		"show_tunnel":
			_tunnel(kit, small, seg, frames, look)
		"railway":
			_railway(kit, small, seg, frames, look)
		"monorail_beam":
			_beam(kit, small, seg, frames, look)
		"cable":
			# The cable runs out on one side of the line and back on the
			# other, TrackRide.CABLE_R each side of it.
			for s: float in [-1.0, 1.0]:
				T.sweep(kit, frames, MeshKit.ring_shape(0.05, 5), Vector2(s * TrackRide.CABLE_R, 0.0), ModelStyle.metal(Palette.color("steel_dark")))
		"log_channel":
			_log_channel(kit, small, seg, frames, look)
		"rapids_channel":
			_rapids(kit, small, seg, frames, look)
		"splash_channel":
			_splash(kit, small, seg, frames, look)


static func supports(kind: String, kit: MeshKit, small: MeshKit, seg: TrackSegment, look: Dictionary, world: World) -> void:
	var col: Color = look["support"] as Color
	match kind:
		"railway", "log_channel":
			T._trestle(kit, small, seg, ModelStyle.matte(col), world)
		"cable":
			_towers(kit, small, seg, ModelStyle.gloss(col), world)
		"monorail_beam":
			if bool(look.get("hang", false)):
				T._gallows(kit, small, seg, ModelStyle.gloss(col), world)
			else:
				_pylons(kit, small, seg, ModelStyle.gloss(col), world)
		"show_tunnel":
			# The building stands on the ground; raised parts get columns.
			T._columns(kit, small, seg, ModelStyle.gloss(Palette.color("concrete")), world, -0.5)
		_:
			T._columns(kit, small, seg, ModelStyle.gloss(col), world, underside(kind))


## Flat strip across the frames from x0 to x1 at height y, facing up.
static func _strip(kit: MeshKit, frames: Array[Transform3D], x0: float, x1: float, y: float, col: Color) -> void:
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(x0, y), Vector2(x1, y)]), PackedVector2Array([Vector2(0, 1), Vector2(0, 1)]), col)


## A wall across the frames at x from y0 to y1, facing out (dir 1 right, -1
## left).
static func _wall(kit: MeshKit, frames: Array[Transform3D], x: float, y0: float, y1: float, dir: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(x, y1), Vector2(x, y0)]) if dir > 0.0 else PackedVector2Array([Vector2(x, y0), Vector2(x, y1)])
	T.sweep_strip(kit, frames, pts, PackedVector2Array([Vector2(dir, 0), Vector2(dir, 0)]), col)


static func _hash(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.547, 1.0)


# Go-karts --------------------------------------------------------------------

## Dark tarmac with red and white curbs, a concrete deck under it and stacks
## of tires along both edges.
static func _kart(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var w: float = 1.75
	var tarmac: Color = ModelStyle.matte(Palette.color("tarmac"))
	var red: Color = ModelStyle.gloss(look["rail"] as Color)
	var white: Color = ModelStyle.gloss(Palette.color("white"))
	_strip(kit, frames, -w + 0.3, w - 0.3, 0.0, tarmac)
	T.sweep(kit, frames, T.rect(w + 0.05, 0.1), Vector2(0.0, -0.12), ModelStyle.matte(Palette.color("concrete")), false)
	for i: int in frames.size() - 1:
		var pair: Array[Transform3D] = [frames[i], frames[i + 1]]
		var col: Color = red if i % 2 == 0 else white
		_strip(kit, pair, -w, -w + 0.3, 0.02, col)
		_strip(kit, pair, w - 0.3, w, 0.02, col)
	# A dashed white line down the middle.
	for i: int in range(0, frames.size() - 1, 2):
		var dash: Array[Transform3D] = [frames[i], frames[i + 1]]
		_strip(small, dash, -0.05, 0.05, 0.01, white)
	var tire: Color = ModelStyle.gloss(Palette.color("rubber"))
	var bands: Array[Color] = [red, white, ModelStyle.gloss(Palette.color("blue"))]
	var count: int = T._count(seg.length, 1.3)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		if f.basis.y.y < 0.8:
			continue
		for s: float in [-1.0, 1.0]:
			var base: Vector3 = f * Vector3(s * (w + 0.35), -0.02, 0.0)
			for h: int in 3:
				var a: Vector3 = base + Vector3(0.0, 0.19 * float(h), 0.0)
				var col: Color = bands[(k + h) % 3] if h == 2 else tire
				small.cylinder(a, a + Vector3(0.0, 0.18, 0.0), 0.26, 0.26, 6, col, h == 2, false)


# Vintage car road ------------------------------------------------------------

## A pale road with white edge lines, a steel guide rail down the middle, low
## hedges on both sides and lamp posts now and then.
static func _guide(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var w: float = 1.25
	var road: Color = ModelStyle.matte(Palette.color("paving"))
	var line: Color = ModelStyle.gloss(look["rail"] as Color)
	var hedge: Color = ModelStyle.matte(Palette.color("leaf"))
	_strip(kit, frames, -w, w, 0.0, road)
	T.sweep(kit, frames, T.rect(w + 0.4, 0.1), Vector2(0.0, -0.12), ModelStyle.matte(Palette.color("concrete")), false)
	for s: float in [-1.0, 1.0]:
		_strip(small, frames, s * (w - 0.18) - 0.05, s * (w - 0.18) + 0.05, 0.01, line)
		T.sweep(kit, frames, T.rect(0.17, 0.2), Vector2(s * (w + 0.2), 0.18), hedge, false)
	T.sweep(small, frames, T.rect(0.04, 0.05), Vector2(0.0, 0.04), ModelStyle.metal(Palette.color("steel")), false)
	var count: int = T._count(seg.length, 7.0)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		if f.basis.y.y < 0.8:
			continue
		var s: float = 1.0 if k % 2 == 0 else -1.0
		var foot: Vector3 = f * Vector3(s * (w + 0.2), 0.35, 0.0)
		small.cylinder(foot, foot + Vector3(0.0, 1.6, 0.0), 0.045, 0.035, 5, ModelStyle.gloss(Palette.color("navy")), false, false)
		small.box(Transform3D(Basis.IDENTITY, foot + Vector3(0.0, 1.7, 0.0)), Vector3(0.12, 0.12, 0.12), ModelStyle.glow(Palette.color("bulb")), 0.0)


# Story ride ------------------------------------------------------------------

## A show building that follows the track: painted outside walls with
## diamonds, a dark roof with gold stars and a gold cornice, and inside, dark
## walls with glowing mushrooms along the way.
static func _tunnel(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var w: float = 2.0
	var h: float = 3.3
	var outside: Color = ModelStyle.gloss(look["rail"] as Color)
	var inside: Color = ModelStyle.matte(Palette.shade(Palette.color("navy"), 0.7))
	var floor_col: Color = ModelStyle.matte(Palette.shade(look["rail"] as Color, 0.45))
	var roof: Color = ModelStyle.gloss(Palette.color("navy"))
	var gold: Color = ModelStyle.metal(look["support"] as Color)
	_strip(kit, frames, -w + 0.1, w - 0.1, 0.0, floor_col)
	T.sweep(small, frames, T.rect(0.04, 0.04), Vector2(0.0, 0.04), ModelStyle.metal(Palette.color("steel")), false)
	for s: float in [-1.0, 1.0]:
		_wall(kit, frames, s * (w - 0.1), -0.5, h - 0.1, -s, inside)
		_wall(kit, frames, s * w, -0.6, h, s, outside)
		T.sweep(kit, frames, T.rect(0.12, 0.09), Vector2(s * w, h + 0.02), gold, false)
	_strip(kit, frames, -w, w, h, roof)
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(w, h - 0.1), Vector2(-w, h - 0.1)]), PackedVector2Array([Vector2(0, -1), Vector2(0, -1)]), inside)
	# Between the story scenes: a painted wave along each inside wall and
	# little stars on the ceiling (a scene's own walls and ceiling cover them).
	var wave: Color = ModelStyle.matte(Palette.color("teal"))
	for i: int in frames.size() - 1:
		var d0: float = seg.length * float(i) / float(frames.size() - 1)
		var d1: float = seg.length * float(i + 1) / float(frames.size() - 1)
		var y0: float = 0.75 + 0.14 * sin(d0 * 2.4)
		var y1: float = 0.75 + 0.14 * sin(d1 * 2.4)
		for s: float in [-1.0, 1.0]:
			var x: float = s * (w - 0.11)
			var a0: Vector3 = frames[i] * Vector3(x, y0 - 0.1, 0.0)
			var a1: Vector3 = frames[i] * Vector3(x, y0 + 0.1, 0.0)
			var b0: Vector3 = frames[i + 1] * Vector3(x, y1 - 0.1, 0.0)
			var b1: Vector3 = frames[i + 1] * Vector3(x, y1 + 0.1, 0.0)
			small.quad_flat(a0, b0, b1, a1, wave, frames[i].basis.x * -s)
	var stars: int = T._count(seg.length, 1.1)
	var star_col: Color = ModelStyle.glow(Palette.color("bulb"))
	for k: int in stars:
		var f: Transform3D = T._at(seg, seg.length, k, stars)
		var x: float = (_hash(f.origin.x + float(k), f.origin.z) - 0.5) * 3.0
		var c: Vector3 = f * Vector3(x, h - 0.11, 0.0)
		var down: Basis = Basis(f.basis.x, -f.basis.y, -f.basis.z)
		_star_flat(small, c, down, 0.07 + 0.05 * _hash(f.origin.z, float(k)), star_col)
	var count: int = T._count(seg.length, 2.6)
	var glow_cols: Array[String] = ["pink", "mint", "yellow", "sky"]
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		# A gold star on the roof.
		var c: Vector3 = f * Vector3(0.0, h + 0.02, 0.0)
		_star_flat(small, c, f.basis, 0.55, gold)
		# A colored diamond on each outside wall.
		var dcol: Color = ModelStyle.gloss(Palette.color("teal" if k % 2 == 0 else "yellow"))
		for s: float in [-1.0, 1.0]:
			var m: Vector3 = f * Vector3(s * (w + 0.01), h * 0.55, 0.0)
			var up: Vector3 = f.basis.y * 0.7
			var along: Vector3 = f.basis.z * 0.5
			small.quad_flat(m + up, m + along, m - up, m - along, dcol, f.basis.x * s)
		# A glowing mushroom inside, on alternate sides, but not where a
		# story scene may stand.
		if StoryScenes.fits(seg):
			continue
		var side: float = 1.0 if k % 2 == 0 else -1.0
		var stem: Vector3 = f * Vector3(side * (w - 0.55), 0.0, 0.0)
		var glow: Color = ModelStyle.glow(Palette.color(glow_cols[k % glow_cols.size()]))
		small.cylinder(stem, stem + f.basis.y * 0.7, 0.09, 0.07, 5, ModelStyle.matte(Palette.color("warm_white")), false, false)
		small.sphere(stem + f.basis.y * 0.72, 0.36, glow, 7, 3, true, Vector3(1.0, 0.55, 1.0), f.basis)


## A five point star lying flat in a frame.
static func _star_flat(kit: MeshKit, c: Vector3, b: Basis, r: float, col: Color) -> void:
	for i: int in 5:
		var a0: float = TAU * float(i) / 5.0
		var a1: float = a0 + TAU / 10.0
		var a2: float = a0 - TAU / 10.0
		var tip: Vector3 = c + b * Vector3(sin(a0) * r, 0.0, cos(a0) * r)
		var l: Vector3 = c + b * Vector3(sin(a1) * r * 0.42, 0.0, cos(a1) * r * 0.42)
		var rr: Vector3 = c + b * Vector3(sin(a2) * r * 0.42, 0.0, cos(a2) * r * 0.42)
		kit.tri_flat(tip, l, c, col, b.y)
		kit.tri_flat(tip, rr, c, col, b.y)


# Miniature railway -----------------------------------------------------------

## Steel rails on timber sleepers over a ballast bank.
static func _railway(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var ballast: Color = ModelStyle.matte(Palette.color("ballast"))
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(-1.2, -0.35), Vector2(-0.85, 0.0), Vector2(0.85, 0.0), Vector2(1.2, -0.35)]), PackedVector2Array([Vector2(-0.6, 0.8), Vector2(-0.2, 1.0), Vector2(0.2, 1.0), Vector2(0.6, 0.8)]), ballast)
	var sleeper: Color = ModelStyle.matte(look["support"] as Color)
	var count: int = T._count(seg.length, 0.6)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		T.fbox(small, f, Vector3(0.0, 0.03, 0.0), Vector3(0.78, 0.035, 0.12), sleeper)
	var rail: Color = ModelStyle.metal(look["rail"] as Color)
	for side: float in [-0.55, 0.55]:
		T.sweep(kit, frames, T.rect(0.04, 0.045), Vector2(side, 0.1), rail, false)


# Monorail --------------------------------------------------------------------

## A white beam with a colored stripe. Cars ride on top of it, or hang under
## it when the type hangs.
static func _beam(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var beam: Color = ModelStyle.gloss(look["support"] as Color)
	var stripe: Color = ModelStyle.gloss(look["train_color"] as Color)
	var hung: bool = bool(look.get("hang", false))
	var y: float = 0.32 if hung else -0.66
	var hh: float = 0.36 if hung else 0.62
	T.sweep(kit, frames, T.rect(0.42, hh), Vector2(0.0, y), beam, false)
	for s: float in [-1.0, 1.0]:
		T.sweep(small, frames, T.rect(0.012, 0.07), Vector2(s * 0.43, y), stripe, false)


## T shaped concrete pylons under the beam, every 12 m.
static func _pylons(kit: MeshKit, small: MeshKit, seg: TrackSegment, col: Color, world: World) -> void:
	var count: int = T._count(seg.length, 12.0)
	for k: int in count:
		var picked: Variant = T._pick(seg, world, k, count, -1.3, 0.7)
		if picked == null:
			continue
		var f: Transform3D = picked
		var top: Vector3 = T.seat(f, -1.28)
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		if top.y - g < 0.5:
			continue
		kit.cylinder(Vector3(top.x, g, top.z), top + Vector3(0.0, -0.3, 0.0), 0.38, 0.26, 8, col, false)
		kit.box(Transform3D(f.basis, top + f.basis.y * -0.15), Vector3(0.62, 0.15, 0.45), col)
		T.footing(kit, Vector3(top.x, g, top.z), 0.75)
	# On the ground the beam would read as a hose. Every 4 m a wide collar
	# and a footing hold it, so it looks like a beam on short posts.
	var low_count: int = T._count(seg.length, 4.0)
	var collar: Color = ModelStyle.matte(Palette.color("concrete"))
	for k2: int in low_count:
		# Not _pick: the ride's own track box is under the beam here.
		var f2: Transform3D = T.frame(seg, (float(k2) + 0.5) * seg.length / float(low_count))
		if f2.basis.y.y < 0.7:
			continue
		var bottom: Vector3 = f2.origin + f2.basis.y * -1.28
		var g2: float = T._ground(world, bottom.x, bottom.z, bottom.y - 3.0)
		var gap: float = bottom.y - g2
		# Higher than this the pylons carry it.
		if gap >= 2.0:
			continue
		# A clamp band around the beam, a little wider than it, so a beam
		# lying in the grass is cut into beam lengths and not one hose.
		kit.box(Transform3D(f2.basis, f2.origin + f2.basis.y * -0.66), Vector3(0.5, 0.67, 0.16), collar, 0.0)
		if gap < 0.1:
			continue
		# A wide sleeper under the beam and a post at each side down to the
		# ground, so the beam stands up off the grass on short legs.
		kit.box(Transform3D(f2.basis, bottom + f2.basis.y * -0.05), Vector3(1.05, 0.12, 0.34), collar, 0.0)
		for sx: float in [-1.0, 1.0]:
			var foot: Vector3 = bottom + f2.basis.x * sx * 0.85
			var half: float = maxf(gap * 0.5, 0.05)
			kit.box(Transform3D(Basis(Vector3(f2.basis.x.x, 0.0, f2.basis.x.z).normalized(), Vector3.UP, Vector3(f2.basis.z.x, 0.0, f2.basis.z.z).normalized()), Vector3(foot.x, g2 + half, foot.z)), Vector3(0.14, half, 0.28), collar, 0.0)


# Chairlift -------------------------------------------------------------------

## Tall towers every 14 m between the two cables: a tapered pole up the
## middle, where the chairs pass either side of it, a cross arm over both
## cables, and a sheave frame on each cable with dark wheels it runs on.
static func _towers(kit: MeshKit, small: MeshKit, seg: TrackSegment, col: Color, world: World) -> void:
	if seg.flags & TrackSegment.FLAG_STATION:
		return
	var count: int = T._count(seg.length, 14.0)
	var wheel: Color = ModelStyle.gloss(Palette.color("rubber"))
	var steel: Color = ModelStyle.metal(Palette.color("steel"))
	var half: float = TrackRide.CABLE_R
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var right: Vector3 = T._flat_right(f)
		if right == Vector3.ZERO:
			continue
		var cable: Vector3 = f.origin
		var arm_y: float = cable.y + 0.7
		var foot: Vector3 = cable
		var g: float = T._ground(world, foot.x, foot.z, cable.y - 6.0)
		if not T._under_clear(world, foot, g, arm_y - 3.5):
			continue
		foot.y = g
		if arm_y - g < 1.5:
			continue
		var top: Vector3 = Vector3(cable.x, arm_y, cable.z)
		kit.cylinder(foot, top + Vector3(0.0, 0.15, 0.0), 0.26, 0.17, 8, col, true)
		T.footing(kit, foot, 0.6)
		T.beam(kit, top - right * (half + 0.35), top + right * (half + 0.35), 0.13, col, Vector3.UP)
		for s: float in [-1.0, 1.0]:
			T.beam(small, top - Vector3(0.0, 1.0, 0.0), top + right * s * half * 0.6, 0.05, col)
		# A sheave frame under the arm on each cable, two wheels each side.
		var fwd: Vector3 = Vector3(-f.basis.z.x, 0.0, -f.basis.z.z).normalized()
		for s: float in [-1.0, 1.0]:
			var over: Vector3 = top + right * s * half
			T.beam(small, over + Vector3(0.0, 0.1, 0.0), over - Vector3(0.0, 0.45, 0.0), 0.06, steel, right)
			small.box(Transform3D(Basis(right, Vector3.UP, -fwd), over - Vector3(0.0, 0.5, 0.0)), Vector3(0.05, 0.05, 0.75), steel, 0.0)
			for z: float in [-0.55, -0.2, 0.2, 0.55]:
				var at: Vector3 = over - Vector3(0.0, 0.58, 0.0) + fwd * z
				small.cylinder(at - right * 0.05, at + right * 0.05, 0.13, 0.13, 8, wheel, true, false)


## The big wheel the cable turns round at an end of the line, lying flat at
## cable height: a rim the cable rides in, spokes, and a hub on a post. at is
## the end of the line (lifted like the cable), the wheel's middle, so its rim
## runs through both cables (TrackRide._line_frame turns the chairs round it).
static func cable_wheel(kit: MeshKit, at: Vector3, col: Color, ground: float) -> void:
	var r: float = TrackRide.CABLE_R
	var steel: Color = ModelStyle.metal(Palette.color("steel_dark"))
	var hub: Vector3 = at
	kit.torus(Transform3D(Basis.IDENTITY, hub), r, 0.09, steel, 20, 5)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		var spoke: Vector3 = Vector3(cos(a), 0.0, sin(a)) * (r - 0.05)
		T.beam(kit, hub, hub + spoke, 0.06, col, Vector3.UP)
	kit.cylinder(hub - Vector3(0.0, 0.18, 0.0), hub + Vector3(0.0, 0.18, 0.0), 0.3, 0.3, 8, col, true)
	# The post that holds the wheel up, from the ground or the platform.
	if hub.y - ground > 0.5:
		kit.cylinder(Vector3(hub.x, ground, hub.z), hub - Vector3(0.0, 0.18, 0.0), 0.2, 0.16, 8, col, true)
	kit.cylinder(hub + Vector3(0.0, 0.18, 0.0), hub + Vector3(0.0, 0.5, 0.0), 0.16, 0.08, 8, col, true)


# Water channels --------------------------------------------------------------

## A timber trough: plank walls in two shades, a top rail, water and posts.
static func _log_channel(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var inner: Color = ModelStyle.matte(look["rail"] as Color)
	var outer: Color = ModelStyle.matte(look["support"] as Color)
	var seam: Color = ModelStyle.matte(Palette.shade(look["support"] as Color, 0.7))
	# The splash pool at the foot of the drop is a wide trough.
	var w: float = 1.8 if seg.piece.contains("pool") else 0.85
	_channel(kit, frames, w, 0.12, -0.35, 0.55, inner, outer)
	if w > 1.0:
		_pool_ends(kit, frames, 0.85, w, 0.12, -0.35, 0.55, outer)
	for s: float in [-1.0, 1.0]:
		T.sweep(kit, frames, T.rect(0.1, 0.05), Vector2(s * (w + 0.06), 0.58), inner, false)
		for y: float in [0.25, -0.05]:
			T.sweep(small, frames, T.rect(0.01, 0.015), Vector2(s * (w + 0.125), y), seam, false)
	_water(kit, frames, w, -0.1)
	var count: int = T._count(seg.length, 1.6)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		for s: float in [-1.0, 1.0]:
			T.fbox(small, f, Vector3(s * (w + 0.17), 0.08, 0.0), Vector3(0.06, 0.5, 0.07), outer)


## A wide rough channel: concrete walls, boulders on the rims and in the
## water, and white foam.
static func _rapids(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var wall: Color = ModelStyle.matte(look["rail"] as Color)
	var w: float = 2.0
	_channel(kit, frames, w, 0.15, -0.5, 0.35, wall, wall)
	_water(kit, frames, w, -0.1)
	var rock: Color = ModelStyle.matte(Palette.color("rock"))
	var foam: Color = ModelStyle.gloss(Color(0.86, 0.95, 1.0))
	var count: int = T._count(seg.length, 1.4)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		var r: float = _hash(float(k), seg.length)
		var x: float = (r * 2.0 - 1.0) * (w - 0.6)
		# Foam as small chevrons pointing downstream.
		for j: int in 2:
			var c: Vector3 = Vector3(x if j == 0 else -x * 0.5, -0.08, 0.5 * float(j))
			small.tri_flat(f * (c + Vector3(-0.22, 0.0, 0.08)), f * (c + Vector3(0.22, 0.0, 0.08)), f * (c + Vector3(0.0, 0.0, -0.14)), foam, f.basis.y)
		if k % 3 == 0:
			var s: float = 1.0 if r > 0.5 else -1.0
			small.sphere(f * Vector3(s * (w + 0.1), 0.4, 0.0), 0.4 + r * 0.2, rock, 6, 3, false, Vector3(1.0, 0.7, 1.1), f.basis)
		if k % 4 == 2:
			small.sphere(f * Vector3((r - 0.5) * 1.6, -0.1, 0.0), 0.28, rock, 5, 3, false, Vector3(1.2, 0.6, 1.0), f.basis)


## The splash boat channel: smooth concrete with a colored cap, and a wide
## pool with low walls where the piece is the splash pool.
static func _splash(kit: MeshKit, small: MeshKit, seg: TrackSegment, frames: Array[Transform3D], look: Dictionary) -> void:
	var wall: Color = ModelStyle.gloss(look["rail"] as Color)
	var cap: Color = ModelStyle.gloss(look["support"] as Color)
	var w: float = 4.0 if seg.piece.contains("pool") else 1.6
	var top: float = 0.35 if w > 2.0 else 0.6
	_channel(kit, frames, w, 0.14, -0.45, top, wall, wall)
	if w > 2.0:
		_pool_ends(kit, frames, 1.6, w, 0.14, -0.45, top, wall)
	for s: float in [-1.0, 1.0]:
		T.sweep(kit, frames, T.rect(0.1, 0.05), Vector2(s * (w + 0.07), top + 0.03), cap, false)
	_water(kit, frames, w, -0.1)


## Inside and outside walls of a channel with a floor and a bottom.
static func _channel(kit: MeshKit, frames: Array[Transform3D], w: float, t: float, y0: float, y1: float, inner: Color, outer: Color) -> void:
	for s: float in [-1.0, 1.0]:
		_wall(kit, frames, s * w, y0, y1, -s, inner)
		_wall(kit, frames, s * (w + t), y0 - 0.1, y1, s, outer)
	_strip(kit, frames, -w, w, y0, inner)
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(w + t, y0 - 0.1), Vector2(-w - t, y0 - 0.1)]), PackedVector2Array([Vector2(0, -1), Vector2(0, -1)]), outer)


## End walls where a wide pool meets the narrow channel, so the pool reads as
## a closed basin with the channel running through it.
static func _pool_ends(kit: MeshKit, frames: Array[Transform3D], narrow: float, wide: float, t: float, y0: float, y1: float, col: Color) -> void:
	# From the channel's inside face to the pool's outside face, so it
	# overlaps the channel wall and leaves no gap, and a little thicker.
	var half_x: float = (wide + t - narrow) * 0.5
	var mid_x: float = narrow + half_x
	var half_y: float = (y1 - y0 + 0.1) * 0.5
	for f: Transform3D in [frames[0], frames[frames.size() - 1]]:
		for s: float in [-1.0, 1.0]:
			T.fbox(kit, f, Vector3(s * mid_x, y0 - 0.1 + half_y, 0.0), Vector3(half_x, half_y, 0.12), col)


static func _water(kit: MeshKit, frames: Array[Transform3D], w: float, y: float) -> void:
	_strip(kit, frames, -w, w, y, ModelStyle.gloss(Palette.shade(Palette.color("water_shallow"), 0.8)))
