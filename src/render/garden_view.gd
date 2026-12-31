# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Gardens (DESIGN 11.8, 12.2), so a player sees at a glance what a handyman
## should do. Reads the park, never changes it.
##
## - Grass length (0 to 3) per tile, in a small map texture the ground
##   material reads: freshly mown lawn keeps its crisp stripes, and each step
##   longer turns the tile a deeper, rougher green until it is wild meadow.
##   Longer tiles also grow tall clumps of grass (a shape, not only a color):
##   two smaller clumps at length 2, four at length 3, with pale seed heads.
## - Garden beds: fresh, thirsty (water under 50: flowers droop and pale) and
##   withered (wilted: low, bent and straw brown). stage() says which and
##   vary() makes the bed model for it; the scenery view draws the beds.
## - Handymen carry a small mower or a watering can while their job is mowing
##   or watering.
##
## Work is only on change. Grass rows are read when the simulation grows them
## (the same row schedule as Grounds.tick), and a tile again when a handyman
## mows it. Beds are looked at once a game day and when one is watered. In a
## park with gardens off this view does nothing at all.
@warning_ignore_start("integer_division")

## Bed looks.
const FRESH: int = 0
const THIRSTY: int = 1
const WITHERED: int = 2
## Frames between looks at which handymen are mowing or watering.
const STAFF_POLL: int = 6
## Tall clumps per tile by grass length.
const CLUMPS: PackedInt32Array = [0, 0, 2, 4]
## Tall grass is drawn in blocks of this many tiles a side (two world
## chunks, like the ground cover), and only at near zoom (set_level()).
const BLOCK: int = World.CHUNK * 2

var park: Park
var style: ModelStyle
## The ground material, set by setup (the shared one).
var _ground: ShaderMaterial
var _on: bool = false
var _w: int = 0
var _h: int = 0
## Grass length drawn per tile.
var _len: PackedByteArray = PackedByteArray()
var _img: Image
var _tex: ImageTexture
var _tex_dirty: bool = false
## The grass row to read next and the game day it belongs to.
var _row: int = 0
var _day: int = -1
## Block (BLOCK tiles a side) -> its tall grass. Blocks whose grass changed
## wait in _redo.
var _clumps: Dictionary[Vector2i, MultiMeshInstance3D] = {}
var _redo: Dictionary[Vector2i, bool] = {}
var _clump_parent: Node3D
var _clump_mesh: ArrayMesh
## Garden bed scenery id -> the look last told to the scenery view.
var _bed_stage: Dictionary[int, int] = {}
var _changed: Array[Vector2i] = []
## Handymen with a garden job: staff id -> [job, tile]. Their tools.
var _workers: Dictionary[int, Array] = {}
var _mowers: MultiMeshInstance3D
var _cans: MultiMeshInstance3D
var _poll: int = 0


## Builds everything for a park. clump_parent hides the tall grass with the
## ground cover at far zoom (TerrainView.cover_root()).
func setup(shown: Park, used_style: ModelStyle, clump_parent: Node3D) -> void:
	park = shown
	style = used_style
	_ground = ModelStyle.shared("ground")
	_on = park.grounds != null and park.grounds.enabled
	if not _on:
		_ground.set_shader_parameter("grass_on", 0.0)
		return
	_w = park.world.width
	_h = park.world.height
	_clump_parent = Node3D.new()
	_clump_parent.name = "TallGrass"
	clump_parent.add_child(_clump_parent)
	_clump_mesh = _make_clump()
	_len = PackedByteArray()
	_len.resize(_w * _h)
	_img = Image.create_empty(_w, _h, false, Image.FORMAT_R8)
	for y: int in _h:
		for x: int in _w:
			var l: int = park.grounds.grass_length(Vector2i(x, y))
			_len[y * _w + x] = l
			if l > 0:
				_img.set_pixel(x, y, Color(float(l) / 3.0, 0.0, 0.0))
	_tex = ImageTexture.create_from_image(_img)
	_ground.set_shader_parameter("grass_map", _tex)
	_ground.set_shader_parameter("grass_on", 1.0)
	_ground.set_shader_parameter("grass_long", _v3(_long_color()))
	for cy: int in ceili(float(_h) / BLOCK):
		for cx: int in ceili(float(_w) / BLOCK):
			_build_clumps(Vector2i(cx, cy))
	_day = _today()
	_row = _rows_done()
	_mowers = _tool_layer("Mowers", _make_mower())
	_cans = _tool_layer("WateringCans", _make_can())
	for id: int in _garden_ids():
		_bed_stage[id] = stage(park, park.world.scenery_item(id))


func _exit_tree() -> void:
	# Only while the ground still shows this view's grass (a new park's view
	# may have taken over already).
	if _on and _ground != null and _ground.get_shader_parameter("grass_map") == _tex:
		_ground.set_shader_parameter("grass_on", 0.0)


## 0 near, 1 middle, 2 far out (ViewQuality): tall grass shows near only.
func set_level(level: int) -> void:
	if _clump_parent != null:
		_clump_parent.visible = level == 0


## Called by the park view each frame after the ticks.
func update_view(fraction: float) -> void:
	if not _on:
		return
	_read_grass()
	_poll += 1
	if _poll >= STAFF_POLL:
		_poll = 0
		_check_workers()
	_place_tools(fraction)
	for wc: Vector2i in _redo.keys():
		_build_clumps(wc)
	_redo.clear()
	if _tex_dirty:
		_tex.update(_img)
		_tex_dirty = false


## World chunks whose beds changed look since the last call, for the scenery
## view to build again.
func take_changed_chunks() -> Array[Vector2i]:
	var out: Array[Vector2i] = _changed
	_changed = []
	return out


## A garden bed's look: FRESH, THIRSTY (water under 50, a handyman may water
## it) or WITHERED. FRESH for anything that is not a bed, or with gardens off.
## Pure.
static func stage(shown: Park, item: Dictionary) -> int:
	if item.is_empty() or shown.grounds == null or not shown.grounds.enabled:
		return FRESH
	var def: SceneryDef = shown.defs.scenery_item(str(item.get("def", ""))) if shown.defs != null else null
	if not Grounds.is_garden(def):
		return FRESH
	if shown.world.is_wilted(int(item.get("id", 0))):
		return WITHERED
	if shown.grounds.water_level(item["tile"]) < Grounds.WATER_BELOW:
		return THIRSTY
	return FRESH


## The bed model for a look: thirsty flowers droop outward and turn paler,
## withered ones sink low, bend over and turn straw brown. Only the planting
## changes (matte parts above the lowest matte part); curbs, pots and posts
## stay. Made once per mesh and look: made keeps them ("<mesh instance
## id>|<look>" -> mesh). The caller owns made, so it goes with the caller's
## view and does not grow with every park opened.
static func vary(mesh: ArrayMesh, look: int, made: Dictionary[String, ArrayMesh]) -> ArrayMesh:
	if mesh == null or look == FRESH:
		return mesh
	var key: String = "%d|%d" % [mesh.get_instance_id(), look]
	if made.has(key):
		return made[key]
	# The surfaces' arrays, once: the kept triangle lists when the mesh has
	# them (no reading back), else read back and checked.
	var surfaces: Array[Array] = []
	var kept: Array = MeshKit.kept_lists(mesh)
	if kept.size() == 3 and mesh.get_surface_count() == 1:
		var k: Array = []
		k.resize(Mesh.ARRAY_MAX)
		k[Mesh.ARRAY_VERTEX] = kept[0]
		k[Mesh.ARRAY_NORMAL] = kept[1]
		k[Mesh.ARRAY_COLOR] = kept[2]
		surfaces.append(k)
	else:
		for s: int in mesh.get_surface_count():
			var got: Array = mesh.surface_get_arrays(s)
			if got.size() != Mesh.ARRAY_MAX or not (got[Mesh.ARRAY_VERTEX] is PackedVector3Array) or not (got[Mesh.ARRAY_COLOR] is PackedColorArray):
				return mesh
			surfaces.append(got)
	var out: ArrayMesh = ArrayMesh.new()
	# The planting: matte vertices, from the lowest one up to the top.
	var low: float = INF
	var top: float = -INF
	for a: Array in surfaces:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i: int in v.size():
			if c.size() == v.size() and c[i].a > 0.9:
				low = minf(low, v[i].y)
				top = maxf(top, v[i].y)
	var span: float = maxf(top - low, 0.01)
	var straw: Color = Color(0.5, 0.36, 0.17)
	for a: Array in surfaces:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		if c.size() == v.size():
			for i: int in v.size():
				if c[i].a <= 0.9:
					continue
				var t: float = smoothstep(0.3, 1.0, (v[i].y - low) / span)
				if t <= 0.0:
					continue
				var p: Vector3 = v[i]
				var out_dir: Vector2 = Vector2(p.x, p.z)
				var col: Color = c[i]
				var lum: float = col.get_luminance()
				if look == THIRSTY:
					p.y -= t * t * span * 0.28
					out_dir *= t * t * 0.12
					col = col.lerp(Color(lum, lum, lum) * 1.2 + Color(0.08, 0.07, 0.03), 0.6 * t)
				else:
					p.y -= t * span * 0.55
					out_dir *= t * t * 0.3
					col = col.lerp(straw * (0.75 + lum * 0.6), 0.95 * t)
				p.x += out_dir.x
				p.z += out_dir.y
				col.a = c[i].a
				v[i] = p
				c[i] = col
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_COLOR] = c
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	made[key] = out
	return out


## The scenery view's model key for an item, with its look added for a
## garden bed that is not fresh. Pure.
static func keyed(key: String, shown: Park, item: Dictionary) -> String:
	var look: int = stage(shown, item)
	return key if look == FRESH else key + "|garden%d" % look


## The look a key from keyed() asks for.
static func look_of_key(key: String) -> int:
	if key.ends_with("|garden1"):
		return THIRSTY
	if key.ends_with("|garden2"):
		return WITHERED
	return FRESH


# Grass ----------------------------------------------------------------------

func _today() -> int:
	return park.clock.tick / SimClock.TICKS_PER_DAY


## Rows the simulation has grown so far today (the schedule in Grounds.tick).
func _rows_done() -> int:
	return mini(_h, (park.clock.tick % SimClock.TICKS_PER_DAY + 1) * _h / SimClock.TICKS_PER_DAY)


## Reads the rows grown since the last frame. A new day first reads the rest
## of yesterday's rows (grown at the day's end), then looks at the beds.
func _read_grass() -> void:
	var day: int = _today()
	if day != _day:
		if day - _day > 1:
			_row = 0
		while _row < _h:
			_read_row(_row)
			_row += 1
		_row = 0
		_day = day
		_check_beds()
	var upto: int = _rows_done()
	while _row < upto:
		_read_row(_row)
		_row += 1


func _read_row(y: int) -> void:
	for x: int in _w:
		_read_tile(Vector2i(x, y))


func _read_tile(t: Vector2i) -> void:
	var i: int = t.y * _w + t.x
	var l: int = park.grounds.grass_length(t)
	if l == _len[i]:
		return
	var old: int = _len[i]
	_len[i] = l
	_img.set_pixel(t.x, t.y, Color(float(l) / 3.0, 0.0, 0.0))
	_tex_dirty = true
	if CLUMPS[l] != CLUMPS[old]:
		_redo[Vector2i(t.x / BLOCK, t.y / BLOCK)] = true


## Tall grass for one block, built again whole (one MultiMesh).
func _build_clumps(wc: Vector2i) -> void:
	if _clumps.has(wc):
		_clump_parent.remove_child(_clumps[wc])
		_clumps[wc].queue_free()
		_clumps.erase(wc)
	var xfs: Array[Transform3D] = []
	var cols: PackedColorArray = PackedColorArray()
	for ty: int in range(wc.y * BLOCK, mini((wc.y + 1) * BLOCK, _h)):
		for tx: int in range(wc.x * BLOCK, mini((wc.x + 1) * BLOCK, _w)):
			var l: int = _len[ty * _w + tx]
			for k: int in CLUMPS[l]:
				var hx: float = _hash01(tx * 7 + k * 13, ty * 11 + k * 5)
				var hz: float = _hash01(tx * 3 + k * 17, ty * 19 + k * 7)
				var x: float = (float(tx) + 0.2 + hx * 0.6) * World.TILE
				var z: float = (float(ty) + 0.2 + hz * 0.6) * World.TILE
				var s: float = (0.75 if l == 2 else 1.0) * (0.85 + hx * 0.3)
				var b: Basis = Basis(Vector3.UP, hz * TAU).scaled(Vector3(s, s * (0.9 + hz * 0.3), s))
				xfs.append(Transform3D(b, Vector3(x, park.world.ground_at(x, z), z)))
				var tint: float = 0.9 + hx * 0.2
				cols.append(Color(tint, tint, tint, 1.0))
	if xfs.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _clump_mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Grass_%d_%d" % [wc.x, wc.y]
	mmi.multimesh = mm
	mmi.material_override = ModelStyle.shared("foliage")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clump_parent.add_child(mmi)
	_clumps[wc] = mmi


## A clump of long grass, about 1.3 m: four leaning blades, each a three
## sided spike, one taller with a pale seed head. 12 triangles.
func _make_clump() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var base: Color = ModelStyle.matte(_long_color() * 0.8)
	var tip: Color = ModelStyle.matte(_long_color().lerp(Color(0.85, 0.8, 0.45), 0.35))
	var seed_col: Color = ModelStyle.matte(Color(0.95, 0.85, 0.5))
	# A full, low tuft of five blades that lean out, so long grass reads as a
	# meadow and not as single tall hairs (the first clumps stood 1.35 m,
	# nearly a guest's height).
	for i: int in 5:
		var a: float = TAU * float(i) / 5.0 + float(i) * 0.5
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var root: Vector3 = out * 0.08
		var h: float = 0.85 if i == 0 else 0.5 + 0.06 * float(i)
		var top: Vector3 = root + out * h * 0.55 + Vector3(0, h, 0)
		var side: Vector3 = out.cross(Vector3.UP).normalized()
		var w: float = 0.12
		var p0: Vector3 = root + side * w
		var p1: Vector3 = root - side * w
		var p2: Vector3 = root - out * w
		var n: Vector3 = (Vector3.UP + out * 0.35).normalized()
		var nb: Vector3 = (Vector3.UP - out * 0.35).normalized()
		var t: Color = seed_col if i == 0 else tip
		kit.tri(p0, p1, top, n, n, Vector3.UP, base, base, t)
		kit.tri(p1, p2, top, nb, nb, Vector3.UP, base * 0.9, base * 0.9, t)
		kit.tri(p2, p0, top, nb, nb, Vector3.UP, base * 0.9, base * 0.9, t)
	return kit.build()


## The color long grass leans to: a deep, slightly golden meadow green.
func _long_color() -> Color:
	# A deeper, cooler green than the mown lawn, never olive.
	return Color("#3F9A46").srgb_to_linear()


static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func _hash01(x: int, y: int) -> float:
	var h: int = (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


# Beds -----------------------------------------------------------------------

## Garden bed ids, in id order.
func _garden_ids() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var memo: Dictionary[String, bool] = {}
	for id: int in park.world.scenery_ids:
		var def_id: String = str(park.world.scenery[id]["def"])
		if not memo.has(def_id):
			memo[def_id] = Grounds.is_garden(park.defs.scenery_item(def_id))
		if memo[def_id]:
			out.append(id)
	return out


## Every bed's look, once a game day: changed ones go to the scenery view.
func _check_beds() -> void:
	var seen: Dictionary[int, int] = {}
	for id: int in _garden_ids():
		var look: int = stage(park, park.world.scenery_item(id))
		seen[id] = look
		if _bed_stage.get(id, FRESH) != look:
			_mark_bed(id)
	_bed_stage = seen


## The beds standing on one tile, after a handyman watered it.
func _check_bed_tile(t: Vector2i) -> void:
	for e: Dictionary in park.world.elements_at(t):
		if int(e["kind"]) != World.EL_SCENERY:
			continue
		var id: int = int(e["id"])
		var item: Dictionary = park.world.scenery_item(id)
		if item.is_empty() or not Grounds.is_garden(park.defs.scenery_item(str(item["def"]))):
			continue
		var look: int = stage(park, item)
		if _bed_stage.get(id, FRESH) != look:
			_bed_stage[id] = look
			_mark_bed(id)


func _mark_bed(id: int) -> void:
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return
	var t: Vector2i = item["tile"]
	var wc: Vector2i = Vector2i(t.x / World.CHUNK, t.y / World.CHUNK)
	if not _changed.has(wc):
		_changed.append(wc)


# Handymen -------------------------------------------------------------------

## Which handymen are mowing or watering now. One that stops has finished or
## given up, so its tile is looked at again (grass length, bed look).
func _check_workers() -> void:
	var now: Dictionary[int, Array] = {}
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.by_id.get(id)
		if m == null or (m.job != "water" and m.job != "mow"):
			continue
		now[id] = [m.job, park.grounds.tile_of(m.job_target * 2)]
	for id: int in _workers.keys():
		var was: Array = _workers[id]
		if now.has(id) and now[id] == was:
			continue
		var t: Vector2i = was[1]
		if str(was[0]) == "mow":
			_read_tile(t)
		else:
			_check_bed_tile(t)
	_workers = now


## Puts a mower or a watering can by each handyman doing that job: the mower
## pushed in front, the can held at the side and tipped while watering.
func _place_tools(fraction: float) -> void:
	var mowers: Array[Transform3D] = []
	var cans: Array[Transform3D] = []
	for id: int in _workers.keys():
		var m: StaffMember = park.staff.by_id.get(id)
		if m == null:
			continue
		var pos: Vector3 = m.position_at(park.clock.tick, fraction)
		var working: bool = m.state == StaffMember.State.WORKING
		var t: Vector2i = _workers[id][1]
		var aim: Vector3 = (Vector3((float(t.x) + 0.5) * World.TILE, pos.y, (float(t.y) + 0.5) * World.TILE) - pos) if working else (m.seg_b - m.seg_a)
		aim.y = 0.0
		if aim.length_squared() < 0.0001:
			aim = Vector3(0, 0, 1)
		var b: Basis = Basis.looking_at(aim.normalized(), Vector3.UP)
		if str(_workers[id][0]) == "mow":
			mowers.append(Transform3D(b.scaled(Vector3(1.3, 1.3, 1.3)), pos))
		else:
			var tip: Basis = b * Basis(Vector3(1, 0, 0), -0.6 if working else 0.0)
			cans.append(Transform3D(tip.scaled(Vector3(1.7, 1.7, 1.7)), pos + b * Vector3(0.45, 0.7, -0.3)))
	_fill(_mowers, mowers)
	_fill(_cans, cans)


func _fill(layer: MultiMeshInstance3D, xfs: Array[Transform3D]) -> void:
	var mm: MultiMesh = layer.multimesh
	if mm.instance_count < xfs.size():
		mm.instance_count = xfs.size() + 4
	mm.visible_instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])


func _tool_layer(label: String, mesh: ArrayMesh) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 4
	mm.visible_instance_count = 0
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	mmi.material_override = style.material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


## A small push mower in front of the handyman (forward is -z): a red deck
## on four wheels, a grass box, and a handle up to the hands.
func _make_mower() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var red: Color = ModelStyle.gloss(Color("#E2412F").srgb_to_linear())
	var dark: Color = ModelStyle.matte(Color("#2B2B33").srgb_to_linear())
	var metal: Color = ModelStyle.metal(Color("#C9CED6").srgb_to_linear())
	var f: float = -0.85
	kit.block(Vector3(-0.24, 0.08, f - 0.28), Vector3(0.24, 0.26, f + 0.2), red, 0.05)
	kit.block(Vector3(-0.17, 0.2, f + 0.16), Vector3(0.17, 0.42, f + 0.42), ModelStyle.matte(Color("#5DAA3E").srgb_to_linear()), 0.04)
	for wx: float in [-0.26, 0.26]:
		for wz: float in [f - 0.2, f + 0.12]:
			kit.cylinder(Vector3(wx - 0.03, 0.08, wz), Vector3(wx + 0.03, 0.08, wz), 0.08, 0.08, 6, dark, true, false)
	kit.cylinder(Vector3(-0.16, 0.25, f + 0.16), Vector3(-0.16, 0.9, -0.12), 0.02, 0.02, 4, metal, false, false)
	kit.cylinder(Vector3(0.16, 0.25, f + 0.16), Vector3(0.16, 0.9, -0.12), 0.02, 0.02, 4, metal, false, false)
	kit.cylinder(Vector3(-0.2, 0.9, -0.12), Vector3(0.2, 0.9, -0.12), 0.025, 0.025, 4, dark, true, false)
	return kit.build()


## A watering can, about 0.35 m: a round green body, a long spout and a
## handle on top.
func _make_can() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var green: Color = ModelStyle.gloss(Color("#2E9E6B").srgb_to_linear())
	var rim: Color = ModelStyle.metal(Color("#D9DEE4").srgb_to_linear())
	kit.cylinder(Vector3(0, -0.15, 0), Vector3(0, 0.08, 0), 0.13, 0.12, 8, green, true, true)
	kit.cylinder(Vector3(0, 0.0, -0.1), Vector3(0, 0.12, -0.36), 0.035, 0.022, 5, green, true, false)
	kit.cylinder(Vector3(0, 0.12, -0.36), Vector3(0, 0.13, -0.4), 0.05, 0.05, 6, rim, true, false)
	kit.cylinder(Vector3(0, 0.08, 0.1), Vector3(0, 0.2, 0.0), 0.02, 0.02, 4, rim, false, false)
	kit.cylinder(Vector3(0, 0.2, 0.0), Vector3(0, 0.08, -0.1), 0.02, 0.02, 4, rim, false, false)
	return kit.build()
