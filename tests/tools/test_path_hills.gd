# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Strokes of the path tool over the hills of the Wide Meadow and of two
## hilly campaign parks, straight and diagonal counted apart: how many are
## one connected line before the plan and after it. A stroke that cannot be
## whole must stop short and say why.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

static var _defs: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _open(scenario: String) -> void:
	park = Park.new(_defs, 5)
	park.scenario.start(park, _defs.scenarios[scenario])
	park.finance.cash = 900_000_000
	rig = Rig.new(park)
	host = rig.host
	host.start_path(false, "")


static func _staircase(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [a]
	for i: int in 24:
		var at: Vector2 = (Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), float(i + 1) / 24.0)
		var tile: Vector2i = Vector2i(floori(at.x), floori(at.y))
		if tile != out[out.size() - 1]:
			var last: Vector2i = out[out.size() - 1]
			# Four-connected, as the tool walks it.
			if tile.x != last.x and tile.y != last.y:
				out.append(Vector2i(tile.x, last.y))
			out.append(tile)
	return out


## True when the pieces, taken in order, meet edge to edge.
static func _whole(pieces: Array) -> bool:
	for i: int in range(1, pieces.size()):
		var a: Array = pieces[i - 1]
		var b: Array = pieces[i]
		var step: Vector2i = Vector2i(int(b[0]) - int(a[0]), int(b[1]) - int(a[1]))
		if not World.DIRS.has(step):
			return false
		var d: int = World.DIRS.find(step)
		var out: int = RideLink._edge(int(a[2]), int(a[3]), d)
		if out < 0 or out != RideLink._edge(int(b[2]), int(b[3]), (d + 2) % 4):
			return false
	return true


## Strokes started at sloped tiles, which are the ones that matter. kind:
## "straight" runs along one axis, "diagonal" is a staircase.
func _sweep(label: String, diagonal: bool, count: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 313
	var w: World = park.world
	var path: PathTool = host.path
	var starts: Array[Vector2i] = []
	for y: int in range(2, w.height - 12, 2):
		for x: int in range(2, w.width - 12, 2):
			var t: Vector2i = Vector2i(x, y)
			if w.tile_top(t) != w.tile_low(t):
				starts.append(t)
	var row: Dictionary = {"tried": 0, "before": 0, "whole": 0, "stops": 0, "silent": 0, "ok_before": 0, "ok_now": 0, "tallest": 0}
	var silent: PackedStringArray = PackedStringArray()
	for n: int in count:
		if starts.is_empty():
			break
		var a: Vector2i = starts[rng.randi_range(0, starts.size() - 1)]
		var b: Vector2i
		if diagonal:
			b = a + Vector2i(rng.randi_range(3, 9) * (1 if rng.randi() % 2 == 0 else -1), rng.randi_range(3, 9) * (1 if rng.randi() % 2 == 0 else -1))
		else:
			var along: int = rng.randi_range(4, 10) * (1 if rng.randi() % 2 == 0 else -1)
			b = a + (Vector2i(along, 0) if rng.randi() % 2 == 0 else Vector2i(0, along))
		if not w.in_map(b):
			continue
		var line: Array[Vector2i] = _staircase(a, b)
		row["tried"] += 1
		if path._line_connects(line, path._heights_today(line, true)):
			row["before"] += 1
		var now: Array = path._heights(line)
		if now.is_empty():
			continue
		if park.check(WorldArea.path_place(path._heights_today(line, false), PathNode.KIND_PATH, "paved")).ok:
			row["ok_before"] += 1
		if park.check(WorldArea.path_place(now, PathNode.KIND_PATH, "paved")).ok:
			row["ok_now"] += 1
		for piece: Array in now:
			var tile: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
			row["tallest"] = maxi(int(row["tallest"]), int(piece[2]) - w.tile_top(tile))
		if _whole(now) and now.size() == line.size():
			row["whole"] += 1
		elif not path._stop_note.is_empty() and _whole(now):
			row["stops"] += 1
		else:
			row["silent"] += 1
			silent.append(str(line.slice(0, 3)))
	print("PATHHILLS| %s %s: tried %d, joined before %d, joined whole now %d, stop short with words %d, broken %d, accepted by the park before %d now %d, tallest post %d m" % [label, "diagonal" if diagonal else "straight", row["tried"], row["before"], row["whole"], row["stops"], row["silent"], row["ok_before"], row["ok_now"], row["tallest"]])
	row["silent_list"] = silent
	return row


func _check(label: String) -> void:
	for diagonal: bool in [false, true]:
		var row: Dictionary = _sweep(label, diagonal, 150)
		assert_true(int(row["tried"]) > 20, "%s: enough strokes" % label)
		assert_true(int(row["whole"]) >= int(row["before"]), "%s: no stroke got worse" % label)
		assert_eq(int(row["silent"]), 0, "%s: strokes that are broken and say nothing: %s" % [label, str(row["silent_list"])])


func test_the_wide_meadow_hill() -> void:
	_open("sandbox_meadow")
	_check("sandbox_meadow")


func test_redrock_canyon() -> void:
	_open("s11_redrock_canyon")
	_check("s11_redrock_canyon")


func test_glassridge_heights() -> void:
	_open("s18_glassridge_heights")
	_check("s18_glassridge_heights")
