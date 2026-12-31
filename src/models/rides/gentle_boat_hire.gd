# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Boat hire docks (ROSTER 6): rowing boats in red, royal blue and sun yellow,
## and swan pedal boats in pink, violet and mint, each with white and gold.
## A 2 by 1 wooden dock with a striped roof, bulbs and bunting, a ticket booth,
## life rings and a round sign. The water is on the local -Z side; the deck
## edge is at z = -2.25 and the ground is y = 0.
##
## Boats are parts, one hull per boat with "boat": its index, tied up in the
## berth as BoatHire.slot_local() places them. Rowing boats have two oars that
## sweep; swans have a curved neck that nods. The renderer moves each hull to
## the boat's place on the lake and drives oars and necks only while that boat
## moves. Hulls past the default fleet of 8 are scaled to nothing here, so the
## ghost shows the fleet a new ride gets. Seats: two per boat, boat by boat.

const BOATS: int = 16
const SHOWN: int = 8
const DECK_Y: float = 0.35
const EDGE_Z: float = -2.25


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var swan: bool = str(params.get("kind", "")) == "swan_boats"
	var a: String = "violet" if swan else "red"
	var b: String = "pink" if swan else "royal"
	var accent: String = "mint" if swan else "yellow"
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_deck(kit)
	_roof(kit, a, b, accent)
	_booth_and_trim(kit, a, b, accent, swan)
	var hull: MeshKit = MeshKit.new()
	if swan:
		_swan_hull(hull)
	else:
		_rowing_hull(hull, a, b)
	var hull_mesh: ArrayMesh = hull.build()
	var hull_tris: int = hull.tri_count()
	var extra: MeshKit = MeshKit.new()
	if swan:
		_swan_neck(extra)
	else:
		_oar(extra)
	var extra_mesh: ArrayMesh = extra.build()
	var extra_tris: int = extra.tri_count()
	for i: int in BOATS:
		var slot: Vector2 = BoatHire.slot_local(i, BOATS if i >= SHOWN else SHOWN, 0)
		var pivot: Transform3D = Transform3D(Basis.IDENTITY, Vector3(slot.x, 0.0, -2.0 - slot.y))
		# Tied up with the bow toward the dock: front is -Z, the dock is +Z.
		pivot.basis = Basis(Vector3.UP, PI)
		if i >= SHOWN:
			pivot.basis = pivot.basis.scaled(Vector3(0.001, 0.001, 0.001))
		var phase: float = fposmod(0.37 * float(i), 1.0)
		var h: int = GentleUtil.add_shared_part(result, hull_mesh, hull_tris, pivot, -1, "bob", Vector3.UP, 0.35, 0.04, phase)
		result.parts[h]["boat"] = i
		if swan:
			var neck: int = GentleUtil.add_shared_part(result, extra_mesh, extra_tris, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -0.78)), h, "swing", Vector3.RIGHT, 0.4, 0.12, phase)
			result.parts[neck]["boat"] = i
			for sx: float in [-0.26, 0.26]:
				ContentUtil.add_seat(result, h, Transform3D(Basis.IDENTITY, Vector3(sx, 0.2, 0.22)))
		else:
			for side: float in [-1.0, 1.0]:
				var lock: Transform3D = Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0.5 * side, 0.42, -0.05))
				# The left oar's frame is turned round, so it swings half a stroke
				# apart to mirror the right one.
				var oar: int = GentleUtil.add_shared_part(result, extra_mesh, extra_tris, lock, h, "swing", Vector3(0.3, 1.0, 0.0).normalized(), 0.45, 0.55, 0.0 if side > 0.0 else 0.5)
				result.parts[oar]["boat"] = i
			# The rower faces the stern; the passenger faces the rower.
			ContentUtil.add_seat(result, h, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.18, 0.1)))
			ContentUtil.add_seat(result, h, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, 0.78)))
	# A giant boat on the roof ridge, big enough to read from far away: a
	# swan whose neck nods, or a rowing boat whose oars sweep.
	var low: MeshKit = MeshKit.new()
	if swan:
		_swan_hull(low, 5, 4)
	else:
		_rowing_hull(low, a, b, 5, 4)
	var low_neck: MeshKit = MeshKit.new()
	if swan:
		_swan_neck(low_neck, 5, 5)
	var low_neck_mesh: ArrayMesh = low_neck.build()
	var low_neck_tris: int = low_neck.tri_count()
	var low_mesh: ArrayMesh = low.build()
	var low_tris: int = low.tri_count()
	var top: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3(0.0, DECK_Y + 3.95, -0.6))
	var giant: int = GentleUtil.add_shared_part(result, low_mesh, low_tris, top, -1, "bob", Vector3.UP, 0.3, 0.08, 0.0)
	if swan:
		GentleUtil.add_shared_part(result, low_neck_mesh, low_neck_tris, top * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -0.78)), -1, "swing", Vector3.RIGHT, 0.4, 0.14, 0.0)
	else:
		for side2: float in [-1.0, 1.0]:
			var lock2: Transform3D = Transform3D(Basis(Vector3.UP, 0.0 if side2 > 0.0 else PI), Vector3(0.5 * side2, 0.42, -0.05))
			GentleUtil.add_shared_part(result, extra_mesh, extra_tris, top * lock2, -1, "swing", Vector3(0.3, 1.0, 0.0).normalized(), 0.45, 0.55, 0.0 if side2 > 0.0 else 0.5)
	var _unused: int = giant
	result.lights = [Vector3(-3.6, 3.2, -1.9), Vector3(3.6, 3.2, -1.9), Vector3(0.0, 3.9, 0.0)]
	return ContentUtil.finish(result, kit)


# The dock: a plank deck on posts, the water side over the water.
static func _deck(kit: MeshKit) -> void:
	var wood: Color = GentleUtil.gl("wood")
	var dark: Color = GentleUtil.gl("wood_dark")
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y * 0.5, (EDGE_Z + 1.95) * 0.5)), Vector3(3.95, DECK_Y * 0.5, (1.95 - EDGE_Z) * 0.5), dark)
	var planks: int = 14
	for i: int in planks:
		var x: float = -3.9 + (7.8 / float(planks)) * (float(i) + 0.5)
		var col: Color = wood if i % 2 == 0 else GentleUtil.tone(wood, 0.12)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 0.02, (EDGE_Z + 1.95) * 0.5)), Vector3(7.8 / float(planks) * 0.46, 0.025, (1.95 - EDGE_Z) * 0.5 - 0.04), col)
	# White edge boards on the water side, and posts down into the lake.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y - 0.05, EDGE_Z - 0.03)), Vector3(4.0, 0.12, 0.05), GentleUtil.gl("white"))
	for k: int in 5:
		var x: float = -3.8 + 1.9 * float(k)
		kit.cylinder(Vector3(x, -2.0, EDGE_Z + 0.1), Vector3(x, DECK_Y + 0.25, EDGE_Z + 0.1), 0.13, 0.13, 7, dark, true, true)
		kit.cylinder(Vector3(x, DECK_Y + 0.25, EDGE_Z + 0.1), Vector3(x, DECK_Y + 0.32, EDGE_Z + 0.1), 0.15, 0.1, 7, GentleUtil.mt("gold"), true, true)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.05, EDGE_Z + 0.1)), 0.15, 0.03, 8, 3, GentleUtil.gl("white"))
	# Mooring cleats along the edge, one per pair of boats.
	for k: int in 4:
		var x: float = -3.0 + 2.0 * float(k)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 0.08, EDGE_Z + 0.25)), Vector3(0.16, 0.04, 0.05), GentleUtil.mt("gold"))
	# A step down on the land side so the deck meets the path.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.09, 1.98)), Vector3(3.9, 0.09, 0.08), GentleUtil.gl("warm"))


# Four posts and a striped roof with scallops, bulbs and bunting.
static func _roof(kit: MeshKit, a: String, b: String, accent: String) -> void:
	var post: Color = GentleUtil.gl("white")
	var gold: Color = GentleUtil.mt("gold")
	var corners: Array[Vector3] = [Vector3(-3.6, DECK_Y, -1.85), Vector3(3.6, DECK_Y, -1.85), Vector3(-3.6, DECK_Y, 1.55), Vector3(3.6, DECK_Y, 1.55)]
	for p: Vector3 in corners:
		kit.cylinder(p, p + Vector3.UP * 2.75, 0.1, 0.08, 8, post, true, true)
		kit.cylinder(p, p + Vector3.UP * 0.25, 0.16, 0.13, 8, gold, true, true)
		GentleUtil.bulb(kit, p + Vector3.UP * 2.85, 0.1, gold)
	# Two roof slopes meet at a ridge along the dock.
	var eave: float = DECK_Y + 2.8
	var ridge: float = DECK_Y + 3.55
	kit.awning(Transform3D(Basis.IDENTITY, Vector3(0.0, ridge, -0.15)), 7.9, 2.0, ridge - eave, 10, GentleUtil.gl(a), GentleUtil.gl("white"))
	kit.awning(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, ridge, -0.15)), 7.9, 2.0, ridge - eave, 10, GentleUtil.gl(b), GentleUtil.gl("white"))
	GentleUtil.rod(kit, Vector3(-4.0, ridge + 0.04, -0.15), Vector3(4.0, ridge + 0.04, -0.15), 0.07, gold, 6)
	for x: float in [-4.0, 4.0]:
		GentleUtil.bulb(kit, Vector3(x, ridge + 0.05, -0.15), 0.13, GentleUtil.gw(accent))
	# Gables: a triangle at each end in the accent color with a white star.
	for x: float in [-3.95, 3.95]:
		var n: Vector3 = Vector3(signf(x), 0.0, 0.0)
		kit.tri_flat(Vector3(x, eave, -2.15), Vector3(x, eave, 1.85), Vector3(x, ridge, -0.15), GentleUtil.gl(accent), n)
		kit.tri_flat(Vector3(x, eave, -2.15), Vector3(x, eave, 1.85), Vector3(x, ridge, -0.15), GentleUtil.gl(accent), -n)
		GentleUtil.star(kit, Vector3(x + signf(x) * 0.03, eave + 0.32, -0.15), n, 0.24, 0.04, GentleUtil.gl("white"))
	# Bulbs under both eaves, in turn.
	var glow: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("warm"), GentleUtil.gw(accent)]
	for z: float in [-2.12, 1.82]:
		for i: int in 11:
			var x: float = -3.75 + 0.75 * float(i)
			GentleUtil.bulb(kit, Vector3(x, eave - 0.08, z), 0.07, glow[i % glow.size()])
	GentleUtil.bunting(kit, Vector3(-3.6, DECK_Y + 2.6, -1.85), Vector3(3.6, DECK_Y + 2.6, -1.85), 10, 0.35, 0.28, [GentleUtil.c(a), GentleUtil.c("white"), GentleUtil.c(accent), GentleUtil.c(b)])


static func _booth_and_trim(kit: MeshKit, a: String, b: String, accent: String, swan: bool) -> void:
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-2.9, DECK_Y, 0.95)), GentleUtil.gl(accent), GentleUtil.gl(a), GentleUtil.gl(b), GentleUtil.gl("white"), GentleUtil.mt("gold"))
	# Life rings on the front posts.
	for x: float in [-3.6, 3.6]:
		GentleUtil.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, DECK_Y + 1.25, -1.98)), 0.28, 0.08, 12, 5, GentleUtil.gl("red"))
		for k: int in 4:
			var t: float = TAU * (float(k) + 0.5) / 4.0
			GentleUtil.bx(kit, Transform3D(Basis(Vector3.BACK, t), Vector3(x + cos(t) * 0.28, DECK_Y + 1.25 + sin(t) * 0.28, -1.98)), Vector3(0.05, 0.09, 0.09), GentleUtil.gl("white"))
	# (The giant boat on the ridge is the sign. See build().)
	var _unused_swan: bool = swan
	GentleUtil.flag_pole(kit, Vector3(3.6, DECK_Y + 2.8, 1.55), 1.3, Vector3(1.0, 0.0, 0.0), GentleUtil.c(a), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(-3.6, DECK_Y + 2.8, 1.55), 1.3, Vector3(-1.0, 0.0, 0.0), GentleUtil.c(b), GentleUtil.mt("gold"))


# A rowing boat hull, bow at -Z, 2.3 m long and 1 m wide, waterline at y = 0.
static func _rowing_hull(kit: MeshKit, a: String, b: String, rings: int = 9, segs: int = 6) -> void:
	var outer: Array[PackedVector3Array] = []
	for i: int in rings:
		var t: float = float(i) / float(rings - 1)
		var z: float = lerpf(-1.15, 1.15, t)
		var half: float = 0.5 * sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)) if t < 0.6 else lerpf(0.5, 0.36, (t - 0.6) / 0.4)
		half = maxf(half, 0.04)
		var top: float = 0.36 + 0.18 * pow(1.0 - t, 3.0) + 0.04 * t
		var keel: float = -0.14 + 0.3 * pow(maxf(0.0, 0.35 - t) / 0.35, 2.0)
		var ring: PackedVector3Array = PackedVector3Array()
		for k: int in segs + 1:
			var ang: float = PI * float(k) / float(segs)
			ring.append(Vector3(-cos(ang) * half, top - (top - keel) * pow(sin(ang), 0.6), z))
		outer.append(ring)
	_loft(kit, outer, GentleUtil.gl(a), GentleUtil.gl("white"), GentleUtil.gl("wood"), 0.05)
	# Gunwale rails, the transom, two benches and a bow eye.
	_gunwale(kit, outer, GentleUtil.gl(b))
	var stern: PackedVector3Array = outer[rings - 1]
	for k: int in segs:
		kit.tri_flat(Vector3(0.0, stern[0].y - 0.15, stern[0].z), stern[k], stern[k + 1], GentleUtil.gl(b), Vector3.BACK)
	for z: float in [0.1, 0.78]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, z)), Vector3(0.44, 0.035, 0.13), GentleUtil.gl("wood"))
	kit.sphere(Vector3(0.0, 0.5, -1.13), 0.07, GentleUtil.mt("gold"), 6, 4, true)


# An oar in its own frame: the shaft runs out along +X and dips to the water.
static func _oar(kit: MeshKit) -> void:
	GentleUtil.rod(kit, Vector3(-0.35, 0.05, 0.0), Vector3(1.5, -0.42, 0.0), 0.03, GentleUtil.gl("wood"), 5)
	GentleUtil.bx(kit, Transform3D(Basis(Vector3.BACK, -0.25), Vector3(1.55, -0.44, 0.0)), Vector3(0.22, 0.02, 0.09), GentleUtil.gl("yellow"))
	kit.sphere(Vector3(0.0, 0.0, 0.0), 0.045, GentleUtil.mt("gold"), 5, 3, true)


# A swan boat, bow at -Z: a deep white tub with raised wings and a tail.
static func _swan_hull(kit: MeshKit, rings: int = 9, segs: int = 6) -> void:
	var outer: Array[PackedVector3Array] = []
	for i: int in rings:
		var t: float = float(i) / float(rings - 1)
		var z: float = lerpf(-1.05, 1.1, t)
		var half: float = 0.55 * sqrt(maxf(0.0, sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0))))
		half = maxf(half, 0.08)
		var top: float = 0.5 + 0.08 * (1.0 - t) + 0.12 * pow(t, 4.0)
		var ring: PackedVector3Array = PackedVector3Array()
		for k: int in segs + 1:
			var ang: float = PI * float(k) / float(segs)
			ring.append(Vector3(-cos(ang) * half, top - (top + 0.12) * pow(sin(ang), 0.5), z))
		outer.append(ring)
	_loft(kit, outer, GentleUtil.gl("white"), GentleUtil.gl("white"), GentleUtil.gl("pink"), 0.06)
	_gunwale(kit, outer, GentleUtil.mt("gold"))
	# Wings: soft white shapes on both sides, tipped in pink.
	for s: float in [-1.0, 1.0]:
		kit.sphere(Vector3(0.5 * s, 0.5, 0.25), 0.4, GentleUtil.gl("white"), 8, 5, true, Vector3(0.28, 0.55, 1.25), Basis(Vector3.RIGHT, -0.35))
		kit.sphere(Vector3(0.56 * s, 0.72, 0.62), 0.14, GentleUtil.gl("pink"), 6, 4, true, Vector3(0.6, 0.8, 1.4))
	# A tail that flicks up at the back, and a bench with a pink cushion.
	kit.cylinder(Vector3(0.0, 0.5, 1.05), Vector3(0.0, 0.95, 1.4), 0.24, 0.02, 7, GentleUtil.gl("white"), true, true)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.32)), Vector3(0.44, 0.06, 0.2), GentleUtil.gl("pink"))
	GentleUtil.bx(kit, Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0.0, 0.42, 0.55)), Vector3(0.44, 0.22, 0.04), GentleUtil.gl("violet"))


# The swan's neck and head in their own frame: an S curve up from the bow.
static func _swan_neck(kit: MeshKit, steps: int = 9, sides: int = 7) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		# Up and back, then forward over the top: a swan's S.
		var p: Vector3 = Vector3(0.0, 1.35 * t, -0.18 * sin(PI * t * 1.2) + 0.22 * t * t * t - 0.1 * t)
		pts.append(p)
	for i: int in pts.size():
		var ahead: Vector3 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var fwd: Vector3 = ahead.normalized()
		var right: Vector3 = Vector3.RIGHT
		rights.append(right)
		ups.append(right.cross(fwd).normalized() * -1.0)
	var shape: PackedVector2Array = MeshKit.ring_shape(0.11, sides)
	kit.sweep(pts, rights, ups, shape, Vector2.ZERO, GentleUtil.gl("white"), true)
	kit.sphere(Vector3(0.0, 0.08, 0.0), 0.2, GentleUtil.gl("white"), 8, 5, true, Vector3(1.0, 1.0, 1.3))
	var head: Vector3 = pts[pts.size() - 1] + Vector3(0.0, 0.08, -0.05)
	kit.sphere(head, 0.17, GentleUtil.gl("white"), 8, 6, true, Vector3(0.9, 0.9, 1.15))
	kit.cylinder(head + Vector3(0.0, -0.02, -0.14), head + Vector3(0.0, -0.06, -0.42), 0.07, 0.015, 6, GentleUtil.gl("orange"), true, true)
	kit.sphere(head + Vector3(0.0, -0.03, -0.16), 0.075, GentleUtil.gl("navy"), 6, 4, true, Vector3(1.0, 0.8, 0.6))
	for s: float in [-1.0, 1.0]:
		kit.sphere(head + Vector3(0.12 * s, 0.03, -0.05), 0.04, GentleUtil.gl("navy"), 5, 3, true)
	kit.heart(Transform3D(Basis.IDENTITY, head + Vector3(0.0, 0.18, 0.02)), 0.08, 0.03, GentleUtil.gl("pink"))


## Skins a hull from cross sections (each a U from one gunwale round the keel
## to the other). Paints the outside in two bands, the inside in its own color.
static func _loft(kit: MeshKit, rings: Array[PackedVector3Array], band_top: Color, band_low: Color, inside: Color, wall: float) -> void:
	for i: int in rings.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var mid0: Vector3 = Vector3(0.0, (r0[0].y + r0[r0.size() / 2].y) * 0.5, r0[0].z)
		var mid1: Vector3 = Vector3(0.0, (r1[0].y + r1[r1.size() / 2].y) * 0.5, r1[0].z)
		for k: int in r0.size() - 1:
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[k + 1]
			var c: Vector3 = r1[k + 1]
			var d: Vector3 = r1[k]
			var na: Vector3 = (a - mid0).normalized()
			var nb: Vector3 = (b - mid0).normalized()
			var nc: Vector3 = (c - mid1).normalized()
			var nd: Vector3 = (d - mid1).normalized()
			var col: Color = band_top if k == 0 or k == r0.size() - 2 else band_low
			kit.quad(a, d, c, b, na, nd, nc, nb, col, col, col, col)
			# The inside, a wall's width in, facing in.
			var ia: Vector3 = a - na * wall
			var ib: Vector3 = b - nb * wall
			var ic: Vector3 = c - nc * wall
			var id: Vector3 = d - nd * wall
			kit.quad(ia, ib, ic, id, -na, -nb, -nc, -nd, inside, inside, inside, inside)


## A rounded rail along both gunwales.
static func _gunwale(kit: MeshKit, rings: Array[PackedVector3Array], col: Color) -> void:
	for side: int in 2:
		for i: int in rings.size() - 1:
			var r0: PackedVector3Array = rings[i]
			var r1: PackedVector3Array = rings[i + 1]
			var k: int = 0 if side == 0 else r0.size() - 1
			GentleUtil.rod(kit, r0[k] + Vector3(0.0, 0.02, 0.0), r1[k] + Vector3(0.0, 0.02, 0.0), 0.04, col, 4)
