# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name WallExtras
extends RefCounted
## Signposts (FEATURES F24) and the pieces that hang on a wall face (F26):
## posters, a striped awning and neon signs. No letters anywhere, only shapes.
##
## Face pieces: origin on the middle of the wall edge at the floor of the level,
## long side along X. The wall is 0.2 thick each side of z = 0, so the face the
## piece hangs on is the plane z = 0.2 and the piece grows toward +Z (the
## inside face). For the other face the view turns the piece half a turn.
## Posters are 1.5 wide and 2.0 tall, centered at y = 1.5.
##
## Signpost: a path edge item, the post at the origin. params "angles" is an
## array of three numbers in radians. Arrow i points along (cos a, 0, sin a) in
## the model's space. Default: 0, 2.1 and 4.2.
##
## Neon: one mesh. The tubes use ModelStyle.neon() (gray glass by day, their own
## color shining at night) and are never painted. Paint slot 0 (Glow in the
## data) is the backing board, so painting a sign still changes something you
## can see.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const PaintRides: GDScript = preload("res://src/models/rides/paint.gd")

const W: float = 0.2
const GLASS_GRAY: String = "#A9B2BD"
## Poster pictures by item id. params "picture" overrides the picture.
const POSTER_PICTURE: Dictionary[String, String] = {
	"poster_fair": "coaster", "poster_west": "cactus", "poster_pirate": "ship",
	"poster_space": "moon", "poster_jungle": "palm", "poster_castle": "castle",
	"poster_spooky": "ghost", "poster_candy": "lollipop",
}
## Neon shape, main color and second color by item id.
const NEON: Dictionary[String, Array] = {
	"neon_star": ["star", "#FFD02E", "#FF5FA8"], "neon_arrow": ["arrow", "#FF9326", "#FFE14A"],
	"neon_heart": ["heart", "#FF8FC4", "#FF3B4E"], "neon_bolt": ["bolt", "#38E0FF", "#FFFFFF"],
	"neon_rocket": ["rocket", "#FF4A3D", "#FFD02E"], "neon_icecream": ["icecream", "#FF8FC4", "#FF9326"],
	"neon_note": ["note", "#B48CFF", "#FF8FC4"],
}
## Signpost paint rows: slot 0 Post, slot 1 Arrows.
const SIGNPOST_ROWS: Array = [[0, "ff6b57", 1.0], [0, "fff6e5", 1.0], [0, "22305c", 1.0], [1, "38b6ff", 1.0], [1, "4edba6", 1.0], [1, "ffd02e", 1.0]]
## Paint rows (slot, own color as hex, finish) for the awning.
const AWNING_ROWS: Array = [[0, "f0353d", 1.0], [1, "f2b132", 0.6]]


## The ids this file builds.
static func ids() -> Array[String]:
	var out: Array[String] = ["signpost", "wall_awning"]
	for k: String in POSTER_PICTURE:
		out.append(k)
	for k2: String in NEON:
		out.append(k2)
	return out


## Same shape as the theme builders: build(id, style, params). Null for an id
## this file does not know.
static func build(model_id: String, _style: ModelStyle, params: Dictionary) -> ModelResult:
	if model_id == "signpost":
		return _signpost(params)
	if model_id == "wall_awning":
		var res: ModelResult = _awning()
		PaintRides.apply_rows(res, AWNING_ROWS)
		return res
	if POSTER_PICTURE.has(model_id):
		return _poster(str(params.get("picture", POSTER_PICTURE[model_id])))
	if NEON.has(model_id):
		return _neon(model_id)
	return null


# ---------------------------------------------------------------- helpers

static func _poly(kit: MeshKit, pts: Array, pos: Vector3, t: float, col: Color) -> void:
	var o: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		o.append(p)
	GentleUtil.flat_shape(kit, o, pos, Vector3(0.0, 0.0, 1.0), t, col)


static func _rect(kit: MeshKit, cx: float, cy: float, hw: float, hh: float, z: float, t: float, col: Color, roll: float = 0.0) -> void:
	kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), roll), Vector3(cx, cy, z + t * 0.5)), Vector3(hw, hh, t * 0.5), col, 0.0)


static func _disc(kit: MeshKit, cx: float, cy: float, r: float, z: float, t: float, col: Color, sides: int = 12) -> void:
	kit.cylinder(Vector3(cx, cy, z), Vector3(cx, cy, z + t), r, r, sides, col, true, false)


static func _line(kit: MeshKit, a: Vector2, b: Vector2, hw: float, z: float, t: float, col: Color) -> void:
	var d: Vector2 = b - a
	_rect(kit, (a.x + b.x) * 0.5, (a.y + b.y) * 0.5, d.length() * 0.5, hw, z, t, col, d.angle())


static func _star_flat(kit: MeshKit, c: Vector2, r: float, z: float, t: float, col: Color) -> void:
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(c.x, c.y, z)), r, t, col)


# ----------------------------------------------------------------- posters

static func _poster(picture: String) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var cy: float = 1.5
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, cy, W + 0.02)), Vector3(0.8, 1.05, 0.02), K.mt("trunk_dark"), 0.0)
	var bg: String = _poster_bg(picture)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, cy, W + 0.045)), Vector3(0.72, 0.97, 0.01), K.mt(bg), 0.0)
	var pic: MeshKit = MeshKit.new()
	var z: float = W + 0.055
	match picture:
		"coaster":
			_pic_coaster(pic, z)
		"balloon":
			_pic_balloon(pic, z)
		"clown":
			_pic_clown(pic, z)
		"popcorn":
			_pic_popcorn(pic, z)
		"moon":
			_pic_moon(pic, z)
		"ship":
			_pic_ship(pic, z)
		"cactus":
			_pic_cactus(pic, z)
		"palm":
			_pic_palm(pic, z)
		"castle":
			_pic_castle(pic, z)
		"ghost":
			_pic_ghost(pic, z)
		_:
			_pic_lollipop(pic, z)
	pic.transform_from(0, Transform3D(Basis.IDENTITY, Vector3(0.0, cy, 0.0)))
	kit.append_kit(pic, Transform3D.IDENTITY)
	# Two small pins at the top corners.
	for sx: float in [-0.62, 0.62]:
		kit.sphere(Vector3(sx, cy + 0.9, W + 0.07), 0.05, K.me("gold"), 5, 3, true)
	return ContentUtil.finish(result, kit)


static func _poster_bg(picture: String) -> String:
	match picture:
		"coaster":
			return "#8FD8FF"
		"balloon":
			return "#FFE6A8"
		"clown":
			return "#C9B5FF"
		"popcorn":
			return "#FFB3C7"
		"moon":
			return "navy"
		"ship":
			return "#7FDDE0"
		"cactus":
			return "#FFC27A"
		"palm":
			return "#BFF0D8"
		"castle":
			return "#A8D8FF"
		"ghost":
			return "#4A3A7A"
	return "#FFC2D9"


static func _pic_coaster(k: MeshKit, z: float) -> void:
	_disc(k, 0.42, 0.72, 0.16, z, 0.01, K.mt("yellow"))
	_rect(k, 0.0, -0.85, 0.72, 0.12, z, 0.01, K.mt("leaf_mid"))
	var pts: Array[Vector2] = [Vector2(-0.68, -0.2), Vector2(-0.42, 0.3), Vector2(-0.2, 0.42), Vector2(0.0, 0.0), Vector2(0.22, -0.3), Vector2(0.45, 0.2), Vector2(0.68, 0.45)]
	for i: int in pts.size() - 1:
		_line(k, pts[i], pts[i + 1], 0.035, z + 0.01, 0.015, K.mt("red"))
	for p: Vector2 in [pts[1], pts[3], pts[5], pts[0], pts[6]]:
		_rect(k, p.x, (p.y - 0.75) * 0.5, 0.012, (p.y + 0.75) * 0.5, z + 0.005, 0.01, K.mt("navy"))
	_rect(k, -0.3, 0.38, 0.1, 0.06, z + 0.02, 0.02, K.mt("yellow"), 0.9)
	_rect(k, -0.18, 0.45, 0.1, 0.06, z + 0.02, 0.02, K.mt("sky"), 0.6)


static func _pic_balloon(k: MeshKit, z: float) -> void:
	var cols: Array[String] = ["red", "sky", "mint"]
	var xs: Array[float] = [-0.34, 0.0, 0.34]
	var ys: Array[float] = [0.35, 0.5, 0.3]
	for i: int in 3:
		k.sphere(Vector3(xs[i], ys[i], z + 0.04), 0.27, K.mt(cols[i]), 9, 6, true, Vector3(1.0, 1.2, 0.18))
		_poly(k, [Vector2(xs[i] - 0.05, ys[i] - 0.33), Vector2(xs[i] + 0.05, ys[i] - 0.33), Vector2(xs[i], ys[i] - 0.25)], Vector3(0.0, 0.0, z + 0.01), 0.02, K.mt(cols[i]))
		_line(k, Vector2(xs[i], ys[i] - 0.33), Vector2(0.0, -0.65), 0.008, z + 0.01, 0.01, K.mt("navy"))
	_disc(k, 0.0, -0.7, 0.07, z, 0.02, K.mt("coral"), 8)
	_rect(k, 0.0, -0.88, 0.5, 0.06, z, 0.01, K.mt("leaf_mid"))


static func _pic_clown(k: MeshKit, z: float) -> void:
	_disc(k, -0.3, 0.1, 0.17, z, 0.02, K.mt("orange"), 8)
	_disc(k, 0.3, 0.1, 0.17, z, 0.02, K.mt("orange"), 8)
	_disc(k, 0.0, 0.0, 0.42, z + 0.01, 0.02, K.mt("warm_white"), 14)
	_poly(k, [Vector2(-0.3, 0.3), Vector2(0.3, 0.3), Vector2(0.0, 0.85)], Vector3(0.0, 0.0, z + 0.02), 0.02, K.mt("royal"))
	_disc(k, 0.0, 0.88, 0.09, z + 0.02, 0.02, K.mt("red"), 8)
	_disc(k, 0.0, -0.02, 0.1, z + 0.03, 0.03, K.mt("red"), 8)
	for sx: float in [-0.17, 0.17]:
		_disc(k, sx, 0.15, 0.06, z + 0.03, 0.02, K.mt("navy"), 6)
		_disc(k, sx * 1.5, -0.12, 0.08, z + 0.03, 0.01, K.mt("hot_pink"), 8)
	for i: int in 5:
		var a: float = PI * (1.15 + 0.17 * float(i))
		_rect(k, cos(a) * 0.2, -0.15 + sin(a) * 0.14, 0.04, 0.02, z + 0.03, 0.02, K.mt("red"), a + PI * 0.5)
	_poly(k, [Vector2(-0.22, -0.55), Vector2(0.0, -0.45), Vector2(0.22, -0.55), Vector2(0.22, -0.72), Vector2(0.0, -0.62), Vector2(-0.22, -0.72)], Vector3(0.0, 0.0, z + 0.02), 0.02, K.mt("sky"))


static func _pic_popcorn(k: MeshKit, z: float) -> void:
	_poly(k, [Vector2(-0.36, 0.0), Vector2(0.36, 0.0), Vector2(0.22, -0.8), Vector2(-0.22, -0.8)], Vector3(0.0, 0.0, z + 0.01), 0.02, K.mt("red"))
	for sx: float in [-0.2, 0.0, 0.2]:
		_poly(k, [Vector2(sx - 0.05, -0.0), Vector2(sx + 0.05, 0.0), Vector2(sx * 0.62 + 0.03, -0.8), Vector2(sx * 0.62 - 0.03, -0.8)], Vector3(0.0, 0.0, z + 0.03), 0.01, K.mt("warm_white"))
	var pf: Array[Vector3] = [Vector3(-0.3, 0.1, 0.17), Vector3(-0.1, 0.2, 0.19), Vector3(0.12, 0.15, 0.18), Vector3(0.32, 0.08, 0.16), Vector3(-0.2, 0.38, 0.17), Vector3(0.05, 0.42, 0.2), Vector3(0.25, 0.34, 0.16), Vector3(-0.05, 0.62, 0.17)]
	for i: int in pf.size():
		k.sphere(Vector3(pf[i].x, pf[i].y, z + 0.04), pf[i].z, K.mt("warm_white" if i % 3 != 0 else "yellow"), 6, 4, true, Vector3(1.0, 1.0, 0.3))


static func _pic_moon(k: MeshKit, z: float) -> void:
	_disc(k, -0.05, 0.25, 0.42, z, 0.015, K.mt("yellow"), 16)
	_disc(k, 0.15, 0.35, 0.38, z + 0.015, 0.015, K.mt("navy"), 16)
	var sp: Array[Vector3] = [Vector3(0.35, 0.65, 0.1), Vector3(-0.45, -0.3, 0.08), Vector3(0.1, -0.55, 0.12), Vector3(0.5, -0.05, 0.07), Vector3(-0.2, 0.75, 0.06)]
	for s: Vector3 in sp:
		_star_flat(k, Vector2(s.x, s.y), s.z, z + 0.01, 0.015, K.mt("warm_white"))
	_disc(k, -0.45, 0.45, 0.05, z, 0.01, K.mt("warm_white"), 6)
	_rect(k, 0.0, -0.85, 0.7, 0.1, z, 0.012, K.mt("royal"))


static func _pic_ship(k: MeshKit, z: float) -> void:
	_disc(k, 0.45, 0.7, 0.15, z, 0.01, K.mt("yellow"))
	_rect(k, 0.0, -0.7, 0.72, 0.25, z, 0.015, K.mt("royal"))
	for i: int in 5:
		_disc(k, -0.56 + 0.28 * float(i), -0.46, 0.09, z + 0.005, 0.01, K.mt("royal"), 8)
	_poly(k, [Vector2(-0.5, -0.15), Vector2(0.5, -0.15), Vector2(0.32, -0.5), Vector2(-0.32, -0.5)], Vector3(0.0, 0.0, z + 0.02), 0.02, K.mt("trunk"))
	_rect(k, 0.0, 0.2, 0.025, 0.55, z + 0.02, 0.02, K.mt("trunk_dark"))
	_poly(k, [Vector2(0.04, 0.55), Vector2(0.4, 0.0), Vector2(0.04, 0.0)], Vector3(0.0, 0.0, z + 0.03), 0.015, K.mt("warm_white"))
	_poly(k, [Vector2(-0.04, 0.45), Vector2(-0.36, -0.05), Vector2(-0.04, -0.05)], Vector3(0.0, 0.0, z + 0.03), 0.015, K.mt("warm_white"))
	_poly(k, [Vector2(0.0, 0.8), Vector2(0.24, 0.72), Vector2(0.0, 0.64)], Vector3(0.0, 0.0, z + 0.03), 0.015, K.mt("red"))
	_disc(k, 0.0, -0.3, 0.06, z + 0.04, 0.01, K.mt("warm_white"), 6)


static func _pic_cactus(k: MeshKit, z: float) -> void:
	_disc(k, -0.35, 0.55, 0.2, z, 0.01, K.mt("yellow"), 14)
	_rect(k, 0.0, -0.75, 0.72, 0.2, z, 0.012, K.mt("stone_warm"))
	_rect(k, 0.0, -0.1, 0.1, 0.55, z + 0.01, 0.02, K.mt("leaf"))
	_rect(k, -0.22, 0.05, 0.12, 0.05, z + 0.01, 0.02, K.mt("leaf"))
	_rect(k, -0.3, 0.2, 0.05, 0.15, z + 0.01, 0.02, K.mt("leaf"))
	_rect(k, 0.22, -0.1, 0.12, 0.05, z + 0.01, 0.02, K.mt("leaf"))
	_rect(k, 0.3, 0.05, 0.05, 0.15, z + 0.01, 0.02, K.mt("leaf"))
	_disc(k, 0.0, 0.46, 0.1, z + 0.01, 0.02, K.mt("leaf"), 8)
	_star_flat(k, Vector2(0.4, 0.62), 0.2, z + 0.01, 0.02, K.mt("gold"))
	_disc(k, 0.4, 0.62, 0.05, z + 0.03, 0.01, K.mt("orange"), 6)


static func _pic_palm(k: MeshKit, z: float) -> void:
	_disc(k, 0.4, 0.62, 0.17, z, 0.01, K.mt("yellow"), 14)
	_rect(k, 0.0, -0.8, 0.72, 0.15, z, 0.012, K.mt("stone_warm"))
	_line(k, Vector2(-0.05, -0.7), Vector2(0.05, 0.1), 0.05, z + 0.01, 0.02, K.mt("trunk"))
	for i: int in 5:
		var a: float = PI * (0.15 + 0.17 * float(i))
		var tip: Vector2 = Vector2(0.05 + cos(a) * 0.5, 0.1 + sin(a) * 0.35 - (0.1 if i == 0 or i == 4 else 0.0))
		_line(k, Vector2(0.05, 0.1), tip, 0.06, z + 0.02, 0.015, K.mt("leaf" if i % 2 == 0 else "leaf_mid"))
	_disc(k, 0.0, 0.05, 0.07, z + 0.03, 0.02, K.mt("trunk_dark"), 6)


static func _pic_castle(k: MeshKit, z: float) -> void:
	_rect(k, 0.0, -0.8, 0.72, 0.12, z, 0.012, K.mt("leaf_mid"))
	_rect(k, 0.0, -0.3, 0.5, 0.4, z + 0.01, 0.02, K.mt("stone_warm"))
	for sx: float in [-0.5, 0.5]:
		_rect(k, sx, 0.0, 0.14, 0.62, z + 0.015, 0.02, K.mt("stone"))
		_poly(k, [Vector2(sx - 0.2, 0.55), Vector2(sx + 0.2, 0.55), Vector2(sx, 0.95)], Vector3(0.0, 0.0, z + 0.02), 0.02, K.mt("red"))
	for i: int in 3:
		_rect(k, -0.3 + 0.3 * float(i), 0.2, 0.08, 0.06, z + 0.015, 0.02, K.mt("stone_warm"))
	_poly(k, [Vector2(-0.14, -0.7), Vector2(0.14, -0.7), Vector2(0.14, -0.3), Vector2(0.0, -0.15), Vector2(-0.14, -0.3)], Vector3(0.0, 0.0, z + 0.03), 0.01, K.mt("trunk_dark"))
	_rect(k, 0.5, 0.85, 0.01, 0.1, z + 0.03, 0.01, K.mt("navy"))
	_poly(k, [Vector2(0.51, 0.95), Vector2(0.7, 0.88), Vector2(0.51, 0.8)], Vector3(0.0, 0.0, z + 0.03), 0.01, K.mt("yellow"))


static func _pic_ghost(k: MeshKit, z: float) -> void:
	_disc(k, 0.0, 0.2, 0.38, z, 0.02, K.mt("warm_white"), 14)
	_rect(k, 0.0, -0.18, 0.38, 0.4, z, 0.02, K.mt("warm_white"))
	for i: int in 4:
		_disc(k, -0.28 + 0.19 * float(i), -0.58, 0.095, z, 0.02, K.mt("warm_white"), 8)
	for sx: float in [-0.14, 0.14]:
		_disc(k, sx, 0.25, 0.07, z + 0.02, 0.01, K.mt("navy"), 8)
	_disc(k, 0.0, 0.05, 0.08, z + 0.02, 0.01, K.mt("navy"), 8)
	_star_flat(k, Vector2(-0.5, 0.7), 0.1, z, 0.01, K.mt("yellow"))
	_star_flat(k, Vector2(0.5, 0.55), 0.08, z, 0.01, K.mt("yellow"))
	_disc(k, 0.5, -0.7, 0.1, z, 0.01, K.mt("orange"), 8)


static func _pic_lollipop(k: MeshKit, z: float) -> void:
	_rect(k, 0.0, -0.45, 0.03, 0.45, z, 0.015, K.mt("warm_white"))
	_disc(k, 0.0, 0.2, 0.5, z, 0.015, K.mt("magenta"), 16)
	_disc(k, 0.0, 0.2, 0.38, z + 0.015, 0.01, K.mt("warm_white"), 16)
	_disc(k, 0.0, 0.2, 0.26, z + 0.025, 0.01, K.mt("sky"), 14)
	_disc(k, 0.0, 0.2, 0.14, z + 0.035, 0.01, K.mt("yellow"), 12)
	for sx: float in [-0.5, 0.5]:
		_poly(k, [Vector2(sx - 0.1, -0.75), Vector2(sx, -0.65), Vector2(sx + 0.1, -0.75), Vector2(sx, -0.85)], Vector3(0.0, 0.0, z), 0.012, K.mt("mint"))


# ----------------------------------------------------------------- awning

## A striped awning over a door: 3.2 wide, sloping out 1.1 from the wall at 2.9
## down to 2.45 at the front, with a brace each side. Stripes are slot 0 (red,
## the other stripe is warm white), the frame is slot 1 (gold).
static func _awning() -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	kit.awning(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.9, W + 0.02)), 3.2, 1.1, 0.45, 8, K.mt("red"), K.mt("warm_white"))
	var frame: Color = K.me("gold")
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.93, W + 0.04)), Vector3(1.64, 0.06, 0.04), frame, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.45, W + 1.12)), Vector3(1.62, 0.04, 0.03), frame, 0.0)
	for sx: float in [-1.55, 1.55]:
		K.tube(kit, Vector3(sx, 2.9, W + 0.04), Vector3(sx, 2.45, W + 1.1), 0.035, 0.035, frame, 5, true)
		K.tube(kit, Vector3(sx, 1.9, W + 0.03), Vector3(sx, 2.7, W + 0.9), 0.03, 0.03, frame, 5, true)
	for i: int in 9:
		var x: float = -1.6 + 0.4 * float(i)
		kit.sphere(Vector3(x, 2.43, W + 1.13), 0.05, K.mt("warm_white" if i % 2 == 0 else "red"), 5, 3, true)
	result.lights = []
	return ContentUtil.finish(result, kit)


# ------------------------------------------------------------------- neon

## The board: 3.4 wide (a wall piece is 4 with a 0.3 rim each side) and 2.6
## tall, centered at y = 1.5. Tube radius 0.08.
## Paint: slot 0 is the matte navy backing board.
const NEON_ROWS: Array = [[0, "22305c", 1.0]]
const NEON_HALF: Vector2 = Vector2(1.7, 1.3)
const NEON_CY: float = 1.5
const TUBE_R: float = 0.08


static func _neon_col(hex: String) -> Color:
	return ModelStyle.neon(ModelStyle.hex_lin(hex))


static func _neon(model_id: String) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var spec: Array = NEON[model_id]
	var kit: MeshKit = MeshKit.new()
	# Backing plate, a gold rim and four stand offs, all matte or metal.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, NEON_CY, W + 0.03)), Vector3(NEON_HALF.x, NEON_HALF.y, 0.03), K.mt("navy"), 0.0)
	var rim: Color = K.me("gold")
	for sy: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, NEON_CY + sy * (NEON_HALF.y + 0.04), W + 0.05)), Vector3(NEON_HALF.x + 0.08, 0.05, 0.05), rim, 0.0)
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * (NEON_HALF.x + 0.04), NEON_CY, W + 0.05)), Vector3(0.05, NEON_HALF.y + 0.08, 0.05), rim, 0.0)
	for p: Vector2 in [Vector2(-1.4, 0.4), Vector2(1.4, 0.4), Vector2(-1.4, 2.6), Vector2(1.4, 2.6)]:
		kit.cylinder(Vector3(p.x, p.y, W + 0.06), Vector3(p.x, p.y, W + 0.14), 0.05, 0.05, 5, rim, true, false)
	var cols: Array[Color] = [_neon_col(str(spec[1])), _neon_col(str(spec[2]))]
	for path: Variant in _neon_paths(str(spec[0])):
		var row: Array = path as Array
		var pts: Array[Vector2] = []
		for q: Variant in row[0]:
			pts.append((q as Vector2) * 1.8 + Vector2(0.0, NEON_CY - 1.8 * 1.6))
		_tube_path(kit, pts, bool(row[1]), cols[int(row[2])], W + 0.14, TUBE_R)
	result.lights = [Vector3(0.0, NEON_CY, W + 0.8)]
	ContentUtil.finish(result, kit)
	PaintRides.apply_rows(result, NEON_ROWS)
	return result


## Tube rows for a neon shape, drawn around (0, 1.6) at half size (the builder
## scales them up): each is [points, closed, color index 0 or 1].
static func _neon_paths(shape: String) -> Array:
	var c: Vector2 = Vector2(0.0, 1.6)
	var out: Array = []
	match shape:
		"star":
			out.append([_star_pts(c, 0.62, 0.27), true, 1])
			out.append([_star_pts(c, 0.36, 0.16), true, 0])
		"arrow":
			out.append([[c + Vector2(-0.62, 0.0), c + Vector2(0.5, 0.0)], false, 0])
			out.append([[c + Vector2(0.1, 0.4), c + Vector2(0.62, 0.0), c + Vector2(0.1, -0.4)], false, 1])
		"heart":
			var outer: Array[Vector2] = _heart_pts(c + Vector2(0.0, 0.0), 0.68, 22)
			out.append([outer, true, 0])
			out.append([_heart_pts(c + Vector2(0.0, 0.02), 0.34, 14), true, 1])
		"bolt":
			out.append([[c + Vector2(0.15, 0.7), c + Vector2(-0.35, -0.05), c + Vector2(0.0, -0.05), c + Vector2(-0.15, -0.7), c + Vector2(0.4, 0.1), c + Vector2(0.05, 0.1)], true, 0])
		"rocket":
			var body: Array[Vector2] = []
			for i2: int in 7:
				var a2: float = PI * float(i2) / 6.0
				body.append(c + Vector2(0.3 * cos(a2), 0.3 + 0.45 * sin(a2)))
			body.append(c + Vector2(-0.3, -0.3))
			body.append(c + Vector2(0.3, -0.3))
			out.append([body, true, 0])
			out.append([[c + Vector2(-0.3, -0.05), c + Vector2(-0.55, -0.4), c + Vector2(-0.3, -0.3)], false, 0])
			out.append([[c + Vector2(0.3, -0.05), c + Vector2(0.55, -0.4), c + Vector2(0.3, -0.3)], false, 0])
			var win: Array[Vector2] = []
			for i3: int in 6:
				var a3: float = TAU * float(i3) / 6.0
				win.append(c + Vector2(cos(a3) * 0.12, 0.3 + sin(a3) * 0.12))
			out.append([win, true, 1])
			out.append([[c + Vector2(-0.16, -0.36), c + Vector2(0.0, -0.78), c + Vector2(0.16, -0.36)], false, 1])
		"icecream":
			out.append([[c + Vector2(-0.32, -0.02), c + Vector2(0.0, -0.78), c + Vector2(0.32, -0.02)], true, 1])
			out.append([[c + Vector2(-0.16, -0.3), c + Vector2(0.16, -0.3)], false, 1])
			var sc: Array[Vector2] = []
			for i4: int in 11:
				var a4: float = PI * float(i4) / 10.0
				sc.append(c + Vector2(0.38 * cos(a4), 0.52 * sin(a4)))
			out.append([sc, false, 0])
			out.append([[c + Vector2(-0.38, 0.0), c + Vector2(0.38, 0.0)], false, 0])
			out.append([[c + Vector2(0.0, 0.52), c + Vector2(0.0, 0.7)], false, 0])
		"note":
			var hd: Array[Vector2] = []
			for i5: int in 10:
				var a5: float = TAU * float(i5) / 10.0
				hd.append(c + Vector2(-0.2 + cos(a5) * 0.22, -0.45 + sin(a5) * 0.15))
			out.append([hd, true, 0])
			out.append([[c + Vector2(0.02, -0.45), c + Vector2(0.02, 0.6)], false, 1])
			out.append([[c + Vector2(0.02, 0.6), c + Vector2(0.17, 0.45), c + Vector2(0.4, 0.35), c + Vector2(0.32, 0.08)], false, 1])
	return out


static func _star_pts(c: Vector2, ro: float, ri: float) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for i: int in 10:
		var a: float = PI * 0.5 + PI * float(i) / 5.0
		var r: float = ro if i % 2 == 0 else ri
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


## A round heart: two lobes and a point, n points around.
static func _heart_pts(c: Vector2, size: float, n: int) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for i: int in n:
		var t: float = TAU * float(i) / float(n)
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		pts.append(c + Vector2(x, y) * (size / 16.0) + Vector2(0.0, 0.08))
	return pts


static func _tube_path(kit: MeshKit, pts: Array[Vector2], closed: bool, col: Color, z: float, r: float) -> void:
	var n: int = pts.size()
	var segs: int = n if closed else n - 1
	for i: int in segs:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		kit.cylinder(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), r, r, 4, col, false, false)
	for p: Vector2 in pts:
		kit.sphere(Vector3(p.x, p.y, z), r, col, 4, 2, true)


# --------------------------------------------------------------- signpost

static func _signpost(params: Dictionary) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var angles: Array[float] = [0.0, 2.1, 4.2]
	var given: Variant = params.get("angles")
	if given is Array:
		for i: int in mini((given as Array).size(), 3):
			angles[i] = float((given as Array)[i])
	# A striped post on a round foot, with a gold cap.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.36, 0.0), Vector2(0.3, 0.14), Vector2(0.12, 0.3), Vector2(0.0, 0.3)]), 8, K.mt("navy"), true)
	for k: int in 6:
		var y0: float = 0.3 + 0.45 * float(k)
		kit.cylinder(Vector3(0.0, y0, 0.0), Vector3(0.0, y0 + 0.45, 0.0), 0.085, 0.085, 8, K.mt("coral" if k % 2 == 0 else "warm_white"), false, true)
	kit.sphere(Vector3(0.0, 3.05, 0.0), 0.15, K.me("gold"), 7, 5, true)
	var cols: Array[String] = ["sky", "mint", "yellow"]
	var symbols: Array[String] = ["star", "drop", "wheel"]
	var ys: Array[float] = [2.7, 2.2, 1.7]
	for i2: int in 3:
		var arrow: MeshKit = MeshKit.new()
		_arrow_board(arrow, cols[i2], symbols[i2])
		# The board is built along +X; turn it so +X points along the angle
		# (cos a, 0, sin a): a turn of -a about Y.
		kit.append_kit(arrow, Transform3D(Basis(Vector3.UP, -angles[i2]), Vector3(0.0, ys[i2], 0.0)))
	ContentUtil.finish(result, kit)
	PaintRides.apply_rows(result, SIGNPOST_ROWS)
	return result


## One arrow board 1.3 long, 0.5 high, pointing along +X, with a pale field on
## both faces and a small colored symbol on it: star, drop or wheel.
static func _arrow_board(kit: MeshKit, color_key: String, symbol: String) -> void:
	var outline: Array[Vector2] = [Vector2(0.15, -0.25), Vector2(0.95, -0.25), Vector2(1.3, 0.0), Vector2(0.95, 0.25), Vector2(0.15, 0.25)]
	var o: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline:
		o.append(p)
	for side: float in [-1.0, 1.0]:
		GentleUtil.flat_shape(kit, o, Vector3(0.0, 0.0, 0.06 * side), Vector3(0.0, 0.0, side), 0.02, K.mt(color_key))
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.55, 0.0, 0.0)), Vector3(0.4, 0.25, 0.05), K.mt(color_key), 0.0)
	for side2: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.52, 0.0, 0.075 * side2)), Vector3(0.33, 0.16, 0.012), K.gl("warm_white"), 0.0)
		var sym: MeshKit = MeshKit.new()
		_symbol(sym, symbol)
		# Face -Z: turned half a turn about Y, so it reads the right way round
		# from that side.
		var turn: Basis = Basis.IDENTITY if side2 > 0.0 else Basis(Vector3.UP, PI)
		kit.append_kit(sym, Transform3D(turn, Vector3(0.52, 0.0, 0.09 * side2)))
	kit.sphere(Vector3(0.0, 0.0, 0.0), 0.12, K.me("gold"), 6, 4, true)


## A symbol about 0.24 across, facing +Z, centered on the origin.
static func _symbol(kit: MeshKit, symbol: String) -> void:
	match symbol:
		"star":
			_star_flat(kit, Vector2.ZERO, 0.13, 0.0, 0.015, K.mt("magenta"))
		"drop":
			var pts: Array = [Vector2(0.0, 0.14), Vector2(0.09, -0.02), Vector2(0.1, -0.07), Vector2(0.06, -0.12), Vector2(0.0, -0.14), Vector2(-0.06, -0.12), Vector2(-0.1, -0.07), Vector2(-0.09, -0.02)]
			_poly(kit, pts, Vector3.ZERO, 0.015, K.mt("royal"))
		_:
			kit.cylinder(Vector3.ZERO, Vector3(0.0, 0.0, 0.015), 0.13, 0.13, 10, K.mt("violet"), true, false)
			kit.cylinder(Vector3(0.0, 0.0, 0.015), Vector3(0.0, 0.0, 0.03), 0.09, 0.09, 10, K.mt("warm_white"), true, false)
			for a: int in 3:
				_rect(kit, 0.0, 0.0, 0.1, 0.012, 0.015, 0.02, K.mt("violet"), PI * float(a) / 3.0)


## Model params for a signpost that stands on a path tile and is turned by yaw
## (the Basis(UP, yaw) the path view gives the item). rides: the entries of
## Signposts.nearest_rides(), each with "to" (a unit Vector2 in tile
## coordinates: x east, y south). The angles are rounded to 15 degrees so the
## model cache holds at most 24 values per arrow. An arrow with no ride (or a
## ride on the same tile) keeps its default angle. Pure.
static func signpost_params(rides: Array, yaw: float) -> Dictionary:
	var angles: Array[float] = [0.0, 2.1, 4.2]
	for i: int in mini(rides.size(), 3):
		var to: Vector2 = (rides[i] as Dictionary).get("to", Vector2.ZERO)
		if to.length() < 0.5:
			continue
		# Basis(UP, yaw) turns the model angle a to a - yaw in the (x, z) plane.
		var world: float = atan2(to.y, to.x)
		var step: float = deg_to_rad(15.0)
		angles[i] = snappedf(wrapf(world + yaw, 0.0, TAU), step)
	return {"angles": angles}
