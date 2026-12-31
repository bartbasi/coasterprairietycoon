# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackFinisher
extends RefCounted
## Finishes a coaster from the point where the player stopped (Bart,
## 2026-12-28), in one of three styles:
## SIMPLE, the default: the plainest way home that passes the test.
## GENTLE: goes on as a calm ride from here, then home.
## WILD: goes on as a thrilling ride from here, then home.
## Pure: it reads the park and changes nothing until command() is executed.
## The same park, ride, style and variant always give the same result however
## the work is sliced (budgets count nodes, never time), while the park
## stands still: each step reads the park as it is then, its cash and land
## included (review R12-L1). The build checks everything again anyway.
##
## A lead: pieces laid at the open end on a copy of the track before the way
## home, which the closer then finds from the lead's end. The way built is
## the lead and then the closer's way. Simple lays one only to calm the
## finish: a brake run of trim brakes where the way home starts with a turn
## the train comes to too fast (_brake_run), or the way home up to its last
## level piece before such a turn and a brake run after it (_calm_run).
## Gentle and Wild lay the ride they go on with as one (TrackLeads).
##
## How SIMPLE works. Close circuit's search (TrackCloser) finds the way home
## from the open end, on a planning copy of the track, with the chain on the
## climbs a train would stop on before it gets there (TrackCloser.lifted).
## It draws the way (TrackCloser.drawn): long straights and few turns, all
## one way where it can, taken as soon as it rides. Where the drawn search
## runs out of nodes, that end and every one after it close without drawing.
## Then the real test runs on a copy of the finished track, trains and all,
## as the park would run it. When the train stops on a climb, that climb
## gets the chain too, one of the player's or one of the way home; when it
## comes into the station too fast, another straight of the way home gets a
## brake, and when every one has a brake, a launched train gets a lower
## launch speed. Then it tests again, up to MAX_TESTS times. The first
## passing ride is the finish, and guess says what the test on the copy
## found.
## When there is no way home from the open end (a dead end, no room, an end
## that points straight down, a train that never gets there), the player's
## last pieces come off, as few as it takes. A launched train that never
## gets there first gets the lowest launch speed that carries it there, where
## the type allows one (_launch_step). Pieces come off one more at a time,
## or at once every piece from the one the train cannot get past. The
## station never comes off. When a way home was found but its test fails and no mend
## helps, it tries again with one more piece off, MORE_CUTS times at most.
## Where the train still comes in too fast, more come off, but only as many
## as take the top of the ride lower each time (_lower_cut), while the nodes
## last. Else it offers that first way, with guess["passes"] false and
## guess["fail"] saying what failed.
##
## How GENTLE and WILD work (_style_begin). Simple's finish is worked out
## first, as above, or handed over from a Simple finisher of the same track
## (base, from base_out()): it is the one to beat and the one to fall back
## on. Then
## a lead is laid from the same open end by one of the style's plans
## (TrackLeads), about LEAD_ROOM times as long as Simple's way home, on a
## copy with the chain where Simple's finish puts it (_lead_cut); a Gentle
## lead starts with the brakes Simple's way home starts with. The closer
## finds the way home from the lead's end, the test runs, and mends and
## calming go on as for Simple. Gentle calms to the same limits as Simple,
## and its way home is weighed against the player's part alone; Wild calms
## only past the warning limits. A finish of the style is taken
## when it passes and is what the style promises (_style_fault): Gentle
## suits about as many guests as Simple's (GENTLE_SUITS_SPARE), is more
## exciting, and pushes
## riders no harder past the player's own part than Simple's does; Wild is
## more exciting than Simple's by wild_more and no more than WILD_SAME less
## intense, under WILD_TOP (where Simple's is past it, a rough ride, of any
## intensity), suits
## some guests and WILD_SUITS percent where Simple's would, or half of
## Simple's share where that is under WILD_SUITS, keeps its own
## part within the warning limits and has something wild in its lead
## (_looks_wild). A wild candidate whose guess already shows it can not be
## that is not tested (_wild_skip). Before each test of the style the
## excitement guess walks the train round the finished copy, a slice a step
## (Phase.GUESS, TrackRide.rest_on): a candidate it puts more than
## GUESS_ROOM short of what the style needs is not tested, and one on which
## the walk says the train stops or runs off the platform is mended as after
## that test, untested (_guessed, _unrun). Where no Wild lead comes to a way
## home at all, every candidate is laid again with one more of the player's
## pieces off (MORE_OFF). Variant v tries plan v % 3 first, then a
## shorter one of
## it (half its blocks), then the other plans: the next read from its end,
## the last turning the other way first, so the first three variants never
## try the same lead. Gentle takes the first that is what it promises; Wild
## the best (_wild_better) of the first plan that has one. One the park can
## not pay for is kept aside; when no finish of the style is both good and
## paid for, the cheapest of those kept is offered, and when there is none,
## Simple's finish with plain true, or with shown not empty, no_more. The
## style's own search looks at node_budget nodes at most, Simple's part not
## counted; then the best of the style so far is taken (_out_of_nodes).

enum Style {SIMPLE, GENTLE, WILD}

## The lead of a Gentle or Wild finish (TrackLeads), by its file: it loads
## before the class list knows its name.
const Leads: GDScript = preload("res://src/sim/track/track_leads.gd")
enum Phase {CUT, CLOSE, LAUNCH, TEST, DONE, TAKE, LEAD, PRICE, FINAL, GUESS}

const STEP: int = 10
## A test tick on a copy counts as this many nodes for each train: on the
## dev PC a tick of a test takes about a quarter of a millisecond for each
## train, and a node of the closing search about a fifteenth, measured over
## the beginner set's finishes (tests/track/beginner_eval.gd, PHASES=1).
const TICK_COST: int = 4
## Making a copy of the track counts as this many nodes.
const COPY_COST: int = 20
## Taking a finish (Phase.TAKE: its scenery bonus) counts as this many.
const TAKE_COST: int = 40
## Each piece a lead tries (TrackLeads.fits) counts as this many.
const FIT_COST: int = 2
## Pricing a finish (Phase.PRICE) checks its batch PRICE_SLICE items a step
## (TrackArea.check_on), each counted as PRICE_COST nodes: about a quarter of
## a millisecond.
const PRICE_SLICE: int = 16
const PRICE_COST: int = 3
## Tests at most of one way home: the first, and one after each mend.
const MAX_TESTS: int = 6
## How much faster than the platform stops it, as v^2 in (m/s)^2, the train
## may still come in by the count after brakes go on for an overrun
## (_more_brakes). In the test brakes take a little more off than by the
## guess (on ride 136 of the beginner set three took at least 224 off where
## the guess said 222), and a brake too few costs only a test, where one too
## many would change the finish.
const ARRIVE_ROOM: float = 10.0
## When even every straight of the way braked would leave the train this
## much faster than the platform stops it, by the count, brakes will not do
## (ride 25: 93 too fast with all ten braked; with five the test found it 126
## too fast): a lower launch goes first, and with none to try they all go on
## once all the same.
const ARRIVE_FAR: float = 50.0
## A test whose first train has come to no new piece for this many ticks
## (60 s) is over: it stopped or rocks somewhere (TrackEngineer.STUCK_TICKS).
const STUCK_TICKS: int = 1200
## Once a way home was found whose test failed and could not be mended: how
## many times at most it takes one more piece off and looks again.
const MORE_CUTS: int = 3
## After a closing that found no way at all because its searches ran out
## (why "far"), the same end without drawing where it drew, and the next
## ends, are first given a quick look each (TrackCloser.peek), PEEK_CUTS of
## them at most: the first one the quick search gets home from is closed in
## full. Where none is, the full closings
## go on from the first of them, as before. A full closing that finds no way
## looks at about 34500 nodes: ride 48 of the beginner set (tests/track/
## beginner_eval.gd) spent 103500 of its 143884 nodes on three ends its
## player boxed in, before the fourth closed in 4.
const PEEK_CUTS: int = 4
## The most nodes a finish looks at in all. Past it, it offers what it has.
const MAX_NODES: int = 250000
## A Gentle finish looks at GENTLE_NODES nodes at most in its own search,
## a Wild one WILD_NODES, Simple's not counted (found first or handed over):
## about 3.5 s at most on the dev PC (see TICK_COST). Then the style's
## search ends with the best finish of the style found so far, else
## Simple's, plain (_out_of_nodes).
const GENTLE_NODES: int = 60000
const WILD_NODES: int = 56000
## The finish's own pieces may push riders this hard wherever the rest of
## the ride pushes less, in g: sideways, into the seat, and the least
## vertical, as part_forces counts them. Every way home turns and most come
## down, and riders take this much from any ride. Past it and past the
## rest's own peaks, the finish calms its own pieces (_calm_step).
const FREE: Vector3 = Vector3(0.6, 1.8, 0.2)
## A force counts as past those when it is this much past, in g
## (TrackEngineer.FORCE_ROOM).
const FORCE_ROOM: float = 0.05
## The most tests calming one finish takes after its first pass.
const CALM_TESTS: int = 6
## The slowest a trim brake of the finish is set to, in tenths of m/s
## (TrackEngineer.TRIM_SLOWEST).
const TRIM_SLOWEST: int = 30
## The excitement guess of a candidate of the style (Phase.GUESS) walks
## WALK_A_NODE steps a node (TrackRide.rest_on: a step takes about 17
## microseconds on the dev PC, a node of a test about 50), GUESS_SLICE
## nodes a step: about 5 ms.
const WALK_A_NODE: int = 3
const GUESS_SLICE: int = 100
## A Wild search none of whose leads came to a way home (the open end is
## boxed in) tries every candidate again with one more of the player's
## pieces off, MORE_OFF more at most, while half its budget is left at
## least. (Measured 2026-12-29 on the 220 beginner coasters: with 3 more at
## most, 6 of the 30 boxed in so got a wild finish, 5 of those with the
## first piece off, and the rounds after it cost up to 3 s more for one more
## finish. On the three variants 60 searches came to the first round and 10
## of them got a wild finish in it; the two rounds begun with more than half
## the budget spent got none, and one of them took 1.8 s more.)
const MORE_OFF: int = 1
## A candidate whose excitement guess, with the scenery bonus its finish
## would have, is short of what the style needs by more than GUESS_ROOM is
## not tested (_guessed): Wild needs Simple's excitement and wild_more,
## Gentle more than Simple's.
const GUESS_ROOM: int = 10
## The most trim brake straights a brake run at the open end has (_brake_run).
const BRAKE_RUN_MOST: int = 4
## The closing from the end of a brake run looks at half as many nodes again
## as the closing of the way it replaces did, and at least BRAKE_RUN_LOOK:
## then the run is given up, at that node however the finish is sliced
## (step gives the closer no more). In the beginner set (tests/track/
## beginner_eval.gd) a closing after a run that found a way never looked at
## more than 1.1 times as many, or 604 nodes, while ride 179 looked at 34500
## after a closing of 11519 and found none. Where that closing found its way
## only by the last look, the one after the run starts with it
## (TrackCloser.far_first): ride 151 did not find one in 18500 nodes before
## it, twice.
const BRAKE_RUN_LOOK: int = 3000
## Simple's own pieces, where the player's part stays within the warning
## limits and they do not (_calm_needed), may get a brake run inside the way
## home, after its last level piece before the one the train takes too fast,
## or that curve one size wider with the way home looked for again after it
## (_calm_run, _wide_run): CALM_RUNS at most a finish, both counted. The
## closing after one looks at as many nodes as the first closing did,
## CALM_LOOK at least, then takes the best way it has judged so far
## (TrackCloser.stop_now). After any brake run, at the open end too
## (_brake_run), the whole way may have CALM_LONGER times as many pieces as
## the first way that passed its test, rounded up: Simple stays short. The
## one brake run Simple made before these, at the open end for a piece
## within the warning limits where nothing else was tried, is not held to
## that (_lead_capped). Where
## the runs leave the ride past the warning limits all the same, the finish
## without them comes (_take_best). A flat curve that pushes too hard
## sideways may also be made one size wider in the place of the straights
## each side of it (_widen_at).
const CALM_RUNS: int = 3
const CALM_LOOK: int = 3000
const CALM_LONGER: float = 1.3
## Gentle and Wild (_style_begin): a lead is about LEAD_ROOM times as long
## as Simple's way home and no less than GENTLE_ROOM or WILD_ROOM meters,
## and the lead and the way home add ADDED_MOST pieces at most.
const LEAD_ROOM: float = 1.5
const GENTLE_ROOM: float = 64.0
const WILD_ROOM: float = 200.0
const ADDED_MOST: int = 60
## Wild is more exciting than Simple by WILD_MORE hundredths, or by
## WILD_SHARE of Simple's excitement where that is less, and by WILD_LEAST at
## least, enough for the player to see (wild_more). It suits WILD_SUITS
## percent of guests or more where the player's own part does (part_forces
## "suits_own"); where Simple's suits fewer than WILD_SUITS percent, half of
## Simple's share at least, rounded up.
const WILD_MORE: int = 25
const WILD_SHARE: float = 0.04
const WILD_LEAST: int = 5
## A gentle finish may push riders past the calm limits (calm_limits) by no
## more than Simple's does and this much, counted as roughness counts it:
## about FORCE_ROOM sideways.
const GENTLE_ROUGH: float = 0.08
## A gentle finish may suit up to this many points fewer guests than
## Simple's, never none where Simple's suits some.
const GENTLE_SUITS_SPARE: int = 2
## The most a gentle lead may always push riders sideways, by the guess, in
## g, where the ride with Simple's finish pushes them less (_style_lim).
const GENTLE_SIDE: float = 0.35
const WILD_SUITS: int = 25
## The forces a Wild lead may push riders with by the guess (TrackLeads): a
## little inside the warning limits (TrackRatings.G_LAT_LIMIT and the
## others), which no Wild finish may pass in its test.
const WILD_LIM: Vector3 = Vector3(1.2, 4.0, -0.8)
## A wild finish stays below this intensity (in hundredths) unless Simple's
## is there already: above 9.90 no guest rides (RideMath.warning_lines).
## On such a rough ride Wild offers the most exciting finish whose own
## pieces stay within the warning limits, however intense the ride is.
const WILD_TOP: int = 990
## A wild finish is no less intense than Simple's by more than this, in
## hundredths.
const WILD_SAME: int = 20
## Two wild finishes this close in excitement (in hundredths) count as about
## as exciting: the one that suits more guests is kept (_wild_better).
const WILD_ABOUT: int = 30
## A descent of the lead this high, in m, is a big drop (_looks_wild), or
## half the type's height where that is less: a short drop is the biggest a
## small coaster has.
const WILD_DROP: float = 10.0
## The plan of the candidate that changes Simple's way in the style where it
## can (TrackLeads.follow_way) and needs no search for a way home: hills, a
## lift and a drop, turns of another size. Tried first and kept aside.
const RESHAPE: int = -1
## The first short look for the way home after a Wild lead gets this many
## nodes (TrackCloser.quick_most).
const WILD_QUICK: int = 1000
## A lead leaves room for a way home of this many pieces at least
## (_lead_most).
const HOME_FLOOR: int = 8
## A wild candidate is not tested where its lead has nothing wild in it and
## riders on it are never lighter than AIR_SKIP g by the guess (airtime is
## under 0.2 g), or where its way home goes past the warning limits by
## ROUGH_SKIP g or more by the closer's walk (_wild_skip).
const AIR_SKIP: float = 0.5
const ROUGH_SKIP: float = 1.5
## The pieces that make a finish look wild by themselves (_looks_wild), by
## TrackPiece.element, and the camelback by its id.
const WILD_ELEMENTS: PackedStringArray = ["vertical_loop", "inline_roll", "corkscrew", "half_loop", "overbank", "outward_bank"]

var style: int = Style.SIMPLE
## Which of several finishes of this style: 0 the best one, 1 the next, and
## so on ("Another one"). Past the last one it starts over at 0.
var variant: int = 0
## True once step() said so.
var done: bool = false
## The pieces to build from the front end, as TrackBuilder.route_command takes
## them. Empty when there is no way.
var route: PackedStringArray = PackedStringArray()
## The player's own last pieces that must come off first, 0 for none. Only
## when no way home exists with them, and as few as possible.
var take_off: int = 0
## Why there is no way, in the words of TrackCloser.why, else "".
var why: String = ""
## What the finished ride should be like: {"passes": bool, "excitement",
## "intensity", "nausea": hundredths, "suits": percent of guests, "pieces":
## new pieces}, and where it goes past the warning limits "rough",
## "rough_what", "rough_g" and "rough_turn" (_note_rough). Empty when it
## can't say. From the real test on a copy of the finished track; with
## "passes" false the ratings and "suits" are -1, and "fail" says what its
## test found (_fault: "overrun", "stalled", "rolled back", "crashed", "too
## fast" or "lap too long").
var guess: Dictionary = {}
## The player's built pieces that get the chain first, as indices into the
## track's segments, in ride order: climbs a train would stop on. They are
## part of command().
var lifted: PackedInt32Array = PackedInt32Array()
## The player's built pieces that get a trim brake, as indices into the
## track's segments, and the speed of each in tenths of m/s: a flat straight
## right before the open end, where the train comes onto the way home too
## fast for its first turn and no straight of the way could slow it
## (_calm_at). Part of command().
var trimmed: PackedInt32Array = PackedInt32Array()
var trim_speeds: PackedInt32Array = PackedInt32Array()
## The launch speed the finish sets, in tenths of m/s, as part of command();
## 0 leaves it as it is. Set only for a launched train that comes into the
## station too fast when no brake of the way home can slow it enough.
var launch: int = 0
## What the finish does besides building the way home, for the screen to
## say, once done with a route: {"chain": the pieces that get the chain, the
## player's and the way home's, numbered as the player sees them (segment
## index + 1, the station is piece 1) on the finished track, in ride order
## (PackedInt32Array); "brakes": how many pieces of the way home have brakes;
## "launch": the launch speed it sets in m/s, 0.0 when it leaves it as it
## is; "off": how many of the player's last pieces come off; "trims": the
## player's pieces that get a trim brake, numbered as "chain" is; "under":
## how many pieces of the way home go into the ground, a tunnel mouth or
## deeper (TrackCloser.in_ground)}. {} when there is no finish.
var adds: Dictionary = {}
## How the finish feels against the rest of the ride, by the test on the
## copy, once done with a route that passed (part_forces). {} otherwise.
var forces: Dictionary = {}
## Gentle and Wild: true when no finish of the style passed and was what the
## style promises, so the finish is Simple's. The screen then says so. Only
## on the first search of a style, with shown empty: with shown not empty,
## no finish of the style left is no_more.
var plain: bool = false
## Why the finish is plain, set with plain, for the screen: "wild_enough"
## for Wild where Simple's finish is already WILD_TOP intense or more and no
## wild finish stays within the warning limits, "not_found" otherwise. ""
## when not plain.
var plain_why: String = ""
## Set by the tool before the first step: the keys (finish_key()) of the
## finishes already shown for this ride, as Strings, so "Another one" never
## shows the same ride again. A finish whose key is in shown is skipped.
var shown: Array = []
## True once done when every finish left to offer was in shown: then there
## is no route (why "no_more"), and the screen keeps the one it shows. For
## Gentle and Wild, also when shown is not empty and the search finds none of
## the style that is not in it, the nodes run out included.
var no_more: bool = false
## Nodes looked at in all, tests run on copies, and what each part did: for
## tests and the bench.
var nodes: int = 0
## Simple's finish of this ride, handed over by base_out() of a finisher of
## the same ride that has it, set before the first step: a Gentle or Wild
## finisher then starts its own search from it and does not look for
## Simple's finish again. Ignored when it was not made for this park object,
## this ride and its type, and the track and the world as they are when
## this finisher's search begins (its "key", _base_key()), and by a Simple
## finisher. Either way the finish is the same.
var base: Dictionary = {}
## The most nodes a finish of a style looks at (GENTLE_NODES, WILD_NODES);
## tests and the bench may set another.
var node_budget: int = GENTLE_NODES
## True when the search of the style ended because its nodes ran out.
var out_of_nodes: bool = false
## For the bench, to measure the excitement guess against the tests: the
## guess is walked before every test of a candidate of the style, counts
## no nodes and keeps no candidate from its test. The trace gets "GUESS c e
## m b said at" before the test (candidate c, the guess or -1, meters
## walked, the scenery bonus the copy would have, why there is no guess:
## ok, stops, over, cant or from, and the piece it stopped on), "REAL c e b
## fault at" after it (what the test found, -1 when it failed, the scenery
## bonus, the fault and the piece), and when the candidate is judged
## "JUDGE c E S ok" (or "fault"; E and Simple's E with their bonus).
var guess_log: bool = false
## For the bench, the search as it was before the guess: no guess at all,
## every candidate tested.
var guess_off: bool = false
var tests: int = 0
var ticks: int = 0
var trace: PackedStringArray = PackedStringArray()

var _park: Park
var _ride_id: int = 0
var _ride: Ride = null
var _closer: TrackCloser
var _phase: int = Phase.CUT
## How many pieces are off the front for the way home being worked on, and
## the track without them.
var _k: int = 0
var _cut: TrackRide = null
## The least vertical g riders feel anywhere on the lead, by its guess.
var _lead_low: float = 1.0e9
## The way home and the chain being tested and mended.
var _way: PackedStringArray = PackedStringArray()
var _chain: PackedInt32Array = PackedInt32Array()
## The copy under test, the ticks it may still run, and how far its first
## train got (_stuck).
var _run: TrackRide = null
## The excitement guess's walk on _run (Phase.GUESS), and the meters it walks.
var _rest: TrackRide.RestState = null
var _rest_m: float = 0.0
var _left: int = 0
var _far: int = 0
var _still: int = 0
## Whether the test on the copy has had its first slice (_test_slice).
var _seats_ready: bool = false
## Whether the test of a calming change was judged once its first train was
## round (_hopeless).
var _judged_round: bool = false
var _tests_here: int = 0
## The speed the guess's walk says the train came onto the platform at, on
## a copy it failed untested (_unrun), or -1.
var _walk_came: float = -1.0
## Why there was no way home with nothing taken off.
var _first_why: String = ""
## The first way home found whose test failed: {"k", "way", "chain",
## "launch", "fail": what failed, as _fault says it}, the offer when no
## other passes.
var _fallback: Dictionary = {}
var _more_cuts: int = 0
## The quick looks still to come (PEEK_CUTS), and the cut the full closings
## go on from when none gets home (-1 before any).
var _peeks: int = 0
var _peek_from: int = -1
## False once a drawn search ran out of nodes (see _closed): this finish
## closes without drawing from then on.
var _drawn_ok: bool = true
## The launch speed the track needs for a train to reach the open end, in
## tenths of m/s (0: as it is), found once (_launch_step) with a copy and the
## speeds known to stop it short and to get it there.
var _cut_launch: int = 0
var _launch_tried: bool = false
var _probe: TrackRide = null
var _probe_lo: int = 0
var _probe_hi: int = 0
## The launch speed on trial (0 for the player's own), the lowest one tried
## that came in too fast, and the highest one tried that stopped short.
var _launch: int = 0
var _launch_fast: int = 0
var _launch_slow: int = 0
## Calming (_calm_step): the best passing finish so far, {"way", "chain",
## "launch", "said": its guess, "forces": part_forces}, and its test; the
## pieces of the way given up on; the calming tests run; the piece of the
## way whose force the change on trial is for, and the piece it changed.
var _best: Dictionary = {}
var _best_run: TrackRide = null
## The finish _best_run is the test of (key_of), "" when none.
var _best_key: String = ""
## The batch check of the finish being priced (Phase.PRICE), else null.
var _batch: TrackArea.BatchCheck = null
var _calm_skip: PackedInt32Array = PackedInt32Array()
var _calm_tests: int = 0
var _trial: Vector2i = Vector2i(-1, -1)
## The trims on the player's pieces being tried (see trimmed).
var _trims: PackedInt32Array = PackedInt32Array()
var _trim_tenths: PackedInt32Array = PackedInt32Array()
## The lead (see the top) of the finish being worked on, as route items, and
## whether a brake run was tried.
var _lead: PackedStringArray = PackedStringArray()
var _brake_run_tried: bool = false
## Simple's calming inside the way home (CALM_RUNS): the brake runs laid so
## far; the most pieces the way may have (0 until a way passed its test);
## whether the closing on hand comes after such a run; and where the change
## on trial starts on the way, how many pieces fewer it leaves after that
## (a turn made wider) or whether it changes all of them (a brake run), so
## the calm skips after it follow when it is kept (_shift_skips).
var _calm_runs: int = 0
var _calm_most: int = 0
## False while the lead on trial is the brake run at the open end for a
## piece of the way within the warning limits where no other change was
## tried, as Simple made it before brake runs had a length limit: then the
## way home after it is not held to _calm_most.
var _lead_capped: bool = true
var _calm_run_on: bool = false
## The best finish before the first brake run inside the way home was kept
## ({"best", "run", "key"}), {} while none was: where the runs leave the
## ride past the warning limits, it is the one taken (_take_best).
var _before_runs: Dictionary = {}
var _shift_at: int = -1
var _shift_by: int = 0
var _shift_all: bool = false
## What kind of change is on trial: KIND_PLAIN (a brake run), after which
## the piece is given up when it is taken back, or a lean (KIND_LEAN), a
## trim (KIND_TRIM), a curve made wider in place (KIND_WIDEN) or with the
## way home looked for again after it (KIND_WIDE), after which only that
## kind is given up there: the piece may still get another, or a brake run.
## The piece of the way the change is for, and the pieces where each kind
## was taken back.
const KIND_PLAIN: int = 0
const KIND_LEAN: int = 1
const KIND_WIDEN: int = 2
const KIND_WIDE: int = 3
const KIND_TRIM: int = 4
var _trial_kind: int = KIND_PLAIN
var _trial_at: int = -1
var _lean_skip: PackedInt32Array = PackedInt32Array()
var _trim_skip: PackedInt32Array = PackedInt32Array()
var _widen_skip: PackedInt32Array = PackedInt32Array()
var _wide_skip: PackedInt32Array = PackedInt32Array()
## The last closing that found a way with no lead: its nodes, and whether
## the last look found it (TrackCloser.by_far). The nodes the closing after
## a brake run may look at (BRAKE_RUN_LOOK, 0: no limit).
var _way_nodes: int = 0
var _way_by_far: bool = false
var _run_look: int = 0
## The walk to the paths (_walkway) and whether it is known yet.
var _walk_tiles: Dictionary = {}
var _walk_known: bool = false
## Gentle and Wild (_style_begin): looking for a finish of the style;
## Simple's finish, as _snapshot() keeps one; the candidates as Vector3i(plan,
## blocks, form: 0 as written, 1 read from its end, 2 turning the other way
## first) and the one on trial; the lead being laid; the ones that passed
## but cost more than the park has; the nodes spent before the style's work.
var _style_mode: bool = false
var _simple: Dictionary = {}
var _cands: Array[Vector3i] = []
var _cand: int = -1
var _leads: Leads = null
## Wild: the candidate _leads was laid for, whether its lead turned first
## (TrackLeads.turned) and found no way home after it (_lead_failed), the
## last one that came to a finish of the style that passed (_keep_wild),
## and the one laid again straight on after its turn first led nowhere
## (_next_candidate).
var _leads_cand: int = -1
var _lead_turned: bool = false
var _lead_homeless: bool = false
var _passed_cand: int = -1
var _straight_cand: int = -1
var _dear: Array[Dictionary] = []
## The scenery bonus of the ride as its track is now (_finished_bonus), -1
## until worked out.
var _bonus_now: int = -1
## The plan and form of the candidate _pick came from (_next_candidate).
var _pick_group: Vector2i = Vector2i(-1, -1)
## The leads laid so far, as their items joined (_lead_built).
var _leads_tried: PackedStringArray = PackedStringArray()
## A candidate that would lay the same lead as one laid (_lead_built): the
## first half of a plan whose later blocks did not go in. Skipped.
var _same: Array[Vector3i] = []
## The pieces each candidate takes off past Simple's (MORE_OFF), the rounds
## of that so far, the candidates of a round, and whether any lead of the
## style came to a way home.
var _cand_off: PackedInt32Array = PackedInt32Array()
var _off_round: int = 0
var _round_cands: int = 0
var _homed: bool = false
## True once base was looked at, in the first step.
var _based: bool = false
## _base_key() when the search began, in the first step: what Simple's
## finish, once found, was found for (base_out).
var _made_for: Array = []
var _nodes_from: int = 0
## What the test of the finish on hand said, while it is priced (PRICE) and
## made final (FINAL).
var _said: Dictionary = {}
## Wild: the best finish of the style so far that passed and the park can pay
## for, as _snapshot() keeps one (_keep_wild); {} while there is none.
var _pick: Dictionary = {}
## Simple's way changed in the style (the RESHAPE candidate), when it passed,
## keeps the style's promise and the park can pay for it, as _snapshot()
## keeps one: taken when no lead comes to a finish of the style (_style_end).
var _reserve: Dictionary = {}
## The first piece of _lead that is the style's own: 0 for a lead by a
## plan, the first one changed for Simple's way changed (_looks_wild).
var _lead_from: int = 0


## The styles that really exist, for the screen to offer: it shows the
## choice only when there is more than one. Simple first, the default.
static func styles_ready() -> Array[int]:
	return [Style.SIMPLE, Style.GENTLE, Style.WILD]


func _init(park: Park, ride_id: int, wanted: int = Style.SIMPLE, which: int = 0) -> void:
	_park = park
	_ride_id = ride_id
	style = wanted
	variant = which
	if wanted == Style.WILD:
		node_budget = WILD_NODES
	_ride = park.rides.ride(ride_id) if park != null else null
	_closer = TrackCloser.new(park, ride_id)
	# A ride that does not close from its front end (none, a line, a shuttle,
	# a circuit already complete) is done in the first step, with the
	# closer's why.
	if _closer.finished:
		why = _closer.why
		_phase = Phase.DONE


## Works for so many nodes. True when done.
func step(budget: int = STEP) -> bool:
	if not _based:
		_based = true
		if _ride != null and _ride.track != null:
			_made_for = _base_key()
		_take_base()
	var left: int = budget
	while not done and left > 0:
		if _style_mode and _spent() >= node_budget and _searching():
			_out_of_nodes()
			continue
		match _phase:
			Phase.CUT:
				left -= COPY_COST
				nodes += COPY_COST
				_make_cut()
			Phase.CLOSE:
				var before: int = _closer.nodes
				var give: int = _slice(left)
				# After a brake run the closer stops at its limit (_run_look) to
				# the node, however the finish is sliced: its searches look at
				# no more nodes in a step than it is given.
				if _run_look > 0:
					give = mini(give, maxi(1, _run_look - _closer.nodes))
				var over: bool = _closer.step(give)
				nodes += _closer.nodes - before
				# The closer used this slice.
				left = 0
				if over:
					_closed()
				elif _run_look > 0 and _closer.nodes >= _run_look and _calm_run_on:
					# After a brake run inside the way home: the best way the
					# closer has judged so far, if any (CALM_LOOK).
					_closer.stop_now()
					_closed()
				elif _run_look > 0 and _closer.nodes >= _run_look:
					trace.append("off %d: no way home after %d nodes (%s)" % [_k, _closer.nodes, "; ".join(_closer.trace)])
					_lead_failed()
			Phase.LAUNCH:
				left -= COPY_COST
				nodes += COPY_COST
				_launch_step()
			Phase.TEST:
				# A test starts in a step of its own.
				if _run == null:
					left -= COPY_COST
					_start_test()
				else:
					var used: int = _test_slice(_slice(left))
					# What comes after a test starts in a step of its own.
					left = 0 if _run == null else left - used
			Phase.GUESS:
				# The excitement guess a slice a step.
				left -= _guess_slice()
			Phase.TAKE:
				# The best finish is taken in a step of its own: its bonus takes
				# a while to work out.
				left -= TAKE_COST
				nodes += TAKE_COST
				_take_best()
			Phase.LEAD:
				# A block of the lead a step (TrackLeads).
				var tried: int = _leads.fits
				var built: bool = _leads.step()
				var cost: int = (0 if _leads.went_on else COPY_COST) + (_leads.fits - tried) * FIT_COST
				left -= cost
				nodes += cost
				if built:
					_lead_built()
			Phase.PRICE:
				# A finish of the style is priced a slice of its batch a step:
				# the park's check of a long batch takes a while.
				var cost: int = _price_step()
				left -= cost
				nodes += cost
			Phase.FINAL:
				# What the finish adds, in a step of its own: its ghost takes a
				# while on a long one.
				left -= COPY_COST
				adds = _adds()
				why = ""
				done = true
				_phase = Phase.DONE
			_:
				done = true
	return done


func run_all() -> PackedStringArray:
	while not step():
		pass
	return route


## The one command that builds the finish: puts the chain on the climbs in
## lifted, takes off take_off pieces and builds route, as one undo entry.
## {} when there is no way.
func command() -> Dictionary:
	if not done:
		return {}
	return _command()


## command() before it is done, from the fields _publish() sets.
func _command() -> Dictionary:
	if route.is_empty() or _ride == null or _ride.track == null:
		return {}
	var t: TrackRide = _ride.track
	var list: Array = []
	if launch > 0:
		list.append(TrackArea.track_speed(_ride_id, "launch", launch))
	for k: int in lifted:
		list.append(TrackArea.track_modify(_ride_id, k, "lift", 0))
	for i: int in trimmed.size():
		list.append(TrackArea.track_modify(_ride_id, trimmed[i], "brake", trim_speeds[i]))
	for i: int in take_off:
		var off: Dictionary = TrackArea.track_remove_last(_ride_id, true)
		# Refused as "changed" when the track is not the one it was found for.
		off["piece"] = t.segments[t.front_count - i].piece
		list.append(off)
	var builds: Dictionary = TrackBuilder.route_command(_park, _ride_id, route)
	list.append_array(builds.get("commands", []))
	if list.size() > TrackArea.MAX_BATCH:
		return {}
	return TrackArea.track_batch(_ride_id, list)


# Finding the way home -----------------------------------------------------

## A copy of the track with _k pieces off the front, and a closer for it.
func _make_cut() -> void:
	_cut = _cut_copy()
	# It never changes after this, and the search asks it often.
	_cut.guess_memo = true
	var start: TrackRide = _cut
	if not _lead.is_empty():
		start = with_lead(_cut, _lead)
		start.guess_memo = true
	_closer = TrackCloser.new(_park, _ride_id, true, false, start)
	_closer.drawn = _drawn_ok
	# The walk to the paths is the same for every closing of the ride.
	if _walk_known:
		_closer.use_walk(_walk_tiles)
	_closer.peek = _peeks > 0
	# After a brake run (BRAKE_RUN_LOOK), or one inside the way home
	# (CALM_LOOK).
	_run_look = 0
	if not _style_mode and not _lead.is_empty():
		_closer.far_first = _way_by_far
		@warning_ignore("integer_division")
		_run_look = maxi(CALM_LOOK, _way_nodes) if _calm_run_on else maxi(BRAKE_RUN_LOOK, _way_nodes * 3 / 2)
	# The way home after a Wild lead: a short first look, then the search
	# with trim brakes at once, which finds the most of them for the least
	# work (no gentle search first).
	if _style_mode and style == Style.WILD and not _lead.is_empty():
		_closer.quick_most = WILD_QUICK
		_closer.skip_gentle = true
	# A gentle way home is as calm as the player's own part, whatever the
	# lead before it.
	if _style_mode and style == Style.GENTLE:
		_closer.part_track = _cut
	_phase = Phase.CLOSE


## A copy of the track with _k pieces off the front, at the launch speed
## _cut_launch when set.
func _cut_copy() -> TrackRide:
	var c: TrackRide = _copy(_ride.track)
	for i: int in _k:
		c.remove_last(true)
	if _cut_launch > 0:
		c.launch_speed = float(_cut_launch) / 10.0
	return c


## The nodes spent on this finish, since Simple's when looking for a
## finish of a style: MAX_NODES is a ceiling for each.
func _spent() -> int:
	return nodes - _nodes_from


## The closer is done: test its way, or take more pieces off.
func _closed() -> void:
	if _k == 0 and _lead.is_empty() and not _closer.peek:
		_first_why = _closer.why
	if not _walk_known and _closer.walk_made:
		_walk_tiles = _closer.walk_tiles
		_walk_known = true
	trace.append("off %d: %s %s, %d nodes (%s)" % [_k, _closer.how, _closer.why, _closer.nodes, "; ".join(_closer.trace)])
	if not _lead.is_empty():
		# From the lead's end: a way home, else back to the best finish so far.
		if _closer.route.is_empty() or 1 + _closer.lifted.size() + _k + _lead.size() + _closer.route.size() > TrackArea.MAX_BATCH \
				or (_style_mode and _lead.size() + _closer.route.size() > ADDED_MOST):
			if not _closer.route.is_empty():
				trace.append("lead %d and way home %d pieces, %d off, %d chained: too many" % [_lead.size(), _closer.route.size(), _k, _closer.lifted.size()])
			_lead_failed()
			return
		# Simple stays short after a brake run (CALM_LONGER).
		if not _style_mode and _lead_capped and _calm_most > 0 and _lead.size() + _closer.route.size() > _calm_most:
			trace.append("brake run and way home %d pieces, %d at most" % [_lead.size() + _closer.route.size(), _calm_most])
			_lead_failed()
			return
		_homed = true
		if _style_mode and _is_shown(_k, _lead + _closer.route):
			trace.append("already shown")
			_lead = PackedStringArray()
			_next_candidate()
			return
		if _style_mode and style == Style.WILD:
			var skip: String = _wild_skip()
			if skip != "":
				trace.append("%s: %s by the guess, not tested" % [_cand_name(_cands[_cand]), skip])
				_lead = PackedStringArray()
				_next_candidate()
				return
		# A brake run inside the way keeps the way before it, and the trims on
		# the player's pieces with it.
		if not _calm_run_on:
			_trims = PackedInt32Array()
			_trim_tenths = PackedInt32Array()
	if not _closer.route.is_empty():
		_peeks = 0
		if _lead.is_empty():
			_way_nodes = _closer.nodes
			_way_by_far = _closer.by_far
		if 1 + _closer.lifted.size() + _k + _closer.route.size() > TrackArea.MAX_BATCH:
			trace.append("too long for one command")
			_next_cut(_k + 1)
			return
		_way = _lead.duplicate()
		_way.append_array(_closer.route)
		# The climbs the closer put the chain on, numbered on its copy, which
		# has the lead on: one of the lead gets it as its modifier.
		_chain = PackedInt32Array()
		var n: int = _cut.front_count
		for k: int in _closer.lifted:
			if k <= n:
				_chain.append(k)
			elif k <= n + _lead.size():
				var item: String = _way[k - n - 1]
				var q: TrackPiece = TrackCatalog.piece(item)
				if not item.contains(":") and q != null and TrackBuilder.modifier_fits(_ride.def, q, true, "lift"):
					_way[k - n - 1] = item + ":lift"
			else:
				_chain.append(k - _lead.size())
		# A brake run inside the way keeps the chain the best finish so far
		# put on the player's climbs, and its launch speed.
		_launch = _cut_launch
		if _calm_run_on and not _best.is_empty():
			for k: int in (_best["chain"] as PackedInt32Array):
				if k <= n and not _chain.has(k):
					_chain.append(k)
			_chain.sort()
			_launch = int(_best["launch"])
		_launch_fast = 0
		_launch_slow = 0
		_tests_here = 0
		_run = null
		_phase = Phase.TEST
		return
	# A quick look (PEEK_CUTS) that gets no way home: the next end, else the
	# full closings again from the first end looked at. A train that never
	# gets to this end goes back to them at once.
	if _closer.peek:
		_peeks -= 1
		if _peeks > 0 and _closer.why != "stall" and _k + 1 <= _ride.track.front_count:
			_next_cut(_k + 1)
		else:
			_peeks = 0
			trace.append("no quick way home: full closings from off %d" % _peek_from)
			_next_cut(_peek_from)
		return
	# No way at all, the searches ran out: the next ends get a quick look
	# first, once a finish.
	var peek: bool = _closer.why == "far" and not _style_mode and _peek_from < 0
	# A drawn way home is longer to find. Where the searches ran out first,
	# the same end is closed again without drawing, before pieces come off,
	# and so is every end after it: it is a hard one.
	if _closer.drawn and _closer.why == "far":
		_drawn_ok = false
		if peek:
			_peek_from = _k
			_peeks = PEEK_CUTS
		_phase = Phase.CUT
		return
	if peek:
		_peek_from = _k + 1
		_peeks = PEEK_CUTS
		_next_cut(_k + 1)
		return
	# A launched train that stops short may need a stronger launch, not fewer
	# pieces (_launch_step).
	if _closer.why == "stall" and not _launch_tried and TrackArea.speed_limits(_ride.def, "launch").y > 0 and _launches(_cut):
		_launch_tried = true
		_probe = null
		_phase = Phase.LAUNCH
		return
	# A train that never gets to the open end gets nowhere near any way home
	# that starts there: the pieces from the one it cannot get past come off.
	var more: int = _stall_cut(_cut) if _closer.why == "stall" else 1
	_next_cut(_k + more)


func _next_cut(k: int) -> void:
	if k > _ride.track.front_count or _spent() >= MAX_NODES:
		_give_up()
		return
	_k = k
	_phase = Phase.CUT


## No passing ride found: the first way home whose test failed, else none.
func _give_up() -> void:
	if _style_mode:
		_next_candidate()
		return
	if not _fallback.is_empty():
		_k = int(_fallback["k"])
		_way = _fallback["way"]
		_chain = _fallback["chain"]
		_launch = int(_fallback["launch"])
		trace.append("offers the first way, which fails its test")
		_take({"passes": false, "excitement": -1, "intensity": -1, "nausea": -1, "suits": -1, "pieces": _way.size(), "fail": str(_fallback.get("fail", ""))})
		return
	why = _first_why if _first_why != "" else "none"
	trace.append("no way: %s" % why)
	route = PackedStringArray()
	done = true
	_phase = Phase.DONE


## A finish found, said what its test found: Simple's, taken, or for
## Gentle and Wild kept to beat (_style_begin); one of the style, judged.
## Simple's, already shown: nothing more. One too long for one command
## (_too_big) is not taken (_too_long). _tested() keeps every finish it
## passes within one command, so this only stands guard.
func _take(said: Dictionary) -> void:
	if _too_big():
		_too_long(bool(said.get("passes", false)))
		return
	if style != Style.SIMPLE and not _style_mode:
		_simple = _snapshot(said)
		_style_begin()
		return
	if _style_mode and _cand >= 0 and _cand < _cands.size():
		_style_judge(said)
		return
	if _is_shown(_k, _way):
		_end_no_more()
		return
	if style == Style.SIMPLE:
		_simple = _snapshot(said)
	_final(said)


## Simple's finish as this finisher found it or was handed it (base), to
## hand to a Gentle or Wild finisher of the same ride and track ("Another
## one" passes the same): {} while it has none (not found yet, or no way
## home at all). Its own copy. Its key is the park as it was when the search
## began (_made_for), not as it is when it is handed on.
func base_out() -> Dictionary:
	if _simple.is_empty() or _ride == null or _ride.track == null:
		return {}
	return {"key": _made_for.duplicate(), "simple": _simple.duplicate(true), "cut_launch": _cut_launch, "drawn": _drawn_ok, "walk": _walkway().duplicate()}


## True when the finish on hand is more than one command takes
## (TrackArea.MAX_BATCH), counted as _command() counts it: the launch speed,
## the chain, the trims, the pieces off and the way.
func _too_big() -> bool:
	return (1 if _launch > 0 else 0) + _chain.size() + _trims.size() + _k + _way.size() > TrackArea.MAX_BATCH


## The finish on hand is too long for one command (_too_big): it is not
## offered (review R13-L2). A candidate of the style gives way to the next.
## Simple's looks again with one more piece off, its best and calming
## forgotten, as after a way whose test fails. A way whose test failed is
## not offered either: no way, as when there is none.
func _too_long(passes: bool) -> void:
	trace.append("too long for one command with its chain and trims")
	if _style_mode and _cand >= 0 and _cand < _cands.size():
		_next_candidate()
	elif not passes:
		_fallback = {}
		_give_up()
	else:
		_forget_best()
		_next_cut(_k + 1)


## The best finish so far and its calming forgotten: for the next candidate,
## or for Simple's next cut after one too long (_too_long).
func _forget_best() -> void:
	_best = {}
	_best_run = null
	_best_key = ""
	_calm_skip = PackedInt32Array()
	_calm_tests = 0
	_trial = Vector2i(-1, -1)
	_trims = PackedInt32Array()
	_trim_tenths = PackedInt32Array()
	_calm_runs = 0
	_calm_most = 0
	_calm_run_on = false
	_lead_capped = true
	_shift_at = -1
	_before_runs = {}
	_trial_kind = KIND_PLAIN
	_trial_at = -1
	_lean_skip = PackedInt32Array()
	_trim_skip = PackedInt32Array()
	_widen_skip = PackedInt32Array()
	_wide_skip = PackedInt32Array()


## What base must have been made for: this park object (never saved, so a
## base never outlives it), this ride and its type, its track as it is now
## (its version, pieces, trains and open end), and the world as it is now:
## what stands on it and its ground (World.shape_version), the land owned
## (land_version), path items (items_version), edge pieces changed in place
## (edge_version), and scenery added or taken away (next_scenery_id and the
## count: a wall put up bumps no version). A path laid since, a tile bought
## or sold, a wall put up, a hedge swapped for a gate: the base is not for
## this park as it is.
func _base_key() -> Array:
	var t: TrackRide = _ride.track
	var w: World = _park.world
	var e: Dictionary = t.end_state(true) if t.front_count >= 0 and t.front_count < t.segments.size() else {}
	return [_park.get_instance_id(), _ride_id, _ride.def.id if _ride.def != null else "", w.shape_version, w.land_version, w.items_version, w.edge_version, w.next_scenery_id, w.scenery_ids.size(),
		t.version, t.segments.size(), t.front_count, t.back_count, t.cars, t.train_count, t.lift_speed, t.launch_speed,
		e.get("tile", Vector2i.ZERO), int(e.get("dir", 0)), int(e.get("z", 0)), int(e.get("slope", 0)), int(e.get("bank", 0))]


## In the first step: Simple's finish from base, where it is for this ride's
## track as it is now, and the search of the style starts at once from it,
## as it would have once it found it (_take).
func _take_base() -> void:
	if base.is_empty() or style == Style.SIMPLE or _style_mode or done or _ride == null or _ride.track == null:
		return
	if not (base.get("key") is Array) or base["key"] != _made_for or not (base.get("simple") is Dictionary) or not (base.get("walk") is Dictionary):
		trace.append("the base is not for this track as it is: Simple's again")
		return
	_simple = (base["simple"] as Dictionary).duplicate(true)
	_cut_launch = int(base.get("cut_launch", 0))
	_drawn_ok = bool(base.get("drawn", true))
	_walk_tiles = (base["walk"] as Dictionary).duplicate()
	_walk_known = true
	_restore(_simple)
	trace.append("Simple's finish handed over")
	_style_begin()


## The key of the finish this ended with, for shown: "" while not done or
## with no route.
func finish_key() -> String:
	if not done or route.is_empty():
		return ""
	return key_of(take_off, route)


## The key of a finish that takes off pieces off and builds way: two
## finishes have the same key when they build the same pieces from the same
## open end, modifiers aside (a chain or a brake more is the same ride).
static func key_of(off: int, way: PackedStringArray) -> String:
	var pieces: PackedStringArray = PackedStringArray()
	for item: String in way:
		pieces.append(item.get_slice(":", 0))
	return "%d.%d.%08x" % [off, way.size(), ("%d|%s" % [off, ",".join(pieces)]).hash()]


## True when the finish that takes off pieces off and builds way was shown.
func _is_shown(off: int, way: PackedStringArray) -> bool:
	return not shown.is_empty() and shown.has(key_of(off, way))


## Every finish left to offer was shown already: done, with no route.
func _end_no_more() -> void:
	trace.append("nothing new to show")
	no_more = true
	route = PackedStringArray()
	lifted = PackedInt32Array()
	trimmed = PackedInt32Array()
	trim_speeds = PackedInt32Array()
	launch = 0
	take_off = 0
	guess = {}
	adds = {}
	forces = {}
	why = "no_more"
	done = true
	_phase = Phase.DONE


## The fields command() builds from, from the finish on hand.
func _publish() -> void:
	route = _way
	lifted = _chain
	lifted.sort()
	trimmed = _trims
	trim_speeds = _trim_tenths
	take_off = _k
	launch = _launch


## The finish on hand is the one: done in the next step (FINAL), once what
## it adds is worked out.
func _final(said: Dictionary) -> void:
	_publish()
	guess = said
	_said = said
	_phase = Phase.FINAL


## What the finish adds besides the track (see adds).
func _adds() -> Dictionary:
	var chain: PackedInt32Array = PackedInt32Array()
	for k: int in lifted:
		chain.append(k + 1)
	# The way home starts after what is left of the front end.
	var first: int = _ride.track.front_count - take_off + 1
	var brakes: int = 0
	for i: int in route.size():
		var mod: String = route[i].get_slice(":", 1) if route[i].contains(":") else ""
		if mod == "lift":
			chain.append(first + i + 1)
		elif mod == "brake":
			brakes += 1
	var trims: PackedInt32Array = PackedInt32Array()
	for k: int in trimmed:
		trims.append(k + 1)
	var under: int = 0
	for seg: TrackSegment in _way_segments():
		if TrackCloser.in_ground(_park.world, seg):
			under += 1
	return {"chain": chain, "brakes": brakes, "launch": float(launch) / 10.0, "off": take_off, "trims": trims, "under": under}


## How a way home turns and climbs, for tests and the bench: Vector4i(curves,
## turns the other way from the curve before, of those the ones with no
## other piece between the two curves, pieces that climb).
static func shape_of(way: PackedStringArray) -> Vector4i:
	var out: Vector4i = Vector4i.ZERO
	var last: int = 0
	var gap: int = 0
	for item: String in way:
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p != null and p.rise > 0:
			out.w += 1
		if p == null or p.turn == 0:
			gap += 1
			continue
		out.x += 1
		if last != 0 and p.hand != last:
			out.y += 1
			if gap == 0:
				out.z += 1
		last = p.hand
		gap = 0
	return out


## How many more pieces come off when a train stops before it reaches the
## open end of t, with the chain on each climb it stops on, as the closer
## would put it (TrackCloser.lifted_copy), up to TrackCloser.STALL_CLIMBS
## climbs, where the type may have the chain: all from the piece it then
## stops on to the end. At least 1. Pure.
func _stall_cut(t: TrackRide) -> int:
	var copy: TrackRide = _copy(t)
	var chain: bool = t.drive == "" and TrackBuilder.family_state(_park, _ride.def, "chain_lift") == "ok"
	var stop: int = copy.front_count
	for n: int in TrackCloser.STALL_CLIMBS + 1:
		var g: Dictionary = copy.guess()
		stop = int(g["stall_at"])
		if not bool(g["stalls"]) or stop < 1 or stop > copy.front_count:
			return 1
		if not chain:
			break
		var climb: PackedInt32Array = copy.climb_without_lift(stop)
		if climb.is_empty():
			var back: int = TrackArea._climb_behind(copy, stop)
			if back >= 0:
				climb = copy.climb_without_lift(back)
		var any: bool = false
		for k: int in climb:
			if not TrackBuilder.modifier_fits(_ride.def, TrackCatalog.piece(copy.segments[k].piece), true, "lift"):
				continue
			var seg: TrackSegment = copy.segments[k].copy()
			seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackSegment.FLAG_LIFT
			seg.brake_speed = 0
			copy.segments[k] = seg
			any = true
		if not any:
			break
		copy.refresh()
	return maxi(1, copy.front_count - stop + 1)


# The test on a copy ---------------------------------------------------------

## A planning copy that runs tests as the ride does (TrackEngineer._copy).
static func _copy(t: TrackRide) -> TrackRide:
	var c: TrackRide = t.plan_copy()
	c.friction = t.friction
	c.drag = t.drag
	return c


## The finished track as a copy: t with the chain on the pieces in chain and
## the way home built on, its brakes set as TrackBuilder.route_command sets
## them, the launch at launch_tenths (0: as it is), trim brakes on the
## segments in trims at the speeds in trim_tenths, and the trains that fit.
## Pure.
static func finished_copy(t: TrackRide, chain: PackedInt32Array, way: PackedStringArray, launch_tenths: int = 0, trims: PackedInt32Array = PackedInt32Array(), trim_tenths: PackedInt32Array = PackedInt32Array()) -> TrackRide:
	var plan: TrackRide = _copy(t)
	if launch_tenths > 0:
		plan.launch_speed = float(launch_tenths) / 10.0
	for i: int in mini(trims.size(), trim_tenths.size()):
		var trim: TrackSegment = plan.segments[trims[i]].copy()
		trim.flags = (trim.flags & TrackSegment.FLAG_STATION) | TrackSegment.FLAG_BRAKE
		trim.brake_speed = trim_tenths[i]
		plan.segments[trims[i]] = trim
	for k: int in chain:
		var seg: TrackSegment = plan.segments[k].copy()
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackSegment.FLAG_LIFT
		seg.brake_speed = 0
		plan.segments[k] = seg
	var speeds: PackedInt32Array = TrackBuilder.route_brakes(t, way)
	for i: int in way.size():
		var parts: PackedStringArray = way[i].split(":")
		var p: TrackPiece = TrackCatalog.piece(parts[0])
		if p == null or not plan.fits(p, true):
			break
		var built: TrackSegment = plan.make_segment(p, true)
		built.flags = (built.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(parts[1] if parts.size() > 1 else "")
		built.brake_speed = speeds[i]
		plan.add_segment(built, true, false)
	plan.refresh()
	plan.train_count = clampi(plan.train_count, 1, plan.max_trains())
	return plan


## The finished copy to test: in a search of a style, until a test of the
## candidate passes, its excitement guess first (Phase.GUESS).
func _start_test() -> void:
	nodes += COPY_COST
	_run = finished_copy(_cut, _chain, _way, _launch, _trims, _trim_tenths)
	_rest = null
	if _style_mode and not guess_off and (_best.is_empty() or guess_log):
		var from: int = _guess_from(_run)
		if from > 0:
			var lap: TrackLap = (_simple["run"] as TrackRide).last_lap()
			_rest = _run.rest_begin(from, lap.front_in[from], lap.front_state(from))
			_rest_m = _run.segment_start(_run.segments.size()) - _run.segment_start(from)
			_phase = Phase.GUESS
			return
		if guess_log:
			trace.append("GUESS %d -1 0 %d from -1" % [_cand, _finished_bonus(_run)])
	_begin_test()


## A slice of the guess's walk (_rest), GUESS_SLICE nodes at most and in a
## search of a style no more than its budget has left, so the search stops
## at the same place however its steps are sliced. At its end, _guessed().
## Returns the nodes it counts, at least 1.
func _guess_slice() -> int:
	var most: int = mini(GUESS_SLICE, maxi(1, node_budget - _spent())) if _style_mode else GUESS_SLICE
	var before: int = _rest.steps
	var over: bool = _run.rest_on(_rest, most * WALK_A_NODE)
	var cost: int = ceili(float(_rest.steps - before) / float(WALK_A_NODE))
	if not guess_log:
		nodes += cost
	if over:
		_guessed()
	return maxi(cost, 1)


## The guess's walk is over: a candidate whose guess says it can not be
## what the style promises, by more than GUESS_ROOM, is not tested and the
## next one is looked for. Where the walk says the train stops or runs off
## the platform's end, the test is not run either: the finish is mended as
## after a test that failed there (_unrun). Else its test.
func _guessed() -> void:
	var w: TrackRide.RestState = _rest
	_rest = null
	var e: int = -1
	var e_up: int = -1
	if w.out != null:
		e = int(TrackRatings.compute(w.out, _ride.def.track, 0.0)["excitement"])
		e_up = _uncut(w.out)
	if guess_log:
		trace.append("GUESS %d %d %.0f %d %s %d %d" % [_cand, e, _rest_m, _finished_bonus(_run), w.said if w.said != "" else "ok", w.stop_at, e_up])
	elif _best.is_empty() and (w.said == "stops" or w.said == "over"):
		_unrun(w)
		return
	elif e >= 0 and _best.is_empty():
		var se: int = int((_simple["said"] as Dictionary)["excitement"])
		var need: int = se + wild_more(se) if style == Style.WILD else se + 1
		nodes += TAKE_COST
		# Gentle by its excitement with no force cut (_uncut): calming its way
		# home can take a cut off (ride 53 of the beginner set).
		# Wild keeps the cut on purpose: it is what its forces cost it, and of the 80
		# wild tests this rule skips on that set none would have ended in a finish.
		var guess_e: int = clampi((e if style == Style.WILD else e_up) + _finished_bonus(_run), 0, 1000)
		if guess_e < need - GUESS_ROOM:
			trace.append("%s: excitement %d by the guess, Simple's %d, not tested" % [_cand_name(_cands[_cand]), guess_e, se])
			_run = null
			_next_candidate()
			return
	_begin_test()


## The guess's walk w says the train does not come round on the finished
## copy: the copy fails as its test would, where the walk says, and is
## mended as after that test (_tested). On the 220 beginner coasters every
## test the walk said this of failed so, at that piece (DESIGN 10.8). As
## after a test, the phase is TEST: a mend tests the mended copy next.
func _unrun(w: TrackRide.RestState) -> void:
	_phase = Phase.TEST
	_run.test_state = TrackRide.TestState.FAILED
	_run.fail_overrun = w.said == "over"
	_walk_came = w.came
	_run.fail_hazard = TrackRide.Hazard.CRASHED if w.said == "over" else TrackRide.Hazard.STALLED
	_run.hazard_segment = w.stop_at
	_tests_here += 1
	_tested(true)


## The excitement of m were its forces no harder than the warning limits
## (TrackRatings.G_LAT_LIMIT and the rest): with no force cut. Calming a
## finish can take its cut off, so this is about the most a calmed one gets.
func _uncut(m: RideMeasurements) -> int:
	var c: RideMeasurements = m.copy()
	c.g_lateral = minf(c.g_lateral, TrackRatings.G_LAT_LIMIT)
	c.g_vertical_max = minf(c.g_vertical_max, TrackRatings.G_UP_LIMIT)
	c.g_vertical_min = maxf(c.g_vertical_min, TrackRatings.G_DOWN_LIMIT)
	return int(TrackRatings.compute(c, _ride.def.track, 0.0)["excitement"])


## The test on the finished copy (_run) starts.
func _begin_test() -> void:
	_walk_came = -1.0
	_run.reset_trains()
	_run.start_test()
	_left = ceili(TrackRide.MAX_LAP * float(_run.trains.size() + 1) / TrackRide.TICK) + 2
	_far = 0
	_still = 0
	_seats_ready = false
	_judged_round = false
	tests += 1
	_tests_here += 1
	_phase = Phase.TEST


## Runs the test on the copy for about left nodes. Returns the nodes used:
## all that is left once the test is over, so what comes next starts in a
## step of its own.
func _test_slice(left: int) -> int:
	# The table of a spinning seat (TrackRide.seat_flips) takes a while on a
	# long track, 13 ms on ride 58 of the beginner set: it is worked out in a
	# step of its own before the first tick, not with the test's last one.
	# It counts no nodes, so the search is the same.
	if not _seats_ready:
		_seats_ready = true
		if _run.seat_spin():
			_run.seat_flips()
			return maxi(left, 1)
	var per: int = TICK_COST * maxi(1, _run.trains.size())
	@warning_ignore("integer_division")
	var most: int = maxi(1, left / per)
	var used: int = 0
	var hopeless: bool = false
	while used < most and _left > 0 and _run.test_state == TrackRide.TestState.RUNNING:
		_run.step()
		used += 1
		_left -= 1
		if _stuck():
			break
		if not _judged_round and _run.measurements != null and _run.test_state == TrackRide.TestState.RUNNING:
			_judged_round = true
			hopeless = _hopeless()
			if hopeless:
				break
	nodes += used * per
	ticks += used
	if hopeless:
		# Taken back as _tested() takes back a change that is no calmer.
		_run = null
		trace.append("test %d: no calmer once its first train is round" % tests)
		_back()
		if not _calm_step():
			_phase = Phase.TAKE
		return maxi(left, 1)
	if _run.test_state != TrackRide.TestState.RUNNING or _left <= 0:
		_tested()
		return maxi(left, 1)
	return maxi(used, 1) * per


## True, and the test over, when its first train has come to no new piece
## for STUCK_TICKS: it stopped or rocks somewhere. The fault is then at the
## furthest piece it came to.
func _stuck() -> bool:
	var lap: TrackLap = _run.last_lap()
	if lap == null or lap.done:
		return false
	while _far + 1 < lap.front_in.size() and lap.front_in[_far + 1] >= 0.0:
		_far += 1
		_still = 0
	_still += 1
	if _still < STUCK_TICKS:
		return false
	_run.test_state = TrackRide.TestState.FAILED
	_run.hazard_segment = _far
	return true


## The test on the copy is over: take a pass, else mend and test again, else
## look on with one more piece off. walked: the copy failed by the guess,
## untested (_unrun).
func _tested(walked: bool = false) -> void:
	var run: TrackRide = _run
	_run = null
	if run.test_state == TrackRide.TestState.RUNNING:
		run.test_state = TrackRide.TestState.FAILED
		run.hazard_segment = _far
	if guess_log and _style_mode:
		var passed: bool = run.test_state == TrackRide.TestState.PASSED
		trace.append("REAL %d %d %d %s %d" % [_cand, run.excitement if passed else -1, _finished_bonus(run) if passed else 0, "passed" if passed else _fault(run).replace(" ", "_"), run.hazard_segment])
	if run.test_state == TrackRide.TestState.PASSED:
		trace.append("test %d passed, %d trains" % [tests, run.trains.size()])
		if _too_big():
			# Made too long for one command by a mend's chain or a calming
			# trim: a calming change is taken back, a first finish gives way.
			if _best.is_empty():
				_too_long(true)
				return
			trace.append("too long for one command with its chain and trims")
			_back()
			if not _calm_step():
				_phase = Phase.TAKE
			return
		var pf: Dictionary = part_forces(run, _cut.front_count + 1, _cut.front_count + _way.size())
		if _style_mode and not _lead.is_empty() and not pf.is_empty():
			pf["lead"] = range_forces(run, _cut.front_count + 1 + _lead_from, _cut.front_count + _lead.size())
			# What it adds after the pieces it lays as Simple's way does.
			if _lead_from > 0:
				pf["past"] = range_forces(run, _cut.front_count + 1 + _lead_from, _cut.front_count + _way.size())
		_add_sum(pf, run)
		var said: Dictionary = _ratings(run)
		_note_rough(said, run, pf)
		# Simple stays short however it is calmed (CALM_LONGER).
		if _best.is_empty() and not _style_mode:
			_calm_most = ceili(float(_way.size()) * CALM_LONGER)
		if _best.is_empty() or _calmer(said, pf):
			if _calm_run_on and _before_runs.is_empty() and not _best.is_empty():
				_before_runs = {"best": _best, "run": _best_run, "key": _best_key}
			_shift_skips()
			_best = {"way": _way.duplicate(), "chain": _chain.duplicate(), "launch": _launch, "said": said, "forces": pf, "trims": _trims.duplicate(), "tenths": _trim_tenths.duplicate(), "lead": _lead.duplicate()}
			_best_run = run
			_best_key = key_of(_k, _way)
		else:
			trace.append("no calmer")
			_back()
		if not _calm_step():
			_phase = Phase.TAKE
		return
	if walked:
		trace.append("not tested: by the guess the train %s at piece %d" % ["runs off the platform" if run.fail_overrun else "stops", run.hazard_segment])
	else:
		trace.append("test %d failed: %s at piece %d" % [tests, _fault(run), run.hazard_segment])
	# A calming change after which the test fails is taken back.
	if not _best.is_empty():
		_back()
		if not _calm_step():
			_phase = Phase.TAKE
		return
	var more: int = _mend(run) if _tests_here < MAX_TESTS and _spent() < MAX_NODES else -1
	if more == 0:
		# Tested again, from the next step on.
		return
	if _style_mode:
		trace.append("the lead fails its test")
		_next_candidate()
		return
	if _fallback.is_empty() and not _too_big():
		_fallback = {"k": _k, "way": _way.duplicate(), "chain": _chain.duplicate(), "launch": _launch, "fail": _fault(run)}
	if more > 0:
		_next_cut(_k + more)
		return
	if _more_cuts < MORE_CUTS:
		_more_cuts += 1
		_next_cut(_k + 1)
		return
	# Still too fast: the drop comes from the top, so pieces further down it
	# do not help. Off to where the top is lower.
	if run.fail_overrun or run.fail_hazard == TrackRide.Hazard.TOO_FAST:
		var lower: int = _lower_cut(_k)
		if lower > 0:
			trace.append("off %d takes the top lower" % lower)
			_next_cut(lower)
			return
	_give_up()


## The fewest pieces off, more than k, that leave the player's part with a
## lower top than k off does (_top_kept), one piece of it left at least: -1
## when none does.
func _lower_cut(k: int) -> int:
	var t: TrackRide = _ride.track
	var n: int = t.front_count
	var top: int = _top_kept(t, n - k)
	for more: int in range(k + 1, n):
		if _top_kept(t, n - more) < top:
			return more
	return -1


## The top of the player's part with its first m pieces kept: the highest
## end of a piece, or where the last one comes level when it still climbs,
## by the fewest pieces (slope 2 to 1, then 1 to 0). Pure.
static func _top_kept(t: TrackRide, m: int) -> int:
	var top: int = t.segments[0].z_out
	for i: int in range(1, m + 1):
		top = maxi(top, t.segments[i].z_out)
	var last: TrackSegment = t.segments[m]
	var level: int = last.z_out
	var slope: int = last.slope_out
	while slope > 0:
		var p: TrackPiece = TrackCatalog.piece("slope_%d_%d" % [slope, slope - 1])
		if p == null:
			break
		level += p.rise
		slope -= 1
	return maxi(top, level)


# Calming the finish ------------------------------------------------------

## The limits the finish's own pieces are calmed to, from the rest's own
## peaks (part_forces "own"): as Vector3 there, FORCE_ROOM past the higher
## of those and FREE.
static func calm_limits(own: Vector3) -> Vector3:
	return Vector3(maxf(own.x, FREE.x) + FORCE_ROOM, maxf(own.y, FREE.y) + FORCE_ROOM, minf(own.z, FREE.z) - FORCE_ROOM)


## How far the finish pushes riders past its limits (calm_limits), counted
## as the ratings count g for intensity: sideways 1.5, up and down 1 each.
## 0 when it stays inside them. Pure.
static func roughness(pf: Dictionary) -> float:
	if pf.is_empty():
		return 0.0
	return _past_lim(pf["added"], calm_limits(pf["own"]))


## How far forces d go past limits lim, counted as roughness counts them.
static func _past_lim(d: Vector3, lim: Vector3) -> float:
	return 1.5 * maxf(0.0, d.x - lim.x) + maxf(0.0, d.y - lim.y) + maxf(0.0, lim.z - d.z)


## The limits this finish is calmed to, from the rest's own peaks: Simple's
## and Gentle's (calm_limits), and for Wild, the warning limits.
func _calm_lim(own: Vector3) -> Vector3:
	if _style_mode and style == Style.WILD:
		return Vector3(TrackRatings.G_LAT_LIMIT - FORCE_ROOM, TrackRatings.G_UP_LIMIT - FORCE_ROOM, TrackRatings.G_DOWN_LIMIT + FORCE_ROOM)
	return calm_limits(own)


## roughness() against this finish's own limits (_calm_lim).
func _rough(pf: Dictionary) -> float:
	if pf.is_empty():
		return 0.0
	return _past_lim(pf["added"], _calm_lim(pf["own"]))


## True when a passing finish (what its test said, and its forces) is better
## for riders than the best one so far: it suits more guests, or as many and
## pushes them less past its limits (roughness); for Simple, as much at its
## roughest and less on its pieces all told (past_sum), so a second rough
## turn calmed counts while the first stays as it was.
func _calmer(said: Dictionary, pf: Dictionary) -> bool:
	var a: int = int(said["suits"])
	var b: int = int((_best["said"] as Dictionary)["suits"])
	if a != b:
		return a > b
	var bf: Dictionary = _best["forces"]
	var now: float = _rough(pf)
	var was: float = _rough(bf)
	if absf(now - was) <= 0.01 and pf.has("sum") and bf.has("sum"):
		return float(pf["sum"]) < float(bf["sum"]) - 0.01
	return now < was - 0.01


## Simple: puts in forces pf of the test run how far the finish's own pieces
## go past its limits all told (past_sum, "sum").
func _add_sum(pf: Dictionary, run: TrackRide) -> void:
	if _style_mode or pf.is_empty():
		return
	pf["sum"] = past_sum(run, _cut.front_count + 1, _cut.front_count + _way.size(), _calm_lim(pf["own"]))


## How far the 0.25 s windows of the last test lap of run on its pieces from
## to to go past lim, each counted as roughness counts them, summed. Pure.
static func past_sum(run: TrackRide, from: int, to: int, lim: Vector3) -> float:
	var lap: TrackLap = run.last_lap()
	if lap == null or not lap.by_piece:
		return 0.0
	var out: float = 0.0
	for k: int in range(maxi(0, from), mini(to, lap.win_lat.size() - 1) + 1):
		if lap.win_hi[k] < -1.0e8:
			continue
		out += _past_lim(Vector3(lap.win_lat[k], lap.win_hi[k], lap.win_lo[k]), lim)
	return out


## True when forces g (sideways, the most and the least vertical, as
## part_forces gives them) go past the warning limits (TrackRatings). Pure.
static func past_limits(g: Vector3) -> bool:
	return g.x > TrackRatings.G_LAT_LIMIT or g.y > TrackRatings.G_UP_LIMIT or g.z < TrackRatings.G_DOWN_LIMIT


## Simple, by its best test so far: true when its own pieces go past the
## warning limits and the player's part stays within them, so it may lay a
## brake run inside its way home (_calm_run).
func _calm_needed() -> bool:
	if _style_mode or _best.is_empty():
		return false
	var pf: Dictionary = _best["forces"]
	return not pf.is_empty() and not past_limits(pf["own"]) and past_limits(pf["added"])


## Notes in a passing test's ratings (said) where the finished ride goes
## past the warning limits, for the screen (ToolText.finish_rough_words):
## "rough" is "own" where the player's part does, else "added" where the
## finish's own pieces do; "rough_what" says how (1 sideways, 2 into the
## seats, 3 out of them, the one furthest past as roughness counts them),
## "rough_g" the g felt that way, and for "added", "rough_turn" whether the
## piece of the finish that pushes hardest that way is a turn. Nothing when
## the ride stays within them. pf: part_forces of the test (run).
func _note_rough(said: Dictionary, run: TrackRide, pf: Dictionary) -> void:
	if pf.is_empty():
		return
	var part: String = "own" if past_limits(pf["own"]) else ("added" if past_limits(pf["added"]) else "")
	if part.is_empty():
		return
	var g: Vector3 = pf[part]
	var side: float = 1.5 * (g.x - TrackRatings.G_LAT_LIMIT)
	var up: float = g.y - TrackRatings.G_UP_LIMIT
	var down: float = TrackRatings.G_DOWN_LIMIT - g.z
	var what: int = 1 if side >= up and side >= down else (2 if up >= down else 3)
	said["rough"] = part
	said["rough_what"] = what
	said["rough_g"] = g.x if what == 1 else (g.y if what == 2 else g.z)
	if part == "added":
		said["rough_turn"] = _rough_turn(run, what)


## True when the piece of the finish's own pieces on the last lap of run
## that pushes riders hardest in the way what says (as _past) turns.
func _rough_turn(run: TrackRide, what: int) -> bool:
	var lap: TrackLap = run.last_lap()
	if lap == null or not lap.by_piece:
		return false
	var n: int = _cut.front_count
	var at: int = -1
	var most: float = -1.0e9
	for i: int in _way.size():
		var k: int = n + 1 + i
		if k >= lap.win_lat.size() or lap.win_hi[k] < -1.0e8:
			continue
		var v: float = lap.win_lat[k] if what == 1 else (lap.win_hi[k] if what == 2 else -lap.win_lo[k])
		if v > most:
			most = v
			at = i
	if at < 0:
		return false
	var p: TrackPiece = TrackCatalog.piece(_way[at].get_slice(":", 0))
	return p != null and (p.turn != 0 or p.family == "s_bend" or p.family == "helix")


## The test of a calming change on a ride of more than one train, once its
## first train is round and the others still run: true when what that lap
## found is no calmer (_calmer) than the best finish so far. Then the rest
## of the test changes nothing: a change that is no calmer is taken back
## whether the other trains get round or not. The measurements are the
## first train's, kept when it came in, and the ratings are worked out from
## them as the test works them out at its end. Not while the guesses are
## logged (guess_log), whose lines say what each whole test found.
func _hopeless() -> bool:
	if _best.is_empty() or guess_log or _run.trains.size() <= 1 or _run.measurements == null:
		return false
	var rated: Dictionary = TrackRatings.compute(_run.measurements, _run.def.track if _run.def != null else {}, 0.0)
	var said: Dictionary = {"suits": maxi(RideMath.suits_percent(int(rated["intensity"]), int(rated["nausea"])), 0)}
	var pf: Dictionary = part_forces(_run, _cut.front_count + 1, _cut.front_count + _way.size())
	_add_sum(pf, _run)
	return not _calmer(said, pf)


## Back to the best finish so far, the change on trial given up.
func _back() -> void:
	_way = (_best["way"] as PackedStringArray).duplicate()
	_chain = (_best["chain"] as PackedInt32Array).duplicate()
	_launch = int(_best["launch"])
	_trims = (_best["trims"] as PackedInt32Array).duplicate()
	_trim_tenths = (_best["tenths"] as PackedInt32Array).duplicate()
	_lead = (_best["lead"] as PackedStringArray).duplicate()
	# A lean, a trim or a wider curve taken back: the piece may still get
	# another, or a brake run.
	match _trial_kind:
		KIND_LEAN:
			_lean_skip.append(_trial.y)
		KIND_TRIM:
			_trim_skip.append(_trial_at)
		KIND_WIDEN:
			_widen_skip.append(_trial.y)
		KIND_WIDE:
			_wide_skip.append(_trial.y)
		_:
			if _trial.x >= 0:
				_calm_skip.append(_trial.x)
			if _trial.y >= 0:
				_calm_skip.append(_trial.y)
	_trial = Vector2i(-1, -1)
	_trial_kind = KIND_PLAIN
	_trial_at = -1
	_shift_at = -1
	_calm_run_on = false


## The change on trial is kept: the calm skips (pieces of the way given up)
## follow the pieces after it. Where a turn was made wider in the place of
## _shift_by + 1 pieces, those after come that many sooner and the new one
## is not given up; after a brake run inside the way, every piece from the
## run on is new. The other skip lists follow the same way.
func _shift_skips() -> void:
	_calm_run_on = false
	_trial_kind = KIND_PLAIN
	if _shift_at < 0:
		return
	_calm_skip = _shifted(_calm_skip)
	_lean_skip = _shifted(_lean_skip)
	_trim_skip = _shifted(_trim_skip)
	_widen_skip = _shifted(_widen_skip)
	_wide_skip = _shifted(_wide_skip)
	_shift_at = -1


## Pieces of the way (a skip list) as they are numbered after the change on
## trial is kept (_shift_skips).
func _shifted(list: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in list:
		if i < _shift_at:
			out.append(i)
		elif not _shift_all and i > _shift_at + _shift_by:
			out.append(i - _shift_by)
	return out


func _take_best() -> void:
	# Brake runs inside the way home that leave the ride past the warning
	# limits all the same make it longer for nothing: the finish without
	# them.
	var bf: Dictionary = _best["forces"]
	if not _before_runs.is_empty() and not bf.is_empty() and past_limits(bf["added"]):
		trace.append("past the warning limits after the brake runs: the finish without them")
		_best = _before_runs["best"]
		_best_run = _before_runs["run"]
		_best_key = str(_before_runs["key"])
	_before_runs = {}
	_way = _best["way"]
	_chain = _best["chain"]
	_launch = int(_best["launch"])
	_trims = _best["trims"]
	_trim_tenths = _best["tenths"]
	_lead = _best["lead"]
	forces = _best["forces"]
	var said: Dictionary = (_best["said"] as Dictionary).duplicate()
	if _best_run != null and _best_run.excitement >= 0:
		said["excitement"] = clampi(_best_run.excitement + _finished_bonus(_best_run), 0, 1000)
	_take(said)


## The scenery bonus the ride will have once finished as run is: its bonus
## now, changed by what the finished track's tiles change in it
## (RideBonus.compute on the ride with its track as it is and with run's:
## track under the ground counts as tunnel, and the scenery and water around
## the new pieces count), within the type's cap. Pure.
func _finished_bonus(run: TrackRide) -> int:
	# The ride's own track and the park stay as they are while the finish is
	# looked for: its bonus now is worked out once.
	if _bonus_now < 0:
		_bonus_now = int(RideBonus.compute(_park, TrackCloser.stand_in(_ride, _ride.track))["total"])
	var now: int = _bonus_now
	var after: int = int(RideBonus.compute(_park, TrackCloser.stand_in(_ride, run))["total"])
	var cap: int = RideBonus.CAP_STORY if _ride.def.id == RideBonus.STORY_RIDE else RideBonus.CAP_TRACKED
	return clampi(_ride.bonus + after - now, 0, cap)


## One change that calms the finish where its first piece in ride order
## pushes riders past its limits (calm_limits) in the best test so far: a
## flat curve with straights each side made one size wider where that alone
## takes it within them (_widen_at), else it leans into its turn where the
## type has leaning curves, else a trim brake on the nearest plain straight
## before the piece slows the train to take it within them, else the curve
## made wider where that pushes less. Else a brake run at the open end
## (_brake_run), and for Simple where its own pieces take the ride past the
## warning limits (_calm_needed), one inside the way home (_calm_run); then
## the pieces past the warning limits come first. Then it tests again, up
## to CALM_TESTS times. A change that makes the ride suit fewer guests, or
## push no less (_calmer), or fail, is taken back (_back): after a lean, a
## trim or a wider curve, only that kind is given up for the piece; after a
## brake run, the piece. False when there is nothing more to do.
func _calm_step() -> bool:
	if _calm_tests >= CALM_TESTS or _spent() >= MAX_NODES or _best_run == null or (_best["forces"] as Dictionary).is_empty():
		return false
	var lap: TrackLap = _best_run.last_lap()
	if lap == null or not lap.by_piece:
		return false
	var lim: Vector3 = _calm_lim((_best["forces"] as Dictionary)["own"])
	var must: bool = _calm_needed()
	var n: int = _cut.front_count
	# The first piece of the way past the warning limits that stays as it is
	# (given up, or nothing calms it), -1 while there is none: the ride stays
	# past them whatever comes after it, so no brake run inside the way home
	# is tried after it (it would be taken back, _take_best).
	var stuck: int = -1
	# Where Simple's own pieces take the ride past the warning limits, the
	# pieces past them come first: CALM_TESTS is soon spent.
	for first: bool in ([true, false] if must else [false]):
		for i: int in _way.size():
			var k: int = n + 1 + i
			if k >= lap.win_lat.size() or lap.win_hi[k] < -1.0e8:
				continue
			if _calm_skip.has(i):
				if first and stuck < 0 and _past_warn(lap, k):
					stuck = i
				continue
			if first and not _past_warn(lap, k):
				continue
			var what: int = _past(lap, k, lim)
			if what == 0:
				continue
			var c: int = _culprit(lap, i, what, n)
			var felt: float = lap.win_lat[k] if what == 1 else (lap.win_hi[k] if what == 2 else lap.win_lo[k])
			_trial_kind = KIND_PLAIN
			_trial_at = c
			# A flat curve made wider where that alone calms it, else a lean or
			# a trim before it, else made wider anyway where it pushes less so.
			var calmed: bool = not _calm_skip.has(c) and (_widen_at(lap, c, what, felt, lim, n, true) or _calm_at(lap, c, what, felt, lim, n) \
					or _widen_at(lap, c, what, felt, lim, n, false))
			if not calmed:
				_lead_capped = first or _past_warn(lap, k) or _lean_skip.has(c) or _trim_skip.has(c) or _widen_skip.has(c) or _wide_skip.has(c)
				if not _calm_skip.has(c) and (_brake_run(lap, c, what, felt, lim, n) or (must and stuck < 0 and _calm_run(lap, c, what, lim, n))):
					_trial.x = i
					_calm_tests += 1
					return true
				trace.append("piece %d of the way (%s, %.2f g at %.1f m/s) stays" % [i, ["", "sideways", "up", "down"][what], felt, lap.in_speed[k]])
				_calm_skip.append(i)
				if first and stuck < 0:
					stuck = i
				continue
			_trial.x = i
			_calm_tests += 1
			_run = null
			_phase = Phase.TEST
			return true
	return false


## True when segment k of a test lap pushes riders past the warning limits
## (TrackRatings) by its 0.25 s windows.
static func _past_warn(lap: TrackLap, k: int) -> bool:
	return lap.win_lat[k] > TrackRatings.G_LAT_LIMIT or lap.win_hi[k] > TrackRatings.G_UP_LIMIT or lap.win_lo[k] < TrackRatings.G_DOWN_LIMIT


## What pushes riders past lim on segment k of a test lap, by its 0.25 s
## windows: 0 nothing, 1 sideways, 2 into the seat, 3 out of it; the one
## furthest past, counted as roughness counts them.
static func _past(lap: TrackLap, k: int, lim: Vector3) -> int:
	var side: float = 1.5 * (lap.win_lat[k] - lim.x)
	var up: float = lap.win_hi[k] - lim.y
	var down: float = lim.z - lap.win_lo[k]
	if maxf(side, maxf(up, down)) <= 0.0:
		return 0
	if side >= up and side >= down:
		return 1
	return 2 if up >= down else 3


## The piece of the way that makes a force past the limits felt on piece i
## of the way (what as _past): of i and its neighbours on the way, the one
## whose own samples, not averaged, push hardest that way.
func _culprit(lap: TrackLap, i: int, what: int, n: int) -> int:
	var out: int = i
	var most: float = -1.0e9
	for j: int in range(maxi(0, i - 1), mini(_way.size(), i + 2)):
		var k: int = n + 1 + j
		var v: float = lap.now_lat[k] if what == 1 else (lap.now_hi[k] if what == 2 else -lap.now_lo[k])
		if v > most:
			most = v
			out = j
	return out


## Calms piece c of the way, which makes riders feel felt (what as _past):
## a flat or leaning curve that pushes sideways leans into its turn as much
## as suits the speed there (_lean_for), with the like pieces right before
## and after it (the two halves of a U-turn lean as one); else the nearest
## plain straight before it (before that run of like pieces, for a turn)
## gets a trim brake, or its trim a lower speed, so the train takes the
## piece within lim (_calm_speed). False when neither helps.
func _calm_at(lap: TrackLap, c: int, what: int, felt: float, lim: Vector3, n: int) -> bool:
	var item: String = _way[c]
	var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
	if p == null:
		return false
	var k: int = n + 1 + c
	var v: float = maxf(lap.in_speed[k], lap.in_speed[k + 1] if k + 1 < lap.in_speed.size() else 0.0)
	# The run of like pieces c is part of, where it turns.
	var a: int = c
	var b: int = c
	while p.turn != 0 and a > 0 and _way[a - 1] == item:
		a -= 1
	while p.turn != 0 and b + 1 < _way.size() and _way[b + 1] == item:
		b += 1
	var leaned: bool = false
	for x: int in range(a, b + 1):
		leaned = leaned or _lean_skip.has(x)
	if what == 1 and not leaned and (p.family.begins_with("curve_") or p.family == "lean_curve") and not item.contains(":") and p.slope_in == 0 and p.slope_out == 0 and p.bank_in == 0 and p.bank_out == 0:
		var lean: String = _lean_for(c, p, v, lim)
		if lean != "":
			for x: int in range(a, b + 1):
				var kx: int = n + 1 + x
				var vx: float = maxf(lap.in_speed[kx], lap.in_speed[kx + 1] if kx + 1 < lap.in_speed.size() else 0.0)
				var lx: String = lean if x == c else _lean_for(x, p, vx, lim)
				if lx != "":
					_way[x] = lx
			_trial.y = c
			_trial_kind = KIND_LEAN
			trace.append("leans the way's piece %d" % c if a == b else "leans the way's pieces %d to %d" % [a, b])
			return true
	if _trim_skip.has(c):
		return false
	# The nearest straight of the run of straights right before it.
	var j: int = a - 1
	while j >= 0 and _way[j] != "straight" and TrackBuilder.trim_of(_way[j]) < 0 and _way[j].get_slice(":", 0) == "straight":
		j -= 1
	var want: float = _calm_speed(p, v, what, felt, lim)
	if j < 0 or (_way[j] != "straight" and TrackBuilder.trim_of(_way[j]) < 0):
		# No straight of the way: the player's own last flat straight, when
		# only straights lie between it and the piece.
		return j < 0 and _trim_own(lap, a, c, v, want, n)
	# What the train gains or loses from the end of the straight to the piece.
	var after: int = n + 2 + j
	var v_after: float = lap.in_speed[after] if after < lap.in_speed.size() and lap.in_speed[after] >= 0.0 else v
	var gain2: float = v * v - v_after * v_after
	var tenths: int = maxi(floori(sqrt(maxf(want * want - gain2, 0.0)) * 10.0), TRIM_SLOWEST)
	var now: int = TrackBuilder.trim_of(_way[j])
	var v_j: float = lap.in_speed[n + 1 + j]
	if (now >= 0 and tenths >= now) or float(tenths) >= v_j * 10.0 - 5.0:
		return false
	_way[j] = "straight:brake:%d" % tenths
	_trial.y = j
	_trial_kind = KIND_TRIM
	trace.append("trim at %.1f m/s on the way's piece %d" % [float(tenths) / 10.0, j])
	return true


## A trim brake on the player's last built piece when it is a flat straight
## with no modifier and every piece of the way before piece first (c, or the
## first of the run of like pieces c is part of) is a straight, set so the
## train comes to c at want m/s: the way home starts right at a turn the
## train takes too fast. False when there is no such straight or the trim
## would not slow the train.
func _trim_own(lap: TrackLap, first: int, c: int, v: float, want: float, n: int) -> bool:
	if n < 1 or _trims.has(n):
		return false
	var seg: TrackSegment = _cut.segments[n]
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	if p == null or not p.is_flat_straight() or seg.flags != 0 or not TrackBuilder.modifier_fits(_ride.def, p, true, "brake"):
		return false
	for i: int in first:
		if _way[i].get_slice(":", 0) != "straight":
			return false
	var after: int = n + 1
	var v_after: float = lap.in_speed[after] if after < lap.in_speed.size() and lap.in_speed[after] >= 0.0 else v
	var gain2: float = v * v - v_after * v_after
	var tenths: int = maxi(floori(sqrt(maxf(want * want - gain2, 0.0)) * 10.0), TRIM_SLOWEST)
	if float(tenths) >= lap.in_speed[n] * 10.0 - 5.0:
		return false
	_trims.append(n)
	_trim_tenths.append(tenths)
	_trial.y = c
	_trial_kind = KIND_TRIM
	trace.append("trim at %.1f m/s on the player's piece %d" % [float(tenths) / 10.0, n + 1])
	return true


## A brake run at the open end, where piece c of the way pushes riders past
## lim (what and felt as in _calm_step) and nothing on the way can slow the
## train for it: every piece of the way before c is level, so the train
## comes to c about as fast as to the open end. The run is trim brakes on
## flat straights set to the speed c takes calmly (_calm_speed), as many as
## take that much speed off, BRAKE_RUN_MOST at most: a brake slows the train
## by BRAKE_DECEL while any car is on it, over the run and the train's
## length. Only once a finish, where the open end is level and the type may
## have brakes, and only the pieces that fit (_lead_fits). Then the closer
## looks again from the end of the run (_make_cut). False when there is none.
func _brake_run(lap: TrackLap, c: int, what: int, felt: float, lim: Vector3, n: int) -> bool:
	if _brake_run_tried or _style_mode or not _lead.is_empty() or _spent() >= MAX_NODES:
		return false
	var straight: TrackPiece = TrackCatalog.piece("straight")
	var e: Dictionary = _cut.end_state(true)
	if straight == null or int(e["slope"]) != 0 or int(e["bank"]) != 0 or not TrackBuilder.modifier_fits(_ride.def, straight, true, "brake"):
		return false
	for i: int in c:
		var q: TrackPiece = TrackCatalog.piece(_way[i].get_slice(":", 0))
		if q == null or q.rise != 0 or q.slope_in != 0 or q.slope_out != 0:
			return false
	var p: TrackPiece = TrackCatalog.piece(_way[c].get_slice(":", 0))
	var k: int = n + 1 + c
	if p == null or k + 1 >= lap.in_speed.size():
		return false
	var v: float = maxf(lap.in_speed[k], lap.in_speed[k + 1])
	var want: float = _calm_speed(p, v, what, felt, lim)
	var drop2: float = v * v - want * want
	if drop2 <= 1.0:
		return false
	# Braked over 4 m a piece and the train's length: v^2 falls by 2 a d.
	var braked: float = drop2 / (2.0 * TrackRide.BRAKE_DECEL) - _cut.train_length()
	var count: int = clampi(ceili(braked / straight.length), 1, BRAKE_RUN_MOST)
	var tenths: int = maxi(floori(want * 10.0), TRIM_SLOWEST)
	var plan: TrackRide = _copy(_cut)
	var run: PackedStringArray = PackedStringArray()
	for i: int in count:
		if not _lead_fits(plan, straight):
			break
		var seg: TrackSegment = plan.make_segment(straight, true)
		seg.flags = TrackSegment.FLAG_BRAKE
		seg.brake_speed = tenths
		plan.add_segment(seg, true)
		run.append("straight:brake:%d" % tenths)
	_brake_run_tried = true
	if run.is_empty():
		return false
	_lead = run
	_trial.y = c
	# Every piece of the way after the run is new.
	_shift_at = 0
	_shift_all = true
	trace.append("brake run of %d at %.1f m/s for the way's piece %d" % [run.size(), float(tenths) / 10.0, c])
	_phase = Phase.CUT
	return true


## Simple: a brake run inside the way home, where piece c of it pushes
## riders past the warning limits (what as _past) and nothing nearer slows
## the train for it; first, where c is a curve that one size wider with the
## same lean alone takes within them, that (_wide_run). A brake run of all
## the brakes it wants, where they fit, comes next, as it slows the train
## for the rest of the way home too; else a curve wider still or leaning
## more that alone does (_wide_run); else as few brakes as will do. The way
## up to its last piece before
## c that ends level and unbanked and does not turn stays, as the lead (none
## where the way has no such piece and the open end is level); trim brakes
## on flat straights come after it, set to the speed c takes within lim
## (_calm_speed, by c's own 0.25 s windows) less what the train gains from
## there to c, as many as take that much speed off as _brake_run counts
## them (_run_need), and no more than leave room for about as many pieces
## again on the way back within _calm_most. Where the room is too small for
## that many, fewer, so long as they take c within the warning limits; none
## where even those do not fit. Then the closer looks again from the end of
## the run (_make_cut, CALM_LOOK). CALM_RUNS at most a finish, and only the
## pieces that fit (_lead_fits). False when there is none.
func _calm_run(lap: TrackLap, c: int, what: int, lim: Vector3, n: int) -> bool:
	if _style_mode or _calm_runs >= CALM_RUNS or _calm_most <= 0 or _spent() >= MAX_NODES:
		return false
	_lead_capped = true
	var k: int = n + 1 + c
	if k + 1 >= lap.in_speed.size() or lap.win_hi[k] < -1.0e8:
		return false
	var felt: float = lap.win_lat[k] if what == 1 else (lap.win_hi[k] if what == 2 else lap.win_lo[k])
	var warn: Vector3 = Vector3(TrackRatings.G_LAT_LIMIT, TrackRatings.G_UP_LIMIT, TrackRatings.G_DOWN_LIMIT)
	if (what == 1 and felt <= warn.x) or (what == 2 and felt <= warn.y) or (what == 3 and felt >= warn.z):
		return false
	var p: TrackPiece = TrackCatalog.piece(_way[c].get_slice(":", 0))
	if p == null:
		return false
	var wide: bool = what == 1 and not _wide_skip.has(c)
	if wide and _wide_run(lap, c, p, felt, n, false):
		return true
	if _brakes_inside(lap, c, what, felt, lim, warn, n, p, true):
		return true
	if wide and _wide_run(lap, c, p, felt, n, true):
		return true
	return _brakes_inside(lap, c, what, felt, lim, warn, n, p, false)


## The brake run of _calm_run, for piece c of the way (p), as it says. With
## full, only a run of all the brakes it wants, where they fit, and nothing
## said. False when there is none.
func _brakes_inside(lap: TrackLap, c: int, what: int, felt: float, lim: Vector3, warn: Vector3, n: int, p: TrackPiece, full: bool) -> bool:
	var k: int = n + 1 + c
	var straight: TrackPiece = TrackCatalog.piece("straight")
	if straight == null or not TrackBuilder.modifier_fits(_ride.def, straight, true, "brake"):
		return false
	# The last piece before c that ends level and unbanked and does not turn
	# (the turns right before c come after the run), else the open end where
	# it is level.
	var j: int = c - 1
	while j >= 0:
		var q: TrackPiece = TrackCatalog.piece(_way[j].get_slice(":", 0))
		if q != null and q.slope_out == 0 and q.bank_out == 0 and q.turn == 0 and q.family != "s_bend":
			break
		j -= 1
	if j < 0:
		var e: Dictionary = _cut.end_state(true)
		if int(e["slope"]) != 0 or int(e["bank"]) != 0:
			return false
	var v: float = maxf(lap.in_speed[k], lap.in_speed[k + 1])
	var after: int = n + 2 + j
	var v_j: float = lap.in_speed[after] if after < lap.in_speed.size() and lap.in_speed[after] >= 0.0 else v
	# What the train gains (or loses) from the end of piece j to c.
	var gain2: float = v * v - v_j * v_j
	var train: float = _cut.train_length()
	var calm: Vector2 = _run_need(p, v, what, felt, lim, v_j, gain2, train, straight.length)
	# Room for about as many pieces again on the way back; else, for the
	# fewest that take c within the warning limits, room for the run alone,
	# should the way home after it come out shorter (_closed checks).
	@warning_ignore("integer_division")
	var room: int = (_calm_most - _way.size()) / 2
	var need: int = int(calm.x)
	if need < 1 or (full and need > room):
		return false
	var least: int = need if need <= room else int(_run_need(p, v, what, felt, warn, v_j, gain2, train, straight.length).x)
	if least > _calm_most - _way.size():
		trace.append("no room for a brake run before the way's piece %d (%d wanted, room for %d)" % [c, least, _calm_most - _way.size()])
		return false
	var count: int = need if need <= room else least
	var tenths: int = maxi(floori(calm.y * 10.0), TRIM_SLOWEST)
	var lead: PackedStringArray = _way.slice(0, j + 1)
	var plan: TrackRide = with_lead(_cut, lead)
	if plan.front_count != n + lead.size():
		return false
	var run: PackedStringArray = PackedStringArray()
	for x: int in count:
		if not _lead_fits(plan, straight):
			break
		var seg: TrackSegment = plan.make_segment(straight, true)
		seg.flags = TrackSegment.FLAG_BRAKE
		seg.brake_speed = tenths
		plan.add_segment(seg, true)
		run.append("straight:brake:%d" % tenths)
	if run.size() < least:
		if not full:
			trace.append("a brake run before the way's piece %d does not fit" % c)
		return false
	_calm_runs += 1
	lead.append_array(run)
	_lead = lead
	_calm_run_on = true
	_shift_at = j + 1
	_shift_all = true
	_trial.y = c
	trace.append("brake run of %d at %.1f m/s after the way's piece %d, for its piece %d (%d wanted, room for %d)" % [run.size(), float(tenths) / 10.0, j, c, need, room])
	_phase = Phase.CUT
	return true


## How many trim brakes a brake run needs to bring the train to piece p
## within lim (_calm_speed from v, where the test felt felt, what as
## _past), from v_j at the start of the run and gaining gain2 (in v^2) from
## there to p, and the speed they trim to: Vector2(count, m/s). As
## _brake_run counts them: a brake slows the train by BRAKE_DECEL while any
## car is on it, over the run (piece_m a piece) and the train's length
## (train, m). Count 0 when the train is slow enough already. Pure.
static func _run_need(p: TrackPiece, v: float, what: int, felt: float, lim: Vector3, v_j: float, gain2: float, train: float, piece_m: float) -> Vector2:
	var want: float = _calm_speed(p, v, what, felt, lim)
	var slow: float = float(TRIM_SLOWEST) / 10.0
	var u: float = sqrt(maxf(want * want - gain2, slow * slow))
	var drop2: float = v_j * v_j - u * u
	if drop2 <= 1.0:
		return Vector2(0.0, u)
	var braked: float = drop2 / (2.0 * TrackRide.BRAKE_DECEL) - train
	return Vector2(float(maxi(1, ceili(braked / maxf(piece_m, 0.1)))), u)


## Simple: piece c of the way, a flat or leaning curve that pushes riders
## past the warning limits sideways (felt, by its own 0.25 s windows), a
## size or more wider in its place, leaning as much or more
## (_wider_curves: the smallest first, and of each size first the lean it
## has, then the steeper ones): the first the type may have that fits
## (_lead_fits) and, by the pieces' own forces at the speed there, alone
## takes the turn within them, sideways and into the seats. Without more,
## only the first of them, one size wider with the same lean; with more,
## only the others. The way up to c stays as the lead, the wider curve ends
## it, and the closer looks again from there (_make_cut, CALM_LOOK), within
## _calm_most as after a brake run. Counts as one of the CALM_RUNS. False
## when there is no such curve.
func _wide_run(lap: TrackLap, c: int, p: TrackPiece, felt: float, n: int, more: bool) -> bool:
	var parts: Array = Leads._curve_parts(_way[c])
	if parts.is_empty():
		return false
	var k: int = n + 1 + c
	var v: float = maxf(lap.in_speed[k], lap.in_speed[k + 1])
	var lead: PackedStringArray = _way.slice(0, c)
	var plan: TrackRide = null
	var id: String = ""
	var size: String = ""
	var wider: float = 0.0
	var cands: Array[Array] = _wider_curves(parts)
	for x: int in (range(1, cands.size()) if more else range(mini(1, cands.size()))):
		var cand: Array = cands[x]
		var q: TrackPiece = TrackCatalog.piece(str(cand[0]))
		if q == null or not TrackBuilder.piece_allowed(_park, _ride.def, q):
			continue
		var qf: Vector3 = q.forces(v)
		var w: float = felt * qf.x / maxf(p.forces(v).x, 0.01)
		if w > TrackRatings.G_LAT_LIMIT - FORCE_ROOM or qf.y > TrackRatings.G_UP_LIMIT - FORCE_ROOM:
			continue
		if plan == null:
			plan = with_lead(_cut, lead)
			if plan.front_count != n + lead.size():
				return false
		if not _lead_fits(plan, q):
			continue
		id = str(cand[0])
		size = str(cand[1])
		wider = w
		break
	if id.is_empty():
		return false
	lead.append(id)
	_calm_runs += 1
	_lead = lead
	_calm_run_on = true
	_trial_kind = KIND_WIDE
	_shift_at = c
	_shift_all = true
	_trial.y = c
	trace.append("the way's piece %d made %s (%s, %.2f g by the guess), the way home looked for again after it" % [c, size, id, wider])
	_phase = Phase.CUT
	return true


## The curves that may take the place of a curve (TrackLeads._curve_parts
## gives its parts): each size wider than it, up to large, the smallest
## first; of each size the lean it has first, then each steeper lean
## (levels 1 and 2). Each is [id, size]. Pure.
static func _wider_curves(parts: Array) -> Array[Array]:
	var out: Array[Array] = []
	var hand: String = str(parts[1])
	var level: int = int(parts[3]) if bool(parts[2]) else 0
	var sizes: PackedStringArray = ["tight", "small", "medium", "large"]
	var at: int = sizes.find(str(parts[0]))
	if at < 0:
		return out
	for i: int in range(at + 1, sizes.size()):
		for lean: int in range(level, 3):
			if lean == 0:
				out.append(["curve_%s_%s" % [sizes[i], hand], sizes[i]])
			else:
				out.append(["lean_curve_%s_%s_b%d" % [sizes[i], hand, lean], sizes[i]])
	return out


## Piece c of the way, a flat curve that pushes riders past lim sideways
## (felt, by the 0.25 s windows of the piece looked at), with plain
## straights right before and after it, made one size wider in their place
## on the same tiles (TrackLeads._turn_change's sizes: tight or small with
## one straight each side, medium with two): where the type may have the
## wider curve, it fits there (_fits_over), and by the pieces' own forces at
## the speed there it pushes riders clearly less. With enough, only where
## that alone takes the train within lim. Not in a lead (the pieces of the
## way before _lead.size() stay as they are). Then it tests again.
func _widen_at(lap: TrackLap, c: int, what: int, felt: float, lim: Vector3, n: int, enough: bool) -> bool:
	if what != 1 or _widen_skip.has(c):
		return false
	var parts: Array = Leads._curve_parts(_way[c])
	if parts.is_empty() or bool(parts[2]):
		return false
	var size: String = ""
	var side: int = 1
	match str(parts[0]):
		"tight":
			size = "small"
		"small":
			size = "medium"
		"medium":
			size = "large"
			side = 2
	if size.is_empty() or c - side < _lead.size() or c + side >= _way.size():
		return false
	for x: int in side:
		if _way[c - 1 - x] != "straight" or _way[c + 1 + x] != "straight":
			return false
	var id: String = "curve_%s_%s" % [size, str(parts[1])]
	var p: TrackPiece = TrackCatalog.piece(_way[c])
	var q: TrackPiece = TrackCatalog.piece(id)
	if p == null or q == null or not TrackBuilder.piece_allowed(_park, _ride.def, q):
		return false
	if Leads._shift([id]) != Leads._shift(Array(_way.slice(c - side, c + side + 1))):
		return false
	var k: int = n + 1 + c
	var v: float = maxf(lap.in_speed[k], lap.in_speed[k + 1] if k + 1 < lap.in_speed.size() else 0.0)
	var now: float = p.forces(v).x
	var wider: float = felt * q.forces(v).x / maxf(now, 0.01)
	if wider >= felt - FORCE_ROOM or (enough and wider > lim.x - FORCE_ROOM):
		return false
	if not _fits_over(c - side, c + side, q):
		return false
	var way: PackedStringArray = _way.slice(0, c - side)
	way.append(id)
	way.append_array(_way.slice(c + side + 1))
	_way = way
	_shift_at = c - side
	_shift_by = 2 * side
	_shift_all = false
	_trial.y = c
	_trial_kind = KIND_WIDEN
	trace.append("the way's piece %d made %s" % [c, size])
	return true


## No way home from the end of the lead on trial: back to the best finish so
## far, and calming goes on from there.
func _lead_failed() -> void:
	trace.append("no way home after the lead")
	_lead = PackedStringArray()
	_lead_homeless = true
	if _style_mode:
		_next_candidate()
		return
	if _best.is_empty():
		_give_up()
		return
	_back()
	if not _calm_step():
		_phase = Phase.TAKE


# Gentle and Wild -----------------------------------------------------------

## Simple's finish is kept (_simple): now the finishes of the style. Their
## candidates: plan variant % 3 first, whole and then with half its blocks,
## then the other plans the same way. A Gentle finish reads the next plan
## from its end and turns the last plan the other way first, so the first
## three variants never try the same lead: plan p as written is variant p's
## own, read from its end variant p - 1's, turned the other way p - 2's.
func _style_begin() -> void:
	_style_mode = true
	_nodes_from = nodes
	_brake_run_tried = true
	var code: int = _leads_style()
	var first: int = posmod(variant, 3)
	for j: int in 3:
		var plan: int = posmod(first + j, 3)
		var form: int = j
		var full: int = Leads.plan_blocks(code, plan)
		_cands.append(Vector3i(plan, full, form))
		@warning_ignore("integer_division")
		var half: int = (full + 1) / 2
		if half < full:
			_cands.append(Vector3i(plan, half, form))
	# Simple's way changed in the style first, kept aside: taken when no
	# lead comes to a finish of the style.
	_cands.push_front(Vector3i(RESHAPE, 0, 0))
	_round_cands = _cands.size()
	_cand_off.resize(_cands.size())
	_cand_off.fill(0)
	_leads_cand = -1
	_passed_cand = -1
	_straight_cand = -1
	var said: Dictionary = _simple["said"]
	trace.append("simple: passes %s, E %d, I %d, suits %d, %d pieces" % [said["passes"], int(said["excitement"]), int(said["intensity"]), int(said["suits"]), int(said["pieces"])])
	_cand = -1
	_next_candidate()


func _leads_style() -> int:
	return Leads.GENTLE if style == Style.GENTLE else Leads.WILD


## The next candidate's lead, laid a block a step (Phase.LEAD), from
## Simple's open end and launch; at the end of them, _style_end().
func _next_candidate() -> void:
	# A Wild lead that turned first for room (TrackLeads.turned) and found no
	# way home after it goes again, straight on: the turn can lead into a
	# corner where straight on would not.
	if style == Style.WILD and _cand >= 0 and _cand == _leads_cand and _cand != _straight_cand and _cand != _passed_cand and _lead_turned and _lead_homeless:
		_straight_cand = _cand
		trace.append("%s again, straight on" % _cand_name(_cands[_cand]))
		_cand -= 1
	_cand += 1
	while _cand < _cands.size() and _same.has(_cands[_cand]):
		trace.append("%s: the same lead as the whole plan" % _cand_name(_cands[_cand]))
		_cand += 1
	# Wild takes the best of the first plan, in the variant's order, that
	# comes to one: each variant its own.
	if style == Style.WILD and not _pick.is_empty() and _cand < _cands.size():
		var nc: Vector3i = _cands[_cand]
		if Vector2i(nc.x, nc.z) != _pick_group:
			_cand = _cands.size()
	# No lead came to a way home: every candidate again, one more piece off.
	if _cand >= _cands.size() and style == Style.WILD and not _homed and _off_round < MORE_OFF and int(_simple["k"]) + _off_round + 1 < _ride.track.front_count \
			and 2 * _spent() < node_budget and _spent() < MAX_NODES:
		_off_round += 1
		trace.append("boxed in: %d more of the player's pieces off" % _off_round)
		_same.clear()
		for i: int in _round_cands:
			_cands.append(_cands[i])
			_cand_off.append(_off_round)
	if _cand >= _cands.size() or _spent() >= MAX_NODES or _spent() >= node_budget:
		if _cand < _cands.size() and _spent() >= node_budget:
			out_of_nodes = true
			trace.append("out of nodes")
		_cand = _cands.size()
		_style_end()
		return
	_forget_best()
	_lead = PackedStringArray()
	_lead_from = 0
	_run = null
	_k = int(_simple["k"]) + _cand_off[_cand]
	var c: Vector3i = _cands[_cand]
	if c.x == RESHAPE:
		# Only from Simple's own open end, and once.
		if _cand_off[_cand] > 0 or (_simple["way"] as PackedStringArray).size() < 2:
			_next_candidate()
			return
		_leads = Leads.new(_park, _ride, _reshape_cut(), _leads_style(), 0, 1, _lead_room(), _style_lim(), _walkway(), _hand_seed(0), [], false, false, Leads.MOST)
		_leads_cand = _cand
		_lead_turned = false
		_lead_homeless = false
		_leads.follow_way(_simple_items(), _lead_total() - 1)
		_phase = Phase.LEAD
		return
	# A Gentle lead starts with the brakes Simple's way home starts with:
	# the train comes too fast to the open end for a calm ride.
	var first: Array = []
	if style == Style.GENTLE:
		for item: String in (_simple["way"] as PackedStringArray):
			if not item.begins_with("straight:brake"):
				break
			first.append(item)
	# Variants 3 to 5 turn the other way first from 0 to 2.
	@warning_ignore("integer_division")
	var other: bool = (c.z == 2) != (posmod(variant / 3, 2) == 1)
	_leads = Leads.new(_park, _ride, _lead_cut(), _leads_style(), c.x, c.y, _lead_room(), _style_lim(), _walkway(), _hand_seed(c.x), first, c.z == 1, other, _lead_most())
	_leads_cand = _cand
	_lead_turned = false
	_lead_homeless = false
	_leads.turn_first = _cand != _straight_cand
	# Where the style's limits let no piece level the open end out, the lead
	# levels out as Simple's way home does (TrackLeads.level_with), with the
	# chain where Simple's finish puts it on them.
	if _cand_off[_cand] == 0:
		_leads.level_with = _simple_items()
	_phase = Phase.LEAD


## The copy Simple's way is changed on (RESHAPE): _lead_cut() with the trims
## Simple's finish puts on the player's pieces, as its test has them.
func _reshape_cut() -> TrackRide:
	var cut: TrackRide = _lead_cut()
	var trims: PackedInt32Array = _simple.get("trims", PackedInt32Array())
	var tenths: PackedInt32Array = _simple.get("tenths", PackedInt32Array())
	if trims.is_empty():
		return cut
	for i: int in mini(trims.size(), tenths.size()):
		var k: int = trims[i]
		if k < 1 or k > cut.front_count:
			continue
		var seg: TrackSegment = cut.segments[k].copy()
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackSegment.FLAG_BRAKE
		seg.brake_speed = tenths[i]
		cut.segments[k] = seg
	cut.refresh()
	return cut


## Simple's way home as route items, with the chain on those its finish
## puts it on (numbered as on its copy, past the open end of its cut).
func _simple_items() -> Array:
	var out: Array = []
	var way: PackedStringArray = _simple["way"]
	var chain: PackedInt32Array = _simple.get("chain", PackedInt32Array())
	var n: int = _ride.track.front_count - int(_simple["k"])
	for i: int in way.size():
		var item: String = way[i]
		if chain.has(n + 1 + i) and not item.contains(":"):
			item += ":lift"
		out.append(item)
	return out


## The most pieces a lead may have: what _lead_total() leaves once the way
## home has HOME_FLOOR pieces, Leads.MOST at most.
func _lead_most() -> int:
	return clampi(_lead_total() - HOME_FLOOR, 0, Leads.MOST)


## The most pieces a lead and its way home may have together: ADDED_MOST,
## within the batch limit with the chain Simple's finish puts on and the
## pieces it takes off.
func _lead_total() -> int:
	var chain: int = (_simple.get("chain", PackedInt32Array()) as PackedInt32Array).size()
	return mini(ADDED_MOST, TrackArea.MAX_BATCH - 2 - chain - _k)


## The copy a lead is laid on: _cut_copy() with the chain on the player's
## climbs that Simple's finish puts it on, so the lead starts as fast as the
## ride will run. (The way home after the lead finds the same climbs.)
func _lead_cut() -> TrackRide:
	var cut: TrackRide = _cut_copy()
	var chain: PackedInt32Array = _simple.get("chain", PackedInt32Array())
	if chain.is_empty():
		return cut
	for k: int in chain:
		if k < 1 or k > cut.front_count:
			continue
		var seg: TrackSegment = cut.segments[k].copy()
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackSegment.FLAG_LIFT
		seg.brake_speed = 0
		cut.segments[k] = seg
	cut.refresh()
	return cut


## The lead of the candidate is laid: the way home from its end next, or
## the next candidate when nothing of it went in.
func _lead_built() -> void:
	var c: Vector3i = _cands[_cand]
	if c.x == RESHAPE:
		_reshape_built()
		return
	_lead_built_plan(c)


## Simple's way changed in the style (RESHAPE) is laid: its test next, the
## way's last piece, which joins the station, as Simple has it, so there is
## no search for a way home. The next candidate when nothing a player sees
## changed, when it was shown, or for Wild when nothing wild is in the
## changes by the guess (as _wild_skip).
func _reshape_built() -> void:
	trace.append("%s: %s" % [_cand_name(_cands[_cand]), ", ".join(_leads.trace)])
	var follow: Array = _leads.follow
	_lead = _leads.lead.duplicate()
	_lead_from = maxi(0, _leads.changed_from)
	_lead_low = 1.0e9
	for i: int in range(_lead_from, _leads.felts.size()):
		_lead_low = minf(_lead_low, _leads.felts[i].z)
	_leads = null
	if _lead.is_empty() or follow.is_empty():
		_lead = PackedStringArray()
		_next_candidate()
		return
	_way = _lead.duplicate()
	_way.append(str(follow[follow.size() - 1]))
	var skip: String = ""
	if _is_shown(_k, _way):
		skip = "already shown"
	elif style == Style.WILD and _lead_low >= AIR_SKIP and not _looks_wild({}):
		skip = "nothing wild in it by the guess, not tested"
	_cut = _cut_copy()
	_cut.guess_memo = true
	# The chain on the player's climbs and their trims as Simple's finish has
	# them; on the way's own pieces the chain is in their items.
	_chain = PackedInt32Array()
	for k: int in (_simple.get("chain", PackedInt32Array()) as PackedInt32Array):
		if k <= _cut.front_count:
			_chain.append(k)
	_trims = (_simple.get("trims", PackedInt32Array()) as PackedInt32Array).duplicate()
	_trim_tenths = (_simple.get("tenths", PackedInt32Array()) as PackedInt32Array).duplicate()
	_launch = _cut_launch
	if skip == "" and _too_big():
		skip = "too long for one command"
	if skip != "":
		trace.append("%s: %s" % [_cand_name(_cands[_cand]), skip])
		_lead = PackedStringArray()
		_next_candidate()
		return
	_launch_fast = 0
	_launch_slow = 0
	_tests_here = 0
	_run = null
	_phase = Phase.TEST


## A lead by a plan is laid: the way home from its end next, or the next
## candidate when nothing of it went in.
func _lead_built_plan(c: Vector3i) -> void:
	trace.append("%s%s%s: %s" % [_cand_name(c), ", %d more off" % _cand_off[_cand] if _cand_off[_cand] > 0 else "", "" if _leads.turn_first else ", straight on", ", ".join(_leads.trace)])
	_lead = _leads.lead.duplicate()
	# The plan's first half alone lays this same lead when nothing after it
	# went in and it was laid as the half will be (turning first where it
	# may): that candidate is skipped, at no cost.
	if c.y == Leads.plan_blocks(_leads_style(), c.x) and _leads.turn_first:
		@warning_ignore("integer_division")
		var half: int = (c.y + 1) / 2
		if half < c.y and _leads.last_block_in() < half:
			_same.append(Vector3i(c.x, half, c.z))
	# Where it levels out as Simple's way does, those pieces are Simple's:
	# its own part starts after them.
	_lead_from = mini(_leads.own_from, _lead.size())
	_lead_turned = _leads.turned
	_lead_low = 1.0e9
	for j: int in range(_lead_from, _leads.felts.size()):
		_lead_low = minf(_lead_low, _leads.felts[j].z)
	_leads = null
	if _lead.is_empty() or _lead_from >= _lead.size():
		_lead = PackedStringArray()
		_next_candidate()
		return
	# A lead laid before (a shorter plan that came to the same) comes to the
	# same finish: the next candidate.
	var key: String = "%d|%s" % [_k, ",".join(_lead)]
	if _leads_tried.has(key):
		trace.append("the same lead again")
		_lead = PackedStringArray()
		_next_candidate()
		return
	_leads_tried.append(key)
	_phase = Phase.CUT


## A finish of the style passed its test (said, and its forces): taken when
## it is what the style promises and the park can pay for it; kept aside
## when only the money is short; else the next candidate.
func _style_judge(said: Dictionary) -> void:
	var c: Vector3i = _cands[_cand]
	if _is_shown(_k, _way):
		trace.append("%s: already shown" % _cand_name(c))
		_next_candidate()
		return
	var fault: String = _style_fault(said, forces)
	if guess_log:
		trace.append("JUDGE %d %d %d %s" % [_cand, int(said["excitement"]), int((_simple["said"] as Dictionary)["excitement"]), "ok" if fault == "" else "fault"])
	if fault != "":
		trace.append("%s: %s" % [_cand_name(c), fault])
		_next_candidate()
		return
	_said = said
	_phase = Phase.PRICE


## A finish of the style that keeps the style's promise (_said), priced a
## slice of its batch a step (TrackArea.check_on): taken when the park can
## pay for it, else kept aside when only the cash is short (_dear), and on
## to the next candidate. Returns the nodes it counts.
func _price_step() -> int:
	var area: TrackArea = _park.area_of("track_batch") as TrackArea
	if _batch == null:
		_publish()
		var cmd: Dictionary = _command()
		if cmd.is_empty() or area == null:
			_priced(CommandResult.failure("too_long"))
			return COPY_COST
		_batch = area.batch_check(_park, cmd)
		if _batch.result != null:
			var early: CommandResult = _batch.result
			_batch = null
			_priced(early)
		return COPY_COST
	var from: int = _batch.next
	if area.check_on(_park, _batch, PRICE_SLICE):
		var res: CommandResult = _batch.result
		_batch = null
		_priced(res)
		return maxi(1, PRICE_SLICE * PRICE_COST)
	return maxi(1, (_batch.next - from) * PRICE_COST)


## What the park's check of a priced finish said (res), as _price_step says.
func _priced(res: CommandResult) -> void:
	var c: Vector3i = _cands[_cand]
	if res.ok:
		if c.x == RESHAPE:
			_reserve = _snapshot(_said)
			trace.append("%s kept aside" % _cand_name(c))
			_next_candidate()
			return
		if style == Style.WILD:
			_keep_wild(c)
			_next_candidate()
			return
		trace.append("%s taken" % _cand_name(c))
		_final(_said)
		return
	if res.error == "no_cash":
		var dear: Dictionary = _snapshot(_said)
		dear["price"] = _price_guess()
		_dear.append(dear)
	trace.append("%s: %s" % [_cand_name(c), res.error])
	_next_candidate()


## Wild: a finish of the style that passed (_said) and the park can pay for,
## kept when it is better than the best so far (_wild_better).
func _keep_wild(c: Vector3i) -> void:
	var snap: Dictionary = _snapshot(_said)
	_passed_cand = _cand
	if _pick.is_empty() or _wild_better(snap, _pick):
		trace.append("%s kept" % _cand_name(c))
		_pick = snap
		_pick_group = Vector2i(c.x, c.z)
	else:
		trace.append("%s passes, not better" % _cand_name(c))


## How much more exciting than Simple's (se, in hundredths) a Wild finish
## must be: WILD_MORE, or WILD_SHARE of se where that is less, rounded, and
## WILD_LEAST at least, whatever the share says (review R47-L2). Pure.
static func wild_more(se: int) -> int:
	return clampi(roundi(float(se) * WILD_SHARE), WILD_LEAST, WILD_MORE)


## True when wild finish a (as _snapshot() keeps one) beats b: clearly more
## exciting, or about as exciting (WILD_ABOUT) and it suits more guests.
static func _wild_better(a: Dictionary, b: Dictionary) -> bool:
	var ea: int = int((a["said"] as Dictionary)["excitement"])
	var eb: int = int((b["said"] as Dictionary)["excitement"])
	if absi(ea - eb) > WILD_ABOUT:
		return ea > eb
	return int((a["said"] as Dictionary)["suits"]) > int((b["said"] as Dictionary)["suits"])


## True when the lead (_lead, from _lead_from) is wild by itself: an
## element (WILD_ELEMENTS) or the camelback, a launch, a descent of
## WILD_DROP or half the type's height or more, a tight turn (made tighter
## for Simple's way changed, where riders feel it), or airtime on it by
## its test (pf "lead", as _tested() keeps it). What the player's own part
## or the way home has does not count.
func _looks_wild(pf: Dictionary) -> bool:
	if pf.has("lead") and (pf["lead"] as Vector3).z < TrackLap.AIR_G:
		return true
	var big: float = minf(WILD_DROP, 0.5 * TrackArea._f(_ride.def.track, "max_height", 1000.0))
	var drop: float = 0.0
	for i: int in range(mini(_lead_from, _lead.size()), _lead.size()):
		var item: String = _lead[i]
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p == null:
			continue
		if item.get_slice(":", 1) == "launch" or WILD_ELEMENTS.has(p.element) or p.id == "camelback" or p.family == "curve_tight":
			return true
		drop = drop - float(p.rise) if p.rise < 0 else 0.0
		if drop >= big:
			return true
	return false


## What a test measured, in words, for the trace.
static func _m_words(run: TrackRide) -> String:
	if run == null or run.measurements == null:
		return "no test"
	var m: RideMeasurements = run.measurements
	return "top %.1f m/s, drop %.0f m, %d drops, air %.1f s, %d inversions, %.0f s, %.0f m, g %.1f %.1f %.1f" % [m.top_speed, m.biggest_drop, m.drops, m.airtime, m.inversions, m.lap_time, m.length, m.g_lateral, m.g_vertical_max, m.g_vertical_min]


## A candidate in words, for the trace.
static func _cand_name(c: Vector3i) -> String:
	if c.x == RESHAPE:
		return "Simple's way changed"
	return "plan %d%s, %d blocks" % [c.x, " from its end" if c.z == 1 else (" the other way" if c.z == 2 else ""), c.y]


## Why a wild candidate, its lead laid and its way home found, would not be
## what Wild promises by the guess, so it is not tested; "" when it may be:
## nothing wild in the lead and riders never lighter than AIR_SKIP g on it,
## or a way home past the warning limits by ROUGH_SKIP g or more.
func _wild_skip() -> String:
	if _lead_low >= AIR_SKIP and not _looks_wild({}):
		return "nothing wild in the lead"
	if _closer.how == "rough" and not _closer.judged.is_empty():
		var j: Dictionary = _closer.judged
		var lim: Vector3 = TrackCloser.RIDE
		var past: float = maxf(float(j.get("g_lat", 0.0)) - lim.x, maxf(float(j.get("g_vert", 1.0)) - lim.y, lim.z - float(j.get("g_vert_min", 1.0))))
		if past >= ROUGH_SKIP:
			return "a way home %.1f g past the limits" % past
	return ""


## Why a finish of the style that passed (said, forces pf) is not what the
## style promises, against Simple's; "" when it is.
func _style_fault(said: Dictionary, pf: Dictionary) -> String:
	var s: Dictionary = _simple["said"]
	var sp: Dictionary = _simple["forces"]
	var e: int = int(said["excitement"])
	var se: int = int(s["excitement"])
	if style == Style.GENTLE:
		if int(said["suits"]) < int(s["suits"]) - GENTLE_SUITS_SPARE or (int(said["suits"]) <= 0 and int(s["suits"]) > 0):
			return "suits %d%% (I %d, N %d; %s), Simple's %d%% (I %d, N %d; %s)" % [int(said["suits"]), int(said["intensity"]), int(said["nausea"]), _peaks(pf), int(s["suits"]), int(s["intensity"]), int(s["nausea"]), _peaks(sp)]
		if e <= se:
			return "excitement %d, Simple's %d" % [e, se]
		var r0: float = roughness(sp)
		if roughness(pf) > maxf(0.0, r0) + GENTLE_ROUGH:
			return "rougher than Simple's (%.2f, %.2f)" % [roughness(pf), r0]
		return ""
	# Wild: more exciting by wild_more; as intense as Simple's, WILD_SAME less
	# at most, and under WILD_TOP. Where Simple's is past WILD_TOP already (a
	# rough ride), any intensity: its own pieces stay within the warning
	# limits (below), and the most exciting such finish is kept.
	var i: int = int(said["intensity"])
	var si: int = int(s["intensity"])
	if e < se + wild_more(se):
		return "excitement %d, Simple's %d (%s; Simple's %s)" % [e, se, _m_words(_best_run), _m_words(_simple.get("run") as TrackRide)]
	if si < WILD_TOP and i >= WILD_TOP:
		return "intensity %d, too intense for any guest" % i
	if si < WILD_TOP and i < si - WILD_SAME:
		return "intensity %d, Simple's %d" % [i, si]
	if int(said["suits"]) <= 0 and int(s["suits"]) > 0:
		return "suits no guest, Simple's %d%%" % int(s["suits"])
	@warning_ignore("integer_division")
	if int(s["suits"]) < WILD_SUITS and int(said["suits"]) < (int(s["suits"]) + 1) / 2:
		return "suits %d%%, under half of Simple's %d%%" % [int(said["suits"]), int(s["suits"])]
	if not sp.is_empty() and int(sp["suits_own"]) >= WILD_SUITS and int(said["suits"]) < WILD_SUITS:
		return "suits %d%%" % int(said["suits"])
	if not pf.is_empty():
		var a: Vector3 = pf.get("past", pf["added"])
		if a.x > TrackRatings.G_LAT_LIMIT or a.y > TrackRatings.G_UP_LIMIT or a.z < TrackRatings.G_DOWN_LIMIT:
			return "past the warning limits"
	if not _looks_wild(pf):
		return "nothing wild in it"
	return ""


## The nodes a slice of the closer or a test may have, of left: in a search
## of a style, no more than its budget has left, so the search stops at the
## same place however its steps are sliced (step, _out_of_nodes).
func _slice(left: int) -> int:
	if not _style_mode:
		return left
	return mini(left, maxi(1, node_budget - _spent()))


## True while a candidate of the style is being looked for: its lead, its
## way home, its tests.
func _searching() -> bool:
	return _phase == Phase.CUT or _phase == Phase.CLOSE or _phase == Phase.LAUNCH or _phase == Phase.TEST or _phase == Phase.LEAD or _phase == Phase.GUESS


## The style's nodes are spent (node_budget) while a candidate is looked
## for: one whose test passed is taken as calm as it is so far (TAKE, then
## judged as ever); else the search of the style ends (_style_end).
func _out_of_nodes() -> void:
	out_of_nodes = true
	trace.append("out of nodes")
	_run = null
	_rest = null
	_leads = null
	if not _best.is_empty():
		_phase = Phase.TAKE
		return
	_cand = _cands.size()
	_style_end()


## Every candidate tried, or the nodes spent: the best wild one, else the
## cheapest of those kept aside for the money, else Simple's finish, plain;
## none of them one already shown. With shown not empty ("Another one"), none
## left of the style is no_more, never Simple's (R11-M1).
func _style_end() -> void:
	if not _pick.is_empty():
		_restore(_pick)
		trace.append("the best wild one")
		_final(_pick["said"])
		return
	if not _reserve.is_empty():
		_restore(_reserve)
		trace.append("the one kept aside")
		_final(_reserve["said"])
		return
	var pick: int = -1
	for i: int in _dear.size():
		if _is_shown(int(_dear[i]["k"]), _dear[i]["way"]):
			continue
		if pick < 0 or int(_dear[i]["price"]) < int(_dear[pick]["price"]):
			pick = i
	if pick >= 0:
		_restore(_dear[pick])
		trace.append("none the park can pay for: the cheapest")
		_final(_dear[pick]["said"])
		return
	if not shown.is_empty():
		_end_no_more()
		return
	_restore(_simple)
	plain = true
	var top: bool = style == Style.WILD and int((_simple["said"] as Dictionary).get("intensity", -1)) >= WILD_TOP
	plain_why = "wild_enough" if top else "not_found"
	trace.append("no finish of the style: Simple's (%s)" % plain_why)
	_final(_simple["said"])


## The peaks of a finish's test (part_forces), for the trace.
static func _peaks(pf: Dictionary) -> String:
	if pf.is_empty():
		return "no forces"
	var o: Vector3 = pf["own"]
	var a: Vector3 = pf["added"]
	return "own %.2f %.2f %.2f, added %.2f %.2f %.2f" % [o.x, o.y, o.z, a.x, a.y, a.z]


## The finish on hand, to keep (said: what its test found).
func _snapshot(said: Dictionary) -> Dictionary:
	return {"k": _k, "way": _way.duplicate(), "chain": _chain.duplicate(), "launch": _launch, "trims": _trims.duplicate(),
		"tenths": _trim_tenths.duplicate(), "lead": _lead.duplicate(), "forces": forces, "said": said, "run": _best_run, "run_key": _best_key}


func _restore(d: Dictionary) -> void:
	_k = int(d["k"])
	_way = (d["way"] as PackedStringArray).duplicate()
	_chain = (d["chain"] as PackedInt32Array).duplicate()
	_launch = int(d["launch"])
	_trims = (d["trims"] as PackedInt32Array).duplicate()
	_trim_tenths = (d["tenths"] as PackedInt32Array).duplicate()
	_lead = (d["lead"] as PackedStringArray).duplicate()
	forces = d["forces"]
	_best_run = d.get("run", null)
	_best_key = str(d.get("run_key", ""))


## How long a lead may be, in m: LEAD_ROOM times Simple's way home, at least
## GENTLE_ROOM or WILD_ROOM.
func _lead_room() -> float:
	var l: float = 0.0
	for item: String in (_simple["way"] as PackedStringArray):
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p != null:
			l += p.length
	return maxf(LEAD_ROOM * l, GENTLE_ROOM if style == Style.GENTLE else WILD_ROOM)


## The forces a lead may push riders with by the guess: Gentle, Simple's calm
## limits (calm_limits of the player's part), and sideways no harder than the
## ride with Simple's finish does anywhere (its test's peak, own part and
## added) or GENTLE_SIDE, since the ratings count the hardest push sideways
## more than any other; Wild, WILD_LIM.
func _style_lim() -> Vector3:
	if style == Style.WILD:
		return WILD_LIM
	var sp: Dictionary = _simple["forces"]
	if sp.is_empty():
		return calm_limits(Vector3(0.0, 1.0, 1.0))
	var calm: Vector3 = calm_limits(sp["own"])
	var side: float = maxf((sp["own"] as Vector3).x, (sp["added"] as Vector3).x)
	calm.x = minf(calm.x, maxf(side, GENTLE_SIDE))
	return calm


## The seed of the side a lead turns to first: the ride, how many pieces it
## has, the style and the plan, so a plan turns the same way first in every
## variant (see _style_begin).
func _hand_seed(plan: int) -> int:
	return ((_ride_id * 7919 + _ride.track.segments.size()) * 31 + style) * 1009 + plan


## About what the new pieces of the finish on hand cost, in cents: their
## price and their supports, on its test's copy (_way_segments). Only to
## pick the cheapest of those the park can not pay for.
func _price_guess() -> int:
	var out: int = 0
	for seg: TrackSegment in _way_segments():
		var p: TrackPiece = TrackCatalog.piece(seg.piece)
		if p != null:
			out += TrackArea.piece_cost(_ride.def, p, "") + TrackArea.support_cost(_park, _ride.def, seg, p.units)
	return out


## The new pieces of the finish on hand as built (route, take_off), from its
## test's copy where that is the one (_best_key), else as the command would
## build them (TrackBuilder.preview_finish). Pure.
func _way_segments() -> Array[TrackSegment]:
	var out: Array[TrackSegment] = []
	if _best_run != null and _best_key != "" and _best_key == key_of(take_off, route):
		var first: int = _ride.track.front_count - take_off + 1
		for i: int in route.size():
			if first + i < _best_run.segments.size():
				out.append(_best_run.segments[first + i])
		return out
	out.assign(TrackBuilder.preview_finish(_park, _command()))
	return out


## A copy of t with the lead built on at its front end: its trim brakes at
## their own speeds (TrackBuilder.route_brakes). Pure.
static func with_lead(t: TrackRide, lead: PackedStringArray) -> TrackRide:
	var plan: TrackRide = _copy(t)
	var speeds: PackedInt32Array = TrackBuilder.route_brakes(t, lead)
	for i: int in lead.size():
		var parts: PackedStringArray = lead[i].split(":")
		var p: TrackPiece = TrackCatalog.piece(parts[0])
		if p == null or not plan.fits(p, true):
			break
		var seg: TrackSegment = plan.make_segment(p, true)
		seg.flags = TrackArea.modifier_flag(parts[1] if parts.size() > 1 else "")
		seg.brake_speed = speeds[i]
		plan.add_segment(seg, true, false)
	plan.refresh()
	return plan


## True when piece p fits at the front end of t as the closer's searches
## check a piece (TrackCloser._fits: the map, the park's land, the ground,
## water, paths, rides, scenery, the track itself, walls), stays above the
## ground (TrackCloser.in_ground) and runs low over no tile to keep clear
## (TrackBuilder._keep_clear: paths, the tiles next to them and the rows
## beside the platform) nor over the walk to the paths (_walkway).
func _lead_fits(t: TrackRide, p: TrackPiece) -> bool:
	if t.front_count >= t.segments.size() or not t.fits(p, true):
		return false
	var seg: TrackSegment = t.make_segment(p, true)
	if TrackCloser._under(seg.boxes) or TrackCloser.in_ground(_park.world, seg):
		return false
	var own: Dictionary = {}
	for s: TrackSegment in t.segments:
		TrackCloser.add_own(own, s)
	if not TrackCloser._fits(_park, _ride_id, own, seg.boxes, t.segments[t.front_count].boxes):
		return false
	var lo: Vector2i = Vector2i(1 << 20, 1 << 20)
	var hi: Vector2i = Vector2i(-(1 << 20), -(1 << 20))
	for box: Array in seg.boxes:
		lo = Vector2i(mini(lo.x, int(box[0])), mini(lo.y, int(box[1])))
		hi = Vector2i(maxi(hi.x, int(box[0])), maxi(hi.y, int(box[1])))
	var keep: Dictionary = TrackBuilder._keep_clear(_park, t, lo - Vector2i.ONE, hi + Vector2i.ONE)
	return not TrackBuilder._near(_park, keep, seg.boxes) and not TrackBuilder._walls(_park, _walkway(), seg.boxes)


## The walk from beside the platform to the paths (TrackBuilder._walkway):
## the one the closer worked out, else worked out here, once a finish.
func _walkway() -> Dictionary:
	if not _walk_known:
		_walk_tiles = _closer.walk_tiles if _closer != null and _closer.walk_made else TrackBuilder._walkway(_park, _ride.track)
		_walk_known = true
	return _walk_tiles


## The speed at which piece p pushes riders within lim, in m/s, from v (where
## the test felt felt, what as _past) down by half a metre a second, at
## least 2: by the piece's own forces (TrackPiece.forces), scaled to what
## the test's 0.25 s windows felt there.
static func _calm_speed(p: TrackPiece, v: float, what: int, felt: float, lim: Vector3) -> float:
	var f: Vector3 = p.forces(v)
	var s: float = 1.0
	match what:
		1:
			s = felt / maxf(f.x, 0.01)
		2:
			s = (felt - 1.0) / maxf(f.y - 1.0, 0.01)
		_:
			s = (1.0 - felt) / maxf(1.0 - f.z, 0.01)
	s = clampf(s, 0.2, 1.5)
	var u: float = v
	while u > 2.0:
		var g: Vector3 = p.forces(u)
		var ok: bool = false
		match what:
			1:
				ok = s * g.x <= lim.x - FORCE_ROOM
			2:
				ok = 1.0 + s * (g.y - 1.0) <= lim.y - FORCE_ROOM
			_:
				ok = 1.0 - s * (1.0 - g.z) >= lim.z + FORCE_ROOM
		if ok:
			return u
		u -= 0.5
	return 2.0


## The leaning curve for curve p at piece c of the way that pushes riders
## least past lim at v, by the pieces' own forces counted as roughness
## counts them (a lean turns some of the push sideways into a push into the
## seat), where the type may have it, it fits there as p does and those
## forces stay within the warning limits (past_limits); "" when none pushes
## clearly less than p.
func _lean_for(c: int, p: TrackPiece, v: float, lim: Vector3) -> String:
	if TrackBuilder.family_state(_park, _ride.def, "lean_curve") != "ok":
		return ""
	var size: String = p.id.trim_prefix("lean_").get_slice("_", 1)
	var hand: String = "l" if p.hand < 0 else "r"
	var best: String = ""
	var least: float = _past_lim(p.forces(v), lim) - 0.05
	for level: int in [1, 2]:
		var id: String = "lean_curve_%s_%s_b%d" % [size, hand, level]
		var q: TrackPiece = TrackCatalog.piece(id)
		if id == p.id or q == null or not TrackBuilder.piece_allowed(_park, _ride.def, q):
			continue
		var x: float = _past_lim(q.forces(v), lim)
		if x < least and not past_limits(q.forces(v)):
			least = x
			best = id
	if best == "" or not _fits_at(c, TrackCatalog.piece(best)):
		return ""
	return best


## True when piece q fits in place of piece c of the way of the best test
## so far, in the park as the closer's searches check it (TrackCloser._fits).
func _fits_at(c: int, q: TrackPiece) -> bool:
	return _fits_over(c, c, q)


## True when piece q fits in place of pieces a to b of the way of the best
## test so far, from where piece a starts, as _fits_at checks one.
func _fits_over(a: int, b: int, q: TrackPiece) -> bool:
	var t: TrackRide = _best_run
	var ka: int = _cut.front_count + 1 + a
	var kb: int = _cut.front_count + 1 + b
	if kb >= t.segments.size():
		return false
	var seg: TrackSegment = t.segments[ka]
	var own: Dictionary = {}
	var joins: Array = []
	for i: int in t.segments.size():
		if i >= ka and i <= kb:
			continue
		for box: Array in t.segments[i].boxes:
			var key: Vector2i = Vector2i(int(box[0]), int(box[1]))
			var list: PackedInt32Array = own.get(key, PackedInt32Array())
			list.append(maxi(0, int(box[2])))
			list.append(int(box[3]))
			own[key] = list
		if i == ka - 1 or i == (kb + 1) % t.segments.size():
			joins.append_array(t.segments[i].boxes)
	var boxes: Array = TrackSegment.boxes_for(q, seg.tile_in, seg.dir_in, seg.z_in, t.clearance_above(), t.clearance_below(), t.hangs())
	return TrackCloser._fits(_park, _ride_id, own, boxes, joins)


## The worst forces of the last test lap of run (TrackLap's peaks by piece)
## on its pieces from to to, and on the rest of the track: {"own":
## Vector3(the most sideways, the most vertical, the least vertical g) on the
## rest, "added": the same on from to to, "suits_own": the share of guests
## the ride would suit, in percent, were those pieces no rougher than the
## rest, "suits": the share it suits}. A part with no samples has Vector3(0,
## 1, 1). {} when the lap kept no peaks by piece. Pure.
static func part_forces(run: TrackRide, from: int, to: int) -> Dictionary:
	var lap: TrackLap = run.last_lap()
	if lap == null or not lap.by_piece or run.measurements == null:
		return {}
	var own: Vector3 = Vector3(0.0, 1.0, 1.0)
	var added: Vector3 = Vector3(0.0, 1.0, 1.0)
	for k: int in lap.win_lat.size():
		# A piece with no sample.
		if lap.win_hi[k] < -1.0e8:
			continue
		var v: Vector3 = Vector3(lap.win_lat[k], lap.win_hi[k], lap.win_lo[k])
		if k >= from and k <= to:
			added = Vector3(maxf(added.x, v.x), maxf(added.y, v.y), minf(added.z, v.z))
		else:
			own = Vector3(maxf(own.x, v.x), maxf(own.y, v.y), minf(own.z, v.z))
	var calm: RideMeasurements = run.measurements.copy()
	calm.g_lateral = own.x
	calm.g_vertical_max = own.y
	calm.g_vertical_min = own.z
	var consts: Dictionary = run.def.track if run.def != null else {}
	var rated: Dictionary = TrackRatings.compute(calm, consts, 0.0)
	return {"own": own, "added": added, "suits_own": maxi(RideMath.suits_percent(int(rated["intensity"]), int(rated["nausea"])), 0),
		"suits": maxi(RideMath.suits_percent(run.intensity, run.nausea), 0)}


## The forces of a test on pieces from to to, as part_forces gives them for
## its "added" part; Vector3(0, 1, 1) where they have no samples. Pure.
static func range_forces(run: TrackRide, from: int, to: int) -> Vector3:
	var out: Vector3 = Vector3(0.0, 1.0, 1.0)
	var lap: TrackLap = run.last_lap()
	if lap == null or not lap.by_piece:
		return out
	for k: int in range(maxi(0, from), mini(to, lap.win_lat.size() - 1) + 1):
		if lap.win_hi[k] < -1.0e8:
			continue
		out = Vector3(maxf(out.x, lap.win_lat[k]), maxf(out.y, lap.win_hi[k]), minf(out.z, lap.win_lo[k]))
	return out


## The excitement the test of run, a finished copy of this ride, will find
## by the guess, in hundredths and with no scenery bonus (DESIGN 10.8):
## Simple's test lap as far as run is the same as Simple's finish
## (_guess_from), and from there a walk of the train (TrackRide.lap_rest).
## -1 where it can not tell: no Simple's finish with its lap, or a walk
## that stops or does not know the track. Pure.
func excite_guess(run: TrackRide) -> int:
	var from: int = _guess_from(run)
	if from < 1:
		return -1
	var lap: TrackLap = (_simple["run"] as TrackRide).last_lap()
	var m: RideMeasurements = run.lap_rest(from, lap.front_in[from], lap.front_state(from))
	if m == null:
		return -1
	return int(TrackRatings.compute(m, _ride.def.track, 0.0)["excitement"])


## The first piece of run, a finished copy of this ride, from which its test
## lap may not be the same as the one of Simple's finish: the first piece of
## the way home, or a piece of the player's part before it with another
## chain, brake or set speed. -1 when there is no such lap to go on from:
## no Simple's finish with a test lap by piece that came there, or another
## launch or lift speed, or other cars.
func _guess_from(run: TrackRide) -> int:
	if run == null or _simple.is_empty() or not (_simple.get("run") is TrackRide) or _cut == null:
		return -1
	var s_run: TrackRide = _simple["run"]
	var lap: TrackLap = s_run.last_lap()
	if lap == null or not lap.by_piece or run.launch_speed != s_run.launch_speed or run.lift_speed != s_run.lift_speed or run.cars != s_run.cars:
		return -1
	var from: int = _cut.front_count + 1
	if from >= run.segments.size() or from >= s_run.segments.size():
		return -1
	for i: int in range(1, from):
		var a: TrackSegment = run.segments[i]
		var b: TrackSegment = s_run.segments[i]
		if a.piece != b.piece or a.flags != b.flags or a.brake_speed != b.brake_speed:
			from = i
			break
	if from >= lap.front_in.size() or lap.front_in[from] <= 0.0 or lap.front_state(from).is_empty():
		return -1
	return from


## What the test on the copy found, as guess holds it: the excitement with
## the scenery bonus the ride has now, as the test card will show it.
func _ratings(run: TrackRide) -> Dictionary:
	var e: int = clampi(run.excitement + _ride.bonus, 0, 1000) if run.excitement >= 0 else run.excitement
	return {"passes": true, "excitement": e, "intensity": run.intensity, "nausea": run.nausea,
		"suits": maxi(RideMath.suits_percent(run.intensity, run.nausea), 0), "pieces": _way.size()}


static func _fault(run: TrackRide) -> String:
	if run.fail_overrun:
		return "overrun"
	match run.fail_hazard:
		TrackRide.Hazard.STALLED:
			return "stalled"
		TrackRide.Hazard.ROLLED_BACK:
			return "rolled back"
		TrackRide.Hazard.CRASHED:
			return "crashed"
		TrackRide.Hazard.TOO_FAST:
			return "too fast"
	return "lap too long"


## Mends the way after a failed test (run): 0 when it changed something and
## tests again, the number of pieces to take off more when the train cannot
## get past one of the player's pieces, -1 when it knows no mend.
func _mend(run: TrackRide) -> int:
	var n: int = _cut.front_count
	var h: int = run.hazard_segment
	if run.fail_overrun:
		if _more_brakes(run) or _lower_launch():
			return 0
		return 0 if _all_brakes() else -1
	var slow: bool = run.fail_hazard == TrackRide.Hazard.STALLED or run.fail_hazard == TrackRide.Hazard.ROLLED_BACK or run.fail_hazard == TrackRide.Hazard.NONE
	if not slow:
		return -1
	if _launch > 0:
		# The launch set lower so the train came in slowly enough: now it
		# stops short. The next try is halfway back.
		_launch_slow = _launch
		return 0 if _probe_launch() else -1
	if h > n and h <= n + _way.size():
		return 0 if _chain_way(h - n - 1) else -1
	if h < 1 or h > n:
		return -1
	var climb: PackedInt32Array = run.climb_without_lift(h)
	if climb.is_empty():
		var back: int = TrackArea._climb_behind(run, h)
		if back >= 0:
			climb = run.climb_without_lift(back)
	var added: bool = false
	for k: int in climb:
		if k >= 1 and k <= n and not _chain.has(k):
			_chain.append(k)
			added = true
	if added:
		_chain.sort()
		trace.append("chain on the player's climb at %d" % h)
		return 0
	return n - h + 1


## The chain on the climb of the way home at or before piece at of the way
## (every piece of it that has no modifier), where the type has a chain.
## True when it changed something.
func _chain_way(at: int) -> bool:
	if _cut.drive != "" or TrackBuilder.family_state(_park, _ride.def, "chain_lift") != "ok":
		return false
	var top: int = mini(at, _way.size() - 1)
	while top >= 0 and not TrackCloser._climbs(_way[top]):
		top -= 1
	if top < 0:
		return false
	var first: int = top
	while first > 0 and TrackCloser._climbs(_way[first - 1]):
		first -= 1
	while top + 1 < _way.size() and TrackCloser._climbs(_way[top + 1]):
		top += 1
	var any: bool = false
	for i: int in range(first, top + 1):
		var parts: PackedStringArray = _way[i].split(":")
		if parts.size() == 1 and TrackBuilder.modifier_fits(_ride.def, TrackCatalog.piece(parts[0]), true, "lift"):
			_way[i] = parts[0] + ":lift"
			any = true
	if any:
		trace.append("chain on the way's climb at %d" % at)
	return any


## Brakes on the last straights of the way home that have none, counting
## back from the station: the train came in too fast. As many as it takes by
## what the test saw: the speed the train came onto the platform at
## (TrackLap.front_in, or the guess's walk for a copy it failed untested),
## less what each brake takes off by the closer's own guess
## (TrackBuilder._route_arrival2), the fewest that bring it under what the
## platform stops (platform_stops2) with ARRIVE_ROOM to spare. When even all
## of them would not, all of them, unless they leave the train more than
## ARRIVE_FAR too fast: then none, and a lower launch is tried first
## (_lower_launch), else all of them once (_all_brakes). When the speed is
## not known, one, and the test says what more it needs. True when it put
## any on.
func _more_brakes(run: TrackRide) -> bool:
	var spots: PackedInt32Array = PackedInt32Array()
	for i: int in range(_way.size() - 1, -1, -1):
		if _way[i] == "straight":
			spots.append(i)
	if spots.is_empty():
		return false
	var need: int = 1
	var lap: TrackLap = run.last_lap()
	var came: float = lap.front_in[0] if lap != null and not lap.front_in.is_empty() else _walk_came
	if came > 0.0:
		var base: TrackRide = finished_copy(_cut, _chain, PackedStringArray(), _launch, _trims, _trim_tenths)
		var stops2: float = platform_stops2(base)
		var now: float = TrackBuilder._route_arrival2(base, _way)
		var way: PackedStringArray = _way.duplicate()
		var left: float = came * came
		need = 0
		for k: int in spots.size():
			way[spots[k]] = "straight:brake"
			left = came * came - (now - TrackBuilder._route_arrival2(base, way))
			if left <= stops2 + ARRIVE_ROOM:
				need = k + 1
				break
		if need == 0:
			if left > stops2 + ARRIVE_FAR:
				trace.append("brakes on the way's %d straights would not bring the train in slowly enough" % spots.size())
				return false
			need = spots.size()
	for k: int in need:
		_way[spots[k]] = "straight:brake"
		trace.append("brake on the way's piece %d" % spots[k])
	return true


## Brakes on every straight of the way home that has none, for one test: the
## train comes in too fast, and by the count (_more_brakes) not even all of
## them would do, and there is no lower launch to try. True when there was
## one.
func _all_brakes() -> bool:
	var any: bool = false
	for i: int in range(_way.size() - 1, -1, -1):
		if _way[i] == "straight":
			if not any:
				trace.append("every straight braked, one try")
			_way[i] = "straight:brake"
			trace.append("brake on the way's piece %d" % i)
			any = true
	return any


## The fastest a train may come onto the platform of t and still stop on it,
## as its speed squared in (m/s)^2: the platform brakes it at
## TrackRide.STATION_BRAKE, friction and drag as on any piece, and it may
## be left at TrackRide.OVERRUN_SPEED at the platform's end (DESIGN 9.12).
## Pure.
static func platform_stops2(t: TrackRide) -> float:
	var length: float = t.segments[0].length if not t.segments.is_empty() else 0.0
	var b: float = TrackRide.STATION_BRAKE + t.friction
	var end2: float = TrackRide.OVERRUN_SPEED * TrackRide.OVERRUN_SPEED
	if t.drag <= 0.0:
		return end2 + 2.0 * b * length
	# v^2 falls by 2 (b + drag v^2) a meter.
	return (end2 + b / t.drag) * exp(2.0 * t.drag * length) - b / t.drag


## A lower launch, when the train still comes into the station too fast
## with every straight of the way home braked, or would by the test
## (_more_brakes): by the closer's own guess
## (TrackBuilder._route_arrival2), the launch's v^2 less what the train has
## too much at the station and a quarter more, in whole m/s, at least 1 m/s
## lower. When a lower launch came in too fast as well, or stopped the train
## short, halfway between what is known (_probe_launch). True when there is
## one to try.
func _lower_launch() -> bool:
	var limits: Vector2i = TrackArea.speed_limits(_ride.def, "launch")
	if limits.y <= 0 or not _launches(_cut):
		return false
	var now: int = _launch if _launch > 0 else TrackArea.speed_of(_cut, "launch")
	var first: bool = _launch_fast == 0
	_launch_fast = now
	if _launch_slow > 0 or not first:
		return _probe_launch()
	var base: TrackRide = finished_copy(_cut, _chain, PackedStringArray(), now)
	var over2: float = maxf(0.0, TrackBuilder._route_arrival2(base, _way) - TrackBuilder._safe_arrival2(base))
	var v: float = float(now) / 10.0
	var want: int = floori(sqrt(maxf(v * v - 1.25 * over2, 0.0))) * 10
	want = clampi(mini(want, now - 10), limits.x, limits.y)
	if want >= now:
		return false
	_launch = want
	trace.append("launch at %d" % want)
	return true


## Looks for the lowest launch speed that carries a train to the open end
## of the track as it is cut, one guess a step on a copy: first the type's
## highest, then halving the gap in whole m/s from the speed set now, which
## stops it short. Then closes the same end again with that launch, or, when
## even the highest stops it short, takes pieces off as before.
func _launch_step() -> void:
	if _probe == null:
		_probe = _copy(_cut)
		_probe_lo = TrackArea.speed_of(_cut, "launch")
		_probe_hi = TrackArea.speed_limits(_ride.def, "launch").y
		_probe.launch_speed = float(_probe_hi) / 10.0
		if _probe_hi <= _probe_lo or TrackCloser._carries(_probe) != "":
			trace.append("no launch gets a train to the end")
			_probe = null
			_next_cut(_k + _stall_cut(_cut))
		return
	if _probe_hi - _probe_lo <= 10:
		_cut_launch = _probe_hi
		trace.append("a launch at %d gets a train to the end" % _probe_hi)
		_probe = null
		_phase = Phase.CUT
		return
	var mid: int = maxi(_probe_lo + 10, ((_probe_lo + _probe_hi) / 20) * 10)
	_probe.launch_speed = float(mid) / 10.0
	if TrackCloser._carries(_probe) == "":
		_probe_hi = mid
	else:
		_probe_lo = mid


## The launch halfway between the lowest that came in too fast and the
## highest that stopped short, in whole m/s, the type's own limits standing in
## for what is not known yet. False when they are 1 m/s apart.
func _probe_launch() -> bool:
	var limits: Vector2i = TrackArea.speed_limits(_ride.def, "launch")
	var fast: int = _launch_fast if _launch_fast > 0 else limits.y + 10
	var slow: int = _launch_slow if _launch_slow > 0 else limits.x - 10
	var mid: int = clampi(roundi(float(fast + slow) / 20.0) * 10, limits.x, limits.y)
	if mid <= slow or mid >= fast:
		return false
	_launch = mid
	trace.append("launch at %d" % mid)
	return true


## True when a piece of t has the launch.
static func _launches(t: TrackRide) -> bool:
	for seg: TrackSegment in t.segments:
		if seg.flags & TrackSegment.FLAG_LAUNCH != 0:
			return true
	return false
