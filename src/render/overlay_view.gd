# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## The views overlays (DESIGN 22.1, UX 7.6 and 15.1) and the ride heights
## labels. Every overlay has a second signal as well as its color: faces,
## count badges, minutes, stripes with initials, numbers and dots, a coin and
## a dashed edge, lamps. The high contrast palette swaps colors only.
##
## It only reads the park: kept values and pure reads (DESIGN 22.9). Nothing
## is built or updated while everything is off. While on, a pass over the
## park runs in slices of about 1.5 ms a frame and is put on screen at its
## end, a few times a second. Three draws: a thin wash that calms the park,
## the tiles, and the marks (letters, badges, faces, icons).

const TILE_SHADER: Shader = preload("res://shaders/overlay_tile.gdshader")
const MARK_SHADER: Shader = preload("res://shaders/overlay_mark.gdshader")
const VEIL_SHADER: Shader = preload("res://shaders/overlay_veil.gdshader")

const KINDS: Array[StringName] = [&"happiness", &"litter", &"queues", &"zones", &"scenery", &"land", &"lit"]

## A new pass starts this long after the last one went on screen.
const PERIOD_S: float = 0.3
## Work per frame for a pass.
const BUDGET_US: int = 1500
## From this zoom (dp per tile edge) nearer, faces over each guest and a
## number on each tile (UX 15.1).
const NEAR_DP: float = 24.0
## Scenery value numbers from this zoom nearer; shading and dots below.
const SCENERY_NUMBERS_DP: float = 32.0
## Floats per MultiMesh instance: transform, color, custom data.
const STRIDE: int = 20
## The letters the marks can show, drawn once from the game's font.
const CHARS: String = "0123456789-+%?minABCDEFGHIJKLMNOPQRSTUVWXYZ"
const FONT_PX: int = 40
## Atlas pixels per dp: a label 20 dp tall is 44 atlas pixels.
const ATLAS_PER_DP: float = 2.2
## Label layout in atlas pixels.
const PILL_H: float = 44.0
const PILL_PAD: float = 11.0
const BASELINE: float = 8.0
## Mark kinds (shaders/overlay_mark.gdshader).
const MK_GLYPH: int = 0
const MK_PILL: int = 1
const MK_BADGE: int = 2
const MK_SMILE: int = 3
const MK_FLAT: int = 4
const MK_FROWN: int = 5
const MK_DROP: int = 6
const MK_COIN: int = 7
const MK_LAMP: int = 8
## Tile patterns and outlines (shaders/overlay_tile.gdshader).
const PT_PLAIN: int = 0
const PT_HATCH: int = 1
const PT_CROSS: int = 2
const PT_DOTS: int = 3
const OL_NONE: int = 0
const OL_SOLID: int = 1
const OL_DASHED: int = 2
## Guest mood bands in thousandths, as the park screens say them.
const HAPPY_FROM: int = 600
const FINE_FROM: int = 400
## Hatch angles for patrol zones, one per staff member in turn.
const ZONE_ANGLES: PackedFloat32Array = [45.0, 135.0, 0.0, 90.0, 22.5, 112.5, 67.5, 157.5]
## Lowest height above the ground that gets a heights label, meters.
const HEIGHT_FROM: float = 2.0

## Palettes: [normal, high contrast]. Mood and waits go good, middle, bad.
const GOOD: Array[Color] = [Color("2f7fd0"), Color("0033cc")]
const MIDDLE: Array[Color] = [Color("e8a317"), Color("ffd400")]
const BAD: Array[Color] = [Color("d4462b"), Color("c4007a")]
const UNKNOWN: Array[Color] = [Color("8c8c96"), Color("5a5a5a")]
const LITTER: Array[Color] = [Color("9a5b2e"), Color("7a3300")]
const VOMIT: Array[Color] = [Color("8cb82a"), Color("00a000")]
const SCENERY: Array[Color] = [Color("9b59d0"), Color("6a00c8")]
const OWNED: Array[Color] = [Color("4f8fd8"), Color("0050e0")]
const FOR_SALE: Array[Color] = [Color("e8a317"), Color("ffb000")]
const NOT_AVAILABLE: Array[Color] = [Color("7a7a84"), Color("303030")]
const COIN: Array[Color] = [Color("f2c230"), Color("ffd400")]
const LIT: Array[Color] = [Color("ffd24a"), Color("ffee00")]
const DARK: Array[Color] = [Color("2c3a5c"), Color("000000")]
const STAFF: Array[Color] = [Color("0072b2"), Color("e69f00"), Color("009e73"), Color("cc79a7"), Color("56b4e9"), Color("d55e00"), Color("f0e442"), Color("7f5fbf")]
const STAFF_HC: Array[Color] = [Color("0000ff"), Color("ff8000"), Color("008000"), Color("ff00ff"), Color("00b0ff"), Color("b00000"), Color("ffff00"), Color("000000")]
const INK: Color = Color("17171f")
## The wash over the park while an overlay is on: [day, night] per palette.
const WASH_DAY: Array[Color] = [Color(0.96, 0.96, 0.93, 0.5), Color(1.0, 1.0, 1.0, 0.62)]
const WASH_NIGHT: Array[Color] = [Color(0.45, 0.48, 0.58, 0.38), Color(0.3, 0.3, 0.3, 0.5)]
## Hatching on unlit paths, light so it reads on a dark night.
const DARK_LINES: Array[Color] = [Color(0.9, 0.92, 0.97, 0.85), Color(1.0, 1.0, 1.0, 1.0)]

var park: Park
var rig: CameraRig
## Passes started and put on screen, for tests and the bench.
var passes_done: int = 0
## Time the last update_view() took, for the bench.
var last_update_us: int = 0

var _kind: StringName = &""
var _heights: bool = false
var _high_contrast: bool = false
var _night: float = 0.0
var _veil: MeshInstance3D
var _tiles: MultiMeshInstance3D
var _marks: MultiMeshInstance3D
var _veil_mat: ShaderMaterial
var _tile_mat: ShaderMaterial
var _mark_mat: ShaderMaterial
var _pass: _Pass = null
var _wait_s: float = 0.0
## Frames left before the nodes and the letter atlas are made while no overlay is
## on, so the first overlay the player turns on does not pay for them (about
## 100 ms). Counted from setup(); 0 when done.
var _idle_frames: int = 0
## Steps of _make_nodes() done (atlas, wash, marks, tiles); idle time makes
## one a frame so no single frame pays for all of them.
var _made_steps: int = 0
var _idle_making: bool = false
var _quad_mesh: ArrayMesh
var _zoom_seen: float = -1.0
var _quarter_seen: int = -1
## Ticks of moving marks count from here (the shader's now).
var _base_tick: int = 0
var _shown_base: int = 0
## Heights candidates, kept while the track and paths stay the same.
var _height_key: int = -1
var _height_list: Array[Dictionary] = []

## Letter shapes from the font: code -> [u, v, w, h, offset x, offset y, advance].
static var _glyphs: Dictionary[int, PackedFloat32Array] = {}
static var _atlas: ImageTexture = null


## One pass over the park: what it found so far, and where it is.
class _Pass extends RefCounted:
	var kind: StringName = &""
	var heights: bool = false
	var near: bool = false
	var zoom_dp: float = 24.0
	var pal: int = 0
	var stage: int = 0
	var cursor: int = 0
	var list: PackedInt32Array = PackedInt32Array()
	var rect: Rect2i = Rect2i()
	var cell: int = 1
	var sums: Dictionary[Vector2i, Vector3] = {}
	var counts: Dictionary[Vector2i, int] = {}
	## Lit paths in a park without night rules: 1 per lit tile (_lit_mask()).
	var lit: PackedByteArray = PackedByteArray()
	var tiles: PackedFloat32Array = PackedFloat32Array()
	var marks: PackedFloat32Array = PackedFloat32Array()
	## Screen rectangles of the labels kept, by 64 px cell, so no two cover
	## each other.
	var taken: Dictionary[Vector2i, PackedFloat32Array] = {}
	var origin: Vector2 = Vector2.ZERO
	var px_per_atlas: float = 0.5
	var base_tick: int = 0


## Frames after the park opens before the overlay's nodes are made in idle time.
const IDLE_MAKE_FRAMES: int = 120


func setup(shown: Park, used_rig: CameraRig = null) -> void:
	park = shown
	if used_rig != null:
		rig = used_rig
	_pass = null
	_wait_s = 0.0
	_height_key = -1
	_height_list.clear()
	_base_tick = park.clock.tick if park != null else 0
	_shown_base = _base_tick
	_idle_frames = IDLE_MAKE_FRAMES if _tiles == null else 0
	_clear()


## One overlay at a time; &"" or an unknown kind turns it off.
func set_kind(kind: StringName) -> void:
	var k: StringName = kind if KINDS.has(kind) else &""
	if k == _kind:
		return
	_kind = k
	_restart()


func kind() -> StringName:
	return _kind


func set_heights(on: bool) -> void:
	if on == _heights:
		return
	_heights = on
	_restart()


func heights_on() -> bool:
	return _heights


func set_high_contrast(on: bool) -> void:
	if on == _high_contrast:
		return
	_high_contrast = on
	_restart()


func high_contrast() -> bool:
	return _high_contrast


## True while anything is shown or being made.
func is_on() -> bool:
	return _kind != &"" or _heights


## Marks and tiles on screen now, for tests.
func shown_counts() -> Vector2i:
	if _tiles == null:
		return Vector2i.ZERO
	return Vector2i(_shown(_tiles.multimesh), _shown(_marks.multimesh))


static func _shown(mm: MultiMesh) -> int:
	if mm.instance_count == 0:
		return 0
	return mm.instance_count if mm.visible_instance_count < 0 else mini(mm.visible_instance_count, mm.instance_count)


## Runs the pass to its end now. For tests and pictures.
func finish_now() -> void:
	if not is_on() or park == null:
		return
	_make_nodes()
	if _pass == null:
		_pass = _start_pass()
	while not _step_pass(_pass, Time.get_ticks_usec() + 1000000000):
		pass
	_upload(_pass)
	_pass = null
	_wait_s = PERIOD_S


## night: 0 day to 1 night. riding: the ride camera is on, so nothing shows.
func update_view(fraction: float, delta: float, night: float = 0.0, riding: bool = false) -> void:
	last_update_us = 0
	if _idle_frames > 0 and not is_on():
		_idle_frames -= 1
		_idle_making = _idle_frames == 0 and park != null and _tiles == null
	elif _idle_making and not is_on() and _tiles == null:
		# Idle frames well after the park opened: one kind of node a frame
		# (atlas, wash, marks, tiles), nothing drawn.
		_make_step()
		if _tiles != null:
			_idle_making = false
			_clear()
		last_update_us = 0
	if park == null or not is_on():
		return
	var start: int = Time.get_ticks_usec()
	_update(fraction, delta, night, riding)
	last_update_us = Time.get_ticks_usec() - start


func _update(fraction: float, delta: float, night: float, riding: bool) -> void:
	_make_nodes()
	visible = not riding
	if riding:
		return
	_night = night
	var hc: int = 1 if _high_contrast else 0
	var wash: Color = WASH_DAY[hc].lerp(WASH_NIGHT[hc], clampf(night, 0.0, 1.0))
	_veil_mat.set_shader_parameter("wash", wash)
	_veil.visible = _kind != &""
	_mark_mat.set_shader_parameter("now", float(park.clock.tick - _shown_base) + fraction)
	_mark_mat.set_shader_parameter("scale", _px_per_dp() / ATLAS_PER_DP)
	if rig != null and (not is_equal_approx(rig.zoom_dp, _zoom_seen) or rig.quarter != _quarter_seen):
		# A new zoom or turn: the next pass lays the labels out again soon.
		_zoom_seen = rig.zoom_dp
		_quarter_seen = rig.quarter
		_wait_s = minf(_wait_s, 0.1)
	if _pass == null:
		_wait_s -= delta
		if _wait_s > 0.0:
			return
		_pass = _start_pass()
	if _step_pass(_pass, Time.get_ticks_usec() + BUDGET_US):
		_upload(_pass)
		_pass = null
		_wait_s = PERIOD_S


func _restart() -> void:
	_pass = null
	_wait_s = 0.0
	if not is_on():
		_clear()
		visible = false
	elif _veil != null:
		_veil.visible = _kind != &""


## Frees what was drawn, so an overlay that is off holds nothing.
func _clear() -> void:
	for mmi: MultiMeshInstance3D in [_tiles, _marks]:
		if mmi != null:
			mmi.multimesh.visible_instance_count = -1
			mmi.multimesh.instance_count = 0
	if _veil != null:
		_veil.visible = false


func _px_per_dp() -> float:
	return rig.px_per_dp if rig != null else 1.0


func _make_nodes() -> void:
	while _tiles == null:
		_make_step()


## Makes the next kind of node. The tiles come last, so _tiles != null means
## everything is made.
func _make_step() -> void:
	match _made_steps:
		0:
			_make_atlas()
		1:
			_make_wash()
		2:
			_make_marks()
		_:
			_tile_mat = ShaderMaterial.new()
			_tile_mat.shader = TILE_SHADER
			_tile_mat.render_priority = 110
			_tiles = _make_layer("Tiles", _quad_mesh, _tile_mat)
	_made_steps += 1


func _make_wash() -> void:
	_quad_mesh = _quad()
	var quad: ArrayMesh = _quad_mesh
	_veil_mat = ShaderMaterial.new()
	_veil_mat.shader = VEIL_SHADER
	_veil_mat.render_priority = 100
	_veil = MeshInstance3D.new()
	_veil.name = "Wash"
	_veil.mesh = quad
	_veil.material_override = _veil_mat
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.custom_aabb = AABB(Vector3(-100000.0, -100000.0, -100000.0), Vector3(200000.0, 200000.0, 200000.0))
	_veil.visible = false
	add_child(_veil)


func _make_marks() -> void:
	_mark_mat = ShaderMaterial.new()
	_mark_mat.shader = MARK_SHADER
	_mark_mat.render_priority = 120
	_mark_mat.set_shader_parameter("atlas", _atlas)
	_mark_mat.set_shader_parameter("atlas_size", Vector2(_atlas.get_size()))
	_mark_mat.set_shader_parameter("ink", INK)
	_marks = _make_layer("Marks", _quad_mesh, _mark_mat)


func _make_layer(label: String, quad: ArrayMesh, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	var box: AABB = _world_box()
	mm.custom_aabb = box
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = box
	add_child(mmi)
	return mmi


func _world_box() -> AABB:
	var w: float = 128.0 * World.TILE
	var h: float = 128.0 * World.TILE
	if park != null:
		w = park.world.width * World.TILE
		h = park.world.height * World.TILE
	return AABB(Vector3(-64.0, -64.0, -64.0), Vector3(w + 128.0, 320.0, h + 128.0))


## A square with corners at UV (0, 0) to (1, 1), white vertex colors.
static func _quad() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3])
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Draws the letters once from the game's font into a small atlas.
static func _make_atlas() -> void:
	if _atlas != null:
		return
	var font: FontVariation = UiTheme.font(700)
	var ts: TextServer = TextServerManager.get_primary_interface()
	var rid: RID = font.get_rids()[0]
	var size: Vector2i = Vector2i(FONT_PX, 0)
	var atlas: Image = Image.create_empty(512, 256, false, Image.FORMAT_LA8)
	atlas.fill(Color(1, 1, 1, 0))
	var pen: Vector2i = Vector2i(1, 1)
	var row_h: int = 0
	var pages: Dictionary[int, Image] = {}
	for i: int in CHARS.length():
		var code: int = CHARS.unicode_at(i)
		ts.font_render_range(rid, size, code, code)
	for i: int in CHARS.length():
		var code: int = CHARS.unicode_at(i)
		var g: int = ts.font_get_glyph_index(rid, FONT_PX, code, 0)
		var uv: Rect2 = ts.font_get_glyph_uv_rect(rid, size, g)
		var page: int = ts.font_get_glyph_texture_idx(rid, size, g)
		var off: Vector2 = ts.font_get_glyph_offset(rid, size, g)
		var adv: Vector2 = ts.font_get_glyph_advance(rid, FONT_PX, g)
		if not pages.has(page):
			var img: Image = ts.font_get_texture_image(rid, size, page)
			if img != null and img.get_format() != Image.FORMAT_LA8:
				img.convert(Image.FORMAT_LA8)
			pages[page] = img
		var src: Image = pages[page]
		var w: int = int(uv.size.x)
		var h: int = int(uv.size.y)
		if pen.x + w + 2 > atlas.get_width():
			pen = Vector2i(1, pen.y + row_h + 2)
			row_h = 0
		if src != null and w > 0 and h > 0 and pen.y + h < atlas.get_height():
			atlas.blit_rect(src, Rect2i(Vector2i(uv.position), Vector2i(w, h)), pen)
		_glyphs[code] = PackedFloat32Array([pen.x, pen.y, w, h, off.x, off.y, adv.x])
		pen.x += w + 2
		row_h = maxi(row_h, h)
	_atlas = ImageTexture.create_from_image(atlas)


# ---------------------------------------------------------------- passes


func _start_pass() -> _Pass:
	var p: _Pass = _Pass.new()
	p.kind = _kind
	p.heights = _heights
	p.zoom_dp = rig.zoom_dp if rig != null else CameraRig.ZOOM_START
	p.near = p.zoom_dp >= NEAR_DP
	p.pal = 1 if _high_contrast else 0
	p.px_per_atlas = _px_per_dp() / ATLAS_PER_DP
	if rig != null:
		p.origin = rig.to_screen(rig.focus)
	# Moving marks count ticks from a base that is moved on now and then, so
	# the numbers stay small.
	if park.clock.tick - _base_tick > 30000 or park.clock.tick < _base_tick:
		_base_tick = park.clock.tick
	p.base_tick = _base_tick
	p.stage = 0
	_begin_stage(p)
	return p


## Each pass has up to two stages: the overlay, then the heights labels.
func _stage_kind(p: _Pass) -> StringName:
	if p.stage == 0:
		return p.kind if p.kind != &"" else (&"heights" if p.heights else &"")
	if p.stage == 1 and p.kind != &"" and p.heights:
		return &"heights"
	return &""


func _begin_stage(p: _Pass) -> void:
	p.cursor = 0
	p.list = PackedInt32Array()
	p.sums.clear()
	p.counts.clear()
	match _stage_kind(p):
		&"happiness":
			p.list = park.guests.ids.duplicate()
			# Far out, one number per cell: as many tiles as a label is wide.
			p.cell = maxi(1, ceili(48.0 / maxf(p.zoom_dp, 1.0)))
		&"litter":
			p.list = park.world.paths.ids.duplicate()
		&"lit":
			p.list = park.world.paths.ids.duplicate()
			if not park.day_night.enabled:
				p.lit = _lit_mask()
		&"queues":
			p.list = park.rides.ids.duplicate()
		&"zones":
			p.list = park.staff.ids.duplicate()
		&"scenery", &"land":
			p.rect = _view_rect()
			p.cell = maxi(1, ceili(40.0 / maxf(p.zoom_dp, 1.0)))
		&"heights":
			_collect_heights()


## Runs the pass until the deadline. True when it is done.
func _step_pass(p: _Pass, deadline: int) -> bool:
	while true:
		var stage: StringName = _stage_kind(p)
		if stage == &"":
			return true
		var done: bool = false
		match stage:
			&"happiness":
				done = _step_happiness(p, deadline)
			&"litter":
				done = _step_litter(p, deadline)
			&"queues":
				done = _step_queues(p, deadline)
			&"zones":
				done = _step_zones(p, deadline)
			&"scenery":
				done = _step_scenery(p, deadline)
			&"land":
				done = _step_land(p, deadline)
			&"lit":
				done = _step_lit(p, deadline)
			&"heights":
				done = _step_heights(p, deadline)
		if not done:
			return false
		p.stage += 1
		_begin_stage(p)
	return true


func _upload(p: _Pass) -> void:
	_shown_base = p.base_tick
	_put(_tiles, p.tiles)
	_put(_marks, p.marks)
	passes_done += 1


static func _put(mmi: MultiMeshInstance3D, buf: PackedFloat32Array) -> void:
	@warning_ignore("integer_division")
	var n: int = buf.size() / STRIDE
	var mm: MultiMesh = mmi.multimesh
	var cap: int = mm.instance_count
	if n > cap or (cap > 256 and n < cap / 4):
		cap = 64
		while cap < n:
			cap *= 2
		mm.instance_count = cap
	if cap == 0:
		return
	if buf.size() < cap * STRIDE:
		buf.resize(cap * STRIDE)
	mm.buffer = buf
	mm.visible_instance_count = n


# ---------------------------------------------------------------- the overlays


func _step_happiness(p: _Pass, deadline: int) -> bool:
	var tick: int = park.clock.tick
	while p.cursor < p.list.size():
		if (p.cursor & 31) == 0 and Time.get_ticks_usec() > deadline:
			return false
		var g: Guest = park.guests.by_id.get(p.list[p.cursor])
		p.cursor += 1
		if g == null or not g.is_on_path():
			continue
		if p.near:
			var kind: int = MK_SMILE if g.happiness >= HAPPY_FROM * 1000 else (MK_FLAT if g.happiness >= FINE_FROM * 1000 else MK_FROWN)
			var up: Vector3 = Vector3(0.0, 3.1, 0.0)
			_mark(p, g.seg_a + up, g.seg_b + up, float(g.seg_t0 - p.base_tick), float(g.seg_t1 - p.base_tick), Vector2(-17.0, 0.0), kind, _mood_color(g.happiness, p.pal), Vector4(0.0, 0.0, 34.0, 34.0))
		else:
			var at: Vector3 = g.position_at(tick)
			var c: Vector2i = Vector2i(floori(at.x / (World.TILE * p.cell)), floori(at.z / (World.TILE * p.cell)))
			p.sums[c] = p.sums.get(c, Vector3.ZERO) + Vector3(float(g.happiness), at.y, 0.0)
			p.counts[c] = p.counts.get(c, 0) + 1
	if p.near:
		return true
	# Far out: the mean mood of each cell as a number on a colored pill.
	var cells: Array[Vector2i] = p.counts.keys()
	cells.sort()
	for c: Vector2i in cells:
		var n: int = p.counts[c]
		var s: Vector3 = p.sums[c]
		var mood: int = int(s.x / n)
		var at: Vector3 = Vector3((c.x + 0.5) * World.TILE * p.cell, s.y / n + 2.0, (c.y + 0.5) * World.TILE * p.cell)
		_label(p, at, str(clampi(roundi(mood / 10000.0), 0, 100)), _mood_color(mood, p.pal))
	return true


func _step_litter(p: _Pass, deadline: int) -> bool:
	var paths: PathGraph = park.world.paths
	var col: Color = LITTER[p.pal]
	while p.cursor < p.list.size():
		if (p.cursor & 31) == 0 and Time.get_ticks_usec() > deadline:
			return false
		var n: PathNode = paths.node(p.list[p.cursor])
		p.cursor += 1
		if n == null or (n.litter <= 0 and n.vomit <= 0):
			continue
		var tint: Color = VOMIT[p.pal] if n.litter <= 0 else col
		tint.a = clampf(0.5 + 0.04 * n.litter, 0.5, 0.8)
		_path_tile(p, n, tint, PT_PLAIN, 0.0, OL_NONE, tint.darkened(0.4))
		var at: Vector3 = n.center() + Vector3(0.0, 1.2, 0.0)
		if n.litter > 0 and n.vomit > 0:
			# Both: the count badge and the drop side by side.
			if _fits(p, at, Vector2(110.0, PILL_H)):
				_badge_text(p, at, Vector2(-50.0, 0.0), str(n.litter), col)
				_drop(p, at, Vector2(6.0, 0.0), n.vomit)
		elif n.litter > 0:
			if _fits(p, at, Vector2(PILL_H, PILL_H)):
				_badge_text(p, at, Vector2(-PILL_H * 0.5, 0.0), str(n.litter), col)
		elif _fits(p, at, Vector2(PILL_H, PILL_H)):
			_drop(p, at, Vector2(-PILL_H * 0.5, 0.0), n.vomit)
	return true


func _step_queues(p: _Pass, deadline: int) -> bool:
	var paths: PathGraph = park.world.paths
	while p.cursor < p.list.size():
		if Time.get_ticks_usec() > deadline:
			return false
		var r: Ride = park.rides.ride(p.list[p.cursor])
		p.cursor += 1
		if r == null or r.queue_nodes.is_empty():
			continue
		var minutes: int = -1
		if r.state == Ride.State.OPEN:
			minutes = ceili(park.rides.expected_wait(park, r) / 60.0)
		var col: Color = UNKNOWN[p.pal]
		if minutes >= 0:
			col = GOOD[p.pal] if minutes <= 5 else (MIDDLE[p.pal] if minutes <= 15 else BAD[p.pal])
		var tint: Color = col
		tint.a = 0.75
		var edge: Color = col.darkened(0.45)
		for id: int in r.queue_nodes:
			var n: PathNode = paths.node(id)
			if n != null:
				_path_tile(p, n, tint, PT_PLAIN, 0.0, OL_SOLID, edge)
		# The label at the end where guests join the line.
		var end: PathNode = paths.node(r.join_node if paths.has(r.join_node) else r.queue_nodes[r.queue_nodes.size() - 1])
		if end == null:
			continue
		_label(p, end.center() + Vector3(0.0, 1.6, 0.0), ("%d min" % minutes) if minutes >= 0 else "-", col)
	return true


func _step_zones(p: _Pass, deadline: int) -> bool:
	var w: World = park.world
	while p.cursor < p.list.size():
		if Time.get_ticks_usec() > deadline:
			return false
		var index: int = p.cursor
		var m: StaffMember = park.staff.member(p.list[index])
		p.cursor += 1
		if m == null or m.zone.is_empty():
			continue
		var colors: Array[Color] = STAFF_HC if p.pal == 1 else STAFF
		var col: Color = colors[index % colors.size()]
		var tint: Color = col
		tint.a = 0.3
		var line: Color = col.darkened(0.25)
		line.a = 0.85
		var angle: float = ZONE_ANGLES[index % ZONE_ANGLES.size()]
		var initials: String = _initials(m.name)
		for code: int in m.zone:
			@warning_ignore("integer_division")
			var cell: Vector2i = Vector2i(code % StaffStore.ZONE_ROW, code / StaffStore.ZONE_ROW)
			var t0: Vector2i = cell * StaffStore.ZONE_CELL
			for y: int in range(t0.y, t0.y + StaffStore.ZONE_CELL):
				for x: int in range(t0.x, t0.x + StaffStore.ZONE_CELL):
					var t: Vector2i = Vector2i(x, y)
					if w.in_map(t):
						_ground_tile(p, t, tint, PT_HATCH, angle, OL_NONE, line)
			# Initials in every cell; a second member in the same cell
			# stacks above the first.
			var mid: Vector2 = (Vector2(t0) + Vector2.ONE * StaffStore.ZONE_CELL * 0.5) * World.TILE
			var stack: int = p.counts.get(cell, 0)
			p.counts[cell] = stack + 1
			var at: Vector3 = Vector3(mid.x, w.ground_at(mid.x, mid.y) + 1.0, mid.y)
			_label(p, at, initials, col, Vector2(0.0, stack * (PILL_H + 4.0)))
	return true


func _step_scenery(p: _Pass, deadline: int) -> bool:
	var w: World = park.world
	var col: Color = SCENERY[p.pal]
	var count: int = p.rect.size.x * p.rect.size.y
	while p.cursor < count:
		if (p.cursor & 31) == 0 and Time.get_ticks_usec() > deadline:
			return false
		@warning_ignore("integer_division")
		var t: Vector2i = p.rect.position + Vector2i(p.cursor % p.rect.size.x, p.cursor / p.rect.size.x)
		p.cursor += 1
		var v: int = w.scenery_near(t)
		if v <= 0:
			continue
		var level: float = clampf(v / 24.0, 0.0, 1.0)
		var tint: Color = col
		tint.a = 0.25 + 0.5 * level
		var line: Color = INK if p.pal == 0 else Color.BLACK
		line.a = 0.7
		if p.zoom_dp >= SCENERY_NUMBERS_DP:
			_ground_tile(p, t, tint, PT_PLAIN, 0.0, OL_NONE, line)
			var mid: Vector2 = (Vector2(t) + Vector2(0.5, 0.5)) * World.TILE
			_label(p, Vector3(mid.x, w.ground_at(mid.x, mid.y) + 0.6, mid.y), str(v), Color.WHITE, Vector2.ZERO, 0.7)
		else:
			# Farther out, dots: more dots, more value.
			_ground_tile(p, t, tint, PT_DOTS, roundf(level * 12.0), OL_NONE, line)
	return true


func _step_land(p: _Pass, deadline: int) -> bool:
	var w: World = park.world
	var count: int = p.rect.size.x * p.rect.size.y
	while p.cursor < count:
		if (p.cursor & 31) == 0 and Time.get_ticks_usec() > deadline:
			return false
		@warning_ignore("integer_division")
		var t: Vector2i = p.rect.position + Vector2i(p.cursor % p.rect.size.x, p.cursor / p.rect.size.x)
		p.cursor += 1
		if w.is_owned(t):
			var own: Color = OWNED[p.pal]
			own.a = 0.35
			_ground_tile(p, t, own, PT_PLAIN, 0.0, OL_NONE, own)
		elif w.is_for_sale(t):
			var sale: Color = FOR_SALE[p.pal]
			sale.a = 0.4
			var edge: Color = FOR_SALE[p.pal].darkened(0.45)
			_ground_tile(p, t, sale, PT_PLAIN, 0.0, OL_DASHED, edge)
			# One coin per cell, so far out they do not cover each other.
			@warning_ignore("integer_division")
			var c: Vector2i = Vector2i(t.x / p.cell, t.y / p.cell)
			if not p.counts.has(c):
				p.counts[c] = 1
				var mid: Vector2 = (Vector2(t) + Vector2(0.5, 0.5)) * World.TILE
				var at: Vector3 = Vector3(mid.x, w.ground_at(mid.x, mid.y) + 0.8, mid.y)
				if _fits(p, at, Vector2(36.0, 36.0)):
					_mark(p, at, at, 0.0, 0.0, Vector2(-18.0, 0.0), MK_COIN, COIN[p.pal], Vector4(0.0, 0.0, 36.0, 36.0))
		else:
			var no: Color = NOT_AVAILABLE[p.pal]
			no.a = 0.4
			var line: Color = NOT_AVAILABLE[p.pal].darkened(0.5)
			line.a = 0.8
			_ground_tile(p, t, no, PT_CROSS, 0.0, OL_NONE, line)
	return true


func _step_lit(p: _Pass, deadline: int) -> bool:
	var paths: PathGraph = park.world.paths
	var dn: DayNight = park.day_night
	# Without the park's night rules the game never counts the light, but
	# night is still drawn: the overlay counts it the same way itself.
	var own: bool = not dn.enabled
	var w: int = park.world.width
	while p.cursor < p.list.size():
		if (p.cursor & 31) == 0 and Time.get_ticks_usec() > deadline:
			return false
		var n: PathNode = paths.node(p.list[p.cursor])
		p.cursor += 1
		if n == null or n.kind == PathNode.KIND_ROAD:
			continue
		var lit_here: bool = p.lit[n.tile.y * w + n.tile.x] != 0 if own else dn.light_count(n.tile) > 0
		if lit_here:
			var lit: Color = LIT[p.pal]
			lit.a = 0.65
			_path_tile(p, n, lit, PT_PLAIN, 0.0, OL_NONE, lit)
			var at: Vector3 = n.center() + Vector3(0.0, 0.9, 0.0)
			if _fits(p, at, Vector2(30.0, 30.0)):
				_mark(p, at, at, 0.0, 0.0, Vector2(-15.0, 0.0), MK_LAMP, LIT[p.pal], Vector4(0.0, 0.0, 30.0, 30.0))
		else:
			var dark: Color = DARK[p.pal]
			dark.a = 0.6
			var line: Color = DARK_LINES[p.pal]
			_path_tile(p, n, dark, PT_HATCH, 45.0, OL_NONE, line)
	return true


## Lit tiles as DayNight counts them (working lamps on paths, ride bodies
## and gates, stalls, each lighting LIGHT_RADIUS tiles round it), read
## only, for a park whose night rules are off.
func _lit_mask() -> PackedByteArray:
	var w: World = park.world
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(w.width * w.height)
	var lamps: Dictionary[String, bool] = {}
	var sources: Array[Vector2i] = []
	for node_id: int in w.paths.ids:
		var n: PathNode = w.paths.node(node_id)
		if n == null:
			continue
		for edge: int in 4:
			var item: String = n.items[edge]
			if item == "" or n.item_broken[edge] != 0:
				continue
			if not lamps.has(item):
				var def: SceneryDef = park.defs.scenery_item(item)
				lamps[item] = def != null and def.role == "lamp"
			if lamps[item]:
				sources.append(n.tile)
	for ride_id: int in park.rides.ids:
		var r: Ride = park.rides.ride(ride_id)
		sources.append_array(r.body_tiles())
		for gate: Vector2i in [r.entrance, r.exit]:
			if gate.x >= 0:
				sources.append(gate)
	for stall_id: int in park.stalls.ids:
		sources.append(park.stalls.stall(stall_id).tile)
	var rad: int = DayNight.LIGHT_RADIUS
	for t: Vector2i in sources:
		for y: int in range(maxi(0, t.y - rad), mini(w.height, t.y + rad + 1)):
			for x: int in range(maxi(0, t.x - rad), mini(w.width, t.x + rad + 1)):
				mask[y * w.width + x] = 1
	return mask


## Heights labels on built track and raised paths, highest first, so the
## thinning keeps the tops.
func _step_heights(p: _Pass, deadline: int) -> bool:
	while p.cursor < _height_list.size():
		if (p.cursor & 15) == 0 and Time.get_ticks_usec() > deadline:
			return false
		var item: Dictionary = _height_list[p.cursor]
		p.cursor += 1
		_label(p, item["at"] as Vector3, "%d m" % int(item["h"]), INK)
	return true


func _collect_heights() -> void:
	var w: World = park.world
	var key: int = w.paths.version * 7919 + w.shape_version * 104729 + park.rides.ids.size()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.track != null:
			key = key * 31 + r.track.version * 3 + r.track.segments.size()
	if key == _height_key:
		return
	_height_key = key
	_height_list.clear()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.track == null:
			continue
		for seg: TrackSegment in r.track.segments:
			var at: Vector3 = seg.position_at(seg.length * 0.5)
			var h: float = at.y - w.ground_at(at.x, at.z)
			if h >= HEIGHT_FROM:
				_height_list.append({"at": at + Vector3(0.0, 1.2, 0.0), "h": roundi(h)})
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n == null:
			continue
		var at: Vector3 = n.center()
		var h: float = at.y - w.ground_at(at.x, at.z)
		if h >= HEIGHT_FROM:
			_height_list.append({"at": at + Vector3(0.0, 1.0, 0.0), "h": roundi(h)})
	_height_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["h"]) > int(b["h"]))


# ---------------------------------------------------------------- drawing helpers


## The tiles the camera may see, with a margin, clamped to the map.
func _view_rect() -> Rect2i:
	var w: World = park.world
	var full: Rect2i = Rect2i(0, 0, w.width, w.height)
	if rig == null or rig.camera() == null:
		return full
	var cam: Camera3D = rig.camera()
	var aspect: float = 16.0 / 9.0
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	if vp != null:
		var size: Vector2 = vp.get_visible_rect().size
		aspect = size.x / maxf(size.y, 1.0)
	# The ground seen is wider than the picture is tall: the view looks down
	# at 33 degrees, across the grid at 45.
	var reach_m: float = maxf(cam.size * aspect, cam.size / sin(deg_to_rad(CameraRig.PITCH_DEG))) * 0.75 + 8.0
	var r: int = ceili(reach_m / World.TILE)
	var c: Vector2i = Vector2i(floori(rig.focus.x / World.TILE), floori(rig.focus.z / World.TILE))
	return Rect2i(c - Vector2i(r, r), Vector2i(r * 2, r * 2)).intersection(full)


func _mood_color(happiness: int, pal: int) -> Color:
	if happiness >= HAPPY_FROM * 1000:
		return GOOD[pal]
	if happiness >= FINE_FROM * 1000:
		return MIDDLE[pal]
	return BAD[pal]


## "Ann Brook" -> "AB": letters the atlas has, at most three.
static func _initials(name: String) -> String:
	var out: String = ""
	for word: String in name.strip_edges().split(" ", false):
		var ch: String = word.left(1).to_upper()
		if ch != "" and _glyphs.has(ch.unicode_at(0)):
			out += ch
		if out.length() >= 3:
			break
	return out if out != "" else "?"


## A path piece's deck as a tile, slopes included.
func _path_tile(p: _Pass, n: PathNode, tint: Color, pattern: int, value: float, outline: int, line: Color) -> void:
	var z: float = float(n.z)
	var hs: Array[float] = [z, z, z, z]
	if n.slope >= 0:
		var rise: float = float(PathNode.SLOPE_RISE)
		# Corners: north west, north east, south west, south east.
		var up: Array = [[0, 1], [1, 3], [2, 3], [0, 2]][n.slope]
		for i: int in up:
			hs[i] += rise
	_tile(p, n.tile, hs, tint, pattern, value, outline, line, 0.22)


## A ground tile, lifted a little more where it slopes.
func _ground_tile(p: _Pass, t: Vector2i, tint: Color, pattern: int, value: float, outline: int, line: Color) -> void:
	var w: World = park.world
	var hs: Array[float] = [float(w.corner(t.x, t.y)), float(w.corner(t.x + 1, t.y)), float(w.corner(t.x, t.y + 1)), float(w.corner(t.x + 1, t.y + 1))]
	var lift: float = 0.12 + 0.25 * (maxf(maxf(hs[0], hs[1]), maxf(hs[2], hs[3])) - minf(minf(hs[0], hs[1]), minf(hs[2], hs[3])))
	if w.is_water(t):
		var wl: float = float(w.water_level(t))
		hs = [wl, wl, wl, wl]
		lift = 0.12
	_tile(p, t, hs, tint, pattern, value, outline, line, lift)


func _tile(p: _Pass, t: Vector2i, hs: Array[float], tint: Color, pattern: int, value: float, outline: int, line: Color, lift: float) -> void:
	# Rows of the 3 by 4 transform (see shaders/overlay_tile.gdshader).
	p.tiles.append_array(PackedFloat32Array([
		float(t.x), hs[0], hs[3], float(outline),
		0.0, hs[1], float(pattern), lift,
		float(t.y), hs[2], value, 0.0,
		tint.r, tint.g, tint.b, tint.a,
		line.r, line.g, line.b, line.a]))


func _mark(p: _Pass, a: Vector3, b: Vector3, t0: float, t1: float, off: Vector2, kind: int, col: Color, rect: Vector4, size: float = 1.0) -> void:
	# Rows of the 3 by 4 transform (see shaders/overlay_mark.gdshader).
	p.marks.append_array(PackedFloat32Array([
		a.x, b.x, t0, off.x,
		a.y, b.y, t1, off.y,
		a.z, b.z, size, float(kind),
		col.r, col.g, col.b, col.a,
		rect.x, rect.y, rect.z, rect.w]))


## The width of a line of text in atlas pixels.
static func _text_width(text: String) -> float:
	var w: float = 0.0
	for i: int in text.length():
		var g: PackedFloat32Array = _glyphs.get(text.unicode_at(i), PackedFloat32Array())
		if g.is_empty():
			w += FONT_PX * 0.3
		else:
			w += g[6]
	return w


## Letters from pen (lower left of the line, at the baseline), in col.
func _glyph_run(p: _Pass, at: Vector3, pen: Vector2, text: String, col: Color, size: float = 1.0) -> void:
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		var g: PackedFloat32Array = _glyphs.get(code, PackedFloat32Array())
		if g.is_empty():
			pen.x += FONT_PX * 0.3
			continue
		if g[2] > 0.0:
			_mark(p, at, at, 0.0, 0.0, Vector2(pen.x + g[4], pen.y - (g[5] + g[3])), MK_GLYPH, col, Vector4(g[0], g[1], g[2], g[3]), size)
		pen.x += g[6]


## Dark or white text, whichever reads on the fill.
static func _ink_on(fill: Color) -> Color:
	return INK if fill.get_luminance() > 0.5 else Color.WHITE


## A label: text on a pill in fill, centered over at, if it covers no other
## label. shift moves it up the screen, in atlas pixels. size scales it.
func _label(p: _Pass, at: Vector3, text: String, fill: Color, shift: Vector2 = Vector2.ZERO, size: float = 1.0) -> void:
	var tw: float = _text_width(text)
	var w: float = maxf(tw + PILL_PAD * 2.0, PILL_H)
	if not _fits(p, at, Vector2(w, PILL_H) * size, shift * size):
		return
	var x0: float = -w * 0.5 + shift.x
	_mark(p, at, at, 0.0, 0.0, Vector2(x0, shift.y), MK_PILL, fill, Vector4(0.0, 0.0, w, PILL_H), size)
	_glyph_run(p, at, Vector2(x0 + (w - tw) * 0.5, shift.y + BASELINE), text, _ink_on(fill), size)


## A round count badge with its number, lower left corner at off.
func _badge_text(p: _Pass, at: Vector3, off: Vector2, text: String, fill: Color) -> void:
	var tw: float = _text_width(text)
	var w: float = maxf(tw + PILL_PAD * 1.4, PILL_H)
	_mark(p, at, at, 0.0, 0.0, off, MK_BADGE if w <= PILL_H else MK_PILL, fill, Vector4(0.0, 0.0, w, PILL_H))
	_glyph_run(p, at, Vector2(off.x + (w - tw) * 0.5, off.y + BASELINE), text, _ink_on(fill))


## The vomit drop, with its count when there is more than one.
func _drop(p: _Pass, at: Vector3, off: Vector2, count: int) -> void:
	_mark(p, at, at, 0.0, 0.0, off, MK_DROP, VOMIT[p.pal], Vector4(0.0, 0.0, PILL_H, PILL_H))
	if count > 1:
		_glyph_run(p, at, Vector2(off.x + PILL_H + 2.0, off.y + BASELINE), str(mini(count, 99)), INK if p.pal == 0 else Color.BLACK)


## True, and the room taken, when a box of size (atlas pixels) centered over
## at covers no label kept before. Pan does not change the answer: positions
## are taken from the screen middle.
func _fits(p: _Pass, at: Vector3, size: Vector2, shift: Vector2 = Vector2.ZERO) -> bool:
	if rig == null:
		return true
	var s: Vector2 = rig.to_screen(at) - p.origin
	var half: Vector2 = size * p.px_per_atlas * 0.5
	var mid: Vector2 = Vector2(s.x + shift.x * p.px_per_atlas, s.y - (shift.y + size.y * 0.5) * p.px_per_atlas)
	var r: Rect2 = Rect2(mid - half, half * 2.0)
	var c0: Vector2i = Vector2i(floori(r.position.x / 64.0), floori(r.position.y / 64.0))
	var c1: Vector2i = Vector2i(floori(r.end.x / 64.0), floori(r.end.y / 64.0))
	for cy: int in range(c0.y, c1.y + 1):
		for cx: int in range(c0.x, c1.x + 1):
			var list: PackedFloat32Array = p.taken.get(Vector2i(cx, cy), PackedFloat32Array())
			for i: int in range(0, list.size(), 4):
				if r.intersects(Rect2(list[i], list[i + 1], list[i + 2], list[i + 3])):
					return false
	for cy: int in range(c0.y, c1.y + 1):
		for cx: int in range(c0.x, c1.x + 1):
			var key: Vector2i = Vector2i(cx, cy)
			var list: PackedFloat32Array = p.taken.get(key, PackedFloat32Array())
			list.append_array(PackedFloat32Array([r.position.x, r.position.y, r.size.x, r.size.y]))
			p.taken[key] = list
	return true
