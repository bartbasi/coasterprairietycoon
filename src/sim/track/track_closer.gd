# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackCloser
extends RefCounted
## Close circuit a slice at a time (UX 4.16, DESIGN 10.8). The closing search
## as an object: step() runs it for so many nodes and says when it is done,
## so the track tool can give it a share of each frame and never stall. The
## same track gives the same route however the work is sliced, since every
## budget counts nodes, never time. Pure: it reads the park and changes
## nothing.
##
## When no piece fits at the open end, or none can end at the station, it
## says so at once (why) and looks no further. When the train stops on a
## climb with no chain before it gets to the open end, it judges every way
## as if that climb had the chain (lifted): the ride it will be once the
## player or the engineer puts the chain on. Only when no chain gets the
## train there does it say "stall" at once.
## Else it takes the first way home that rides well, in this order:
## 1. the shortest way, when a first short look finds it and it is gentle;
## 2. a gentle way: curves leaning (inside their own tiles) or banked where
##    the train is fast, and brakes in line with the station where it would
##    come in too fast. There is room for 30 pieces, so a wide turn of large
##    banked curves, or a way on past the station, fits. A flat curve that
##    pushes riders harder than the rest of the ride costs more here
##    (LEAN_STEP), so a leaned or wider one wins;
## 3. the same with trim brakes before the curves, where the slowed train
##    still gets home. In 2 and 3 a flat curve thrown the other way right
##    after one, at speed, costs more too (ZIGZAG_COST);
## 4. the way found on the way that riders like best (_better) of those that
##    ride without a warning;
## 5. last, the best way it found, or the shortest way with brakes at its
##    end, with the chain on a climb the train stops on. The track tool warns
##    about that one;
## 6. when none of those searches found any way at all, a plain search that
##    leans on its guide (FAR_WEIGHT) in the plain searches' window: it finds
##    a way in far fewer nodes, though not the shortest, as long as its guide
##    says the way home is (FAR_SLACK, FAR_MAX_PIECES), and it is offered as
##    in 5.
## "Rides well" is judged by the walk of the train over the whole track with
## the way home on it (TrackRide.walk_from): what a rider feels on each piece
## at the speed the train has there, that it gets over each piece, and that
## it comes into the station slowly enough to stop. A gentle way is taken at
## once in 1 to 3 only when riders would hardly feel it past the rest of the
## ride (guests, GUESTS_OK), the train has speed to spare on it
## (SPARE_SPEED) and it has no chain; else the searches look on, and the
## best way is taken: one with no chain where one gets the train home, never
## one riders like clearly less than another, then one with speed to spare
## (_better).
## The plain searches look as far around both ends as the closing search
## always did (TrackBuilder.CLOSE_MARGIN), so a way it found before is still
## found. The gentle ones look further (MARGIN), for wide turns.

enum Phase {ENDS, SETUP, QUICK, WIDE_SETUP, GENTLE, TRIMS, PLAIN, PLAIN_ALL, FAR, OFFERS, TAIL_SETUP, TAIL, DONE}

## Nodes in a step() when the caller names no number: about a millisecond on
## the dev PC. The track tool runs steps until its share of the frame is used.
const STEP: int = 10
## A walk of the train (judge), and making a search, count as this many
## nodes. Each is more than a step, so a step does at most one of them.
const JUDGE_COST: int = 20
## A judge walks the train over the whole track (judge_on), this many steps
## of TrackRide.GUESS_STEP in one step of the closer, so a long track takes
## several: no step takes long.
const WALK_SLICE: int = 400
## What the closer does with a judged way: one a search found (_found_judged),
## or an offer (_offer_judged).
const JUDGE_FOUND: int = 0
const JUDGE_OFFER: int = 1
const SEARCH_COST: int = 20
## Ways judged at most in each gentle search before it gives up.
const MAX_JUDGED: int = 10
## The first look for the shortest way, in nodes.
const QUICK_BUDGET: int = 1000
## The gentle searches: pieces at most, and nodes. The plain searches keep
## their own budgets (TrackBuilder.CLOSE_FIRST_BUDGET and CLOSE_BUDGET), so a
## closing looks at about CLOSE_BUDGET + 11500 nodes at most (CLOSE_TAIL_RESERVE
## more for a run of brakes after them all, CLOSE_HIGH_EXTRA more from a high
## end, FAR_BUDGET more when none of them found a way, FAR_HIGH_EXTRA more
## again from a high end). On the dev PC the longest search on the bench
## (tests/track/close_bench.gd) takes under a second of steps, spread over
## the frames; one that runs every budget out takes about 2 to 4 seconds.
## The trim brake search has the most nodes: it finds most of the gentle
## ways.
const WAY_PIECES: int = 30
const GENTLE_BUDGET: int = 1500
const TRIMS_BUDGET: int = 10000
## A climb on the chain costs this many pieces more. The way home takes the
## chain only where the train could not make the climb by itself, never to
## slow it for the turns after: a search offers a climb on the chain only
## where the train would not get over it without, and riders' choice
## (_better) takes a way with no chain over one with it.
const LIFT_COST: int = 1
## Room around both ends for the gentle searches, in tiles.
const MARGIN: int = 18
## The last look, when no search found any way (6 in the list above): nodes,
## and how many times over it counts its guide. The plain searches count it
## once and so find the shortest way, but a way home that must come down far
## or go round the station can take them 10000 to 50000 nodes. Counted twice,
## the guide finds a way in far fewer: in the play-through of every coaster
## type (tests/track/close_play.gd), in 377 to 11752 nodes in each of the 14
## cases where all the other searches had run out, and in 14185 in a later
## one (a backwards coaster end 3 m up, heading away). A closing with no way
## at all looks at this many nodes more, 0.05 to 0.1 s of steps on the dev PC
## for each 1000, spread over the frames. The plain search alone
## (gentle_first false) has no last look unless asked (last_look): tests
## call it for a quick answer, while the track tool runs it over the frames
## after a "stall" no chain mends, with the last look. In the beginner set
## (tests/track/beginner_eval.gd) that closed 24 of the 26 such ends no
## other search found a way from.
const FAR_BUDGET: int = 16000
const FAR_WEIGHT: int = 2
## More for the last look from an end TrackBuilder.CLOSE_HIGH or more above
## the station, as the plain searches get CLOSE_HIGH_EXTRA: from high up the
## way must come down too, and the guide, flat, sees little of that. In the
## play-through one end 21 m up needed 17533 nodes (tests/track/
## test_track_closer.gd, the wooden coaster case).
const FAR_HIGH_EXTRA: int = 8000
## The last look may follow a way as long as the guide says the way home is,
## and FAR_SLACK pieces more, up to FAR_MAX_PIECES (Search.stretch). The
## other searches stop at TrackBuilder.CLOSE_MAX_PIECES or WAY_PIECES: on
## the largest map (tests/track/close_far_bench.gd) none of them found a way
## from an end about 85 tiles or more from the station. FAR_MAX_PIECES stays
## under TrackArea.MAX_BATCH, the most pieces one closing builds.
const FAR_SLACK: int = 8
const FAR_MAX_PIECES: int = 60
## Brake straights in line with the station at most at the end of a way.
const TAIL_MAX: int = 6
## Gentle (no strong push anywhere) and rideable (no warning in the strip or
## the ratings): most sideways g, most vertical g, least vertical g.
const GENTLE: Vector3 = Vector3(1.2, 3.5, 0.0)
const RIDE: Vector3 = Vector3(1.4, 4.5, -1.0)
## A judged way past this badness stalls or comes in too fast (see judge).
const BAD_FAIL: float = 1.0e5
## Climbs at most that the search takes the chain on before the open end
## (lifted_copy).
const STALL_CLIMBS: int = 4
## What riders say of a way home (judge's "guests"): how far its strongest
## forces go past the strongest on the track already built (the part), in
## the steps the ratings add to intensity and nausea for each g (TrackRatings:
## sideways 1.5 and 1.5, up past 1 g 1.0 and 0.5, down past 0 g 1.0 and 1.0).
## 0 when the way feels like nothing the rest of the ride does not. A gentle
## way is taken at once only when it adds at most GUESTS_OK (about 0.1 g more
## sideways); else the searches look on and the way riders like best wins.
const GUESTS_LAT: float = 3.0
const GUESTS_UP: float = 1.5
const GUESTS_DOWN: float = 2.0
const GUESTS_OK: float = 0.3
## Two ways count as alike for riders within GUESTS_SAME (as about 0.1 g
## sideways), and as rough within BAD_SAME (0.1 g of the 1.4 g warning):
## then the less rough one wins, then the one with less on the chain, then
## the shorter (_better). Finer than that riders do not tell two ways apart,
## and a way home should not grow a chain climb or ten more pieces for it.
const GUESTS_SAME: float = 0.3
const BAD_SAME: float = 0.07
## In the strict gentle search, sideways force past the part's own (and
## past LEAN_FREE g in any case) costs a piece more for each LEAN_STEP g: a
## leaned curve or a wider one wins where a flat curve would push riders
## harder than the rest of the ride does. Not in the trim brake search after
## it: there the cost made the search run out of nodes before it found the
## way home it finds without (in the beginner set, tests/track/
## beginner_eval.gd), and the riders' count still picks between its ways.
const LEAN_FREE: float = 0.6
const LEAN_STEP: float = 0.3
## A flat curve right after a flat curve the other way costs ZIGZAG_COST more
## where it pushes ZIGZAG_G or more sideways: riders thrown from one side to
## the other at once.
const ZIGZAG_G: float = 0.5
const ZIGZAG_COST: int = 2
## A drawn search (drawn, Search.drawn) counts a piece as its length in
## tiles, not as one piece, a curve DRAWN_TURN more, a curve that turns the
## other way from the curve before it DRAWN_FLIP more again, and a piece that
## climbs DRAWN_CLIMB more. So the way home has long straights and few turns,
## all one way where it can, and no hill it does not need, as a person would
## draw it, even when that takes a few more pieces. (Counted as pieces, a
## hill of four covers ten tiles and a large curve nine: a search that counts
## pieces covers distance with hills and curves.) It aims by a guide of what
## the rest of the way costs it (Shared.draw_guide), counted DRAWN_WEIGHT
## times over in a plain search. On the first 40 of the beginner set
## (tests/track/beginner_eval.gd, FINISH=0 against FINISH=1) the ways home
## had 152 curves in place of 336, 26 turns the other way in place of 168, 8
## ways with a zigzag (a curve the other way right after a curve) in place
## of 34, and as many climbing pieces (22), for 993 pieces in place of 586;
## all 40 closed and passed, in a median 485 ms in place of 510. Aimed by
## the guide of pieces, these costs made the searches run out of nodes first.
const DRAWN_TURN: int = 2
const DRAWN_FLIP: int = 5
const DRAWN_CLIMB: int = 3
const DRAWN_WEIGHT: int = 1
## A plain way home stays above the ground and comes down to the station's
## level once, then stays level, wherever such a way exists (Bart's
## pictures, 2026-12-28: a way that dipped into a tunnel on flat land). In
## every search, where the park allows underground building, a piece that
## goes into the ground (its rail under the highest corner of a tile, as
## Underground.box_state counts it) after one that does not, a tunnel's
## mouth, costs UNDER_COST more, each piece after it in the ground
## UNDER_ON_COST more (so a long tunnel stays within the search's costs,
## Search.COSTS: a cost of 40 a piece made one way of the 220 a winding
## tunnel of 38 pieces), and in a drawn search a piece that climbs from
## below the station's level costs DRAWN_DIP more when the open end is at or
## above that level. Among the ways found, one with fewer pieces in the
## ground wins first (_better), and none in the ground is taken at once.
const UNDER_COST: int = 30
const UNDER_ON_COST: int = 2
const DRAWN_DIP: int = 6
## A drawn way may have this many pieces, where a plain search stops at
## TrackBuilder.CLOSE_MAX_PIECES and a gentle one at WAY_PIECES: held to those,
## a long way home had to cover its distance with hills. Its first look
## (QUICK) has DRAWN_QUICK_BUDGET nodes.
const DRAWN_PIECES: int = 40
const DRAWN_QUICK_BUDGET: int = 3000
## A drawn way home must also be calm: it may push riders, in g, sideways,
## into the seat and the least vertical, CALM_ROOM past the higher of the
## strongest the track already built pushes them (the part, up to the
## warning limits RIDE) and CALM_FREE, which any way home may, since every
## one turns and most come down (_calm_lim). Where the train would take a
## piece of a drawn way faster than that, the straights right before it get
## trim brakes (_trim_way). A drawn way that is not calm even so leaves the
## choice to the gentle searches, whose ways weigh the forces as they go.
const CALM_FREE: Vector3 = Vector3(0.6, 1.8, 0.2)
const CALM_ROOM: float = 0.05
## Trim brakes are set no slower than this, in tenths of m/s, and _trim_way
## puts on at most TRIM_PASSES of them.
const TRIM_SLOWEST: int = 30
const TRIM_PASSES: int = 16
## A way riders like clearly less than another (judge's "guests", as about
## 0.33 g more sideways) never wins over it for speed to spare or for fewer
## pieces on the chain (_better), only by getting home with no chain where
## the other has one: so the way home never makes the ride suit clearly
## fewer guests than the plain way would, unless the plain way takes a chain
## another way does without.
const GUESTS_CLEAR: float = 1.0
## A way home on which the train keeps at least this speed wherever it
## coasts (judge's "slowest": nothing holds its speed up and no brake sets
## it; a way it never coasts on has it) has speed to spare: the trims the
## engineer may set before it later, and a real train a little slower than
## the walk, still get it home. Between ways riders like about as much, one
## with it wins (_better), and a gentle way is taken at once only with it.
const SPARE_SPEED: float = 2.5

var finished: bool = false
## The way found: piece ids from the front end, ":brake" or ":lift" after an
## id with that modifier. Empty when there is none.
var route: PackedStringArray = PackedStringArray()
## What the walk of the train said about the route: {} when not judged.
var judged: Dictionary = {}
## Nodes looked at in all.
var nodes: int = 0
## Which choice the route is (see the list above): "shortest", "gentle",
## "trims", "rideable", "rough", or "none".
var how: String = "none"
## What each search did, for the bench and tests: "phase nodes result".
var trace: PackedStringArray = PackedStringArray()
## Why there is no way home. Before any search (see walled): "shuttle" for
## a shuttle, which never closes, "vertical" and "high" for an end no way
## home starts from, "low" for an end too low to go on or level out above
## the bottom of the map, "front" when no piece fits at the open end,
## "station" when none can end at the station, "stall" when a train stops
## before it reaches the open end and the chain on the climbs where it stops
## would not carry it there (see lifted). After the searches: "dead_end" when
## every search emptied its list without running out of nodes and without
## dropping a place for the piece limit, so the end is boxed in (by its own
## track, the ground, or what stands around it), not too far from the
## station; "far" when a search ran out of nodes or dropped places for the
## piece limit, so the way home is longer or winds more than the searches
## can follow from here; "land" when no search ran out and no flat way over
## the park's land joins the open end to the station, near both ends (see
## _setup_done): the land's edge cuts the end off. Empty otherwise.
var why: String = ""
## The built pieces the search took the chain on, in ride order: where a
## train would stop before it reaches the open end, on a climb with no chain
## (TrackArea.stall_repair's choice, on a copy), so the way home is judged
## for the ride it will be once that climb is a lift. The route leaves them
## as they are: the chain is the player's to put on, or the engineer's, and
## the track tool says so. Empty when the train gets to the open end.
var lifted: PackedInt32Array = PackedInt32Array()

var _park: Park
var _ride: Ride
var _t: TrackRide
var _gentle_first: bool = true
var _last_look: bool = false
var _phase: int = Phase.ENDS
var _shared: Shared = null
## The wider window of the gentle searches, made after the first look.
var _wide: Shared = null
## False when even a flat way cannot reach the station in the plain window.
var _plain_reach: bool = true
var _search: Search = null
## The first plain search, kept while it may go on later (Phase.PLAIN).
var _plain_search: Search = null
var _plain_spent: int = 0
var _phase_nodes: int = 0
var _first: int = 0
var _all: int = 0
var _far: int = FAR_BUDGET
var _plain: PackedStringArray = PackedStringArray()
## The ways a gentle search judged, and its nodes when it found the first
## (for the trace).
var _judged_here: int = 0
var _first_judged: int = -1
var _ride_ok: PackedStringArray = PackedStringArray()
var _ride_ok_judged: Dictionary = {}
var _rough: PackedStringArray = PackedStringArray()
var _rough_judged: Dictionary = {}
## In a drawn closing: the best way judged that rides and is calm (_calm_ok).
var _calm_way: PackedStringArray = PackedStringArray()
var _calm_judged: Dictionary = {}
## True when the search has found a way that is judged at the start of the
## next step.
var _judge_due: bool = false
## The judge going on, a slice a step (_judge_later), else null; and the
## walk over the track already built while it goes on (_part).
var _job: Judging = null
var _part_walk: TrackRide.WalkState = null
var _braked: PackedStringArray = PackedStringArray()
var _tail: int = 0
## The search for _phase is still to be made (see _make_search).
var _needs_search: bool = false
## How the searches ended, for "dead_end": searches that emptied their
## list, ran out of nodes, or dropped places for the piece limit, and
## whether a window had no flat way from the open end at all.
var _emptied: int = 0
var _out: int = 0
var _far_cut: int = 0
var _unreachable: bool = false
## The last choices still to judge, one per turn, and what comes after them:
## Phase.TAIL_SETUP to look for a run of brakes in line with the station,
## else Phase.DONE to take the least rough way.
var _offers: Array[PackedStringArray] = []
## The rough choices being worked out a part a step (_rough_on): which part
## comes next, 0 for none, and the ways so far.
var _rough_at: int = 0
var _rough_ways: Array[PackedStringArray] = []
## Segments the judge made, to use again (see judge).
var _made: Dictionary = {}
## The walk of the train over the track already built (TrackRide.walk_from
## from the station): its strongest forces, which a way home is weighed
## against (judge's "guests").
var _part: Dictionary = {}
var _then: int = Phase.DONE
## The walk of the built track (_part) is still to be made, in the step
## after the ends were looked at.
var _part_due: bool = false
## Set before the first step: the track whose walk (_part) a way home is
## weighed against, in place of the track closed. A Gentle finish
## (TrackFinisher) closes from the end of its lead, yet weighs the way home
## against the player's own part alone. Null: the track closed.
var part_track: TrackRide = null
## Set before the first step: every search draws its way (DRAWN_TURN), and a
## drawn way that rides is taken before the gentle searches look for one
## riders like more (TrackFinisher, the Simple finish).
var drawn: bool = false
## Set before the first step, for a way home after a Wild lead
## (TrackFinisher): the first short look gets quick_most nodes when 0 or
## more (else its own budget), and with skip_gentle the wide searches start
## with the one with trim brakes (no gentle search first).
var quick_most: int = -1
var skip_gentle: bool = false
## Set before the first step: a quick look (TrackFinisher, after a closing
## found no way at all). Where the first search (QUICK) finds no way, or the
## window does not reach the station, the closing ends there with none, and
## the wider searches are not made. Where it finds one, the closing goes on
## as any other.
var peek: bool = false
## Set before the first step: the closing goes from its window straight to
## the last look (FAR), for a way home from beside an end whose own closing
## found none before it (TrackFinisher, a brake run). The searches before it
## change nothing the last look finds, so it finds what it would after them.
var far_first: bool = false
## Once finished: the way it took was first found by the last look (FAR),
## every search before it having found none.
var by_far: bool = false
## Once finished: the walk from beside the platform to the paths its window
## worked out (TrackBuilder._walkway), when it made one (walk_made).
var walk_tiles: Dictionary = {}
var walk_made: bool = false
## The gentle searches were made (_start_wide).
var _wide_tried: bool = false


## gentle_first false: the shortest way only, as found (tests and tools that
## build their own way home on it). last_look: that plain search too ends
## with the last look (Phase.FAR) when it found no way, as the track tool
## runs it after a "stall" no chain mends. track: a planning copy of the
## ride's track to close in place of the track itself (TrackFinisher: the
## track with its last pieces taken off), or null. Cheap: the work starts in
## step().
func _init(park: Park, ride_id: int, gentle_first: bool = true, last_look: bool = false, track: TrackRide = null) -> void:
	_park = park
	_ride = park.rides.ride(ride_id) if park != null else null
	if _ride != null and track != null:
		_ride = stand_in(_ride, track)
	_gentle_first = gentle_first
	_last_look = last_look
	if _ride == null or _ride.track == null or _ride.track.line or _ride.track.is_circuit_complete() or _ride.track.segments.size() < 1:
		finished = true
		return
	# A shuttle never closes (TrackBuilder.close_circuit): its two ends climb
	# away from the station and it is finished with TrackArea.track_finish.
	if _ride.track.shuttle():
		why = "shuttle"
		trace.append("a shuttle does not close")
		finished = true
		return
	_t = _ride.track
	var goal: TrackSegment = _t.segments[_t.front_count + 1] if _t.back_count > 0 else _t.segments[0]
	var extra: int = TrackBuilder.CLOSE_HIGH_EXTRA if int(_t.end_state(true)["z"]) - goal.z_in >= TrackBuilder.CLOSE_HIGH else 0
	_first = TrackBuilder.CLOSE_FIRST_BUDGET + extra
	_all = TrackBuilder.CLOSE_BUDGET + extra
	_far = FAR_BUDGET + (FAR_HIGH_EXTRA if extra > 0 else 0)
	_shared = Shared.new(park, _ride, 0, TrackBuilder.CLOSE_MARGIN, {})


## Before the first step: the walk to the paths (walk_tiles) that another
## closing of the same ride made, so this one does not make it again. The
## walk reads the station and the world alone (Walk), and neither changes
## while a finish looks for its way (TrackFinisher).
func use_walk(walk: Dictionary) -> void:
	if _shared != null:
		_shared.use_walk(walk)


## A ride like r, with the track t in place of its own: what the searches
## read of a ride is its id (the world's things that are its own), its type
## and its track. Pure: r is left as it is.
static func stand_in(r: Ride, t: TrackRide) -> Ride:
	var out: Ride = Ride.new()
	out.id = r.id
	out.def = r.def
	out.state = r.state
	out.track = t
	return out


## Runs the search for about budget nodes. True when it is done; route then
## holds the way home, or nothing.
func step(budget: int = STEP) -> bool:
	var left: int = budget
	while not finished and left > 0:
		# A judge going on: its next slice, then what follows the verdict.
		if _job != null:
			left -= JUDGE_COST
			if judge_on(_job, WALK_SLICE):
				var job: Judging = _job
				_job = null
				if job.then == JUDGE_OFFER:
					_offer_judged(job.way, job.out)
				else:
					_found_judged(job.way, job.out)
			continue
		# The rough choices, a guess along the way a step.
		if _rough_at > 0:
			left -= JUDGE_COST
			_rough_on()
			continue
		if _phase == Phase.ENDS:
			left -= SEARCH_COST
			_shared.drawn = drawn
			why = walled(_park, _ride, _gentle_first)
			if why == "stall":
				# The way home is judged as if the climbs the train stops on had
				# the chain: the ride it will be once they do.
				var chained: PackedInt32Array = PackedInt32Array()
				var copy: TrackRide = lifted_copy(_park, _ride, chained)
				if copy != null:
					_t = copy
					lifted = chained
					why = ""
					trace.append("the chain taken on pieces %s" % ",".join(Array(chained).map(func(k: int) -> String: return str(k + 1))))
			if why != "":
				trace.append("walled at the %s" % why)
				_finish(PackedStringArray(), {}, "none")
			else:
				# The walk over the track already built comes in a step of its
				# own, next.
				_part_due = true
				_phase = Phase.SETUP
			continue
		if _part_due:
			# The walk over the track already built, a slice a step.
			left -= JUDGE_COST
			var walked: TrackRide = part_track if part_track != null else _t
			if _part_walk == null:
				_part_walk = walked.walk_begin(0)
			if walked.walk_on(_part_walk, WALK_SLICE):
				_part = _part_walk.out
				_part_walk = null
				_part_due = false
			continue
		if _phase == Phase.SETUP or _phase == Phase.WIDE_SETUP or _phase == Phase.TAIL_SETUP:
			var making: Shared = _wide if _phase == Phase.WIDE_SETUP else _shared
			left -= making.build(left)
			if making.done:
				_setup_done()
			continue
		if _phase == Phase.OFFERS:
			left -= JUDGE_COST
			_offer_next()
			continue
		if _search == null:
			if _needs_search:
				_needs_search = false
				left -= SEARCH_COST
				_make_search()
			else:
				_next_phase()
			continue
		# A way found is judged in a step of its own: the judge walks the whole
		# track, which on a long one takes as long as a step may.
		if _judge_due:
			_judge_due = false
			left -= JUDGE_COST
			_found(_search.found)
			continue
		var used: int = _search.run(left)
		left -= used
		nodes += used
		_phase_nodes += used
		if _phase == Phase.QUICK or _phase == Phase.PLAIN or _phase == Phase.PLAIN_ALL:
			_plain_spent += used
		if _search.status == Search.RUNNING:
			continue
		if _search.status == Search.FOUND:
			_judge_due = true
			left = 0
		else:
			_ran_out()
	return finished


## Runs the whole search at once.
func run_all() -> PackedStringArray:
	while not step(1000000):
		pass
	return route


## Ends the search now with the best way judged so far, as when every search
## is spent: a drawn one that rides calmly, else the best one that rides
## without a warning, else the best of all where the train gets home on it
## (bad under BAD_FAIL), else none. A judge or a rough choice under way is
## dropped.
func stop_now() -> void:
	if finished:
		return
	_job = null
	_rough_at = 0
	trace.append("stopped")
	if drawn and not _calm_way.is_empty():
		_finish(_calm_way, _calm_judged, "calm")
	elif not _ride_ok.is_empty():
		_finish(_ride_ok, _ride_ok_judged, "rideable")
	elif not _rough.is_empty() and float(_rough_judged.get("bad", BAD_FAIL)) < BAD_FAIL:
		_finish(_rough, _rough_judged, "rideable" if _rides(_rough_judged) else "rough")
	else:
		_finish(PackedStringArray(), {}, "none")


func _setup_done() -> void:
	var start: Dictionary = _t.end_state(true)
	match _phase:
		Phase.TAIL_SETUP:
			_begin(Phase.TAIL)
		Phase.WIDE_SETUP:
			if _wide.reaches(start["tile"], int(start["dir"])):
				_begin(Phase.TRIMS if skip_gentle else Phase.GENTLE)
			else:
				trace.append("wide unreachable")
				_unreachable = true
				_after_gentle()
		_:
			if _shared.reaches(start["tile"], int(start["dir"])) and far_first:
				# As after every search before it, the gentle ones too, has found
				# none (_finish_rough).
				_wide_tried = true
				_begin(Phase.FAR)
			elif _shared.reaches(start["tile"], int(start["dir"])):
				_begin(Phase.QUICK)
			elif _gentle_first and not peek:
				# No flat way to the station near both ends: perhaps further out.
				trace.append("setup unreachable")
				_unreachable = true
				_plain_reach = false
				_start_wide()
			else:
				_unreachable = true
				_finish(PackedStringArray(), {}, "none")


## Makes the wider window of the gentle searches, a slice at a time. It takes
## the walk and the track's boxes from the first one.
func _start_wide() -> void:
	_wide_tried = true
	_phase = Phase.WIDE_SETUP
	_search = null
	_needs_search = false
	_wide = Shared.new(_park, _ride, 0, MARGIN, _shared.seen)
	_wide.drawn = drawn
	_wide.reuse(_shared)


## Starts a phase: its search is made in the next turn.
func _begin(phase: int) -> void:
	_phase = phase
	_phase_nodes = 0
	_judged_here = 0
	_first_judged = -1
	_search = null
	_needs_search = true


func _make_search() -> void:
	# A drawn way is made of more, shorter pieces (DRAWN_PIECES).
	var most: int = DRAWN_PIECES if drawn else TrackBuilder.CLOSE_MAX_PIECES
	var way_most: int = DRAWN_PIECES if drawn else WAY_PIECES
	match _phase:
		Phase.QUICK:
			var quick: int = quick_most if quick_most >= 0 else (DRAWN_QUICK_BUDGET if drawn else QUICK_BUDGET)
			_search = Search.new(_park, _ride, _shared, false, false, false, false, 0, most, false, quick if _gentle_first else _first, _t)
			_plain_search = _search
		Phase.GENTLE:
			_search = Search.new(_park, _ride, _wide, true, true, false, true, 0, way_most, false, GENTLE_BUDGET, _t)
			_search.free_lat = maxf(minf(float(_part.get("g_lat", 0.0)), RIDE.x), LEAN_FREE)
		Phase.TRIMS:
			# Not strict: a hard push costs more but may be taken, so a way
			# that gets home turns up even where no gentle one does.
			_search = Search.new(_park, _ride, _wide, true, false, true, true, 0, way_most, false, TRIMS_BUDGET, _t)
		Phase.PLAIN:
			_search = _plain_search
			_search.more(_first - _search.popped)
		Phase.PLAIN_ALL:
			# The first search keeps one way into each place at each cost, and
			# learns only later whether that way hits something. Then a clear
			# route of the same cost is lost. This time every way of the same
			# cost is kept.
			_search = Search.new(_park, _ride, _shared, false, false, false, false, 0, most, true, maxi(0, _all - _plain_spent), _t)
		Phase.FAR:
			_search = Search.new(_park, _ride, _shared, false, false, false, false, 0, most, false, _far, _t)
			_search.guide_weight = FAR_WEIGHT
			_search.stretch(FAR_MAX_PIECES)
		Phase.TAIL:
			_search = Search.new(_park, _ride, _shared, false, false, false, false, _tail, most, false, TrackBuilder.CLOSE_TAIL_RESERVE, _t)
	if _search != null and drawn:
		_search.drawn = true
		if not _search._gentle and _search.guide_weight == 0:
			_search.guide_weight = DRAWN_WEIGHT


func _note(result: String) -> void:
	trace.append("%s %d %s" % [Phase.keys()[_phase].to_lower(), _phase_nodes, result])


## A search found a way.
func _found(way: PackedStringArray) -> void:
	match _phase:
		Phase.QUICK, Phase.PLAIN, Phase.PLAIN_ALL, Phase.FAR:
			_note("found %d" % way.size())
			if _phase == Phase.FAR:
				by_far = true
			_plain = way
			_search = null
			_plain_search = null
			if not _gentle_first:
				_finish(way, {}, "shortest")
				return
			_judge_later(way, JUDGE_FOUND)
		Phase.TAIL:
			_note("found %d" % way.size())
			var tailed: PackedStringArray = way.duplicate()
			for i: int in _tail:
				tailed.append("straight:brake")
			var tails: Array[PackedStringArray] = [tailed]
			if drawn:
				var trimmed: PackedStringArray = _trim_way(tailed, _calm_lim())
				if trimmed != tailed:
					tails.append(trimmed)
			_offer_then(tails, Phase.DONE)
		_:
			_judge_later(way, JUDGE_FOUND)


## Starts judging a way a slice a step (judge_begin, then judge_on in the
## steps after); then says what comes after the verdict.
func _judge_later(way: PackedStringArray, then: int) -> void:
	_job = judge_begin(_t, way, _made, _part, _ground())
	_job.then = then


## What the closer does with a way a search found, once judged (j).
func _found_judged(way: PackedStringArray, j: Dictionary) -> void:
	match _phase:
		Phase.QUICK, Phase.PLAIN, Phase.PLAIN_ALL, Phase.FAR:
			# A way is taken at once only above the ground; a drawn one when it
			# rides calmly. Else it gets brakes or the chain where it needs them
			# first (_rough_choices), or the gentle searches look on.
			if _phase == Phase.QUICK and int(j["under"]) == 0 and ((_rides(j) and _calm_ok(j, _calm_lim())) if drawn else (_gentle(j) and _liked(j) and _spare(j))):
				_finish(way, j, "shortest")
				return
			_keep(way, j)
			if _phase == Phase.QUICK and not drawn:
				_start_wide()
			else:
				_rough_choices()
		_:
			var j2: Dictionary = j
			# A way with the chain is never taken at once: a way with none may
			# still get the train home (_better). Nor is one in the ground.
			if _gentle(j2) and _liked(j2) and _spare(j2) and _lifts(way) == 0 and int(j2["under"]) == 0:
				_note("gentle %d" % way.size())
				_finish(way, j2, "gentle" if _phase == Phase.GENTLE else "trims")
				return
			_keep(way, j2)
			if _judged_here == 0:
				_first_judged = _phase_nodes
			_judged_here += 1
			if _judged_here >= MAX_JUDGED:
				_note("judged %d from %d" % [_judged_here, _first_judged])
				_search = null


## A search used its budget or emptied its list.
func _ran_out() -> void:
	_note(("out" if _search.exhausted else "empty") + (", %d judged from %d" % [_judged_here, _first_judged] if _judged_here > 0 else ""))
	if _search.exhausted:
		_out += 1
	else:
		_emptied += 1
	_far_cut += _search.far_cut
	match _phase:
		Phase.QUICK:
			if peek:
				# A quick look: no way from here.
				_search = null
				_plain_search = null
				_finish(PackedStringArray(), {}, "none")
				return
			if not _search.exhausted:
				# Its list emptied: only the second plain search may find more.
				_plain_search = null
			_search = null
			if _gentle_first:
				_start_wide()
			else:
				_begin(Phase.PLAIN_ALL)
		Phase.PLAIN:
			_search = null
			_plain_search = null
			_begin(Phase.PLAIN_ALL)
		Phase.PLAIN_ALL:
			_search = null
			# Nothing found at all: the last look (FAR). Not for the plain
			# search alone (gentle_first false), which callers run at once,
			# unless it is asked for (last_look).
			if _rough.is_empty() and (_gentle_first or _last_look):
				_begin(Phase.FAR)
			else:
				_finish_rough()
		Phase.FAR:
			_search = null
			_finish_rough()
		Phase.TAIL:
			_offer_then([_braked], Phase.DONE)
		_:
			_search = null


## The next search after a gentle one, or the last choices.
func _next_phase() -> void:
	match _phase:
		Phase.GENTLE:
			_begin(Phase.TRIMS)
		Phase.TRIMS:
			_after_gentle()
		_:
			_finish_rough()


## No gentle way: one that rides without a warning, else the least rough of
## the ways found and the shortest way with brakes or the chain
## (_rough_choices), looking on for the shortest way where it is not known.
func _after_gentle() -> void:
	_wide = null
	if drawn and not _calm_way.is_empty():
		_finish(_calm_way, _calm_judged, "calm")
	elif not _ride_ok.is_empty():
		_finish(_ride_ok, _ride_ok_judged, "rideable")
	elif drawn and not _plain.is_empty():
		# Its rough choices were judged before the gentle searches.
		_finish_rough()
	elif not _plain.is_empty():
		_rough_choices()
	elif not _plain_reach:
		_finish_rough()
	elif _plain_search != null:
		_begin(Phase.PLAIN)
	else:
		_begin(Phase.PLAIN_ALL)


## The rough choices: the shortest way as it is and with brakes on its last
## straights, or with a run of brakes in line with the station as long as it
## must be, each also with the chain on a climb the train stops on
## (_offer_next), then the best of everything judged. Worked out in the
## steps that follow, a part a step (_rough_on): each guesses the speed
## along the whole way, which on a long one takes a while.
func _rough_choices() -> void:
	_rough_at = 1
	_rough_ways = []


## The next part of the rough choices: the way with brakes on its last
## straights; for a drawn way, the same with trims before the pieces it
## takes too fast; then how the train comes in, and the offers.
func _rough_on() -> void:
	match _rough_at:
		1:
			_braked = TrackBuilder._brake_home(_t, _plain)
			# A climb the train stops on goes on the chain, where the ride has
			# one (_offer_next): the plain way is judged again for that.
			_rough_ways = [_plain, _braked]
			_rough_at = 2 if drawn else 3
		2:
			var trimmed: PackedStringArray = TrackBuilder._brake_home(_t, _trim_way(_plain, _calm_lim()))
			if trimmed != _braked:
				_rough_ways.append(trimmed)
			_rough_at = 3
		_:
			_rough_at = 0
			if TrackBuilder._arrives_safely(_t, _braked):
				_offer_then(_rough_ways, Phase.DONE)
				return
			_tail = TrackBuilder._tail_needed(_t, _braked)
			_offer_then(_rough_ways, Phase.TAIL_SETUP)


## Judges these ways one per turn (OFFERS), then goes on as then says.
func _offer_then(ways: Array[PackedStringArray], then: int) -> void:
	_offers.clear()
	for way: PackedStringArray in ways:
		if not way.is_empty():
			_offers.append(way)
	_then = then
	_search = null
	_needs_search = false
	_phase = Phase.OFFERS


func _offer_next() -> void:
	if not _offers.is_empty():
		_judge_later(_offers.pop_front(), JUDGE_OFFER)
		return
	_offers_done()


## An offer judged (j): the best kept, and where the train stops on a climb
## of the way, the same way with the chain on that climb is judged next, up
## to STALL_CLIMBS climbs.
func _offer_judged(way: PackedStringArray, j: Dictionary) -> void:
	_keep(way, j)
	if int(j.get("stall_at", -1)) >= 0:
		var lifted_way: PackedStringArray = _lift_climb(way, int(j["stall_at"]))
		if not lifted_way.is_empty() and _climbs_lifted(lifted_way) <= STALL_CLIMBS:
			_offers.push_front(lifted_way)
	if _offers.is_empty():
		_offers_done()


## Every offer judged: on as _then says.
func _offers_done() -> void:
	if _then == Phase.TAIL_SETUP:
		_then = Phase.DONE
		_phase = Phase.TAIL_SETUP
		var was: Shared = _shared
		_shared = Shared.new(_park, _ride, _tail, TrackBuilder.CLOSE_MARGIN, was.seen)
		_shared.drawn = drawn
		_shared.reuse(was)
		return
	_finish_rough()


## The way with the chain on the climb the train stops on with its front on
## piece at of the way: the nearest climb at or before it, every piece of
## that climb that has no modifier, where the ride may have a chain. Nothing
## when there is no such climb or no piece of it can take the chain.
func _lift_climb(way: PackedStringArray, at: int) -> PackedStringArray:
	if way.is_empty() or _t.drive != "" or TrackBuilder.family_state(_park, _ride.def, "chain_lift") != "ok":
		return PackedStringArray()
	var top: int = mini(at, way.size() - 1)
	while top >= 0 and not _climbs(way[top]):
		top -= 1
	if top < 0:
		return PackedStringArray()
	var first: int = top
	while first > 0 and _climbs(way[first - 1]):
		first -= 1
	while top + 1 < way.size() and _climbs(way[top + 1]):
		top += 1
	var out: PackedStringArray = way.duplicate()
	var any: bool = false
	for i: int in range(first, top + 1):
		var parts: PackedStringArray = out[i].split(":")
		if parts.size() == 1 and TrackBuilder.modifier_fits(_ride.def, TrackCatalog.piece(parts[0]), true, "lift"):
			out[i] = parts[0] + ":lift"
			any = true
	return out if any else PackedStringArray()


## True when a piece of a way climbs (its id, with or without a modifier).
static func _climbs(item: String) -> bool:
	var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
	return p != null and (p.slope_in > 0 or p.slope_out > 0)


## How many climbs of the way have the chain on.
static func _climbs_lifted(way: PackedStringArray) -> int:
	var n: int = 0
	var on: bool = false
	for item: String in way:
		var lifted_here: bool = item.ends_with(":lift")
		if lifted_here and not on:
			n += 1
		on = lifted_here
	return n


## Keeps a judged way as a later choice: the best one (_better) that rides
## without a warning, and the best one of all.
func _keep(way: PackedStringArray, j: Dictionary) -> void:
	if drawn and _rides(j) and _calm_ok(j, _calm_lim()) and int(j.get("under", 0)) == 0 and (_calm_way.is_empty() or _better(j, way, _calm_judged, _calm_way)):
		_calm_way = way
		_calm_judged = j
	if _rides(j) and (_ride_ok.is_empty() or _better(j, way, _ride_ok_judged, _ride_ok)):
		_ride_ok = way
		_ride_ok_judged = j
	if _rough.is_empty() or _better(j, way, _rough_judged, _rough):
		_rough = way
		_rough_judged = j


## True when the judged way a is the better choice than way b: where either
## stalls or comes in too fast, the less bad one (bad counts that first);
## else the one with fewer pieces in the ground (UNDER_COST); then the one
## with no chain, when the other has some (the chain only
## where the train needs it to get home); then the one riders like clearly
## more (GUESTS_CLEAR); then the one with speed to spare (SPARE_SPEED); then
## the one riders like more (guests), then the less rough one (bad), then
## the one with fewer pieces on the chain (a lift costs more and the player
## did not ask for it), then the shorter. Ways alike within GUESTS_SAME and
## BAD_SAME count as alike, so a way does not win on a rounding.
static func _better(a: Dictionary, a_way: PackedStringArray, b: Dictionary, b_way: PackedStringArray) -> bool:
	var a_bad: float = float(a.get("bad", 1.0e9))
	var b_bad: float = float(b.get("bad", 1.0e9))
	if a_bad >= BAD_FAIL or b_bad >= BAD_FAIL:
		return a_bad < b_bad
	var a_under: int = int(a.get("under", 0))
	var b_under: int = int(b.get("under", 0))
	if a_under != b_under:
		return a_under < b_under
	var a_chain: bool = _lifts(a_way) > 0
	if a_chain != (_lifts(b_way) > 0):
		return not a_chain
	var a_g: float = float(a.get("guests", 0.0))
	var b_g: float = float(b.get("guests", 0.0))
	if absf(a_g - b_g) >= GUESTS_CLEAR:
		return a_g < b_g
	var a_spare: bool = _spare(a)
	if a_spare != _spare(b):
		return a_spare
	if absf(a_g - b_g) >= GUESTS_SAME:
		return a_g < b_g
	if absf(a_bad - b_bad) >= BAD_SAME:
		return a_bad < b_bad
	var a_lift: int = _lifts(a_way)
	var b_lift: int = _lifts(b_way)
	if a_lift != b_lift:
		return a_lift < b_lift
	return a_way.size() < b_way.size()


## Pieces of the way on the chain.
static func _lifts(way: PackedStringArray) -> int:
	var n: int = 0
	for item: String in way:
		if item.ends_with(":lift"):
			n += 1
	return n


## True when riders would hardly feel the way home past the rest of the ride
## (GUESTS_OK).
static func _liked(j: Dictionary) -> bool:
	return float(j.get("guests", 0.0)) <= GUESTS_OK


## True when the train keeps SPARE_SPEED on the way home (judge's "slowest").
static func _spare(j: Dictionary) -> bool:
	return float(j.get("slowest", 0.0)) >= SPARE_SPEED


func _finish_rough() -> void:
	if drawn and not _calm_way.is_empty():
		_finish(_calm_way, _calm_judged, "calm")
		return
	if drawn and not _wide_tried and _plain_reach:
		# No drawn way rides calmly: the gentle searches look for one.
		_start_wide()
		return
	if _rough.is_empty():
		_finish(PackedStringArray(), {}, "none")
		return
	_finish(_rough, _rough_judged, "rideable" if _rides(_rough_judged) else "rough")


func _finish(way: PackedStringArray, j: Dictionary, kind: String) -> void:
	# Every search emptied its list, none ran out of nodes, and the piece
	# limit never dropped a place: the end is boxed in, not too far.
	if way.is_empty() and why.is_empty() and _emptied > 0 and _out == 0 and _far_cut == 0 and not _unreachable:
		why = "dead_end"
		trace.append("dead end")
	elif way.is_empty() and why.is_empty() and (_out > 0 or _far_cut > 0):
		why = "far"
		trace.append("too far")
	elif way.is_empty() and why.is_empty() and _unreachable:
		why = "land"
		trace.append("cut off by the land")
	route = way
	how = kind if not way.is_empty() else "none"
	judged = j
	finished = true
	_phase = Phase.DONE
	if _shared != null and _shared.done:
		walk_tiles = _shared.walk
		walk_made = true
	_search = null
	_plain_search = null
	_shared = null
	_wide = null


## The world to count the pieces in the ground of a way by (judge).
func _ground() -> World:
	return _park.world


## The most a drawn way home may push riders (CALM_FREE), as Vector3
## (sideways, into the seat, least vertical) in g.
func _calm_lim() -> Vector3:
	var lat: float = minf(float(_part.get("g_lat", 0.0)), RIDE.x)
	var up: float = minf(float(_part.get("g_vert", 1.0)), RIDE.y)
	var down: float = maxf(float(_part.get("g_vert_min", 1.0)), RIDE.z)
	return Vector3(maxf(lat, CALM_FREE.x) + CALM_ROOM, maxf(up, CALM_FREE.y) + CALM_ROOM, minf(down, CALM_FREE.z) - CALM_ROOM)


## True when a judged way pushes riders within lim (_calm_lim).
static func _calm_ok(j: Dictionary, lim: Vector3) -> bool:
	return bool(j.get("ok", false)) and float(j.get("g_lat", 9.0)) <= lim.x and float(j.get("g_vert", 9.0)) <= lim.y and float(j.get("g_vert_min", -9.0)) >= lim.z


## The way with trim brakes where the train would take a piece faster than
## lim allows: by the closer's own guess of the speed (TrackBuilder._after)
## and the piece's forces at that speed (TrackBuilder._felt), from the open
## end on, the first such piece gets a trim on the nearest plain straight of
## the straights right before it, set to the fastest speed at which the
## piece stays within lim, and so on, TRIM_PASSES trims at most. A piece no
## straight right before it can slow stays as it is. Pure.
func _trim_way(way: PackedStringArray, lim: Vector3) -> PackedStringArray:
	var out: PackedStringArray = way.duplicate()
	var stuck: PackedInt32Array = PackedInt32Array()
	for pass_n: int in TRIM_PASSES:
		var at: int = -1
		var want: float = 0.0
		var state: Vector4 = TrackBuilder._start_state(_t)
		var carry: float = _t.end_carry()
		var carry2: float = carry * carry
		for i: int in out.size():
			var parts: PackedStringArray = out[i].split(":")
			var p: TrackPiece = TrackCatalog.piece(parts[0])
			if p == null:
				return out
			var mod: String = parts[1] if parts.size() > 1 else ""
			var trim2: float = TrackBuilder._trim2(out[i])
			var after: Vector4 = TrackBuilder._after(_t, p, state, mod == "brake", mod == "lift", trim2)
			carry2 = TrackBuilder._carry_after(p, mod, carry2)
			after.x = maxf(after.x, minf(carry2, trim2) if mod == "brake" else carry2)
			if not stuck.has(i):
				var felt: Vector3 = TrackBuilder._felt(p, state, after)
				if felt.x > lim.x or felt.y > lim.y or felt.z < lim.z:
					at = i
					want = _calm_v(p, lim, sqrt(TrackBuilder._check_v2(p, state, after.x)))
					break
			state = after
		if at < 0:
			return out
		var j: int = at - 1
		while j >= 0 and out[j] != "straight" and out[j].get_slice(":", 0) == "straight":
			j -= 1
		if j < 0 or out[j] != "straight":
			stuck.append(at)
			continue
		out[j] = "straight:brake:%d" % maxi(TRIM_SLOWEST, floori(want * 10.0))
	return out


## The fastest speed at or below v, in steps of half a metre a second and at
## least 2 m/s, at which piece p pushes riders within lim, with 5 % to spare
## as TrackBuilder._felt takes it.
static func _calm_v(p: TrackPiece, lim: Vector3, v: float) -> float:
	var u: float = v
	while u > 2.0:
		var felt: Vector3 = p.forces(u * 1.05)
		if felt.x <= lim.x and felt.y <= lim.y and felt.z >= lim.z:
			return u
		u -= 0.5
	return 2.0


static func _gentle(j: Dictionary) -> bool:
	return bool(j.get("ok", false)) and float(j.get("g_lat", 9.0)) <= GENTLE.x and float(j.get("g_vert", 9.0)) <= GENTLE.y and float(j.get("g_vert_min", -9.0)) >= GENTLE.z


static func _rides(j: Dictionary) -> bool:
	return bool(j.get("ok", false)) and float(j.get("g_lat", 9.0)) <= RIDE.x and float(j.get("g_vert", 9.0)) <= RIDE.y and float(j.get("g_vert_min", -9.0)) >= RIDE.z


## A judge (judge()) a slice at a time: the way, the track it is judged on,
## the planning copy with the way built on, the walk over it, and the
## verdict once done. then: what the closer does with it (JUDGE_FOUND,
## JUDGE_OFFER).
class Judging extends RefCounted:
	var way: PackedStringArray = PackedStringArray()
	var t: TrackRide = null
	var plan: TrackRide = null
	var walk: TrackRide.WalkState = null
	var part: Dictionary = {}
	var from: int = 0
	var out: Dictionary = {"ok": false, "bad": 1.0e9, "g_lat": 0.0, "g_vert": 1.0, "g_vert_min": 1.0, "speed": 0.0, "slowest": 0.0, "guests": 1.0e9, "stall_at": -1, "under": 0}
	var done: bool = false
	var then: int = 0


## The real check of a way home: the train walked over the whole track with
## the way on a planning copy (TrackRide.walk_from), brakes at the speeds
## close_circuit gives them. {"ok": the train gets over every piece and,
## when the way ends at the station, comes in slowly enough; "g_lat",
## "g_vert", "g_vert_min": the most a rider in the middle of the train feels
## on the way; "speed": m/s into the station; "bad": how rough, 1 at the
## warning limits, BAD_FAIL more for too fast an arrival, far more for a
## stall; "guests": what riders say of it, see guests()}. made: segments
## made before for pieces with no modifier, by piece and place, to use again
## (one closing's, since the pieces and the room around the track stay the
## same). part: the walk over the track already built (see _part), {} to
## weigh the way against no other forces. world: when given, "under" counts
## the pieces of the way that go into the ground (in_ground), else 0.
static func judge(t: TrackRide, way: PackedStringArray, made: Dictionary = {}, part: Dictionary = {}, world: World = null) -> Dictionary:
	var job: Judging = judge_begin(t, way, made, part, world)
	judge_on(job, 1 << 30)
	return job.out


## The start of judge(t, way, made, part, world): the planning copy with the
## way built on and the walk over it begun, to go on with judge_on(). Pure
## but for made.
static func judge_begin(t: TrackRide, way: PackedStringArray, made: Dictionary = {}, part: Dictionary = {}, world: World = null) -> Judging:
	var job: Judging = Judging.new()
	job.way = way
	job.t = t
	job.part = part
	var out: Dictionary = job.out
	var plan: TrackRide = t.plan_copy()
	var from: int = plan.front_count + 1
	var speeds: PackedInt32Array = TrackBuilder.route_brakes(t, way)
	for i: int in way.size():
		var parts: PackedStringArray = way[i].split(":")
		var p: TrackPiece = TrackCatalog.piece(parts[0])
		if p == null or not plan.fits(p, true):
			job.done = true
			return job
		var mod: String = parts[1] if parts.size() > 1 else ""
		var seg: TrackSegment = null
		var key: String = ""
		if mod == "" and speeds[i] == 0:
			var e: Dictionary = plan.end_state(true)
			key = "%s %d %d %d %d" % [p.id, (e["tile"] as Vector2i).x, (e["tile"] as Vector2i).y, int(e["dir"]), int(e["z"])]
			seg = made.get(key)
		if seg == null:
			seg = plan.make_segment(p, true)
			seg.flags = TrackArea.modifier_flag(mod)
			seg.brake_speed = speeds[i]
			if key != "":
				made[key] = seg
		plan.add_segment(seg, true, false)
		if world != null and in_ground(world, seg):
			out["under"] = int(out["under"]) + 1
	plan.refresh()
	job.plan = plan
	job.from = from
	job.walk = plan.walk_begin(from)
	return job


## Goes on judging for up to steps steps of the walk (TrackRide.walk_on).
## True once done, with judge()'s verdict in job.out: the same however it is
## sliced. Pure but for job.
static func judge_on(job: Judging, steps: int) -> bool:
	if job.done:
		return true
	if not job.plan.walk_on(job.walk, steps):
		return false
	var t: TrackRide = job.t
	var from: int = job.from
	var out: Dictionary = job.out
	var w: Dictionary = job.walk.out
	out["g_lat"] = float(w["g_lat"])
	out["g_vert"] = float(w["g_vert"])
	out["g_vert_min"] = float(w["g_vert_min"])
	out["speed"] = float(w["speed"])
	out["slowest"] = float(w["slowest"])
	var bad: float = maxf(maxf(float(w["g_lat"]) / RIDE.x, float(w["g_vert"]) / RIDE.y), -float(w["g_vert_min"]) / -RIDE.z)
	var safe2: float = TrackBuilder._safe_arrival2(t)
	var v2: float = float(w["speed"]) * float(w["speed"])
	var arrives: bool = t.back_count > 0 or v2 <= safe2
	if bool(w["stalls"]):
		bad += 10.0 * BAD_FAIL
		if int(w["stall_at"]) >= from:
			out["stall_at"] = int(w["stall_at"]) - from
	elif not arrives:
		# More brakes win over fewer, even where neither is enough.
		bad += BAD_FAIL * (1.0 + v2 / maxf(1.0, safe2))
	out["ok"] = not bool(w["stalls"]) and arrives
	out["bad"] = bad
	out["guests"] = guests(w, job.part)
	job.done = true
	return true


## True when a piece goes into the ground: the rail of one of its boxes is
## under the highest corner of the tile (Underground.box_state, a tunnel
## mouth or deeper). Pure.
static func in_ground(world: World, seg: TrackSegment) -> bool:
	if not world.underground:
		return false
	for box: Array in seg.boxes:
		if Underground.box_state(world, box) != Underground.SURFACE:
			return true
	return false


## What riders say of a way home by its strongest forces (w, a walk of it):
## how far they go past the strongest of the part (another walk, {} for
## none), counted as the ratings count them (GUESTS_LAT, GUESTS_UP,
## GUESTS_DOWN). 0 when the way pushes no harder than the rest of the ride.
## The part counts at most up to the warning limits (RIDE): where the
## player's own track goes past them, the player or the engineer will
## soften it, and then the way home is what riders feel most.
static func guests(w: Dictionary, part: Dictionary) -> float:
	var lat: float = maxf(0.0, float(w["g_lat"]) - minf(float(part.get("g_lat", 0.0)), RIDE.x))
	var up: float = maxf(0.0, float(w["g_vert"]) - clampf(float(part.get("g_vert", 1.0)), 1.0, RIDE.y))
	var down: float = maxf(0.0, -float(w["g_vert_min"]) - clampf(-float(part.get("g_vert_min", 1.0)), 0.0, -RIDE.z))
	return GUESTS_LAT * lat + GUESTS_UP * up + GUESTS_DOWN * down


## Why no way home can exist, by the two ends alone: "shuttle" for a ride
## that runs as a shuttle, which never closes (TrackBuilder.close_circuit),
## "vertical" when the open end points straight up or down, where no piece
## a search may use starts (the builder says to level it out first), "high"
## when an end is above World.MAX_HEIGHT where no way home may go (the
## builder says "Come down below 64 m first."), "low" when the open end
## goes down too low to level out above the bottom of the map, or every
## piece a search may start with there would go below it, "station" when
## no way can end where the station's track starts: no last piece fits
## there, or none fits before any last piece that does (unless the open end
## is right there and the last piece is the whole way), "front" when no
## piece a search may use fits at the open end (in the clear, and keeping
## the track within the type's height limit), "stall" when a train stops on
## the built track before its front reaches the open end (TrackRide.guess,
## whose "stall_at" names the piece), "" otherwise. The station's end comes
## before the open end: taking pieces off the open end makes room at the
## station only when the ride's own track stands there (walled_by "track"),
## and then the words say to take pieces off. Every way's first piece
## starts at the open end and its last one ends at the station (a braking
## tail's last straight too), and each must be clear of the built track
## and the world. A train that never gets
## its front to the open end never reaches any way home: the walk until
## then is the built track's alone, and the search judges ways with that
## same walk. So this never turns away a place a search could close. judged
## false leaves "stall" out, for the plain search that takes the shortest
## way as found without judging it (gentle_first false: tests and tools
## that build their own way home). Pure.
static func walled(park: Park, r: Ride, judged: bool = true) -> String:
	return _walled(park, r, judged, {}, false)


## walled(), and with counting true, what stops each piece tried at the end
## it finds walled goes on tally (see _comes_in and _leaves), so walled_by
## and station_walled need one pass, not two.
static func _walled(park: Park, r: Ride, judged: bool, tally: Dictionary, counting: bool) -> String:
	var t: TrackRide = r.track
	if t.shuttle():
		return "shuttle"
	var e: Ends = _ends(park, r)
	var start: Dictionary = e.start
	var goal: TrackSegment = e.goal
	var pieces: Array[TrackPiece] = e.pieces
	# No piece a search may use starts on vertical track (Search.piece_ids
	# goes no steeper than steep), so a way home starts only once the end
	# is levelled out.
	if absi(int(start["slope"])) == 3:
		return "vertical"
	# A way home ends level at the station, and nothing goes below the bottom
	# of the map: an end going down too low to level out above it has none.
	# From gentle down that takes slope_m1_0 (3 m), from steep down
	# slope_m2_m1 and slope_m1_0 (15 m), the least any piece takes.
	var level_z: int = int(start["z"])
	for s: int in range(int(start["slope"]), 0):
		var q: TrackPiece = TrackCatalog.piece("slope_m1_0" if s == -1 else "slope_m2_m1")
		if q != null:
			level_z += q.rise
	if level_z < 0:
		return "low"
	# Every piece of a way home ends at or under World.MAX_HEIGHT, the
	# search's own limit: a station end above it, or an open end that no
	# first piece brings down to it, has no way home.
	if goal.z_in > World.MAX_HEIGHT:
		return "high"
	if int(start["z"]) > World.MAX_HEIGHT:
		var down: bool = false
		for p: TrackPiece in pieces:
			if p.slope_in == int(start["slope"]) and p.bank_in == int(start["bank"]) and int(start["z"]) + p.rise <= World.MAX_HEIGHT:
				down = true
				break
		if not down:
			return "high"
	if not _comes_in(park, r, e, tally, counting):
		return "station"
	tally.clear()
	# "low" when every first piece goes below the bottom of the map (hanging
	# cars counted), "front" when something else stops one.
	match _leaves(park, r, e, tally, counting):
		1:
			return "front"
		2:
			return "low"
	return _carries(t) if judged else ""


## What stands in the way where walled() finds no room, for the words: at
## the station's end ("station") or at the open end ("front"), what stops
## the most of the pieces walled() tries there. "hill" the ground, "land"
## land the park does not own but may buy, "fence" land that is not for
## sale, "edge" the edge of the map, "water",
## "scenery" trees, walls and other scenery, "built" a path, ride, stall,
## gate or another track, "track" the ride's own track,
## "height" the type's height limit (the open end only), "low" the bottom
## of the map. At the station, when last pieces fit but nothing fits before
## them, what stops the pieces before them. Ties go in that order. "" for
## any other answer of walled(). Pure.
static func walled_by(park: Park, r: Ride) -> String:
	var tally: Dictionary = {}
	var code: String = _walled(park, r, false, tally, true)
	if code != "station" and code != "front":
		return ""
	return _most(tally)


## The stop on tally (STOPS keys, counts) that stopped the most pieces; ties
## go in the order of STOPS. "" for an empty tally.
static func _most(tally: Dictionary) -> String:
	var best: String = ""
	for k: String in STOPS:
		if int(tally.get(k, 0)) > int(tally.get(best, 0)):
			best = k
	return best


## For a station not yet built, from a track_start command the park's check
## passes: whether a coaster that starts there could ever be closed, by
## walled() of the station alone. {"end": "station" when no way can come in
## at its back, "front" when no piece can leave its front, "by": what
## stands in the way, as walled_by() says}, or {} when both ends have room,
## the command names no tracked type, or the type runs as a shuttle or a
## line (neither ever closes). For the station ghost, before anything is
## built. Pure.
static func station_walled(park: Park, command: Dictionary) -> Dictionary:
	var d: RideDef = park.defs.ride(str(command.get("def", "")))
	# A line (a station at each end) never closes.
	if d == null or d.kind != "tracked" or d.track.is_empty() or d.track.get("line", false) == true:
		return {}
	for key: String in ["x", "y", "z", "dir", "length"]:
		if not CommandInput.has_int(command, key, -4096, 4096):
			return {}
	if int(command["dir"]) < 0 or int(command["dir"]) > 3:
		return {}
	if int(command["length"]) < TrackCatalog.MIN_STATION or int(command["length"]) > TrackCatalog.MAX_STATION:
		return {}
	var r: Ride = Ride.new()
	r.def = d
	r.track = TrackArea._station_track(d, command)
	var tally: Dictionary = {}
	var code: String = _walled(park, r, false, tally, true)
	if code != "station" and code != "front":
		return {}
	return {"end": code, "by": _most(tally)}


## What stops a piece, by walled_by(), in the order ties go.
const STOPS: PackedStringArray = ["land", "hill", "water", "scenery", "built", "track", "fence", "edge", "height", "low"]


## What walled() reads of a ride's two ends: the open end (start), the
## segment a way home ends at (goal), the pieces a search may use, the built
## track's boxes by tile (own, see add_own) and its clearances.
class Ends extends RefCounted:
	var start: Dictionary = {}
	var goal: TrackSegment = null
	var front_seg: TrackSegment = null
	var pieces: Array[TrackPiece] = []
	var own: Dictionary = {}
	var above: float = 0.0
	var below: float = 0.0
	var hang: bool = false


static func _ends(park: Park, r: Ride) -> Ends:
	var t: TrackRide = r.track
	var d: RideDef = r.def
	var e: Ends = Ends.new()
	e.start = t.end_state(true)
	e.goal = t.segments[t.front_count + 1] if t.back_count > 0 else t.segments[0]
	e.front_seg = t.last_segment(true) if t.front_count > 0 else t.segments[0]
	var chain: bool = TrackBuilder.family_state(park, d, "chain_lift") == "ok"
	for id: String in Search.piece_ids(true, int(e.start["slope"]), int(e.start["bank"]), e.goal.slope_in, e.goal.bank_in):
		var p: TrackPiece = TrackCatalog.piece(id)
		if p == null or not TrackBuilder.climb_allowed(d, p, true) or not TrackBuilder.piece_allowed(park, d, p):
			continue
		if t.drive == "current" and (p.slope_in > 0 or p.slope_out > 0) and (not chain or not TrackBuilder.modifier_fits(d, p, true, "lift")):
			continue
		e.pieces.append(p)
	for seg: TrackSegment in t.segments:
		add_own(e.own, seg)
	e.above = t.clearance_above()
	e.below = t.clearance_below()
	e.hang = t.hangs()
	return e


## True when a way home can end where the station's track starts (walled()):
## a last piece fits there, and the open end is where it starts or a piece
## fits before it. counting puts what stops each piece on tally (STOPS):
## the last pieces, else, when some fit, the pieces before them.
static func _comes_in(park: Park, r: Ride, e: Ends, tally: Dictionary, counting: bool) -> bool:
	var goal: TrackSegment = e.goal
	var before: Dictionary = {}
	var any_last: bool = false
	for p: TrackPiece in e.pieces:
		if p.slope_out != goal.slope_in or p.bank_out != goal.bank_in:
			continue
		var dir: int = posmod(goal.dir_in - p.turn, 4)
		var tile: Vector2i = goal.tile_in - World.DIRS[dir] * p.next_tile.x - World.DIRS[(dir + 1) % 4] * p.next_tile.y
		var z: int = goal.z_in - p.rise
		if z < 0:
			_count(tally, counting, "low")
			continue
		var boxes: Array = TrackSegment.boxes_for(p, tile, dir, z, e.above, e.below, e.hang)
		var stop: String = _stops(park, r.id, e.own, boxes, goal.boxes)
		if stop != "":
			_count(tally, counting, stop)
			continue
		any_last = true
		# The open end is right there: this piece is the whole way.
		if tile == e.start["tile"] and dir == int(e.start["dir"]) and z == int(e.start["z"]) and p.slope_in == int(e.start["slope"]) and p.bank_in == int(e.start["bank"]):
			return true
		for q: TrackPiece in e.pieces:
			if q.slope_out != p.slope_in or q.bank_out != p.bank_in:
				continue
			var dir2: int = posmod(dir - q.turn, 4)
			var tile2: Vector2i = tile - World.DIRS[dir2] * q.next_tile.x - World.DIRS[(dir2 + 1) % 4] * q.next_tile.y
			var z2: int = z - q.rise
			if z2 < 0:
				_count(before, counting, "low")
				continue
			var stop2: String = _stops(park, r.id, e.own, TrackSegment.boxes_for(q, tile2, dir2, z2, e.above, e.below, e.hang), boxes)
			if stop2 == "":
				return true
			_count(before, counting, stop2)
	if any_last and counting:
		tally.clear()
		for k: String in STOPS:
			if before.has(k):
				tally[k] = before[k]
	return false


## Whether a piece fits at the open end (walled()): 0 when one does, 1 when
## none does ("front"), 2 when every one would go below the bottom of the
## map ("low"). counting puts what stops each piece on tally (STOPS).
static func _leaves(park: Park, r: Ride, e: Ends, tally: Dictionary, counting: bool) -> int:
	var t: TrackRide = r.track
	var start: Dictionary = e.start
	# The search keeps the whole track within the type's height limit
	# (Search._expand), from its very first piece: an end at the limit that
	# still climbs has no first piece.
	var limit: float = TrackArea._f(r.def.track, "max_height", 1000.0)
	var fz: float = float(int(start["z"]))
	var tried: int = 0
	var all_low: bool = true
	for p: TrackPiece in e.pieces:
		if p.slope_in != int(start["slope"]) or p.bank_in != int(start["bank"]):
			continue
		tried += 1
		var boxes: Array = TrackSegment.boxes_for(p, start["tile"], int(start["dir"]), int(start["z"]), e.above, e.below, e.hang)
		if _under(boxes):
			_count(tally, counting, "low")
			continue
		all_low = false
		if maxf(t.top(), fz + p.top) - minf(t.bottom(), fz + p.bottom) > limit:
			_count(tally, counting, "height")
			continue
		var stop: String = _stops(park, r.id, e.own, boxes, e.front_seg.boxes)
		if stop == "":
			return 0
		_count(tally, counting, stop)
	return 2 if tried > 0 and all_low else 1


static func _count(tally: Dictionary, counting: bool, stop: String) -> void:
	if counting:
		tally[stop] = int(tally.get(stop, 0)) + 1


## True when a box of these reaches below the bottom of the map, where _fits
## refuses it: its rail, hanging cars counted, under 0.
static func _under(boxes: Array) -> bool:
	for box: Variant in boxes:
		if int((box as Array)[4]) < 0:
			return true
	return false


## A planning copy of the ride's track with the chain on each climb a train
## stops on before its front reaches the open end, the climb
## TrackArea.stall_repair would make a lift, one after another until a train
## gets there; null when a stop is on no climb that can take the chain, the
## type has none, or no train gets there after STALL_CLIMBS climbs. The
## pieces it put the chain on go into chained, in ride order. The copy runs
## as the ride does (friction and drag), so a search on it sees the speeds
## it will see once those climbs are lifts. Pure.
static func lifted_copy(park: Park, r: Ride, chained: PackedInt32Array) -> TrackRide:
	if r == null or r.track == null or TrackBuilder.family_state(park, r.def, "chain_lift") != "ok":
		return null
	var copy: TrackRide = r.track.plan_copy()
	copy.friction = r.track.friction
	copy.drag = r.track.drag
	for n: int in STALL_CLIMBS:
		if _carries(copy) == "":
			chained.sort()
			# It never changes after this, and the search asks it often.
			copy.guess_memo = true
			return copy
		var stop: int = int(copy.guess()["stall_at"])
		var climb: PackedInt32Array = copy.climb_without_lift(stop)
		if climb.is_empty():
			var back: int = TrackArea._climb_behind(copy, stop)
			if back >= 0:
				climb = copy.climb_without_lift(back)
		if climb.is_empty():
			return null
		for k: int in climb:
			var seg: TrackSegment = copy.segments[k].copy()
			seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackSegment.FLAG_LIFT
			seg.brake_speed = 0
			copy.segments[k] = seg
			chained.append(k)
		copy.refresh()
	if _carries(copy) != "":
		return null
	chained.sort()
	copy.guess_memo = true
	return copy


## "stall" when a train stops on a built piece before its front reaches the
## open end, else "" (see walled). A lone station is never judged.
static func _carries(t: TrackRide) -> String:
	if t.front_count < 1:
		return ""
	var g: Dictionary = t.guess()
	var stop: int = int(g["stall_at"])
	return "stall" if bool(g["stalls"]) and stop >= 1 and stop <= t.front_count else ""


## True when these boxes are clear of the built track (own, by tile) and of
## the world, as a search checks a piece (Search._clear), and cross no wall
## with the boxes of the piece they join (TrackArea.wall_between).
## Puts a piece's boxes on own, the map of a track's boxes by tile that
## _fits reads: per tile, from and to heights, from 0 up, in the order the
## pieces went on.
static func add_own(own: Dictionary, seg: TrackSegment) -> void:
	for box: Array in seg.boxes:
		var key: Vector2i = Vector2i(int(box[0]), int(box[1]))
		var list: PackedInt32Array = own.get(key, PackedInt32Array())
		list.append(maxi(0, int(box[2])))
		list.append(int(box[3]))
		own[key] = list


static func _fits(park: Park, ride_id: int, own: Dictionary, boxes: Array, joins: Array = []) -> bool:
	return _stops(park, ride_id, own, boxes, joins) == ""


## What keeps these boxes from fitting, as _fits tests them: "" when they
## fit, else one of STOPS (see walled_by): the first box that does not fit
## says, the world's blocker named ("terrain" is "hill", "not_owned"
## "land" when the tile is for sale and "fence" when it is not, "off_map"
## "edge", a tree, wall or other scenery "scenery", anything else built
## "built"). Pure.
static func _stops(park: Park, ride_id: int, own: Dictionary, boxes: Array, joins: Array = []) -> String:
	var w: World = park.world
	for box: Variant in boxes:
		var b: Array = box
		var tile: Vector2i = Vector2i(int(b[0]), int(b[1]))
		var high: int = int(b[3])
		var rail: int = int(b[4])
		if rail < 0:
			return "low"
		if high > World.MAX_BOX:
			return "height"
		if not w.in_map(tile):
			return "edge"
		var from: int = maxi(0, int(b[2]))
		var list: PackedInt32Array = own.get(tile, PackedInt32Array())
		var i: int = 0
		while i < list.size():
			if list[i] < high and from < list[i + 1]:
				return "track"
			i += 2
		var low: int = from
		if rail >= w.tile_top(tile):
			low = maxi(low, w.tile_top(tile))
		var stop: Dictionary = w.blocker(tile, low, high, World.EL_TRACK, ride_id)
		if not stop.is_empty():
			match str(stop.get("reason", "")):
				"terrain":
					return "hill"
				"not_owned":
					return "land" if w.is_for_sale(tile) else "fence"
				"off_map":
					return "edge"
				"water":
					return "water"
			return "scenery" if int(stop.get("kind", -1)) == World.EL_SCENERY else "built"
	return "" if TrackArea.wall_between(park, boxes, joins).is_empty() else "scenery"


## What the searches of one closing share: the window around both ends, the
## guide over it (flat pieces from each tile and heading to the goal), the
## walk from the station to the paths, the tiles to keep clear, the built
## track's boxes by tile, what the searches ask most about each tile of the
## window (cells, tops), the pieces' box shapes, and the world's answers about
## boxes asked before. build() makes it a slice at a time. tail: the goal is
## that many tiles short of the station, in line with it.
class Shared extends RefCounted:
	## Guide cells worked out for each node a slice counts.
	const CELLS_PER_NODE: int = 16
	## Tiles of a row of the window looked at for each node a slice counts.
	const TILES_PER_NODE: int = 24
	## The bits of cells: a tile to keep clear (keep), on the walk to the
	## paths (walk), with boxes of the built track (own).
	const CELL_KEEP: int = 1
	const CELL_WALK: int = 2
	const CELL_OWN: int = 4

	var done: bool = false
	var lo: Vector2i = Vector2i.ZERO
	var w: int = 0
	var h: int = 0
	var goal_tile: Vector2i = Vector2i.ZERO
	var goal_dir: int = 0
	var guide: PackedInt32Array = PackedInt32Array()
	var walk: Dictionary = {}
	var keep: Dictionary = {}
	var own: Dictionary = {}
	var seen: Dictionary = {}
	## Per tile of the window (y * w + x): the CELL_ bits, and the height of
	## its highest corner (World.tile_top).
	var cells: PackedByteArray = PackedByteArray()
	var tops: PackedInt32Array = PackedInt32Array()
	## Height tables (TrackBuilder._climbs) by the moves they are for.
	var climbs: Dictionary = {}
	## The clearance boxes of each piece from tile (0, 0) at height 0, one
	## PackedInt32Array per heading (Search.BOX ints a box), by piece id.
	var shapes: Dictionary = {}
	var _park: Park
	var _r: Ride
	var _stage: int = 0
	## own was taken from another Shared (reuse).
	var _own_done: bool = false
	var _walker: Walk = null
	## The next row of the window for the tiles to keep clear, then for cells.
	var _row: int = 0
	var _flat: Array[TrackPiece] = []
	## Per flat piece and the heading at its end: the step back to the tile
	## it starts on (x, y) and the heading there.
	var _back: PackedInt32Array = PackedInt32Array()
	## The same step as one add to a guide index (cell times 4 plus heading),
	## by piece times 4 plus the heading at its end, for a cell at least
	## _reach tiles from every side of the window, from which no step back
	## leaves it.
	var _off: PackedInt32Array = PackedInt32Array()
	var _reach: int = 0
	## Per cell of the window: 1 where a piece may start (the park's land).
	var _land: PackedByteArray = PackedByteArray()
	var _queue: PackedInt32Array = PackedInt32Array()
	var _head: int = 0
	## A drawn window (TrackCloser.drawn), set before build(): it also works
	## out draw_guide, what a drawn search pays at least from each cell to the
	## goal over flat pieces (TrackCloser.DRAWN_TURN), so the search can aim
	## by what it pays; guide still counts pieces, for the piece limit.
	var drawn: bool = false
	var draw_guide: PackedInt32Array = PackedInt32Array()
	## Per flat piece: what a drawn search pays for it.
	var _wt: PackedInt32Array = PackedInt32Array()
	## The drawn walk's list, one stack per cost as Search._push: per cost the
	## newest entry (-1 for none), per entry its cell and the entry before it;
	## the cost it is at and the entries still on it.
	var _dh: PackedInt32Array = PackedInt32Array()
	var _dn: PackedInt32Array = PackedInt32Array()
	var _dx: PackedInt32Array = PackedInt32Array()
	var _dcur: int = 0
	var _dleft: int = 0

	func _init(park: Park, r: Ride, tail: int, margin: int, seen_before: Dictionary) -> void:
		_park = park
		_r = r
		seen = seen_before
		var t: TrackRide = r.track
		var goal: TrackSegment = t.segments[t.front_count + 1] if t.back_count > 0 else t.segments[0]
		goal_dir = goal.dir_in
		goal_tile = goal.tile_in - World.DIRS[goal_dir] * tail
		var st: Vector2i = t.end_state(true)["tile"]
		var world: World = park.world
		lo = Vector2i(maxi(0, mini(goal_tile.x, st.x) - margin), maxi(0, mini(goal_tile.y, st.y) - margin))
		var hi: Vector2i = Vector2i(mini(world.width - 1, maxi(goal_tile.x, st.x) + margin), mini(world.height - 1, maxi(goal_tile.y, st.y) + margin))
		w = maxi(0, hi.x - lo.x + 1)
		h = maxi(0, hi.y - lo.y + 1)

	## Takes the walk, the track's boxes, the height tables and the shapes
	## from another Shared of the same closing: only this window's parts are
	## made.
	func reuse(other: Shared) -> void:
		walk = other.walk
		own = other.own
		climbs = other.climbs
		shapes = other.shapes
		_own_done = true
		_stage = 1

	## Uses this walk to the paths in place of making one, for the tests that
	## make their own. Before build().
	func use_walk(given: Dictionary) -> void:
		walk = given
		if _stage == 0:
			_stage = 1

	## True when the guide reaches the goal from this tile and heading.
	func reaches(tile: Vector2i, dir: int) -> bool:
		var x: int = tile.x - lo.x
		var y: int = tile.y - lo.y
		return x >= 0 and y >= 0 and x < w and y < h and guide[(y * w + x) * 4 + dir] >= 0

	## Does about n nodes' worth of the work. Returns what it used, at least 1.
	func build(n: int) -> int:
		var used: int = 0
		while not done and used < n:
			if _stage == 0:
				if _walker == null:
					_walker = Walk.new(_park, _r.track)
				used += _walker.step(maxi(1, (n - used) / Walk.ROW_COST)) * Walk.ROW_COST
				if not _walker.done:
					continue
				walk = _walker.result
				_walker = null
			elif _stage == 1:
				if not _own_done:
					for seg: TrackSegment in _r.track.segments:
						TrackCloser.add_own(own, seg)
				keep = {}
				cells.resize(w * h)
				tops.resize(w * h)
				_row = 0
				used += 16
			elif _stage == 2:
				# The tiles to keep clear, as TrackBuilder._keep_clear, a few
				# rows at a time: paths and the tiles next to them, then two
				# rows each side of the platform.
				while _row < h and used < n:
					_keep_row(_row)
					_row += 1
					used += 1 + w / TILES_PER_NODE
				if _row < h:
					continue
				var t: TrackRide = _r.track
				var fwd: Vector2i = World.DIRS[t.station_dir]
				var side: Vector2i = World.DIRS[(t.station_dir + 1) % 4]
				for i: int in t.station_length:
					for k: int in [-2, -1, 1, 2]:
						keep[t.station_tile + fwd * i + side * k] = true
				_row = 0
			elif _stage == 3:
				while _row < h and used < n:
					_cell_row(_row)
					_row += 1
					used += 1 + w / TILES_PER_NODE
				if _row < h:
					continue
			elif _stage == 4:
				_start_guide()
				used += 16
			elif _stage == 5:
				var cells_done: int = _guide_step(maxi(1, n - used) * CELLS_PER_NODE)
				used += cells_done / CELLS_PER_NODE + 1
				if _head < _queue.size():
					continue
				if not drawn:
					done = true
					continue
			else:
				var drawn_done: int = _draw_step(maxi(1, n - used) * CELLS_PER_NODE)
				used += drawn_done / CELLS_PER_NODE + 1
				if _dleft == 0:
					done = true
				continue
			_stage += 1
		return maxi(1, used)

	func _keep_row(y: int) -> void:
		var world: World = _park.world
		for x: int in w:
			var tile: Vector2i = Vector2i(lo.x + x, lo.y + y)
			if not world.in_map(tile) or world.paths.ids_at(tile).is_empty():
				continue
			keep[tile] = true
			for k: int in 4:
				keep[tile + World.DIRS[k]] = true

	func _cell_row(y: int) -> void:
		var world: World = _park.world
		for x: int in w:
			var tile: Vector2i = Vector2i(lo.x + x, lo.y + y)
			var c: int = 0
			if keep.has(tile):
				c |= CELL_KEEP
			if walk.has(tile):
				c |= CELL_WALK
			if own.has(tile):
				c |= CELL_OWN
			cells[y * w + x] = c
			tops[y * w + x] = world.tile_top(tile)

	## The height table for these moves, made once for all searches.
	func climbs_for(moves: Array[TrackPiece], span: int, goal_slope: int) -> PackedInt32Array:
		var ids: PackedStringArray = PackedStringArray()
		for p: TrackPiece in moves:
			if not (p.rise == 0 and p.slope_in == p.slope_out) and not ids.has(p.id):
				ids.append(p.id)
		var key: String = "%s|%d|%d" % [",".join(ids), span, goal_slope]
		if not climbs.has(key):
			climbs[key] = TrackBuilder._climbs(moves, span, goal_slope)
		return climbs[key]

	## A piece's boxes by heading (see shapes), made once for all searches:
	## TrackSegment.boxes_for at tile (0, 0) and height 0, so a box at a tile
	## and height is the shape's box moved by them.
	func shape(p: TrackPiece, above: float, below: float, hang: bool) -> Array:
		if not shapes.has(p.id):
			var dirs: Array = []
			for d: int in 4:
				var flat: PackedInt32Array = PackedInt32Array()
				for box: Variant in TrackSegment.boxes_for(p, Vector2i.ZERO, d, 0, above, below, hang):
					var b: Array = box
					for k: int in Search.BOX:
						flat.append(int(b[k]))
				dirs.append(flat)
			shapes[p.id] = dirs
		return shapes[p.id]

	func _start_guide() -> void:
		var world: World = _park.world
		for id: String in ["straight", "curve_small_l", "curve_small_r", "curve_medium_l", "curve_medium_r", "curve_large_l", "curve_large_r"]:
			var p: TrackPiece = TrackCatalog.piece(id)
			if p != null and TrackBuilder.climb_allowed(_r.def, p, true) and TrackBuilder.piece_allowed(_park, _r.def, p):
				_flat.append(p)
		for p: TrackPiece in _flat:
			for d2: int in 4:
				var d1: int = posmod(d2 - p.turn, 4)
				var fwd: Vector2i = World.DIRS[d1]
				var right: Vector2i = World.DIRS[(d1 + 1) % 4]
				_back.append(-(fwd.x * p.next_tile.x + right.x * p.next_tile.y))
				_back.append(-(fwd.y * p.next_tile.x + right.y * p.next_tile.y))
				_back.append(d1)
		for b: int in range(0, _back.size(), 3):
			_off.append((_back[b + 1] * w + _back[b]) * 4 + _back[b + 2] - (b / 3) % 4)
			_reach = maxi(_reach, maxi(absi(_back[b]), absi(_back[b + 1])))
		_land.resize(w * h)
		for y: int in h:
			for x: int in w:
				_land[y * w + x] = 1 if world.is_owned(Vector2i(lo.x + x, lo.y + y)) else 0
		guide.resize(w * h * 4)
		guide.fill(-1)
		var gx: int = goal_tile.x - lo.x
		var gy: int = goal_tile.y - lo.y
		if gx < 0 or gy < 0 or gx >= w or gy >= h:
			return
		var first: int = (gy * w + gx) * 4 + goal_dir
		guide[first] = 0
		_queue.append(first)
		if drawn:
			for p: TrackPiece in _flat:
				_wt.append(maxi(1, roundi(p.length / World.TILE)) + (TrackCloser.DRAWN_TURN if p.turn != 0 else 0))
			draw_guide.resize(w * h * 4)
			draw_guide.fill(-1)
			draw_guide[first] = 0
			_draw_push(0, first)

	## A backward breadth-first walk over flat pieces that start on the
	## park's land, for up to limit cells. Returns the cells it did.
	func _guide_step(limit: int) -> int:
		var count: int = _flat.size()
		var did: int = 0
		while _head < _queue.size() and did < limit:
			var s: int = _queue[_head]
			_head += 1
			did += 1
			var d2: int = s % 4
			var cell: int = s / 4
			var x2: int = cell % w
			var y2: int = cell / w
			var dist: int = guide[s] + 1
			if x2 >= _reach and y2 >= _reach and x2 < w - _reach and y2 < h - _reach:
				# Well inside the window: the same steps, each one add (_off).
				for j: int in count:
					var i0: int = s + _off[j * 4 + d2]
					if _land[i0 >> 2] == 0 or guide[i0] >= 0:
						continue
					guide[i0] = dist
					_queue.append(i0)
				continue
			for j: int in count:
				var b: int = (j * 4 + d2) * 3
				var x1: int = x2 + _back[b]
				var y1: int = y2 + _back[b + 1]
				if x1 < 0 or y1 < 0 or x1 >= w or y1 >= h or _land[y1 * w + x1] == 0:
					continue
				var i1: int = (y1 * w + x1) * 4 + _back[b + 2]
				if guide[i1] >= 0:
					continue
				guide[i1] = dist
				_queue.append(i1)
		return did

	## The same walk for draw_guide, cheapest first (each flat piece costs
	## _wt), for up to limit cells. Returns the cells it did.
	func _draw_step(limit: int) -> int:
		var count: int = _flat.size()
		var did: int = 0
		while _dleft > 0 and did < limit:
			while _dh[_dcur] < 0:
				_dcur += 1
			var e: int = _dh[_dcur]
			_dh[_dcur] = _dx[e]
			_dleft -= 1
			did += 1
			var s: int = _dn[e]
			# Put on again since at a lower cost: this one is stale.
			if draw_guide[s] != _dcur:
				continue
			var d2: int = s % 4
			var cell: int = s / 4
			var x2: int = cell % w
			var y2: int = cell / w
			if x2 >= _reach and y2 >= _reach and x2 < w - _reach and y2 < h - _reach:
				# Well inside the window: the same steps, each one add (_off).
				for j: int in count:
					var i0: int = s + _off[j * 4 + d2]
					if _land[i0 >> 2] == 0:
						continue
					var dist0: int = _dcur + _wt[j]
					if draw_guide[i0] >= 0 and draw_guide[i0] <= dist0:
						continue
					draw_guide[i0] = dist0
					_draw_push(dist0, i0)
				continue
			for j: int in count:
				var b: int = (j * 4 + d2) * 3
				var x1: int = x2 + _back[b]
				var y1: int = y2 + _back[b + 1]
				if x1 < 0 or y1 < 0 or x1 >= w or y1 >= h or _land[y1 * w + x1] == 0:
					continue
				var i1: int = (y1 * w + x1) * 4 + _back[b + 2]
				var dist: int = _dcur + _wt[j]
				if draw_guide[i1] >= 0 and draw_guide[i1] <= dist:
					continue
				draw_guide[i1] = dist
				_draw_push(dist, i1)
		return did

	func _draw_push(cost: int, s: int) -> void:
		while _dh.size() <= cost:
			_dh.append(-1)
		_dn.append(s)
		_dx.append(_dh[cost])
		_dh[cost] = _dn.size() - 1
		_dleft += 1


## The walk from beside the station's platform to the nearest path
## (TrackBuilder._walkway), a few rows at a time: first which tiles of the
## window could take a path and which have one, then the breadth-first walk
## over that.
class Walk extends RefCounted:
	## A row of the window counts as this many nodes of a slice.
	const ROW_COST: int = 4

	var done: bool = false
	var result: Dictionary = {}
	var _w: World
	var _t: TrackRide
	var _lo: Vector2i
	var _size: Vector2i
	var _row: int = 0
	## Per cell of the window: 2 a path, 1 free for one, 0 neither.
	var _cells: PackedByteArray = PackedByteArray()

	func _init(park: Park, t: TrackRide) -> void:
		_w = park.world
		_t = t
		var reach: int = TrackBuilder.CLOSE_WALK_REACH
		var fwd: Vector2i = World.DIRS[t.station_dir]
		var a: Vector2i = t.station_tile
		var b: Vector2i = t.station_tile + fwd * (t.station_length - 1)
		_lo = Vector2i(mini(a.x, b.x), mini(a.y, b.y)) - Vector2i(reach + 2, reach + 2)
		_size = Vector2i(absi(a.x - b.x), absi(a.y - b.y)) + Vector2i(2 * reach + 5, 2 * reach + 5)
		_cells.resize(_size.x * _size.y)

	## Does up to rows rows of the window, or the walk once they are done
	## (it counts as one). Returns how many it did.
	func step(rows: int) -> int:
		var did: int = 0
		while not done and did < rows:
			did += 1
			if _row < _size.y:
				for x: int in _size.x:
					var tile: Vector2i = _lo + Vector2i(x, _row)
					var c: int = 0
					if _w.in_map(tile) and not _w.paths.ids_at(tile).is_empty():
						c = 2
					elif TrackBuilder._walkable(_w, tile):
						c = 1
					_cells[_row * _size.x + x] = c
				_row += 1
				continue
			result = _walk()
			done = true
		return did

	func _walk() -> Dictionary:
		var t: TrackRide = _t
		var fwd: Vector2i = World.DIRS[t.station_dir]
		var side: Vector2i = World.DIRS[(t.station_dir + 1) % 4]
		var size: Vector2i = _size
		var lo: Vector2i = _lo
		# Per cell: -2 not seen, -3 blocked, -1 a start, else the cell it was
		# reached from.
		var prev: PackedInt32Array = PackedInt32Array()
		prev.resize(size.x * size.y)
		prev.fill(-2)
		var dist: PackedInt32Array = PackedInt32Array()
		dist.resize(size.x * size.y)
		var queue: PackedInt32Array = PackedInt32Array()
		for s: int in [1, -1]:
			for i: int in t.station_length:
				var tile: Vector2i = t.station_tile + fwd * i + side * s
				var cell: int = (tile.y - lo.y) * size.x + tile.x - lo.x
				if prev[cell] != -2:
					continue
				if _cells[cell] == 2:
					return {}
				prev[cell] = -1 if _cells[cell] == 1 else -3
				if prev[cell] == -1:
					queue.append(cell)
		var head: int = 0
		while head < queue.size():
			var cell: int = queue[head]
			head += 1
			if dist[cell] >= TrackBuilder.CLOSE_WALK_REACH:
				continue
			var tile: Vector2i = lo + Vector2i(cell % size.x, cell / size.x)
			for k: int in 4:
				var next: Vector2i = tile + World.DIRS[k]
				var n: int = (next.y - lo.y) * size.x + next.x - lo.x
				if prev[n] != -2:
					continue
				if _cells[n] == 2:
					var out: Dictionary = {}
					var at: int = cell
					while at >= 0:
						out[lo + Vector2i(at % size.x, at / size.x)] = true
						at = prev[at]
					return out
				if _cells[n] != 1:
					prev[n] = -3
					continue
				prev[n] = cell
				dist[n] = dist[cell] + 1
				queue.append(n)
		return {}


## One best-first search from the front end to the start of the track behind
## the station, looking at no more than budget nodes, run in slices (run()).
## gentle: banked curves and the long slope ends may be used, forces at the
## speed the train will have there are weighed (TrackBuilder.CLOSE_LIMITS),
## and the train must come into the station slowly enough; strict: a piece
## past the hard limits is never taken; trims: trim brakes may be used;
## tails: the way may stop up to TAIL_MAX tiles short of the station, in line
## with it, and brake there (TrackBuilder.CLOSE_FINAL_BRAKE). tail: the way
## stops that many tiles short, in line with the station, and those tiles
## must be clear for straights (the caller adds them as brakes); shared must
## be built for that tail. all_ways: a way into a place at the same cost as
## one already on the list is kept too.
## Built for speed, since a closing looks at thousands of nodes: what each
## move does is worked out once (the _m and _md arrays), a node's clearance
## boxes are its piece's shape moved to where it starts (Shared.shape), and
## the train's speed is worked out here the way TrackBuilder._after does it,
## number for number, so the same track gives the same way.
class Search extends RefCounted:
	enum {RUNNING, FOUND, EMPTY}
	## Ints per clearance box in _bx and the shapes: x, y, low, high, rail
	## (as in TrackSegment.boxes_for).
	const BOX: int = 5
	## The best cost into a place when none is known (see _best).
	const NONE: int = 1 << 40
	## The list keeps one stack of nodes per cost, as TrackBuilder._push.
	const COSTS: int = 256
	## TrackBuilder._key times 16, by its parts: the key of a place is x + 2048
	## times KEY_X, plus y + 2048 times KEY_Y, plus height + 256 times KEY_Z,
	## plus the heading times KEY_DIR, plus slope + 4 times 128, plus bank + 4
	## times 16.
	const KEY_X: int = 1 << 33
	const KEY_Y: int = 1 << 21
	const KEY_DIR: int = 1 << 19
	const KEY_Z: int = 1024
	## In a drawn search, the way the last curve turned, plus 1, times KEY_TURN
	## is part of the key too: what the next curve costs depends on it.
	const KEY_TURN: int = 1 << 45

	var status: int = RUNNING
	var found: PackedStringArray = PackedStringArray()
	var popped: int = 0
	## EMPTY because the budget ran out, with nodes still on the list.
	var exhausted: bool = false
	## Places dropped because no way of at most max_pieces could reach the
	## goal from them: none when the end is near enough that the piece limit
	## never mattered.
	var far_cut: int = 0
	## How many times over the guide counts: 0 for the usual (CLOSE_GUIDE_WEIGHT
	## for a gentle search, 1 for a plain one). Set before the first run().
	var guide_weight: int = 0
	## A gentle search: sideways g a piece may push riders with at no cost
	## (TrackCloser.LEAN_STEP). Set before the first run().
	var free_lat: float = 9.0
	## A drawn search (TrackCloser.drawn): curves and climbs cost more
	## (DRAWN_TURN, DRAWN_FLIP, DRAWN_CLIMB). Set before the first run().
	var drawn: bool = false

	var _park: Park
	var _world: World
	var _id: int
	var _t: TrackRide
	var _walk: Dictionary
	var _walk_any: bool = false
	var _gentle: bool
	var _strict: bool
	var _tails: bool
	var _all_ways: bool
	var _budget: int
	var _max_pieces: int
	var _goal_tile: Vector2i
	var _goal_dir: int
	var _goal_z: int
	var _goal_slope: int
	var _goal_bank: int
	var _above: float
	var _below: float
	var _hang: bool
	var _tail: int = 0
	## The boxes of the tail's straights (BOX ints each), and the tiles they
	## cover.
	var _tail_bx: PackedInt32Array = PackedInt32Array()
	## Walls (TrackArea.wall_between): whether the map has any edge pieces;
	## the boxes of the front end's piece and of the goal's piece, which the
	## first and the last piece of a way join; the boxes of one straight;
	## and the bands [from, to, ...] of the walls on each edge asked about, by
	## _edge_key, since the world does not change during a search.
	var _walls: bool = false
	var _front_bx: PackedInt32Array = PackedInt32Array()
	var _goal_bx: PackedInt32Array = PackedInt32Array()
	var _straight_n: int = 1
	var _bands: Dictionary = {}
	var _tail_rect: Vector4i = Vector4i(1, 1, 0, 0)
	## Per tail length k (index k): the boxes of k straights in line before
	## the station, and the tiles they cover.
	var _tails_bx: Array[PackedInt32Array] = []
	var _tails_rect: Array[Vector4i] = []
	var _safe2: float = 1.0e12
	var _moves: Array[TrackPiece] = []
	var _mods: PackedStringArray = PackedStringArray()
	## The moves (indexes, in order) by the slope and bank they start with.
	var _by_in: Dictionary = {}
	var _straight: TrackPiece
	var _lo: Vector2i
	var _w: int
	var _h: int
	var _guide: PackedInt32Array
	## Shared.draw_guide, when the window worked it out; else empty.
	var _dguide: PackedInt32Array = PackedInt32Array()
	var _limit: float
	var _span: int
	var _climbs: PackedInt32Array
	var _step_z: int = 1
	var _keep: Dictionary = {}
	var _own: Dictionary = {}
	var _seen: Dictionary = {}
	## Per tile of the window: what Shared.cells and Shared.tops say.
	var _cells: PackedByteArray = PackedByteArray()
	var _tops: PackedInt32Array = PackedInt32Array()
	var _map_w: int = 0
	var _map_h: int = 0
	var _best: Dictionary = {}
	## Brakes a goal node's way ends with (see tails): node -> [tiles, brakes].
	var _tail_of: Dictionary = {}
	var _pending: Array[PackedStringArray] = []
	## The train, for the coaster's case of TrackBuilder._after: true when it
	## coasts (no drive), its friction and drag, the chain's speed squared,
	## half its length.
	var _coast: bool = true
	var _fric: float = 0.0
	var _drag: float = 0.0
	var _lift2: float = 0.0
	var _half: float = 0.0
	## TrackBuilder.CLOSE_LIMITS as the checks read them.
	var _firm: Vector3
	var _hard: Vector3
	## Per move: 1 a trim brake, 2 the chain, else 0; the height it climbs and
	## GRAVITY times that; its length, top and bottom; the slope and bank it
	## ends with; how much a splash pool keeps of the speed squared, -1.0 for
	## any other piece.
	var _m_kind: PackedInt32Array = PackedInt32Array()
	var _m_rise: PackedInt32Array = PackedInt32Array()
	var _m_grav: PackedFloat64Array = PackedFloat64Array()
	var _m_len: PackedFloat64Array = PackedFloat64Array()
	var _m_top: PackedFloat64Array = PackedFloat64Array()
	var _m_bot: PackedFloat64Array = PackedFloat64Array()
	var _m_sout: PackedInt32Array = PackedInt32Array()
	var _m_bout: PackedInt32Array = PackedInt32Array()
	var _m_pool: PackedFloat64Array = PackedFloat64Array()
	## Per move: 1 for a level piece with no modifier or a trim brake, along
	## which the block brakes' drive tyres reach (TrackRide.end_carry), else 0.
	var _m_level: PackedByteArray = PackedByteArray()
	## Per move: the way a flat curve turns (-1 left, 1 right), else 0; and
	## the same for the last piece of the track, before the first move.
	var _m_hand: PackedInt32Array = PackedInt32Array()
	var _root_hand: int = 0
	## Per move: the way it turns (-1 left, 1 right), 0 when it does not; and
	## what a drawn search counts for it past one piece (TrackCloser.DRAWN_TURN).
	var _m_turn: PackedInt32Array = PackedInt32Array()
	var _m_draw: PackedInt32Array = PackedInt32Array()
	## Per move: for a leaning curve, the move of the flat curve of its size
	## and hand (-1 when there is none); -2 for any other piece.
	var _m_flat: PackedInt32Array = PackedInt32Array()
	## Per move and heading (m * 4 + dir): the step to the tile it ends on,
	## the heading it ends with, where its boxes start in _shp and how many
	## there are, and the tiles they cover from the start (4 each).
	var _md_dx: PackedInt32Array = PackedInt32Array()
	var _md_dy: PackedInt32Array = PackedInt32Array()
	var _md_out: PackedInt32Array = PackedInt32Array()
	var _md_at: PackedInt32Array = PackedInt32Array()
	var _md_n: PackedInt32Array = PackedInt32Array()
	var _md_rect: PackedInt32Array = PackedInt32Array()
	var _shp: PackedInt32Array = PackedInt32Array()
	## Per move and heading: the key of where it ends, less the key of the
	## node it starts from (see KEY_X).
	var _md_key: PackedInt64Array = PackedInt64Array()
	## The key of the goal (see KEY_X).
	var _goal_key: int = 0
	## Per height a piece ends at: the slope pieces it takes at least from
	## there to the goal's height.
	var _z_steps: PackedInt32Array = PackedInt32Array()
	var _no_moves: PackedInt32Array = PackedInt32Array()
	## The forces of each move at each whole speed (TrackPiece.forces), by
	## m * TrackPiece.FORCE_SPEEDS + speed, as asked; x below 0 until then.
	var _fc: PackedVector3Array = PackedVector3Array()
	## The list: per cost the newest entry (-1 for none), and per entry its
	## node and the entry pushed before it at that cost. _low: no entry below.
	var _head: PackedInt32Array = PackedInt32Array()
	var _e_node: PackedInt32Array = PackedInt32Array()
	var _e_next: PackedInt32Array = PackedInt32Array()
	var _low: int = COSTS
	var n_x: PackedInt32Array = PackedInt32Array()
	var n_y: PackedInt32Array = PackedInt32Array()
	var n_dir: PackedInt32Array = PackedInt32Array()
	var n_z: PackedInt32Array = PackedInt32Array()
	var n_slope: PackedInt32Array = PackedInt32Array()
	var n_bank: PackedInt32Array = PackedInt32Array()
	var n_parent: PackedInt32Array = PackedInt32Array()
	var n_move: PackedInt32Array = PackedInt32Array()
	var n_g: PackedInt32Array = PackedInt32Array()
	var n_n: PackedInt32Array = PackedInt32Array()
	var n_est: PackedInt32Array = PackedInt32Array()
	## Per node: est by what a drawn search pays (_dguide), else est.
	var n_dest: PackedInt32Array = PackedInt32Array()
	var n_v2: PackedFloat64Array = PackedFloat64Array()
	var n_pend: PackedFloat64Array = PackedFloat64Array()
	var n_t2: PackedFloat64Array = PackedFloat64Array()
	var n_since: PackedFloat64Array = PackedFloat64Array()
	## Per node: the speed squared the block brakes' drive tyres keep the
	## train at there, 0 off their stretch.
	var n_carry: PackedFloat64Array = PackedFloat64Array()
	var n_top: PackedFloat64Array = PackedFloat64Array()
	var n_bottom: PackedFloat64Array = PackedFloat64Array()
	## Per node: the way the last curve of its way turns (_m_turn), 0 before
	## the first.
	var n_turn: PackedInt32Array = PackedInt32Array()
	## 0 boxes not made, 1 made, 2 a way to the goal waiting on the list.
	var n_ready: PackedByteArray = PackedByteArray()
	## Per node: its row in the r_ arrays once its boxes are made, else -1.
	var n_ri: PackedInt32Array = PackedInt32Array()
	## Per node with boxes: where they start in _bx, how many, and the tiles
	## they cover (x0, y0, x1, y1).
	var r_b0: PackedInt32Array = PackedInt32Array()
	var r_bn: PackedInt32Array = PackedInt32Array()
	var r_rect: PackedInt32Array = PackedInt32Array()
	## Per node with boxes: the tile bits of its boxes, of those and all the
	## boxes back to the front end (see _clear), and which of its boxes run
	## low (_low_bits).
	var r_mask: PackedInt64Array = PackedInt64Array()
	var r_cmask: PackedInt64Array = PackedInt64Array()
	var r_lows: PackedInt32Array = PackedInt32Array()
	var _bx: PackedInt32Array = PackedInt32Array()

	## track: the ride's track, or a planning copy of it with the same pieces
	## to work the train's speed out on (TrackCloser.lifted_copy).
	func _init(park: Park, r: Ride, shared: Shared, gentle: bool, strict: bool, trims: bool, tails: bool, tail: int, max_pieces: int, all_ways: bool, budget: int, track: TrackRide = null) -> void:
		_park = park
		_world = park.world
		_id = r.id
		_t = track if track != null else r.track
		_gentle = gentle
		_strict = strict
		_all_ways = all_ways
		_budget = budget
		_max_pieces = max_pieces
		_tail = tail
		if not _setup(r.def, shared, trims, tails):
			status = EMPTY

	## Lets a way be as long as the guide says the way home is from the open
	## end, and TrackCloser.FAR_SLACK pieces more, up to most pieces, where
	## that is more than the search's own limit: the last look from an end far
	## from the station, where the usual limit drops every place. Before the
	## first run().
	func stretch(most: int) -> void:
		if n_est.is_empty():
			return
		_max_pieces = clampi(n_est[0] + TrackCloser.FAR_SLACK, _max_pieces, maxi(most, _max_pieces))

	## More nodes for a search that ran out of budget: it goes on from where
	## it stopped.
	func more(n: int) -> void:
		_budget += maxi(0, n)
		if status == EMPTY and exhausted and popped < _budget:
			status = RUNNING
			exhausted = false

	func _setup(d: RideDef, shared: Shared, trims: bool, tails: bool) -> bool:
		var t: TrackRide = _t
		var start: Dictionary = t.end_state(true)
		var goal_seg: TrackSegment = t.segments[t.front_count + 1] if t.back_count > 0 else t.segments[0]
		_goal_tile = goal_seg.tile_in
		_goal_dir = goal_seg.dir_in
		_goal_z = goal_seg.z_in
		_goal_slope = goal_seg.slope_in
		_goal_bank = goal_seg.bank_in
		var start_slope: int = int(start["slope"])
		var start_bank: int = int(start["bank"])
		_above = t.clearance_above()
		_below = t.clearance_below()
		_hang = t.hangs()
		_straight = TrackCatalog.piece("straight")
		_walls = _world.has_edge_pieces()
		if _walls:
			_front_bx = _flat(t.last_segment(true).boxes if t.front_count > 0 else t.segments[0].boxes)
			_goal_bx = _flat(goal_seg.boxes)
			_straight_n = maxi(1, TrackSegment.boxes_for(_straight, _goal_tile, _goal_dir, _goal_z, _above, _below, _hang).size())
		if _tail > 0:
			if _goal_slope != 0 or _goal_bank != 0:
				return false
			_goal_tile -= World.DIRS[_goal_dir] * _tail
			var boxes: Array = []
			for i: int in _tail:
				boxes.append_array(TrackSegment.boxes_for(_straight, _goal_tile + World.DIRS[_goal_dir] * i, _goal_dir, _goal_z, _above, _below, _hang))
			_tail_bx = _flat(boxes)
			_tail_rect = TrackBuilder._rect(boxes)
		if shared.goal_tile != _goal_tile or shared.goal_dir != _goal_dir:
			return false
		# When the way ends at the station, the train must stop on the platform.
		if _gentle and t.back_count == 0:
			_safe2 = TrackBuilder._safe_arrival2(t)
		_tails = tails and t.back_count == 0 and _tail == 0 and _goal_slope == 0 and _goal_bank == 0
		if _tails:
			# The boxes of k straights in line before the station, for each k.
			var acc: Array = []
			_tails_bx.append(PackedInt32Array())
			_tails_rect.append(Vector4i(1, 1, 0, 0))
			for k: int in range(1, TrackCloser.TAIL_MAX + 1):
				acc = acc.duplicate()
				acc.append_array(TrackSegment.boxes_for(_straight, _goal_tile - World.DIRS[_goal_dir] * k, _goal_dir, _goal_z, _above, _below, _hang))
				_tails_bx.append(_flat(acc))
				_tails_rect.append(TrackBuilder._rect(acc))
		# The moves.
		var ids: PackedStringArray = piece_ids(_gentle, start_slope, start_bank, _goal_slope, _goal_bank, not trims)
		var chain: bool = TrackBuilder.family_state(_park, d, "chain_lift") == "ok"
		for id: String in ids:
			var p: TrackPiece = TrackCatalog.piece(id)
			if p == null or not TrackBuilder.climb_allowed(d, p, true):
				continue
			# Boats climb only on a lift: their climbing pieces carry the chain.
			var mod: String = ""
			if t.drive == "current" and (p.slope_in > 0 or p.slope_out > 0):
				if not chain or not TrackBuilder.modifier_fits(d, p, true, "lift"):
					continue
				mod = "lift"
			if TrackBuilder.piece_allowed(_park, d, p):
				_moves.append(p)
				_mods.append(mod)
		if trims and _gentle and TrackBuilder.family_state(_park, d, "brakes") == "ok" and not _moves.is_empty() and _moves[0].id == "straight":
			_moves.append(_moves[0])
			_mods.append("brake")
		# A climb on the chain, where the train is too slow for it (see
		# LIFT_COST). Boats have the chain on every climb already.
		if _gentle and t.drive == "" and chain:
			for m: int in _moves.size():
				var p: TrackPiece = _moves[m]
				if _mods[m] == "" and (p.slope_in > 0 or p.slope_out > 0) and TrackBuilder.modifier_fits(d, p, true, "lift"):
					_moves.append(p)
					_mods.append("lift")
		if _moves.is_empty():
			return false
		for m: int in _moves.size():
			var in_key: int = _moves[m].slope_in * 16 + _moves[m].bank_in
			var list: PackedInt32Array = _by_in.get(in_key, PackedInt32Array())
			list.append(m)
			_by_in[in_key] = list
		_lo = shared.lo
		_w = shared.w
		_h = shared.h
		_guide = shared.guide
		_dguide = shared.draw_guide if shared.drawn else PackedInt32Array()
		_keep = shared.keep
		_own = shared.own
		_seen = shared.seen
		_walk = shared.walk
		_walk_any = not _walk.is_empty()
		_cells = shared.cells
		_tops = shared.tops
		_map_w = _world.width
		_map_h = _world.height
		var st: Vector2i = start["tile"]
		if not shared.reaches(st, int(start["dir"])):
			# No way to the goal on the map, even on the flat: stop at once.
			return false
		_limit = TrackArea._f(d.track, "max_height", 1000.0)
		_span = mini(World.MAX_HEIGHT, ceili(_limit) + 16)
		_climbs = shared.climbs_for(_moves, _span, _goal_slope)
		var root_vert: int = TrackBuilder._vert(_climbs, _span, int(start["z"]) - _goal_z, start_slope)
		if root_vert == -1:
			# The pieces it may use can never bring it to the station's height.
			return false
		for p: TrackPiece in _moves:
			_step_z = maxi(_step_z, absi(p.rise))
		_tables(shared)
		_root_hand = flat_hand(TrackCatalog.piece(t.segments[t.front_count].piece))
		var root: Vector4 = TrackBuilder._start_state(t)
		var root_est: int = TrackBuilder._estimate(_guide, _lo, _w, _h, st.x, st.y, int(start["dir"]), int(start["z"]) - _goal_z, start_slope - _goal_slope, start_bank - _goal_bank, root_vert)
		var carry: float = t.end_carry()
		_add(st.x, st.y, int(start["dir"]), int(start["z"]), start_slope, start_bank, -1, -1, 0, 0, root_est, root, t.top(), t.bottom(), 1, carry * carry)
		_push(root_est, 0)
		return true

	## For each leaning curve among the moves, the move of the flat curve of
	## its size and hand (_m_flat).
	func _flat_moves() -> void:
		var flat_of: Dictionary = {}
		for m: int in _moves.size():
			var p: TrackPiece = _moves[m]
			if _mods[m] == "" and p.family == "curve_" + p.size and p.bank_in == 0 and p.bank_out == 0 and p.slope_in == 0 and p.slope_out == 0:
				flat_of[p.id] = m
		_m_flat.resize(_moves.size())
		for m: int in _moves.size():
			var p: TrackPiece = _moves[m]
			_m_flat[m] = int(flat_of.get("curve_%s_%s" % [p.size, "l" if p.hand < 0 else "r"], -1)) if p.family == "lean_curve" else -2

	## The way a curve that enters and leaves level turns, -1 left or 1
	## right: a flat curve, or a leaning one. 0 for any other piece.
	static func flat_hand(p: TrackPiece) -> int:
		if p == null or p.turn == 0 or p.bank_in != 0 or p.bank_out != 0 or p.element != "":
			return 0
		return p.hand

	## The pieces a search may use, in order, before the ride's own rules: a
	## gentle search more of them. start_*: the open end; goal_*: the goal.
	static func piece_ids(gentle: bool, start_slope: int, start_bank: int, goal_slope: int, goal_bank: int, lean: bool = true) -> PackedStringArray:
		var ids: PackedStringArray = ["straight", "slope_0_1", "slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_0"]
		# The long slope ends make more heights reachable without a hump: a
		# gentle way may use them.
		if gentle:
			ids.append_array(["slope_0_1_long", "slope_1_0_long", "slope_0_m1_long", "slope_m1_0_long"])
		if absi(start_slope) == 2 or absi(goal_slope) == 2:
			ids.append_array(["slope_1_2", "slope_2_2", "slope_2_1", "slope_m1_m2", "slope_m2_m2", "slope_m2_m1"])
		if gentle or start_bank != 0 or goal_bank != 0:
			ids.append_array(["bank_0_r1", "bank_r1_0", "bank_r1_r2", "bank_r2_r1", "bank_0_l1", "bank_l1_0", "bank_l1_l2", "bank_l2_l1"])
		# Among ways of the same cost the last move is tried first: large curves.
		for size: String in ["small", "medium", "large"]:
			ids.append_array(["curve_%s_l" % size, "curve_%s_r" % size])
			if gentle:
				ids.append_array(["curve_%s_l_b1" % size, "curve_%s_r_b1" % size, "curve_%s_l_b2" % size, "curve_%s_r_b2" % size])
		# A gentle way may lean a curve inside its own tiles, where the train
		# is fast (see _expand). Not the trim brake search (lean false): its
		# wider list made it run out of nodes before the way it finds without.
		if gentle and lean:
			for size: String in ["small", "medium", "large"]:
				for level: int in [1, 2]:
					ids.append_array(["lean_curve_%s_l_b%d" % [size, level], "lean_curve_%s_r_b%d" % [size, level]])
		return ids

	## What each move does, worked out once: see the _m and _md arrays.
	func _tables(shared: Shared) -> void:
		_flat_moves()
		_goal_key = (_goal_tile.x + 2048) * KEY_X + (_goal_tile.y + 2048) * KEY_Y + _goal_dir * KEY_DIR + (_goal_z + 256) * KEY_Z + (_goal_slope + 4) * 128 + (_goal_bank + 4) * 16
		for oz: int in World.MAX_HEIGHT + 1:
			_z_steps.append(ceili(absi(oz - _goal_z) / float(_step_z)))
		_coast = _t.drive == ""
		_fric = _t.friction
		_drag = _t.drag
		_lift2 = _t.lift_speed * _t.lift_speed
		_half = 0.5 * _t.train_length()
		_firm = TrackBuilder.CLOSE_LIMITS[0]
		_hard = TrackBuilder.CLOSE_LIMITS[1]
		_head.resize(COSTS)
		_head.fill(-1)
		_fc.resize(_moves.size() * TrackPiece.FORCE_SPEEDS)
		_fc.fill(Vector3(-1.0, 0.0, 0.0))
		for m: int in _moves.size():
			var p: TrackPiece = _moves[m]
			_m_kind.append(1 if _mods[m] == "brake" else (2 if _mods[m] == "lift" else 0))
			_m_rise.append(p.rise)
			_m_grav.append(TrackRide.GRAVITY * p.rise)
			_m_len.append(p.length)
			_m_top.append(p.top)
			_m_bot.append(p.bottom)
			_m_sout.append(p.slope_out)
			_m_bout.append(p.bank_out)
			_m_pool.append(exp(-2.0 * TrackRide.SPLASH_HULL * p.length) if p.family == "splash_pool" else -1.0)
			_m_level.append(1 if _m_kind[m] != 2 and TrackRide.level_piece(p) else 0)
			_m_hand.append(flat_hand(p))
			_m_turn.append(p.hand if p.turn != 0 else 0)
			_m_draw.append(maxi(0, roundi(p.length / World.TILE) - 1) + (TrackCloser.DRAWN_TURN if p.turn != 0 else 0) + (TrackCloser.DRAWN_CLIMB if p.rise > 0 else 0))
			var shape: Array = shared.shape(p, _above, _below, _hang)
			for dir: int in 4:
				var fwd: Vector2i = World.DIRS[dir]
				var right: Vector2i = World.DIRS[(dir + 1) % 4]
				_md_dx.append(fwd.x * p.next_tile.x + right.x * p.next_tile.y)
				_md_dy.append(fwd.y * p.next_tile.x + right.y * p.next_tile.y)
				_md_out.append((dir + p.turn) % 4)
				var flat: PackedInt32Array = shape[dir]
				_md_at.append(_shp.size())
				_md_n.append(flat.size() / BOX)
				var rect: Vector4i = Vector4i(1, 1, 0, 0)
				var i: int = 0
				while i < flat.size():
					var x: int = flat[i]
					var y: int = flat[i + 1]
					if rect.x > rect.z:
						rect = Vector4i(x, y, x, y)
					else:
						rect = Vector4i(mini(rect.x, x), mini(rect.y, y), maxi(rect.z, x), maxi(rect.w, y))
					i += BOX
				_md_rect.append_array([rect.x, rect.y, rect.z, rect.w])
				_shp.append_array(flat)
				_md_key.append(_md_dx[_md_dx.size() - 1] * KEY_X + _md_dy[_md_dy.size() - 1] * KEY_Y + _md_out[_md_out.size() - 1] * KEY_DIR + p.rise * KEY_Z + (p.slope_out + 4) * 128 + (p.bank_out + 4) * 16)

	## Boxes from TrackSegment.boxes_for as BOX ints each.
	static func _flat(boxes: Array) -> PackedInt32Array:
		var out: PackedInt32Array = PackedInt32Array()
		for box: Variant in boxes:
			var b: Array = box
			for k: int in BOX:
				out.append(int(b[k]))
		return out

	func _add(x: int, y: int, dir: int, z: int, slope: int, bank: int, parent: int, move: int, g: int, n: int, est: int, state: Vector4, top: float, bottom: float, ready: int, carry2: float = 0.0) -> int:
		n_x.append(x)
		n_y.append(y)
		n_dir.append(dir)
		n_z.append(z)
		n_slope.append(slope)
		n_bank.append(bank)
		n_parent.append(parent)
		n_move.append(move)
		n_g.append(g)
		n_n.append(n)
		n_est.append(est)
		n_dest.append(est)
		n_v2.append(maxf(0.0, state.x))
		n_pend.append(state.y)
		n_t2.append(state.z)
		n_since.append(state.w)
		n_carry.append(carry2)
		n_top.append(top)
		n_bottom.append(bottom)
		n_ready.append(ready)
		n_ri.append(-1)
		n_turn.append(0)
		return n_x.size() - 1

	## On the list at this cost (as TrackBuilder._push): newest first.
	func _push(f: int, node: int) -> void:
		var at: int = clampi(f, 0, COSTS - 1)
		_e_node.append(node)
		_e_next.append(_head[at])
		_head[at] = _e_node.size() - 1
		if at < _low:
			_low = at

	## Off the list, lowest cost first, newest first at a cost (as
	## TrackBuilder._pop); -1 when it is empty.
	func _pop() -> int:
		while _low < COSTS and _head[_low] < 0:
			_low += 1
		if _low >= COSTS:
			return -1
		var e: int = _head[_low]
		_head[_low] = _e_next[e]
		return _e_node[e]

	## Looks at up to n more nodes. Returns how many it looked at; status
	## says whether it is still running, found a way (found), or is done.
	func run(n: int) -> int:
		if status == EMPTY:
			return 0
		status = RUNNING
		if not _pending.is_empty():
			found = _pending.pop_front()
			status = FOUND
			return 0
		var used: int = 0
		while used < n:
			if popped >= _budget:
				status = EMPTY
				exhausted = true
				return used
			var node: int = _pop()
			if node < 0:
				status = EMPTY
				return used
			popped += 1
			used += 1
			if n_ready[node] == 2:
				found = _way(node)
				status = FOUND
				return used
			if n_ready[node] == 0:
				var lows: int = _make_ready(node)
				n_ready[node] = 1
				# A low piece near a path costs more, one across the walk to the
				# paths far more, and in a drawn search one in the ground, most
				# at a tunnel's mouth (UNDER_COST, UNDER_ON_COST): back on the
				# list at its cost.
				var more_cost: int = (TrackBuilder.CLOSE_NEAR_COST if (lows & 1) != 0 else 0) + (TrackBuilder.CLOSE_WALL_COST if (lows & 2) != 0 else 0)
				if (lows & 4) != 0:
					var par: int = n_parent[node]
					var inside: bool = par > 0 and n_ri[par] >= 0 and (r_lows[n_ri[par]] & 4) != 0
					more_cost += TrackCloser.UNDER_ON_COST if inside else TrackCloser.UNDER_COST
				if more_cost > 0:
					n_g[node] += more_cost
					_push(n_g[node] + n_dest[node] * (TrackBuilder.CLOSE_GUIDE_WEIGHT if _gentle else 1), node)
					continue
			# Clearance is checked when a node comes off the list.
			if node > 0 and not _node_clear(node):
				continue
			if n_n[node] >= _max_pieces:
				far_cut += 1
				continue
			_expand(node)
			if not _pending.is_empty():
				found = _pending.pop_front()
				status = FOUND
				return used
		return used

	## Makes a node's clearance boxes, its piece's shape at its parent's end,
	## the tiles they cover, and their tile bits (see _clear). Returns which
	## of them run low (see _low_bits), plus 4 where the park allows
	## underground building when one goes into the ground (UNDER_COST).
	func _make_ready(node: int) -> int:
		var par: int = n_parent[node]
		var md: int = n_move[node] * 4 + n_dir[par]
		var a: int = _md_at[md]
		var count: int = _md_n[md]
		var bx: int = n_x[par]
		var by: int = n_y[par]
		var bz: int = n_z[par]
		n_ri[node] = r_b0.size()
		r_b0.append(_bx.size())
		r_bn.append(count)
		var lows: int = 0
		var mask: int = 0
		var ground: bool = _world.underground
		for k: int in count:
			var o: int = a + k * BOX
			var x: int = bx + _shp[o]
			var y: int = by + _shp[o + 1]
			var low: int = bz + _shp[o + 2]
			var rail: int = bz + _shp[o + 4]
			_bx.append(x)
			_bx.append(y)
			_bx.append(low)
			_bx.append(bz + _shp[o + 3])
			_bx.append(rail)
			mask |= 1 << ((x & 7) | ((y & 7) << 3))
			if ground and rail < _top(x, y):
				lows |= 4
			var cx: int = x - _lo.x
			var cy: int = y - _lo.y
			if cx >= 0 and cy >= 0 and cx < _w and cy < _h:
				if (_cells[cy * _w + cx] & (Shared.CELL_KEEP | Shared.CELL_WALK)) == 0:
					continue
			lows |= _low_bits(x, y, low, rail)
		var q: int = md * 4
		if count == 0:
			r_rect.append_array([1, 1, 0, 0])
		else:
			r_rect.append(bx + _md_rect[q])
			r_rect.append(by + _md_rect[q + 1])
			r_rect.append(bx + _md_rect[q + 2])
			r_rect.append(by + _md_rect[q + 3])
		r_mask.append(mask)
		r_cmask.append(mask | r_cmask[n_ri[par]] if par > 0 else mask)
		r_lows.append(lows)
		return lows

	## The highest corner of a tile, from the window's table where it can.
	func _top(x: int, y: int) -> int:
		var cx: int = x - _lo.x
		var cy: int = y - _lo.y
		if cx >= 0 and cy >= 0 and cx < _w and cy < _h:
			return _tops[cy * _w + cx]
		return _world.tile_top(Vector2i(x, y))

	## Whether one box runs low: 1 over a tile to keep clear (as
	## TrackBuilder._near), 2 over the walk to the paths, low enough to block
	## a path there (as TrackBuilder._walls); both bits when both.
	func _low_bits(x: int, y: int, low: int, rail: int) -> int:
		var cx: int = x - _lo.x
		var cy: int = y - _lo.y
		var keep: bool = false
		var walk: bool = false
		var top: int = 0
		if cx >= 0 and cy >= 0 and cx < _w and cy < _h:
			var c: int = _cells[cy * _w + cx]
			if (c & (Shared.CELL_KEEP | Shared.CELL_WALK)) == 0:
				return 0
			keep = (c & Shared.CELL_KEEP) != 0
			walk = (c & Shared.CELL_WALK) != 0
			top = _tops[cy * _w + cx]
		else:
			var tile: Vector2i = Vector2i(x, y)
			keep = _keep.has(tile)
			walk = _walk_any and _walk.has(tile)
			if not keep and not walk:
				return 0
			top = _world.tile_top(tile)
		var out: int = 0
		if keep and rail < top + TrackBuilder.CLOSE_NEAR_HEIGHT:
			out |= 1
		if walk and low < top + PathNode.CLEARANCE:
			out |= 2
		return out

	## _low_bits of a list of boxes, all together.
	func _lows(src: PackedInt32Array, b0: int, count: int) -> int:
		var out: int = 0
		for k: int in count:
			var o: int = b0 + k * BOX
			out |= _low_bits(src[o], src[o + 1], src[o + 2], src[o + 4])
		return out

	## True when a node's piece is clear (see _clear) and crosses no wall
	## with the piece before it (see _walled).
	func _node_clear(node: int) -> bool:
		var ri: int = n_ri[node]
		var q: int = ri * 4
		if not _clear(_bx, r_b0[ri], r_bn[ri], r_rect[q], r_rect[q + 1], r_rect[q + 2], r_rect[q + 3], n_parent[node]):
			return false
		if not _walls:
			return true
		var b0: int = r_b0[ri]
		var bn: int = r_bn[ri]
		if _walled(_bx, b0, bn, _bx, b0, bn, true):
			return false
		var par: int = n_parent[node]
		if par > 0:
			var pr: int = n_ri[par]
			return not _walled(_bx, b0, bn, _bx, r_b0[pr], r_bn[pr], false)
		return not _walled(_bx, b0, bn, _front_bx, 0, _front_bx.size() / BOX, false)

	## True when a way's last piece (node), with the straights of a tail
	## after it when it has one, crosses a wall: the node with the first
	## straight (or the goal's piece when no tail), the straights with each
	## other, and the last straight with the goal's piece. near_first: the
	## tail lists the straight nearest the goal first (a braking tail), else
	## last (the tail of a search that stops short of the station).
	func _goal_walled(node: int, tail: PackedInt32Array, near_first: bool) -> bool:
		if not _walls:
			return false
		var ri: int = n_ri[node]
		var b0: int = r_b0[ri]
		var bn: int = r_bn[ri]
		var gn: int = _goal_bx.size() / BOX
		var tn: int = tail.size() / BOX
		if tn == 0:
			return _walled(_bx, b0, bn, _goal_bx, 0, gn, false)
		var one: int = mini(_straight_n, tn)
		var at_node: int = (tn - one) if near_first else 0
		var at_goal: int = 0 if near_first else (tn - one)
		return _walled(_bx, b0, bn, tail, at_node * BOX, one, false) or _walled(tail, 0, tn, tail, 0, tn, true) \
				or _walled(tail, at_goal * BOX, one, _goal_bx, 0, gn, false)

	## True when a box of one list and a box of another (or two boxes of the
	## same list, when same) sit on neighbouring tiles with a wall between
	## them whose band meets both boxes: TrackArea.wall_between's rule.
	func _walled(a: PackedInt32Array, a0: int, an: int, b: PackedInt32Array, b0: int, bn: int, same: bool) -> bool:
		for i: int in an:
			var o: int = a0 + i * BOX
			var ax: int = a[o]
			var ay: int = a[o + 1]
			for j: int in range(i + 1 if same else 0, bn):
				var u: int = b0 + j * BOX
				var dx: int = b[u] - ax
				var dy: int = b[u + 1] - ay
				if absi(dx) + absi(dy) != 1:
					continue
				var bands: PackedInt32Array = _edge_bands(ax, ay, World.DIRS.find(Vector2i(dx, dy)))
				var k: int = 0
				while k < bands.size():
					var z0: int = bands[k]
					var z1: int = bands[k + 1]
					if z0 < a[o + 3] and a[o + 2] < z1 and z0 < b[u + 3] and b[u + 2] < z1:
						return true
					k += 2
		return false

	## The bands [from, to, ...] of the edge pieces that are not gates on one
	## side of a tile, asked of the world once a search.
	func _edge_bands(x: int, y: int, side: int) -> PackedInt32Array:
		var key: int = ((x + 2048) * 4096 + y + 2048) * 4 + side
		var known: Variant = _bands.get(key)
		if known != null:
			return known
		var out: PackedInt32Array = PackedInt32Array()
		for id: int in _world.edge_pieces(Vector2i(x, y), side):
			if id == 0:
				continue
			var item: Dictionary = _world.scenery_item(id)
			var def: SceneryDef = _park.defs.scenery_item(str(item.get("def", "")))
			if def != null and def.role == "gate":
				continue
			out.append(int(item.get("z", 0)))
			out.append(int(item.get("to", 0)))
		_bands[key] = out
		return out

	## True when these boxes are clear of the built track, of the pieces from
	## the node chain back to the front end, and of the world (as
	## TrackBuilder._node_clear). Two boxes on the same tile have the same
	## tile bit (x and y mod 8), and each node keeps the bits of its boxes
	## and of all the boxes back to the front end: where these boxes share no
	## bit with those, the rest of the way is skipped. The tiles a node covers
	## skip it the same way. seen keeps the world's answer for each box, since
	## many nodes cover the same places and the world does not change during
	## a search.
	func _clear(src: PackedInt32Array, b0: int, count: int, x0: int, y0: int, x1: int, y1: int, chain: int) -> bool:
		var mask: int = 0
		for k: int in count:
			var o: int = b0 + k * BOX
			var x: int = src[o]
			var y: int = src[o + 1]
			var to: int = src[o + 3]
			if src[o + 4] < 0 or to > World.MAX_BOX or x < 0 or y < 0 or x >= _map_w or y >= _map_h:
				return false
			mask |= 1 << ((x & 7) | ((y & 7) << 3))
			var cx: int = x - _lo.x
			var cy: int = y - _lo.y
			var mine: bool = false
			if cx >= 0 and cy >= 0 and cx < _w and cy < _h:
				mine = (_cells[cy * _w + cx] & Shared.CELL_OWN) != 0
			else:
				mine = _own.has(Vector2i(x, y))
			if not mine:
				continue
			var from: int = maxi(0, src[o + 2])
			var list: PackedInt32Array = _own[Vector2i(x, y)]
			var i: int = 0
			while i < list.size():
				if list[i] < to and from < list[i + 1]:
					return false
				i += 2
		var at: int = chain
		while at > 0:
			var ri: int = n_ri[at]
			if (mask & r_cmask[ri]) == 0:
				break
			var q: int = ri * 4
			if (mask & r_mask[ri]) != 0 and r_rect[q] <= x1 and x0 <= r_rect[q + 2] and r_rect[q + 1] <= y1 and y0 <= r_rect[q + 3]:
				var a0: int = r_b0[ri]
				var an: int = r_bn[ri]
				for k: int in count:
					var o: int = b0 + k * BOX
					var x: int = src[o]
					var y: int = src[o + 1]
					var from: int = maxi(0, src[o + 2])
					var to: int = src[o + 3]
					for j: int in an:
						var u: int = a0 + j * BOX
						if _bx[u] == x and _bx[u + 1] == y and maxi(0, _bx[u + 2]) < to and from < _bx[u + 3]:
							return false
			at = n_parent[at]
		for k: int in count:
			var o: int = b0 + k * BOX
			var x: int = src[o]
			var y: int = src[o + 1]
			var cx: int = x - _lo.x
			var cy: int = y - _lo.y
			var top: int = 0
			if cx >= 0 and cy >= 0 and cx < _w and cy < _h:
				top = _tops[cy * _w + cx]
			else:
				top = _world.tile_top(Vector2i(x, y))
			var low: int = maxi(0, src[o + 2])
			if src[o + 4] >= top:
				low = maxi(low, top)
			var key: int = (((x + 2048) * 4096 + y + 2048) * 512 + low) * 512 + src[o + 3]
			var known: Variant = _seen.get(key)
			if known == null:
				var clear: bool = _world.blocker(Vector2i(x, y), low, src[o + 3], World.EL_TRACK, _id).is_empty()
				_seen[key] = clear
				if not clear:
					return false
			elif not bool(known):
				return false
		return true

	## The next pieces from a node: each move that keeps under the height
	## limit, gets somewhere new or cheaper, and (gentle) is rideable at the
	## speed the train has there becomes a node on the list. The train's speed
	## is TrackBuilder._after and the forces TrackBuilder._felt, worked out
	## here number for number for a train with no drive.
	func _expand(node: int) -> void:
		var list: PackedInt32Array = _by_in.get(n_slope[node] * 16 + n_bank[node], _no_moves)
		var dir: int = n_dir[node]
		var x: int = n_x[node]
		var y: int = n_y[node]
		var z: int = n_z[node]
		var fz: float = float(z)
		var ng: int = n_g[node]
		var nn: int = n_n[node] + 1
		var v2: float = n_v2[node]
		var pend: float = n_pend[node]
		var t2: float = n_t2[node]
		var since: float = n_since[node]
		var carry: float = n_carry[node]
		var ntop: float = n_top[node]
		var nbottom: float = n_bottom[node]
		var gentle: bool = _gentle
		var coast: bool = _coast
		var plain_best: int = ng + (0 if _all_ways else 1)
		var gentle_off: int = 1 if _all_ways else 0
		var weight: int = guide_weight if guide_weight > 0 else (TrackBuilder.CLOSE_GUIDE_WEIGHT if gentle else 1)
		var pm: int = n_move[node]
		var last_hand: int = _m_hand[pm] if pm >= 0 else _root_hand
		var last_turn: int = n_turn[node]
		var drawing: bool = drawn
		# From an open end at or above the station's level, a climb from below
		# it is a dip the way does not need (DRAWN_DIP).
		var dip: bool = drawing and n_z[0] >= _goal_z
		var free: float = free_lat
		var limit: float = _limit + 0.01
		var fric: float = _fric
		var drag: float = _drag
		var half: float = _half
		var decel2: float = 2.0 * TrackRide.BRAKE_DECEL
		var slow2: float = TrackBuilder.CLOSE_BRAKE_SPEED * TrackBuilder.CLOSE_BRAKE_SPEED
		var min2: float = TrackBuilder.CLOSE_MIN_SPEED * TrackBuilder.CLOSE_MIN_SPEED
		var brake_min: float = slow2 + 1.0
		var lo_x: int = _lo.x
		var lo_y: int = _lo.y
		var w: int = _w
		var h: int = _h
		var span: int = _span
		var goal_slope: int = _goal_slope
		var goal_bank: int = _goal_bank
		var max_pieces: int = _max_pieces
		var base_key: int = (x + 2048) * KEY_X + (y + 2048) * KEY_Y + (z + 256) * KEY_Z
		for m: int in list:
			var out_z: int = z + _m_rise[m]
			var top: float = maxf(ntop, fz + _m_top[m])
			var bottom: float = minf(nbottom, fz + _m_bot[m])
			if top - bottom > limit or out_z < 0 or out_z > World.MAX_HEIGHT:
				continue
			var md: int = m * 4 + dir
			# TrackBuilder._key of where it ends, times 16 for the speed in a
			# gentle search.
			var key: int = base_key + _md_key[md]
			var place: int = key
			# A drawn way pays for its curves (DRAWN_TURN, DRAWN_FLIP).
			var extra: int = 0
			var turn_out: int = last_turn
			if drawing:
				var th: int = _m_turn[m]
				extra = _m_draw[m]
				if dip and _m_rise[m] > 0 and z < _goal_z:
					extra += TrackCloser.DRAWN_DIP
				if th != 0:
					if last_turn != 0 and th != last_turn:
						extra += TrackCloser.DRAWN_FLIP
					turn_out = th
				key += (turn_out + 1) * KEY_TURN
			# A plain search's cost is one more piece: no way into a place
			# that is already known at that cost or less.
			if not gentle and int(_best.get(key, NONE)) <= plain_best + extra:
				continue
			var kind: int = _m_kind[m]
			if kind == 1 and v2 <= brake_min:
				continue
			var after: Vector4
			if coast:
				var length: float = _m_len[m]
				var out: float = v2 - 2.0 * (_m_grav[m] + (fric + drag * v2) * length)
				if kind == 2:
					# The chain only on a climb the train would not get over by
					# itself (LIFT_COST).
					if out >= min2:
						continue
					out = maxf(out, _lift2)
				if _m_pool[m] >= 0.0:
					out *= _m_pool[m]
				if kind == 1:
					if out > slow2:
						out = maxf(slow2, out - decel2 * (length + minf(half, since)))
					after = Vector4(out, half, slow2, 0.0)
				else:
					var braked: float = minf(pend, length)
					if braked > 0.0 and out > t2:
						out = maxf(t2, out - decel2 * braked)
					var gone: float = 0.0
					if pend < length:
						gone = (since if pend <= 0.0 else 0.0) + length - braked
					after = Vector4(out, maxf(0.0, pend - length), t2, gone)
			else:
				after = TrackBuilder._after(_t, _moves[m], Vector4(v2, pend, t2, since), kind == 1, kind == 2)
			# The block brakes' drive tyres keep their speed along level pieces,
			# over a trim no faster than its set speed.
			var c_out: float = carry if _m_level[m] == 1 else 0.0
			var push: float = minf(c_out, slow2) if kind == 1 else c_out
			if after.x < push:
				after.x = push
			var v2_out: float = after.x
			var g: int = ng + 1 + extra
			if kind == 2 and coast:
				g += TrackCloser.LIFT_COST
			if gentle:
				# Never a climb the train cannot make. A firm push only when it
				# saves pieces; a hard one costs more by how hard it is, and a
				# strict search never takes it.
				if v2_out < min2:
					continue
				var check: float = v2
				if pend > 0.0 and check > t2:
					check = maxf(t2, check - 2.0 * TrackRide.BRAKE_DECEL * minf(pend, 0.25 * _m_len[m]))
				var speed: float = sqrt(maxf(check, v2_out)) * 1.05
				var fi: int = m * TrackPiece.FORCE_SPEEDS + clampi(ceili(absf(speed)), 0, TrackPiece.FORCE_SPEEDS - 1)
				var felt: Vector3 = _fc[fi]
				if felt.x < 0.0:
					felt = _moves[m].forces(speed)
					_fc[fi] = felt
				# A leaning curve only where its flat curve would push riders
				# sideways past LEAN_FREE: where the train is fast.
				var flat: int = _m_flat[m]
				if flat >= 0:
					var ffi: int = flat * TrackPiece.FORCE_SPEEDS + fi - m * TrackPiece.FORCE_SPEEDS
					var flat_felt: Vector3 = _fc[ffi]
					if flat_felt.x < 0.0:
						flat_felt = _moves[flat].forces(speed)
						_fc[ffi] = flat_felt
					if flat_felt.x <= TrackCloser.LEAN_FREE:
						continue
				var hard: float = maxf(0.0, felt.x - _hard.x) + maxf(0.0, felt.y - _hard.y) + maxf(0.0, _hard.z - felt.z)
				if _strict and hard > 0.0:
					continue
				if maxf(0.0, felt.x - _firm.x) + maxf(0.0, felt.y - _firm.y) + maxf(0.0, _firm.z - felt.z) > 0.0:
					g += TrackBuilder.CLOSE_FIRM_COST
				g += ceili(hard / TrackBuilder.CLOSE_HARD_STEP)
				# Sideways past what the rest of the ride pushes, and a flat
				# curve thrown the other way at once, cost more (LEAN_STEP,
				# ZIGZAG_COST).
				if felt.x > free:
					g += ceili((felt.x - free) / TrackCloser.LEAN_STEP)
				if last_hand != 0 and _m_hand[m] == -last_hand and felt.x >= TrackCloser.ZIGZAG_G:
					g += TrackCloser.ZIGZAG_COST
				# A slower train may take turns a faster one may not: the same
				# place at another speed, in steps of 1.5 m/s, is another state.
				key += mini(15, int(sqrt(maxf(0.0, v2_out)) / 1.5))
				if int(_best.get(key, NONE)) <= g - gentle_off:
					continue
			_best[key] = g
			var out_x: int = x + _md_dx[md]
			var out_y: int = y + _md_dy[md]
			var out_dir: int = _md_out[md]
			var slope_out: int = _m_sout[m]
			var bank_out: int = _m_bout[m]
			# TrackBuilder._estimate, with the height table (_vert).
			var dz: int = out_z - _goal_z
			var vert: int = -2
			if absi(dz) <= span and absi(slope_out) <= 3:
				vert = _climbs[(dz + span) * 7 + slope_out + 3]
			var est: int = TrackBuilder.CLOSE_MAX_PIECES + 8
			if vert != -1:
				var gx: int = out_x - lo_x
				var gy: int = out_y - lo_y
				var base: int = 30
				if gx >= 0 and gy >= 0 and gx < w and gy < h:
					var gv: int = _guide[(gy * w + gx) * 4 + out_dir]
					if gv >= 0:
						base = gv
				var bank_off: int = 1 if bank_out != goal_bank else 0
				est = maxi(base + (2 if dz != 0 else 0) + (1 if slope_out != goal_slope else 0) + bank_off, vert + bank_off)
			# A drawn search aims by what the rest of the way costs it.
			var dest: int = est
			if drawing and vert != -1 and not _dguide.is_empty():
				var dx2: int = out_x - lo_x
				var dy2: int = out_y - lo_y
				if dx2 >= 0 and dy2 >= 0 and dx2 < w and dy2 < h:
					var dv: int = _dguide[(dy2 * w + dx2) * 4 + out_dir]
					if dv >= 0:
						dest = maxi(est, dv + (2 if dz != 0 else 0) + (1 if slope_out != goal_slope else 0) + (1 if bank_out != goal_bank else 0))
			var at_goal: bool = place == _goal_key
			# In line with the station, k tiles short of it, level: a way that
			# brakes there to come in slowly enough.
			var short: int = 0
			if _tails and not at_goal and out_dir == _goal_dir and dz == 0 and slope_out == 0 and bank_out == 0:
				var gap: Vector2i = _goal_tile - Vector2i(out_x, out_y)
				var k: int = gap.x * World.DIRS[_goal_dir].x + gap.y * World.DIRS[_goal_dir].y
				if k >= 1 and k <= TrackCloser.TAIL_MAX and gap == World.DIRS[_goal_dir] * k:
					short = k
			if not at_goal and (nn + est > max_pieces + 4 or nn + _z_steps[out_z] > max_pieces):
				far_cut += 1
				continue
			# A node for this place (as _add).
			var child: int = n_x.size()
			n_x.append(out_x)
			n_y.append(out_y)
			n_dir.append(out_dir)
			n_z.append(out_z)
			n_slope.append(slope_out)
			n_bank.append(bank_out)
			n_parent.append(node)
			n_move.append(m)
			n_g.append(g)
			n_n.append(nn)
			n_est.append(est)
			n_dest.append(dest)
			n_v2.append(maxf(0.0, v2_out))
			n_pend.append(after.y)
			n_t2.append(after.z)
			n_since.append(after.w)
			n_carry.append(c_out)
			n_top.append(top)
			n_bottom.append(bottom)
			n_ready.append(0)
			n_ri.append(-1)
			n_turn.append(turn_out)
			if not at_goal:
				_push(g + dest * weight, child)
				if short == 0:
					continue
				# Still a place on the way to the station itself; the way that
				# brakes from here gets a node of its own.
				var brakes: int = _brakes_needed(after, short, c_out)
				if brakes < 0:
					continue
				var ends: int = _add(out_x, out_y, out_dir, out_z, slope_out, bank_out, node, m, g, nn, est, after, top, bottom, 1, c_out)
				n_turn[ends] = turn_out
				_make_ready(ends)
				var tail_rect: Vector4i = _tails_rect[short]
				if not _clear(_tails_bx[short], 0, _tails_bx[short].size() / BOX, tail_rect.x, tail_rect.y, tail_rect.z, tail_rect.w, ends) or not _node_clear(ends) \
						or _goal_walled(ends, _tails_bx[short], true):
					continue
				_tail_of[ends] = [short, brakes]
				_goal_found(ends, g)
				continue
			_make_ready(child)
			n_ready[child] = 1
			if _tail > 0 and not _clear(_tail_bx, 0, _tail_bx.size() / BOX, _tail_rect.x, _tail_rect.y, _tail_rect.z, _tail_rect.w, child):
				continue
			if v2_out <= _safe2 and _node_clear(child) and not _goal_walled(child, _tail_bx, false):
				_goal_found(child, g)

	## A way to the goal (or to a braking tail before it) from this node.
	## Across the walk to the paths it waits on the list at its cost, in case
	## a way that leaves the walk open turns up first.
	func _goal_found(child: int, g: int) -> void:
		var walls: bool = (r_lows[n_ri[child]] & 2) != 0
		if not walls and _tail_of.has(child):
			var tail: PackedInt32Array = _tails_bx[int((_tail_of[child] as Array)[0])]
			walls = (_lows(tail, 0, tail.size() / BOX) & 2) != 0
		if walls:
			n_ready[child] = 2
			n_g[child] = g + TrackBuilder.CLOSE_WALL_COST
			_push(n_g[child], child)
			return
		_pending.append(_way(child))

	## The pieces from the front end to a node, with its braking tail.
	func _way(node: int) -> PackedStringArray:
		var way: PackedStringArray = TrackBuilder._route_to(_moves, _mods, n_move, n_parent, node)
		if _tail_of.has(node):
			var tail: Array = _tail_of[node]
			for i: int in int(tail[0]):
				way.append("straight:brake" if i >= int(tail[0]) - int(tail[1]) else "straight")
		return way

	## The brakes, at most k, the last straights before the station need to
	## bring the train in slowly enough from this state; -1 when k are not
	## enough. carry2: the block brakes' tyres there (n_carry), which reach
	## along the straights, over the brakes no faster than their set speed.
	func _brakes_needed(state: Vector4, k: int, carry2: float = 0.0) -> int:
		var slow2: float = TrackBuilder.CLOSE_BRAKE_SPEED * TrackBuilder.CLOSE_BRAKE_SPEED
		for brakes: int in k + 1:
			var s: Vector4 = state
			for i: int in k:
				s = TrackBuilder._after(_t, _straight, s, i >= k - brakes)
				var push: float = minf(carry2, slow2) if i >= k - brakes else carry2
				if s.x < push:
					s.x = push
			if s.x <= _safe2:
				return brakes
		return -1
