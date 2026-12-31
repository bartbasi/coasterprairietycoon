# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The restroom building. Two arched wings with a fountain between them under
## a tall tower with a giant roll of toilet paper on top. A man and a woman,
## thick rounded signs, stand on the front of the two roofs. It reads from far
## away and from all four sides. Pictures, not
## letters. Front faces +Z. The wall color is paint slot 0 and the roof color
## is paint slot 1 (paint.gd).
##
## kit.get_meta("variant") is an optional whole number. It changes the tile
## band, the flowers and which wing is for whom, so a row of restrooms does not
## look copied. Bits 0 and 1 pick the tile band and the flowers, bit 2 swaps the wings,
## bits 3 and 4 the color of the roof edges, bits 5 and 6 the roll holder.

const ACCENTS: Array[String] = [StallKit.P_TEAL, StallKit.P_MINT, StallKit.P_CORAL, StallKit.P_VIOLET]
const WING_Z0: float = -1.7
const WING_Z1: float = 1.3
const WALL_TOP: float = 2.3
const RISE: float = 0.75
const ARC: int = 6


static func build(kit: MeshKit, res: ModelResult) -> void:
	var variant: int = int(kit.get_meta("variant", 0))
	var accent: String = ACCENTS[variant & 3]
	var rim: Color = StallKit.g(ACCENTS[(variant >> 3) & 3])
	var holder: Color = StallKit.g(ACCENTS[(variant >> 5) & 3])
	var men_left: bool = ((variant >> 2) & 1) == 0
	var wall: Color = StallKit.g(StallKit.P_YELLOW)
	var roof: Color = StallKit.c(StallKit.P_ROYAL)
	var white: Color = StallKit.g(StallKit.P_WHITE)
	var warm: Color = StallKit.w(StallKit.P_WARM)
	var base: float = 0.09
	# Paved base.
	kit.block(Vector3(-2.0, 0.0, -2.0), Vector3(2.0, 0.07, 2.0), StallKit.c("#DCC49A"), 0.02, 1)
	kit.block(Vector3(-1.9, 0.07, -1.9), Vector3(1.9, 0.09, 1.9), StallKit.c("#F4E3C3"))
	# Tower between the wings.
	kit.block(Vector3(-0.72, base, -1.25), Vector3(0.72, 3.6, 0.85), wall, 0.04, 1)
	kit.block(Vector3(-0.82, 3.45, -1.35), Vector3(0.82, 3.62, 0.95), white, 0.03, 1)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.62, -0.2)), PackedVector2Array([Vector2(0.95, 0.0), Vector2(0.95, 0.1), Vector2(0.72, 0.35), Vector2(0.0, 0.35)]), 4, roof, false, PI * 0.25)
	_roll(kit, Vector3(0.0, 3.97, -0.2), holder, white)
	# Tower faces: a big round water badge in front, glowing round windows on all sides.
	var fx: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.75, 0.86))
	disc(kit, fx.origin, 0.52, 0.12, StallKit.g(StallKit.P_SKY), 12)
	StallKit.torus(kit, Transform3D(StallKit.face_front(), fx.origin + Vector3(0.0, 0.0, 0.04)), 0.52, 0.05, white, 12, 4)
	_drop(kit, fx.origin + Vector3(0.0, 0.0, 0.07), 1.0, white)
	disc(kit, Vector3(0.0, 2.9, 0.86), 0.3, 0.1, warm, 12)
	StallKit.torus(kit, Transform3D(StallKit.face_front(), Vector3(0.0, 2.9, 0.89)), 0.3, 0.04, white, 12, 4)
	for sx: float in [-1.0, 1.0]:
		var side: Basis = Basis(Vector3.UP, PI * 0.5 * sx)
		disc(kit, Vector3(sx * 0.73, 2.9, -0.2), 0.3, 0.1, warm, 12, side)
	disc(kit, Vector3(0.0, 2.9, -1.26), 0.3, 0.1, warm, 12)
	# Fountain in the yard in front of the tower.
	var fc: Vector3 = Vector3(0.0, base, 1.5)
	kit.lathe(Transform3D(Basis.IDENTITY, fc), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.62, 0.32), Vector2(0.52, 0.32), Vector2(0.52, 0.22), Vector2(0.0, 0.22)]), 12, white, false)
	kit.lathe(Transform3D(Basis.IDENTITY, fc + Vector3(0.0, 0.2, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.52, 0.0), Vector2(0.52, 0.04)]), 12, StallKit.gl(StallKit.P_SKY), false)
	kit.cylinder(fc + Vector3(0.0, 0.2, 0.0), fc + Vector3(0.0, 0.75, 0.0), 0.07, 0.05, 6, white)
	StallKit.ball(kit, fc + Vector3(0.0, 0.88, 0.0), 0.2, StallKit.gl(StallKit.P_SKY), 8, 5, Vector3(1.0, 1.35, 1.0))
	# The two wings.
	for i: int in 2:
		var left: bool = i == 0
		var cx: float = -1.2 if left else 1.2
		var is_man: bool = left == men_left
		var door_col: Color = StallKit.g(StallKit.P_SKY) if is_man else StallKit.g(StallKit.P_PINK)
		_wing(kit, cx, wall, roof, rim, StallKit.g(accent), door_col, is_man, warm)
		_figure(kit, Vector3(cx, 3.1, 1.0), not is_man, door_col)
		# Medallion on the outer side wall and one on the back.
		var out: float = -1.0 if left else 1.0
		disc(kit, Vector3(out * 1.71, 1.45, -0.2), 0.5, 0.12, door_col, 12, Basis(Vector3.UP, PI * 0.5 * out))
		_pict(kit, Transform3D(Basis(Vector3.UP, PI * 0.5 * out) * Basis.from_scale(Vector3(1.0, 1.0, 1.0)), Vector3(out * 1.76, 1.45, -0.2)), not is_man, white)
		disc(kit, Vector3(cx, 1.45, -1.72), 0.42, 0.12, door_col, 12, Basis(Vector3.UP, PI))
		_pict(kit, Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(0.8, 0.8, 0.8)), Vector3(cx, 1.45, -1.77)), not is_man, white)
	# Flowers at the front corners, in the accent.
	StallKit.pot(kit, Vector3(-1.75, base, 1.65), StallKit.g(StallKit.P_CORAL), StallKit.c(accent))
	StallKit.pot(kit, Vector3(1.75, base, 1.65), StallKit.g(StallKit.P_CORAL), StallKit.c(StallKit.P_YELLOW))
	# Bulbs along the tower cornice.
	var bc: Array[Color] = [StallKit.w(StallKit.P_YELLOW)]
	StallKit.bulb_row(kit, Vector3(-0.78, 3.42, 0.97), Vector3(0.78, 3.42, 0.97), 4, 0.06, bc)
	# The roll's paper, the figures and the loose end stay above the mark. The low model stops here.
	kit.set_meta("booth_verts", kit.verts.size())
	_loose_end(res, Vector3(0.42, 5.1, 0.62))
	res.lights = [Vector3(0.0, 2.3, 1.9)]


## A flat round plate facing the +Z of rot, centered at p.
static func disc(kit: MeshKit, p: Vector3, r: float, thick: float, col: Color, sides: int, rot: Basis = Basis.IDENTITY) -> void:
	kit.lathe(Transform3D(rot * StallKit.face_front(), p - rot * Vector3(0.0, 0.0, thick * 0.5)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, thick), Vector2(0.0, thick)]), sides, col, false)


## One arched wing: walls, tile band, barrel roof, door, glowing fanlight and bulbs.
static func _wing(kit: MeshKit, cx: float, wall: Color, roof: Color, rim: Color, band: Color, door_col: Color, is_man: bool, warm: Color) -> void:
	var hw: float = 0.5
	kit.block(Vector3(cx - hw, 0.09, WING_Z0), Vector3(cx + hw, WALL_TOP, WING_Z1), wall, 0.04, 1)
	kit.block(Vector3(cx - hw - 0.04, 0.09, WING_Z0 - 0.04), Vector3(cx + hw + 0.04, 0.45, WING_Z1 + 0.04), band, 0.03, 1)
	# Barrel roof along z, with a white rim and a white arch at each end.
	var white: Color = StallKit.g(StallKit.P_WHITE)
	var rw: float = hw + 0.12
	var zb: float = WING_Z0 - 0.15
	var zf: float = WING_Z1 + 0.2
	var pts: Array[Vector2] = []
	for k: int in ARC + 1:
		var a: float = PI * (1.0 - float(k) / float(ARC))
		pts.append(Vector2(cx + rw * cos(a), WALL_TOP + RISE * sin(a)))
	for k: int in ARC:
		var am: float = PI * (1.0 - (float(k) + 0.5) / float(ARC))
		var hint: Vector3 = Vector3(cos(am), sin(am), 0.0)
		kit.quad_flat(Vector3(pts[k].x, pts[k].y, zb), Vector3(pts[k + 1].x, pts[k + 1].y, zb), Vector3(pts[k + 1].x, pts[k + 1].y, zf), Vector3(pts[k].x, pts[k].y, zf), roof, hint)
		for zz: float in [zb, zf]:
			var zin: float = zz - 0.03 if zz > 0.0 else zz + 0.03
			kit.tri_flat(Vector3(cx, WALL_TOP, zin), Vector3(pts[k].x, pts[k].y, zin), Vector3(pts[k + 1].x, pts[k + 1].y, zin), wall, Vector3(0.0, 0.0, 1.0 if zz > 0.0 else -1.0))
		kit.cylinder(Vector3(pts[k].x, pts[k].y, zf), Vector3(pts[k + 1].x, pts[k + 1].y, zf), 0.06, 0.06, 5, rim, false, false)
	kit.cylinder(Vector3(cx - rw, WALL_TOP, zf), Vector3(cx + rw, WALL_TOP, zf), 0.06, 0.06, 5, rim)
	for k: int in range(0, ARC + 1, 2):
		StallKit.bulb(kit, Vector3(pts[k].x, pts[k].y + 0.02, zf + 0.06), 0.06, StallKit.w(StallKit.P_YELLOW))
	# Door.
	var dz: float = WING_Z1
	kit.block(Vector3(cx - 0.43, 0.45, dz), Vector3(cx + 0.43, 2.0, dz + 0.1), white)
	kit.block(Vector3(cx - 0.36, 0.45, dz + 0.04), Vector3(cx + 0.36, 1.94, dz + 0.14), door_col, 0.02, 1)
	StallKit.ball(kit, Vector3(cx + 0.27, 1.1, dz + 0.18), 0.05, StallKit.m(StallKit.P_GOLD), 5, 3)
	_pict(kit, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0)), Vector3(cx, 1.4, dz + 0.14)), not is_man, white)
	# Glowing fanlight over the door.
	kit.block(Vector3(cx - 0.3, 2.05, dz), Vector3(cx + 0.3, 2.22, dz + 0.08), warm)
	# Little windows on the inner side facing the fountain.
	var inner: float = 1.0 if cx < 0.0 else -1.0
	kit.block(Vector3(cx + inner * (hw - 0.01) - 0.03, 1.2, 0.4), Vector3(cx + inner * (hw + 0.04) + 0.03, 1.8, 1.0), warm)


## A water drop flat on a wall, facing front. Scale 1 is about 0.6 tall.
static func _drop(kit: MeshKit, p: Vector3, s: float, col: Color) -> void:
	var drop: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.42), Vector2(0.16, 0.12), Vector2(0.24, -0.08), Vector2(0.2, -0.24), Vector2(0.08, -0.34), Vector2(0.0, -0.36), Vector2(-0.08, -0.34), Vector2(-0.2, -0.24), Vector2(-0.24, -0.08), Vector2(-0.16, 0.12)])
	StallKit.plate(kit, drop, 0.0, 0.07, col, Transform3D(Basis.from_scale(Vector3(s, s, s)), p))


## A bold pictogram in relief, facing the +Z of xf. About 0.9 tall at scale 1.
static func _pict(kit: MeshKit, xf: Transform3D, woman: bool, col: Color) -> void:
	var s: Transform3D = xf
	disc(kit, xf * Vector3(0.0, 0.4, 0.03), 0.1 * 1.4, 0.05, col, 10, xf.basis.orthonormalized())
	if woman:
		StallKit.plate(kit, PackedVector2Array([Vector2(-0.1, 0.24), Vector2(0.1, 0.24), Vector2(0.28, -0.14), Vector2(-0.28, -0.14)]), 0.0, 0.07, col, s)
		for lx: float in [-0.05, 0.05]:
			StallKit.plate(kit, PackedVector2Array([Vector2(lx - 0.045, -0.14), Vector2(lx + 0.045, -0.14), Vector2(lx + 0.045, -0.42), Vector2(lx - 0.045, -0.42)]), 0.0, 0.07, col, s)
	else:
		StallKit.plate(kit, PackedVector2Array([Vector2(-0.2, 0.26), Vector2(0.2, 0.26), Vector2(0.2, -0.08), Vector2(-0.2, -0.08)]), 0.0, 0.07, col, s)
		for lx2: float in [-0.1, 0.1]:
			StallKit.plate(kit, PackedVector2Array([Vector2(lx2 - 0.07, -0.08), Vector2(lx2 + 0.07, -0.08), Vector2(lx2 + 0.07, -0.42), Vector2(lx2 - 0.07, -0.42)]), 0.0, 0.07, col, s)


## A man or a woman as a thick rounded sign, one color, about 1.8 tall. o is
## where the feet stand. Faces +Z and reads from the back too.
static func _figure(kit: MeshKit, o: Vector3, woman: bool, col: Color) -> void:
	kit.cylinder(o + Vector3(0.0, 0.0, 0.0), o + Vector3(0.0, 0.1, 0.0), 0.42, 0.38, 10, StallKit.g(StallKit.P_WHITE))
	var b: Vector3 = o + Vector3(0.0, 0.1, 0.0)
	var start: int = kit.size()
	kit.sphere(b + Vector3(0.0, 1.62, 0.0), 0.28, col, 10, 6, true)
	if woman:
		kit.lathe(Transform3D(Basis.IDENTITY, b + Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.58, 0.0), Vector2(0.56, 0.08), Vector2(0.26, 0.9), Vector2(0.0, 0.92)]), 10, col, true)
		for lx: float in [-0.1, 0.1]:
			kit.capsule(b + Vector3(lx, 0.14, 0.0), b + Vector3(lx, 0.5, 0.0), 0.12, col, 6, 2)
		for sx: float in [-1.0, 1.0]:
			kit.capsule(b + Vector3(sx * 0.34, 0.95, 0.0), b + Vector3(sx * 0.36, 1.3, 0.0), 0.1, col, 6, 2)
	else:
		kit.capsule(b + Vector3(0.0, 0.85, 0.0), b + Vector3(0.0, 1.2, 0.0), 0.34, col, 8, 3)
		for lx2: float in [-0.16, 0.16]:
			kit.capsule(b + Vector3(lx2, 0.13, 0.0), b + Vector3(lx2, 0.8, 0.0), 0.16, col, 6, 2)
		for sx2: float in [-1.0, 1.0]:
			kit.capsule(b + Vector3(sx2 * 0.5, 0.85, 0.0), b + Vector3(sx2 * 0.5, 1.3, 0.0), 0.11, col, 6, 2)
	# Flatter than round, like a thick board.
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.7)), Vector3(0.0, 0.0, b.z * 0.3)))


## A giant roll of toilet paper standing on a holder. o is the bottom middle.
## About 1.2 tall and 1.75 across, warm cardboard core.
static func _roll(kit: MeshKit, o: Vector3, holder: Color, white: Color) -> void:
	var paper: Color = StallKit.c("#FFFFFF")
	var edge: Color = StallKit.c("#EDE6D8")
	var core: Color = StallKit.c("#D9A765")
	kit.lathe(Transform3D(Basis.IDENTITY, o + Vector3(0.0, -0.02, 0.0)), PackedVector2Array([Vector2(0.86, 0.0), Vector2(0.97, 0.0), Vector2(0.97, 0.15), Vector2(0.86, 0.15)]), 16, holder, false)
	kit.lathe(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 0.14, 0.0)), PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.84, 0.0), Vector2(0.88, 0.06), Vector2(0.88, 1.0), Vector2(0.84, 1.06), Vector2(0.3, 1.06)]), 16, paper, true)
	# Sheet lines round the roll.
	for y: float in [0.42, 0.72]:
		kit.lathe(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 0.14 + y, 0.0)), PackedVector2Array([Vector2(0.875, 0.0), Vector2(0.9, 0.015), Vector2(0.875, 0.03)]), 16, edge, false)
	# The hole: a core going down, with a floor.
	kit.lathe(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 0.14, 0.0)), PackedVector2Array([Vector2(0.3, 1.06), Vector2(0.3, 0.1)]), 12, core, false)
	kit.lathe(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 0.24, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0)]), 12, core, false)
	# The spindle and its knob.
	kit.cylinder(o + Vector3(0.0, 0.24, 0.0), o + Vector3(0.0, 1.5, 0.0), 0.06, 0.06, 6, holder)
	StallKit.ball(kit, o + Vector3(0.0, 1.55, 0.0), 0.13, holder, 6, 4)


## The loose end of the paper: a strip that hangs over the front of the roll in
## a soft curve and sways a little. p is where it leaves the roll.
static func _loose_end(res: ModelResult, p: Vector3) -> void:
	var sk: MeshKit = MeshKit.new()
	var steps: int = 7
	var w: float = 0.34
	var pts: Array[Vector3] = []
	for i: int in steps + 1:
		var u: float = float(i) / float(steps)
		pts.append(Vector3(0.0, -1.4 * u, 0.06 + 0.2 * sin(u * PI * 0.8) + 0.3 * u * u * u))
	for i: int in steps:
		var col: Color = StallKit.c("#FFFFFF") if i % 2 == 0 else StallKit.c("#F1EADB")
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		sk.quad_flat(a + Vector3(-w, 0.0, 0.0), a + Vector3(w, 0.0, 0.0), b + Vector3(w, 0.0, 0.0), b + Vector3(-w, 0.0, 0.0), col, Vector3(0.0, 0.3, 1.0))
		sk.quad_flat(a + Vector3(-w, 0.0, 0.0), a + Vector3(w, 0.0, 0.0), b + Vector3(w, 0.0, 0.0), b + Vector3(-w, 0.0, 0.0), col, Vector3(0.0, -0.3, -1.0))
	ContentUtil.add_part(res, sk, Transform3D(Basis.IDENTITY, p), -1, "swing", Vector3.RIGHT, 0.7, 0.14, 0.0)
