# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackCatalog
extends RefCounted
## Every piece the builder can place (DESIGN 10.1), built on first use. The
## shapes are worked out from code, never read from a file, and never change
## after they are built, so every park shares them.
##
## make_table() makes a whole table and touches nothing else, so the loading
## thread may make it; use_table() then puts it in use, on the main thread.
## A reader that comes first makes and uses one on the spot.
##
## Sizes (DESIGN 10 lets the coaster-engineer set them):
## - straight, banked straight, bank change, gentle and steep: 1 tile;
## - a slope change that bends up (a valley) takes 3 tiles, one that bends
##   down (a crest) takes 2, so drops pull out gently and hills still float;
## - flat to gentle and back: 1 m of height per tile of the change; gentle
##   to steep and back: 4 m per tile;
## - curves: small 2 by 2 tiles (6 m radius), medium 3 by 3 (10 m), large
##   5 by 5 (18 m); S-bend 3 tiles long, one tile sideways;
## - helix: half a turn, medium (10 m radius, 4 m of height) or large (18 m,
##   8 m), banked at level 1 or 2;
## - vertical loop: medium 5 tiles long, large 7, moving one tile sideways so
##   the way out passes beside the way in.
## Added for the full coaster roster (all appended, so no older id moved):
## - tight curve: a quarter turn inside one tile (2 m), never banked;
## - sloped curve: a small, medium or large quarter turn on a gentle slope,
##   never banked, climbing or dropping a whole number of meters;
## - inline roll: a full roll on a straight, flat line 4 tiles long;
## - corkscrew: a full roll over a 3 m hump, 6 tiles long, moving one tile
##   to the side and ending the way it started, like the vertical loop;
## - half loop: half a loop up to 14 m, then a half roll back to upright on
##   the way back, one tile to the side; or the same run the other way down;
## - vertical: steep to vertical and back over one tile, and vertical
##   straights 8 m tall standing on a tile edge;
## - long slope change: each slope change at twice the length and height,
##   the same shape drawn twice as big, so it bends half as hard. The
##   fastest types need it: at 30 m/s the 3 tile pull out of a drop pushes
##   riders down with about 6 g, the long one about 3.5 g.
## - camelback: gentle up to gentle down over 12 tiles, a hill top that
##   floats riders near 19 m/s.
## Added on 2026-12-26, last in the list:
## - leaning curve: the small, medium and large flat curve, the same line in
##   the same tiles, that enters and leaves level and leans into the turn
##   inside the piece, to bank level 1 or 2 (_lean_curves).

const SIZES: PackedStringArray = ["small", "medium", "large"]
## Tiles of the camelback crest.
const CAMELBACK_TILES: int = 12
const CURVE_TILES: Dictionary = {"small": 2, "medium": 3, "large": 5}
const HELIX_RADIUS: Dictionary = {"medium": 10.0, "large": 18.0}
const HELIX_RISE: Dictionary = {"medium": 4, "large": 8}
const LOOP_TILES: Dictionary = {"medium": 5, "large": 7}
const MAX_STATION: int = 12
const MIN_STATION: int = 2
## Meters between samples on the tight curve (see TrackShapes.from_angles).
const TIGHT_STEP: float = 0.05
const INLINE_TILES: int = 4
## Share of an inline roll or half roll spent easing the roll in, and out.
const ROLL_EASE: float = 0.3
const CORKSCREW_TILES: int = 6
## Height of the hump a corkscrew rolls over, and the share of it spent
## easing the roll in, and out.
const CORKSCREW_RISE: float = 3.0
const CORKSCREW_EASE: float = 0.35
const HALF_LOOP_RISE: int = 14
## The half roll at the top of a half loop is at least this long, in meters.
const HALF_ROLL_MIN: float = 8.0
const VERTICAL_RISE: int = 8
## Height gained by steep to vertical and vertical to steep, over one tile.
const VERTICAL_BEND_RISE: int = 16
## Height lost going over the edge from flat to vertical down, in one tile.
const EDGE_DROP: int = 5

static var _pieces: Dictionary = {}
static var _ids: PackedStringArray = PackedStringArray()
static var _by_entry: Dictionary = {}
static var _stations: Dictionary = {}
## The table in use (use_table), or null before the first one. The statics
## above are its parts, so a lookup takes one step.
static var _table: TrackTable = null


## The piece with this id, or null.
static func piece(id: String) -> TrackPiece:
	_ensure()
	return _pieces.get(id)


## Every piece id, in a fixed order.
static func ids() -> PackedStringArray:
	_ensure()
	return _ids


## Pieces trains can enter at this slope and bank, in a fixed order.
static func entering(slope: int, bank: int) -> Array[TrackPiece]:
	_ensure()
	var list: Array[TrackPiece] = []
	var found: Variant = _by_entry.get(_entry_key(slope, bank))
	if found is Array:
		for p: Variant in found:
			list.append(p as TrackPiece)
	return list


## The station platform piece of a given length in tiles.
static func station(tiles: int) -> TrackPiece:
	_ensure()
	return _stations[clampi(tiles, MIN_STATION, MAX_STATION)]


## True once a table is in use.
static func has_table() -> bool:
	return _table != null


## Makes t the table every reader uses. Main thread only. Does nothing when a
## table is already in use, so the pieces never change under a ride and a
## late table is dropped. A table with no pieces is never used.
static func use_table(t: TrackTable) -> void:
	if _table != null or t == null or t.pieces.is_empty():
		return
	_table = t
	_pieces = t.pieces
	_ids = t.ids
	_by_entry = t.by_entry
	_stations = t.stations
	_overbank_speed = t.overbank_speed


## Tests only: drops the table in use, so the next reader makes a new one.
static func _forget() -> void:
	_table = null
	_pieces = {}
	_ids = PackedStringArray()
	_by_entry = {}
	_stations = {}
	_overbank_speed = 0.0


static func bank_name(bank: int) -> String:
	match bank:
		-2:
			return "l2"
		-1:
			return "l1"
		1:
			return "r1"
		2:
			return "r2"
	return "0"


static func slope_name(slope: int) -> String:
	if slope < 0:
		return "m%d" % -slope
	return "%d" % slope


static func _entry_key(slope: int, bank: int) -> String:
	return "%d,%d" % [slope, bank]


## On first use with no table in use yet, makes one and uses it on the spot.
static func _ensure() -> void:
	if _table == null:
		use_table(make_table())


## Makes a whole new piece table and returns it. It reads and writes no
## static here: whatever it works out on the way (memo: the shapes the long
## pieces share, and the overbanked turn's speed) stays in its own locals,
## so it may run on any thread, the loading thread for one. Nothing reads
## the table until use_table gets it.
static func make_table() -> TrackTable:
	var memo: Dictionary = {}
	var list: Array[TrackPiece] = []
	list.append(_straight_piece("straight", "Straight", "straight", 1.0, 1, 0, 0, 0, 0))
	for b: int in [-2, -1, 1, 2]:
		list.append(_straight_piece("straight_" + bank_name(b), "Banked straight, %s" % _lean_words(b), "straight", 1.3, 1, 0, 0, b, b))
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, -2), Vector2i(-2, -1)]:
		var id: String = "bank_%s_%s" % [bank_name(pair.x), bank_name(pair.y)]
		var words: String = "Bank change, %s to %s" % [_lean_words(pair.x), _lean_words(pair.y)]
		list.append(_straight_piece(id, words, "straight", 1.3, 1, 0, 0, pair.x, pair.y))
	list.append_array(_slopes(memo))
	list.append_array(_curves(memo))
	list.append_array(_sbends())
	list.append_array(_helixes())
	list.append_array(_loops())
	list.append_array(_tight_curves(memo))
	list.append_array(_sloped_curves(memo))
	list.append_array(_inline_rolls())
	list.append_array(_corkscrews())
	list.append_array(_half_loops())
	list.append_array(_verticals(memo))
	list.append_array(_long_slopes(memo))
	list.append_array(_xlong_slopes(memo))
	list.append_array(_edges(memo))
	list.append_array(_tilts())
	list.append(_straight_piece("splash_pool", "Splash pool", "splash_pool", 1.5, 2, 0, 0, 0, 0))
	list.append_array(_steep_drops(memo))
	list.append(_straight_piece("platform", "Station platform", "platform", 3.0, 1, 0, 0, 0, 0))
	list.append(_camelback(memo))
	list.append_array(_xxlong_slopes(memo))
	list.append_array(_xlong_verticals(memo))
	list.append_array(_overbanks(memo))
	list.append_array(_outward_banks(memo))
	list.append_array(_long9_slopes(memo))
	list.append_array(_lean_curves(memo))
	var pieces: Dictionary = {}
	var ids_list: PackedStringArray = PackedStringArray()
	var by_entry: Dictionary = {}
	for p: TrackPiece in list:
		pieces[p.id] = p
		ids_list.append(p.id)
		var key: String = _entry_key(p.slope_in, p.bank_in)
		if not by_entry.has(key):
			by_entry[key] = []
		(by_entry[key] as Array).append(p)
	var stations: Dictionary = {}
	for n: int in range(MIN_STATION, MAX_STATION + 1):
		stations[n] = _straight_piece("station", "Station", "station", 3.0, n, 0, 0, 0, 0)
	var t: TrackTable = TrackTable.new()
	t.pieces = pieces
	t.ids = ids_list
	t.by_entry = by_entry
	t.stations = stations
	t.overbank_speed = float(memo.get("overbank_speed", 0.0))
	return t


static func _lean_words(bank: int) -> String:
	match bank:
		-2:
			return "left 2"
		-1:
			return "left 1"
		1:
			return "right 1"
		2:
			return "right 2"
	return "level"


static func _finish(p: TrackPiece) -> TrackPiece:
	p.units = maxf(0.5, roundf(p.length / 4.0 * 2.0) / 2.0)
	TrackShapes.cover(p)
	return p


## A straight run of tiles at one slope, its roll easing from bank_a to bank_b.
static func _straight_piece(id: String, words: String, family: String, mult: float, tiles: int, slope_a: int, slope_b: int, bank_a: int, bank_b: int) -> TrackPiece:
	var p: TrackPiece = TrackPiece.new()
	p.id = id
	p.name = words
	p.family = family
	p.cost_mult = mult
	p.slope_in = slope_a
	p.slope_out = slope_b
	p.bank_in = bank_a
	p.bank_out = bank_b
	p.next_tile = Vector2i(tiles, 0)
	var theta: float = TrackShapes.pitch(slope_a)
	var run: float = 4.0 * tiles
	var rise: float = run * tan(theta)
	p.rise = roundi(rise)
	var r0: float = TrackShapes.roll(bank_a)
	var r1: float = TrackShapes.roll(bank_b)
	var angles: Callable = func(u: float) -> Vector3:
		return Vector3(0.0, theta, r0 + (r1 - r0) * TrackShapes.smoother(u))
	TrackShapes.from_angles(p, sqrt(run * run + rise * rise), angles, Vector3(0.0, p.rise, -run))
	return _finish(p)


## The plain slope changes, [from, to, tiles, rise], in their fixed order.
## The long ones are these drawn bigger.
static func _slope_rows() -> Array[PackedInt32Array]:
	var rows: Array[PackedInt32Array] = [
		PackedInt32Array([0, 1, 3, 3]), PackedInt32Array([1, 0, 2, 2]),
		PackedInt32Array([0, -1, 2, -2]), PackedInt32Array([-1, 0, 3, -3]),
		PackedInt32Array([1, 2, 3, 12]), PackedInt32Array([2, 1, 2, 8]),
		PackedInt32Array([-1, -2, 2, -8]), PackedInt32Array([-2, -1, 3, -12]),
	]
	return rows


static func _slopes(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for slope: int in [1, -1, 2, -2]:
		var steep: bool = absi(slope) == 2
		var words: String = ("Steep " if steep else "Gentle ") + ("up" if slope > 0 else "down")
		var p: TrackPiece = _straight_piece("slope_%s_%s" % [slope_name(slope), slope_name(slope)], words, "steep_slope" if steep else "gentle_slope", 1.5 if steep else 1.2, 1, slope, slope, 0, 0)
		out.append(p)
	for row: PackedInt32Array in _slope_rows():
		var a: int = row[0]
		var b: int = row[1]
		var steep: bool = absi(a) == 2 or absi(b) == 2
		out.append(_slope_change(memo, a, b, row[2], row[3], "steep_slope" if steep else "gentle_slope", 1.5 if steep else 1.2))
	return out


## A piece that changes the slope from a to b over tiles tiles, climbing rise
## meters, its pitch eased so the curvature is zero at both ends.
## ease: the share of the length the bend spends easing in and out. The rest
## holds a steady bend.
static func _slope_change(memo: Dictionary, a: int, b: int, tiles: int, rise: int, family: String, mult: float, ease: float = TrackShapes.SLOPE_EASE) -> TrackPiece:
	var p: TrackPiece = TrackPiece.new()
	p.id = "slope_%s_%s" % [slope_name(a), slope_name(b)]
	p.name = _slope_words(a, b)
	p.family = family
	p.cost_mult = mult
	p.slope_in = a
	p.slope_out = b
	p.next_tile = Vector2i(tiles, 0)
	p.rise = rise
	var run: float = 4.0 * tiles
	var t0: float = TrackShapes.pitch(a)
	var t1: float = TrackShapes.pitch(b)
	var shape: PackedFloat64Array = _slope_shape(memo, t0, t1, run, float(rise), ease)
	var ramp: float = shape[0]
	var other: float = ease - ramp
	var cos_mean: float = shape[1]
	var angles: Callable = func(u: float) -> Vector3:
		return Vector3(0.0, t0 + (t1 - t0) * TrackShapes.ease_area(u, ramp, other), 0.0)
	TrackShapes.from_angles(p, run / cos_mean, angles, Vector3(0.0, p.rise, -run))
	return _finish(p)


## For a slope change from pitch t0 to t1 climbing rise over run meters and
## easing over the share ease: [the ramp share, the mean cosine of the
## pitch]. Only the climb per meter counts, and a long piece is the plain one
## drawn bigger, so it asks the same: each shape is solved once per table,
## kept in memo (make_table's own), and the long pieces share it. The
## numbers are the very ones a solve of its own would give.
static func _slope_shape(memo: Dictionary, t0: float, t1: float, run: float, rise: float, ease: float) -> PackedFloat64Array:
	var key: Array = [t0, t1, rise / run, ease]
	var known: Variant = memo.get(key)
	if known is PackedFloat64Array:
		return known
	var ramp: float = TrackShapes.solve_slope(t0, t1, run, rise, ease)
	var other: float = ease - ramp
	var cos_mean: float = 0.0
	var n: int = 600
	for k: int in n:
		cos_mean += cos(t0 + (t1 - t0) * TrackShapes.ease_area((k + 0.5) / n, ramp, other))
	cos_mean /= n
	var shape: PackedFloat64Array = PackedFloat64Array([ramp, cos_mean])
	memo[key] = shape
	return shape


## TrackShapes.turn_cos_mean once per table, kept in memo: every quarter turn
## asks for the same one.
static func _turn_cos(memo: Dictionary, total: float) -> float:
	var key: Array = ["turn", total]
	if not memo.has(key):
		memo[key] = TrackShapes.turn_cos_mean(total)
	return float(memo[key])


static func _slope_words(a: int, b: int) -> String:
	var names: Dictionary = {0: "flat", 1: "gentle up", -1: "gentle down", 2: "steep up", -2: "steep down", 3: "vertical up", -3: "vertical down"}
	var text: String = "%s to %s" % [names[a], names[b]]
	return text.left(1).to_upper() + text.substr(1)


static func _curves(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for size: String in SIZES:
		var k: int = CURVE_TILES[size]
		var radius: float = 4.0 * k - 2.0
		var length: float = radius / _turn_cos(memo, PI * 0.5)
		for hand: int in [-1, 1]:
			for level: int in [0, 1, 2]:
				var p: TrackPiece = TrackPiece.new()
				var bank: int = hand * level
				p.id = "curve_%s_%s%s" % [size, "l" if hand < 0 else "r", "" if level == 0 else "_b%d" % level]
				p.name = "%s curve %s%s" % [size.capitalize(), "left" if hand < 0 else "right", ["", ", banked", ", steep bank"][level]]
				p.family = "curve_" + size
				p.cost_mult = 1.1 if level == 0 else 1.3
				p.size = size
				p.hand = hand
				p.bank_in = bank
				p.bank_out = bank
				p.turn = 1 if hand > 0 else 3
				p.next_tile = Vector2i(k - 1, hand * k)
				var beta: float = TrackShapes.roll(bank)
				var angles: Callable = func(u: float) -> Vector3:
					return Vector3(hand * PI * 0.5 * TrackShapes.ease_area(u, TrackShapes.CURVE_EASE, TrackShapes.CURVE_EASE), 0.0, beta)
				TrackShapes.from_angles(p, length, angles, Vector3(hand * radius, 0.0, -radius))
				out.append(_finish(p))
	return out


static func _sbends() -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var solved: PackedFloat64Array = TrackShapes.solve_sbend(12.0, 4.0)
	var d: float = solved[0]
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "sbend_" + ("l" if hand < 0 else "r")
		p.name = "S-bend " + ("left" if hand < 0 else "right")
		p.family = "s_bend"
		p.cost_mult = 1.2
		p.element = "s_bend"
		p.hand = hand
		p.next_tile = Vector2i(3, hand)
		var angles: Callable = func(u: float) -> Vector3:
			var s: float = sin(PI * u)
			return Vector3(hand * d * s * s, 0.0, 0.0)
		TrackShapes.from_angles(p, solved[1], angles, Vector3(hand * 4.0, 0.0, -12.0))
		out.append(_finish(p))
	return out


static func _helixes() -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for size: String in ["medium", "large"]:
		var radius: float = HELIX_RADIUS[size]
		var rise: int = HELIX_RISE[size]
		var solved: PackedFloat64Array = TrackShapes.solve_helix(radius, float(rise))
		var length: float = solved[0]
		var theta_max: float = solved[1]
		var rows: int = floori((2.0 * radius + 2.0) / 4.0)
		for hand: int in [-1, 1]:
			for way: int in [1, -1]:
				for level: int in [1, 2]:
					var p: TrackPiece = TrackPiece.new()
					var bank: int = hand * level
					p.id = "helix_%s_%s_%s_b%d" % [size, "l" if hand < 0 else "r", "up" if way > 0 else "down", level]
					p.name = "Helix %s, %s, %s%s" % ["left" if hand < 0 else "right", "up" if way > 0 else "down", size, "" if level == 1 else ", steep bank"]
					p.family = "helix"
					p.cost_mult = 1.4
					p.element = "helix"
					p.size = size
					p.hand = hand
					p.bank_in = bank
					p.bank_out = bank
					p.turn = 2
					p.rise = way * rise
					p.next_tile = Vector2i(-1, hand * rows)
					var beta: float = TrackShapes.roll(bank)
					var pitch_max: float = way * theta_max
					var angles: Callable = func(u: float) -> Vector3:
						var s: float = sin(PI * u)
						return Vector3(hand * PI * TrackShapes.ease_area(u, TrackShapes.CURVE_EASE, TrackShapes.CURVE_EASE), pitch_max * s * s, beta)
					TrackShapes.from_angles(p, length, angles, Vector3(hand * 2.0 * radius, float(p.rise), 0.0))
					out.append(_finish(p))
	return out


## A loop whose curvature grows evenly to the top and back, so the push into
## the seat builds smoothly. Its way out moves one tile to the side while the
## train is upside down, so it passes beside the way in.
static func _loops() -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	# Forward distance covered by a loop with a center line 1 m long.
	var unit: float = _loop_points(1.0, 0).x
	for size: String in ["medium", "large"]:
		var tiles: int = LOOP_TILES[size]
		var plane_length: float = 4.0 * tiles / unit
		for hand: int in [-1, 1]:
			var p: TrackPiece = TrackPiece.new()
			p.id = "loop_%s_%s" % [size, "l" if hand < 0 else "r"]
			p.name = "Vertical loop, %s, out to the %s" % [size, "left" if hand < 0 else "right"]
			p.family = "vertical_loop"
			p.cost_mult = 2.5
			p.element = "vertical_loop"
			p.size = size
			p.hand = hand
			p.next_tile = Vector2i(tiles, hand)
			var points: PackedVector3Array = PackedVector3Array()
			var ups: PackedVector3Array = PackedVector3Array()
			_loop_points(plane_length, hand, points, ups)
			var exit: Vector3 = Vector3(hand * 4.0, 0.0, -4.0 * tiles)
			TrackShapes.from_points(p, points, ups, exit, Basis.IDENTITY, Basis.IDENTITY)
			out.append(_finish(p))
	return out


## Walks a loop with a center line plane_length long in its plane. Fills
## points and ups when given. Returns Vector2(forward distance, height of the
## top).
static func _loop_points(plane_length: float, hand: int, points: PackedVector3Array = PackedVector3Array(), ups: PackedVector3Array = PackedVector3Array()) -> Vector2:
	var m: int = maxi(400, ceili(plane_length / 0.02))
	var ds: float = plane_length / m
	var c: float = 8.0 * PI / (plane_length * plane_length)
	var x: float = 0.0
	var y: float = 0.0
	var top: float = 0.0
	var fill: bool = hand != 0
	if fill:
		points.append(Vector3.ZERO)
		ups.append(Vector3.UP)
	for k: int in m:
		var s: float = (k + 0.5) * ds
		var phi: float = 0.5 * c * s * s if s <= 0.5 * plane_length else TAU - 0.5 * c * (plane_length - s) * (plane_length - s)
		x += cos(phi) * ds
		y += sin(phi) * ds
		top = maxf(top, y)
		if fill:
			var s1: float = (k + 1) * ds
			var phi1: float = 0.5 * c * s1 * s1 if s1 <= 0.5 * plane_length else TAU - 0.5 * c * (plane_length - s1) * (plane_length - s1)
			var side: float = hand * 4.0 * TrackShapes.smoother(phi1 / TAU)
			points.append(Vector3(side, y, -x))
			ups.append(Vector3(0.0, cos(phi1), sin(phi1)))
	return Vector2(x, top)


# The full roster's pieces -------------------------------------------------------

## A quarter turn inside one tile, for wild mice and spinning coasters
## (DESIGN 10.1). Never banked. Its samples sit closer together than other
## pieces' (TIGHT_STEP), since its bend is so sharp.
static func _tight_curves(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var radius: float = 2.0
	var length: float = radius / _turn_cos(memo, PI * 0.5)
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "curve_tight_" + ("l" if hand < 0 else "r")
		p.name = "Tight curve " + ("left" if hand < 0 else "right")
		p.family = "curve_tight"
		p.cost_mult = 1.1
		p.size = "tight"
		p.hand = hand
		p.turn = 1 if hand > 0 else 3
		p.next_tile = Vector2i(0, hand)
		var angles: Callable = func(u: float) -> Vector3:
			return Vector3(hand * PI * 0.5 * TrackShapes.ease_area(u, TrackShapes.CURVE_EASE, TrackShapes.CURVE_EASE), 0.0, 0.0)
		TrackShapes.from_angles(p, length, angles, Vector3(hand * radius, 0.0, -radius), TIGHT_STEP)
		out.append(_finish(p))
	return out


## A small, medium or large quarter turn on a gentle slope, up or down. Never
## banked. Its pitch is the gentle one at both ends and is eased a little in
## the middle so it climbs a whole number of meters: 5, 8 and 15.
static func _sloped_curves(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for size: String in SIZES:
		var k: int = CURVE_TILES[size]
		var radius: float = 4.0 * k - 2.0
		var plan: float = radius / _turn_cos(memo, PI * 0.5)
		var rise: int = roundi(plan * 0.5)
		var solved: PackedFloat64Array = TrackShapes.solve_sloped_curve(radius, float(rise))
		var length: float = solved[0]
		var delta: float = solved[1]
		for hand: int in [-1, 1]:
			for way: int in [1, -1]:
				var p: TrackPiece = TrackPiece.new()
				p.id = "curve_%s_%s_%s" % [size, "l" if hand < 0 else "r", "up" if way > 0 else "down"]
				p.name = "%s curve %s, %s" % [size.capitalize(), "left" if hand < 0 else "right", "up" if way > 0 else "down"]
				p.family = "curve_" + size
				p.cost_mult = 1.2
				p.size = size
				p.hand = hand
				p.slope_in = way
				p.slope_out = way
				p.turn = 1 if hand > 0 else 3
				p.rise = way * rise
				p.next_tile = Vector2i(k - 1, hand * k)
				var angles: Callable = func(u: float) -> Vector3:
					var s: float = sin(PI * u)
					return Vector3(hand * PI * 0.5 * TrackShapes.ease_area(u, TrackShapes.CURVE_EASE, TrackShapes.CURVE_EASE), way * (TrackShapes.GENTLE + delta * s * s), 0.0)
				TrackShapes.from_angles(p, length, angles, Vector3(hand * radius, float(p.rise), -radius))
				out.append(_finish(p))
	return out


## A full roll on a straight, flat line. The rider feels only gravity, turned
## with the roll, so it rides the same at any speed: hanging at -1 g for a
## moment upside down. Rolls right (clockwise seen from behind) for "r".
static func _inline_rolls() -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var run: float = 4.0 * INLINE_TILES
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "inline_roll_" + ("l" if hand < 0 else "r")
		p.name = "Inline roll " + ("left" if hand < 0 else "right")
		p.family = "inline_roll"
		p.cost_mult = 2.5
		p.element = "inline_roll"
		p.hand = hand
		p.next_tile = Vector2i(INLINE_TILES, 0)
		var angles: Callable = func(u: float) -> Vector3:
			return Vector3(0.0, 0.0, hand * TAU * TrackShapes.ease_area(u, ROLL_EASE, ROLL_EASE))
		TrackShapes.from_angles(p, run, angles, Vector3(0.0, 0.0, -run))
		out.append(_finish(p))
	return out


## A corkscrew: a full roll while the track swings one tile to the side over a
## low hump. The rail is the riders' heart line, so the roll adds no force of
## its own: the track bends toward the side the riders lean to, first one way
## and then the other, and floats over the top with the riders upside down.
## It ends flat, upright and facing the way it started, one tile over. The
## shape was picked by riding many and keeping the one with the least
## sideways push between 11 and 17 m/s: about 0.8 g at worst.
static func _corkscrews() -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var run: float = 4.0 * CORKSCREW_TILES
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "corkscrew_" + ("l" if hand < 0 else "r")
		p.name = "Corkscrew " + ("left" if hand < 0 else "right")
		p.family = "corkscrew"
		p.cost_mult = 2.5
		p.element = "corkscrew"
		p.hand = hand
		p.next_tile = Vector2i(CORKSCREW_TILES, hand)
		var points: PackedVector3Array = PackedVector3Array()
		var ups: PackedVector3Array = PackedVector3Array()
		var m: int = maxi(400, ceili(run / 0.02))
		for i: int in m + 1:
			var x: float = float(i) / m
			# Side: 4 m x smoother(x). Height: a hump whose bend is zero at both
			# ends, rise x 3/4 (sin(pi x) - sin(3 pi x) / 3), top at the middle.
			var side: float = hand * 4.0 * TrackShapes.smoother(x)
			var y: float = CORKSCREW_RISE * 0.75 * (sin(PI * x) - sin(3.0 * PI * x) / 3.0)
			points.append(Vector3(side, y, -run * x))
			var d: Vector3 = Vector3(hand * 120.0 * x * x * (1.0 - x) * (1.0 - x), CORKSCREW_RISE * 0.75 * PI * (cos(PI * x) - cos(3.0 * PI * x)), -run).normalized()
			var right: Vector3 = d.cross(Vector3.UP).normalized()
			var up: Vector3 = right.cross(d)
			var phi: float = hand * TAU * TrackShapes.ease_area(x, CORKSCREW_EASE, CORKSCREW_EASE)
			ups.append(up * cos(phi) + right * sin(phi))
		TrackShapes.from_points(p, points, ups, Vector3(hand * 4.0, 0.0, -run), Basis.IDENTITY, Basis.IDENTITY)
		out.append(_finish(p))
	return out


## A half loop: up through half a loop to HALF_LOOP_RISE meters, upside down
## and heading back, moving one tile to the side on the way up; then a half
## roll back to upright on a straight line along the top, ending on a tile
## edge. The loop's bend grows evenly from nothing, like the vertical loop's,
## and fades out at the top for the roll. The "down" pieces are the same
## track run the other way: a half roll first, then half a loop down.
static func _half_loops() -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var n: int = 2000
	var ms: float = 0.0
	var mc: float = 0.0
	for i: int in n:
		var th: float = PI * _half_loop_turn((i + 0.5) / n)
		ms += sin(th)
		mc += cos(th)
	var climb: float = float(HALF_LOOP_RISE) * n / ms
	var x_top: float = climb * mc / n
	# The roll runs back from the top to a tile edge at least HALF_ROLL_MIN on.
	var nx: int = floori((x_top - 4.0 - HALF_ROLL_MIN) / 4.0)
	var exit_z: float = -4.0 - 4.0 * nx
	var roll: float = exit_z + x_top
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "half_loop_up_" + ("l" if hand < 0 else "r")
		p.name = "Half loop up, out to the " + ("left" if hand < 0 else "right")
		p.family = "half_loop"
		p.cost_mult = 2.5
		p.element = "half_loop"
		p.hand = hand
		p.turn = 2
		p.rise = HALF_LOOP_RISE
		p.next_tile = Vector2i(nx, hand)
		var points: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
		var ups: PackedVector3Array = PackedVector3Array([Vector3.UP])
		var m: int = maxi(400, ceili(climb / 0.02))
		var ds: float = climb / m
		var x: float = 0.0
		var y: float = 0.0
		for i: int in m:
			var th_mid: float = PI * _half_loop_turn((i + 0.5) / m)
			x += cos(th_mid) * ds
			y += sin(th_mid) * ds
			var f: float = _half_loop_turn(float(i + 1) / m)
			points.append(Vector3(hand * 4.0 * TrackShapes.smoother(f), y, -x))
			ups.append(Vector3(0.0, cos(PI * f), sin(PI * f)))
		var top: Vector3 = Vector3(hand * 4.0, float(HALF_LOOP_RISE), -x_top)
		var steps: int = maxi(40, ceili(roll / 0.02))
		for i: int in steps:
			var w: float = float(i + 1) / steps
			var g: float = PI * TrackShapes.ease_area(w, ROLL_EASE, ROLL_EASE)
			points.append(top + Vector3(0.0, 0.0, roll * w))
			ups.append(Vector3(hand * sin(g), -cos(g), 0.0))
		var exit: Vector3 = Vector3(hand * 4.0, float(HALF_LOOP_RISE), exit_z)
		TrackShapes.from_points(p, points, ups, exit, Basis.IDENTITY, TrackShapes.frame(PI, 0.0, 0.0))
		out.append(_finish(p))
	for up_piece: int in 2:
		var src: TrackPiece = out[up_piece]
		var hand: int = -src.hand
		var p: TrackPiece = _reversed(src)
		p.id = "half_loop_down_" + ("l" if hand < 0 else "r")
		p.name = "Half loop down, out to the " + ("left" if hand < 0 else "right")
		p.family = "half_loop"
		p.cost_mult = 2.5
		p.element = "half_loop"
		p.hand = hand
		out.append(_finish(p))
	return out


## How far a half loop has turned, 0 to 1, at u of the way up: its bend grows
## evenly from the start and fades to nothing at the top.
## F(u) = (4 u^2 - u^8) / 3, so F' = 8/3 u (1 - u^6).
static func _half_loop_turn(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	var x2: float = x * x
	var x8: float = x2 * x2 * x2 * x2
	return (4.0 * x2 - x8) / 3.0


## The same track as src, run the other way: it starts where src ends. Only
## for pieces that turn back (turn 2), so the new start already faces -Z.
static func _reversed(src: TrackPiece) -> TrackPiece:
	var p: TrackPiece = TrackPiece.new()
	var n: int = src.pos.size()
	var last: Vector3 = src.pos[n - 1]
	var turn_back: Quaternion = Quaternion(0.0, 1.0, 0.0, 0.0)
	p.pos.resize(n)
	p.rot.resize(n)
	p.curv.resize(n)
	for i: int in n:
		var k: int = n - 1 - i
		p.pos[i] = src.pos[k] - last
		var q4: Vector4 = src.rot[k]
		var q: Quaternion = Quaternion(q4.x, q4.y, q4.z, q4.w) * turn_back
		p.rot[i] = Vector4(q.x, q.y, q.z, q.w)
		p.curv[i] = src.curv[k]
	p.pos[0] = Vector3.ZERO
	p.length = src.length
	p.step = src.step
	p.slope_in = -src.slope_out
	p.slope_out = -src.slope_in
	p.bank_in = -src.bank_out
	p.bank_out = -src.bank_in
	p.turn = src.turn
	p.rise = -src.rise
	# The next tile, from where the track now ends (see TrackPiece.next_tile).
	var exit: Vector3 = p.pos[n - 1]
	var dirs: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	var center: Vector3 = exit + dirs[p.turn] * 2.0
	p.next_tile = Vector2i(roundi((-2.0 - center.z) / 4.0), roundi(center.x / 4.0))
	return p


## Steep to vertical and back over one tile, and vertical straights that stand
## on the tile edge where the bend left them (DESIGN 10.1, Vertical).
static func _verticals(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	out.append(_slope_change(memo, 2, 3, 1, VERTICAL_BEND_RISE, "vertical_slope", 2.0))
	out.append(_slope_change(memo, 3, 2, 1, VERTICAL_BEND_RISE, "vertical_slope", 2.0))
	out.append(_slope_change(memo, -2, -3, 1, -VERTICAL_BEND_RISE, "vertical_slope", 2.0))
	out.append(_slope_change(memo, -3, -2, 1, -VERTICAL_BEND_RISE, "vertical_slope", 2.0))
	for way: int in [1, -1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "slope_%s_%s" % [slope_name(3 * way), slope_name(3 * way)]
		p.name = "Vertical " + ("up" if way > 0 else "down")
		p.family = "vertical_slope"
		p.cost_mult = 2.0
		p.slope_in = 3 * way
		p.slope_out = 3 * way
		p.next_tile = Vector2i(0, 0)
		p.rise = way * VERTICAL_RISE
		var theta: float = TrackShapes.pitch(3 * way)
		var angles: Callable = func(_u: float) -> Vector3:
			return Vector3(0.0, theta, 0.0)
		TrackShapes.from_angles(p, float(VERTICAL_RISE), angles, Vector3(0.0, float(p.rise), 0.0))
		_finish(p)
		# The rail stands on the tile edge, and the cars stick out behind it on
		# the way up and ahead of it on the way down, so it takes both tiles.
		var low: float = minf(0.0, float(p.rise))
		var high: float = maxf(0.0, float(p.rise))
		p.tiles = [PackedFloat64Array([-1.0, 0.0, low, high, 1.0e9, -1.0e9]), PackedFloat64Array([0.0, 0.0, low, high, 1.0e9, -1.0e9])]
		out.append(p)
	return out


## Meters of the trapdoor piece, hinge to end.
const TILT_LENGTH: int = 12


## The trapdoor (RIDES_80 T34, family "tilt"): a flat piece three tiles long,
## hinged where it starts. A train stops on it, it tips nose down with the
## train until it hangs straight down from the hinge, and it lets the train
## go into the vertical track below (TrackRide.tip_angle). Its center line is
## the flat one; its exit is where its end is once tipped: TILT_LENGTH m
## straight down the tile edge at the hinge, slope -3, so the next piece is a
## vertical piece down that stands on that edge. Its boxes take the whole
## sweep: the three tiles ahead down to the bottom, and the tile behind the
## hinge, where the tipped piece hangs on the edge.
static func _tilts() -> Array[TrackPiece]:
	var p: TrackPiece = _straight_piece("tilt_drop", "Trapdoor", "tilt", 3.0, 3, 0, 0, 0, 0)
	p.slope_out = -3
	p.rise = -TILT_LENGTH
	p.next_tile = Vector2i(0, 0)
	var cover: Array[PackedFloat64Array] = []
	for fwd: int in [-1, 0, 1, 2]:
		cover.append(PackedFloat64Array([float(fwd), 0.0, -float(TILT_LENGTH), 0.0, 1.0e9, -1.0e9]))
	p.tiles = cover
	var out: Array[TrackPiece] = [p]
	return out


## The edge of a vertical drop: flat to vertical down in one tile. A train
## creeps over it off a block brake. Its bend eases in fast and tapers out over
## the rest of the piece, so the riders tip over the edge and float, and the
## drop starts high with nothing in between (DESIGN 10.1, Vertical).
static func _edges(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var p: TrackPiece = _slope_change(memo, 0, -3, 1, -EDGE_DROP, "vertical_slope", 2.0, 1.0)
	p.name = "Edge of a vertical drop"
	out.append(p)
	return out


## Short steep drops for rides with a low height limit: flat to steep in 2
## tiles and 5 m, steep back to gentle in 2 tiles and 7 m. With gentle to
## flat (3 m) a steep drop takes 15 m, where the usual pieces need 25 m.
static func _steep_drops(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var p: TrackPiece = _slope_change(memo, 0, -2, 2, -5, "steep_drop", 1.5)
	p.name = "Flat to steep drop"
	out.append(p)
	var q: TrackPiece = _slope_change(memo, -2, -1, 2, -7, "steep_drop", 1.5)
	q.id = "slope_m2_m1_short"
	q.name = "Steep to gentle down, short"
	out.append(q)
	return out


## Long slope changes: every gentle and steep slope change at twice the
## tiles and twice the rise, so the shape is the plain one drawn twice as big
## and its bends are half as sharp. Ids end in "_long".
static func _long_slopes(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for row: PackedInt32Array in _slope_rows():
		var steep: bool = absi(row[0]) == 2 or absi(row[1]) == 2
		var q: TrackPiece = _slope_change(memo, row[0], row[1], 2 * row[2], 2 * row[3], "long_slope", 1.5 if steep else 1.2)
		q.id += "_long"
		q.name += ", long"
		out.append(q)
	return out


## The camelback: one long crest from gentle up to gentle down over
## CAMELBACK_TILES tiles, ending as high as it starts. Its bend eases in,
## holds steady over the top and eases out, the way a slope change does, so
## the float lasts. The fast types get it with their extra long slopes
## (TrackBuilder.COMES_WITH).
static func _camelback(memo: Dictionary) -> TrackPiece:
	var p: TrackPiece = _slope_change(memo, 1, -1, CAMELBACK_TILES, 0, "camelback", 1.5)
	p.id = "camelback"
	p.name = "Camelback"
	return p


## Extra long slope changes for the tallest types: the four that press riders
## into their seats (into a climb and out of a drop) at four times the plain
## piece's tiles and rise, so their bends are half as sharp as the long ones.
## Ids end in "_xlong".
static func _xlong_slopes(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for row: PackedInt32Array in _slope_rows():
		var id: String = "slope_%s_%s" % [slope_name(row[0]), slope_name(row[1])]
		if not ["slope_0_1", "slope_1_2", "slope_m2_m1", "slope_m1_0"].has(id):
			continue
		var steep: bool = absi(row[0]) == 2 or absi(row[1]) == 2
		var q: TrackPiece = _slope_change(memo, row[0], row[1], 4 * row[2], 4 * row[3], "xlong_slope", 1.5 if steep else 1.2)
		q.id += "_xlong"
		q.name += ", extra long"
		out.append(q)
	return out


# Pieces for the tallest and fastest types (RIDES_80 pack l) ----------------------

## Tiles of the longest slope changes (family xxlong_slope).
const XXLONG_TILES: int = 16
## Tiles of the extra long bends between steep and vertical (family
## xlong_vertical).
const XLONG_VERTICAL_TILES: int = 3
## The overbanked turn comes out this many tiles to the side...
const OVERBANK_ROWS: int = 9
## ...spends this share of its length on the crest...
const OVERBANK_CREST: float = 0.25
## ...and is shaped for this roll over the top: 115 degrees.
const OVERBANK_ROLL: float = 2.0071286397934789
## Steps of the overbanked turn's roll table.
const OVERBANK_TABLE: int = 2000
## The outward banked hill leans this far over its top: 45 degrees.
const OUTWARD_ROLL: float = PI / 4.0
## Gravity, m/s^2, as TrackRide has it.
const _G: float = 9.81

## The speed over the top the overbanked turn is shaped for (overbank_speed).
static var _overbank_speed: float = 0.0


## The longest slope changes: flat to gentle up, and gentle down to flat,
## over XXLONG_TILES tiles and as many meters, the plain piece drawn 16/3
## times as big. At a steady 50 m/s the pull-out of a drop presses riders
## down with about 3.5 g, where the extra long one gives 4.4 g. Ids end in
## "_xxlong".
static func _xxlong_slopes(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for row: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0)]:
		var q: TrackPiece = _slope_change(memo, row.x, row.y, XXLONG_TILES, XXLONG_TILES if row.x == 0 else -XXLONG_TILES, "xxlong_slope", 1.2)
		q.id += "_xxlong"
		q.name += ", longest"
		out.append(q)
	return out


## Extra long bends between steep and vertical, up and down: the plain one
## tile bends drawn XLONG_VERTICAL_TILES times as big, so they bend a third
## as hard. At a steady 50 m/s the bend into a vertical climb presses riders
## down with about 3.6 g, where the one tile bend gives about 10 g. Ids end
## in "_xlong".
static func _xlong_verticals(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for row: Vector2i in [Vector2i(2, 3), Vector2i(3, 2), Vector2i(-2, -3), Vector2i(-3, -2)]:
		var q: TrackPiece = _slope_change(memo, row.x, row.y, XLONG_VERTICAL_TILES, signi(row.x) * XLONG_VERTICAL_TILES * VERTICAL_BEND_RISE, "xlong_vertical", 2.0)
		q.id += "_xlong"
		q.name += ", extra long"
		out.append(q)
	return out


## The speed over the top of the overbanked turn its roll is shaped for, in
## m/s. A train that goes in at the gentle climb at v comes over the top at
## sqrt(v^2 - 2 g h), h being how much higher the top is than the ends.
static func overbank_speed() -> float:
	_ensure()
	return _overbank_speed


## The overbanked turn (RIDES_80 T39): half a turn over a crest, in on the
## gentle climb and out on the gentle drop, OVERBANK_ROWS tiles to the side
## and as high as it went in. The heading turns the way a helix's does; the
## pitch holds the gentle climb, crests over the middle OVERBANK_CREST of the
## length, and holds the gentle drop (_overbank_pitch). The roll is the one
## that leaves no sideways push for a train at the speed it is shaped for:
## the push of the turn and of gravity, turned into the seat. On the climb
## that is a steep bank. Over the crest the train is fast enough to float,
## so the push points down and outward, and the track rolls past upright to
## OVERBANK_ROLL, pressing the riders into their seats while they look down
## at the ground. The speed over the top is worked out so the roll there
## comes to OVERBANK_ROLL exactly; lower down the train is faster by the
## height (no friction counted).
static func _overbanks(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var side: float = 4.0 * OVERBANK_ROWS
	var nt: int = OVERBANK_TABLE
	# The share of the length that goes sideways is the mean of sin(heading)
	# x cos(pitch), by the midpoint rule.
	var sx: float = 0.0
	for i: int in nt:
		var u: float = (i + 0.5) / nt
		sx += sin(_overbank_heading(u)) * cos(_overbank_pitch(u))
	var length: float = side * nt / sx
	# For a right turn at nt + 1 even steps: the unrolled rail frame, the
	# height, and the bend (change of the forward direction per meter).
	var frames: Array[Basis] = []
	var y: PackedFloat64Array = PackedFloat64Array()
	var bends: PackedVector3Array = PackedVector3Array()
	y.resize(nt + 1)
	bends.resize(nt + 1)
	var du: float = 0.5 / nt
	for i: int in nt + 1:
		var u: float = float(i) / nt
		frames.append(TrackShapes.frame(_overbank_heading(u), _overbank_pitch(u), 0.0))
		y[i] = 0.0 if i == 0 else y[i - 1] + sin(_overbank_pitch((i - 0.5) / nt)) * length / nt
		bends[i] = Vector3.ZERO
		if i > 0 and i < nt:
			var f0: Vector3 = TrackShapes.forward(_overbank_heading(u - du), _overbank_pitch(u - du))
			var f1: Vector3 = TrackShapes.forward(_overbank_heading(u + du), _overbank_pitch(u + du))
			bends[i] = (f1 - f0) / (2.0 * du * length)
	# Over the top the push is (v^2 kh, g - v^2 kv) along the rail's right
	# and up, kh being the turn's bend and kv the crest's. The roll that
	# lines the seat up with it has tan(roll) = v^2 kh / (g - v^2 kv), so
	# v^2 = g / (kv + kh / tan(roll)).
	var mid: int = int(0.5 * nt)
	var kh: float = bends[mid].dot(frames[mid].x)
	var kv: float = -bends[mid].dot(frames[mid].y)
	var v2_top: float = _G / (kv + kh / tan(OVERBANK_ROLL))
	memo["overbank_speed"] = sqrt(v2_top)
	var roll: PackedFloat64Array = PackedFloat64Array()
	roll.resize(nt + 1)
	for i: int in nt + 1:
		var felt: Vector3 = bends[i] * (v2_top + 2.0 * _G * (y[mid] - y[i])) + Vector3(0.0, _G, 0.0)
		roll[i] = atan2(felt.dot(frames[i].x), felt.dot(frames[i].y))
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "overbank_" + ("l" if hand < 0 else "r")
		p.name = "Overbanked turn " + ("left" if hand < 0 else "right")
		p.family = "overbank"
		p.cost_mult = 1.8
		p.element = "overbank"
		p.hand = hand
		p.slope_in = 1
		p.slope_out = -1
		p.turn = 2
		p.rise = 0
		p.next_tile = Vector2i(-1, hand * OVERBANK_ROWS)
		var angles: Callable = func(u: float) -> Vector3:
			var at: float = clampf(u, 0.0, 1.0) * nt
			var k: int = mini(int(at), nt - 1)
			return Vector3(hand * _overbank_heading(u), _overbank_pitch(u), hand * lerpf(roll[k], roll[k + 1], at - k))
		TrackShapes.from_angles(p, length, angles, Vector3(hand * side, 0.0, 0.0))
		out.append(_finish(p))
	return out


## The overbanked turn's heading at u of the way, for a right turn: half a
## turn eased in and out like a helix's.
static func _overbank_heading(u: float) -> float:
	return PI * TrackShapes.ease_area(u, TrackShapes.CURVE_EASE, TrackShapes.CURVE_EASE)


## The overbanked turn's pitch at u of the way: the gentle climb, a crest over
## the middle OVERBANK_CREST of the length eased the way a slope change is,
## then the gentle drop.
static func _overbank_pitch(u: float) -> float:
	var w: float = (u - 0.5 * (1.0 - OVERBANK_CREST)) / OVERBANK_CREST
	var e: float = 0.5 * TrackShapes.SLOPE_EASE
	return TrackShapes.GENTLE * (1.0 - 2.0 * TrackShapes.ease_area(w, e, e))


## The outward banked hill (RIDES_80 T39): the camelback's crest, gentle up to
## gentle down over CAMELBACK_TILES tiles, leaning to one side over the top
## by OUTWARD_ROLL. Where the crest floats the riders, the lean turns the
## lift out of the seat into a throw up and toward the high side, outward.
## On the climb, where the riders are still pressed down, it stays upright:
## the lean grows from a tenth of the way to four tenths, holds over the top
## and goes back the same way (_outward_lean). The same center line as the
## camelback, so it floats riders at the same speed, near 19 m/s.
static func _outward_banks(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	var run: float = 4.0 * CAMELBACK_TILES
	var t0: float = TrackShapes.pitch(1)
	var t1: float = TrackShapes.pitch(-1)
	# The camelback's own shape (_slope_shape), solved when it was built.
	var shape: PackedFloat64Array = _slope_shape(memo, t0, t1, run, 0.0, TrackShapes.SLOPE_EASE)
	var ramp: float = shape[0]
	var other: float = TrackShapes.SLOPE_EASE - ramp
	var cos_mean: float = shape[1]
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackPiece.new()
		p.id = "outward_bank_" + ("l" if hand < 0 else "r")
		p.name = "Outward banked hill, leaning " + ("left" if hand < 0 else "right")
		p.family = "outward_bank"
		p.cost_mult = 1.6
		p.element = "outward_bank"
		p.hand = hand
		p.slope_in = 1
		p.slope_out = -1
		p.rise = 0
		p.next_tile = Vector2i(CAMELBACK_TILES, 0)
		var angles: Callable = func(u: float) -> Vector3:
			return Vector3(0.0, t0 + (t1 - t0) * TrackShapes.ease_area(u, ramp, other), hand * OUTWARD_ROLL * _outward_lean(u))
		TrackShapes.from_angles(p, run / cos_mean, angles, Vector3(0.0, 0.0, -run))
		out.append(_finish(p))
	return out


## How far the outward banked hill leans at u of the way, 0 to 1: none for
## the first tenth, growing smoothly to all of it at four tenths, all of it
## over the top, and back the same way.
static func _outward_lean(u: float) -> float:
	return TrackShapes.smoother((0.4 - absf(u - 0.5)) / 0.3)


## How many times the plain piece the nine tile slope changes are drawn.
const LONG9_SCALE: int = 3


## The nine tile slope changes: gentle up to steep up, and steep down to
## gentle down, the plain piece drawn LONG9_SCALE times as big, 9 tiles and
## 36 m. They sit between the long ones (6 tiles, 24 m) and the extra long
## ones (12 tiles, 48 m), so a whole vertical drop fits under 115 m: the
## edge 5 m, a vertical piece 8 m, the extra long vertical bend 48 m, this
## one 36 m and the longest to flat 16 m make 113 m. Ids end in "_long9".
static func _long9_slopes(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for row: PackedInt32Array in _slope_rows():
		var id: String = "slope_%s_%s" % [slope_name(row[0]), slope_name(row[1])]
		if not ["slope_1_2", "slope_m2_m1"].has(id):
			continue
		var q: TrackPiece = _slope_change(memo, row[0], row[1], LONG9_SCALE * row[2], LONG9_SCALE * row[3], "long9_slope", 1.5)
		q.id += "_long9"
		q.name += ", nine tiles"
		out.append(q)
	return out


## The leaning curves cost a little more than the flat curve (1.1) and less
## than the banked one (1.3), which needs two bank changes besides.
const LEAN_CURVE_MULT: float = 1.2


## The leaning curves: each flat curve (_curves) drawn again with the same
## center line in the same tiles, entering and leaving level, leaning into
## the turn inside the piece up to bank level 1 (30 degrees) or 2 (60). The
## lean follows how hard the track turns (_lean_at): tan(lean) grows with
## the curvature, so at the one speed the full lean suits, riders feel no
## sideways push anywhere on the piece, and at any other speed the most of
## it is where the turn is tightest. The roll eases in and out with the
## curvature, so both are zero at the ends. Ids
## "lean_curve_<size>_<l|r>_b<level>", family "lean_curve".
static func _lean_curves(memo: Dictionary) -> Array[TrackPiece]:
	var out: Array[TrackPiece] = []
	for size: String in SIZES:
		var k: int = CURVE_TILES[size]
		var radius: float = 4.0 * k - 2.0
		var length: float = radius / _turn_cos(memo, PI * 0.5)
		for hand: int in [-1, 1]:
			for level: int in [1, 2]:
				var p: TrackPiece = TrackPiece.new()
				p.id = "lean_curve_%s_%s_b%d" % [size, "l" if hand < 0 else "r", level]
				p.name = "%s leaning curve %s%s" % [size.capitalize(), "left" if hand < 0 else "right", "" if level == 1 else ", steep lean"]
				p.family = "lean_curve"
				p.cost_mult = LEAN_CURVE_MULT
				p.size = size
				p.hand = hand
				p.turn = 1 if hand > 0 else 3
				p.next_tile = Vector2i(k - 1, hand * k)
				var most: float = tan(TrackShapes.roll(level))
				var angles: Callable = func(u: float) -> Vector3:
					var heading: float = hand * PI * 0.5 * TrackShapes.ease_area(u, TrackShapes.CURVE_EASE, TrackShapes.CURVE_EASE)
					return Vector3(heading, 0.0, hand * atan(most * _lean_at(u)))
				TrackShapes.from_angles(p, length, angles, Vector3(hand * radius, 0.0, -radius))
				out.append(_finish(p))
	return out


## How hard a flat or leaning curve turns at u of the way, 0 to 1, as a
## share of the most: the slope of TrackShapes.ease_area, easing in over the
## first CURVE_EASE and out over the last.
static func _lean_at(u: float) -> float:
	var a: float = TrackShapes.CURVE_EASE
	if u < a:
		return TrackShapes.smoother(u / a)
	if u > 1.0 - a:
		return TrackShapes.smoother((1.0 - u) / a)
	return 1.0


## The most a leaning curve leans, as a bank level: 1 or 2. 0 for any other
## piece.
static func lean_level(p: TrackPiece) -> int:
	if p == null or p.family != "lean_curve":
		return 0
	return 2 if p.id.ends_with("_b2") else 1


## The leaning curve of flat curve p's size and hand at this lean (1 or 2):
## null when p is not a flat small, medium or large curve.
static func lean_curve_of(p: TrackPiece, level: int) -> TrackPiece:
	if p == null or not SIZES.has(p.size) or p.family != "curve_" + p.size or p.turn == 0 or not p.element.is_empty() \
			or p.slope_in != 0 or p.slope_out != 0 or p.bank_in != 0 or p.bank_out != 0:
		return null
	return piece("lean_curve_%s_%s_b%d" % [p.size, "l" if p.hand < 0 else "r", level])
