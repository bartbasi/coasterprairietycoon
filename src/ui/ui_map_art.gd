# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiMapArt
extends RefCounted
## A small isometric picture of a scenario's land, drawn by code from the
## scenario's map recipe: hills and hollows, water, paint, the owned land (one
## rectangle or a list of them) with a white outline, land for sale (striped),
## the road and start path, and the gate. A map drawn tile by tile in the
## scenario editor (the "corners" form) is drawn from its own grids. One job paints one picture in
## slices (`advance` takes a time budget), so the screen never waits for it. The
## finished texture is kept in `cache` by scenario id.
##
## It follows the recipe in SCENARIOS 24.1 closely, but it does not smooth the
## ground and it samples a big map every few tiles. It is a picture, not the map.

## Half the width of one sample's diamond, in pixels.
const A: int = 4
## Samples along the longer side of the map.
const MAX_SAMPLES: int = 48
const SKY_STAGE: Color = Color("cfeaff")
const PATH_COLOR: Color = Color("f4e3c3")
const OWNED_A: Color = Color("7fcb4f")
const OWNED_B: Color = Color("6dbd45")
const OUTSIDE: Color = Color("5f9d52")
const STONE: Color = Color("b9b2a0")
const SHALLOW: Color = Color("4fd6e0")
const DEEP: Color = Color("1488c8")
const EDGE_LINE: Color = Color("ffffff")
const GATE_POST: Color = Color("f0353f")
const GATE_BAR: Color = Color("ffd02e")
## Land for sale: every other row of pixels is this gold, so it reads without color.
const SALE_STRIPE: Color = Color("f2c14e")
## Ground paint by the sim's names (StartingPark.PAINTS). Grass keeps the green.
const PAINT_COLORS: Dictionary[String, Color] = {
	"short_grass": Color("94dc62"), "sand": Color("ecd699"), "dirt": Color("b0805a"), "rock": Color("a3a6ad"),
}
## Pixels of top diamond rows: half width of each of its four rows.
const ROWS: Array[int] = [2, 4, 4, 2]
## The most ground shown below the highest point, in meters.
const MAX_DEPTH_M: int = 26
const TREE_DOT: Color = Color("2f7d3a")
const ROCK_DOT: Color = Color("7d7a72")
const LANDMARK_DOT: Color = Color("e8574a")
const LANDMARK_RIM: Color = Color("ffffff")

enum Phase { HILLS, PREPARE, PAINT, OUTLINE, SCENERY, DONE }

## Finished pictures by scenario id.
static var cache: Dictionary[String, Texture2D] = {}
## The definitions the scenery dots are read with. The app shell sets it. Without
## it a picture has no dots.
static var defs: DefLibrary = null
## Tasks of pictures dropped before they finished, waited for later.
static var _orphans: Array[int] = []
## Pictures dropped while their worker task still ran. They stay alive until it ends.
static var _busy: Array[UiMapArt] = []

## True to draw a dot for each tree and rock the map starts with, and a larger
## one for each landmark. Pictures that show a map being drawn leave it off.
var dots: bool = false
## True to read the ground on a worker task. A big map takes up to a quarter of
## a second to prepare, which would stall a frame. Only the sandbox page asks.
## Call release() before dropping a picture that may still be preparing.
var threaded: bool = false

var def: ScenarioDef
var image: Image = null
var phase: Phase = Phase.HILLS

var _w: int = 0
var _h: int = 0
var _cols: int = 0
var _step: int = 1
var _corners: PackedInt32Array = PackedInt32Array()
var _hills: Array = []
var _hill_at: int = 0
var _base: int = 12
var _n: int = 0
var _m: int = 0
var _hmin: int = 0
var _hmax: int = 0
## The lowest height drawn: the sides of the picture stop here.
var _floor: int = 0
var _z: float = 1.0
## Per tile: the water level (0 dry), owned (1), the sale price (0 not for sale)
## and the paint (an index into StartingPark.PAINTS).
var _water_t: PackedInt32Array = PackedInt32Array()
var _owned_t: PackedByteArray = PackedByteArray()
var _sale_t: PackedInt32Array = PackedInt32Array()
var _paint_t: PackedByteArray = PackedByteArray()
var _explicit: bool = false
## Per sample: the height it was drawn at, for the outline.
var _drawn: PackedFloat32Array = PackedFloat32Array()
var _path: Dictionary[Vector2i, bool] = {}
var _gate: Vector2i = Vector2i(-1, -1)
var _diag: int = 0
## The scenery list is read by a worker task: building a map takes up to two
## seconds. The task writes into _box, so it never holds this object.
var _task: int = -1
var _prep_task: int = -1
var _box: Array[Dictionary] = []


func _init(scenario: ScenarioDef) -> void:
	def = scenario
	var recipe: Dictionary = scenario.map
	_w = clampi(scenario.map_size.x, 4, 256)
	_h = clampi(scenario.map_size.y, 4, 256)
	_cols = _w + 1
	_base = _int(recipe.get("base"), 12, 0, 255)
	_corners.resize(_cols * (_h + 1))
	_corners.fill(_base)
	var drawn_corners: PackedInt32Array = StartingPark.rows(recipe.get("corners"), _h + 1, _cols, 0, World.MAX_HEIGHT)
	if drawn_corners.size() == _corners.size():
		_corners = drawn_corners
		_explicit = true
	var list: Variant = recipe.get("hills")
	_hills = list if list is Array and not _explicit else []
	_step = maxi(1, ceili(float(maxi(_w, _h)) / MAX_SAMPLES))
	_n = ceili(float(_w) / _step)
	_m = ceili(float(_h) / _step)


## True once the picture is finished.
func is_done() -> bool:
	return phase == Phase.DONE


## Works for about this many microseconds, then returns. True when finished.
func advance(budget_usec: int) -> bool:
	var stop: int = Time.get_ticks_usec() + budget_usec
	while phase != Phase.DONE:
		match phase:
			Phase.HILLS:
				while _hill_at < _hills.size():
					_add_hill(_hills[_hill_at])
					_hill_at += 1
					if Time.get_ticks_usec() >= stop:
						return false
				if threaded:
					_prep_task = WorkerThreadPool.add_task(_prepare)
					phase = Phase.PREPARE
				else:
					_prepare()
					phase = Phase.PAINT
			Phase.PREPARE:
				if not WorkerThreadPool.is_task_completed(_prep_task):
					return false
				WorkerThreadPool.wait_for_task_completion(_prep_task)
				_prep_task = -1
				phase = Phase.PAINT
			Phase.PAINT:
				while _diag < _n + _m - 1:
					_paint_diagonal(_diag)
					_diag += 1
					if Time.get_ticks_usec() >= stop:
						return false
				phase = Phase.OUTLINE
			Phase.OUTLINE:
				_outline()
				if dots and defs != null and not def.designer:
					_reap()
					_task = WorkerThreadPool.add_task(UiMapArt._read_scenery.bind(defs, def, _box))
				phase = Phase.SCENERY
			Phase.SCENERY:
				if _task >= 0:
					if not WorkerThreadPool.is_task_completed(_task):
						return false
					WorkerThreadPool.wait_for_task_completion(_task)
					_task = -1
					_draw_scenery()
				_gate_marker()
				phase = Phase.DONE
	return true


## The list of trees, rocks and landmarks. Runs on a worker.
static func _read_scenery(library: DefLibrary, scenario: ScenarioDef, into: Array[Dictionary]) -> void:
	into.append_array(ScenarioState.map_scenery(library, scenario))


## One dot for each tree and rock, a larger one for each landmark.
func _draw_scenery() -> void:
	for item: Dictionary in _box:
		var x: int = clampi(int(item["x"]), 0, _w - 1)
		var y: int = clampi(int(item["y"]), 0, _h - 1)
		var at: Vector2 = _screen_f((x + 0.5) / _step - 0.5, (y + 0.5) / _step - 0.5, float(_corner(x, y)))
		var px: int = roundi(at.x)
		var py: int = roundi(at.y)
		var id: String = str(item["def"])
		if int(item["size"]) >= 2:
			image.fill_rect(Rect2i(px - 3, py - 6, 6, 6), LANDMARK_RIM)
			image.fill_rect(Rect2i(px - 2, py - 5, 4, 4), LANDMARK_DOT)
		else:
			var rock: bool = id.contains("rock") or id.contains("boulder") or id.contains("stone")
			image.fill_rect(Rect2i(px - 1, py - 3, 3, 3), ROCK_DOT if rock else TREE_DOT)


## A picture dropped half way leaves its task to be reaped by the next one.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		_orphans.append(_task)


## Call before dropping a picture half way: when its worker task still runs,
## the picture is kept until the task ends, so the task never writes into a
## freed object.
func release() -> void:
	if _prep_task >= 0:
		_busy.append(self)


## Waits for this picture's worker tasks to end. Used when a picture is dropped
## at the end of a screen or when the app closes: the engine must not shut down
## while a worker still runs script code, or it crashes on the way out.
func wait_for_tasks() -> void:
	if _prep_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_prep_task)
		_prep_task = -1
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Waits for every task of every dropped picture.
static func finish_all() -> void:
	for job: UiMapArt in _busy:
		job.wait_for_tasks()
	_busy.clear()
	for task: int in _orphans:
		WorkerThreadPool.wait_for_task_completion(task)
	_orphans.clear()


## Waits for the tasks of dropped pictures that have finished.
static func _reap() -> void:
	for i: int in range(_busy.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_busy[i]._prep_task):
			WorkerThreadPool.wait_for_task_completion(_busy[i]._prep_task)
			_busy[i]._prep_task = -1
			_busy.remove_at(i)
	for i: int in range(_orphans.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_orphans[i]):
			WorkerThreadPool.wait_for_task_completion(_orphans[i])
			_orphans.remove_at(i)


## Paints the whole picture at once. For tests and tools.
func finish() -> Image:
	while not advance(1000000):
		pass
	return image


## The picture as a texture, kept in the cache. Null until it is finished.
static func texture_for(scenario_id: String) -> Texture2D:
	return cache.get(scenario_id)


func make_texture() -> Texture2D:
	if image == null or phase != Phase.DONE:
		return null
	var tex: ImageTexture = ImageTexture.create_from_image(image)
	cache[def.id] = tex
	return tex


# Reading the recipe -----------------------------------------------------------

static func _int(v: Variant, fallback: int, lo: int, hi: int) -> int:
	return int(v) if CommandInput.is_int(v, lo, hi) else fallback


func _add_hill(item: Variant) -> void:
	if not (item is Dictionary):
		return
	var hill: Dictionary = item
	var x0: int = _int(hill.get("x"), 0, -256, 512)
	var y0: int = _int(hill.get("y"), 0, -256, 512)
	var r: int = _int(hill.get("r"), 0, 0, 128)
	var h: int = _int(hill.get("h"), 0, -64, 64)
	if r == 0 or h == 0:
		return
	for y: int in range(maxi(0, y0 - r), mini(_h, y0 + r) + 1):
		for x: int in range(maxi(0, x0 - r), mini(_w, x0 + r) + 1):
			var add: int = ScenarioState.hill_height(h, r, (x - x0) * (x - x0) + (y - y0) * (y - y0))
			if add != 0:
				_corners[y * _cols + x] += add


func _corner(x: int, y: int) -> int:
	return _corners[clampi(y, 0, _h) * _cols + clampi(x, 0, _w)]


## Everything that needs the finished ground: the extent, the image, the water,
## the owned land, the road and the start path.
func _prepare() -> void:
	# Terraces come after the hills, as in the game (SCENARIOS 27.5).
	if not _explicit:
		_corners = MapShapes.apply_terraces(_corners, _w, _h, def.map)
	_hmin = 1 << 20
	_hmax = -(1 << 20)
	for c: int in _corners:
		_hmin = mini(_hmin, c)
		_hmax = maxi(_hmax, c)
	var recipe: Dictionary = def.map
	if _explicit:
		_base = _hmin
	_read_tiles(recipe)
	for level: int in _water_t:
		_hmax = maxi(_hmax, level)
	_find_paths(recipe)
	_floor = maxi(_hmin, _hmax - MAX_DEPTH_M)
	var rise: float = maxf(1.0, float(_hmax - _floor))
	_z = minf(A * 0.75 / _step, 0.45 * (_n + _m) * (A * 0.5) / rise)
	var width: int = (_n + _m - 1) * A + 8
	var height: int = (_n + _m - 2) * (A / 2) + 4 + ceili(rise * _z) + 10
	image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	_drawn.resize(_n * _m)
	_drawn.fill(float(_floor))


## Marks the samples the road, the start path and the gate cover.
func _find_paths(recipe: Dictionary) -> void:
	var gate: Variant = recipe.get("gate")
	var gate_tile: Vector2i = Vector2i(-1, -1)
	if gate is Dictionary:
		gate_tile = Vector2i(_int((gate as Dictionary).get("x"), -1, 0, 255), _int((gate as Dictionary).get("y"), -1, 0, 255))
	if gate_tile.x >= 0:
		_gate = Vector2i(gate_tile.x / _step, gate_tile.y / _step)
		var from_value: Variant = recipe.get("road_from")
		if from_value is Array and (from_value as Array).size() == 2:
			var f: Array = from_value
			var from: Vector2i = Vector2i(_int(f[0], gate_tile.x, 0, 255), _int(f[1], gate_tile.y, 0, 255))
			for t: Vector2i in ScenarioState.road_tiles(from, gate_tile):
				_path[Vector2i(t.x / _step, t.y / _step)] = true
		_path[_gate] = true
	if _explicit:
		for stroke: Variant in SimRead.array_at(recipe, "road", StartingPark.MAX_STROKES):
			if not (stroke is Array):
				continue
			for value: Variant in stroke:
				if value is Array and (value as Array).size() >= 2 and SimRead.is_int_in(value[0], 0, 255) and SimRead.is_int_in(value[1], 0, 255):
					_path[Vector2i(int(value[0]) / _step, int(value[1]) / _step)] = true
	var path_list: Variant = recipe.get("start_path")
	if path_list is Array:
		for item: Variant in path_list:
			if item is Array and (item as Array).size() == 2:
				var t: Array = item
				_path[Vector2i(_int(t[0], 0, 0, 255) / _step, _int(t[1], 0, 0, 255) / _step)] = true


## The land from the recipe: water, owned land, land for sale and paint, one
## value for each tile. A map drawn in the editor holds these as grids.
func _read_tiles(recipe: Dictionary) -> void:
	var count: int = _w * _h
	_water_t.resize(count)
	_owned_t.resize(count)
	_sale_t.resize(count)
	_paint_t.resize(count)
	if _explicit:
		var water: PackedInt32Array = StartingPark.rows(recipe.get("water_tiles"), _h, _w, 0, World.MAX_HEIGHT)
		var owned: PackedInt32Array = StartingPark.rows(recipe.get("owned_tiles"), _h, _w, 0, 1)
		var sale: PackedInt32Array = StartingPark.rows(recipe.get("sale_tiles"), _h, _w, 0, World.MAX_LAND_PRICE)
		var paint: PackedInt32Array = StartingPark.rows(recipe.get("paint_tiles"), _h, _w, 0, StartingPark.PAINTS.size() - 1)
		for i: int in count:
			var low: int = _low_of(i % _w, i / _w)
			if water.size() == count and water[i] > low:
				_water_t[i] = water[i]
			if owned.size() == count:
				_owned_t[i] = owned[i]
			if sale.size() == count and _owned_t[i] == 0:
				_sale_t[i] = sale[i]
			if paint.size() == count:
				_paint_t[i] = paint[i]
		return
	for item: Variant in SimRead.array_at(recipe, "water", 256):
		if not (item is Dictionary):
			continue
		var level: int = SimRead.int_at(item, "level", 0, World.MAX_HEIGHT, 0)
		var shape: Dictionary = MapShapes.read(item, recipe)
		if level == 0 or shape["kind"] == MapShapes.Kind.NONE:
			continue
		var mask: PackedByteArray = MapShapes.tile_mask(shape, _w, _h)
		for y: int in _h:
			for x: int in _w:
				if mask[y * _w + x] == 1 and level > _low_of(x, y):
					_water_t[y * _w + x] = level
	for o: PackedInt32Array in StartingPark.rects(recipe.get("owned")):
		for y: int in range(maxi(0, o[1]), mini(_h - 1, o[3]) + 1):
			for x: int in range(maxi(0, o[0]), mini(_w - 1, o[2]) + 1):
				_owned_t[y * _w + x] = 1
	for item: Variant in SimRead.array_at(recipe, "for_sale", 256):
		if not (item is Dictionary):
			continue
		var rect: Variant = SimRead.ints((item as Dictionary).get("rect"), 0, World.MAX_SIZE, 4)
		var price: int = SimRead.int_at(item, "price", 0, World.MAX_LAND_PRICE, 0)
		if rect == null or (rect as PackedInt32Array).size() != 4 or price <= 0:
			continue
		var r: PackedInt32Array = rect
		for y: int in range(maxi(0, r[1]), mini(_h - 1, r[3]) + 1):
			for x: int in range(maxi(0, r[0]), mini(_w - 1, r[2]) + 1):
				if _owned_t[y * _w + x] == 0:
					_sale_t[y * _w + x] = price
	for item: Variant in SimRead.array_at(recipe, "paint", 256):
		if not (item is Dictionary):
			continue
		var value: int = StartingPark.PAINTS.find(SimRead.text_at(item, "paint", ""))
		var shape: Dictionary = MapShapes.read(item, recipe)
		if value < 0 or shape["kind"] == MapShapes.Kind.NONE:
			continue
		var mask: PackedByteArray = MapShapes.tile_mask(shape, _w, _h)
		for i: int in _w * _h:
			if mask[i] == 1:
				_paint_t[i] = value


## The lowest corner of a tile.
func _low_of(x: int, y: int) -> int:
	return mini(mini(_corner(x, y), _corner(x + 1, y)), mini(_corner(x, y + 1), _corner(x + 1, y + 1)))


# Painting ---------------------------------------------------------------------

func _tile_of(i: int, j: int) -> Vector2i:
	return Vector2i(mini(_w - 1, i * _step + _step / 2), mini(_h - 1, j * _step + _step / 2))


## Screen position of the middle of sample (i, j) for a ground height.
func _screen(i: int, j: int, height: float) -> Vector2i:
	var x: int = (i - j + _m - 1) * A + A + 2
	var y: int = (i + j) * (A / 2) + 4 + roundi((_hmax - height) * _z)
	return Vector2i(x, y)


func _paint_diagonal(d: int) -> void:
	for i: int in range(maxi(0, d - _m + 1), mini(_n - 1, d) + 1):
		_paint_sample(i, d - i)


func _paint_sample(i: int, j: int) -> void:
	var t: Vector2i = _tile_of(i, j)
	var c00: int = _corner(t.x, t.y)
	var c10: int = _corner(t.x + 1, t.y)
	var c01: int = _corner(t.x, t.y + 1)
	var c11: int = _corner(t.x + 1, t.y + 1)
	var ground: float = (c00 + c10 + c01 + c11) * 0.25
	var low: int = mini(mini(c00, c10), mini(c01, c11))
	var height: float = maxf(ground, float(_floor))
	var tile_at: int = t.y * _w + t.x
	var wet: int = _water_t[tile_at]
	var for_sale: bool = false
	var color: Color
	if wet > 0:
		height = maxf(float(wet), float(_floor))
		color = SHALLOW.lerp(DEEP, clampf((wet - ground) / 4.0, 0.0, 1.0))
	else:
		var inside: bool = _owned_t[tile_at] == 1
		for_sale = _sale_t[tile_at] > 0
		color = (OWNED_A if (i + j) % 2 == 0 else OWNED_B) if inside else OUTSIDE
		var paint_name: String = StartingPark.PAINTS[_paint_t[tile_at]]
		if PAINT_COLORS.has(paint_name):
			color = PAINT_COLORS[paint_name]
			if not inside:
				color = color.lerp(OUTSIDE, 0.35)
			elif (i + j) % 2 == 1:
				color = color.darkened(0.04)
		var up: float = ground - _base
		if up > 18.0:
			color = color.lerp(STONE, clampf((up - 18.0) / 20.0, 0.0, 0.7))
		elif up > 0.0:
			color = color.lerp(Color("eef8d6"), clampf(up / 60.0, 0.0, 0.3))
		if _path.has(Vector2i(i, j)):
			color = PATH_COLOR
		var slope: float = 0.0 if ground < _floor else float((c10 + c11) - (c00 + c01) + (c01 + c11) - (c00 + c10)) * 0.04 * (_step * 0.5 + 0.5)
		color = color.lightened(clampf(slope, 0.0, 0.3)) if slope >= 0.0 else color.darkened(clampf(-slope, 0.0, 0.3))
	var at: Vector2i = _screen(i, j, height)
	_drawn[i * _m + j] = height
	# The sides, down to the lowest ground in the picture.
	var bottom: int = (i + j) * (A / 2) + 4 + roundi((_hmax - _floor) * _z) + 6
	var top_y: int = at.y - 2
	var left: Color = color.darkened(0.2)
	var right: Color = color.darkened(0.34)
	if wet > 0:
		left = DEEP.darkened(0.1)
		right = DEEP.darkened(0.26)
	var offsets: Array[int] = [-1, 0, 0, -1]
	for k: int in 4:
		var x: int = at.x - A + k * 2
		var edge: Color = left if k < 2 else right
		var end_y: int = bottom + offsets[k]
		if end_y > top_y + 3:
			image.fill_rect(Rect2i(x, top_y + 3, 2, end_y - top_y - 3), edge)
	for row: int in 4:
		var half: int = ROWS[row]
		# Land for sale has a stripe on every other line, so it is not only a color.
		var row_color: Color = SALE_STRIPE if for_sale and (top_y + row) % 2 == 0 else color
		image.fill_rect(Rect2i(at.x - half, top_y + row, half * 2, 1), row_color)


## The white line round the owned land, whatever its shape: on each side of an
## owned sample that has no owned sample beside it. The line sits at the height
## the sample was drawn at.
func _outline() -> void:
	for i: int in _n:
		for j: int in _m:
			if not _owned_sample(i, j):
				continue
			var at: Vector2i = _screen(i, j, _drawn[i * _m + j])
			var top: Vector2i = Vector2i(at.x, at.y - 2)
			var right: Vector2i = Vector2i(at.x + A, at.y)
			var bottom: Vector2i = Vector2i(at.x, at.y + 2)
			var left: Vector2i = Vector2i(at.x - A, at.y)
			if not _owned_sample(i - 1, j):
				_line(top, left)
			if not _owned_sample(i, j - 1):
				_line(top, right)
			if not _owned_sample(i + 1, j):
				_line(right, bottom)
			if not _owned_sample(i, j + 1):
				_line(left, bottom)


func _owned_sample(i: int, j: int) -> bool:
	if i < 0 or j < 0 or i >= _n or j >= _m:
		return false
	var t: Vector2i = _tile_of(i, j)
	return _owned_t[t.y * _w + t.x] == 1


## A line of white dots from a to b.
func _line(a: Vector2i, b: Vector2i) -> void:
	var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
	for k: int in steps + 1:
		var p: Vector2 = Vector2(a).lerp(Vector2(b), float(k) / maxf(1.0, float(steps)))
		var px: int = roundi(p.x)
		var py: int = roundi(p.y)
		if px >= 0 and py >= 0 and px < image.get_width() and py < image.get_height():
			image.set_pixel(px, py, EDGE_LINE)


func _screen_f(i: float, j: float, height: float) -> Vector2:
	return Vector2((i - j + _m - 1) * A + A + 2, (i + j) * (A / 2.0) + 4 + (_hmax - height) * _z)


## Two red posts and a gold bar over the gate.
func _gate_marker() -> void:
	if _gate.x < 0 or _gate.x >= _n or _gate.y >= _m:
		return
	var t: Vector2i = _tile_of(_gate.x, _gate.y)
	var at: Vector2i = _screen(_gate.x, _gate.y, float(_corner(t.x, t.y)))
	image.fill_rect(Rect2i(at.x - 4, at.y - 9, 2, 9), GATE_POST)
	image.fill_rect(Rect2i(at.x + 2, at.y - 9, 2, 9), GATE_POST)
	image.fill_rect(Rect2i(at.x - 5, at.y - 11, 10, 3), GATE_BAR)
