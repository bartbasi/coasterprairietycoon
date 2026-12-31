# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The chalkboard of today's special (docs/design/FEATURES.md, F22): a
## standing board in a wooden frame by the counter, with the stall's own item
## drawn on it in chalk and a gold star on top that glows at night. It is the
## model extra "special_board", one mesh in model space, built only when the
## model parameter "special_board" asks for it (the view does, on a worker,
## for the special's stall alone). Plain stall models have no board.
##
## The chalk drawing is the stall's own hero, the giant item on its roof,
## pressed flat onto the board in pale chalk colors. stall.gd keeps a copy of
## the hero before the roof is finished (hero()), and apply() builds the board
## once the rest of the model, the second counter included, is known, so it
## stands where nothing else does.

## The stalls that can be the special: every food and drink stall.
const IDS: Array[String] = [
	"burger_stall", "candy_apple_stall", "chicken_stall", "coffee_stall", "cotton_candy_stall",
	"donut_stall", "fries_stall", "hot_chocolate_stall", "hotdog_stall", "ice_cream_stall",
	"lemonade_stall", "noodle_stall", "pizza_stall", "popcorn_stall", "pretzel_stall",
	"soft_drink_stall", "taco_stall",
]

## The board's size: the panel and its frame, in meters.
const W: float = 0.8
const H: float = 0.8
## The panel's foot stands this high, and it leans back this far (radians).
const FOOT: float = 0.25
const LEAN: float = 0.14
## How far behind the panel the back legs stand.
const BACK: float = 0.12
## Where the board may stand, model space (front is +Z, the tile is 4 by 4 m):
## in the strip between the counter and the front edge of the tile, beside
## the counter's middle so the guests at it can still reach it. The right side
## first (the menu board of most stalls stands at the front left). Tried in
## order, the first free one wins.
const SPOTS: Array[Vector3] = [
	Vector3(1.4, 0.0, 1.9), Vector3(-1.4, 0.0, 1.9),
	Vector3(1.2, 0.0, 1.9), Vector3(-1.2, 0.0, 1.9),
	Vector3(1.0, 0.0, 1.9), Vector3(-1.0, 0.0, 1.9),
	Vector3(0.9, 0.0, 1.9), Vector3(-0.9, 0.0, 1.9),
]
## Parts of the model lower than this (floor plates) are never in the way.
const NEED_LO: float = 0.12

const WOOD: String = "#9A6236"
const WOOD_DARK: String = "#6E4325"
const SLATE: String = "#1F4A41"
const CHALK: String = "#F4F1E6"
const STAR: String = "#FFD02E"
## The star's outer radius, and the smaller one for a stall with little room.
const STAR_R: float = 0.28
const STAR_R_SMALL: float = 0.2
## The board's looks, tried in this order (board()).
const LOOKS: Array[String] = ["balloon", "star", "small"]
## Where the star balloon floats, from the board's foot: over the path in
## front of the stall, high over the guests' heads. The board stands on the
## stall's tile; only the balloon floats past its edge.
const BALLOON: Vector3 = Vector3(0.0, 3.5, 0.8)
const BALLOON_R: float = 0.4
## The balloon colors to choose from (balloon_color()).
const BALLOONS: Array[String] = ["#F0353F", "#38B6FF", "#E83E9C"]


## The hero triangles of a stall kit: those from the "booth_verts" mark on
## that stand on the roof. Call before the roof's hero is changed. Returns an
## empty kit when there is no mark.
static func hero(kit: MeshKit) -> MeshKit:
	var out: MeshKit = MeshKit.new()
	if not kit.has_meta("booth_verts") or not kit.has_meta("booth_top"):
		return out
	var keep: int = int(kit.get_meta("booth_verts"))
	var top: float = float(kit.get_meta("booth_top"))
	for i: int in range(keep, kit.verts.size() - 2, 3):
		if minf(kit.verts[i].y, minf(kit.verts[i + 1].y, kit.verts[i + 2].y)) < top - 0.02:
			continue
		for j: int in 3:
			out.verts.append(kit.verts[i + j])
			out.norms.append(kit.norms[i + j])
			out.cols.append(kit.cols[i + j])
	out.set_meta("top", top)
	return out


## Adds "special_board" to a food or drink stall's model. hero_kit is from
## hero(). first is the first of LOOKS to try ("star" leaves the balloon out).
## Safe to call on any model; it does nothing for other ids.
static func apply(model_id: String, res: ModelResult, hero_kit: MeshKit, first: String = "balloon") -> void:
	if res == null or res.mesh == null or not IDS.has(model_id) or hero_kit == null:
		return
	# The balloon first; where its string would touch something, a big star
	# on the board, then a smaller one (under hanging lanterns).
	var col: Color = balloon_color(model_id)
	var kit: MeshKit = null
	var at: Transform3D = Transform3D.IDENTITY
	var look: String = ""
	var from: int = maxi(LOOKS.find(first), 0)
	for try: String in LOOKS.slice(from):
		kit = MeshKit.new()
		board(kit, hero_kit, try, col)
		var found: Variant = spot(res, _pieces(kit))
		if found != null:
			at = found
			look = try
			break
		at = _at(SPOTS[0])
		look = try
	kit.transform_from(0, at)
	res.extras["special_board"] = {"mesh": kit.build(false), "parts": [], "at": at, "look": look}


## Where the board stands in model space: the first spot of SPOTS where no
## triangle of the model, its moving parts or its extras comes into the
## board (own, boxes around its pieces at the origin, from _pieces()). null
## if none is free.
static func spot(res: ModelResult, own: Array[AABB]) -> Variant:
	# Only what is near some spot can be in the way.
	var near: AABB = AABB()
	for p: Vector3 in SPOTS:
		for piece: AABB in own:
			near = (_at(p) * piece) if near.size == Vector3.ZERO else near.merge(_at(p) * piece)
	var boxes: Array[AABB] = []
	for b: AABB in _boxes(res):
		if b.intersects(near):
			boxes.append(b)
	for p2: Vector3 in SPOTS:
		if _free(_at(p2), own, boxes):
			return _at(p2)
	return null


static func _free(at: Transform3D, own: Array[AABB], all: Array[AABB]) -> bool:
	var whole: AABB = at * own[0]
	for piece: AABB in own:
		whole = whole.merge(at * piece)
	var boxes: Array[AABB] = []
	for b: AABB in all:
		if b.intersects(whole):
			boxes.append(b)
	for piece: AABB in own:
		var need: AABB = at * piece
		for b: AABB in boxes:
			if b.intersects(need):
				return false
	return true


## Boxes around runs of PIECE_TRIS triangles of a kit. The kit's shapes are
## added one by one, so each run is a few neighboring parts and its box is
## tight.
const PIECE_TRIS: int = 6


static func _pieces(kit: MeshKit) -> Array[AABB]:
	var out: Array[AABB] = []
	var n: int = PIECE_TRIS * 3
	for start: int in range(0, kit.verts.size(), n):
		var box: AABB = AABB(kit.verts[start], Vector3.ZERO)
		for i: int in range(start, mini(start + n, kit.verts.size())):
			box = box.expand(kit.verts[i])
		out.append(box)
	return out


## The board's place at spot p, square to the counter.
static func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)




## The bounding box of every triangle of the model, its parts and extras.
static func _boxes(res: ModelResult) -> Array[AABB]:
	var out: Array[AABB] = []
	_add_boxes(out, res.mesh, Transform3D.IDENTITY)
	for part: Dictionary in res.parts:
		if part.get("mesh") is ArrayMesh:
			_add_boxes(out, part["mesh"] as ArrayMesh, part.get("pivot", Transform3D.IDENTITY) as Transform3D)
	for name: String in res.extras:
		if name == "special_board":
			continue
		var e: Variant = res.extras[name]
		if e is Dictionary and (e as Dictionary).get("mesh") is ArrayMesh:
			_add_boxes(out, (e as Dictionary)["mesh"] as ArrayMesh, Transform3D.IDENTITY)
	return out


static func _add_boxes(out: Array[AABB], mesh: ArrayMesh, xf: Transform3D) -> void:
	# The triangle lists kept on a mesh built on a worker, else the mesh's own.
	var kept: Array = MeshKit.kept_lists(mesh)
	for s: int in (1 if not kept.is_empty() else mesh.get_surface_count()):
		var arrays: Array = []
		if not kept.is_empty():
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = kept[0]
		else:
			arrays = mesh.surface_get_arrays(s)
		# The server can give nothing usable back (see MeshKit.lists_of()).
		if arrays.size() != Mesh.ARRAY_MAX or not (arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		var count: int = idx.size() if not idx.is_empty() else v.size()
		for i: int in range(0, count - 2, 3):
			var a: Vector3 = xf * v[idx[i] if not idx.is_empty() else i]
			var b: Vector3 = xf * v[idx[i + 1] if not idx.is_empty() else i + 1]
			var c: Vector3 = xf * v[idx[i + 2] if not idx.is_empty() else i + 2]
			# Ground and floor plates are under NEED_LO and never in the way.
			if maxf(a.y, maxf(b.y, c.y)) < NEED_LO:
				continue
			var box: AABB = AABB(a, Vector3.ZERO).expand(b).expand(c)
			out.append(box)


## The board at the origin, front facing +Z, standing on y = 0.
## look is one of LOOKS: "balloon" (a balloon with a gold star on a string
## over the path), "star" (a big star on top) or "small" (a smaller star).
static func board(kit: MeshKit, hero_kit: MeshKit, look: String = "balloon", balloon: Color = Color(0.86, 0.04, 0.05)) -> void:
	var wood: Color = ModelStyle.gloss(ModelStyle.hex_lin(WOOD))
	var wood_dark: Color = ModelStyle.hex_lin(WOOD_DARK)
	var slate: Color = ModelStyle.hex_lin(SLATE)
	var chalk: Color = ModelStyle.hex_lin(CHALK)
	var hx: float = W * 0.5
	# The panel, built upright with its foot at the origin, then leaned back.
	var from: int = kit.verts.size()
	var f: float = 0.07
	# Frame: two stiles that run down to the ground as legs, two rails.
	for sx: float in [-1.0, 1.0]:
		kit.block(Vector3(sx * hx - f * 0.5 - f * 0.5 * sx, -FOOT / cos(LEAN), -0.035), Vector3(sx * hx + f * 0.5 - f * 0.5 * sx, H + 0.03, 0.035), wood, 0.012, 1)
	kit.block(Vector3(-hx, H - f, -0.03), Vector3(hx, H, 0.03), wood, 0.01, 1)
	kit.block(Vector3(-hx, 0.0, -0.03), Vector3(hx, f, 0.03), wood, 0.01, 1)
	# The slate, a little behind the frame's face.
	kit.block(Vector3(-hx + f, f, -0.02), Vector3(hx - f, H - f, 0.02), slate, 0.0)
	# A chalk line around the edge, and a wavy line under the drawing.
	var z_chalk: float = 0.024
	var e: float = 0.05
	var t: float = 0.016
	var x0: float = -hx + f + e
	var x1: float = hx - f - e
	var y0: float = f + e
	var y1: float = H - f - e
	_line(kit, Vector2(x0, y0), Vector2(x1, y0), t, z_chalk, chalk)
	_line(kit, Vector2(x0, y1), Vector2(x1, y1), t, z_chalk, chalk)
	_line(kit, Vector2(x0, y0), Vector2(x0, y1), t, z_chalk, chalk)
	_line(kit, Vector2(x1, y0), Vector2(x1, y1), t, z_chalk, chalk)
	var wave: int = 6
	for i: int in wave:
		var ax: float = lerpf(x0 + 0.1, x1 - 0.1, float(i) / float(wave))
		var bx: float = lerpf(x0 + 0.1, x1 - 0.1, float(i + 1) / float(wave))
		var ay: float = y0 + 0.11 + (0.02 if i % 2 == 0 else -0.02)
		var by: float = y0 + 0.11 + (-0.02 if i % 2 == 0 else 0.02)
		_line(kit, Vector2(ax, ay), Vector2(bx, by), t * 1.2, z_chalk, chalk)
	# Three dots under the wave, like a price that is too small to read.
	for i2: int in 3:
		var dx: float = (float(i2) - 1.0) * 0.09
		kit.block(Vector3(dx - 0.025, y0 + 0.02, z_chalk - 0.004), Vector3(dx + 0.025, y0 + 0.06, z_chalk + 0.004), chalk, 0.0)
	# The item, pressed flat onto the slate in chalk.
	_drawing(kit, hero_kit, Rect2(x0 + 0.04, y0 + 0.17, x1 - x0 - 0.08, y1 - y0 - 0.21), z_chalk, chalk)
	# The star on top: gold, glowing at night, on a white star a little bigger
	# so it shows against a yellow awning too. None when the balloon flies.
	if look != "balloon":
		var star_r: float = STAR_R if look == "star" else STAR_R_SMALL
		_star(kit, Vector3(0.0, H + star_r * 0.75, 0.0), star_r)
	kit.transform_from(from, Transform3D(Basis(Vector3.RIGHT, -LEAN), Vector3(0.0, FOOT, 0.0)))
	# The back legs and a bar that holds the two together.
	var top_y: float = FOOT + H * cos(LEAN) * 0.9
	var top_z: float = -H * sin(LEAN) * 0.9
	for sx2: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(sx2 * (hx - 0.05), 0.0, top_z - BACK)
		var head: Vector3 = Vector3(sx2 * (hx - 0.05), top_y, top_z - 0.03)
		kit.cylinder(foot, head, 0.025, 0.025, 5, wood_dark, true, false)
	var bar: Vector3 = Vector3(0.0, 0.0, top_z - BACK).lerp(Vector3(0.0, top_y, top_z - 0.03), 0.3)
	kit.cylinder(Vector3(-hx + 0.05, bar.y, bar.z), Vector3(hx - 0.05, bar.y, bar.z), 0.02, 0.02, 5, wood_dark, true, false)
	if look == "balloon":
		# Tied to the middle of the frame's top, up and out over the path, so
		# the string clears the awning in front of the counter.
		var tie: Vector3 = Vector3(0.0, FOOT + H * cos(LEAN), -H * sin(LEAN))
		var knot: Vector3 = BALLOON + Vector3(0.0, -BALLOON_R - 0.04, 0.0)
		var prev: Vector3 = tie
		# Short pieces, so the room each one needs is a tight box (spot()).
		var steps: int = 16
		for i: int in range(1, steps + 1):
			var u: float = float(i) / float(steps)
			# The balloon pulls the string nearly straight.
			var p: Vector3 = tie.lerp(knot, u) + Vector3(0.0, 0.0, -0.03 * sin(u * PI))
			kit.cylinder(prev, p, 0.008, 0.008, 3, ModelStyle.hex_lin(CHALK), false, false)
			prev = p
		_balloon(kit, BALLOON, balloon)


## A round balloon, a little taller than wide, glossy, with a knot under it
## and a gold star on both faces that glows at night.
static func _balloon(kit: MeshKit, at: Vector3, col: Color) -> void:
	var r: float = BALLOON_R
	kit.sphere(at, r, ModelStyle.gloss(col), 12, 8, true, Vector3(1.0, 1.15, 1.0))
	kit.cylinder(at + Vector3(0.0, -r * 1.15 - 0.06, 0.0), at + Vector3(0.0, -r * 1.15 + 0.02, 0.0), 0.05, 0.02, 6, ModelStyle.gloss(col), true, false)
	var gold: Color = ModelStyle.glow(ModelStyle.hex_lin(STAR))
	kit.star(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.02, r * 0.93)), r * 0.62, 0.02, gold, 5, 0.48)
	kit.star(Transform3D(Basis(Vector3.UP, PI), at + Vector3(0.0, 0.02, -r * 0.93)), r * 0.62, 0.02, gold, 5, 0.48)


## The balloon's color for a stall: of red, sky blue and magenta, the one
## farthest from the stall's own walls, awning and roof, so it stands out.
static func balloon_color(model_id: String) -> Color:
	var look: Dictionary = StallLooks.look(model_id)
	var best: Color = ModelStyle.hex_lin(BALLOONS[0])
	var best_d: float = -1.0
	for hex: String in BALLOONS:
		var c: Color = ModelStyle.hex_lin(hex)
		var near: float = INF
		for key: String in ["body", "awn_a", "roof"]:
			if look.has(key):
				var o: Color = look[key]
				near = minf(near, Vector3(c.r - o.r, c.g - o.g, c.b - o.b).length())
		if near > best_d:
			best_d = near
			best = c
	return best


## A gold star that glows at night on a white star a little bigger, with a
## gold face on both sides. depth is the gold star's thickness.
static func _star(kit: MeshKit, at: Vector3, r: float, depth: float = 0.03) -> void:
	var gold: Color = ModelStyle.glow(ModelStyle.hex_lin(STAR))
	kit.star(Transform3D(Basis.IDENTITY, at), r + 0.045, depth + 0.01, ModelStyle.gloss(ModelStyle.hex_lin("#FFFFFF")), 5, 0.5)
	kit.star(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.0, depth * 0.8)), r, depth, gold, 5, 0.5)
	kit.star(Transform3D(Basis(Vector3.UP, PI), at - Vector3(0.0, 0.0, depth * 0.8)), r, depth, gold, 5, 0.5)


## A straight chalk stroke on the slate from a to b, t wide.
static func _line(kit: MeshKit, a: Vector2, b: Vector2, t: float, z: float, col: Color) -> void:
	var d: Vector2 = b - a
	if d.length() < 0.001:
		return
	var side: Vector2 = d.normalized().orthogonal() * t * 0.5
	var p0: Vector3 = Vector3(a.x - side.x, a.y - side.y, z)
	var p1: Vector3 = Vector3(b.x - side.x, b.y - side.y, z)
	var p2: Vector3 = Vector3(b.x + side.x, b.y + side.y, z)
	var p3: Vector3 = Vector3(a.x + side.x, a.y + side.y, z)
	kit.quad_flat(p0, p1, p2, p3, col, Vector3.BACK)


## The hero pressed flat into rect on the slate's face, seen from the front:
## x stays x, y stays y, depth shrinks to a few millimeters so the faces keep
## their order. Colors turn pale, like colored chalk.
static func _drawing(kit: MeshKit, hero_kit: MeshKit, rect: Rect2, z: float, chalk: Color) -> void:
	if hero_kit.verts.is_empty():
		return
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for v: Vector3 in hero_kit.verts:
		lo = lo.min(v)
		hi = hi.max(v)
	var size: Vector3 = hi - lo
	var s: float = minf(rect.size.x / maxf(size.x, 0.01), rect.size.y / maxf(size.y, 0.01))
	var mid: Vector3 = (lo + hi) * 0.5
	var center: Vector2 = rect.get_center()
	var deep: float = 0.012 / maxf(size.z, 0.01)
	for i: int in hero_kit.verts.size():
		var v: Vector3 = hero_kit.verts[i]
		var n: Vector3 = hero_kit.norms[i]
		var c: Color = hero_kit.cols[i]
		var p: Vector3 = Vector3(center.x + (v.x - mid.x) * s, center.y + (v.y - mid.y) * s, z + 0.004 + (v.z - lo.z) * deep)
		# Facing the slate, with a little of the old shading left.
		var nn: Vector3 = (Vector3.BACK + Vector3(n.x, n.y, 0.0) * 0.35).normalized()
		var pale: Color = Color(c.r, c.g, c.b).lerp(chalk, 0.3)
		kit.verts.append(p)
		kit.norms.append(nn)
		kit.cols.append(Color(pale, ModelStyle.FINISH_MATTE))
