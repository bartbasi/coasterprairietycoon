# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Builds coaster layouts from short recipes, the way a player would build
## them on the track designer's 48 by 48 field (DESIGN 4.4): the station runs
## north, the track goes on in long legs north and south that step east, each
## leg joined to the next by a U-turn, and a lane along the south edge takes
## the train home. Used to make the built-in designs in data/designs/
## (tests/track/make_designs.gd holds the recipes).
##
## A recipe is an Array of words, built in order:
##   "lift:H"     chain lift to H m above the station (steep when the type
##                has steep slopes and H is 25 m or more)
##   "drop"       down to the station's height (long slope changes when the
##                type has them)
##   "gdrop"      the same on gentle slopes only: no push out of the seat
##                where a steep drop tips over
##   "down:H"     down H m, steep where the type has it
##   "hill:H"     a hill H m high and back down, without the chain
##   "hill"       the highest hill the train crests at about CREST m/s
##   "crest:V"    later hills crest at about V m/s (V + 3 on long pieces):
##                faster crests give more airtime
##   "side:G"     later turns may push riders sideways up to G / 10 g
##                (TURN_SIDE when not set)
##   "air:G"      later crests may lift riders G / 10 g (G below 0; CREST_G
##                when not set)
##   "vdrop"      over the edge from a block brake: straight down, then
##                long pull outs (the vertical drop coaster)
##   "tophat:H"   up H m and straight back down, steep, on the train's speed
##   "lspeed:V"   sets the launch speed to V m/s
##   "field:N"    builds on a flat field N tiles square instead of the
##                designer's, for a design too long for it (read by
##                field_of before begin; the word itself does nothing)
##   "raise:H"    climb H m without the chain and level out
##   "lower"      back down to the station's height on gentle slopes
##   "loop", "corkscrew", "roll", "sbend": the element
##   "helix"      the next U-turn is a helix, down when above the station
##   "turn"       a U-turn now
##   "left", "right" the next U-turn (and what turns after it) goes that
##                way; U-turns go right, then left, then right, unless told
##   "rturn"      a raised U-turn: up until the train is slow enough for a
##                turn without trim brakes, the turn up there, then down to
##                the station's height (a plain U-turn when the train is
##                slow enough already); "rturn:V" climbs until the train is
##                down to V m/s, for a tighter turn
##   "tight"      from here on U-turns are the tightest that push gently
##                enough, not the gentlest, and a hill that does not fit
##                what is left of the leg gets lower instead of turning
##                ("turn" turns); "wide" goes back
##   "lean"       from here on U-turns and the turns of the way home are
##                two leaning curves where the type has them (flat curves
##                otherwise), never bank changes and banked curves; "banked"
##                goes back. A helix stays banked. After "lane" it makes
##                only the last turn home lean.
##   "trims:V"    trim brakes down to V m/s
##   "block"      a block brake straight
##   "launch:N"   N launch straights
##   "straight:N" N straights
##   "n:Y", "s:Y", "h:Y", "e:X" move the ends of the legs (see y_north)
##   "homev:V"    the way home keeps up to V m/s through its turns, and
##                one run of trim brakes on the last straight to the
##                station slows the train for the platform (not set: trims
##                to 12 m/s before the way home, 7 m/s before its last turn)
##   "lane"       the words after it are built on the lane home, heading
##                west (hills, elements), before the last turn
##   "free"       from here on nothing turns by itself: every word builds
##                straight on from the end of the track, and the recipe
##                ends with the closing route into the station instead of
##                the way home above. For layouts drawn piece by piece.
##   a piece id   that piece, as "id", "id:lift", "id:block", "id:launch"
##                or "id:brake:V" (V in tenths of m/s); "...*N" builds it
##                N times
## Every piece is checked by the real build command, so nothing here can make
## a layout the game would refuse.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## The field and where the station goes: the design tests place built-in
## designs at this spot (tests/sim/designs/test_track_design.gd).
const FIELD: int = 48
const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12
## The station's first tile on the field in use: AT, or on a bigger field
## (begin's field) as many rows from its south edge as AT is on the
## designer's, so all the extra room is north of the station.
var at: Vector2i = AT
## Legs heading north end at y_north (3 tiles further for a slow train,
## which turns on a small curve) and legs heading south at y_south, so a
## U-turn (a large one bulges 5 tiles past its leg) stays on the field and
## off the lane home along the south edge, which starts its turn at y_home.
## Legs heading east end at x_max. The words n:, s:, h: and e: change them
## for what follows, so a layout's outline need not be a plain rectangle.
## The rows are the designer field's: on a bigger field they move south
## with the station (by _dy), so a recipe builds the same on any field.
var y_north: int = 6
var y_south: int = 36
var y_home: int = 41
var x_max: int = 46
var _dy: int = 0
## Trim brakes take 2 x 5 x 4 = 40 off v^2 per straight (TrackRide BRAKE_DECEL).
const BRAKE_V2: float = 40.0
## The train should crest an airtime hill at about this speed, in m/s: a
## little negative g over the plain crest, a little less over the long one.
const CREST: float = 11.0
const CREST_LONG: float = 14.0
## The fastest a train should enter each element, in m/s, so the push stays
## near 4 g after the 0.25 s averaging (peaks from TrackPiece.forces).
const ENTRY: Dictionary = {"loop_medium": 20.0, "loop_large": 23.0, "corkscrew": 16.5}
const RAISE_CREST: float = 13.0
## Tiles east of the station's column the lane home keeps for its trims and
## its last turn.
const LANE_END: int = 9
## The most a hill's crest may lift riders out of their seats, in g, before
## the 0.25 s averaging: past it the hill gets trim brakes before it.
const CREST_G: float = -0.7

var p: Park
var r: Ride
var d: RideDef
var id: int = 0
var base: int = 0
var error: String = ""
var right_next: bool = true
var helix_next: bool = false
var tight: bool = false
## Set by "lean": turns lean (see _turns).
var lean: bool = false
## Set by "free": words build straight on and the recipe ends with the
## closing route.
var free: bool = false
var side_limit: float = TURN_SIDE
var crest_g: float = CREST_G
var crest_plain: float = CREST
var crest_long: float = CREST_LONG
## The way home: the most the train may keep into it and into its last turn
## (see "homev").
var home_v: float = 12.0
var last_v: float = 7.0
var fast_home: bool = false
## The speed a train comes onto the platform at after the last trim brakes
## of a fast way home: the platform's own brakes stop it from about 11 m/s
## (TrackBuilder._safe_arrival2).
const ARRIVE: float = 9.0
## What each word built: the word, then height, speed and tile after it.
var trace: PackedStringArray = PackedStringArray()


## Starts a ride on a new designer field, or on a flat field the size of
## field when that is bigger (see at). Returns false with error set.
func begin(def_id: String, lib: DefLibrary, length: int = 6, field: int = 0) -> bool:
	p = Park.new(lib, 3)
	var where: ScenarioDef = lib.designer()
	at = AT
	if field > where.map_size.y:
		where = where.copy()
		where.map_size = Vector2i(field, field)
		at = Vector2i(AT.x, AT.y + field - lib.designer().map_size.y)
	y_north += at.y - AT.y - _dy
	y_south += at.y - AT.y - _dy
	y_home += at.y - AT.y - _dy
	_dy = at.y - AT.y
	p.scenario.start(p, where)
	d = lib.rides.get(def_id)
	base = Z
	id = Fx.start(p, at.x, at.y, Z, 0, length, def_id)
	if id == 0:
		error = "the station was refused"
		return false
	r = p.rides.ride(id)
	# A hanging type's rail runs 4 m over the platform: that is its floor.
	base = _z()
	# The chain at its fastest, so the train keeps going over the top.
	var lift: Vector2i = TrackArea.speed_limits(d, "lift")
	if lift.y > 0:
		p.execute(TrackArea.track_speed(id, "lift", lift.y))
	return true


## Builds a whole recipe and closes the circuit. Returns false with error set.
func make(recipe: Array) -> bool:
	var lane: Array = []
	for i: int in recipe.size():
		var word: String = str(recipe[i])
		if word == "lane":
			lane = recipe.slice(i + 1)
			break
		if not step(word):
			return false
		trace.append("%s: %d m, %.1f m/s, %s" % [word, _z() - base, _speed(), _end()["tile"]])
	if free:
		return _close()
	return home(lane)


## The closing route from the end of the track into the station, with the
## trim brakes it needs to stop the train on the platform.
func _close() -> bool:
	if r.track.is_circuit_complete():
		return true
	var route: Dictionary = TrackBuilder.close_circuit(p, id)
	if route.is_empty():
		error = "no closing route from %s" % _end()
		return false
	var res: CommandResult = p.execute(route)
	if not res.ok:
		error = "the closing route was refused: %s" % res.error
		return false
	return r.track.is_circuit_complete()


func step(word: String) -> bool:
	var parts: PackedStringArray = word.split(":")
	var arg: int = int(parts[1]) if parts.size() > 1 else -1
	# In free mode a piece id is that piece, before any word of the same name.
	var times: PackedStringArray = word.split("*")
	if free and TrackCatalog.piece(times[0].split(":")[0]) != null:
		var count: int = int(times[1]) if times.size() > 1 else 1
		return _feature(Fx.times(times[0], clampi(count, 1, 64)))
	match parts[0]:
		"lift":
			return _climb(arg, true)
		"raise":
			return _climb(arg, false)
		"drop":
			return _feature(_down(_z() - base))
		"gdrop":
			return _feature(_down(_z() - base, false))
		"down":
			return _feature(_down(mini(arg, _z() - base)))
		"side":
			side_limit = float(arg) / 10.0
			return true
		"air":
			crest_g = float(arg) / 10.0
			return true
		"vdrop":
			return _feature(_vertical_down(_z() - base))
		"tophat":
			return _feature(_up(arg) + _down(arg))
		"lspeed":
			return p.execute(TrackArea.track_speed(id, "launch", arg * 10)).ok
		"field":
			return true
		"lower":
			return _feature(_down(_z() - base, false))
		"hill":
			return _hill(arg)
		"loop":
			if _length(["loop_large_r"]) > _room() and not u_turn():
				return false
			var size: String = "loop_medium" if _speed() <= ENTRY["loop_medium"] else "loop_large"
			if not _trims(ENTRY[size]):
				return false
			return _element(size + _hand())
		"corkscrew":
			if _length(["corkscrew_r"]) + 5 > _room() and not u_turn():
				return false
			if not _trims(ENTRY["corkscrew"]):
				return false
			return _element("corkscrew" + _hand())
		"roll":
			return _element("inline_roll" + _hand())
		"sbend":
			return _feature(["sbend" + _hand()])
		"helix":
			helix_next = true
			return true
		"turn":
			return u_turn()
		"left":
			right_next = false
			return true
		"right":
			right_next = true
			return true
		"rturn":
			return _raised_turn(float(arg))
		"tight":
			tight = true
			return true
		"crest":
			crest_plain = float(arg)
			crest_long = float(arg) + 3.0
			return true
		"wide":
			tight = false
			return true
		"lean":
			lean = true
			return true
		"banked":
			lean = false
			return true
		"trims":
			return _trims(float(arg))
		"block":
			return _feature(["straight:block"])
		"launch":
			return _feature(Fx.times("straight:launch", arg))
		"straight":
			return _feature(Fx.times("straight", maxi(1, arg)))
		"n":
			y_north = arg + _dy
			return true
		"s":
			y_south = arg + _dy
			return true
		"h":
			y_home = arg + _dy
			return true
		"e":
			x_max = arg
			return true
		"homev":
			home_v = float(arg)
			last_v = float(arg)
			fast_home = true
			return true
	if parts[0] == "free":
		free = true
		return true
	error = "unknown word " + word
	return false


## The field a recipe asks for with "field:N", 0 when it asks for none.
static func field_of(recipe: Array) -> int:
	for word: Variant in recipe:
		var w: String = str(word)
		if w.begins_with("field:"):
			return maxi(0, w.substr(6).to_int())
	return 0


# Where the track is ------------------------------------------------------

## Elements lean away from the next leg, toward the last one: on the last
## leg at the edge of the field there is no next one.
func _hand() -> String:
	return "_l" if right_next else "_r"


## An element, checked first by the train's guess: refused when the train
## would not get through it. Riders upside down need room under the rail,
## so at the station's height the track first climbs, at least 5 m and high
## enough that the train tops the climb at about RAISE_CREST m/s, where the
## crest lifts riders out of their seats no more than a hill does.
func _element(piece_id: String) -> bool:
	var piece: TrackPiece = TrackCatalog.piece(piece_id)
	if piece.element != "vertical_loop" and _z() - base < 5:
		var v: float = _speed()
		var h: int = maxi(5, int((v * v - RAISE_CREST * RAISE_CREST) / (2.0 * TrackRide.GRAVITY)))
		h = mini(h, int(TrackArea._f(d.track, "max_height", 1000.0)) - (_z() - base) - 1)
		if _length(_up(h) + [piece_id]) > _room():
			if not u_turn():
				return false
			v = _speed()
			h = maxi(5, int((v * v - RAISE_CREST * RAISE_CREST) / (2.0 * TrackRide.GRAVITY)))
			h = mini(h, int(TrackArea._f(d.track, "max_height", 1000.0)) - (_z() - base) - 1)
		if not _feature(_up(h)):
			return false
	if _length([piece_id]) > _room() and not u_turn():
		return false
	if bool(r.track.guess(piece)["stalls"]):
		error = "too slow for %s at %.1f m/s" % [piece_id, _speed()]
		return false
	return _feature([piece_id])


func _end() -> Dictionary:
	return r.track.end_state(true)


func _z() -> int:
	return int(_end()["z"])


func _speed() -> float:
	return r.track.end_speed()


## Tiles from the end of the track to the edge of the leg, straight ahead.
func _room() -> int:
	if free:
		return 1000
	var e: Dictionary = _end()
	var t: Vector2i = e["tile"]
	match int(e["dir"]):
		0:
			return t.y - (y_north - 3 if _speed() < 8.0 else y_north + _margin()) + 1
		2:
			return y_south - _margin() - t.y + 1
		1:
			return x_max - t.x + 1
	# West along the lane home: the trims and the last turn need the rest.
	return t.x - (at.x + LANE_END) + 1


## A fast train needs more room for its U-turn and the trims before it, so
## its leg ends a tile earlier for every 2 m/s over 8 (every 3 m/s over 14
## with tight turns).
func _margin() -> int:
	if tight:
		return maxi(0, int((_speed() - 14.0) / 3.0))
	return maxi(0, int((_speed() - 8.0) / 2.0))


## Takes back the last n pieces.
func _undo(n: int) -> void:
	for k: int in n:
		p.execute(TrackArea.track_remove_last(id, true))


## True when the track's end has gone past the east edge of the layout.
func _too_far_east() -> bool:
	return (_end()["tile"] as Vector2i).x > x_max


## Tiles a run of pieces takes straight ahead.
static func _length(ids: Array) -> int:
	var n: int = 0
	for item: Variant in ids:
		var piece: TrackPiece = TrackCatalog.piece(str(item).split(":")[0])
		if piece != null:
			n += maxi(piece.next_tile.x, 1)
	return n


# Building ------------------------------------------------------------------

## Builds pieces "id", "id:modifier" or "id:brake:speed". On a refusal takes
## back what it built and returns false with error set.
func put(ids: Array) -> bool:
	var built: int = 0
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var modifier: String = parts[1] if parts.size() > 1 else ""
		var brake: int = int(parts[2]) if parts.size() > 2 else (80 if modifier == "brake" else 0)
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, parts[0], modifier, brake))
		if not res.ok:
			error = "%s refused at %s: %s" % [item, _end()["tile"], res.error]
			for k: int in built:
				p.execute(TrackArea.track_remove_last(id, true))
			return false
		built += 1
	return true


## Builds a straight run of pieces, after a U-turn when it would not fit in
## what is left of the leg.
func _feature(ids: Array) -> bool:
	if ids.is_empty():
		return true
	if _length(ids) > _room() and not u_turn():
		return false
	if not put(ids):
		return false
	if _speed() <= 0.5:
		error = "the train stops after %s" % " ".join(PackedStringArray(ids))
		return false
	return true


## Up h meters: with the chain, or on the train's speed.
func _climb(h: int, chain: bool) -> bool:
	var ids: Array = _up(h)
	if chain:
		for i: int in ids.size():
			ids[i] = str(ids[i]) + ":lift"
	return _feature(ids)


## Up h meters, flat to flat, or as close below as the pieces allow. Plain
## pieces climb an odd number of meters: gentle 3 + 2 a + 2, steep 3 + 2 a +
## 12 + 8 n + 8 + 2. A type with long slopes can start on the long piece
## instead (6 m), for an even height. Steep when the type allows and the
## climb is 25 m or more.
func _up(h: int) -> Array:
	var long: bool = _has("long_slope") and TrackBuilder.size_allowed(d, "large") and h % 2 == 0
	var first: String = "slope_0_1_long" if long else "slope_0_1"
	var low: int = 6 if long else 3
	if h >= 22 + low and _has("steep_slope"):
		var n: int = (h - 22 - low) / 8
		var a: int = (h - 22 - low - 8 * n) / 2
		return [first] + Fx.times("slope_1_1", a) + ["slope_1_2"] + Fx.times("slope_2_2", n) + ["slope_2_1", "slope_1_0"]
	return [first] + Fx.times("slope_1_1", maxi(0, (h - low - 2) / 2)) + ["slope_1_0"]


## Down h meters to flat. The piece at the foot sets how hard riders are
## pressed into the seat, so a type with long slopes ends on the long one
## (6 m) when the drop is 30 m or more, and tops on the long one (4 m) when
## that makes the height come out right; steep in between when the type
## allows and the drop is big enough (with steep: tops 2 or 4 m, then 8 or
## 16 m, 8 m a steep tile, 12 or 24 m, 2 m a gentle tile, 3 or 6 m).
func _down(h: int, steep: bool = true) -> Array:
	if h < 5:
		return []
	var long_ok: bool = _has("long_slope") and TrackBuilder.size_allowed(d, "large")
	var xlong_ok: bool = long_ok and _has("xlong_slope")
	var steep_ok: bool = steep and _has("steep_slope")
	# The foot: extra long for the biggest drops where the type has it, long
	# from 30 m, else plain.
	# An even drop needs a long piece: every plain one comes out odd.
	var want: int = 2 if xlong_ok and steep_ok and h >= 72 else (1 if long_ok and (h >= 30 or h % 2 == 0) else 0)
	# The longest foot that makes the height come out exactly, from the one
	# wanted down to plain.
	# Steep first, since it takes fewer tiles, then gentle. Every piece but
	# the foot drops an even number of meters, so the foot alone decides
	# whether h comes out: plain for an odd h, long or extra long for an even
	# one. The bend from steep back to gentle may be shorter than the foot.
	var kinds: Array = range(want, -1, -1)
	var best: Array = []
	for steep_pass: bool in [true, false]:
		if steep_pass and not steep_ok:
			continue
		for foot_kind: int in kinds:
			var f1: String = ["", "_long", "_xlong"][foot_kind]
			var foot: int = [3, 6, 12][foot_kind]
			# The pull out at the bottom matters more than the top, so a long
			# bend there goes before a long top.
			for bend_kind: int in range(foot_kind, -1, -1) if steep_pass else [0]:
				for top_long: bool in [true, false]:
					if top_long and not long_ok:
						continue
					var top: int = 4 if top_long else 2
					var t1: String = "_long" if top_long else ""
					if steep_pass:
						var b1: String = ["", "_long", "_xlong"][bend_kind]
						var ends: int = top + (16 if top_long else 8) + [12, 24, 48][bend_kind] + foot
						if h < ends:
							continue
						var n: int = (h - ends) / 8
						var a: int = (h - ends - 8 * n) / 2
						if ends + 8 * n + 2 * a == h:
							return ["slope_0_m1" + t1, "slope_m1_m2" + t1] + Fx.times("slope_m2_m2", n) + ["slope_m2_m1" + b1] + Fx.times("slope_m1_m1", a) + ["slope_m1_0" + f1]
						continue
					var a2: int = (h - top - foot) / 2
					if a2 >= 0 and top + foot + 2 * a2 == h:
						return ["slope_0_m1" + t1] + Fx.times("slope_m1_m1", a2) + ["slope_m1_0" + f1]
					if best.is_empty() and a2 >= 0:
						best = ["slope_0_m1" + t1] + Fx.times("slope_m1_m1", a2) + ["slope_m1_0" + f1]
	return best


## Down h meters from a block brake over the edge: flat to vertical 5 m,
## 8 m a vertical tile, vertical to steep 16 m, steep to gentle long 24 m,
## 2 m a gentle tile, gentle to flat 6 m long, or 3 m plain for an even h.
func _vertical_down(h: int) -> Array:
	var foot: int = 6 if h % 2 == 1 else 3
	var rest: int = h - 5 - 16 - 24 - foot
	if rest < 0:
		return _down(h)
	var k: int = rest / 8
	var a: int = (rest - 8 * k) / 2
	return ["straight:block", "slope_0_m3"] + Fx.times("slope_m3_m3", k) + ["slope_m3_m2", "slope_m2_m1_long"] + Fx.times("slope_m1_m1", a) + ["slope_m1_0_long" if foot == 6 else "slope_m1_0"]


## A hill h meters up and down. With h < 0, the highest the train crests at
## about CREST m/s or more: from the speed it has now, less losses, tried
## lower by 2 m until the train's guess says it gets over fast enough.
func _hill(h: int) -> bool:
	if h >= 0:
		return _feature(_hill_ids(h))
	var crest: float = crest_long if _has("long_slope") and TrackBuilder.size_allowed(d, "large") else crest_plain
	var top: int = _hill_top(crest)
	var turned: bool = false
	while top >= 5:
		var ids: Array = _hill_ids(top)
		if _length(ids) > _room():
			if turned or tight:
				top -= 2
				continue
			if not u_turn():
				return false
			turned = true
			top = _hill_top(crest)
			continue
		if _crest(ids, crest):
			return true
		top -= 2
	error = ""
	return true


## Builds a hill when the train gets over it at 0.9 crest or more and the
## crest lifts riders no more than CREST_G. A train too fast for that gets
## trim brakes first, down to the speed where the crest lifts them about
## CREST_G, when they fit.
func _crest(ids: Array, crest: float) -> bool:
	var k: int = 0
	while k < ids.size() and not str(ids[k]).begins_with("slope_0_m1"):
		k += 1
	var up: Array = ids.slice(0, k)
	var trims: int = 0
	for attempt: int in 2:
		if not put(up):
			break
		var v: float = _speed()
		var low: float = minf(TrackCatalog.piece(str(up[-1])).forces(v).z, TrackCatalog.piece(str(ids[k])).forces(v).z)
		if v >= 0.9 * crest and low >= crest_g and put(ids.slice(k)):
			return true
		_undo(up.size())
		if attempt == 1 or v < 0.9 * crest or low >= crest_g:
			break
		# The lift at a crest grows with v squared: 1 - low = c v^2. Take off
		# what the crest has over the speed where it lifts riders crest_g.
		var top_v2: float = v * v * (1.0 - crest_g) / (1.0 - low)
		var now: float = _speed()
		var slow: float = sqrt(maxf(1.0, now * now - (v * v - top_v2)))
		var n: int = ceili((now * now - slow * slow) / BRAKE_V2)
		if _length(ids) + n > _room() or not put(Fx.times("straight:brake:%d" % int(slow * 10.0), n)):
			break
		trims = n
	_undo(trims)
	return false


## The highest hill the train crests at about crest m/s from here.
func _hill_top(crest: float) -> int:
	var v: float = _speed()
	var top: int = int((0.85 * v * v - crest * crest) / (2.0 * TrackRide.GRAVITY))
	return mini(top, int(TrackArea._f(d.track, "max_height", 1000.0)) - (_z() - base))


func _hill_ids(h: int) -> Array:
	var long: bool = _has("long_slope") and TrackBuilder.size_allowed(d, "large") and h >= 10
	var sfx: String = "_long" if long else ""
	var ends: int = 10 if long else 5
	var a: int = maxi(0, (h - ends) / 2)
	return ["slope_0_1" + sfx] + Fx.times("slope_1_1", a) + ["slope_1_0" + sfx, "slope_0_m1" + sfx] + Fx.times("slope_m1_m1", a) + ["slope_m1_0" + sfx]


## Trim brakes down to v m/s, after a U-turn when they do not fit the leg,
## or straight on with turn_first false.
func _trims(v: float, turn_first: bool = true) -> bool:
	var now: float = _speed()
	if now <= v:
		return true
	var n: int = ceili((now * now - v * v) / BRAKE_V2)
	var ids: Array = Fx.times("straight:brake:%d" % int(v * 10.0), n)
	return _feature(ids) if turn_first else put(ids)


## True for a type whose cars hang free and swing out in turns.
func _swings() -> bool:
	return r.track.swings()


func _has(family: String) -> bool:
	return TrackBuilder.family_state(p, d, family) == "ok"


# Turning -------------------------------------------------------------------

## A U-turn to the side of the next leg. Of the turns the type has, the one
## that pushes least sideways at the speed is tried first (the shortest of
## those about as gentle); a turn that only works slower gets trim brakes
## before it, the fewest first.
## A helix when one was asked for. With trims_ok false a turn that needs
## trim brakes is refused.
func u_turn(trims_ok: bool = true) -> bool:
	var hand: String = "r" if right_next else "l"
	var v: float = _speed()
	if helix_next:
		helix_next = false
		var way: String = "down" if _z() - base >= 4 else "up"
		for size: String in ["medium", "large"]:
			for b: int in [1, 2]:
				var ids: Array = _banked(hand, b, ["helix_%s_%s_%s_b%d" % [size, hand, way, b]])
				if _ok_turn(ids, v, side_limit, _swings()) and put(ids):
					right_next = not right_next
					return true
	var why: PackedStringArray = PackedStringArray()
	var options: Array = _turn_order(hand, v)
	var slower: Array = []
	for option: Array in options:
		if _ok_turn(option, v, side_limit, _swings()):
			if put(option):
				if not _too_far_east():
					right_next = not right_next
					return true
				_undo(option.size())
				error = "past the east edge"
			why.append(error)
		else:
			slower.append([_fastest(option, side_limit, _swings()), option])
	slower.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	if not trims_ok:
		slower.clear()
		why.append("only with trim brakes")
	for item: Array in slower:
		var top: float = item[0]
		if top < 2.0:
			continue
		var trims: Array = Fx.times("straight:brake:%d" % int(top * 10.0), ceili((v * v - top * top) / BRAKE_V2))
		if put(trims):
			if put(item[1]):
				if not _too_far_east():
					right_next = not right_next
					return true
				_undo((item[1] as Array).size())
				error = "past the east edge"
			why.append(error)
			_undo(trims.size())
		else:
			why.append(error)
	error = "no U-turn fits at %s, %.1f m/s: %s" % [_end()["tile"], v, "; ".join(why)]
	return false


## A raised U-turn: the track climbs until the train has slowed to what one
## of the type's turns takes without trim brakes, turns up there and drops
## back to the station's height, so height does the work of the brakes. The
## climb is the lowest that works, and its top may float riders no more
## than a hill's crest. A train slow enough already just turns.
func _raised_turn(cap: float = -1.0) -> bool:
	var v0: float = _speed()
	if cap <= 0.0 or v0 <= cap:
		for option: Array in _turn_order("r" if right_next else "l", v0):
			if _ok_turn(option, v0, side_limit, _swings()):
				return u_turn()
	var limit: int = int(TrackArea._f(d.track, "max_height", 1000.0)) - (_z() - base)
	var why: String = "the train is too fast for every turn"
	# The turn comes at the top, where the train is slow: the leg keeps no
	# room for a fast one.
	var room: int = _room() + _margin()
	for h: int in range(5, limit + 1):
		var ids: Array = _raise_ids(h, v0)
		if ids.is_empty():
			continue
		if _length(ids) > room:
			why = "no room to climb %d m at %s" % [h, _end()["tile"]]
			break
		if not put(ids):
			why = error
			break
		var v: float = _speed()
		if v < 3.0:
			_undo(ids.size())
			why = "too slow at the top of %d m" % h
			break
		if cap > 0.0 and v > cap:
			_undo(ids.size())
			continue
		if TrackCatalog.piece(str(ids[-1])).forces(v).z >= crest_g and u_turn(false):
			return _feature(_down(_z() - base))
		_undo(ids.size())
	error = "no raised turn: " + why
	return false


## Up h meters from flat to flat on gentle slopes, for a train at v0: the
## foot the shortest slope change that presses riders no more than
## TURN_DOWN at that speed, the top long where the type has long slopes, so
## it floats less. Empty when no foot is gentle enough or the pieces can
## not make h.
func _raise_ids(h: int, v0: float) -> Array:
	var long_ok: bool = _has("long_slope") and TrackBuilder.size_allowed(d, "large")
	var feet: Array = [["slope_0_1", 3]]
	if long_ok:
		feet.append(["slope_0_1_long", 6])
		if _has("xlong_slope"):
			feet.append(["slope_0_1_xlong", 12])
	var top: Array = ["slope_1_0_long", 4] if long_ok else ["slope_1_0", 2]
	for foot: Array in feet:
		if TrackCatalog.piece(str(foot[0])).forces(v0).y > TURN_DOWN:
			continue
		var rest: int = h - int(foot[1]) - int(top[1])
		if rest >= 0 and rest % 2 == 0:
			@warning_ignore("integer_division")
			return [foot[0]] + Fx.times("slope_1_1", rest / 2) + [top[0]]
	return []


## The fastest whole m/s a turn pushes gently enough at, or 0.
static func _fastest(option: Array, side: float = TURN_SIDE, swing: bool = false) -> float:
	for s: int in range(30, 0, -1):
		if _ok_turn(option, float(s), side, swing):
			return float(s)
	return 0.0


## The turns to try, in order: the gentlest at the speed first, or with
## tight set the smallest first, the gentlest of each size first.
func _turn_order(hand: String, v: float) -> Array:
	if not tight:
		return _by_side(_turns(hand), v)
	var out: Array = []
	for size: String in ["tight", "small", "medium", "large"]:
		out.append_array(_by_side(_turns(hand, size), v))
	return out


## The U-turns a type can make, tightest first, or only those of one size:
## u_turn() takes the first one that pushes gently enough at the speed, so
## faster trains get wider turns. With lean set, two leaning curves of each
## level the type has in place of the bank changes and banked curves.
func _turns(hand: String, only: String = "") -> Array:
	var out: Array = []
	for size: String in ["small", "medium", "large"]:
		if not TrackBuilder.size_allowed(d, size) or (only != "" and only != size):
			continue
		var curve: String = "curve_%s_%s" % [size, hand]
		for b: int in [2, 1, 0]:
			if lean and b > 0:
				var leaning: TrackPiece = TrackCatalog.piece("lean_curve_%s_%s_b%d" % [size, hand, b])
				if leaning != null and TrackBuilder.piece_allowed(p, d, leaning):
					out.append([leaning.id, leaning.id])
				continue
			if b > 0 and (not TrackBuilder.bank_allowed(d, b) or not _has("banked_curve")):
				continue
			var c: String = curve if b == 0 else "%s_b%d" % [curve, b]
			out.append(_banked(hand, b, [c, c]))
	if TrackBuilder.size_allowed(d, "tight") and (only == "" or only == "tight"):
		out.append(["curve_tight_" + hand, "curve_tight_" + hand])
	return out


## Turns sorted by the most they push sideways at speed v, least first; the
## sort is stable, so equal ones stay tightest first.
static func _by_side(options: Array, v: float) -> Array:
	var keyed: Array = []
	for i: int in options.size():
		keyed.append([_side(options[i], v), i, options[i]])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] - 0.05 or (absf(a[0] - b[0]) <= 0.05 and a[1] < b[1]))
	var out: Array = []
	for k: Array in keyed:
		out.append(k[2])
	return out


static func _side(ids: Array, v: float) -> float:
	var most: float = 0.0
	for item: Variant in ids:
		var piece: TrackPiece = TrackCatalog.piece(str(item))
		if piece != null:
			most = maxf(most, piece.forces(v).x)
	return most


## Pieces wrapped in the bank changes in and out.
static func _banked(hand: String, b: int, middle: Array) -> Array:
	if b == 0:
		return middle
	var into: Array = ["bank_0_%s1" % hand]
	var out_of: Array = ["bank_%s1_0" % hand]
	if b == 2:
		into.append("bank_%s1_%s2" % [hand, hand])
		out_of.push_front("bank_%s2_%s1" % [hand, hand])
	return into + middle + out_of


## The most a turn may push sideways, in g, before the 0.25 s averaging. A
## bank change sits on a straight, so a 60 degree bank leans riders 0.87 g
## into the turn where the curve has not yet begun: a fast turn can not do
## better than that.
const TURN_SIDE: float = 0.9
## The most a turn may press riders into the seat, in g, before the
## averaging: a big banked turn at the foot of a drop, as on a real coaster.
const TURN_DOWN: float = 3.5


## True when every piece of a turn pushes under side (TURN_SIDE) sideways
## and between 0 and TURN_DOWN g down at speed v (TrackPiece.forces, no
## averaging). With swing set the car swings out instead: the push must
## stay within the swing and under TURN_DOWN all told.
static func _ok_turn(ids: Array, v: float, side: float = TURN_SIDE, swing: bool = false) -> bool:
	for item: Variant in ids:
		var piece: TrackPiece = TrackCatalog.piece(str(item))
		if piece == null:
			return false
		var f: Vector3 = piece.forces(v)
		if swing:
			if atan2(f.x, maxf(f.y, 0.01)) > TrackRide.MAX_SWING or Vector2(f.x, f.y).length() > TURN_DOWN or f.z < 0.0:
				return false
			continue
		if f.x > side or f.y > TURN_DOWN or f.z < 0.0:
			return false
	return true


# Home ----------------------------------------------------------------------

## Takes the train home: back to the station's height, a leg heading south,
## a right turn into the lane along the south edge, west along it, and the
## closing route into the station.
func home(lane: Array = []) -> bool:
	if _z() > base and not _feature(_down(_z() - base, false)):
		return false
	if _z() != base:
		error = "the track ends at %d m, not at the station's height" % (_z() - base)
		return false
	if int(_end()["dir"]) == 0 and not u_turn():
		return false
	if not _trims(home_v, false):
		return false
	# South to the lane, then a right turn west.
	var e: Dictionary = _end()
	while int(e["dir"]) == 2 and (e["tile"] as Vector2i).y < y_home:
		if not put(["straight"]):
			return false
		e = _end()
	if not _home_turn(-1):
		return false
	for word: Variant in lane:
		if not step(str(word)):
			return false
		trace.append("lane %s: %d m, %.1f m/s, %s" % [word, _z() - base, _speed(), _end()["tile"]])
	if _z() > base and not put(_down(_z() - base, false)):
		return false
	# West along the lane, slowed for the last turn, which ends in the
	# station's column heading north; then north to the station.
	if not _trims(last_v, false):
		return false
	if not _home_turn(at.x):
		return false
	if fast_home and not _platform_trims():
		return false
	e = _end()
	while int(e["dir"]) == 0 and (e["tile"] as Vector2i).y > at.y + 3:
		if not put(["straight"]):
			return false
		e = _end()
	var route: Dictionary = TrackBuilder.close_circuit(p, id)
	if route.is_empty():
		error = "no closing route from %s" % _end()
		return false
	var res: CommandResult = p.execute(route)
	if not res.ok:
		error = "the closing route was refused: %s" % res.error
		return false
	return r.track.is_circuit_complete()


## The one run of trim brakes of a fast way home, straight on toward the
## station: down to ARRIVE m/s. A run of n brakes slows the train while any
## car is on it, over 4 n m plus the train's length, so it takes
## 2 x 5 x (4 n + length) off v^2.
func _platform_trims() -> bool:
	var v: float = _speed()
	if v <= ARRIVE:
		return true
	var over: float = (v * v - ARRIVE * ARRIVE) / (2.0 * TrackRide.BRAKE_DECEL) - r.track.train_length()
	return put(Fx.times("straight:brake:%d" % int(ARRIVE * 10.0), maxi(1, ceili(over / 4.0))))


## A 90 degree right turn, the gentlest that fits at the speed: one curve
## of a U-turn with its bank changes. With column >= 0 the turn must end in
## that column: straights go first until it does.
func _home_turn(column: int) -> bool:
	var v: float = _speed()
	var why: PackedStringArray = PackedStringArray()
	for option: Array in _turn_order("r", v):
		var one: Array = option.duplicate()
		# One of the two curves goes: the first piece that turns.
		for i: int in one.size():
			if TrackCatalog.piece(str(one[i])).turn != 0:
				one.remove_at(i)
				break
		if not _ok_turn(one, v, TURN_SIDE, _swings()):
			continue
		var lead: int = 0
		if column >= 0:
			# Heading west: straights and bank changes take a tile each, the
			# curve its own run, so the turn must start this far east.
			var run: int = 0
			for item: Variant in one:
				var piece: TrackPiece = TrackCatalog.piece(str(item))
				if piece.turn != 0:
					run += piece.next_tile.x
					break
				run += 1
			lead = (_end()["tile"] as Vector2i).x - (column + run)
			if lead < 0:
				continue
		if put(Fx.times("straight", lead) + one):
			return true
		why.append(error)
	error = "no turn home at %.1f m/s: %s" % [v, "; ".join(why)]
	return false


# Gates and the design ------------------------------------------------------

## Entrance and exit beside the station on its west side, where the track
## never goes, facing west.
func gates() -> bool:
	var a: CommandResult = p.execute(RideArea.ride_gate(id, "entrance", at.x - 1, at.y - 1, 3))
	var b: CommandResult = p.execute(RideArea.ride_gate(id, "exit", at.x - 1, at.y - 4, 3))
	if not a.ok or not b.ok:
		error = "gates refused: %s %s" % [a.error, b.error]
		return false
	return true


## The tested ride as a built-in design file's contents.
func design(design_id: String, design_name: String) -> Dictionary:
	var out: TrackDesign = TrackDesign.from_ride(p, id)
	if out.problem != "":
		error = out.problem
		return {}
	out.id = design_id
	out.name = design_name
	out.built_in = true
	return out.to_dict()


# Testing -------------------------------------------------------------------

## Runs the test lap. Returns the ticks it took.
func test() -> int:
	return Fx.run_test(p, id)


## One line about the ride for the test output.
func describe() -> String:
	var t: TrackRide = r.track
	return "%d pieces, E %.2f I %.2f N %.2f, fail '%s'\n      %s\n      why %s" % [t.segments.size() - 1, r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.test_fail, Fx.describe(t.measurements), r.why]
