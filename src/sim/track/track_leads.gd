# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackLeads
extends RefCounted
## The lead of a Gentle or Wild finish (TrackFinisher, Bart 2026-12-28): the
## ride the finish goes on with from the open end, before the closer finds
## the way home from where it ends. A plan is a list of blocks (GENTLE_PLANS,
## WILD_PLANS), built one a step on a copy of the track, after the pieces
## that level the open end out when it ends on a slope or a bank (as Simple's
## way home does where the style's limits let nothing else, _level_out). Gentle:
## hills, dips, wide turns and helixes. Wild: a climb on the chain or a
## launch, big drops, airtime hills, fast turns, helixes and the type's own
## elements (loops, corkscrews, rolls, the camelback).
## A block goes in only when the type may have every piece of it and the park
## has it (TrackBuilder.piece_allowed), every piece fits as the closer's own
## pieces must and passes over no path, ride, stall or other track at any
## height (_fits), the train keeps going by the closer's speed guess
## (TrackBuilder._after), and the forces stay within the style's limits by
## the same guess (TrackBuilder._felt; on an element or the camelback, at
## the speed the train has at each point of it by its height, _felt_of). A
## block that can not go in is left out. The plan stops once the lead is room
## meters long or has its most pieces. A Wild lead the train comes off fast
## ends with trim brakes (HOME_FAST), so the way home starts calm.
## Pure: it changes only its own copy, and the same park, track, style,
## plan, blocks, room and seed always give the same lead.

const GENTLE: int = 1
const WILD: int = 2
const GENTLE_PLANS: Array = [
	["straight:2", "hill", "turn", "straight:2", "hill", "turn", "straight:1"],
	["turn", "straight:3", "dip", "turn", "straight:2", "hill"],
	["straight:3", "helix", "straight:2", "hill", "turn"],
]
const WILD_PLANS: Array = [
	["lift", "drop", "helix", "air", "element"],
	["lift", "turn", "drop", "fast_turn", "air", "element"],
	["power", "fast_turn", "element", "air", "helix", "camelback"],
]
## The slowest a train may crest a hill of a lead, in m/s.
const CREST_MIN: float = 4.0
## A Wild airtime hill lifts riders to below AIR_HIGH at its crest, in g, by
## the guess (TrackLap counts airtime below 0.2 g).
const AIR_HIGH: float = 0.1
## The elements a Wild lead tries, the biggest first, each with a straight
## before and after it: one the type has, that the train takes within the
## limits and gets over the top of at CREST_MIN or more (_felt_of).
const ELEMENTS: PackedStringArray = ["loop_large", "loop_medium", "corkscrew", "inline_roll"]
## The elements that turn riders upside down (TrackPiece.element).
const INVERTS: PackedStringArray = ["vertical_loop", "inline_roll", "corkscrew", "half_loop"]
## A Wild fast turn: the tightest that pushes riders WILD_SIDE sideways at
## most by the guess, in g, else the gentlest that fits.
const WILD_SIDE: float = 0.9
## A Wild lead the train comes off faster than HOME_FAST, in m/s, ends with
## as many trim brakes set to it as bring the train down to it by the guess,
## HOME_BRAKES at most: the way home often starts with a small flat curve,
## which takes about 7.5 m/s within the warning limits. Its blocks leave
## HOME_KEEP pieces for them; more go in where the lead has room.
const HOME_FAST: float = 7.5
const HOME_BRAKES: int = 10
const HOME_KEEP: int = 4
## The most trim brakes before a turn.
const TRIMS_MOST: int = 3
## The highest a lead climbs on the chain, in m, within the type's own
## height limit: LIFT_MOST for Wild where the type has steep slopes,
## LIFT_GENTLE where it has none (more pieces a meter), HILL_LIFT for a
## Gentle hill. A Wild climb is LIFT_LEAST at least, so a drop can follow.
const LIFT_MOST: int = 25
const LIFT_GENTLE: int = 17
const LIFT_LEAST: int = 9
## The most airtime hills a Wild air block lays one after another.
const AIR_HILLS: int = 3
## A trim before an element slows the train by this much at least, and
## the speed it is set to goes down in steps of this, in m/s (_element).
const ELEMENT_TRIM: float = 1.0
## The most trim brakes before an element (_element).
const ELEMENT_TRIMS: int = 3
## A Wild block in the way tries again this many straights further on.
const MOVE_ON: int = 2
## The blocks laid a hand a step (_block_part).
const HANDED: PackedStringArray = ["turn", "fast_turn", "element"]
const HILL_LIFT: int = 7
## The most pieces a lead has, unless it is given fewer.
const MOST: int = 40
## A Gentle lead runs no faster than this, in m/s: a train that comes
## faster to a block of straights gets a trim brake on the first one.
const GENTLE_TOP: float = 12.0
## The most pieces of level_with a lead levels out with (_level_out).
const LEVEL_MOST: int = 8
## Following Simple's way (_follow_step): the most hills and drops it adds,
## the most changes it takes back where Simple's way does not go on after
## one, and how much harder than on Simple's way one of Simple's own pieces
## may push riders after a change, in g.
const FOLLOW_HILLS: int = 3
const FOLLOW_BACKS: int = 8
const FELT_SPARE: float = 0.05
## The fewest plain straights in a row a hill goes on.
const RUN_LEAST: int = 4
## A Wild turn made tighter pushes riders sideways this much at least by
## the guess, in g, so it is felt.
const TIGHT_FELT: float = 0.5
## A Wild lead turns first where fewer straights than this fit ahead of it:
## a climb and its drop take about 20 tiles (_room_turn).
const ROOM_AHEAD: int = 24

var lead: PackedStringArray = PackedStringArray()
var done: bool = false
## What each block did, for tests and the bench.
var trace: PackedStringArray = PackedStringArray()
## The plan's blocks that went in, by their place in the plan (from 0), one
## for each part of a block laid (a turn, a hill of an air block), in order.
var blocks_in: PackedInt32Array = PackedInt32Array()
## How many pieces it has tried so far (_fits), the measure of its work.
var fits: int = 0
## True when the last step went on with what the step before it began: the
## next try of a climb (_climb_part) or of the lead's end (_end). Such a step
## costs only the pieces it tries (TrackFinisher), so the lead costs what it
## would were each block and the end done in one step.
var went_on: bool = false
## The lead's length, in m.
var length: float = 0.0
## What the guess says each piece of the lead pushes riders with (as
## TrackPiece.forces), and the speed it comes to each at, for tests and the
## bench.
var felts: Array[Vector3] = []
var speeds: PackedFloat64Array = PackedFloat64Array()
## Route items that level the open end out, set before the first step: the
## first pieces of Simple's way home up to where it runs level, which passed
## its test. Where the style's own limits let no piece level the end out
## (a Gentle lead at the foot of a fast drop), the lead starts with these
## (_level_out), and own_from counts them: they push riders as on Simple's
## way, and the lead's own part starts after them.
var level_with: Array = []
var own_from: int = 0
## Wild: whether the lead may turn first where the room ahead is short
## (_room_turn), set before the first step; turned says it did.
var turn_first: bool = true
var turned: bool = false
## A lead that follows Simple's way home (_follow_step): its route items,
## with the chain and the trims where Simple's finish puts them, set before
## the first step. The lead lays the same way, changed in the style where a
## change fits (_reshape), up to the way's last piece, which joins the
## station and stays as it is. Empty for a lead by a plan.
var follow: Array = []
## A lead that follows Simple's way: the first of its pieces that is not
## Simple's (-1 while all are), and how many of its changes a player sees at
## once (a hill, a drop, a turn of another size; a lean alone is not).
var changed_from: int = -1
var seen: int = 0
## What each change was, in order, for the trace.
var changes: PackedStringArray = PackedStringArray()

var _park: Park
var _ride: Ride
var _def: RideDef
var _t: TrackRide
var _style: int = GENTLE
var _words: Array = []
var _next: int = 0
var _room: float = 0.0
var _lim: Vector3 = Vector3.ZERO
var _walk: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The station's middle tile, which turns keep near.
var _home: Vector2i = Vector2i.ZERO
## The clearance boxes of every piece of the copy, by tile (TrackCloser._fits).
var _own: Dictionary = {}
## The speed guess after each piece of the lead (TrackBuilder._after), the
## first one at the open end, and by v^2 after each the push of the block
## brakes' or the lift's drive or the station's tyres, kept along level
## pieces (TrackBuilder._carry_after).
var _states: Array[Vector4] = []
var _carries: PackedFloat64Array = PackedFloat64Array()
var _max_height: float = 1000.0
var _first_hand: int = 0
var _leveled: bool = false
## True once the plan is laid: the next step ends the lead (_end).
var _ending: bool = false
## The hills a Wild air block has laid so far (_block_part).
var _air_made: int = 0
## The most trims the end of a walled Wild lead tries next (_end): -1 for
## HOME_BRAKES.
var _end_most: int = -1
## Why the last piece that could not go in was refused, for the trace.
var _why: String = ""
## A climb block left a try for the next step: no line on the trace yet.
var _quiet: bool = false
## Why the last piece _fits looked at does not fit, for the trace.
var _fit_why: String = ""
## The plan's own words, by block, and the blocks moved on (step).
var _plan_words: PackedStringArray = PackedStringArray()
var _moved: PackedInt32Array = PackedInt32Array()
## The pieces the lead starts with, after it levels out (see _init).
var _first: Array = []
## The most pieces the lead may have (see _init), and while the plan is laid
## the most its blocks may have: a Wild one keeps HOME_KEEP for its end.
var _most: int = MOST
var _cap: int = MOST
## How many pieces the lead had before each block that went in.
var _marks: PackedInt32Array = PackedInt32Array()
## For each word of the plan (_words), its block's place in the plan: a
## word put in for a block that did not go in (the other hand, a larger
## helix, another airtime hill, another block in its place) has its block's.
var _block_of: PackedInt32Array = PackedInt32Array()
## The highest and lowest rail of the copy, before the lead and after each
## piece of it: the copy is not refreshed as pieces go on and off (_put,
## _pop), only before TrackCloser.walled asks it (_end).
var _tops: PackedFloat64Array = PackedFloat64Array()
var _bottoms: PackedFloat64Array = PackedFloat64Array()
## By tile, what _fits asks of the world, kept since the world does not
## change while a lead is laid: a tile with something other than scenery or
## this ride's own track on it (_barred), a tile to keep clear (_kept, as
## TrackBuilder._keep_clear marks them).
var _barred_tiles: Dictionary = {}
var _kept_tiles: Dictionary = {}
var _station_rows: Dictionary = {}
## Following Simple's way: the next of its items; what each item pushes
## riders with on Simple's way by the guess, and the speed the train comes
## to it at (learned in the first step); each change as (pieces of the lead
## before it, its item, 1 when a player sees it, 1 for a hill or a drop);
## the items where a change came off (_follow_step); how many came off.
var _at: int = 0
var _own_felts: Array[Vector3] = []
var _own_speeds: PackedFloat64Array = PackedFloat64Array()
var _subs: Array[Vector4i] = []
var _banned: Dictionary = {}
var _backs: int = 0
## True while one of Simple's own pieces is laid (_fits).
var _own_item: bool = false


## A lead for ride r from the open end of cut (a planning copy, left as it
## is), by plan plan of the style, its first blocks blocks only, at most
## about room meters long; lim the forces (Vector3 as TrackPiece.forces) it
## may push riders with; walk the walk from the platform to the paths
## (TrackBuilder._walkway); seed for its few choices; first the route items
## it starts with where they fit, such as the brake run Simple's finish
## starts with, so the train comes no faster to the lead than to that;
## backwards: the plan read from its end (a wild one after its climb and
## drop), its first blocks blocks of that;
## other: the first turn tries the other side first from the one seed picks;
## most: the most pieces it may have, MOST at most.
func _init(park: Park, r: Ride, cut: TrackRide, style: int, plan: int, blocks: int, room: float, lim: Vector3, walk: Dictionary, seed: int, first: Array = [], backwards: bool = false, other: bool = false, most: int = MOST) -> void:
	_park = park
	_most = clampi(most, 0, MOST)
	_cap = maxi(0, _most - HOME_KEEP) if style == WILD else _most
	_first = first
	_ride = r
	_def = r.def
	_style = style
	_room = room
	_lim = lim
	_walk = walk
	_rng.seed = seed
	_first_hand = 1 if _rng.randi() % 2 == 0 else -1
	# A Wild lead turns toward home from the first turn on (_hands), so it
	# comes back to the station's side: other turns it away first.
	if style == WILD:
		_first_hand = 0
	if other:
		_first_hand = -_first_hand if _first_hand != 0 else 2
	var plans: Array = GENTLE_PLANS if style == GENTLE else WILD_PLANS
	var words: Array = (plans[posmod(plan, plans.size())] as Array).duplicate()
	if backwards:
		# A wild plan keeps its climb, up to its drop, or its launch first.
		var keep: int = 0
		if style == WILD:
			var dive: int = words.find("drop") if words[0] == "lift" else (0 if words[0] == "power" else -1)
			keep = dive + 1
		var rest: Array = words.slice(keep)
		rest.reverse()
		words = words.slice(0, keep) + rest
	_words = words.slice(0, maxi(1, blocks))
	for i: int in _words.size():
		_block_of.append(i)
		_plan_words.append(str(_words[i]))
	_t = cut.plan_copy()
	_t.friction = cut.friction
	_t.drag = cut.drag
	_max_height = TrackArea._f(_def.track, "max_height", 1000.0)
	@warning_ignore("integer_division")
	var mid: int = maxi(0, cut.station_length / 2)
	_home = cut.station_tile + World.DIRS[cut.station_dir] * mid
	for seg: TrackSegment in _t.segments:
		_add_own(seg)
	_tops.append(_t.top())
	_bottoms.append(_t.bottom())
	var fwd: Vector2i = World.DIRS[cut.station_dir]
	var side: Vector2i = World.DIRS[(cut.station_dir + 1) % 4]
	for i: int in cut.station_length:
		for k: int in [-2, -1, 1, 2]:
			_station_rows[cut.station_tile + fwd * i + side * k] = true
	_states.append(TrackBuilder._start_state(_t))
	# The block brakes' or the lift's drive, or the station's tyres, which
	# push the train along level track after the platform.
	var carry: float = maxf(_t.end_carry(), _t.end_tyres())
	_carries.append(carry * carry)
	if _t.front_count < 1 or _t.front_count >= _t.segments.size() or _t.drive != "" or _t.is_circuit_complete():
		done = true


## The number of blocks in a plan of the style.
static func plan_blocks(style: int, plan: int) -> int:
	var plans: Array = GENTLE_PLANS if style == GENTLE else WILD_PLANS
	return (plans[posmod(plan, plans.size())] as Array).size()


## Builds the next block, the pieces that level the open end out first.
## True once the lead is done.
func step() -> bool:
	went_on = false
	if done:
		return true
	if not follow.is_empty():
		return _follow_step()
	if not _leveled:
		_leveled = true
		if not _level_out():
			trace.append("can not level out (%s)" % _why)
			done = true
			return true
		if not _first.is_empty():
			trace.append("%s %s" % [" ".join(_first), "first" if _put(_first) else "left out (%s)" % _why])
		if _style == WILD and turn_first:
			_room_turn()
		return false
	if _ending or _next >= _words.size() or lead.size() >= _cap or length >= _room:
		_ending = true
		went_on = _end_most >= 0
		return _end()
	var word: String = str(_words[_next])
	went_on = word.contains("#")
	var block: int = _block_of[_next]
	_next += 1
	_why = ""
	var v: float = _speed()
	var mark: int = lead.size()
	var words: int = _words.size()
	_quiet = false
	var built: bool = _block_part(word)
	if built:
		_marks.append(mark)
		blocks_in.append(block)
	if not _quiet:
		trace.append("%s %s at %.1f m/s" % [word.get_slice("#", 0), "in" if built else "out (%s)" % _why, v])
	# A Wild block in the way, with nothing else left to try for it, goes
	# MOVE_ON straights further on, once a block.
	if not built and _style == WILD and _words.size() == words and _why.ends_with("(in the way)") and not _moved.has(block) \
			and block < _plan_words.size() and not str(_plan_words[block]).begins_with("straight") and str(_plan_words[block]) != "lift":
		_moved.append(block)
		_insert(str(_plan_words[block]))
		_insert("straight:%d" % MOVE_ON)
	# The end, its trims and its check, in a step of its own.
	_ending = _next >= _words.size() or lead.size() >= _cap or length >= _room
	return false


## Wild: where the lead would run into something (the map's edge, a ride,
## the ground) within ROOM_AHEAD straights, so its climb and drop would end
## walled in, a quarter turn first, to the side with more room after it, a
## wide one where the type has one; none where no side has more.
func _room_turn() -> void:
	var ahead: int = _room_ahead(ROOM_AHEAD)
	if ahead >= ROOM_AHEAD:
		return
	var best: int = ahead
	var pick: String = ""
	var fast: bool = false
	for f: bool in [false, true]:
		for hand: String in _hands():
			var only: Array[String] = []
			only.assign([hand])
			var mark: int = lead.size()
			if not _turn(f, only):
				continue
			var n: int = _room_ahead(ROOM_AHEAD)
			_pop(lead.size() - mark)
			if n > best:
				best = n
				pick = hand
				fast = f
		if pick != "":
			break
	if pick == "":
		return
	var hands: Array[String] = []
	hands.assign([pick])
	if _turn(fast, hands):
		turned = true
		trace.append("turns %s first: room for %d straights ahead, %d before" % ["left" if pick == "l" else "right", best, ahead])


## How many straights fit ahead of the lead's end, most at most, as a way
## home fits (_fits), tried and taken off again. The train's speed is not
## asked: only the room.
func _room_ahead(most: int) -> int:
	var p: TrackPiece = TrackCatalog.piece("straight")
	var n: int = 0
	while p != null and n < most:
		var seg: TrackSegment = _fits(p, "")
		if seg == null:
			break
		_t.add_segment(seg, true, false)
		n += 1
	for k: int in n:
		_t.remove_last(true, 0, false)
	return n


## A block of the plan, or a part of one, so no step does too much: a turn
## or an element a hand a step (the other hand next, in a step of its own,
## when the first does not go in); a Wild helix its medium sizes, then its
## large ones; a Wild air block a hill a step; a climb a try a step
## (_climb_part). The lead is the same as were each block laid in one step.
func _block_part(word: String) -> bool:
	var base: String = word.get_slice("#", 0)
	if base == "lift" or base == "power":
		return _climb_part(base, int(word.get_slice("#", 1)) if word.contains("#") else 0)
	var name: String = word.get_slice("@", 0)
	if HANDED.has(name):
		var hand: String = word.get_slice("@", 1) if word.contains("@") else _hands()[0]
		var only: Array[String] = []
		only.assign([hand])
		var built: bool = _element(only) if name == "element" else _turn(name == "fast_turn", only)
		if not built and not word.contains("@"):
			_insert("%s@%s" % [name, "r" if hand == "l" else "l"])
		elif not built and _style == WILD and name == "element" and not _plan_words.slice(0, _block_of[_next - 1] + 1).has("camelback"):
			# No element on either hand: the camelback in its place, where the
			# type has it and the plan has none before. By the blocks so far
			# only, so a shorter plan lays the same (last_block_in).
			_insert("camelback")
		return built
	if _style == WILD and word == "helix":
		if _helix(["medium"]):
			return true
		_insert("helix_large")
		return false
	if word == "helix_large":
		if _helix(["large"]):
			return true
		# No helix fits: a fast turn in its place.
		if _style == WILD:
			_insert("fast_turn")
		return false
	if _style == WILD and (word == "air" or word == "air_more"):
		_air_made = 0 if word == "air" else _air_made
		if not _air_hill():
			return false
		_air_made += 1
		if _air_made < AIR_HILLS:
			_insert("air_more")
		return true
	return _block(word)


## Puts word in the plan as the next one, for the block just tried.
func _insert(word: String) -> void:
	_words.insert(_next, word)
	_block_of.insert(_next, _block_of[_next - 1] if _next > 0 else 0)


## The last block of the plan that went in, by its place in the plan; -1
## when none did. A lead laid by the plan's first blocks only, up to past
## this one, is the same lead.
func last_block_in() -> int:
	var out: int = -1
	for b: int in blocks_in:
		out = maxi(out, b)
	return out


## The plan is laid: done. A Wild lead the train comes off faster than
## HOME_FAST ends with trim brakes set to it, as many as bring it down to
## that by the guess (as TrackBuilder._tail_needed counts them), fewer where
## those do not fit. Where its end is walled (TrackCloser.walled: no way home
## can start there), it tries one fewer trim the next step, down to none;
## then it loses its last block, and so on, a try a step (so no step does
## too much). True once done.
func _end() -> bool:
	_cap = _most
	if _style != WILD or lead.is_empty():
		done = true
		return true
	var trims: int = 0 if _end_most == 0 else _home_brakes(HOME_BRAKES if _end_most < 0 else _end_most)
	var why: String = _walled()
	if why == "":
		done = true
		return true
	if trims > 0:
		_pop(trims)
		_end_most = trims - 1
		return false
	_end_most = -1
	var mark: int = _marks[_marks.size() - 1] if not _marks.is_empty() else 0
	if not _marks.is_empty():
		_marks.resize(_marks.size() - 1)
		blocks_in.resize(blocks_in.size() - 1)
	trace.append("walled (%s): the last %d pieces off" % [why, lead.size() - mark])
	_pop(lead.size() - mark)
	done = lead.is_empty()
	return done


## Why no way home can start from the lead's end (TrackCloser.walled), "" when
## one can.
func _walled() -> String:
	_t.refresh()
	return TrackCloser.walled(_park, TrackCloser.stand_in(_ride, _t), true)


## The trim brakes a Wild lead ends with (see _end), most at most: how many
## went in.
func _home_brakes(most: int) -> int:
	var v: float = _speed()
	if v <= HOME_FAST or most < 1:
		return 0
	var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
	var over: float = v * v - HOME_FAST * HOME_FAST - 2.0 * TrackRide.BRAKE_DECEL * 0.5 * _t.train_length()
	var n: int = clampi(ceili(over / per), 1, mini(most, HOME_BRAKES))
	var trim: String = "straight:brake:%d" % roundi(HOME_FAST * 10.0)
	while n >= 1:
		if _put(_times(trim, n)):
			trace.append("%d trims at %.1f m/s" % [n, v])
			return n
		n -= 1
	trace.append("no trims at %.1f m/s (%s)" % [v, _why])
	return 0


func _block(word: String) -> bool:
	if word.begins_with("straight:"):
		var n: int = int(word.get_slice(":", 1))
		if _style == GENTLE and _speed() > GENTLE_TOP and _put(["straight:brake:%d" % roundi(GENTLE_TOP * 10.0)] + _times("straight", n - 1)):
			return true
		return _put(_times("straight", n))
	match word:
		"hill":
			return _hill(false)
		"air":
			return _hill(true)
		"dip":
			return _dip()
		"turn":
			return _turn(false, _hands())
		"fast_turn":
			return _turn(true, _hands())
		"helix":
			return _helix(["medium", "large"] if _style == WILD else ["large"])
		"drop":
			return _drop()
		"element":
			return _element(_hands())
		"camelback":
			return _camelback()
	return false


# Blocks ---------------------------------------------------------------------

## Levels the open end out within the style's limits (_level). Where they
## let no piece do it, as Simple's way home does it (level_with, its own
## first pieces, which passed its test), pushing riders as they do there
## (own_from counts them), else within the limits any way home keeps to
## (TrackCloser.RIDE): the end has to level out for any finish, and
## Simple's finish levels it out the same way. True when the lead runs
## level.
func _level_out() -> bool:
	var mark: int = lead.size()
	if _level():
		return true
	var whys: PackedStringArray = [_why]
	_pop(lead.size() - mark)
	# Simple's own pieces where it levels out push riders as they do on
	# Simple's way: the player's pieces before them leave no calmer way.
	var keep: Vector3 = _lim
	_lim = Vector3(99.0, 99.0, -99.0)
	_own_item = true
	for item: Variant in level_with:
		if _runs_level() or lead.size() - mark >= LEVEL_MOST or not _put([item]):
			break
	_own_item = false
	var ok: bool = lead.size() > mark and _runs_level()
	if ok:
		own_from = lead.size() - mark
	else:
		whys.append("as Simple's: %s" % (_why if _why != "" else "%d pieces" % (lead.size() - mark)))
		_pop(lead.size() - mark)
		_lim = Vector3(maxf(keep.x, TrackCloser.RIDE.x), maxf(keep.y, TrackCloser.RIDE.y), minf(keep.z, TrackCloser.RIDE.z))
		ok = _level()
		if not ok:
			whys.append(_why)
			_pop(lead.size() - mark)
	_lim = keep
	_why = "; ".join(whys)
	if ok:
		trace.append("levels out as a way home does")
	return ok


## True when the front end runs level and upright.
func _runs_level() -> bool:
	var e: Dictionary = _t.end_state(true)
	return int(e["slope"]) == 0 and int(e["bank"]) == 0


## Levels the open end out: off any bank, then off any slope, a step at a
## time. A climb on the chain keeps the chain to its top, as a player builds
## it (Bart, 2026-12-26: the lift goes on until the ride heads down). True
## when it ends level, at once when it is.
func _level() -> bool:
	for i: int in 8:
		var e: Dictionary = _t.end_state(true)
		var slope: int = int(e["slope"])
		var bank: int = int(e["bank"])
		if slope == 0 and bank == 0:
			return true
		var id: String = ""
		if bank != 0:
			id = "bank_%s_%s" % [TrackCatalog.bank_name(bank), TrackCatalog.bank_name(bank - signi(bank))]
		else:
			id = "slope_%s_%s" % [TrackCatalog.slope_name(slope), TrackCatalog.slope_name(slope - signi(slope))]
			var last: TrackSegment = _t.last_segment(true)
			if slope > 0 and last != null and last.flags & TrackSegment.FLAG_LIFT != 0:
				id += ":lift"
		if not _put([id]):
			return false
	return false


## A hill, the highest of a few that the train gets over. Gentle: it crests
## at CREST_MIN or more within the limits; where the train is too slow for
## any, a low one with the chain on its climb, where the type has a chain.
## Wild (air): one airtime hill (_air_hill); a Wild air block lays
## AIR_HILLS of them at most, one a step (_block_part).
func _hill(air: bool) -> bool:
	if air:
		return _air_hill()
	var v: float = _speed()
	# The highest the train gets over at all, with some loss on the way.
	var top: int = int((0.85 * v * v - CREST_MIN * CREST_MIN) / (2.0 * TrackRide.GRAVITY))
	var h: int = mini(top, 9)
	if h % 2 == 0:
		h -= 1
	while h >= 5:
		if _put(_hill_ids(h, false), air):
			return true
		h -= 2
	if air or TrackBuilder.family_state(_park, _def, "chain_lift") != "ok":
		return false
	h = HILL_LIFT
	while h >= 5:
		if _put(_hill_ids(h, true)):
			return true
		h -= 2
	return false


## One airtime hill: the lowest whose crest lifts riders below AIR_HIGH
## within the limits, on plain slopes first, which take fewer tiles.
func _air_hill() -> bool:
	var v: float = _speed()
	var top: int = mini(int((0.85 * v * v - CREST_MIN * CREST_MIN) / (2.0 * TrackRide.GRAVITY)), 21)
	if top < 5:
		_why = "too slow for a hill"
		return false
	for long: bool in [false, true]:
		for a: int in range(5, top + 1, 2):
			if _put(_hill_ids(a, false, long), true):
				return true
			# A higher hill of the kind crests slower: no airtime either.
			if _why == "no airtime":
				break
	return false


## A dip down and up again where the track runs high enough over the ground.
func _dip() -> bool:
	for size: int in [7, 5]:
		@warning_ignore("integer_division")
		var a: int = (size - 5) / 2
		var ids: Array = ["slope_0_m1"] + _times("slope_m1_m1", a) + ["slope_m1_0", "slope_0_1"] + _times("slope_1_1", a) + ["slope_1_0"]
		if _put(ids):
			return true
	return false


## A quarter turn, of the type's turns: leaning curves where the type has
## them, banked and flat ones. Gentle takes the wide sizes, the one that
## pushes least sideways at the speed, and a Gentle turn the train comes to
## too fast gets trim brakes before it, TRIMS_MOST at most. A Wild fast turn
## is the one that pushes most within WILD_SIDE, else the gentlest that fits,
## else the gentlest that fits with trims before it that slow the train to
## where it pushes WILD_SIDE.
## hands: the sides to try, in order (_hands).
func _turn(fast: bool, hands: Array[String]) -> bool:
	# A Wild turn at the crest of a climb is the type's tight curve where it
	# has one, as a mouse takes its hairpins, before the gentler ones.
	if _style == WILD and not fast and TrackBuilder.family_state(_park, _def, "curve_tight") == "ok":
		for hand: String in hands:
			if _put(["curve_tight_%s" % hand]):
				return true
	var sizes: Array[String] = []
	sizes.assign(["small", "medium", "large"] if fast else ["large", "medium"])
	for hand: String in hands:
		var options: Array = []
		for size: String in sizes:
			options.append(["lean_curve_%s_%s_b2" % [size, hand]])
			options.append(["lean_curve_%s_%s_b1" % [size, hand]])
			options.append(_banked(hand, 2, ["curve_%s_%s_b2" % [size, hand]]))
			options.append(_banked(hand, 1, ["curve_%s_%s_b1" % [size, hand]]))
			options.append(["curve_%s_%s" % [size, hand]])
		var v: float = _speed()
		options.sort_custom(func(a: Array, b: Array) -> bool: return _side_at(a, v) < _side_at(b, v))
		# A fast turn tries no turn twice: one that did not go in will not.
		var tried: PackedByteArray = PackedByteArray()
		tried.resize(options.size())
		if fast:
			for i: int in range(options.size() - 1, -1, -1):
				if _side_at(options[i], v * 1.05) <= WILD_SIDE:
					tried[i] = 1
					if _put(options[i]):
						return true
		for i: int in options.size():
			if tried[i] == 0 and _put(options[i]):
				return true
		# Slower, with trims before the gentlest turn that fits then: a Wild
		# fast turn slowed to where it pushes WILD_SIDE.
		for ids: Array in options:
			var want: float = _calm_v(ids, WILD_SIDE if fast else _lim.x)
			if want <= 0.0:
				continue
			var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
			var n: int = ceili((v * v - want * want - 2.0 * TrackRide.BRAKE_DECEL * 0.5 * _t.train_length()) / per)
			if n < 1 or n > TRIMS_MOST:
				continue
			if _put(_times("straight:brake:%d" % maxi(30, floori(want * 10.0)), n) + ids):
				return true
	return false


## A half turn on a helix, with the bank changes before and after it: down
## first, up where the train is fast enough. A Gentle helix where the track
## runs too low and too slow for either climbs on the chain first, where the
## type has a chain, and comes down the helix to about where it started.
## sizes: the helix sizes to try, in order (Gentle large, Wild medium, then
## large).
func _helix(sizes: Array) -> bool:
	var levels: Array[int] = []
	levels.assign([1] if _style == GENTLE else [2, 1])
	# A Wild helix comes round to head home: up first, which slows the train.
	var ways: Array[String] = []
	ways.assign(["down", "up"] if _style == GENTLE else ["up", "down"])
	for size: Variant in sizes:
		for hand: String in _hands():
			for way: String in ways:
				for level: int in levels:
					if _put(_banked(hand, level, ["helix_%s_%s_%s_b%d" % [size, hand, way, level]])):
						return true
	if _style != GENTLE or TrackBuilder.family_state(_park, _def, "chain_lift") != "ok":
		return false
	# One meter higher than the helix comes down, so it ends above the ground.
	var h: int = int(TrackCatalog.HELIX_RISE["large"]) + 1
	@warning_ignore("integer_division")
	var climb: Array = ["slope_0_1:lift"] + _times("slope_1_1:lift", (h - 5) / 2) + ["slope_1_0:lift"]
	for hand: String in _hands():
		for level: int in levels:
			if _put(climb + _banked(hand, level, ["helix_large_%s_down_b%d" % [hand, level]])):
				return true
	return false


## Down as far as the ground and the pieces allow, for speed: steep where
## the type has steep slopes and the drop is 25 m or more. A train too fast
## for the top of the drop gets trim brakes before it (_put_trimmed).
func _drop() -> bool:
	var h: int = int(_t.end_state(true)["z"]) - _ground_at_end()
	if h < 5:
		_why = "%d m over the ground" % h
		return false
	if h % 2 == 0:
		h -= 1
	var steep: bool = TrackBuilder.family_state(_park, _def, "steep_slope") == "ok"
	# Steep, 2 + 8 + 8 a tile + 12 + 3 m, down to the ground at most: fewer
	# pieces than gentle ones.
	if steep and h >= 25:
		@warning_ignore("integer_division")
		var n: int = (h - 25) / 8
		while n >= 0:
			if _put_trimmed(["slope_0_m1", "slope_m1_m2"] + _times("slope_m2_m2", n) + ["slope_m2_m1", "slope_m1_0"]):
				return true
			n -= 1
	# Wild, on long slopes where the type has them: 4 + 2 a tile + 6 m, fewer
	# pieces, and a softer crest at the top.
	if _style == WILD and _long_ok():
		var hl: int = h + 1 if h + 1 <= int(_t.end_state(true)["z"]) - _ground_at_end() else h - 1
		while hl >= 10:
			@warning_ignore("integer_division")
			if _put_trimmed(["slope_0_m1_long"] + _times("slope_m1_m1", (hl - 10) / 2) + ["slope_m1_0_long"]):
				return true
			hl -= 2
	while h >= 5:
		var ids: Array = []
		if steep and h >= 25:
			@warning_ignore("integer_division")
			var n2: int = (h - 25) / 8
			@warning_ignore("integer_division")
			var a: int = (h - 25 - 8 * n2) / 2
			ids = ["slope_0_m1", "slope_m1_m2"] + _times("slope_m2_m2", n2) + ["slope_m2_m1"] + _times("slope_m1_m1", a) + ["slope_m1_0"]
		else:
			@warning_ignore("integer_division")
			var a2: int = (h - 5) / 2
			ids = ["slope_0_m1"] + _times("slope_m1_m1", a2) + ["slope_m1_0"]
		if _put_trimmed(ids):
			return true
		h -= 2
	return false


## A climb block, a try a step, as no step may do too much (a climb of 25 m
## is a dozen pieces, and there may be a dozen climbs to try): the k-th of
## _climb_tries. Where it does not go in and another is left, that one is
## tried in a step of its own, as "lift#k" or "power#k". "lift": a climb on
## the chain, else on the launch (a type with no chain, or where the chain
## does not go in), else the launch alone. "power": the launch where the
## ride has one, else a climb on the chain and a drop.
func _climb_part(base: String, k: int) -> bool:
	if base == "power" and k == 0 and _launch():
		return true
	var tries: Array = _climb_tries(base)
	if k >= tries.size():
		return false
	var ids: Array = tries[k][1]
	if _put_trimmed(ids) if bool(tries[k][0]) else _put(ids):
		if base == "power":
			_drop()
		return true
	if k + 1 < tries.size():
		_insert("%s#%d" % [base, k + 1])
		_quiet = true
	return false


## The tries of a climb block, in order, each [true, ids] for a climb on the
## chain (laid by _put_trimmed: a train too fast for its foot gets trim
## brakes before it) or [false, ids] for one on the launch (laid by _put).
## The chain climbs are as high as the type allows and LIFT_MOST at most,
## the highest first: steep where the type has steep slopes and the climb
## is 25 m or more (fewer pieces), else gentle. A Wild one is LIFT_LEAST at
## least, or where the type's height keeps it lower, as high as that allows,
## 5 m at least. "lift" then has the climbs on the launch (_launch_tries).
## _why says why there is no chain climb, where there is none.
func _climb_tries(base: String) -> Array:
	var out: Array = []
	if TrackBuilder.family_state(_park, _def, "chain_lift") != "ok":
		_why = "no chain"
	else:
		var top: int = _climb_top(LIFT_MOST)
		var least: int = maxi(5, mini(LIFT_LEAST, top - 1)) if _style == WILD else 5
		if top < least:
			_why = "no room to climb (%d m)" % top
		else:
			for ids: Array in _climbs(top, least):
				out.append([true, _lifted(ids)])
	if base == "lift":
		out.append_array(_launch_tries())
	return out


## The highest a climb from the open end may go, in m: most, LIFT_GENTLE at
## most for a Wild one where the type has no steep slopes, and within the
## type's height over the copy's lowest rail (as TrackArea counts it, by the
## span of the whole track), 4 m to spare.
func _climb_top(most: int) -> int:
	var z: float = float(_t.end_state(true)["z"])
	var room: float = _max_height - (z - _bottom())
	var steep_ok: bool = TrackBuilder.family_state(_park, _def, "steep_slope") == "ok"
	return mini(most if steep_ok or _style != WILD else mini(most, LIFT_GENTLE), int(room) - 4)


## The climbs of top m at most and least at least, flat to flat, the
## highest first: steep where the type has steep slopes and the climb is
## 25 m or more (3 + 12 + 8 a tile + 8 + 2 m); for Wild on long slopes where
## the type has them (6 + 2 a tile + 4 m, fewer pieces than plain ones); on
## plain slopes (3 + 2 a tile + 2 m).
func _climbs(top: int, least: int) -> Array:
	var out: Array = []
	if TrackBuilder.family_state(_park, _def, "steep_slope") == "ok" and top >= 25:
		@warning_ignore("integer_division")
		out.append(["slope_0_1", "slope_1_2"] + _times("slope_2_2", (top - 25) / 8) + ["slope_2_1", "slope_1_0"])
	if _style == WILD and _long_ok():
		var hl: int = top if top % 2 == 0 else top - 1
		while hl >= maxi(least, 10):
			@warning_ignore("integer_division")
			out.append(["slope_0_1_long"] + _times("slope_1_1", (hl - 10) / 2) + ["slope_1_0_long"])
			hl -= 2
	var h: int = top if top % 2 == 1 else top - 1
	while h >= least:
		@warning_ignore("integer_division")
		out.append(["slope_0_1"] + _times("slope_1_1", (h - 5) / 2) + ["slope_1_0"])
		h -= 2
	return out


## The tries of a Wild climb on the ride's launch, where the type launches
## (as _climb_tries): the launch straights, then up as high as the launched
## train gets over with CREST_MIN to spare by the guess (0.85 of its v^2, as
## for a hill), within the type's height (_climb_top), none lower than 5 m;
## then the launch alone: a launch is wild by itself.
func _launch_tries() -> Array:
	var out: Array = []
	if _style != WILD or _t.launch_speed <= 0.0 or TrackArea.speed_limits(_def, "launch").y <= 0:
		return out
	var v: float = _t.launch_speed
	var top: int = mini(_climb_top(LIFT_MOST), int((0.85 * v * v - CREST_MIN * CREST_MIN) / (2.0 * TrackRide.GRAVITY)))
	if top >= 5:
		for ids: Array in _climbs(top, 5):
			out.append([false, ["straight:launch", "straight:launch"] + ids])
	out.append([false, ["straight:launch", "straight:launch"]])
	return out


## Lays ids (as _put does), or, where the train comes too fast to the first
## of them for the limits, trim brakes before them first, set to the
## fastest the train takes that piece at within the limits by the guess, as
## many as take that much speed off (as _home_brakes counts them),
## ELEMENT_TRIMS at most.
func _put_trimmed(ids: Array, air: bool = false) -> bool:
	if _put(ids, air):
		return true
	var first: String = str(ids[0]).get_slice(":", 0)
	if not _why.begins_with(first + " pushes"):
		return false
	var u: float = _element_speed(TrackCatalog.piece(first))
	if u <= 0.0:
		return false
	var v: float = _speed()
	var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
	var n: int = clampi(ceili((v * v - u * u - TrackRide.BRAKE_DECEL * _t.train_length()) / per), 1, ELEMENT_TRIMS)
	return _put(_times("straight:brake:%d" % floori(u * 10.0), n) + ids, air)


## True when the type and the park have the long slopes, in the large size.
func _long_ok() -> bool:
	return TrackBuilder.family_state(_park, _def, "long_slope") == "ok" and TrackBuilder.size_allowed(_def, "large")


## Route items ids with the chain on each.
static func _lifted(ids: Array) -> Array:
	var out: Array = []
	for id: Variant in ids:
		out.append(str(id) + ":lift")
	return out


## Two launch straights, where the type launches and the ride has a launch
## speed set.
func _launch() -> bool:
	if _t.launch_speed <= 0.0 or TrackArea.speed_limits(_def, "launch").y <= 0:
		_why = "no launch"
		return false
	return _put(["straight:launch", "straight:launch"])


## One of the type's elements (ELEMENTS) the train takes within the limits
## and gets over the top of, with a straight before and after it, or only
## after it where that fits and the other does not, on the sides hands
## gives, in order. A train too fast for those that fit gets trim brakes on
## straights before one, ELEMENT_TRIMS at most.
func _element(hands: Array[String]) -> bool:
	for hand: String in hands:
		var fast: Array[String] = []
		for key: String in ELEMENTS:
			var id: String = "%s_%s" % [key, hand]
			if _put(["straight", id, "straight"]):
				return true
			var pushes: bool = _why.begins_with(id + " pushes")
			if _put([id, "straight"]):
				return true
			if pushes or _why.begins_with(id + " pushes"):
				fast.append(id)
		# Too fast for those that fit: trim brakes on straights before one,
		# set to the fastest it takes within the limits by the guess, as many
		# as take that much speed off (as _home_brakes counts them).
		var v: float = _speed()
		var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
		for id: String in fast:
			var u: float = _element_speed(TrackCatalog.piece(id))
			if u <= 0.0:
				continue
			var n: int = clampi(ceili((v * v - u * u - TrackRide.BRAKE_DECEL * _t.train_length()) / per), 1, ELEMENT_TRIMS)
			if _put(_times("straight:brake:%d" % floori(u * 10.0), n) + [id, "straight"]):
				return true
	return false


## The fastest a train takes element p within the limits by the guess
## (_felt_of), in m/s, below the speed it comes at now, ELEMENT_TRIM less at
## least; 0 when none, or for no such piece.
func _element_speed(p: TrackPiece) -> float:
	if p == null:
		return 0.0
	var low: float = minf(_lim.z, TrackRatings.G_DOWN_LIMIT - 0.01) if INVERTS.has(p.element) else _lim.z
	var u: float = _speed() - ELEMENT_TRIM
	while u > CREST_MIN:
		var felt: Vector3 = _felt_of(p, Vector4(u * u, 0.0, 0.0, 0.0), Vector4.ZERO)
		if felt.x <= _lim.x and felt.y <= _lim.y and felt.z >= low:
			return u
		u -= ELEMENT_TRIM
	return 0.0


## A camelback, the long floating crest, where the type has it.
func _camelback() -> bool:
	for a: int in [2, 1, 0]:
		if _put(["slope_0_1"] + _times("slope_1_1", a) + ["camelback"] + _times("slope_m1_m1", a) + ["slope_m1_0"], true):
			return true
	return false


# Following Simple's way -----------------------------------------------------

## Makes this a lead that follows Simple's way (follow): items its route
## items, most the most pieces the lead may have. A climb on the chain keeps
## the chain to its top, as _level lays it.
func follow_way(items: Array, most: int) -> void:
	follow = items.duplicate()
	_most = maxi(0, most)
	_cap = _most
	var last_seg: TrackSegment = _t.last_segment(true)
	var lifted: bool = last_seg != null and last_seg.flags & TrackSegment.FLAG_LIFT != 0
	for i: int in follow.size():
		var item: String = str(follow[i])
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p == null:
			break
		if item.contains(":"):
			lifted = item.get_slice(":", 1) == "lift"
		elif lifted and p.rise > 0 and TrackBuilder.modifier_fits(_def, p, true, "lift"):
			follow[i] = item + ":lift"
		else:
			lifted = false

## A step of a lead that follows Simple's way (follow). The first step lays
## the way as it is and takes it off again, to learn what each piece pushes
## riders with there and how fast the train comes to it (_follow_learn).
## Then a step a piece: a change in the style where one fits at the next
## item (_reshape), else Simple's own piece, which may push riders no harder
## than it does on Simple's way (FELT_SPARE) or than the style's limits let.
## Where Simple's next piece does not go on after a change (the train comes
## to it too fast or too slow, or the change is in its way), the last change
## comes off and is not tried at that item again, FOLLOW_BACKS times at
## most. The lead ends before the way's last piece, which joins the
## station. With no change a player sees (seen) the lead is empty. True
## once done.
func _follow_step() -> bool:
	if _own_speeds.is_empty():
		return _follow_learn()
	went_on = true
	var last: int = follow.size() - 1
	if _at >= last:
		if seen == 0:
			trace.append("Simple's way: nothing to change%s" % ("" if changes.is_empty() else " a player sees (%s)" % ", ".join(changes)))
			_follow_off()
		else:
			trace.append("Simple's way changed: %s" % ", ".join(changes))
		done = true
		return true
	var used: int = _reshape(_at)
	if used > 0:
		_at += used
		return false
	var item: String = str(follow[_at])
	if _put_own(item, _at):
		_at += 1
		return false
	if _subs.is_empty() or _backs >= FOLLOW_BACKS:
		trace.append("Simple's way does not go on at %s (%s)%s" % [item, _why, "" if changes.is_empty() else " after %s" % ", ".join(changes)])
		_follow_off()
		done = true
		return true
	# The last change off; that item stays as Simple has it.
	_backs += 1
	var sub: Vector4i = _subs.pop_back()
	_pop(lead.size() - sub.x)
	_at = sub.y
	seen -= sub.z
	_banned[sub.y] = true
	changes.append("(%s off: %s at %s)" % [changes[changes.size() - 1] if not changes.is_empty() else "", item, _why])
	if _subs.is_empty():
		changed_from = -1
	return false


## The lead that follows Simple's way comes to nothing: all of it off.
func _follow_off() -> void:
	_pop(lead.size())
	changed_from = -1
	seen = 0
	_subs.clear()


## The first step of a lead that follows Simple's way: lays the way as it is
## up to its last piece, within no limits but the track's own, to learn what
## each piece pushes riders with and how fast the train comes to it, then
## takes it all off again. Where one of Simple's pieces does not go on as
## it is, the lead is empty. True once done (only then).
func _follow_learn() -> bool:
	var keep: Vector3 = _lim
	_lim = Vector3(99.0, 99.0, -99.0)
	_own_item = true
	var last: int = follow.size() - 1
	for i: int in last:
		_own_speeds.append(_speed())
		if not _put([follow[i]]):
			trace.append("Simple's way does not lay again at %s (%s)" % [str(follow[i]), _why])
			_own_item = false
			_lim = keep
			_follow_off()
			done = true
			return true
		_own_felts.append(felts[felts.size() - 1])
	_own_speeds.append(_speed())
	_own_item = false
	_lim = keep
	_pop(lead.size())
	if last < 1:
		done = true
		return true
	return false


## Lays Simple's own item i as it is: it may push riders as hard as on
## Simple's way (FELT_SPARE more) or as the style's limits let.
func _put_own(item: String, i: int) -> bool:
	var keep: Vector3 = _lim
	var f: Vector3 = _own_felts[i]
	_lim = Vector3(maxf(_lim.x, f.x + FELT_SPARE), maxf(_lim.y, f.y + FELT_SPARE), minf(_lim.z, f.z - FELT_SPARE))
	_own_item = true
	var ok: bool = _put([item])
	_own_item = false
	_lim = keep
	return ok


## A change in the style at item i of Simple's way, laid where one fits:
## how many of its items it stands for, 0 when none fits. Each keeps the
## way's tiles from where it starts to where it ends (_shift), so Simple's
## way goes on after it as before. Gentle: a hill on a run of straights (the
## train gets over it by itself, else with the chain on its climb and trims
## after it down to Simple's speed there), a turn one size wider, a flat
## curve that leans. Wild: airtime hills on a run where the train is fast,
## else a climb on the chain and a drop with trims after it, a turn one size
## tighter that riders feel, a long descent made steep.
func _reshape(i: int) -> int:
	if _banned.has(i):
		return 0
	var last: int = follow.size() - 1
	var mark: int = lead.size()
	var used: int = 0
	var word: String = ""
	var run: int = 0
	while i + run < last and _run_item(str(follow[i + run])):
		run += 1
	var hills: int = 0
	for s: Vector4i in _subs:
		hills += s.w
	# Gentle keeps a straight before a curve, so the turn can be made wider.
	var room: int = run
	if _style == GENTLE and i + run < last and not _curve_parts(str(follow[i + run])).is_empty():
		room -= 1
	var hill: int = 0
	if room >= RUN_LEAST and hills < FOLLOW_HILLS:
		var r: Array = _run_change(i, room)
		hill = 1 if int(r[0]) > 0 else 0
		used = int(r[0])
		word = str(r[1])
	if used == 0:
		var t: Array = _turn_change(i, last)
		used = int(t[0])
		word = str(t[1])
	if used == 0 and _style == WILD and hills < FOLLOW_HILLS:
		var d: Array = _descent_change(i, last)
		used = int(d[0])
		word = str(d[1])
		hill = 1 if used > 0 else 0
	if used == 0:
		return 0
	var sees: int = 0 if word.begins_with("lean") else 1
	_subs.append(Vector4i(mark, i, sees, hill))
	seen += sees
	changes.append(word)
	if changed_from < 0:
		changed_from = mark
	return used


## A change on a run of n straights from item i, plain or with Simple's trim
## brakes on them (_run_item): [items it stands for, word], [0, ""] when none
## fits.
func _run_change(i: int, n: int) -> Array:
	var v: float = _speed()
	var top: int = int((0.85 * v * v - CREST_MIN * CREST_MIN) / (2.0 * TrackRide.GRAVITY))
	var chain: bool = TrackBuilder.family_state(_park, _def, "chain_lift") == "ok"
	if _style == GENTLE:
		# The highest the train gets over by itself, within the calm limits.
		for h: int in [9, 7, 5]:
			var ids: Array = _hill_ids(h, false)
			var tiles: int = _shift(ids).x
			if h <= top and tiles <= n and _put(ids):
				return [tiles, "hill %d m" % h]
		if not chain:
			return [0, ""]
		# On the chain, with trims before it where the train comes too fast
		# for its climb, and after it down to the speed Simple had there.
		for h: int in [7, 5]:
			var ids: Array = _hill_ids(h, true)
			var mark: int = lead.size()
			var before: int = _put_trimmed_in(ids, false, n)
			if before < 0:
				continue
			var tiles: int = before + _shift(ids).x
			var after: int = _put_trimmed_to([], _own_speeds[i + tiles], n - tiles)
			if after >= 0:
				return [tiles + after, "hill %d m on the chain%s" % [h, ", %d trims" % (before + after) if before + after > 0 else ""]]
			_pop(lead.size() - mark)
		return [0, ""]
	# Wild: where the train is fast, airtime hills (_air_run), which make a
	# ride more exciting than any drop no higher than the player's does;
	# else a climb on the chain and a drop, as high as the run and the type
	# let, the airtime hills the drop's speed takes after it, and trims at
	# the end of the run down to the speed Simple's way had there.
	if top >= 5:
		var air: Array = _air_run(i, 0, n)
		if int(air[0]) > 0:
			return air
	if not chain:
		return [0, ""]
	for climb: Array in _climbs(_climb_top(LIFT_MOST), 5):
		var ids: Array = _lifted(climb) + _mirror(climb)
		var mark: int = lead.size()
		var before: int = _put_trimmed_in(ids, false, n)
		if before < 0:
			continue
		var r: Array = _air_run(i, before + _shift(ids).x, n)
		if int(r[0]) > 0:
			return [int(r[0]), "lift and drop %d m%s%s" % [_shift(climb).w, ", %d trims before" % before if before > 0 else "", ", " + str(r[1]) if str(r[1]) != "" else ""]]
		_pop(lead.size() - mark)
	return [0, ""]


## Wild, on a run of n straights from item i, used of them laid already: as
## many airtime hills as fit (the lowest that floats riders, AIR_HILLS at
## most; the first with trims before it where the train comes too fast for
## its climb), then trims down to the speed Simple's way had at the run's
## end, on its last straights. Where those do not fit, none, where the rest
## of Simple's way takes the train as fast (_rest_goes_on); else one hill
## fewer. [items it stands for, word] once some of it went in (used counts),
## [0, ""] when nothing did (and nothing more is laid).
func _air_run(i: int, used: int, n: int) -> Array:
	var marks: PackedInt32Array = [lead.size()]
	var tiles: PackedInt32Array = [used]
	var heights: PackedInt32Array = []
	var before: int = 0
	while heights.size() < AIR_HILLS:
		var v: float = _speed()
		var top: int = mini(int((0.85 * v * v - CREST_MIN * CREST_MIN) / (2.0 * TrackRide.GRAVITY)), 21)
		var made: int = 0
		for a: int in range(5, top + 1, 2):
			var ids: Array = _hill_ids(a, false, false)
			var room: int = n - tiles[tiles.size() - 1]
			if _shift(ids).x > room:
				break
			var k: int = _put_trimmed_in(ids, true, room) if heights.is_empty() else (0 if _put(ids, true) else -1)
			if k >= 0:
				made = a
				if heights.is_empty():
					before = k
				tiles.append(tiles[tiles.size() - 1] + k + _shift(ids).x)
				marks.append(lead.size())
				heights.append(a)
				break
			# A higher hill crests slower: no airtime either.
			if _why == "no airtime":
				break
		if made == 0:
			break
	while true:
		var at: int = tiles[tiles.size() - 1]
		if at == 0:
			return [0, ""]
		var words: PackedStringArray = []
		for h: int in heights:
			words.append("airtime hill %d m" % h)
		var trims: int = _put_trimmed_to([], _own_speeds[mini(i + n, _own_speeds.size() - 1)], n - at)
		if trims < 0 and _rest_goes_on(i + at):
			trims = 0
		if trims >= 0:
			if before + trims > 0:
				words.append("%d trims" % (before + trims))
			return [at + trims, ", ".join(words)]
		if heights.is_empty():
			return [0, ""]
		_pop(lead.size() - marks[marks.size() - 2])
		marks.resize(marks.size() - 1)
		tiles.resize(tiles.size() - 1)
		heights.resize(heights.size() - 1)
		if heights.is_empty():
			before = 0
	return [0, ""]


## A turn of another size at item i, where the way has the straights a
## wider one takes in or a tighter one gives out: [items it stands for,
## word], [0, ""] when none fits. Gentle: one size wider (tight to small,
## small to medium with a straight each side; medium to large with two),
## else the flat curve leaning where the type has the leaning curves and it
## pushes riders less. Wild: one size tighter where riders feel it
## (TIGHT_FELT) within the limits.
func _turn_change(i: int, last: int) -> Array:
	var item: String = str(follow[i])
	if _style == GENTLE:
		for wide: Array in [[1, "tight", "small"], [1, "small", "medium"], [2, "medium", "large"]]:
			var k: int = int(wide[0])
			if i + 2 * k >= last:
				continue
			var ok: bool = true
			for j: int in k:
				ok = ok and str(follow[i + j]) == "straight" and str(follow[i + k + 1 + j]) == "straight"
			if not ok:
				continue
			var mid: Array = _curve_parts(str(follow[i + k]))
			if mid.is_empty() or str(mid[0]) != str(wide[1]):
				continue
			var id: String = "%scurve_%s_%s%s" % ["lean_" if bool(mid[2]) else "", wide[2], mid[1], "_b%d" % int(mid[3]) if bool(mid[2]) else ""]
			if _same_shift([id], i, 2 * k + 1) and _put([id]):
				return [2 * k + 1, "%s turn made %s" % [mid[0], wide[2]]]
		var flat: Array = _curve_parts(item)
		if flat.is_empty() or bool(flat[2]) or str(flat[0]) == "tight":
			return [0, ""]
		var v: float = _speed()
		var before: float = _side_at([item], v)
		for level: int in [1, 2]:
			var id: String = "lean_curve_%s_%s_b%d" % [flat[0], flat[1], level]
			if TrackCatalog.piece(id) != null and _side_at([id], v) < before - 0.02 and _put([id]):
				return [1, "lean %s" % flat[0]]
		return [0, ""]
	var cur: Array = _curve_parts(item)
	if cur.is_empty():
		return [0, ""]
	for tight: Array in [[1, "small", "tight"], [1, "medium", "small"], [2, "large", "medium"]]:
		if str(cur[0]) != str(tight[1]):
			continue
		var k: int = int(tight[0])
		var id: String = "curve_%s_%s" % [tight[2], cur[1]]
		var ids: Array = _times("straight", k) + [id] + _times("straight", k)
		if TrackCatalog.piece(id) == null or not _same_shift(ids, i, 1):
			continue
		# Felt only past TIGHT_FELT: a slow tight turn is not wild.
		if _side_at([id], _speed()) < TIGHT_FELT:
			continue
		if _put(ids):
			return [1, "%s turn made %s" % [cur[0], tight[2]]]
	return [0, ""]


## Wild, where the type has steep slopes: a plain descent of 25 m or more at
## item i (slope_0_m1, plain down slopes, slope_m1_0) made a steep drop of
## the same height, the straights it saves after it (else before it):
## [items it stands for, word], [0, ""] when none fits.
func _descent_change(i: int, last: int) -> Array:
	if str(follow[i]) != "slope_0_m1" or TrackBuilder.family_state(_park, _def, "steep_slope") != "ok":
		return [0, ""]
	var a: int = 0
	while i + 1 + a < last and str(follow[i + 1 + a]) == "slope_m1_m1":
		a += 1
	if i + 1 + a >= last or str(follow[i + 1 + a]) != "slope_m1_0" or a < 10:
		return [0, ""]
	var used: int = a + 2
	@warning_ignore("integer_division")
	var n2: int = (a - 10) / 4
	while n2 >= 0:
		var b: int = a - 10 - 4 * n2
		var steep: Array = ["slope_0_m1", "slope_m1_m2"] + _times("slope_m2_m2", n2) + ["slope_m2_m1"] + _times("slope_m1_m1", b) + ["slope_m1_0"]
		var fill: int = (a + 2) - _shift(steep).x
		# The straights it saves after the drop, else before it.
		for ids: Array in [steep + _times("straight", fill), _times("straight", fill) + steep]:
			if fill >= 0 and _same_shift(ids, i, used) and _put(ids):
				return [used, "drop %d m made steep" % -_shift(steep).w]
		n2 -= 1
	return [0, ""]


## Lays ids on a run of straights, room tiles long, as _put_trimmed does: where
## the train comes too fast to the first of them for the limits, trims go
## before them, as many as room leaves beside their own tiles. How many
## trims went in, -1 when it does not go in (and then nothing is laid).
func _put_trimmed_in(ids: Array, air: bool, room: int) -> int:
	var tiles: int = _shift(ids).x
	if tiles > room:
		return -1
	if _put(ids, air):
		return 0
	var first: String = str(ids[0]).get_slice(":", 0)
	if not _why.begins_with(first + " pushes"):
		return -1
	var u: float = _element_speed(TrackCatalog.piece(first))
	if u <= 0.0:
		return -1
	var v: float = _speed()
	var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
	var n: int = clampi(ceili((v * v - u * u - TrackRide.BRAKE_DECEL * _t.train_length()) / per), 1, ELEMENT_TRIMS)
	if n + tiles > room or not _put(_times("straight:brake:%d" % maxi(30, floori(u * 10.0)), n) + ids, air):
		return -1
	return n


## True when Simple's way from its item i to the one before its last goes
## on from the lead's end as Simple has it (_put_own), tried and taken off
## again: the train is not too slow for it and it pushes riders no harder
## than on Simple's way or than the style's limits let.
func _rest_goes_on(i: int) -> bool:
	var mark: int = lead.size()
	var ok: bool = true
	for j: int in range(i, follow.size() - 1):
		if not _put_own(str(follow[j]), j):
			ok = false
			break
	_pop(lead.size() - mark)
	return ok


## True for a straight of Simple's way that a change on a run may stand for:
## plain, or with a trim brake (its trims at the end of the run do what the
## brake did).
static func _run_item(item: String) -> bool:
	return item == "straight" or item.begins_with("straight:brake")


## Lays ids, then as many trims set to speed u as bring the train down to it
## by the guess, most at most, none where it comes no faster: how many trims
## went in, -1 when it does not all go in (and then none of it is laid).
func _put_trimmed_to(ids: Array, u: float, most: int) -> int:
	var mark: int = lead.size()
	if not _put(ids):
		return -1
	var v: float = _speed()
	if v <= u + 0.5:
		return 0
	var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
	var over: float = v * v - u * u - TrackRide.BRAKE_DECEL * _t.train_length()
	var n: int = maxi(1, ceili(over / per))
	if n <= most and _put(_times("straight:brake:%d" % maxi(30, floori(u * 10.0)), n)):
		return n
	_pop(lead.size() - mark)
	return -1


## A climb's mirror: the drop of the same height and tiles, flat to flat.
static func _mirror(climb: Array) -> Array:
	var out: Array = []
	for i: int in range(climb.size() - 1, -1, -1):
		var id: String = str(climb[i]).get_slice(":", 0)
		var long: bool = id.ends_with("_long")
		var parts: PackedStringArray = id.trim_suffix("_long").split("_")
		var a: int = _slope_of(parts[1])
		var b: int = _slope_of(parts[2])
		out.append("slope_%s_%s%s" % [TrackCatalog.slope_name(-b), TrackCatalog.slope_name(-a), "_long" if long else ""])
	return out


static func _slope_of(name: String) -> int:
	return -int(name.substr(1)) if name.begins_with("m") else int(name)


## What a run of route items does, from where it starts: x tiles forward,
## y tiles to the right, z quarter turns to the right, w meters up. A
## change keeps the way's tiles where its _shift is that of the items it
## stands for.
static func _shift(ids: Array) -> Vector4i:
	var at: Vector2i = Vector2i.ZERO
	var dir: int = 0
	var rise: int = 0
	for id: Variant in ids:
		var p: TrackPiece = TrackCatalog.piece(str(id).get_slice(":", 0))
		if p == null:
			return Vector4i(-999, -999, 0, 0)
		var f: Vector2i = p.next_tile
		match dir:
			0:
				at += f
			1:
				at += Vector2i(-f.y, f.x)
			2:
				at -= f
			3:
				at += Vector2i(f.y, -f.x)
		dir = (dir + p.turn) % 4
		rise += p.rise
	return Vector4i(at.x, at.y, dir, rise)


## True when ids keep the tiles of the n items of the way from item i, and
## end on the same slope and bank.
func _same_shift(ids: Array, i: int, n: int) -> bool:
	var a: TrackPiece = TrackCatalog.piece(str(ids[ids.size() - 1]).get_slice(":", 0)) if not ids.is_empty() else null
	var b: TrackPiece = TrackCatalog.piece(str(follow[i + n - 1]).get_slice(":", 0)) if n > 0 else null
	if a == null or b == null or a.slope_out != b.slope_out or a.bank_out != b.bank_out:
		return false
	return _shift(ids) == _shift(follow.slice(i, i + n))


## A curve item's [size, hand, leans, bank level], [] for any other item:
## the flat curves (curve_small_l) and the leaning ones
## (lean_curve_small_l_b1), not the banked ones.
static func _curve_parts(item: String) -> Array:
	var id: String = item.get_slice(":", 0)
	if item.contains(":"):
		return []
	var lean: bool = id.begins_with("lean_curve_")
	if not lean and not id.begins_with("curve_"):
		return []
	var parts: PackedStringArray = id.trim_prefix("lean_").split("_")
	if lean and parts.size() == 4 and parts[3].begins_with("b"):
		return [parts[1], parts[2], true, int(parts[3].substr(1))]
	if not lean and parts.size() == 3:
		return [parts[1], parts[2], false, 0]
	return []


# Pieces ---------------------------------------------------------------------

## Lays ids (route items) one after another, or none: every piece must fit,
## be allowed, keep the train going and push riders within the limits. air:
## somewhere it must lift riders below AIR_HIGH.
func _put(ids: Array, air: bool = false) -> bool:
	if lead.size() + ids.size() > _cap:
		_why = "too many pieces"
		return false
	var laid: int = 0
	var lowest: float = 1.0e9
	var ok: bool = true
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var p: TrackPiece = TrackCatalog.piece(parts[0])
		var mod: String = parts[1] if parts.size() > 1 else ""
		_fit_why = "not in the catalog"
		var seg: TrackSegment = _fits(p, mod) if p != null else null
		if seg == null:
			_why = "%s does not fit (%s)" % [parts[0], _fit_why]
			ok = false
			break
		var state: Vector4 = _states[_states.size() - 1]
		var trim: int = TrackBuilder.trim_of(str(item))
		var trim2: float = TrackBuilder._trim2(str(item))
		var after: Vector4 = TrackBuilder._after(_t, p, state, mod == "brake", mod == "lift", trim2)
		var carry2: float = TrackBuilder._carry_after(p, mod, _carries[_carries.size() - 1])
		after.x = maxf(after.x, minf(carry2, trim2) if mod == "brake" else carry2)
		if mod == "launch":
			after.x = maxf(after.x, _t.launch_speed * _t.launch_speed)
		if after.x < TrackBuilder.CLOSE_MIN_SPEED * TrackBuilder.CLOSE_MIN_SPEED and mod != "lift":
			_why = "too slow after %s" % parts[0]
			ok = false
			break
		var felt: Vector3 = _felt_of(p, state, after)
		# Upside down with nothing bending, riders hang at -1 g by the guess:
		# a roll's top. Averaged as the test averages, that is less.
		var low: float = minf(_lim.z, TrackRatings.G_DOWN_LIMIT - 0.01) if INVERTS.has(p.element) else _lim.z
		if felt.x > _lim.x or felt.y > _lim.y or felt.z < low:
			_why = "%s pushes %.2f, %.2f, %.2f g" % [parts[0], felt.x, felt.y, felt.z]
			ok = false
			break
		lowest = minf(lowest, felt.z)
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(mod)
		seg.brake_speed = trim if trim >= 0 else (TrackRide.DEFAULT_BRAKE if mod == "brake" else 0)
		_t.add_segment(seg, true, false)
		_tops.append(maxf(_top(), seg.top))
		_bottoms.append(minf(_bottom(), seg.bottom))
		_add_own(seg)
		_states.append(after)
		_carries.append(carry2)
		lead.append(str(item))
		felts.append(felt)
		speeds.append(sqrt(maxf(0.0, state.x)))
		length += p.length
		laid += 1
	if ok and air and lowest >= AIR_HIGH:
		_why = "no airtime"
		ok = false
	if not ok:
		_pop(laid)
	return ok


## Takes the last n pieces of the lead off again.
func _pop(n: int) -> void:
	for i: int in mini(n, lead.size()):
		var seg: TrackSegment = _t.remove_last(true, 0, false)
		_tops.resize(_tops.size() - 1)
		_bottoms.resize(_bottoms.size() - 1)
		if seg != null:
			_drop_own(seg)
			var q: TrackPiece = TrackCatalog.piece(seg.piece)
			if q != null:
				length -= q.length
		_states.pop_back()
		_carries.resize(_carries.size() - 1)
		lead.resize(lead.size() - 1)
		felts.resize(felts.size() - 1)
		speeds.resize(speeds.size() - 1)


## The segment piece p (with modifier mod) makes at the front end of the
## copy, when it may go there: the type and the park allow it, it fits as the
## closer's own pieces must (TrackCloser._fits: the map, the park's land, the
## ground, water, rides, scenery, the track itself, walls), stays above the
## ground and within the type's height, passes over no path, ride, stall,
## gate or other track at any height, and runs low over no tile to keep clear
## (the tiles next to paths and the rows beside the platform) nor over the
## walk to the paths. Else null.
func _fits(p: TrackPiece, mod: String) -> TrackSegment:
	fits += 1
	_fit_why = "the track's end"
	if not _t.fits(p, true):
		return null
	_fit_why = "not for this type"
	if not TrackBuilder.piece_allowed(_park, _def, p) or not TrackBuilder.climb_allowed(_def, p, true):
		return null
	if mod != "" and not TrackBuilder.modifier_fits(_def, p, true, mod):
		return null
	var seg: TrackSegment = _t.make_segment(p, true)
	_fit_why = "in the ground"
	if TrackCloser._under(seg.boxes) or TrackCloser.in_ground(_park.world, seg):
		return null
	_fit_why = "too high for the type"
	if maxf(_top(), seg.top) - minf(_bottom(), seg.bottom) > _max_height:
		return null
	_fit_why = "in the way"
	if not TrackCloser._fits(_park, _ride.id, _own, seg.boxes, _t.segments[_t.front_count].boxes):
		return null
	# Simple's own pieces keep to the rules its search kept to: the tiles a
	# lead keeps clear are for a lead's own pieces.
	if _own_item:
		_fit_why = ""
		return seg
	var w: World = _park.world
	for box: Array in seg.boxes:
		var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
		_fit_why = "over something"
		if _barred(tile):
			return null
		# Riders upside down stay out of the ground (TrackArea.clearance).
		_fit_why = "riders in the ground"
		if box.size() > 5 and int(box[5]) < w.tile_top(tile) and not w.underground:
			return null
		_fit_why = "kept clear for paths"
		if _kept(tile) and int(box[4]) < w.tile_top(tile) + TrackBuilder.CLOSE_NEAR_HEIGHT:
			return null
	_fit_why = "walls in the walkway"
	if TrackBuilder._walls(_park, _walk, seg.boxes):
		return null
	_fit_why = ""
	return seg


## True when something other than scenery or this ride's own track stands
## on the tile, at any height.
func _barred(tile: Vector2i) -> bool:
	var known: Variant = _barred_tiles.get(tile)
	if known != null:
		return bool(known)
	var out: bool = false
	for el: Dictionary in _park.world.elements_at(tile):
		var kind: int = int(el["kind"])
		if kind == World.EL_SCENERY or (kind == World.EL_TRACK and int(el["id"]) == _ride.id):
			continue
		out = true
		break
	_barred_tiles[tile] = out
	return out


## True for a tile to keep clear, as TrackBuilder._keep_clear marks them: a
## path on it or on a tile beside it, or two rows each side of the platform.
func _kept(tile: Vector2i) -> bool:
	var known: Variant = _kept_tiles.get(tile)
	if known != null:
		return bool(known)
	var out: bool = _station_rows.has(tile) or _path_on(tile)
	for k: int in 4:
		if out:
			break
		out = _path_on(tile + World.DIRS[k])
	_kept_tiles[tile] = out
	return out


func _path_on(tile: Vector2i) -> bool:
	return _park.world.in_map(tile) and not _park.world.paths.ids_at(tile).is_empty()


## The copy's highest and lowest rail as the lead leaves it.
func _top() -> float:
	return _tops[_tops.size() - 1]


func _bottom() -> float:
	return _bottoms[_bottoms.size() - 1]


func _add_own(seg: TrackSegment) -> void:
	TrackCloser.add_own(_own, seg)


## Takes a removed piece's boxes back out of _own: the last ones each tile
## got, since pieces come off in the order they went on.
func _drop_own(seg: TrackSegment) -> void:
	for i: int in range(seg.boxes.size() - 1, -1, -1):
		var box: Array = seg.boxes[i]
		var key: Vector2i = Vector2i(int(box[0]), int(box[1]))
		var list: PackedInt32Array = _own.get(key, PackedInt32Array())
		if list.size() >= 2:
			list.resize(list.size() - 2)
		if list.is_empty():
			_own.erase(key)
		else:
			_own[key] = list


# Helpers --------------------------------------------------------------------

## What a rider feels on piece p by the guess (as TrackPiece.forces gives
## it): on an element or the camelback, which climb and fall inside
## themselves, at each point at the speed the train has there by its height
## (v^2 less 2 g h, 5 % to spare on the speed); far past any limit where the
## train would come over a top slower than CREST_MIN. Else as
## TrackBuilder._felt.
func _felt_of(p: TrackPiece, state: Vector4, after: Vector4) -> Vector3:
	if p.element == "" and p.id != "camelback":
		return TrackBuilder._felt(p, state, after)
	var v2: float = maxf(0.0, state.x) * 1.1025
	var y0: float = p.pos[0].y if not p.pos.is_empty() else 0.0
	var side: float = 0.0
	var hi: float = -1.0e9
	var lo: float = 1.0e9
	for i: int in p.pos.size():
		var u2: float = v2 - 2.0 * TrackRide.GRAVITY * (p.pos[i].y - y0)
		if u2 < CREST_MIN * CREST_MIN:
			return Vector3(99.0, 99.0, -99.0)
		var q: Vector4 = p.rot[i]
		var b: Basis = Basis(Quaternion(q.x, q.y, q.z, q.w))
		var felt: Vector3 = p.curv[i] * u2 + Vector3(0.0, TrackRide.GRAVITY, 0.0)
		side = maxf(side, absf(felt.dot(b.x)) / TrackRide.GRAVITY)
		var up: float = felt.dot(b.y) / TrackRide.GRAVITY
		hi = maxf(hi, up)
		lo = minf(lo, up)
	return Vector3(side, hi, lo)


## The guessed speed at the front end of the copy, in m/s.
func _speed() -> float:
	return sqrt(maxf(0.0, _states[_states.size() - 1].x))


## The highest corner of the ground under the front end, or the end's own
## height off the map.
func _ground_at_end() -> int:
	var e: Dictionary = _t.end_state(true)
	var tile: Vector2i = e["tile"]
	return _park.world.tile_top(tile) if _park.world.in_map(tile) else int(e["z"])


## The hands to turn to, the one whose quarter turn ends nearer the station
## first; the lead's very first turn to the side the seed picked.
func _hands() -> Array[String]:
	var e: Dictionary = _t.end_state(true)
	var tile: Vector2i = e["tile"]
	var dir: int = int(e["dir"])
	var ahead: Vector2i = tile + World.DIRS[dir] * 2
	var left: Vector2i = ahead + World.DIRS[posmod(dir - 1, 4)] * 2
	var right: Vector2i = ahead + World.DIRS[posmod(dir + 1, 4)] * 2
	var l_first: bool = (left - _home).length_squared() <= (right - _home).length_squared()
	if _first_hand == 2:
		l_first = not l_first
		_first_hand = 0
	elif _first_hand != 0:
		l_first = _first_hand < 0
		_first_hand = 0
	var out: Array[String] = []
	out.assign(["l", "r"] if l_first else ["r", "l"])
	return out


## How hard a turn's curve pushes riders sideways at v, in g (for sorting;
## 99 for a piece the catalog lacks).
static func _side_at(ids: Array, v: float) -> float:
	@warning_ignore("integer_division")
	var p: TrackPiece = TrackCatalog.piece(str(ids[ids.size() / 2]))
	return p.forces(v).x if p != null else 99.0


## The fastest a train takes the curve of a turn pushing riders side g
## sideways at most, in m/s, at least 2; 0 when not even that.
func _calm_v(ids: Array, side: float) -> float:
	@warning_ignore("integer_division")
	var p: TrackPiece = TrackCatalog.piece(str(ids[ids.size() / 2]))
	if p == null:
		return 0.0
	var u: float = _speed()
	while u >= 2.0:
		if p.forces(u * 1.05).x <= side:
			return u
		u -= 0.5
	return 0.0


## A hill h meters up and down, flat to flat: odd heights on plain slopes (3
## up, 2 a tile, 2 to the top), long ones for 10 m or more where the type has
## them and long_ok. chain: the chain on its climb.
func _hill_ids(h: int, chain: bool, long_ok: bool = true) -> Array:
	var long: bool = long_ok and TrackBuilder.family_state(_park, _def, "long_slope") == "ok" and TrackBuilder.size_allowed(_def, "large") and h >= 10
	var sfx: String = "_long" if long else ""
	var ends: int = 10 if long else 5
	@warning_ignore("integer_division")
	var a: int = maxi(0, (h - ends) / 2)
	var up: Array = ["slope_0_1" + sfx] + _times("slope_1_1", a) + ["slope_1_0" + sfx]
	if chain:
		for i: int in up.size():
			up[i] = str(up[i]) + ":lift"
	return up + ["slope_0_m1" + sfx] + _times("slope_m1_m1", a) + ["slope_m1_0" + sfx]


## A banked middle with the bank changes before and after it.
static func _banked(hand: String, b: int, middle: Array) -> Array:
	if b == 0:
		return middle
	var into: Array = ["bank_0_%s1" % hand]
	var out_of: Array = ["bank_%s1_0" % hand]
	if b == 2:
		into.append("bank_%s1_%s2" % [hand, hand])
		out_of.push_front("bank_%s2_%s1" % [hand, hand])
	return into + middle + out_of


static func _times(id: String, n: int) -> Array:
	var out: Array = []
	for i: int in maxi(0, n):
		out.append(id)
	return out
