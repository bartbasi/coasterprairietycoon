# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## The Land tool's preview (UX 5.4 to 5.6, 15.1): the selection outline with
## corner handles, the ground as it would be after the change (pushed corners
## included), the new water, refused tiles crossed out, a price label above
## the selection, and the land for sale with a dashed outline and coins, so
## the sale never shows by color alone. It reads the world and draws; it never
## writes to the simulation. The tool adds it under the park view and frees it
## when it closes.

## Height above the ground of overlay lines, in meters.
const LIFT: float = 0.1
## Light for shading the preview's ground, so a hill reads as a hill.
const LIGHT: Vector3 = Vector3(-0.45, 0.8, -0.4)
## Coins mark every third tile of land for sale, so a big area stays light.
const COIN_EVERY: int = 3

var world: World
var style: ModelStyle

var _fill: MeshInstance3D
var _lines: MeshInstance3D
var _sale: MeshInstance3D
## The scenario editor's land (show_draft): not available land and land for sale.
var _draft_fill: MeshInstance3D
var _draft_lines: MeshInstance3D
var _draft_sale: MeshInstance3D
var _draft_key: int = -1
var _label: Label3D
var _sale_version: int = -1
var _sale_shown: bool = false
var _key: String = ""
var _fill_mat: StandardMaterial3D
var _line_mat: StandardMaterial3D


func setup(shown: World, used_style: ModelStyle) -> void:
	world = shown
	style = used_style if used_style != null else ModelStyle.new()
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fill_mat.vertex_color_use_as_albedo = true
	_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fill_mat.no_depth_test = true
	_fill_mat.render_priority = 1
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.vertex_color_use_as_albedo = true
	_line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_mat.no_depth_test = true
	_line_mat.render_priority = 2
	_fill = _instance(_fill_mat, "Fill")
	_lines = _instance(_line_mat, "Lines")
	_sale = _instance(_line_mat, "Sale")
	_draft_fill = _instance(_fill_mat, "DraftFill")
	_draft_lines = _instance(_line_mat, "DraftLines")
	_draft_sale = _instance(_line_mat, "DraftSale")
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font = UiTheme.font(650)
	_label.font_size = 44
	_label.pixel_size = 0.03
	_label.outline_size = 12
	_label.modulate = UiTheme.INK
	_label.outline_modulate = UiTheme.CREAM
	_label.render_priority = 3
	_label.visible = false
	add_child(_label)


func _instance(mat: Material, label: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Shows a preview. selection: tiles (size 0 for none). corners: [[cx, cy,
## old, new], ...]. waters: [[x, y, old, new], ...]. ok: the change is allowed.
## bad: refused tiles. marked: tiles picked to buy. sale: show land for sale.
## text: the label over the selection ("" for none).
func show_preview(selection: Rect2i, corners: Array, waters: Array, ok: bool, bad: Array, marked: Array[Vector2i], sale: bool, text: String) -> void:
	if world == null:
		return
	_show_sale(sale)
	var key: String = "%s|%s|%s|%s|%s|%s|%s|%d" % [selection, corners.size(), str(corners.slice(0, 8)), str(waters.slice(0, 8)), ok, str(bad), str(marked), world.shape_version]
	if key == _key:
		_set_label(selection, corners, text)
		return
	_key = key
	var next: Dictionary[int, int] = {}
	var row: int = world.width + 1
	for c: Variant in corners:
		next[int(c[1]) * row + int(c[0])] = int(c[3])
	var fill: MeshKit = MeshKit.new()
	var lines: MeshKit = MeshKit.new()
	var good: Color = style.color("cream")
	var red: Color = style.color("red")
	var ink: Color = style.color("ink")
	# The ground as it would be: every tile with a moved corner, shaded by its
	# slope and edged, with walls of earth (or a pit's walls) between the old
	# ground and the new along the selection, and a big arrow up or down.
	var rise: int = 0
	for c: Variant in corners:
		rise += int(c[3]) - int(c[2])
	var top: Color = (good if rise >= 0 else style.color("earth")) if ok else red
	var edge: Color = Color(top.r * 0.55, top.g * 0.55, top.b * 0.55) if ok else ink
	var done: Dictionary[int, bool] = {}
	for c: Variant in corners:
		var cx: int = int(c[0])
		var cy: int = int(c[1])
		for ty: int in [cy - 1, cy]:
			for tx: int in [cx - 1, cx]:
				if tx < 0 or ty < 0 or tx >= world.width or ty >= world.height or done.has(ty * world.width + tx):
					continue
				done[ty * world.width + tx] = true
				var q: Array[Vector3] = _quad(Vector2i(tx, ty), next, LIFT)
				var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[3]).normalized()
				if n.y < 0.0:
					n = -n
				var shade: float = 0.62 + 0.38 * clampf(n.dot(LIGHT), 0.0, 1.0)
				fill.quad_flat(q[0], q[1], q[2], q[3], Color(top.r * shade, top.g * shade, top.b * shade, 0.62), Vector3.UP)
				for i: int in 4:
					_bar(lines, q[i], q[(i + 1) % 4], 0.12, edge)
	if selection.size.x > 0 and not corners.is_empty():
		_walls(fill, lines, selection, next, rise >= 0, ok)
	if rise != 0 and selection.size.x > 0:
		_arrow(lines, selection, next, rise > 0, ok)
	# The new water, flat at its level, with walls of water down to the
	# ground round its edge and white ripples on top.
	var wset: Dictionary[int, int] = {}
	for c: Variant in waters:
		wset[int(c[1]) * world.width + int(c[0])] = int(c[3])
	var shallow: Color = style.color("water_shallow")
	var deep: Color = style.color("water_deep")
	var foam: Color = style.color("cream")
	for c: Variant in waters:
		var t: Vector2i = Vector2i(int(c[0]), int(c[1]))
		var level: int = int(c[3])
		if level <= 0:
			# Drained: the bare bed, in earth with a down arrow's color.
			var bed: Color = style.color("earth_dark")
			var qb: Array[Vector3] = _quad(t, next, LIFT)
			fill.quad_flat(qb[0], qb[1], qb[2], qb[3], Color(bed.r, bed.g, bed.b, 0.6), Vector3.UP)
			continue
		var y: float = float(level) + LIFT
		var x0: float = t.x * World.TILE
		var z0: float = t.y * World.TILE
		var x1: float = x0 + World.TILE
		var z1: float = z0 + World.TILE
		fill.quad_flat(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Color(shallow.r, shallow.g, shallow.b, 0.66), Vector3.UP)
		if (t.x + t.y) % 2 == 0:
			_bar(lines, Vector3(x0 + 0.8, y + 0.02, z0 + 1.4), Vector3(x1 - 1.6, y + 0.02, z0 + 1.4), 0.16, foam)
			_bar(lines, Vector3(x0 + 1.8, y + 0.02, z1 - 1.2), Vector3(x1 - 0.6, y + 0.02, z1 - 1.2), 0.16, foam)
		var q: Array[Vector3] = _quad(t, next, 0.0)
		for dir: int in 4:
			var o: Vector2i = t + World.DIRS[dir]
			if int(wset.get(o.y * world.width + o.x, 0)) >= level:
				continue
			var a: Vector3 = q[dir]
			var b: Vector3 = q[(dir + 1) % 4]
			if a.y >= y and b.y >= y:
				continue
			fill.quad_flat(Vector3(a.x, minf(a.y, y), a.z), Vector3(b.x, minf(b.y, y), b.z), Vector3(b.x, y, b.z), Vector3(a.x, y, a.z), Color(deep.r, deep.g, deep.b, 0.7), (b - a).cross(Vector3.UP))
			_bar_up(lines, Vector3(a.x, y, a.z), Vector3(b.x, y, b.z), 0.14, deep)
	if selection.size.x > 0:
		_outline(lines, selection, next, ink, good if ok else red)
	for v: Variant in bad:
		var t: Vector2i = v
		var q: Array[Vector3] = _quad(t, next, LIFT * 2.0)
		var mid: Vector3 = (q[0] + q[2]) * 0.5
		for pair: Array in [[0, 2], [1, 3]]:
			_bar(lines, q[int(pair[0])].lerp(mid, 0.2), q[int(pair[1])].lerp(mid, 0.2), 0.22, red)
	var gold: Color = style.color("gold")
	for t: Vector2i in marked:
		var q: Array[Vector3] = _quad(t, next, LIFT * 2.0)
		fill.quad_flat(q[0], q[1], q[2], q[3], Color(gold.r, gold.g, gold.b, 0.45), Vector3.UP)
		for i: int in 4:
			_bar(lines, q[i].lerp((q[0] + q[2]) * 0.5, 0.06), q[(i + 1) % 4].lerp((q[0] + q[2]) * 0.5, 0.06), 0.14, ink)
	_fill.mesh = fill.build(false) if fill.size() > 0 else null
	_lines.mesh = lines.build(false) if lines.size() > 0 else null
	_set_label(selection, corners, text)


func clear() -> void:
	_key = ""
	if _fill != null:
		_fill.mesh = null
		_lines.mesh = null
		_label.visible = false


## The corners of a tile, raised a little, with new heights where given.
func _quad(t: Vector2i, next: Dictionary[int, int], lift: float) -> Array[Vector3]:
	var row: int = world.width + 1
	var out: Array[Vector3] = []
	for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		var cx: int = t.x + k.x
		var cy: int = t.y + k.y
		var h: int = next.get(cy * row + cx, world.corner(cx, cy))
		out.append(Vector3(cx * World.TILE, float(h) + lift, cy * World.TILE))
	return out


func _corner_point(cx: int, cy: int, next: Dictionary[int, int], lift: float) -> Vector3:
	var h: int = next.get(cy * (world.width + 1) + cx, world.corner(cx, cy))
	return Vector3(cx * World.TILE, float(h) + lift, cy * World.TILE)


## A band along the selection's edge with an ink rim, and a square handle at
## each corner (drawn, not draggable, UX 5.4).
func _outline(kit: MeshKit, rect: Rect2i, next: Dictionary[int, int], ink: Color, col: Color) -> void:
	var x0: int = rect.position.x
	var y0: int = rect.position.y
	var x1: int = rect.end.x
	var y1: int = rect.end.y
	var edges: Array[Array] = []
	for x: int in range(x0, x1):
		edges.append([Vector2i(x, y0), Vector2i(x + 1, y0)])
		edges.append([Vector2i(x, y1), Vector2i(x + 1, y1)])
	for y: int in range(y0, y1):
		edges.append([Vector2i(x0, y), Vector2i(x0, y + 1)])
		edges.append([Vector2i(x1, y), Vector2i(x1, y + 1)])
	for e: Array in edges:
		var a: Vector2i = e[0]
		var b: Vector2i = e[1]
		var pa: Vector3 = _corner_point(a.x, a.y, next, LIFT * 2.0)
		var pb: Vector3 = _corner_point(b.x, b.y, next, LIFT * 2.0)
		_bar(kit, pa, pb, 0.42, ink)
		_bar(kit, pa + Vector3(0, 0.02, 0), pb + Vector3(0, 0.02, 0), 0.26, col)
	for c: Vector2i in [Vector2i(x0, y0), Vector2i(x1, y0), Vector2i(x1, y1), Vector2i(x0, y1)]:
		var p: Vector3 = _corner_point(c.x, c.y, next, LIFT * 3.0)
		_square(kit, p, 0.75, ink)
		_square(kit, p + Vector3(0, 0.02, 0), 0.5, col)


## Walls between the old ground and the new along each edge of the
## selection: earth with a dark band for new ground, darker earth for a pit,
## with an ink lip along the new edge.
func _walls(fill: MeshKit, lines: MeshKit, rect: Rect2i, next: Dictionary[int, int], up: bool, ok: bool) -> void:
	var earth: Color = style.color("earth") if up else style.color("earth_dark")
	if not ok:
		earth = style.color("red")
	var band: Color = Color(earth.r * 0.7, earth.g * 0.7, earth.b * 0.7)
	var ink: Color = style.color("ink")
	var mid: Vector3 = Vector3((rect.position.x + rect.size.x * 0.5) * World.TILE, 0.0, (rect.position.y + rect.size.y * 0.5) * World.TILE)
	var pts: Array[Vector2i] = []
	for x: int in range(rect.position.x, rect.end.x):
		pts.append_array([Vector2i(x, rect.position.y), Vector2i(x + 1, rect.position.y)])
		pts.append_array([Vector2i(x, rect.end.y), Vector2i(x + 1, rect.end.y)])
	for y: int in range(rect.position.y, rect.end.y):
		pts.append_array([Vector2i(rect.position.x, y), Vector2i(rect.position.x, y + 1)])
		pts.append_array([Vector2i(rect.end.x, y), Vector2i(rect.end.x, y + 1)])
	for i: int in range(0, pts.size(), 2):
		var ca: Vector2i = pts[i]
		var cb: Vector2i = pts[i + 1]
		var old_a: Vector3 = Vector3(ca.x * World.TILE, float(world.corner(ca.x, ca.y)), ca.y * World.TILE)
		var old_b: Vector3 = Vector3(cb.x * World.TILE, float(world.corner(cb.x, cb.y)), cb.y * World.TILE)
		var new_a: Vector3 = _corner_point(ca.x, ca.y, next, 0.0)
		var new_b: Vector3 = _corner_point(cb.x, cb.y, next, 0.0)
		if is_equal_approx(old_a.y, new_a.y) and is_equal_approx(old_b.y, new_b.y):
			continue
		var out: Vector3 = (old_a + old_b) * 0.5 - mid
		out.y = 0.0
		var shade: float = 0.75 + 0.25 * clampf(out.normalized().dot(Vector3(LIGHT.x, 0.0, LIGHT.z).normalized()), -1.0, 1.0)
		var col: Color = Color(earth.r * shade, earth.g * shade, earth.b * shade, 0.8)
		fill.quad_flat(old_a, old_b, new_b, new_a, col, out)
		# A darker band half way, like a layer in the soil.
		var ma: Vector3 = old_a.lerp(new_a, 0.45)
		var mb: Vector3 = old_b.lerp(new_b, 0.45)
		var na: Vector3 = old_a.lerp(new_a, 0.6)
		var nb: Vector3 = old_b.lerp(new_b, 0.6)
		fill.quad_flat(ma, mb, nb, na, Color(band.r * shade, band.g * shade, band.b * shade, 0.85), out)
		_bar_up(lines, new_a + Vector3(0, LIFT, 0), new_b + Vector3(0, LIFT, 0), 0.2, ink)


## A big arrow over the selection pointing up (new ground) or down (a pit),
## drawn twice crossed so it reads from every side, ink round the color.
func _arrow(kit: MeshKit, rect: Rect2i, next: Dictionary[int, int], up: bool, ok: bool) -> void:
	var hi: float = -INF
	for cy: int in range(rect.position.y, rect.end.y + 1):
		for cx: int in range(rect.position.x, rect.end.x + 1):
			hi = maxf(hi, float(next.get(cy * (world.width + 1) + cx, world.corner(cx, cy))))
	var span: float = minf(float(mini(rect.size.x, rect.size.y)) * World.TILE, 8.0)
	var size: float = clampf(span * 0.6, 2.0, 3.6)
	var base: Vector3 = Vector3((rect.position.x + rect.size.x * 0.5) * World.TILE, hi + 0.6, (rect.position.y + rect.size.y * 0.5) * World.TILE)
	var col: Color = style.color("mint" if up else "orange") if ok else style.color("red")
	var ink: Color = style.color("ink")
	var s: float = 1.0 if up else -1.0
	for side: Vector3 in [Vector3(1, 0, 1).normalized(), Vector3(1, 0, -1).normalized()]:
		for layer: int in 2:
			var grow: float = 0.22 if layer == 0 else 0.0
			var c: Color = ink if layer == 0 else col
			var w: float = size * 0.18 + grow
			var y0: float = (0.0 if up else size * 1.6) - grow * s
			var y1: float = size * 0.85 if up else size * 0.75
			var tip: float = (size * 1.6 + grow * 1.6) if up else -grow * 1.6
			var hw: float = size * 0.5 + grow * 1.4
			var n: Vector3 = side.cross(Vector3.UP)
			kit.quad_flat(base + side * -w + Vector3(0, y0, 0), base + side * w + Vector3(0, y0, 0), base + side * w + Vector3(0, y1, 0), base + side * -w + Vector3(0, y1, 0), c, n)
			kit.tri_flat(base + side * -hw + Vector3(0, y1, 0), base + side * hw + Vector3(0, y1, 0), base + Vector3(0, tip, 0), c, n)


## A bar that faces up, even along a slope.
static func _bar_up(kit: MeshKit, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d: Vector3 = b - a
	d.y = 0.0
	if d.length() < 0.001:
		return
	var side: Vector3 = d.cross(Vector3.UP).normalized() * w * 0.5
	kit.quad_flat(a - side, b - side, b + side, a + side, col, Vector3.UP)


static func _bar(kit: MeshKit, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d: Vector3 = b - a
	if d.length() < 0.001:
		return
	var side: Vector3 = d.cross(Vector3.UP).normalized() * w * 0.5
	kit.quad_flat(a - side, b - side, b + side, a + side, col, Vector3.UP)


static func _square(kit: MeshKit, p: Vector3, half: float, col: Color) -> void:
	kit.quad_flat(p + Vector3(-half, 0, -half), p + Vector3(half, 0, -half), p + Vector3(half, 0, half), p + Vector3(-half, 0, half), col, Vector3.UP)


static func _disc(kit: MeshKit, center: Vector3, r: float, col: Color) -> void:
	for i: int in 10:
		var a0: float = TAU * float(i) / 10.0
		var a1: float = TAU * float(i + 1) / 10.0
		kit.tri_flat(center, center + Vector3(cos(a0) * r, 0, sin(a0) * r), center + Vector3(cos(a1) * r, 0, sin(a1) * r), col, Vector3.UP)


func _set_label(selection: Rect2i, corners: Array, text: String) -> void:
	if text.is_empty() or selection.size.x <= 0:
		_label.visible = false
		return
	var row: int = world.width + 1
	var top: float = 0.0
	var next: Dictionary[int, int] = {}
	for c: Variant in corners:
		next[int(c[1]) * row + int(c[0])] = int(c[3])
	for cy: int in range(selection.position.y, selection.end.y + 1):
		for cx: int in range(selection.position.x, selection.end.x + 1):
			top = maxf(top, float(next.get(cy * row + cx, world.corner(cx, cy))))
	var mid: Vector2 = (Vector2(selection.position) + Vector2(selection.size) * 0.5) * World.TILE
	_label.text = text
	# Over the arrow when the ground moves.
	_label.position = Vector3(mid.x, top + (3.0 if corners.is_empty() else 9.0), mid.y)
	_label.visible = true


## The scenario editor's three kinds of land, read from the draft (step 1 and
## the land tool): owned is left plain, land for sale gets the dashed outline
## and coins, land that is not available gets a dark tint, a diagonal line
## across every tile and a solid border, so no state is told by color alone.
## Rebuilt only when the draft's land changes. Pass null to clear it.
func show_draft(draft: ScenarioDraft) -> void:
	if world == null:
		return
	if draft == null or draft.owned.size() != world.width * world.height:
		clear_draft()
		return
	var key: int = hash(draft.owned) * 31 + hash(draft.sale) + world.shape_version
	if key == _draft_key:
		return
	_draft_key = key
	var w: int = world.width
	var h: int = world.height
	var owned: PackedInt32Array = draft.owned
	var sale: PackedInt32Array = draft.sale
	_draft_sale.mesh = _sale_mesh(func(t: Vector2i) -> bool: return t.x >= 0 and t.y >= 0 and t.x < w and t.y < h and owned[t.y * w + t.x] == 0 and sale[t.y * w + t.x] > 0)
	var fill: MeshKit = MeshKit.new()
	var lines: MeshKit = MeshKit.new()
	var none: Dictionary[int, int] = {}
	var tint: Color = Color(0.1, 0.12, 0.2, 0.38)
	var hatch: Color = Color(0.16, 0.18, 0.28)
	var border: Color = style.color("ink")
	for y: int in h:
		for x: int in w:
			var i: int = y * w + x
			if owned[i] != 0 or sale[i] > 0:
				continue
			var q: Array[Vector3] = _quad(Vector2i(x, y), none, LIFT)
			fill.quad_flat(q[0], q[1], q[2], q[3], tint, Vector3.UP)
			_bar(lines, q[0].lerp(q[2], 0.1), q[0].lerp(q[2], 0.9), 0.2, hatch)
			for dir: int in 4:
				var o: Vector2i = Vector2i(x, y) + World.DIRS[dir]
				if o.x >= 0 and o.y >= 0 and o.x < w and o.y < h and owned[o.y * w + o.x] == 0 and sale[o.y * w + o.x] == 0:
					continue
				_bar(lines, q[dir], q[(dir + 1) % 4], 0.36, border)
	_draft_fill.mesh = fill.build(false) if fill.size() > 0 else null
	_draft_lines.mesh = lines.build(false) if lines.size() > 0 else null


func clear_draft() -> void:
	_draft_key = -1
	if _draft_fill != null:
		_draft_fill.mesh = null
		_draft_lines.mesh = null
		_draft_sale.mesh = null


## Land for sale (UX 5.6, 15.1): a dashed outline round each area for sale and
## a coin on every third tile. Rebuilt only when ownership changes.
func _show_sale(on: bool) -> void:
	if on == _sale_shown and (not on or _sale_version == world.land_version):
		return
	_sale_shown = on
	_sale_version = world.land_version
	if not on:
		_sale.mesh = null
		return
	_sale.mesh = _sale_mesh(world.is_for_sale)


## The dashed outline and coins for every tile where is_sale says so.
func _sale_mesh(is_sale: Callable) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var none: Dictionary[int, int] = {}
	var ink: Color = style.color("ink")
	var gold: Color = style.color("gold")
	var cream: Color = style.color("cream")
	for y: int in world.height:
		for x: int in world.width:
			var t: Vector2i = Vector2i(x, y)
			if not is_sale.call(t):
				continue
			var q: Array[Vector3] = _quad(t, none, LIFT)
			var mid: Vector3 = (q[0] + q[2]) * 0.5
			for dir: int in 4:
				if is_sale.call(t + World.DIRS[dir]):
					continue
				# Corners of this edge, nw ne se sw order: north is 0-1, east 1-2...
				var a: Vector3 = q[dir]
				var b: Vector3 = q[(dir + 1) % 4]
				var ai: Vector3 = a.lerp(mid, 0.1)
				var bi: Vector3 = b.lerp(mid, 0.1)
				for s: int in 3:
					var f0: float = float(s) / 3.0 + 0.04
					var f1: float = f0 + 0.2
					kit.quad_flat(ai.lerp(bi, f0) + Vector3(0, 0.01, 0), ai.lerp(bi, f1) + Vector3(0, 0.01, 0), a.lerp(b, f1), a.lerp(b, f0), cream, Vector3.UP)
					_bar(kit, ai.lerp(bi, f0), ai.lerp(bi, f1), 0.18, ink)
			if x % COIN_EVERY == 1 and y % COIN_EVERY == 1:
				_disc(kit, mid + Vector3(0, LIFT, 0), 0.95, ink)
				_disc(kit, mid + Vector3(0, LIFT + 0.02, 0), 0.75, gold)
				_disc(kit, mid + Vector3(0, LIFT + 0.04, 0), 0.32, ink)
				_disc(kit, mid + Vector3(0, LIFT + 0.06, 0), 0.2, gold)
	return kit.build(false) if kit.size() > 0 else null
