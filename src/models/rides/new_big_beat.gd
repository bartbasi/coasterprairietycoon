# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Big Beat, 5 by 4 tiles, 9 m. A giant drum kit on a stage. Six tom drums
## ring a standing bass drum; riders sit on the heads, which jump to the beat
## one after the other. Two gold cymbals crash on tall stands, a pair of
## drumsticks rocks over the bass drum, four speakers pulse at the corners and
## three glowing notes float above. 24 seats. Palette: red, royal, sun, mint,
## magenta and orange drum wraps, chrome and gold, a navy stage.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const C: GDScript = preload("res://src/models/rides/new_util_c.gd")

const HX: float = 9.4
const HZ: float = 7.7
const SHELL_TOP: float = 2.0
const HEAD_Y: float = 2.35
const HEAD_R: float = 1.8
const KICK_Y: float = 2.75
const KICK_R: float = 2.3
const BEAT: float = 1.1

## Tom drums: x, z, wrap color, beat phase.
const TOMS: Array = [
	[-6.9, -2.9, "#F0353F", 0.0], [6.9, -2.9, "#2B5BE3", 0.5], [6.9, 2.9, "#4EDBA6", 0.25],
	[-6.9, 2.9, "#FF9326", 0.75], [0.0, -5.7, "#E83E9C", 0.125], [0.0, 5.7, "#FFD02E", 0.625],
]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_stage(kit)
	_rig(kit)
	_kick(kit)
	for t: Array in TOMS:
		_shell(kit, Vector3(float(t[0]), 0.0, float(t[1])), U.gloss(str(t[2])))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_speaker(kit, Vector3(sx * 8.7, 0.42, sz * 6.8))
	_cymbal_stand(kit, Vector3(3.9, 0.42, -3.4))
	_cymbal_stand(kit, Vector3(-3.9, 0.42, 3.4))
	_mic(kit, Vector3(-5.2, 0.42, 6.3))
	# The post the sticks turn on.
	U.tube(kit, Vector3(0.0, KICK_Y + KICK_R - 0.1, 0.0), Vector3(0.0, 6.1, 0.0), 0.2, 0.2, U.metal(U.WARM), 8, true)
	C.paint(kit, U.gloss(U.RED), U.gloss(U.WARM), U.metal(U.GOLD), U.matte(U.NAVY))
	# Tom heads: each jumps on its own beat.
	for t2: Array in TOMS:
		var hk: MeshKit = MeshKit.new()
		var col: Color = U.gloss(str(t2[2]))
		var seats: Array[Transform3D] = _head(hk, col)
		var pivot: Transform3D = Transform3D(Basis.IDENTITY, Vector3(float(t2[0]), HEAD_Y, float(t2[1])))
		C.paint(hk, U.gloss(U.RED), U.gloss(U.WARM), U.metal(U.GOLD), U.matte(U.NAVY))
		var hi: int = ContentUtil.add_part(result, hk, pivot, -1, "bob", Vector3.UP, BEAT, 0.4, float(t2[3]))
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, hi, s)
	# Two cymbals on the stands, crashing on the beat.
	for k: int in 2:
		var ck: MeshKit = MeshKit.new()
		_cymbal(ck)
		C.paint(ck, U.gloss(U.RED), U.gloss(U.WARM), U.metal(U.GOLD), U.matte(U.NAVY))
		var at: Vector3 = Vector3(3.9, 6.7, -3.4) if k == 0 else Vector3(-3.9, 6.7, 3.4)
		var yaw: Basis = Basis(Vector3.UP, 0.0 if k == 0 else PI)
		ContentUtil.add_part(result, ck, Transform3D(yaw, at), -1, "swing", Vector3(0.0, 0.0, 1.0), BEAT * 2.0, 0.22, 0.0 if k == 0 else 0.5)
	# The pair of sticks rocks like a seesaw over the bass drum.
	var sk: MeshKit = MeshKit.new()
	_sticks(sk)
	C.paint(sk, U.gloss(U.RED), U.gloss(U.WARM), U.metal(U.GOLD), U.matte(U.NAVY))
	ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.3, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), BEAT * 0.5, 0.34, 0.0)
	# Woofers pulse in the four speaker stacks.
	for sx2: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			var wk: MeshKit = MeshKit.new()
			_woofer(wk)
			var face: Vector3 = Vector3(-sx2, 0.0, -sz2).normalized()
			var wb: Basis = Basis(Vector3.UP, atan2(face.x, face.z))
			var wp: Vector3 = Vector3(sx2 * 8.7, 0.42 + 1.1, sz2 * 6.8) + face * 0.64
			ContentUtil.add_part(result, wk, Transform3D(wb, wp), -1, "bob", Vector3(0.0, 0.0, 1.0), BEAT * 2.0, 0.07, 0.0)
	# Three glowing notes float over the kit.
	var nk: MeshKit = MeshKit.new()
	_notes(nk)
	ContentUtil.set_idle(result, ContentUtil.add_part(result, nk, Transform3D(Basis.IDENTITY, Vector3(0.0, 8.0, 0.0)), -1, "bob", Vector3.UP, 0.5, 0.3, 0.0), 1)
	result.lights = [Vector3(0.0, 6.0, 0.0), Vector3(6.9, 3.2, 2.9), Vector3(-6.9, 3.2, -2.9), Vector3(0.0, 3.2, 5.7)]
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- stage

static func _stage(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.matte(U.NAVY)
	kit.block(Vector3(-HX, 0.0, -HZ), Vector3(HX, 0.22, HZ), white, 0.08, 1)
	kit.block(Vector3(-HX + 0.12, 0.22, -HZ + 0.12), Vector3(HX - 0.12, 0.42, HZ - 0.12), navy)
	# Violet and sun stripes across the stage.
	for i: int in 9:
		var x0: float = -HX + 0.7 + float(i) * 2.0
		kit.block(Vector3(x0, 0.42, -HZ + 0.7), Vector3(x0 + 1.0, 0.43, HZ - 0.7), U.gloss(U.VIOLET), 0.0)
	kit.block(Vector3(-HX + 0.55, 0.42, HZ - 0.7), Vector3(HX - 0.55, 0.44, HZ - 0.55), U.gloss(U.SUN), 0.0)
	kit.block(Vector3(-HX + 0.55, 0.42, -HZ + 0.55), Vector3(HX - 0.55, 0.44, -HZ + 0.7), U.gloss(U.SUN), 0.0)
	var bc: Array[Color] = [U.glow(U.PINK), U.glow(U.SUN)]
	for z: float in [-HZ - 0.02, HZ + 0.02]:
		U.bulb_row(kit, Vector3(-HX + 0.3, 0.15, z), Vector3(HX - 0.3, 0.15, z), 8, 0.08, bc)
	for x: float in [-HX - 0.02, HX + 0.02]:
		U.bulb_row(kit, Vector3(x, 0.15, -HZ + 0.3), Vector3(x, 0.15, HZ - 0.3), 7, 0.08, bc)
	# Footlights along the front edge, like an equalizer.
	var cols: Array[Color] = [U.glow(U.MINT), U.glow(U.SUN), U.glow(U.ORANGE), U.glow(U.MAGENTA), U.glow(U.SKY)]
	for i2: int in 14:
		var x: float = -HX + 1.0 + float(i2) * ((HX * 2.0 - 2.0) / 13.0)
		var h: float = 0.25 + 0.2 * (0.5 + 0.5 * sin(float(i2) * 1.7))
		kit.block(Vector3(x - 0.18, 0.44, HZ - 0.9), Vector3(x + 0.18, 0.44 + h, HZ - 0.5), cols[i2 % cols.size()], 0.0)
	U.stairs(kit, Vector3(4.0, 0.0, HZ + 1.2), 0.0, 2.6, 2, 0.21, 0.6, U.gloss(U.VIOLET), white)


# ---------------------------------------------------------------- drums

## The standing bass drum at the middle, its heads face +Z and -Z.
static func _kick(kit: MeshKit) -> void:
	var tilt: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var xf: Transform3D = Transform3D(tilt, Vector3(0.0, KICK_Y, 0.0))
	var wrap: PackedColorArray = PackedColorArray([U.gloss(U.RED), U.gloss(U.CORAL)])
	var half: float = 1.25
	kit.lathe(xf, PackedVector2Array([Vector2(KICK_R, -half), Vector2(KICK_R, half)]), 24, U.gloss(U.RED), false, 0.0, wrap)
	var chrome: Color = U.metal(U.WARM)
	for z: float in [-1.0, 1.0]:
		U.torus(kit, Transform3D(tilt, Vector3(0.0, KICK_Y, z * (half + 0.05))), KICK_R + 0.02, 0.1, chrome, 24, 5)
		U.torus(kit, Transform3D(tilt, Vector3(0.0, KICK_Y, z * (half + 0.1))), KICK_R - 0.15, 0.06, U.metal(U.GOLD), 24, 4)
		# The head: a cream disc, and a ring of glowing bulbs round its hoop.
		var tl: Basis = Basis(Vector3.RIGHT, -PI * 0.5) if z > 0.0 else tilt
		kit.lathe(Transform3D(tl, Vector3(0.0, KICK_Y, z * (half + 0.08))), PackedVector2Array([Vector2(0.0, 0.0), Vector2(KICK_R - 0.1, 0.0)]), 24, U.gloss(U.WARM), false)
		var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK), U.glow(U.SKY)]
		for k: int in 15:
			var a: float = TAU * float(k) / 15.0
			U.bulb(kit, Vector3(cos(a) * (KICK_R + 0.1), KICK_Y + sin(a) * (KICK_R + 0.1), z * (half + 0.12)), 0.1, bulbs[k % 3])
		# A big star on both heads.
		U.star(kit, Vector3(0.0, KICK_Y + 0.7, z * (half + 0.2)), 1.05, 0.5, 0.18, U.gloss(U.SUN), 0.0 if z > 0.0 else PI)
		U.star(kit, Vector3(0.0, KICK_Y + 0.7, z * (half + 0.3)), 0.55, 0.26, 0.1, U.gloss(U.MAGENTA), 0.0 if z > 0.0 else PI)
	# Lugs along the shell.
	for k2: int in 10:
		var a2: float = TAU * (float(k2) + 0.5) / 10.0
		var p: Vector3 = Vector3(cos(a2) * (KICK_R + 0.04), KICK_Y + sin(a2) * (KICK_R + 0.04), 0.0)
		for z2: float in [-0.95, 0.95]:
			kit.box(Transform3D(Basis(Vector3.BACK, a2), p + Vector3(0.0, 0.0, z2)), Vector3(0.1, 0.1, 0.12), chrome, 0.0)
	# A round hole low in the front head with a bear peeking out.
	var hole: Vector3 = Vector3(0.0, KICK_Y - 0.95, half + 0.11)
	kit.lathe(Transform3D(tilt, hole), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.6, 0.0)]), 14, U.matte(U.NAVY), false)
	var fur: Color = U.gloss("#C98B5B")
	C.ell(kit, hole + Vector3(0.0, -0.05, 0.18), 0.42, 0.4, 0.3, fur, 10, 6)
	for s: float in [-1.0, 1.0]:
		U.ball(kit, hole + Vector3(s * 0.34, 0.33, 0.12), 0.15, fur, 6, 4)
		U.ball(kit, hole + Vector3(s * 0.34, 0.33, 0.2), 0.08, U.gloss(U.PINK), 5, 3)
		U.ball(kit, hole + Vector3(s * 0.15, 0.08, 0.44), 0.06, U.matte(U.NAVY), 5, 3)
	C.ell(kit, hole + Vector3(0.0, -0.1, 0.48), 0.17, 0.12, 0.1, U.gloss(U.WARM), 7, 4)
	U.ball(kit, hole + Vector3(0.0, -0.04, 0.58), 0.06, U.matte(U.NAVY), 5, 3)
	# Gold feet.
	for s2: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(s2 * 1.5, 0.42, 0.9), Vector3(s2 * 1.2, KICK_Y - KICK_R + 0.3, 0.7), 0.16, 0.1, U.metal(U.GOLD), 6, true)
		U.tube(kit, Vector3(s2 * 1.5, 0.42, -0.9), Vector3(s2 * 1.2, KICK_Y - KICK_R + 0.3, -0.7), 0.16, 0.1, U.metal(U.GOLD), 6, true)


## The still part of a tom drum: a wrapped shell with lugs and a floor ring.
static func _shell(kit: MeshKit, at: Vector3, col: Color) -> void:
	var wrap: PackedColorArray = PackedColorArray([col, U.tone(col, 0.22)])
	kit.lathe(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.42, 0.0)), PackedVector2Array([Vector2(HEAD_R - 0.1, 0.0), Vector2(HEAD_R, 0.1), Vector2(HEAD_R, SHELL_TOP - 0.42)]), 18, col, false, 0.0, wrap)
	var chrome: Color = U.metal(U.WARM)
	U.torus(kit, Transform3D(Basis.IDENTITY, at + Vector3(0.0, SHELL_TOP - 0.05, 0.0)), HEAD_R, 0.1, chrome, 16, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.5, 0.0)), HEAD_R, 0.1, chrome, 16, 4)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.box(Transform3D(Basis(Vector3.UP, -a), at + d * (HEAD_R + 0.03) + Vector3(0.0, 1.25, 0.0)), Vector3(0.07, 0.62, 0.1), chrome, 0.0)


## The jumping head with its collar and four seats. Returns the seats.
static func _head(kit: MeshKit, col: Color) -> Array[Transform3D]:
	var chrome: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	# A collar that slides down over the shell.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(HEAD_R + 0.06, -0.8), Vector2(HEAD_R + 0.06, 0.1)]), 20, U.tone(col, -0.1), false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(HEAD_R + 0.14, -0.04), Vector2(HEAD_R + 0.14, 0.14)]), 18, chrome, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.2), Vector2(HEAD_R, 0.2)]), 18, U.gloss(U.WARM), false)
	# Rings painted on the head, a spot in the middle.
	U.annulus(kit, 0.21, 1.35, 1.45, col, 18)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.26), Vector2(0.4, 0.26), Vector2(0.5, 0.2)]), 12, col, false)
	# A grab hoop in the middle.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.0)), 0.42, 0.06, gold, 12, 4)
	for k0: int in 4:
		var a0: float = TAU * (float(k0) + 0.5) / 4.0
		U.tube(kit, Vector3(cos(a0) * 0.42, 0.2, sin(a0) * 0.42), Vector3(cos(a0) * 0.42, 0.62, sin(a0) * 0.42), 0.05, 0.05, gold, 4, false)
	var seats: Array[Transform3D] = []
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var yaw: Basis = ContentUtil.yaw_forward(out)
		var at: Vector3 = out * 1.12 + Vector3(0.0, 0.42, 0.0)
		U.seat(kit, Transform3D(yaw, at), U.gloss(U.WHITE) if k % 2 == 0 else U.gloss(U.NAVY), gold, 0.62)
		seats.append(Transform3D(yaw, at))
	return seats


# ---------------------------------------------------------------- cymbals

static func _cymbal_stand(kit: MeshKit, at: Vector3) -> void:
	var chrome: Color = U.metal(U.WARM)
	U.tube(kit, at + Vector3(0.0, 0.1, 0.0), at + Vector3(0.0, 6.2, 0.0), 0.12, 0.08, chrome, 6, true)
	U.ball(kit, at + Vector3(0.0, 2.2, 0.0), 0.2, U.metal(U.GOLD), 6, 4)
	U.ball(kit, at + Vector3(0.0, 4.4, 0.0), 0.18, U.metal(U.GOLD), 6, 4)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.4
		U.tube(kit, at + Vector3(0.0, 0.5, 0.0), at + Vector3(cos(a) * 1.0, 0.0, sin(a) * 1.0), 0.07, 0.05, chrome, 5, true)
		U.ball(kit, at + Vector3(cos(a) * 1.0, 0.04, sin(a) * 1.0), 0.1, U.matte(U.NAVY), 5, 3)


## A gold cymbal on its pole top, origin at the pole top.
static func _cymbal(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	var pale: Color = U.metal("#FFE9A8")
	kit.lathe(Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3.ZERO), PackedVector2Array([Vector2(0.0, 0.35), Vector2(0.4, 0.3), Vector2(0.9, 0.1), Vector2(1.9, -0.05), Vector2(1.95, -0.1), Vector2(1.5, -0.12), Vector2(0.0, 0.2)]), 16, gold, true)
	U.annulus(kit, 0.0, 1.2, 1.28, pale, 16)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.45), Vector2(0.14, 0.4), Vector2(0.4, 0.3)]), 10, U.metal(U.WARM), true)
	# A small bell on the pole top and a red felt.
	U.ball(kit, Vector3(0.0, 0.5, 0.0), 0.16, U.gloss(U.RED), 6, 4)


static func _sticks(kit: MeshKit) -> void:
	var wood: Color = U.gloss("#E3B070")
	var grip: Color = U.gloss(U.RED)
	U.ball(kit, Vector3.ZERO, 0.4, U.metal(U.GOLD), 8, 5)
	for z: float in [-0.45, 0.45]:
		for s: float in [-1.0, 1.0]:
			var a: Vector3 = Vector3(0.0, 0.0, z)
			var b: Vector3 = Vector3(s * 4.0, -0.5, z)
			U.tube(kit, a, b, 0.2, 0.1, wood, 7, false)
			U.tube(kit, a, a.lerp(b, 0.35), 0.21, 0.17, grip, 7, false)
			U.ball(kit, b + Vector3(s * 0.12, -0.02, 0.0), 0.28, wood, 8, 5)
			U.ball(kit, b + Vector3(s * 0.24, -0.04, 0.0), 0.1, U.gloss(U.WHITE), 6, 3)


# ---------------------------------------------------------------- speakers and notes

static func _speaker(kit: MeshKit, at: Vector3) -> void:
	var face: Vector3 = Vector3(-signf(at.x), 0.0, -signf(at.z)).normalized()
	var yaw: Basis = Basis(Vector3.UP, atan2(face.x, face.z))
	kit.box(Transform3D(yaw, at + Vector3(0.0, 1.5, 0.0)), Vector3(0.75, 1.5, 0.6), U.gloss(U.ROYAL), 0.06)
	kit.box(Transform3D(yaw, at + Vector3(0.0, 3.05, 0.0)), Vector3(0.8, 0.08, 0.64), U.metal(U.GOLD), 0.0)
	var front: Vector3 = at + face * 0.62
	var xf: Transform3D = Transform3D(yaw * Basis(Vector3.RIGHT, PI * 0.5), front + Vector3(0.0, 1.1, 0.0))
	U.torus(kit, xf, 0.5, 0.06, U.metal(U.WARM), 14, 4)
	var tw: Transform3D = Transform3D(yaw * Basis(Vector3.RIGHT, PI * 0.5), front + Vector3(0.0, 2.2, 0.0))
	kit.lathe(tw, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, 0.0)]), 10, U.glow(U.MAGENTA), false)
	for k: int in 3:
		kit.box(Transform3D(yaw, at + Vector3(-0.3 + 0.3 * float(k), 0.3, 0.0) + face * 0.62), Vector3(0.07, 0.1 + 0.07 * float((k * 2) % 3), 0.03), U.glow(U.MINT), 0.0)


## One woofer cone, origin at its center, facing local +Z.
static func _woofer(kit: MeshKit) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	kit.lathe(xf, PackedVector2Array([Vector2(0.45, 0.0), Vector2(0.4, 0.06), Vector2(0.15, 0.0), Vector2(0.0, 0.0)]), 14, U.matte("#4A4F66"), true)
	kit.lathe(xf, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.1, 0.07), Vector2(0.17, 0.09)]), 10, U.metal(U.WARM), true)


static func _notes(kit: MeshKit) -> void:
	var cols: Array[Color] = [U.glow(U.PINK), U.glow(U.SKY), U.glow(U.SUN)]
	for k: int in 3:
		var x: float = -2.2 + 2.2 * float(k)
		var y: float = 0.25 * float(k % 2)
		C.ell_b(kit, Vector3(x, y, 0.0), Basis(Vector3.BACK, 0.35), 0.38, 0.28, 0.2, cols[k], 8, 5)
		U.tube(kit, Vector3(x + 0.32, y + 0.08, 0.0), Vector3(x + 0.32, y + 1.5, 0.0), 0.06, 0.06, cols[k], 5, true)
		C.tri2(kit, Vector3(x + 0.32, y + 1.5, 0.0), Vector3(x + 0.32, y + 1.0, 0.0), Vector3(x + 0.85, y + 0.6, 0.0), cols[k])
		# The note faces every side: a second flag the other way.
		C.tri2(kit, Vector3(x + 0.32, y + 1.5, 0.0), Vector3(x + 0.32, y + 1.0, 0.0), Vector3(x + 0.32, y + 0.6, 0.55), cols[k])


## A microphone on a stand by the steps, with a tiny bow tie on it.
static func _mic(kit: MeshKit, at: Vector3) -> void:
	var chrome: Color = U.metal(U.WARM)
	U.tube(kit, at, at + Vector3(0.0, 2.2, 0.0), 0.05, 0.04, chrome, 5, true)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		U.tube(kit, at + Vector3(0.0, 0.3, 0.0), at + Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.5), 0.035, 0.03, chrome, 4, true)
	U.tube(kit, at + Vector3(0.0, 2.2, 0.0), at + Vector3(0.0, 2.45, -0.3), 0.04, 0.04, chrome, 4, true)
	U.ball(kit, at + Vector3(0.0, 2.55, -0.38), 0.17, U.metal(U.GOLD), 8, 5)
	U.ball(kit, at + Vector3(0.0, 2.55, -0.38), 0.15, U.matte(U.NAVY), 6, 4)


## A lighting truss across the back with spotlights, and a crowd barrier at the front.
static func _rig(kit: MeshKit) -> void:
	var steel: Color = U.metal("#9AA8BA")
	var dark: Color = U.metal("#4A5568")
	var top: float = 7.4
	for sx: float in [-6.2, 6.2]:
		U.tube(kit, Vector3(sx, 0.42, -HZ + 0.5), Vector3(sx, top, -HZ + 0.5), 0.2, 0.2, steel, 6, true)
		U.tube(kit, Vector3(sx + 0.35, 0.42, -HZ + 0.5), Vector3(sx, top - 1.0, -HZ + 0.5), 0.06, 0.06, dark, 4, false)
	U.tube(kit, Vector3(-6.2, top, -HZ + 0.5), Vector3(6.2, top, -HZ + 0.5), 0.17, 0.17, steel, 6, true)
	U.tube(kit, Vector3(-6.2, top - 0.5, -HZ + 0.5), Vector3(6.2, top - 0.5, -HZ + 0.5), 0.1, 0.1, dark, 5, true)
	var lens: Array[Color] = [U.glow(U.PINK), U.glow(U.SUN), U.glow(U.SKY), U.glow(U.MINT)]
	for i: int in 6:
		var x: float = -5.0 + 2.0 * float(i)
		var can: Basis = Basis(Vector3.RIGHT, 0.7)
		kit.lathe(Transform3D(can, Vector3(x, top - 0.8, -HZ + 0.9)), PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.3, 0.55), Vector2(0.0, 0.55)]), 8, dark, false)
		U.ball(kit, Vector3(x, top - 1.0, -HZ + 1.2), 0.2, lens[i % 4], 6, 4)
	# Crowd barrier: steel rail on posts, with a gap at the steps.
	for i2: int in 13:
		var x2: float = -HX + 1.0 + float(i2) * 1.3
		if absf(x2 - 4.0) < 2.0:
			continue
		U.tube(kit, Vector3(x2, 0.0, HZ + 0.9), Vector3(x2, 1.1, HZ + 0.9), 0.07, 0.07, steel, 5, true)
		if absf(x2 + 1.3 - 4.0) >= 2.0 and i2 < 12:
			U.tube(kit, Vector3(x2, 1.05, HZ + 0.9), Vector3(x2 + 1.3, 1.05, HZ + 0.9), 0.05, 0.05, steel, 4, false)
			U.tube(kit, Vector3(x2, 0.55, HZ + 0.9), Vector3(x2 + 1.3, 0.55, HZ + 0.9), 0.04, 0.04, dark, 4, false)
	# A low riser at each side, with an amp cube on it.
	for sx2: float in [-1.0, 1.0]:
		kit.block(Vector3(sx2 * (HX - 1.8) - 0.9, 0.42, HZ - 2.4), Vector3(sx2 * (HX - 1.8) + 0.9, 0.9, HZ - 0.7), dark, 0.05)
		kit.block(Vector3(sx2 * (HX - 1.8) - 0.6, 0.9, HZ - 2.1), Vector3(sx2 * (HX - 1.8) + 0.6, 1.7, HZ - 1.0), U.matte(U.NAVY), 0.04)
		U.ball(kit, Vector3(sx2 * (HX - 1.8), 1.3, HZ - 0.95), 0.3, U.glow(U.SKY), 6, 4)
