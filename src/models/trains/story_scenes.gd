# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The story ride's scenes inside its show building. Each scene stands on a
## straight, level piece of the player's track, inside the building's walls
## and clear of the car, with its own colored lamp (shaders/story_scene.gdshader)
## and one thing that moves. Shown only while riding (track_view.gd).
##
## Scene space: x to the right of travel, y up, the car moving toward -z,
## the floor at y 0, the middle of the piece at the origin. The building is
## 2 m from the middle to each inside wall and 3.2 m to the ceiling. The car
## and its riders keep within 0.85 m of the middle and below 2.3 m.

## Scene names in the order a car meets them. The last one is the finale.
const ORDER: Array[String] = ["dragon", "moon", "tea", "boat", "lanterns"]
## Built so far. A scene not in here is left out.
const READY: Array[String] = ["dragon", "moon", "tea", "boat", "lanterns"]
## How much straight, level track a scene needs, in meters.
const NEED: float = 3.6
## The space a scene may use: from CLEAR_X out to WALL_X each side, and over
## the car from CLEAR_Y up to ROOF_Y.
const CLEAR_X: float = 0.95
const WALL_X: float = 1.88
const CLEAR_Y: float = 2.35
## Where the moon of the moon scene hangs: the middle of its circle.
const MOON_AT: Vector3 = Vector3(-1.32, 2.0, -0.6)
const ROOF_Y: float = 3.18


## Where scenes go on a track: up to one per straight, level piece that is
## not a station or a lift, spread evenly when there are more pieces than
## scenes. lift is how far the drawn track sits over the simulation's rail
## (the look's "lift"). Each entry is [scene name, scene to world transform].
static func places(track: TrackRide, lift: float) -> Array[Array]:
	# The simulation picks the pieces (RideBonus.scene_pieces), so the rule
	# for where scenes go stands in one place and the ride's rating counts
	# the same scenes that are drawn.
	var pieces: PackedInt32Array = RideBonus.scene_pieces(track)
	var names: Array[String] = pick(pieces.size())
	var out: Array[Array] = []
	for k: int in mini(names.size(), pieces.size()):
		if names[k] == "":
			continue
		var i: int = pieces[k]
		var seg: TrackSegment = track.segments[i]
		var start: float = track.segment_start(i)
		var a: Vector3 = track.frame_at_distance(start).origin
		var b: Vector3 = track.frame_at_distance(start + seg.length).origin
		var mid: Vector3 = track.frame_at_distance(start + seg.length * 0.5).origin
		var fwd: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
		if fwd.length() < 0.01:
			continue
		fwd = fwd.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP)
		out.append([names[k], Transform3D(Basis(right, Vector3.UP, -fwd), mid + Vector3.UP * lift)])
	return out


## True for a piece a scene can stand on: straight, level, long enough, not
## a station or a lift. The building leaves its own dressing off these
## pieces (ride_tracks.gd), so nothing of it stands in a scene.
static func fits(seg: TrackSegment) -> bool:
	if seg.flags & (TrackSegment.FLAG_STATION | TrackSegment.FLAG_LIFT):
		return false
	if seg.dir_in != seg.dir_out or seg.slope_in != 0 or seg.slope_out != 0 or seg.z_in != seg.z_out:
		return false
	return seg.bank_in == 0 and seg.bank_out == 0 and seg.length >= NEED


## Which scenes fill a number of places, in track order: the first ones,
## with the finale always last. Scenes not built yet come out as "".
static func pick(count: int) -> Array[String]:
	var out: Array[String] = []
	var n: int = mini(count, ORDER.size())
	for k: int in n:
		var name: String = ORDER[k] if k < n - 1 else ORDER[ORDER.size() - 1]
		out.append(name if READY.has(name) else "")
	return out


## A scene's meshes in scene space: "still" (a MeshKit), "movers" (each
## {"kit": MeshKit, "at": Transform3D pivot, "kind": String}) and its lamp
## ("lamp": Vector4 position and reach, "lamp_col": Color with strength in a).
static func build(name: String) -> Dictionary:
	var still: MeshKit = MeshKit.new()
	var out: Dictionary = {"still": still, "movers": [], "lamp": Vector4.ZERO, "lamp_col": Color(0, 0, 0, 0)}
	match name:
		"dragon":
			_dragon(still, out)
		"moon":
			_moon(still, out)
		"tea":
			_tea(still, out)
		"boat":
			_boat(still, out)
		"lanterns":
			_lanterns(still, out)
	return out


## How a mover moves at game time t seconds, around its pivot. amount is 1,
## or less with reduced motion.
static func motion(kind: String, t: float, amount: float) -> Transform3D:
	match kind:
		"breathe":
			# Slow sleeping breaths, one every four seconds.
			var s: float = sin(t * TAU / 4.0) * amount
			return Transform3D(Basis.from_scale(Vector3(1.0 + 0.035 * s, 1.0 + 0.08 * s, 1.0 + 0.02 * s)), Vector3.ZERO)
		"swing":
			# The moon turns a little on its string and swings along the
			# track (about x), so it never comes toward the car or the wall.
			return Transform3D(Basis(Vector3.UP, sin(t * TAU / 6.0) * 0.35 * amount) * Basis(Vector3.RIGHT, sin(t * TAU / 4.0) * 0.1 * amount), Vector3.ZERO)
		"pour":
			# The teapot tips forward to pour, holds, and sets back down.
			var k: float = smoothstep(0.0, 1.0, clampf(sin(t * TAU / 4.5) * 1.6, 0.0, 1.0)) * amount
			return Transform3D(Basis(Vector3.BACK, -0.75 * k), Vector3.ZERO)
		"rock":
			# The boat rolls and pitches on the waves and bobs up and down.
			var b: Basis = Basis(Vector3.BACK, sin(t * 1.3) * 0.13 * amount) * Basis(Vector3.RIGHT, sin(t * 0.9 + 1.0) * 0.06 * amount)
			return Transform3D(b, Vector3(0.0, sin(t * 1.7) * 0.045 * amount, 0.0))
		"sway":
			# The lanterns sway in a slow circle under the ceiling.
			var r: float = 0.09 * amount
			return Transform3D(Basis(Vector3.BACK, sin(t * 0.8) * r) * Basis(Vector3.RIGHT, cos(t * 0.8) * r), Vector3.ZERO)
	return Transform3D.IDENTITY


static func _c(hex: String, finish: float = ModelStyle.FINISH_MATTE) -> Color:
	return Color(Color.html(hex).srgb_to_linear(), finish)


## A flat shape seen from both sides.
static func _plate(kit: MeshKit, pts: PackedVector3Array, col: Color) -> void:
	var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	for i: int in range(1, pts.size() - 1):
		kit.tri_flat(pts[0], pts[i], pts[i + 1], col, n)
		kit.tri_flat(pts[0], pts[i + 1], pts[i], col, -n)


## A flat backdrop on an inside wall (side 1 right, -1 left), facing the
## middle. outline is (z, y) points around the shape.
static func _backdrop(kit: MeshKit, side: float, x: float, outline: PackedVector2Array, col: Color) -> void:
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	var n: Vector3 = Vector3(-side, 0.0, 0.0)
	for i: int in range(0, tris.size(), 3):
		var a: Vector3 = Vector3(side * x, outline[tris[i]].y, outline[tris[i]].x)
		var b: Vector3 = Vector3(side * x, outline[tris[i + 1]].y, outline[tris[i + 1]].x)
		var c: Vector3 = Vector3(side * x, outline[tris[i + 2]].y, outline[tris[i + 2]].x)
		kit.tri_flat(a, b, c, col, n)


## A repeatable number in 0 to 1 for a scene's scatter.
static func _rand(i: int, salt: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.547, 1.0)


## A tiny flat diamond lying on a surface, facing up, for glitter.
static func _diamond(kit: MeshKit, at: Vector3, r: float, col: Color) -> void:
	kit.quad_flat(at + Vector3(-r, 0.0, 0.0), at + Vector3(0.0, 0.0, r), at + Vector3(r, 0.0, 0.0), at + Vector3(0.0, 0.0, -r), col, Vector3.UP)


## Rolling hills as a backdrop outline in (z, y): bumps along the top over
## the length of the scene, the ground under them.
static func _hills(base: float, amp: float, phase: float, steps: int = 14) -> PackedVector2Array:
	var h: float = NEED * 0.5
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0)])
	for i: int in steps + 1:
		var z: float = h - NEED * float(i) / float(steps)
		pts.append(Vector2(z, base + amp * (0.6 * sin(z * 1.9 + phase) + 0.4 * sin(z * 3.7 + phase * 2.0))))
	return pts


## A flat five point star facing toward +normal, both sides drawn.
static func _star(kit: MeshKit, at: Vector3, r: float, col: Color, right: Vector3, up: Vector3) -> void:
	var ring: PackedVector2Array = MeshKit.star_outline(r, r * 0.45, 5)
	var n: Vector3 = right.cross(up).normalized()
	for i: int in ring.size():
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % ring.size()]
		var a: Vector3 = at + right * p.x + up * p.y
		var b: Vector3 = at + right * q.x + up * q.y
		kit.tri_flat(at, a, b, col, n)
		kit.tri_flat(at, b, a, col, -n)


## Something hanging from the ceiling on a thin string down to y.
static func _string(kit: MeshKit, x: float, z: float, y: float, col: Color) -> void:
	kit.cylinder(Vector3(x, ROOF_Y, z), Vector3(x, y, z), 0.006, 0.006, 3, col, false, false)


## A crescent outline in the xy plane: the circle of radius r at the origin
## with the circle of radius r2 at c2 cut out of it. The two circles must
## cross. The horns point toward c2.
static func _crescent(r: float, r2: float, c2: Vector2, steps: int) -> PackedVector2Array:
	var d: float = c2.length()
	var u: Vector2 = c2 / d
	var n: Vector2 = Vector2(-u.y, u.x)
	var a: float = (d * d + r * r - r2 * r2) / (2.0 * d)
	var h: float = sqrt(maxf(r * r - a * a, 0.0))
	var p1: Vector2 = u * a + n * h
	var p2: Vector2 = u * a - n * h
	var out: PackedVector2Array = PackedVector2Array()
	# Outer arc from p1 the long way round to p2.
	var s0: float = p1.angle()
	var s1: float = p2.angle()
	if s1 <= s0:
		s1 += TAU
	for i: int in steps + 1:
		var t: float = lerpf(s0, s1, float(i) / float(steps))
		out.append(Vector2(cos(t), sin(t)) * r)
	# Inner arc back from p2 to p1, on the side that faces the outer arc.
	var e0: float = (p2 - c2).angle()
	var e1: float = (p1 - c2).angle()
	if e1 >= e0:
		e1 -= TAU
	for i: int in range(1, steps):
		var t: float = lerpf(e0, e1, float(i) / float(steps))
		out.append(c2 + Vector2(cos(t), sin(t)) * r2)
	return out


## Floor and ceiling over the whole scene, so its lamp lights a room and not
## only the props.
static func _room(kit: MeshKit, floor_col: Color, ceil_col: Color) -> void:
	var h: float = NEED * 0.5
	kit.quad_flat(Vector3(-WALL_X, 0.01, h), Vector3(WALL_X, 0.01, h), Vector3(WALL_X, 0.01, -h), Vector3(-WALL_X, 0.01, -h), floor_col, Vector3.UP)
	kit.quad_flat(Vector3(-WALL_X, ROOF_Y, -h), Vector3(WALL_X, ROOF_Y, -h), Vector3(WALL_X, ROOF_Y, h), Vector3(-WALL_X, ROOF_Y, h), ceil_col, Vector3.DOWN)


# The sleeping dragon ------------------------------------------------------------

## A round, mossy dragon asleep on its heap of gold in a cave, lit amber by
## the glow of the gold. Its body rises and falls with each breath.
static func _dragon(kit: MeshKit, out: Dictionary) -> void:
	var rock: Color = _c("#8C6FA8")
	var rock_dark: Color = _c("#5E4878")
	var gold: Color = _c("#F2B134", ModelStyle.FINISH_METAL)
	var coin: Color = _c("#FFD02E", ModelStyle.FINISH_GLOSS)
	var scale_col: Color = _c("#3FAE8C", ModelStyle.FINISH_GLOSS)
	var scale_dark: Color = _c("#2A7F6A", ModelStyle.FINISH_GLOSS)
	var belly: Color = _c("#F3E3B0")
	var horn: Color = _c("#FFF6E5", ModelStyle.FINISH_GLOSS)
	var lid: Color = _c("#163B33")
	_room(kit, rock_dark, rock_dark)
	var h: float = NEED * 0.5
	# Cave walls: jagged rock flats on both sides, a lighter layer in front.
	for side: float in [-1.0, 1.0]:
		_backdrop(kit, side, WALL_X, PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0), Vector2(h, ROOF_Y), Vector2(-h, ROOF_Y)]), rock_dark)
		var jag: PackedVector2Array = PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0), Vector2(h, 1.1), Vector2(1.2, 1.6), Vector2(0.7, 1.25), Vector2(0.1, 1.9), Vector2(-0.5, 1.4), Vector2(-1.0, 2.1), Vector2(-h, 1.5)])
		if side > 0.0:
			for i: int in jag.size():
				jag[i] = Vector2(-jag[i].x, jag[i].y)
			jag.reverse()
		_backdrop(kit, side, WALL_X - 0.04, jag, rock)
	# Stalactites over the car, short enough to stay clear of raised hands.
	var drips: Array[Vector4] = [Vector4(-1.5, 1.4, 0.18, 0.75), Vector4(-0.9, 0.6, 0.12, 0.5), Vector4(-0.2, 1.5, 0.15, 0.6), Vector4(0.5, 0.9, 0.11, 0.45),
		Vector4(1.3, 1.3, 0.16, 0.7), Vector4(-1.3, -0.4, 0.14, 0.62), Vector4(0.1, -0.2, 0.13, 0.55), Vector4(0.9, -0.9, 0.17, 0.72),
		Vector4(-0.6, -1.3, 0.12, 0.5), Vector4(1.6, -1.5, 0.15, 0.65), Vector4(-1.7, 0.2, 0.1, 0.4), Vector4(0.6, 1.7, 0.1, 0.42)]
	for d: Vector4 in drips:
		var top: Vector3 = Vector3(d.x, ROOF_Y, d.y)
		var tip: float = maxf(ROOF_Y - d.w, CLEAR_Y + 0.1)
		kit.cylinder(top, Vector3(d.x, tip, d.y), d.z, 0.0, 5, rock, false, false)
	# Rocks on the floor of the left side, and a few glowing crystals.
	kit.sphere(Vector3(-1.45, 0.0, 0.9), 0.32, rock, 6, 3, false, Vector3(1.0, 0.8, 1.3))
	kit.sphere(Vector3(-1.55, 0.0, -0.6), 0.38, rock, 6, 3, false, Vector3(0.9, 1.1, 1.0))
	kit.sphere(Vector3(-1.25, 0.0, -1.4), 0.22, rock_dark, 5, 3, false)
	var crystal: Color = _c("#B98CFF", ModelStyle.FINISH_GLOW)
	for c: Vector4 in [Vector4(-1.6, 0.45, -0.75, 0.42), Vector4(-1.45, 0.3, -0.45, 0.3), Vector4(-1.72, 0.25, -0.95, 0.26)]:
		var foot: Vector3 = Vector3(c.x, c.y - 0.2, c.z)
		kit.cylinder(foot, foot + Vector3(0.05, c.w, 0.03), 0.07, 0.0, 4, crystal, false, false)
	# The heap of gold along the right wall, with coins on it.
	kit.sphere(Vector3(1.42, -0.12, 0.0), 0.5, gold, 10, 4, true, Vector3(0.9, 0.55, 3.3))
	var coins: Array[Vector3] = [Vector3(1.1, 0.12, 1.3), Vector3(1.05, 0.1, -1.2), Vector3(1.2, 0.18, 0.55), Vector3(1.02, 0.06, -0.3), Vector3(1.15, 0.12, -1.55), Vector3(1.3, 0.2, 1.55)]
	for p: Vector3 in coins:
		kit.cylinder(p, p + Vector3(0.0, 0.025, 0.0), 0.08, 0.08, 6, coin, true, false)
	# A chest spilling gold at the back.
	var chest: Transform3D = Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.45, 0.25, -1.35))
	kit.box(chest, Vector3(0.28, 0.2, 0.2), _c("#8A4A30"), 0.03)
	kit.box(chest.translated_local(Vector3(0.0, 0.24, -0.06)), Vector3(0.29, 0.05, 0.17), _c("#B77A43"), 0.03)
	kit.sphere(chest * Vector3(0.0, 0.22, 0.05), 0.2, gold, 7, 3, true, Vector3(1.2, 0.5, 0.8))
	# Glitter: little bright flakes all over the heap.
	var flake: Color = _c("#FFF3B0", ModelStyle.FINISH_GLOW)
	for i: int in 22:
		var z: float = -1.5 + 3.0 * float(i) / 21.0
		var x: float = 1.06 + 0.7 * _rand(i, 1)
		var top: float = maxf(0.03, -0.12 + 0.275 * sqrt(maxf(0.0, 1.0 - pow((x - 1.42) / 0.45, 2.0) - pow(z / 1.65, 2.0))))
		_diamond(kit, Vector3(x, top + 0.01, z), 0.025 + 0.015 * _rand(i, 2), flake)
	# Glowing gems in the heap.
	var gem_cols: Array[String] = ["#FF5F8F", "#5FE0FF", "#7DFF9A"]
	for i: int in 3:
		var g: Vector3 = Vector3(1.08 + 0.05 * float(i), 0.15, -0.9 + 0.95 * float(i))
		kit.sphere(g, 0.06, _c(gem_cols[i], ModelStyle.FINISH_GLOW), 4, 2, false)
	# The head resting on its front paws, toward the coming car: closed
	# eyes, round nostrils and two little horns.
	kit.sphere(Vector3(1.2, 0.12, 1.15), 0.13, scale_col, 6, 3, true, Vector3(1.0, 0.7, 1.3))
	kit.sphere(Vector3(1.55, 0.12, 1.15), 0.13, scale_col, 6, 3, true, Vector3(1.0, 0.7, 1.3))
	var head: Vector3 = Vector3(1.36, 0.36, 1.08)
	kit.sphere(head, 0.27, scale_col, 9, 5, true, Vector3(1.0, 0.82, 1.15))
	kit.sphere(head + Vector3(-0.03, -0.07, 0.27), 0.18, scale_col, 8, 4, true, Vector3(1.05, 0.75, 1.0))
	kit.sphere(head + Vector3(-0.03, -0.12, 0.25), 0.15, belly, 7, 3, true, Vector3(1.0, 0.5, 1.0))
	for sx: float in [-1.0, 1.0]:
		var eye: Vector3 = head + Vector3(sx * 0.12, 0.08, 0.26)
		kit.box(Transform3D(Basis(Vector3.BACK, sx * 0.25), eye), Vector3(0.06, 0.012, 0.02), lid, 0.0)
		kit.sphere(head + Vector3(sx * 0.06 - 0.03, -0.04, 0.44), 0.025, lid, 4, 2, false)
		var root: Vector3 = head + Vector3(sx * 0.12, 0.17, -0.08)
		kit.cylinder(root, root + Vector3(sx * 0.05, 0.16, -0.17), 0.05, 0.0, 5, horn, false, true)
	# The tail curls up the wall at the back, ending in a spade.
	var tail: Array[Vector3] = [Vector3(1.45, 0.35, -0.85), Vector3(1.55, 0.42, -1.1), Vector3(1.66, 0.6, -1.3), Vector3(1.72, 0.85, -1.4), Vector3(1.72, 1.1, -1.38), Vector3(1.68, 1.3, -1.25)]
	for i: int in tail.size():
		kit.sphere(tail[i], lerpf(0.19, 0.07, float(i) / float(tail.size() - 1)), scale_col, 7, 4, true)
	var tip: Vector3 = tail[tail.size() - 1]
	_plate(kit, PackedVector3Array([tip + Vector3(0.0, 0.05, 0.0), tip + Vector3(-0.02, 0.2, 0.15), tip + Vector3(0.0, 0.32, 0.0), tip + Vector3(0.02, 0.2, -0.15)]), scale_dark)
	# The body, which breathes: a round middle with a pale belly, a ridge of
	# spines and a folded wing.
	var body: MeshKit = MeshKit.new()
	body.sphere(Vector3(0.0, 0.36, 0.0), 0.42, scale_col, 12, 6, true, Vector3(0.95, 0.85, 1.75))
	body.sphere(Vector3(-0.2, 0.3, 0.05), 0.33, belly, 10, 5, true, Vector3(0.6, 0.8, 1.6))
	for k: int in 5:
		var z: float = 0.55 - 0.27 * float(k)
		var y: float = 0.36 + 0.36 * sqrt(maxf(0.0, 1.0 - pow(z / 0.73, 2.0)))
		_plate(body, PackedVector3Array([Vector3(0.0, y - 0.03, z + 0.1), Vector3(0.0, y + 0.16 - 0.02 * float(k), z), Vector3(0.0, y - 0.03, z - 0.1)]), scale_dark)
	_plate(body, PackedVector3Array([Vector3(0.12, 0.62, 0.35), Vector3(0.36, 0.88, -0.05), Vector3(0.38, 0.72, -0.5), Vector3(0.2, 0.55, -0.45)]), scale_dark)
	out["movers"].append({"kit": body, "at": Transform3D(Basis.IDENTITY, Vector3(1.42, 0.0, -0.05)), "kind": "breathe"})
	out["lamp"] = Vector4(0.3, 2.0, 0.3, 5.2)
	out["lamp_col"] = Color(1.0, 0.62, 0.24, 3.0)


# The moon over paper hills -------------------------------------------------------

## A night of cut paper: layers of hills on both walls, paper stars on
## strings, a little house with a lit window, and a crescent moon on a
## string over the car that swings slowly. Cool silver blue light.
static func _moon(kit: MeshKit, out: Dictionary) -> void:
	var string_col: Color = _c("#DDE6FF")
	_room(kit, _c("#1F3470"), _c("#16255A"))
	var h: float = NEED * 0.5
	var layers: Array[String] = ["#3E63B8", "#2F86A8", "#33A07C"]
	for side: float in [-1.0, 1.0]:
		_backdrop(kit, side, WALL_X, PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0), Vector2(h, ROOF_Y), Vector2(-h, ROOF_Y)]), _c("#243F86"))
		for k: int in layers.size():
			var pts: PackedVector2Array = _hills(0.55 + 0.42 * float(2 - k), 0.22, float(k) * 1.7 + (0.9 if side > 0.0 else 0.0))
			_backdrop(kit, side, WALL_X - 0.08 - 0.12 * float(k), pts, _c(layers[k]))
		# Little paper trees on the nearest hills.
		for i: int in 3:
			var z: float = -1.2 + 1.2 * float(i) + (0.3 if side > 0.0 else 0.0)
			var x: float = side * (WALL_X - 0.45)
			var foot: float = 0.25
			kit.cylinder(Vector3(x, 0.0, z), Vector3(x, foot + 0.35, z), 0.03, 0.03, 4, _c("#6B4A3A"), false, false)
			_plate(kit, PackedVector3Array([Vector3(x, foot + 0.2, z - 0.2), Vector3(x, foot + 0.2, z + 0.2), Vector3(x, foot + 0.85, z)]), _c("#1F7A5C"))
	# A paper house on the right with a glowing window.
	var house: Vector3 = Vector3(1.45, 0.0, -0.9)
	kit.box(Transform3D(Basis.IDENTITY, house + Vector3(0.0, 0.32, 0.0)), Vector3(0.28, 0.32, 0.3), _c("#F3E3B0"), 0.0)
	_plate(kit, PackedVector3Array([house + Vector3(-0.34, 0.64, 0.34), house + Vector3(0.0, 0.98, 0.34), house + Vector3(0.34, 0.64, 0.34)]), _c("#C0435A"))
	_plate(kit, PackedVector3Array([house + Vector3(-0.34, 0.64, -0.34), house + Vector3(0.0, 0.98, -0.34), house + Vector3(0.34, 0.64, -0.34)]), _c("#C0435A"))
	kit.quad_flat(house + Vector3(-0.34, 0.64, 0.34), house + Vector3(0.0, 0.98, 0.34), house + Vector3(0.0, 0.98, -0.34), house + Vector3(-0.34, 0.64, -0.34), _c("#A8324A"), Vector3(-1, 1, 0))
	kit.quad_flat(house + Vector3(-0.285, 0.26, 0.1), house + Vector3(-0.285, 0.26, -0.1), house + Vector3(-0.285, 0.46, -0.1), house + Vector3(-0.285, 0.46, 0.1), _c("#FFD86B", ModelStyle.FINISH_GLOW), Vector3.LEFT)
	# Paper stars on strings over the car.
	var star_col: Color = _c("#FFF1B0", ModelStyle.FINISH_GLOW)
	for i: int in 9:
		var x: float = -1.6 + 3.2 * _rand(i, 7)
		var z: float = -1.6 + 3.2 * float(i) / 8.0
		var y: float = 2.55 + 0.45 * _rand(i, 9)
		if x < -0.8 and absf(z - MOON_AT.z) < 0.8:
			continue
		_string(kit, x, z, y + 0.1, string_col)
		_star(kit, Vector3(x, y, z), 0.1, star_col, Vector3.RIGHT, Vector3.UP)
	# The moon: a big crescent with a sleepy face, hung low by the left wall
	# so the car sees all of it. It turns a little on its string and swings
	# along the track, never toward the car.
	var moon: MeshKit = MeshKit.new()
	var drop: float = ROOF_Y - MOON_AT.y
	moon.cylinder(Vector3.ZERO, Vector3(0.0, -drop + 0.52, 0.0), 0.007, 0.007, 3, string_col, false, false)
	var mid: Vector3 = Vector3(0.0, -drop, 0.0)
	var front: float = 0.04
	moon.plate(Transform3D(Basis.IDENTITY, mid), _crescent(0.55, 0.46, Vector2(0.28, 0.04), 16), 0.07, _c("#FFF3C4", ModelStyle.FINISH_GLOW))
	var face: Color = _c("#3A3F7A")
	moon.plate(Transform3D(Basis.IDENTITY, mid + Vector3(-0.3, 0.12, front)), _crescent(0.07, 0.062, Vector2(0.0, 0.025), 6), 0.01, face)
	moon.plate(Transform3D(Basis.IDENTITY, mid + Vector3(-0.235, -0.15, front)), _crescent(0.06, 0.054, Vector2(0.0, 0.022), 6), 0.01, face)
	var cheek: PackedVector2Array = PackedVector2Array()
	for i: int in 10:
		var a: float = TAU * float(i) / 10.0
		cheek.append(Vector2(cos(a), sin(a)) * 0.05)
	moon.plate(Transform3D(Basis.IDENTITY, mid + Vector3(-0.37, -0.04, front)), cheek, 0.01, _c("#FF9EB8"))
	out["movers"].append({"kit": moon, "at": Transform3D(Basis.IDENTITY, Vector3(MOON_AT.x, ROOF_Y, MOON_AT.z)), "kind": "swing"})
	out["lamp"] = Vector4(0.0, 2.2, 0.6, 5.0)
	out["lamp_col"] = Color(0.62, 0.78, 1.0, 2.7)


# The hedgehogs' tea party ---------------------------------------------------------

## Three hedgehogs at a low table on the left, with cups, a cake and a
## teapot that tips to pour; a tall cake with candles on the right; pink
## striped wallpaper and bunting. Warm rose light.
static func _tea(kit: MeshKit, out: Dictionary) -> void:
	_room(kit, _c("#6A2A4C"), _c("#4A1E3A"))
	var h: float = NEED * 0.5
	for side: float in [-1.0, 1.0]:
		_backdrop(kit, side, WALL_X, PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0), Vector2(h, ROOF_Y), Vector2(-h, ROOF_Y)]), _c("#D0608C"))
		for i: int in 9:
			var z: float = -h + 0.2 + 0.4 * float(i)
			_backdrop(kit, side, WALL_X - 0.01, PackedVector2Array([Vector2(z - 0.07, 0.0), Vector2(z + 0.07, 0.0), Vector2(z + 0.07, ROOF_Y), Vector2(z - 0.07, ROOF_Y)]), _c("#F08AB0"))
		_backdrop(kit, side, WALL_X - 0.02, PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0), Vector2(h, 0.5), Vector2(-h, 0.5)]), _c("#8C3A62"))
	# Bunting across the ceiling.
	var flags: PackedColorArray = PackedColorArray([_c("#FFD02E"), _c("#4EDBA6"), _c("#FFFFFF"), _c("#38B6FF")])
	for z: float in [-1.1, 0.4, 1.5]:
		kit.bunting(Vector3(-WALL_X, 3.1, z), Vector3(WALL_X, 3.1, z + 0.2), 0.18, 7, flags, 0.24)
	# The low table on the left, with a cloth.
	var table: Vector3 = Vector3(-1.26, 0.0, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, table + Vector3(0.0, 0.5, 0.0)), Vector3(0.24, 0.03, 1.15), _c("#FFF6E5"), 0.01)
	kit.box(Transform3D(Basis.IDENTITY, table + Vector3(0.0, 0.42, 0.0)), Vector3(0.25, 0.08, 1.16), _c("#F08AB0"), 0.0)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			kit.cylinder(table + Vector3(sx * 0.19, 0.0, sz * 1.05), table + Vector3(sx * 0.19, 0.42, sz * 1.05), 0.03, 0.03, 4, _c("#B77A43"), false, false)
	# Cups and saucers, and a little cake.
	var cup_cols: Array[String] = ["#38B6FF", "#FFD02E", "#4EDBA6"]
	for i: int in 3:
		var at: Vector3 = table + Vector3(0.06, 0.53, -0.75 + 0.6 * float(i))
		kit.cylinder(at, at + Vector3(0.0, 0.012, 0.0), 0.08, 0.08, 7, _c("#FFFFFF", ModelStyle.FINISH_GLOSS), true, false)
		kit.cylinder(at + Vector3(0.0, 0.012, 0.0), at + Vector3(0.0, 0.08, 0.0), 0.04, 0.05, 7, _c(cup_cols[i], ModelStyle.FINISH_GLOSS), true, false)
	var cake: Vector3 = table + Vector3(0.02, 0.53, 0.95)
	kit.cylinder(cake, cake + Vector3(0.0, 0.1, 0.0), 0.12, 0.12, 8, _c("#FFE0EC"), true, false)
	kit.sphere(cake + Vector3(0.0, 0.13, 0.0), 0.03, _c("#F0353F", ModelStyle.FINISH_GLOSS), 5, 3)
	# Three hedgehogs behind the table, facing the car.
	var hog_cols: Array[String] = ["#7A5234", "#946642", "#6A4630"]
	for i: int in 3:
		_hedgehog(kit, Vector3(-1.62, 0.0, -0.75 + 0.75 * float(i)), _c(hog_cols[i]), i)
	# A tall cake on the right with glowing candles.
	var tall: Vector3 = Vector3(1.45, 0.0, -0.6)
	kit.cylinder(tall, tall + Vector3(0.0, 0.5, 0.0), 0.05, 0.05, 5, _c("#FFFFFF"), false, false)
	kit.cylinder(tall + Vector3(0.0, 0.5, 0.0), tall + Vector3(0.0, 0.53, 0.0), 0.38, 0.38, 9, _c("#FFFFFF", ModelStyle.FINISH_GLOSS), true, false)
	var tiers: Array[Vector2] = [Vector2(0.34, 0.25), Vector2(0.26, 0.22), Vector2(0.18, 0.2)]
	var y: float = 0.53
	var tier_cols: Array[String] = ["#FF8FC4", "#FFF6E5", "#FF8FC4"]
	for k: int in tiers.size():
		kit.cylinder(tall + Vector3(0.0, y, 0.0), tall + Vector3(0.0, y + tiers[k].y, 0.0), tiers[k].x, tiers[k].x, 10, _c(tier_cols[k]), true, true)
		y += tiers[k].y
	for k: int in 3:
		var c: Vector3 = tall + Vector3(-0.08 + 0.08 * float(k), y, 0.0)
		kit.cylinder(c, c + Vector3(0.0, 0.12, 0.0), 0.015, 0.015, 4, _c("#FFFFFF"), false, false)
		kit.sphere(c + Vector3(0.0, 0.15, 0.0), 0.03, _c("#FFC24A", ModelStyle.FINISH_GLOW), 5, 3, true, Vector3(1.0, 1.5, 1.0))
	# A stack of cups and a plate of biscuits by the cake.
	for k: int in 4:
		var c2: Vector3 = Vector3(1.5, 0.0 + 0.09 * float(k), 0.7)
		kit.cylinder(c2, c2 + Vector3(0.0, 0.09, 0.0), 0.06, 0.08, 7, _c(cup_cols[k % 3], ModelStyle.FINISH_GLOSS), true, false)
	# The teapot by the middle hedgehog's cup, tipping to pour. It tips over
	# the front edge of its foot, under the spout, so it never sinks into
	# the table.
	var pot: MeshKit = MeshKit.new()
	var white: Color = _c("#FFFFFF", ModelStyle.FINISH_GLOSS)
	pot.cylinder(Vector3.ZERO, Vector3(0.0, 0.03, 0.0), 0.08, 0.08, 8, white, true, false)
	pot.sphere(Vector3(0.0, 0.12, 0.0), 0.12, white, 9, 5, true, Vector3(1.0, 0.85, 1.0))
	pot.cylinder(Vector3(0.0, 0.21, 0.0), Vector3(0.0, 0.25, 0.0), 0.06, 0.04, 7, white, true, false)
	pot.sphere(Vector3(0.0, 0.27, 0.0), 0.025, _c("#38B6FF", ModelStyle.FINISH_GLOSS), 5, 3)
	pot.cylinder(Vector3(0.1, 0.1, 0.0), Vector3(0.21, 0.2, 0.0), 0.03, 0.015, 5, white, false, false)
	pot.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.13, 0.13, 0.0)), 0.06, 0.015, white, 8, 4)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		pot.sphere(Vector3(cos(a) * 0.1, 0.12, sin(a) * 0.1), 0.02, _c("#38B6FF", ModelStyle.FINISH_GLOSS), 4, 2, false)
	pot.transform_from(0, Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(-0.1, 0.0, 0.0)))
	out["movers"].append({"kit": pot, "at": Transform3D(Basis.IDENTITY, Vector3(-1.27, 0.53, 0.15)), "kind": "pour"})
	out["lamp"] = Vector4(-0.3, 2.1, 0.2, 5.0)
	out["lamp_col"] = Color(1.0, 0.55, 0.72, 2.8)


## A sitting hedgehog facing +x: a spiky brown back, a pale face with a
## pointed snout, a dark nose and two little eyes.
static func _hedgehog(kit: MeshKit, at: Vector3, col: Color, i: int) -> void:
	var face: Color = _c("#F3DDB8")
	var dark: Color = _c("#2A1A14")
	var body: Vector3 = at + Vector3(0.0, 0.62, 0.0)
	kit.sphere(body, 0.2, col, 9, 5, true, Vector3(0.9, 1.15, 1.0))
	kit.sphere(body + Vector3(0.1, -0.02, 0.0), 0.15, face, 8, 4, true, Vector3(0.8, 1.0, 0.95))
	kit.cylinder(body + Vector3(0.18, 0.05, 0.0), body + Vector3(0.32, 0.03, 0.0), 0.075, 0.015, 6, face, false, true)
	kit.sphere(body + Vector3(0.33, 0.03, 0.0), 0.025, dark, 4, 3)
	for sz: float in [-1.0, 1.0]:
		kit.sphere(body + Vector3(0.2, 0.11, sz * 0.06), 0.02, dark, 4, 3)
		kit.sphere(body + Vector3(0.02, 0.2, sz * 0.12), 0.04, col, 4, 3)
	# Spikes over the back and top.
	for k: int in 14:
		var a: float = PI * (0.25 + 1.1 * float(k % 7) / 6.0)
		var b: float = (float(k / 7) - 0.5) * 0.9 + 0.1 * _rand(k + i * 20, 3)
		var dir: Vector3 = Vector3(cos(a) * 0.9, sin(a), sin(b)).normalized()
		if dir.x > 0.35:
			continue
		var root: Vector3 = body + dir * 0.17
		kit.cylinder(root, root + dir * 0.09, 0.035, 0.0, 4, col, false, false)
	# A stool under it.
	kit.cylinder(at, at + Vector3(0.0, 0.42, 0.0), 0.12, 0.13, 7, _c("#B77A43"), true, false)


# The boat on cloth waves -------------------------------------------------------

## A sea of cloth: rows of waves along both walls, a sailing boat on the
## right that rocks and bobs, a striped lighthouse with a glowing lamp on
## the left, clouds and paper gulls. Sea green light.
static func _boat(kit: MeshKit, out: Dictionary) -> void:
	_room(kit, _c("#0F4E6A"), _c("#1D5A8C"))
	var h: float = NEED * 0.5
	for side: float in [-1.0, 1.0]:
		_backdrop(kit, side, WALL_X, PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0), Vector2(h, ROOF_Y), Vector2(-h, ROOF_Y)]), _c("#3B8FD0"))
		# Clouds high on the wall.
		for c: Vector3 in [Vector3(-0.9, 2.5, 0.35), Vector3(0.8, 2.8, 0.28)]:
			var cz: float = c.x * side
			var pts: PackedVector2Array = PackedVector2Array()
			for i: int in 16:
				var a: float = TAU * float(i) / 16.0
				var r: float = c.z * (1.0 + 0.25 * sin(a * 3.0))
				pts.append(Vector2(cz + cos(a) * r * 1.8, c.y + maxf(sin(a), -0.3) * r))
			_backdrop(kit, side, WALL_X - 0.02, pts, _c("#F2F8FF"))
		# Rows of cloth waves, far ones dark, near ones light.
		var rows: Array[String] = ["#0E5E8A", "#147FA8", "#1FA3C4", "#4FD6E0"]
		for k: int in rows.size():
			var x: float = WALL_X - 0.05 - 0.27 * float(k)
			var pts2: PackedVector2Array = PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0)])
			for i: int in 19:
				var z: float = h - NEED * float(i) / 18.0
				pts2.append(Vector2(z, 0.32 + 0.06 * float(3 - k) + 0.1 * sin(z * 4.2 + float(k) * 1.3 + side)))
			_backdrop(kit, side, x, pts2, _c(rows[k]))
	# The lighthouse on the left.
	var lh: Vector3 = Vector3(-1.5, 0.0, -0.7)
	for k: int in 4:
		var y0: float = 0.4 * float(k)
		kit.cylinder(lh + Vector3(0.0, y0, 0.0), lh + Vector3(0.0, y0 + 0.4, 0.0), 0.24 - 0.025 * float(k), 0.215 - 0.025 * float(k), 8, _c("#F0353F" if k % 2 == 0 else "#FFFFFF"), false, true)
	kit.cylinder(lh + Vector3(0.0, 1.6, 0.0), lh + Vector3(0.0, 1.62, 0.0), 0.2, 0.2, 8, _c("#22305C"), true, false)
	kit.cylinder(lh + Vector3(0.0, 1.62, 0.0), lh + Vector3(0.0, 1.85, 0.0), 0.12, 0.12, 8, _c("#FFE9A8", ModelStyle.FINISH_GLOW), false, true)
	kit.cylinder(lh + Vector3(0.0, 1.85, 0.0), lh + Vector3(0.0, 2.05, 0.0), 0.17, 0.0, 8, _c("#F0353F"), true, true)
	# Paper gulls hanging from the ceiling.
	for i: int in 4:
		var g: Vector3 = Vector3(-1.2 + 0.8 * float(i), 2.55 + 0.3 * _rand(i, 4), -1.3 + 0.85 * float(i))
		_string(kit, g.x, g.z, g.y + 0.04, _c("#DDE6FF"))
		_plate(kit, PackedVector3Array([g, g + Vector3(-0.18, 0.08, -0.04), g + Vector3(-0.06, 0.01, 0.0)]), _c("#FFFFFF"))
		_plate(kit, PackedVector3Array([g, g + Vector3(0.06, 0.01, 0.0), g + Vector3(0.18, 0.08, -0.04)]), _c("#FFFFFF"))
	# The boat: a red hull, a mast, a white sail and a yellow flag.
	var boat: MeshKit = MeshKit.new()
	var turn: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	var outline: PackedVector2Array = PackedVector2Array()
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		outline.append(Vector2(cos(a) * 0.55, sin(a) * 0.17))
	boat.extrude(outline, -0.06, 0.12, _c("#E8463E", ModelStyle.FINISH_GLOSS), turn)
	boat.extrude(outline, 0.12, 0.13, _c("#FFFFFF", ModelStyle.FINISH_GLOSS), Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(0.92, 1.0, 0.85)), Vector3.ZERO))
	boat.cylinder(Vector3(0.0, 0.12, 0.05), Vector3(0.0, 1.05, 0.05), 0.02, 0.018, 5, _c("#B77A43"), false, false)
	_plate(boat, PackedVector3Array([Vector3(0.0, 0.25, 0.08), Vector3(0.0, 1.0, 0.08), Vector3(0.0, 0.25, 0.5)]), _c("#FFFFFF"))
	_plate(boat, PackedVector3Array([Vector3(0.0, 0.3, 0.02), Vector3(0.0, 0.85, 0.02), Vector3(0.0, 0.3, -0.38)]), _c("#FFE9A8"))
	_plate(boat, PackedVector3Array([Vector3(0.0, 1.05, 0.05), Vector3(0.0, 0.97, 0.05), Vector3(0.0, 1.01, -0.12)]), _c("#FFD02E"))
	out["movers"].append({"kit": boat, "at": Transform3D(Basis.IDENTITY, Vector3(1.42, 0.36, 0.35)), "kind": "rock"})
	out["lamp"] = Vector4(0.2, 2.2, 0.2, 5.0)
	out["lamp_col"] = Color(0.4, 0.95, 0.9, 2.6)


# The lantern finale ---------------------------------------------------------------

## The happy ending: a starry violet room full of glowing paper lanterns,
## strings of bulbs along both walls, gold bursts painted on the walls,
## lanterns on poles, and a cluster of lanterns over the car that sways.
## Gold light.
static func _lanterns(kit: MeshKit, out: Dictionary) -> void:
	_room(kit, _c("#2E1E52"), _c("#1E1440"))
	var h: float = NEED * 0.5
	var glow_cols: Array[String] = ["#FFC24A", "#FF6B8F", "#7DE0FF", "#A6FF8A", "#FF9A3C", "#D69CFF"]
	var gold: Color = _c("#FFD86B", ModelStyle.FINISH_GLOW)
	for side: float in [-1.0, 1.0]:
		_backdrop(kit, side, WALL_X, PackedVector2Array([Vector2(-h, 0.0), Vector2(h, 0.0), Vector2(h, ROOF_Y), Vector2(-h, ROOF_Y)]), _c("#3F2A7A"))
		# Gold bursts painted on the wall.
		for b: Vector3 in [Vector3(-0.9, 2.1, 0.45), Vector3(0.7, 1.6, 0.35), Vector3(1.3, 2.6, 0.25)]:
			var bz: float = b.x * side
			for k: int in 10:
				var a: float = TAU * float(k) / 10.0
				var tip: Vector2 = Vector2(bz + cos(a) * b.z, b.y + sin(a) * b.z)
				var l: Vector2 = Vector2(bz + cos(a + 0.12) * b.z * 0.25, b.y + sin(a + 0.12) * b.z * 0.25)
				var r: Vector2 = Vector2(bz + cos(a - 0.12) * b.z * 0.25, b.y + sin(a - 0.12) * b.z * 0.25)
				_backdrop(kit, side, WALL_X - 0.02, PackedVector2Array([Vector2(bz, b.y), r, tip, l]), _c(glow_cols[(k + int(b.x * 3.0)) % glow_cols.size()], ModelStyle.FINISH_GLOW))
		# A string of bulbs along the wall.
		var pts: PackedVector3Array = MeshKit.sag_points(Vector3(side * (WALL_X - 0.1), 2.25, -h), Vector3(side * (WALL_X - 0.1), 2.25, h), 0.25, 10)
		var bulb_cols: PackedColorArray = PackedColorArray()
		for c: String in glow_cols:
			bulb_cols.append(_c(c))
		kit.bulb_string(pts, 0.32, bulb_cols, 0.05)
		# Lanterns on poles.
		for z: float in [-1.3, 0.1, 1.4]:
			var foot: Vector3 = Vector3(side * 1.5, 0.0, z * side)
			kit.cylinder(foot, foot + Vector3(0.0, 1.5, 0.0), 0.03, 0.025, 5, _c("#22305C"), false, false)
			kit.sphere(foot + Vector3(0.0, 1.66, 0.0), 0.17, _c(glow_cols[int(z * 2.0 + 3.0 + side) % glow_cols.size()], ModelStyle.FINISH_GLOW), 8, 5, true, Vector3(1.0, 1.15, 1.0))
			kit.cylinder(foot + Vector3(0.0, 1.47, 0.0), foot + Vector3(0.0, 1.5, 0.0), 0.08, 0.08, 6, gold, true, false)
	# Gold stars on the ceiling.
	for i: int in 10:
		_star(kit, Vector3(-1.6 + 3.2 * _rand(i, 11), ROOF_Y - 0.01, -1.6 + 3.2 * float(i) / 9.0), 0.09, gold, Vector3.RIGHT, Vector3.BACK)
	# The swaying cluster over the car: lanterns at different heights on a
	# ring hung a little below the ceiling, so the sway never lifts a wire
	# through it.
	var cluster: MeshKit = MeshKit.new()
	cluster.torus(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.09, 0.0)), 0.75, 0.012, _c("#22305C"), 16, 3)
	cluster.cylinder(Vector3.ZERO, Vector3(0.0, -0.09, 0.0), 0.01, 0.01, 3, _c("#22305C"), false, false)
	var wire: Color = _c("#22305C")
	var spots: Array[Vector3] = [Vector3(0.0, -0.55, 0.0), Vector3(-0.45, -0.38, 0.3), Vector3(0.45, -0.42, -0.25), Vector3(-0.3, -0.35, -0.55),
		Vector3(0.35, -0.33, 0.6), Vector3(0.75, -0.3, 0.2), Vector3(-0.75, -0.3, -0.1), Vector3(0.1, -0.3, -0.9), Vector3(-0.1, -0.32, 0.95)]
	for k: int in spots.size():
		var p: Vector3 = spots[k]
		cluster.cylinder(Vector3(p.x, -0.09, p.z), p + Vector3(0.0, 0.14, 0.0), 0.006, 0.006, 3, wire, false, false)
		cluster.sphere(p, 0.13, _c(glow_cols[k % glow_cols.size()], ModelStyle.FINISH_GLOW), 8, 5, true, Vector3(1.0, 1.2, 1.0))
		cluster.cylinder(p + Vector3(0.0, 0.14, 0.0), p + Vector3(0.0, 0.17, 0.0), 0.05, 0.05, 6, gold, true, false)
	out["movers"].append({"kit": cluster, "at": Transform3D(Basis.IDENTITY, Vector3(0.0, ROOF_Y, 0.0)), "kind": "sway"})
	out["lamp"] = Vector4(0.0, 2.1, 0.0, 5.2)
	out["lamp_col"] = Color(1.0, 0.8, 0.42, 3.0)
