# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackArea
extends CommandArea
## Track commands: start a ride with its station, add and take away pieces at
## either end, change a piece's modifier, set the trains (ARCHITECTURE 5.4,
## 7.2). check() is pure. Costs follow ECONOMY 2.5 and 3; everything charged
## goes on ride.paid and every refund comes off it. The clearance boxes go in
## the world as World.EL_TRACK elements keyed by the ride id.
##
## Undo: a build's inverse takes the piece away at 100% ("undo": true). A
## removal's inverse puts it back, with its track effect, and charges back
## exactly what was refunded ("restore"); a cut's inverse does so for every
## piece of the span. A modifier or train change carries its exact money back.

const MODIFIERS: PackedStringArray = ["", "lift", "brake", "block", "launch", "photo"]
const MAX_BATCH: int = 64
## Brake speeds in tenths of m/s: 0 to 30 m/s (DESIGN 10.1).
const MAX_BRAKE: int = 300
## Stations on one transport ride: its first and up to 3 platform runs.
const MAX_STATIONS: int = 4
## Far ceiling for money fields in a command.
const MAX_CENTS: int = 1000000000000


## Places the station and makes the ride. The result's data holds "id".
static func track_start(def_id: String, x: int, y: int, z: int, dir: int, length: int) -> Dictionary:
	return {"type": "track_start", "def": def_id, "x": x, "y": y, "z": z, "dir": dir, "length": length}


## piece is a catalog id. at_front true adds at the forward end.
static func track_build(ride_id: int, at_front: bool, piece: String, modifier: String = "", brake_speed: int = 0) -> Dictionary:
	return {"type": "track_build", "ride": ride_id, "front": at_front, "piece": piece, "modifier": modifier, "brake_speed": brake_speed}


static func track_remove_last(ride_id: int, at_front: bool) -> Dictionary:
	return {"type": "track_remove_last", "ride": ride_id, "front": at_front}


## Takes out pieces from to to (indices in ride order, both in) in one go,
## refunded at the demolish rate (UX 4.18). The rest stays standing: on a
## closed circuit the pieces past the span are a loose stretch beyond the
## gap (TrackRide.loose_count), which a piece built to meet it joins again.
## Refused with TrackRide.cut_refusal's reason. The data holds "pieces" and
## "refund" for the strip. Its undo puts every piece back.
static func track_cut(ride_id: int, from: int, to: int) -> Dictionary:
	return {"type": "track_cut", "ride": ride_id, "from": from, "to": to}


## Several track_build commands that succeed or fail together.
static func track_batch(ride_id: int, commands: Array) -> Dictionary:
	return {"type": "track_batch", "ride": ride_id, "commands": commands}


static func track_modify(ride_id: int, segment_id: int, modifier: String, brake_speed: int) -> Dictionary:
	return {"type": "track_modify", "ride": ride_id, "segment": segment_id, "modifier": modifier, "brake_speed": brake_speed}


## The commands for one tap "Make this climb a lift": the chain on every
## piece of the climb at piece i that lacks it (TrackRide.climb_without_lift),
## each a track_modify. The tool runs them as one undo entry
## (ToolHost.run_many). Empty when the ride can not have a chain here or
## there is nothing to change. Pure.
static func lift_climb(park: Park, ride_id: int, i: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or TrackBuilder.family_state(park, r.def, "chain_lift") != "ok":
		return out
	for k: int in r.track.climb_without_lift(i):
		out.append(track_modify(ride_id, k, "lift", 0))
	return out


## The commands for one tap "Add brakes before the station", after a train
## came in too fast: trim brakes at their usual 6 m/s on the plain flat
## straights of the level run that ends at the station, the two nearest it,
## each a track_modify. Walking back from the station it passes level
## curves and stops at the first climb or drop, where a brake would not
## hold. The tool runs them as one undo entry. Empty when the ride has no
## brakes or no such straight. Pure.
static func station_brakes(park: Park, ride_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or not r.track.is_circuit_complete() or TrackBuilder.family_state(park, r.def, "brakes") != "ok":
		return out
	var t: TrackRide = r.track
	for k: int in range(t.segments.size() - 1, 0, -1):
		var seg: TrackSegment = t.segments[k]
		if seg.slope_in != 0 or seg.slope_out != 0 or out.size() >= 2:
			break
		var p: TrackPiece = TrackCatalog.piece(seg.piece)
		if p != null and p.is_flat_straight() and seg.flags == 0:
			out.append(track_modify(ride_id, k, "brake", TrackRide.DEFAULT_BRAKE))
	return out


## The one tap repair for a ride's last failed test, or {} when there is
## none: {"command": one track_batch of track_modify commands, so one action
## and one undo; "label": words for its button; "pieces": how many pieces
## change}. A train that rolled back on a climb with no chain, or stalled at
## one: the chain on every piece of that climb up to its top. A train that
## came into the station too fast: trim brakes on the level straights
## nearest the station. Price it with Park.check(command) before running
## it, then test again: a test that fails again has its own reason, and
## maybe its own repair. Pure.
static func repair(park: Park, ride_id: int) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or r.test_fail.is_empty() or not r.track.is_circuit_complete():
		return {}
	var t: TrackRide = r.track
	if t.fail_hazard == TrackRide.Hazard.ROLLED_BACK or t.fail_hazard == TrackRide.Hazard.STALLED:
		return _climb_repair(park, ride_id, t, t.hazard_segment)
	if t.fail_hazard == TrackRide.Hazard.CRASHED and t.fail_overrun:
		var list: Array[Dictionary] = station_brakes(park, ride_id)
		if not list.is_empty():
			return {"command": track_batch(ride_id, list), "label": "Add brakes before the station", "pieces": list.size()}
	return {}


## The one tap repair for an open track that Close turned away because no
## train reaches its end (TrackCloser.walled says "stall"), shaped as
## repair()'s: the chain on the climb where the train stops
## (TrackRide.guess, "stall_at"), or carried over the top, as after a
## rollback in a test. {} when the track is closed, a train gets to its end,
## or that climb cannot take the chain. Pure.
static func stall_repair(park: Park, ride_id: int) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or r.track.is_circuit_complete() or r.track.front_count < 1:
		return {}
	var g: Dictionary = r.track.guess()
	var stop: int = int(g["stall_at"])
	if not bool(g["stalls"]) or stop < 1 or stop > r.track.front_count:
		return {}
	return _climb_repair(park, ride_id, r.track, stop)


## The chain for a train that stopped with its front on piece at: on the
## climb there, or, when the front was already over the top while the rest
## of the train still hung on a climb with no chain behind it (the usual
## case: a lift that stops one piece short of the crest), on that climb.
## {} when there is no such climb or it cannot take the chain.
static func _climb_repair(park: Park, ride_id: int, t: TrackRide, at: int) -> Dictionary:
	var list: Array[Dictionary] = lift_climb(park, ride_id, at)
	var label: String = "Make this climb a lift"
	if list.is_empty():
		var back: int = _climb_behind(t, at)
		if back >= 0:
			list = lift_climb(park, ride_id, back)
			if back >= 1 and t.segments[back - 1].flags & TrackSegment.FLAG_LIFT != 0:
				label = "Carry the lift over the top"
	if list.is_empty():
		return {}
	return {"command": track_batch(ride_id, list), "label": label, "pieces": list.size()}


## The speed the middle of a train should still have at the top of an
## element so it does not crawl over it, in m/s (cure).
const CURE_TOP_SPEED: float = 3.0
## What friction and drag take on the longer way down before the element,
## as a share of the height the cure asks for (cure).
const CURE_MARGIN: float = 0.15
## The words for the elements a cure names. Any other element is named by
## its id with spaces.
const ELEMENT_WORDS: Dictionary = {"vertical_loop": "loop", "inline_roll": "roll", "half_loop": "half loop",
	"outward_bank": "outward bank"}
## How much faster than trim brakes let through, in m/s, the front of the
## train must come onto them for the cure to say they slowed it.
const CURE_BRAKE_MARGIN: float = 0.1


## What to change for a ride whose last test failed because a train rolled
## back or stalled inside an element (a loop, a roll, a corkscrew, a half
## loop, a helix or any other), where no one tap repair helps:
## {"cure": "element_slow"; "segment": the element's piece; "label": words
## for it; "more_height": about how many meters higher the track before the
## element should start, so the train comes in fast enough}. The speed it
## needs at the element's start is the speed it had there squared, plus
## 2 g times the height its middle was still short of the top (reach, as
## sore_spots), plus CURE_TOP_SPEED squared; more_height is the difference
## of the squares over 2 g, CURE_MARGIN more, rounded up to half a meter.
## After a block brake, or trim brakes that slowed the train, with nothing
## but plain pieces between, the brakes are why, inside an element or not:
## {"cure": "brake_slow"; "segment": the run's first piece; "brakes":
## "block" or "trim"; "label": words for it} (see _brake_behind).
## {} when the test passed or failed otherwise, or the train stopped outside
## an element and not after brakes. It changes nothing: the player rebuilds.
## A saved ride runs its test again first (TrackRide.test_record): ticks > 0
## lets one call run that many ticks at most, and until it is done the answer
## is {} and sore_pending() is true. Pure.
static func cure(park: Park, ride_id: int, ticks: int = 0) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or r.test_fail.is_empty() or not r.track.is_circuit_complete():
		return {}
	var t: TrackRide = r.track
	if t.fail_hazard != TrackRide.Hazard.ROLLED_BACK and t.fail_hazard != TrackRide.Hazard.STALLED:
		return {}
	var rec: Dictionary = t.test_record(ticks)
	if rec.is_empty():
		return {}
	var hazard: int = int(rec["hazard"])
	if hazard != TrackRide.Hazard.ROLLED_BACK and hazard != TrackRide.Hazard.STALLED:
		return {}
	var lap: TrackLap = rec["lap"]
	var brakes: Dictionary = _brake_behind(t, int(rec["at"]), lap)
	if not brakes.is_empty():
		return brakes
	var at: int = _element_near(t, int(rec["at"]))
	if at < 0:
		return {}
	var seg: TrackSegment = t.segments[at]
	var short: float = seg.top - float(rec["reach"])
	if short <= 0.0:
		# The middle of the train got over the top: the element is not why.
		return {}
	var g2: float = 2.0 * TrackRide.GRAVITY
	var had: float = maxf(0.0, lap.in_speed[at]) if at < lap.in_speed.size() else 0.0
	var need_sq: float = had * had + g2 * short + CURE_TOP_SPEED * CURE_TOP_SPEED
	var more: float = (need_sq - had * had) / g2 * (1.0 + CURE_MARGIN)
	var element: String = TrackCatalog.piece(seg.piece).element
	var words: String = str(ELEMENT_WORDS.get(element, element.replace("_", " ")))
	return {"cure": "element_slow", "segment": at, "label": "Start higher before the " + words,
		"more_height": ceilf(more * 2.0 - 0.001) / 2.0}


## The brakes a train ran out of speed after (cure): back from piece at,
## over pieces with no modifier but the photo, the first run of block
## brakes, or of trim brakes the front of the train came onto faster than
## they let through. A block brake sends every train on at its release
## speed, slower or faster, so after one the speed comes from the height
## alone; trims that did not slow the train are passed over. {} when a
## lift, a launch or a station comes first. Pure.
static func _brake_behind(t: TrackRide, at: int, lap: TrackLap) -> Dictionary:
	var k: int = mini(at, t.segments.size() - 1)
	while k >= 1:
		var flags: int = t.segments[k].flags & ~TrackSegment.FLAG_PHOTO
		if flags == 0:
			k -= 1
			continue
		if flags != TrackSegment.FLAG_BLOCK and flags != TrackSegment.FLAG_BRAKE:
			return {}
		var first: int = k
		while first > 1 and t.segments[first - 1].flags & ~TrackSegment.FLAG_PHOTO == flags:
			first -= 1
		if flags == TrackSegment.FLAG_BLOCK:
			return {"cure": "brake_slow", "segment": first, "brakes": "block", "label": "Put the block brake higher up"}
		var lets: float = 1.0e9
		for i: int in range(first, k + 1):
			var s: TrackSegment = t.segments[i]
			lets = minf(lets, float(s.brake_speed if s.brake_speed > 0 else TrackRide.DEFAULT_BRAKE) / 10.0)
		var came: float = lap.front_in[first] if lap != null and first < lap.front_in.size() else -1.0
		if came > lets + CURE_BRAKE_MARGIN:
			return {"cure": "brake_slow", "segment": first, "brakes": "trim", "label": "Set the brakes faster"}
		k = first - 1
	return {}


## The element piece a train stopped in at piece at: that piece, or the
## nearest one behind it within a train length (a front over the top while
## the middle still hung in it). An s-bend does not count: it neither climbs
## nor turns over. -1 when there is none. Pure.
static func _element_near(t: TrackRide, at: int) -> int:
	var span: float = t.train_length()
	var behind: float = 0.0
	for k: int in range(mini(at, t.segments.size() - 1), 0, -1):
		var p: TrackPiece = TrackCatalog.piece(t.segments[k].piece)
		if p != null and p.element != "" and p.element != "s_bend":
			return k
		if k < at:
			behind += t.segments[k].length
		if behind > span:
			break
	return -1


## The nearest piece before piece at, within one train length, that climbs
## without a chain, or -1. Pure.
static func _climb_behind(t: TrackRide, at: int) -> int:
	var span: float = t.train_length()
	var behind: float = 0.0
	for k: int in range(mini(at - 1, t.segments.size() - 1), 0, -1):
		if t.climbs_without_chain(k):
			return k
		behind += t.segments[k].length
		if behind > span:
			break
	return -1


# The piece that hurts ----------------------------------------------------------

## How many spots sore_spots gives at most.
const SORE_MAX: int = 3
## Piece sizes from the smallest, for the cure "wider".
const SIZE_ORDER: PackedStringArray = ["tight", "small", "medium", "large"]


## The pieces that hurt most in the ride's last test, worst first, at most
## SORE_MAX: [{"segment": the piece, an index in the track's segments;
## "kind": "lateral" (pushed sideways), "vertical_up" (pressed into the
## seat), "vertical_down" (lifted out of it) or "slow" (the train rolled
## back or stalled); "value" and "limit": the peak and the limit it went
## past, in g, as the test lap measures g (averaged, see TrackLap) and as
## the why lines warn (TrackRatings.G_LAT_LIMIT and the others), and for
## "slow" the speed the train came onto the climb with and the speed it
## needed there, in m/s (see _slow_spot); "cure": cure_for; "by": who built
## the piece, "player", "close" (Close built it), or "" when not known (a
## piece loaded from a save)}].
## Only peaks past their limit count. Neighbouring pieces past the same
## limit make one spot, named by the piece among them, or next to them,
## that bends the most. A rollback or stall comes first, then the worst spot
## of each kind, then the next worst of any kind. Empty while no test of the
## track as it is now has ended. A saved ride keeps no peaks by piece, so
## the test is run again on a copy the first time (TrackRide.test_record),
## which takes about as long as the test's physics: ticks > 0 lets one call
## run that many ticks of it at most, and until it is done the list is
## empty and sore_pending() is true. Pure.
static func sore_spots(park: Park, ride_id: int, ticks: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null:
		return out
	var t: TrackRide = r.track
	# A pass from before the track last changed says nothing about it now.
	if t.test_state == TrackRide.TestState.PASSED and r.needs_test:
		return out
	var rec: Dictionary = t.test_record(ticks)
	if rec.is_empty():
		return out
	var lap: TrackLap = rec["lap"]
	var spots: Array[Dictionary] = []
	var hazard: int = int(rec["hazard"])
	if hazard == TrackRide.Hazard.ROLLED_BACK or hazard == TrackRide.Hazard.STALLED:
		spots.append(_slow_spot(t, lap, int(rec["at"]), float(rec["reach"])))
	_spots_of(lap.win_lat, lap.now_lat, TrackRatings.G_LAT_LIMIT, "lateral", spots)
	_spots_of(lap.win_hi, lap.now_hi, TrackRatings.G_UP_LIMIT, "vertical_up", spots)
	_spots_of(lap.win_lo, lap.now_lo, TrackRatings.G_DOWN_LIMIT, "vertical_down", spots)
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _worse(a, b))
	var used: PackedByteArray = PackedByteArray()
	used.resize(spots.size())
	var kinds: PackedStringArray = PackedStringArray()
	var chosen: Array[Dictionary] = []
	for pass_no: int in 2:
		for k: int in spots.size():
			var kind: String = spots[k]["kind"]
			if chosen.size() >= SORE_MAX or used[k] != 0 or (pass_no == 0 and kinds.has(kind)):
				continue
			used[k] = 1
			kinds.append(kind)
			chosen.append(spots[k])
	chosen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _worse(a, b))
	for spot: Dictionary in chosen:
		var i: int = spot["segment"]
		var origin: int = t.segments[i].origin
		var by: String = "player" if origin == TrackSegment.ORIGIN_PLAYER else ("close" if origin == TrackSegment.ORIGIN_CLOSE else "")
		out.append({"segment": i, "kind": spot["kind"], "value": spot["value"], "limit": spot["limit"],
			"cure": cure_for(park, ride_id, i, str(spot["kind"])), "by": by})
	return out


## True while sore_spots, given ticks, has not finished running the ride's
## test again. Pure.
static func sore_pending(park: Park, ride_id: int) -> bool:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	return r != null and r.track != null and r.track.record_pending()


## The one change the builder can make at piece i that eases a peak of this
## kind (see sore_spots), as a code, or "" when none fits: "bank" bank the
## turn, or bank it more; "wider" the same piece a size larger; "longer" a
## longer slope change; "brakes" trim brakes before it; "lift" the chain on
## the climb (what repair offers after a rollback). Tried in this order:
## "lateral" bank, wider, brakes; "vertical_up" longer, wider, brakes;
## "vertical_down" longer, brakes; "slow" lift. Each must be a piece or a
## modifier the type and the park allow. Pure.
static func cure_for(park: Park, ride_id: int, i: int, kind: String) -> String:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or i < 1 or i >= r.track.segments.size():
		return ""
	var p: TrackPiece = TrackCatalog.piece(r.track.segments[i].piece)
	if p == null:
		return ""
	var order: PackedStringArray = PackedStringArray()
	match kind:
		"lateral":
			order = PackedStringArray(["bank", "wider", "brakes"])
		"vertical_up":
			order = PackedStringArray(["longer", "wider", "brakes"])
		"vertical_down":
			order = PackedStringArray(["longer", "brakes"])
		"slow":
			order = PackedStringArray(["lift"])
	for cure: String in order:
		var fits: bool = false
		match cure:
			"bank":
				fits = _piece_fits(park, r.def, _banked_id(p))
			"wider":
				fits = _wider_fits(park, r.def, p)
			"longer":
				fits = _longer_fits(park, r.def, p)
			"brakes":
				fits = TrackBuilder.family_state(park, r.def, "brakes") == "ok"
			"lift":
				var behind: int = _climb_behind(r.track, i)
				fits = not lift_climb(park, ride_id, i).is_empty() or (behind >= 0 and not lift_climb(park, ride_id, behind).is_empty())
		if fits:
			return cure
	return ""


## Adds the spots of one kind of peak to spots: each run of neighbouring
## pieces whose averaged peak (win) went past the limit, a least value when
## the limit is below 0. Its value is the run's worst averaged peak; its
## piece, from one before the run to one after it, is the one whose single
## samples (now) went furthest, the piece that bends, since a window's
## middle may sit on the straight next to it. The station never counts.
static func _spots_of(win: PackedFloat64Array, now: PackedFloat64Array, limit: float, kind: String, spots: Array[Dictionary]) -> void:
	var n: int = mini(win.size(), now.size())
	var low: bool = limit < 0.0
	var i: int = 1
	while i < n:
		if not _past(win[i], limit, low):
			i += 1
			continue
		var a: int = i
		var peak: float = win[i]
		while i + 1 < n and _past(win[i + 1], limit, low):
			i += 1
			peak = minf(peak, win[i]) if low else maxf(peak, win[i])
		var at: int = a
		for k: int in range(maxi(a - 1, 1), mini(i + 2, n)):
			if (now[k] < now[at]) if low else (now[k] > now[at]):
				at = k
		spots.append({"segment": at, "kind": kind, "value": peak, "limit": limit, "worse": peak / limit})
		i += 1


static func _past(x: float, limit: float, low: bool) -> bool:
	return x < limit if low else x > limit


## The order of sore_spots: a rollback or stall first, then the furthest past
## its limit (value over limit), then the first piece, then by kind.
static func _worse(a: Dictionary, b: Dictionary) -> bool:
	if float(a["worse"]) != float(b["worse"]):
		return float(a["worse"]) > float(b["worse"])
	if int(a["segment"]) != int(b["segment"]):
		return int(a["segment"]) < int(b["segment"])
	return str(a["kind"]) < str(b["kind"])


## The spot of a rollback or a stall the test named at piece at, in m/s:
## value, the speed the middle of the train came onto the climb with (its
## foot, or the first piece past the chain on it), as the test lap saw it
## (TrackLap.in_speed; where the middle never got that far, onto the last
## piece before it that it reached); limit, the speed it needed there to get
## to the climb's highest point: value^2 plus 2 g times the height it was
## still short (reach is how high the middle got), no friction counted.
## With no climb near, 0 and the speed the test calls a stall.
static func _slow_spot(t: TrackRide, lap: TrackLap, at: int, reach: float) -> Dictionary:
	var climb: Vector2i = t.climb_near(at)
	var value: float = 0.0
	var limit: float = TrackRide.STALL_SPEED
	if climb.x >= 1:
		var foot: int = climb.x
		while foot < climb.y and t.segments[foot].flags & TrackSegment.FLAG_LIFT != 0:
			foot += 1
		var crest: float = t.segments[foot].height_at(0.0)
		for k: int in range(foot, climb.y + 1):
			crest = maxf(crest, t.segments[k].top)
		var came: int = mini(foot, lap.in_speed.size() - 1)
		while came > 0 and lap.in_speed[came] < 0.0:
			came -= 1
		value = maxf(0.0, lap.in_speed[came]) if came >= 0 else 0.0
		limit = sqrt(value * value + 2.0 * TrackRide.GRAVITY * maxf(0.0, crest - reach))
	return {"segment": clampi(at, 1, t.segments.size() - 1), "kind": "slow", "value": value, "limit": limit, "worse": 1.0e9}


## The id of the same turn banked one step more, or "" for a piece that is
## no turn or is banked all it can be. Only flat curves and helixes come
## banked, so a tight or sloped curve finds no such piece.
static func _banked_id(p: TrackPiece) -> String:
	if p.turn == 0:
		return ""
	if p.id.ends_with("_b1"):
		return p.id.trim_suffix("_b1") + "_b2"
	if p.bank_in == 0 and p.bank_out == 0:
		return p.id + "_b1"
	return ""


## True when a larger size of the same piece is in the catalog and the type
## and the park allow it.
static func _wider_fits(park: Park, ride_def: RideDef, p: TrackPiece) -> bool:
	var at: int = SIZE_ORDER.find(p.size)
	if at < 0:
		return false
	for k: int in range(at + 1, SIZE_ORDER.size()):
		var id: String = p.id.replace("_" + p.size + "_", "_" + SIZE_ORDER[k] + "_")
		if id != p.id and _piece_fits(park, ride_def, id):
			return true
	return false


## True when a longer form of this slope change (TrackCatalog's "_long",
## "_long9", "_xlong" and "_xxlong" pieces) is one the type and the park
## allow. The nine tile one is the longest a type that has it gets between
## steep and gentle (TrackBuilder.choose), so nothing is longer than it.
static func _longer_fits(park: Park, ride_def: RideDef, p: TrackPiece) -> bool:
	if p.slope_in == p.slope_out or p.turn != 0 or not p.element.is_empty() or p.id.ends_with("_xxlong") or p.id.ends_with("_long9"):
		return false
	if p.id.ends_with("_xlong"):
		return _piece_fits(park, ride_def, p.id.trim_suffix("_xlong") + "_xxlong")
	if p.id.ends_with("_long"):
		var base: String = p.id.trim_suffix("_long")
		return _piece_fits(park, ride_def, base + "_long9") or _piece_fits(park, ride_def, base + "_xlong") or _piece_fits(park, ride_def, base + "_xxlong")
	return _piece_fits(park, ride_def, p.id + "_long") or _piece_fits(park, ride_def, p.id + "_long9") or _piece_fits(park, ride_def, p.id + "_xlong") \
			or _piece_fits(park, ride_def, p.id + "_xxlong")


static func _piece_fits(park: Park, ride_def: RideDef, id: String) -> bool:
	var q: TrackPiece = TrackCatalog.piece(id) if not id.is_empty() else null
	return q != null and TrackBuilder.piece_allowed(park, ride_def, q)


static func track_trains(ride_id: int, trains: int, cars: int) -> Dictionary:
	return {"type": "track_trains", "ride": ride_id, "trains": trains, "cars": cars}


## Sets the speed of the lift chain, the launch, or the powered vehicles or
## water current, in tenths of a meter per second, within the type's range
## (see speed_limits). which: "lift", "launch" or "drive". The ride must be
## closed and empty, and needs a new test after.
static func track_speed(ride_id: int, which: String, tenths: int) -> Dictionary:
	return {"type": "track_speed", "ride": ride_id, "which": which, "speed": tenths}


## Says a shuttle track is done (done true): it counts as complete, so it
## can be tested and opened. done false opens it for building again, as
## taking off a piece does. Refused: "not_shuttle" for a ride that does not
## run as a shuttle, and the codes of TrackRide.shuttle_shape.
static func track_finish(ride_id: int, done: bool = true) -> Dictionary:
	return {"type": "track_finish", "ride": ride_id, "done": done}


## How a type with more than one mode runs: "circuit" or "shuttle"
## (TrackRide.modes). Only while the ride is building or closed and empty.
## Refused: "not_for_type" when the type does not have that mode.
static func track_operation(ride_id: int, operation: String) -> Dictionary:
	return {"type": "track_operation", "ride": ride_id, "operation": operation}


## Sets the track effect on a built piece (FEATURES F20): segment is the
## piece's index in the track (its id), kind one of TrackSegment.FX_*
## (FX_NONE takes the effect off) and sound one of TrackSegment.SOUND_*, read
## only for FX_SOUND. Works while the ride is open too, and needs no new
## test. A piece with an effect takes another kind in its place; only the
## sound changing is free.
static func track_fx(ride_id: int, segment: int, kind: int, sound: int = 0) -> Dictionary:
	return {"type": "track_fx", "ride": ride_id, "segment": segment, "kind": kind, "sound": sound}


## The park engineer's change (TrackEngineer, DESIGN 9.14): steps
## (ENGINEER_STEPS) for this ride, run in order as one action and one undo,
## and fee cents paid to ride construction (L20) on top. key is TrackEngineer.key_of the track it was found for: the
## change was proven by a test on that track, so the command is refused
## ("engineer_stale") when the track or the fee has changed since. calm marks
## a change that calms a ride that passed its test (TrackEngineer.calming):
## it is refused the same way once the ride may no longer be calmed
## (TrackEngineer.can_calm). Its undo carries "undo": true and the fee to
## give back, less than nothing.
static func track_engineer(ride_id: int, key: String, fee: int, steps: Array, calm: bool = false) -> Dictionary:
	var out: Dictionary = {"type": "track_engineer", "ride": ride_id, "key": key, "fee": fee, "steps": steps}
	if calm:
		out["calm"] = true
	return out


## The commands a park engineer's change is made of: settings, and the cut
## and the builds that swap an element for a smaller one or plain track.
## Its undo also holds the removals, and the builds that put a piece back.
const ENGINEER_STEPS: PackedStringArray = ["track_modify", "track_speed", "track_trains", "track_cut", "track_build", "track_remove_last"]


func types() -> PackedStringArray:
	return PackedStringArray(["track_start", "track_build", "track_remove_last", "track_cut", "track_batch", "track_modify", "track_trains", "track_speed", "track_fx", "track_finish", "track_operation", "track_engineer"])


func check(park: Park, command: Dictionary) -> CommandResult:
	match str(command.get("type", "")):
		"track_start":
			return _check_start(park, command)
		"track_build", "track_remove_last", "track_cut":
			var r: Ride = _tracked(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			var why_not: CommandResult = _editable(r)
			if why_not != null:
				return why_not
			if str(command["type"]) == "track_build":
				return _check_build(park, r, r.track, command)
			if str(command["type"]) == "track_cut":
				return _check_cut(r, r.track, command)
			return _check_remove(park, r, r.track, command)
		"track_batch":
			return _check_batch(park, command)
		"track_modify":
			return _check_modify(park, command)
		"track_trains":
			return _check_trains(park, command)
		"track_speed":
			return _check_speed(park, command)
		"track_fx":
			return _check_fx(park, command)
		"track_finish", "track_operation":
			return _check_shuttle(park, command)
		"track_engineer":
			return _check_engineer(park, command)
	return CommandResult.failure("unknown_command")


func apply(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = check(park, command)
	if not result.ok:
		return result
	match str(command.get("type", "")):
		"track_start":
			return _apply_start(park, command, result)
		"track_build":
			return _apply_build(park, _tracked(park, command), command, result)
		"track_remove_last":
			return _apply_remove(park, _tracked(park, command), command, result)
		"track_cut":
			return _apply_cut(park, _tracked(park, command), command, result)
		"track_batch":
			return _apply_batch(park, command, result)
		"track_modify":
			return _apply_modify(park, command, result)
		"track_trains":
			return _apply_trains(park, command, result)
		"track_speed":
			return _apply_speed(park, command, result)
		"track_fx":
			return _apply_fx(park, command, result)
		"track_finish", "track_operation":
			return _apply_shuttle(park, command, result)
		"track_engineer":
			return _apply_engineer(park, command, result)
	return CommandResult.failure("unknown_command")


## A track_batch is checked once as the park applies it: its check is the
## plan (CommandArea.plan_of), and apply_plan() builds with that result, so
## a finish of 50 pieces and its undo are not checked as a whole twice. Each
## piece is still checked on its own as it goes (_apply_batch). Every other
## command has no plan: the park checks it with check(). Pure.
func plan_of(park: Park, command: Dictionary) -> Dictionary:
	if str(command.get("type", "")) != "track_batch":
		return {}
	return {"result": _check_batch(park, command)}


## Applies a track_batch with the check plan_of() made for it just before,
## the park unchanged since. Anything else as apply().
func apply_plan(park: Park, command: Dictionary, plan: Dictionary) -> CommandResult:
	var made: Variant = plan.get("result")
	if str(command.get("type", "")) != "track_batch" or not (made is CommandResult) or not (made as CommandResult).ok:
		return apply(park, command)
	return _apply_batch(park, command, made as CommandResult)


# Money ------------------------------------------------------------------------

## ECONOMY 2.5: the type's track price per unit x the family multiplier x the
## piece's length units, rounded down to the dollar.
static func piece_cost(ride_def: RideDef, p: TrackPiece, modifier: String) -> int:
	var price: float = _f(ride_def.track, "track_price", 0.0)
	var mult: float = p.cost_mult
	match modifier:
		"lift":
			mult += 0.8
		"brake":
			mult = 1.5
		"block":
			mult = 2.5
		"launch":
			mult = 4.0
		"photo":
			mult = 3.0
	return _dollars(price * mult * p.units)


## Support price per meter x rail height above the terrain (or the water) at
## the piece's middle x length units, rounded down to the dollar.
static func support_cost(park: Park, ride_def: RideDef, seg: TrackSegment, units: float) -> int:
	if park == null or park.world == null or park.world.width <= 0:
		return 0
	var mid: Vector3 = seg.position_at(seg.length * 0.5)
	var ground: float = park.world.ground_at(mid.x, mid.z)
	var tile: Vector2i = Vector2i(floori(mid.x / World.TILE), floori(mid.z / World.TILE))
	if park.world.in_map(tile) and park.world.is_water(tile):
		ground = maxf(ground, float(park.world.water_level(tile)))
	var height: float = maxf(0.0, mid.y - ground)
	return _dollars(_f(ride_def.track, "support_price", 0.0) * height * units)


static func vehicle_cost(ride_def: RideDef, cars: int, trains: int) -> int:
	return int(_f(ride_def.track, "car_price", 0.0)) * cars * trains


## What taking something away pays back (ECONOMY 3): all of it for an undo
## or on a ride that has never been open, else half.
static func refund_of(r: Ride, cents: int, undo: bool) -> int:
	if undo or (r.opened_tick < 0 and not r.scenario_placed):
		return cents
	if r.scenario_placed:
		@warning_ignore("integer_division")
		return cents / 4
	@warning_ignore("integer_division")
	return cents / 2


static func _dollars(cents: float) -> int:
	return maxi(0, floori(cents / 100.0 + 1.0e-6)) * 100


static func _f(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key)
	if (v is float or v is int) and is_finite(float(v)):
		return float(v)
	return fallback


# Rules shared by the checks ----------------------------------------------------

static func _tracked(park: Park, command: Dictionary) -> Ride:
	if not CommandInput.has_int(command, "ride", 1, 2147483647):
		return null
	var r: Ride = park.rides.ride(int(command["ride"]))
	if r == null or r.track == null:
		return null
	return r


## null when the track may change now, else the refusal.
static func _editable(r: Ride) -> CommandResult:
	if r.state != Ride.State.BUILDING and r.state != Ride.State.CLOSED:
		return CommandResult.failure("ride_open", {"ride": r.id})
	if r.rider_count() > 0:
		return CommandResult.failure("not_empty", {"ride": r.id})
	# A train still on the move, or stopped by a fault, must be dealt with
	# first. Empty trains standing still, in the station or waiting behind it
	# or at a block, go back to their places when the track changes.
	for tr: TrackTrain in r.track.trains:
		if tr.frozen or absf(tr.speed) > 0.01:
			return CommandResult.failure("not_empty", {"ride": r.id})
	return null


## Checks a segment's boxes against the ride's own track and the world. An
## empty dictionary when clear, else {"error": code, ...data}. joins are the
## pieces the segment meets end to end, for the walls it would run across
## (wall_across). skip and also: pieces of the track it may overlap, or -1.
static func clearance(park: Park, ride_id: int, t: TrackRide, seg: TrackSegment, skip: int = -1, joins: Array = [], also: int = -1) -> Dictionary:
	for box: Array in seg.boxes:
		var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
		var from: int = maxi(0, int(box[2]))
		var to: int = int(box[3])
		if int(box[4]) < 0:
			return {"error": "too_low", "tile": [tile.x, tile.y]}
		for i: int in t.segments.size():
			if i == skip or i == also:
				continue
			# No box of a piece whose tiles lie elsewhere can share the tile.
			if not t.segments[i].box_rect.has_point(tile):
				continue
			for other: Array in t.segments[i].boxes:
				if int(other[0]) == tile.x and int(other[1]) == tile.y and maxi(0, int(other[2])) < to and from < int(other[3]):
					return {"error": "own_track", "segment": i, "tile": [tile.x, tile.y]}
		if to > World.MAX_BOX:
			return {"error": "too_high", "max": World.MAX_BOX, "tile": [tile.x, tile.y]}
		var w: World = park.world
		if not w.in_map(tile):
			return {"error": "off_map", "tile": [tile.x, tile.y]}
		# A roll, corkscrew or loop must keep riders upside down out of the
		# ground, where the rest of a box may reach below it.
		# With underground building the ground is dug out around the riders.
		if box.size() > 5 and int(box[5]) < w.tile_top(tile) and not w.underground:
			return {"error": "below_ground", "tile": [tile.x, tile.y]}
		var rail: int = int(box[4])
		var low: int = from
		if rail >= w.tile_top(tile):
			low = maxi(from, w.tile_top(tile))
		var b: Dictionary = w.blocker(tile, low, to, World.EL_TRACK, ride_id)
		if not b.is_empty():
			if int(b.get("kind", -1)) < 0:
				return {"error": str(b.get("reason", "blocked")), "tile": [tile.x, tile.y]}
			return {"error": "blocked", "blocker": b, "tile": [tile.x, tile.y]}
	var wall: Dictionary = wall_across(park, seg, joins)
	if not wall.is_empty():
		var at: Array = wall["tile"]
		wall.erase("tile")
		return {"error": "blocked", "blocker": wall, "tile": at}
	return {}


## The wall a piece would run across, as a blocker {"kind": World.EL_SCENERY,
## "id", "from", "to", "tile": [x, y]}, or {}: an edge piece that is not a
## gate (DESIGN 18.1a) on the edge between two neighbouring tiles, one under
## a box of the piece and one under another box of it or of a piece it joins
## end to end, where the wall's band (World.edge_band: 3 m a level, from the
## edge's lower corner + 3 x level to its higher corner + 3 x (level + 1))
## meets both boxes. Track over the top of a wall, or under its foot, is
## fine. The same test WorldArea.edge_problem makes when a wall goes up
## across track, so building, restoring and walling agree. Pure.
static func wall_across(park: Park, seg: TrackSegment, joins: Array = []) -> Dictionary:
	var w: World = park.world if park != null else null
	if w == null or w.width <= 0 or not w.has_edge_pieces():
		return {}
	var others: Array = []
	for j: Variant in joins:
		if j is TrackSegment:
			others.append_array((j as TrackSegment).boxes)
	return wall_between(park, seg.boxes, others)


## wall_across for boxes ([x, y, low, high, ...] each): own, the boxes of
## one piece, and others, the boxes of the pieces it joins end to end. The
## closing search asks it of its first and last piece (TrackCloser). Pure.
static func wall_between(park: Park, own: Array, others: Array) -> Dictionary:
	var w: World = park.world if park != null else null
	if w == null or w.width <= 0 or not w.has_edge_pieces():
		return {}
	for a: int in own.size():
		var ba: Array = own[a]
		var ta: Vector2i = Vector2i(int(ba[0]), int(ba[1]))
		for list_no: int in 2:
			var list: Array = own if list_no == 0 else others
			for k: int in range(a + 1 if list_no == 0 else 0, list.size()):
				var bb: Array = list[k]
				var side: int = World.DIRS.find(Vector2i(int(bb[0]), int(bb[1])) - ta)
				if side < 0:
					continue
				for id: int in w.edge_pieces(ta, side):
					if id == 0:
						continue
					var item: Dictionary = w.scenery_item(id)
					var z0: int = int(item.get("z", 0))
					var z1: int = int(item.get("to", 0))
					if not (z0 < int(ba[3]) and int(ba[2]) < z1 and z0 < int(bb[3]) and int(bb[2]) < z1):
						continue
					var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
					if def != null and def.role == "gate":
						continue
					return {"kind": World.EL_SCENERY, "id": id, "from": z0, "to": z1, "tile": [ta.x, ta.y]}
	return {}


## The first wall any piece of the track runs across (wall_across, each piece
## with the piece after it in ride order, and the joint that closes the
## circuit), or {}. For putting a demolished ride back: the same rule as
## building it piece by piece. Pure.
static func walls_across_track(park: Park, t: TrackRide) -> Dictionary:
	if park == null or park.world == null or not park.world.has_edge_pieces() or t == null:
		return {}
	var n: int = t.segments.size()
	for i: int in n:
		var next: int = -1
		if i >= 1 and i <= t.front_count:
			next = i - 1
		elif i > t.front_count:
			next = i + 1 if i + 1 < n else 0
		var joins: Array = []
		if next >= 0:
			joins.append(t.segments[next])
		var wall: Dictionary = wall_across(park, t.segments[i], joins)
		if not wall.is_empty():
			return wall
	if t.is_circuit_complete():
		# Where the circuit closed: the last front piece (or the station)
		# meets the newest back piece (or the station).
		var a: TrackSegment = t.segments[t.front_count] if t.front_count > 0 else t.segments[0]
		var b: TrackSegment = t.segments[t.front_count + 1] if t.back_count > 0 else t.segments[0]
		if a != b:
			return wall_across(park, a, [b])
	return {}


## The pieces a new piece at this end meets end to end: the last piece of
## that end (the station when it has none) and, when it closes the circuit,
## the last piece of the other end.
static func _joins_of(t: TrackRide, at_front: bool, closes: bool) -> Array:
	var out: Array = []
	var last: TrackSegment = t.last_segment(at_front)
	out.append(last if last != null else t.segments[0])
	if closes:
		var other: TrackSegment = t.last_segment(not at_front)
		out.append(other if other != null else t.segments[0])
	return out


## A ride whose circuit just closed can be tested at once, and one whose
## circuit just opened is building again. The ride store does the same each
## tick; doing it here too means a test can start in the same tick.
static func _sync_state(r: Ride) -> void:
	if r.state == Ride.State.BUILDING and r.track.is_circuit_complete():
		r.state = Ride.State.CLOSED
	elif r.state == Ride.State.CLOSED and not r.track.is_circuit_complete() and r.rider_count() == 0:
		r.state = Ride.State.BUILDING


static func _set_elements(park: Park, r: Ride) -> void:
	park.world.remove_elements(World.EL_TRACK, r.id)
	for seg: TrackSegment in r.track.segments:
		_add_elements(park, r.id, seg)


static func _add_elements(park: Park, ride_id: int, seg: TrackSegment) -> void:
	for box: Array in seg.boxes:
		park.world.add_element(Vector2i(int(box[0]), int(box[1])), World.EL_TRACK, ride_id, maxi(0, int(box[2])), int(box[3]))


static func modifier_flag(modifier: String) -> int:
	match modifier:
		"lift":
			return TrackSegment.FLAG_LIFT
		"brake":
			return TrackSegment.FLAG_BRAKE
		"block":
			return TrackSegment.FLAG_BLOCK
		"launch":
			return TrackSegment.FLAG_LAUNCH
		"photo":
			return TrackSegment.FLAG_PHOTO
	return 0


static func modifier_of(seg: TrackSegment) -> String:
	if seg.flags & TrackSegment.FLAG_LIFT != 0:
		return "lift"
	if seg.flags & TrackSegment.FLAG_BRAKE != 0:
		return "brake"
	if seg.flags & TrackSegment.FLAG_BLOCK != 0:
		return "block"
	if seg.flags & TrackSegment.FLAG_LAUNCH != 0:
		return "launch"
	if seg.flags & TrackSegment.FLAG_PHOTO != 0:
		return "photo"
	return ""


## Refusal for a family this park cannot build, or null.
static func _family_refusal(park: Park, ride_def: RideDef, family: String) -> CommandResult:
	match TrackBuilder.family_state(park, ride_def, family):
		"ok":
			return null
		"research":
			return CommandResult.failure("research", {"name": TrackBuilder.family_name(family)})
		"not_in_park":
			return CommandResult.failure("not_in_park", {"name": TrackBuilder.family_name(family)})
	return CommandResult.failure("bad_value")


# track_start -------------------------------------------------------------------

func _check_start(park: Park, command: Dictionary) -> CommandResult:
	if not CommandInput.has_string(command, "def"):
		return CommandResult.failure("bad_value")
	var ride_def: RideDef = park.defs.ride(str(command["def"]))
	if ride_def == null:
		return CommandResult.failure("unknown_id")
	if ride_def.kind != "tracked" or ride_def.track.is_empty():
		return CommandResult.failure("bad_value")
	if park.research.is_locked(park, ride_def.id):
		return CommandResult.failure("research", {"name": ride_def.name})
	if not RideArea.is_available(park, ride_def.id):
		return CommandResult.failure("not_in_park", {"name": ride_def.name})
	if not CommandInput.has_int(command, "length", -1000, 1000):
		return CommandResult.failure("bad_value")
	var tiles: int = int(command["length"])
	if tiles < TrackCatalog.MIN_STATION or tiles > TrackCatalog.MAX_STATION:
		return CommandResult.failure("station_length")
	if not CommandInput.has_int(command, "x", -4096, 4096) or not CommandInput.has_int(command, "y", -4096, 4096):
		return CommandResult.failure("bad_value")
	if not CommandInput.has_int(command, "dir", 0, 3):
		return CommandResult.failure("bad_value")
	if not CommandInput.has_int(command, "z", -1000, 1000):
		return CommandResult.failure("bad_value")
	var z: int = int(command["z"])
	if z < 0:
		return CommandResult.failure("too_low")
	if z > World.MAX_HEIGHT:
		return CommandResult.failure("too_high", {"max": World.MAX_HEIGHT})
	var t: TrackRide = _station_track(ride_def, command)
	var seg: TrackSegment = t.segments[0]
	var clear: Dictionary = clearance(park, 0, t, seg, 0)
	if not clear.is_empty():
		var code: String = str(clear["error"])
		clear.erase("error")
		return CommandResult.failure(code, clear)
	var cost: int = piece_cost(ride_def, TrackCatalog.station(tiles), "") + support_cost(park, ride_def, seg, TrackCatalog.station(tiles).units) + vehicle_cost(ride_def, t.cars, t.train_count)
	cost += Underground.track_extra(park, seg, piece_cost(ride_def, TrackCatalog.station(tiles), ""))
	var data: Dictionary = {"name": "Station", "cost": cost, "end_height": _height_over(park, t.end_position(true))}
	if not park.finance.can_pay(cost):
		data["cash"] = park.finance.cash
		return CommandResult.failure("no_cash", data, cost)
	return CommandResult.success(cost, 0, data)


static func _station_track(ride_def: RideDef, command: Dictionary) -> TrackRide:
	var t: TrackRide = TrackRide.new()
	t.setup(ride_def, Vector2i(int(command["x"]), int(command["y"])), int(command["z"]), int(command["dir"]), int(command["length"]))
	return t


func _apply_start(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var ride_def: RideDef = park.defs.ride(str(command["def"]))
	var t: TrackRide = _station_track(ride_def, command)
	var station_cost: int = result.cost - vehicle_cost(ride_def, t.cars, t.train_count)
	t.segments[0].cost = station_cost
	var r: Ride = park.rides.add_tracked(park, ride_def, t)
	_add_elements(park, r.id, t.segments[0])
	park.finance.add(park, "L20", -result.cost, r.id)
	r.paid += result.cost
	result.data["id"] = r.id
	result.inverse = [RideArea.ride_demolish(r.id, true)]
	return result


# track_build -------------------------------------------------------------------

## whole true leaves the cash to the caller: a park engineer's change is
## paid as a whole, its sum checked once (_check_engineer).
func _check_build(park: Park, r: Ride, t: TrackRide, command: Dictionary, whole: bool = false) -> CommandResult:
	if not CommandInput.has_string(command, "piece") or not (command.get("front", true) is bool):
		return CommandResult.failure("bad_value")
	var at_front: bool = command.get("front", true)
	var p: TrackPiece = TrackCatalog.piece(str(command["piece"]))
	if p == null:
		return CommandResult.failure("bad_value")
	# A piece put back beyond a gap, before the loose stretch: built forward,
	# so the train runs it from its start (an undo only, see below).
	var loose: bool = CommandInput.get_bool(command, "loose")
	var refusal: CommandResult = _family_refusal(park, r.def, p.family)
	if refusal != null:
		return refusal
	if not TrackBuilder.bank_allowed(r.def, p.bank_in) or not TrackBuilder.bank_allowed(r.def, p.bank_out):
		return CommandResult.failure("bad_value")
	if not TrackBuilder.climb_allowed(r.def, p, at_front or loose):
		return CommandResult.failure("too_steep")
	if t.segments.size() - 1 >= TrackRide.MAX_PIECES:
		return CommandResult.failure("piece_limit")
	if t.is_circuit_complete():
		# A piece an undo would put back on a track closed since: the track
		# has changed, which no later undo mends (so the stack moves past it).
		return CommandResult.failure("changed" if _undo_step(command) else "exists")
	# A line starts at its station: it is built from the other end only.
	if t.line and not at_front:
		return CommandResult.failure("bad_value")
	# A track with a gap is built on from its near end only (UX 4.18). A piece
	# goes back beyond the gap only as an undo of taking it away.
	if command.has("loose") and (not (command["loose"] is bool) or (loose and (at_front or t.shuttle() or not _undo_step(command)))):
		return CommandResult.failure("bad_value")
	if not at_front and not loose and t.loose_count > 0:
		return CommandResult.failure("gap_far_end")
	# At most 4 stations on a transport ride (DESIGN 10.8). A platform piece
	# next to another one makes that station longer, not a new one.
	if p.family == "platform" and not t.line:
		var last: TrackSegment = t.last_segment(at_front)
		var longer: bool = last != null and last.flags & TrackSegment.FLAG_STATION != 0
		if not longer and t.station_count() >= MAX_STATIONS:
			return CommandResult.failure("station_limit", {"max": MAX_STATIONS})
	if not (t.fits_loose(p) if loose else t.fits(p, at_front)):
		return CommandResult.failure("bad_value")
	var modifier: String = CommandInput.get_string(command, "modifier", "")
	if MODIFIERS.find(modifier) < 0:
		return CommandResult.failure("bad_value")
	if not modifier.is_empty():
		var mod_refusal: CommandResult = _family_refusal(park, r.def, TrackBuilder.modifier_family(modifier))
		if mod_refusal != null:
			return mod_refusal
		if not TrackBuilder.modifier_fits(r.def, p, at_front or loose, modifier):
			return CommandResult.failure("bad_value")
		if modifier == "photo" and _photo_index(t, -1) >= 0:
			return CommandResult.failure("one_photo")
	var brake: int = CommandInput.get_int(command, "brake_speed", 0, MAX_BRAKE, -1)
	if brake < 0:
		return CommandResult.failure("bad_value")
	var seg: TrackSegment = t.make_loose(p) if loose else t.make_segment(p, at_front)
	var data: Dictionary = {
		"name": p.name, "closes": t.closes_with(seg, at_front), "piece": p.id,
		"end_height": _height_over(park, seg.frame_at(seg.length if at_front else 0.0).origin),
	}
	# Putting back a loose piece never joins the gap: the near end does that.
	if loose and bool(data["closes"]):
		return CommandResult.failure("bad_value")
	var limit: float = _f(r.def.track, "max_height", 1000.0)
	var span: float = maxf(t.top(), seg.top) - minf(t.bottom(), seg.bottom)
	data["left"] = floori(limit - span + 0.01)
	if span > limit + 0.01:
		data["max"] = int(limit)
		data["height"] = ceili(span - 0.01)
		return CommandResult.failure("too_high", data)
	# A vertical piece stands on the tile edge where the piece before it ends,
	# so the two share tiles. Only that neighbor may overlap it. A loose piece
	# goes before its neighbor, which overlaps it when that one stands so.
	var skip: int = t.last_index(at_front) if absi(p.slope_in) == 3 or p.family == "tilt" else -1
	if loose:
		var after: TrackSegment = t.last_segment(false)
		var after_piece: TrackPiece = TrackCatalog.piece(after.piece) if after != null else null
		skip = t.last_index(false) if after_piece != null and (absi(p.slope_out) == 3 or after_piece.family == "tilt") else -1
	# One trapdoor a ride, and only where the type's longest train fits on it.
	if p.family == "tilt":
		if t.has_tilt():
			return CommandResult.failure("one_tilt", data)
		if not t.tilt_fits_train():
			return CommandResult.failure("tilt_train_long", data)
	# A piece that closes the circuit meets a second neighbor. Where that
	# joint is vertical, or that neighbor is a trapdoor (which hangs over the
	# tile behind it), the two share tiles in the same way. The undo of a
	# cut puts such a joint back.
	var also: int = -1
	if bool(data["closes"]):
		var other: int = t.last_index(not at_front)
		var joined: TrackPiece = TrackCatalog.piece(t.segments[other].piece) if other >= 0 else null
		if joined != null and (absi(seg.slope_out if at_front else seg.slope_in) == 3 or (at_front and joined.family == "tilt")):
			also = other
	var clear: Dictionary = clearance(park, r.id, t, seg, skip, _joins_of(t, at_front, bool(data["closes"])), also)
	if not clear.is_empty():
		var code: String = str(clear["error"])
		clear.erase("error")
		clear.merge(data)
		return CommandResult.failure(code, clear)
	var cost: int = piece_cost(r.def, p, modifier) + support_cost(park, r.def, seg, p.units)
	# Underground building: a piece wholly below the ground costs more
	# (ECONOMY 2.4, src/sim/world/underground.gd).
	cost += Underground.track_extra(park, seg, piece_cost(r.def, p, modifier))
	if command.has("restore"):
		# Putting back a removed piece (an undo): it charges back what the
		# removal refunded and records what the piece had cost. Both come in
		# the command. The cost counts for no more than the piece is worth
		# here. The charge is no more than that cost and no less than a
		# removal would refund now, so building and removing again never
		# gains anything. (Refunds only fall as a ride ages, never rise.) The
		# piece's track effect comes back with it, by the same rule:
		# "restore_fx" (its kind), "restore_fx_sound" and "restore_fx_cost".
		if not CommandInput.has_int(command, "restore_cost", 0, MAX_CENTS):
			return CommandResult.failure("bad_value")
		var paid: int = int(command["restore_cost"])
		var fx_paid: int = 0
		if command.has("restore_fx"):
			var fx_why: String = _restore_fx_refusal(park, t, p, seg, command)
			if fx_why != "":
				return CommandResult.failure(fx_why, data)
			fx_paid = int(command["restore_fx_cost"])
			data["restore_fx_cost"] = mini(fx_paid, TrackRide.FX_COST[int(command["restore_fx"])])
		if not CommandInput.has_int(command, "restore", refund_of(r, paid, false) + refund_of(r, fx_paid, false), paid + fx_paid):
			return CommandResult.failure("bad_value", {"field": "restore"})
		data["restore_cost"] = mini(paid, cost)
		cost = int(command["restore"])
	data["cost"] = cost
	# An undo step is not a purchase once the tool host has checked the cash
	# for the whole undo (WorldArea.sum_checked): it may go below zero. That
	# is putting a removed piece back, or the roll back of an undo that took
	# a piece away. A forward build is checked whatever it carries.
	if not whole and not (_undo_step(command) and WorldArea.sum_checked(command)) and not park.finance.can_pay(cost):
		data["cash"] = park.finance.cash
		return CommandResult.failure("no_cash", data, cost)
	return CommandResult.success(cost, 0, data)


## The ride's riders when the change an undo takes back was made ("riders",
## checked by the caller), 0 when the command does not say: an undo that
## gives back 100% is refused once guests have ridden since (DESIGN 21.2).
static func riders_at(command: Dictionary) -> int:
	return CommandInput.get_int(command, "riders", 0, 2147483647, 0)


## True for a track command that is a step of an undo or of its roll back:
## a build that puts a removed piece back ("restore") or puts back a piece
## an undo took away ("undo"), and a change that carries its money ("cash").
static func _undo_step(command: Dictionary) -> bool:
	return command.has("restore") or CommandInput.get_bool(command, "undo") or command.has("cash")


## Why a piece put back can not have its track effect again ("restore_fx",
## by fx_refusal's rules, on the segment about to be built), or "". Pure.
static func _restore_fx_refusal(park: Park, t: TrackRide, p: TrackPiece, seg: TrackSegment, command: Dictionary) -> String:
	if not CommandInput.has_int(command, "restore_fx", TrackSegment.FX_NONE + 1, TrackRide.FX_COST.size() - 1) \
			or not CommandInput.has_int(command, "restore_fx_sound", TrackSegment.SOUND_HORN, TrackSegment.SOUND_CHIMES) \
			or not CommandInput.has_int(command, "restore_fx_cost", 0, MAX_CENTS):
		return "bad_value"
	var kind: int = int(command["restore_fx"])
	if not t.fx_allowed(kind):
		return "not_for_type"
	if seg.flags & TrackSegment.FLAG_STATION != 0:
		return "fx_station"
	var why: String = TrackRide.fx_shape_refusal(p, kind)
	if why != "":
		return why
	if kind == TrackSegment.FX_JETS or kind == TrackSegment.FX_CONFETTI:
		for box: Array in seg.boxes:
			if Underground.box_state(park.world, box) != Underground.SURFACE:
				return "fx_underground"
	if t.fx_count() >= TrackRide.FX_MAX:
		return "fx_limit"
	return ""


## The fields that make a build put a removed piece back as it was: what it
## had cost, its track effect, and the charge, which is what taking it out
## refunded.
static func _restore_fields(back: Dictionary, seg: TrackSegment, refund: int) -> void:
	back["restore"] = refund
	back["restore_cost"] = seg.cost
	back["restore_ledger"] = "L16"
	if seg.fx != TrackSegment.FX_NONE:
		back["restore_fx"] = seg.fx
		back["restore_fx_sound"] = seg.fx_sound
		back["restore_fx_cost"] = seg.fx_cost


## light: a batch's plain build or removal comes next (_light_next). Unless
## this piece closes the circuit, the track is then refreshed only for that
## item's check (TrackRide.refresh_ends), the rest of the refresh left to
## the last piece of the row, and the result has no "segment".
func _apply_build(park: Park, r: Ride, command: Dictionary, result: CommandResult, light: bool = false) -> CommandResult:
	var t: TrackRide = r.track
	var at_front: bool = command.get("front", true)
	var p: TrackPiece = TrackCatalog.piece(str(command["piece"]))
	var modifier: String = CommandInput.get_string(command, "modifier", "")
	var loose: bool = CommandInput.get_bool(command, "loose")
	var seg: TrackSegment = t.make_loose(p) if loose else t.make_segment(p, at_front)
	# A piece of the way home Close found (TrackBuilder.route_command).
	if CommandInput.get_bool(command, "close"):
		seg.origin = TrackSegment.ORIGIN_CLOSE
	# A platform keeps its station flag (make_segment sets it).
	seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | modifier_flag(modifier)
	if modifier == "brake" or modifier == "block":
		seg.brake_speed = CommandInput.get_int(command, "brake_speed", 0, MAX_BRAKE, 0)
	var undo_cmd: Dictionary = track_remove_last(r.id, at_front)
	undo_cmd["piece"] = p.id
	if command.has("restore"):
		# Putting back a removed piece: charge back what was refunded. Its
		# track effect comes back with it.
		seg.cost = int(result.data["restore_cost"])
		if command.has("restore_fx"):
			seg.fx = int(command["restore_fx"])
			seg.fx_sound = int(command["restore_fx_sound"]) if seg.fx == TrackSegment.FX_SOUND else TrackSegment.SOUND_HORN
			seg.fx_cost = int(result.data["restore_fx_cost"])
		park.finance.add(park, str(command.get("restore_ledger", "L16")) if str(command.get("restore_ledger", "L16")) == "L20" else "L16", -result.cost, r.id)
		undo_cmd["undo"] = false
	else:
		seg.cost = result.cost
		park.finance.add(park, "L20", -result.cost, r.id)
		undo_cmd["undo"] = true
		# Riders so far: the undo is refused only once guests ride after the
		# build (DESIGN 21.2, "since the action"), not for riders before it.
		undo_cmd["riders"] = r.riders_total
	r.paid += seg.cost + seg.fx_cost
	var old_trains: int = t.train_count
	var gap: int = t.loose_count
	if loose:
		t.add_loose(seg, false)
	else:
		t.add_segment(seg, at_front, false)
	if light and not t.ends_meet():
		t.refresh_ends()
	else:
		t.refresh()
	# A piece that joins a gap makes the loose stretch part of the front
	# (TrackRide.refresh): taking it away again opens the same gap.
	if at_front and gap > 0 and t.loose_count == 0:
		undo_cmd["gap"] = gap
	# Closing the circuit cuts the train count to what fits (TrackRide.refresh).
	# The cut trains are paid back; taking the piece away again puts them back.
	var train_back: int = _pay_cut(park, r, old_trains, undo_cmd)
	if train_back > 0:
		result.refund += train_back
		result.data["train_refund"] = train_back
	_add_elements(park, r.id, seg)
	_sync_state(r)
	if not light:
		result.data["segment"] = seg.id
	result.inverse = [undo_cmd]
	return result


## Trains a change cut, when TrackRide.refresh kept the count to what fits on
## the closed track: paid back at the price the station charged for them, at
## the demolish rate (refund_of) as L16, like a cheaper modifier (DESIGN 13).
## The undo command gets the old count and the money, so it puts the trains
## back and charges exactly that again. Returns what was paid back.
static func _pay_cut(park: Park, r: Ride, old_trains: int, undo_cmd: Dictionary) -> int:
	var t: TrackRide = r.track
	if t.train_count >= old_trains:
		return 0
	var worth: int = vehicle_cost(r.def, t.cars, old_trains) - vehicle_cost(r.def, t.cars, t.train_count)
	var back: int = refund_of(r, worth, false)
	if back > 0:
		park.finance.add(park, "L16", back, r.id)
	r.paid = maxi(0, r.paid - worth)
	undo_cmd["trains"] = old_trains
	undo_cmd["train_cash"] = back
	return back


## Trains a save had that the closed track has no room for now
## (TrackRide.trains_cut, set as the track loads; an older build counted
## block boundaries closer than a train is long): paid back at their full
## price as L16, since the player did nothing (a cut after an edit pays the
## demolish rate, _pay_cut), never more than the ride's price paid, and
## nothing on a ride the scenario placed, as for a ride dropped on loading
## (RideStore._drop). Told with the event "ride.trains_cut" {"ride", "name",
## "trains" cut, "left" running now, "refund"}. The ride store calls this
## once the ride has loaded. Returns what was paid back.
static func pay_load_cut(park: Park, r: Ride) -> int:
	if r == null or r.track == null or r.track.trains_cut <= 0:
		return 0
	var t: TrackRide = r.track
	var cut: int = t.trains_cut
	t.trains_cut = 0
	var worth: int = vehicle_cost(r.def, t.cars, t.train_count + cut) - vehicle_cost(r.def, t.cars, t.train_count)
	var back: int = 0 if r.scenario_placed else clampi(worth, 0, maxi(0, r.paid))
	if back > 0:
		park.finance.add(park, "L16", back, r.id)
	r.paid = maxi(0, r.paid - worth)
	park.events.push("ride.trains_cut", {"ride": r.id, "name": r.name, "trains": cut, "left": t.train_count, "refund": back})
	return back


## What putting cut trains back charges, from an undo command that carries
## "trains" and "train_cash" (_pay_cut), or -1 when the fields are bad. No
## more than the trains are worth now and no less than taking them away would
## pay back now, so cutting and undoing never gains anything. 0 when the
## command has neither field, or the count would not change. Pure.
static func _cut_charge(r: Ride, t: TrackRide, command: Dictionary) -> int:
	if not command.has("trains") and not command.has("train_cash"):
		return 0
	if not CommandInput.has_int(command, "trains", 1, t.type_trains_max()):
		return -1
	var worth: int = 0
	if t.is_circuit_complete():
		if int(command["trains"]) < t.train_count:
			return -1
		worth = vehicle_cost(r.def, t.cars, int(command["trains"])) - vehicle_cost(r.def, t.cars, t.train_count)
	if not CommandInput.has_int(command, "train_cash", refund_of(r, worth, false), worth):
		return -1
	return int(command["train_cash"])


## A check's result with the charge for cut trains put back (_cut_charge)
## added to its cost: refused with no_cash when the whole is a charge the
## cash can't pay, unless the tool host checked the undo's sum, or the
## caller checks the sum (whole, as for _check_build).
static func _with_charge(park: Park, command: Dictionary, res: CommandResult, charge: int, whole: bool = false) -> CommandResult:
	if charge <= 0 or not res.ok:
		return res
	res.cost += charge
	var net: int = res.cost - res.refund
	if net > 0 and not whole and not WorldArea.sum_checked(command) and not park.finance.can_pay(net):
		res.data["cost"] = net
		res.data["cash"] = park.finance.cash
		return CommandResult.failure("no_cash", res.data, net)
	return res


## Puts back the trains a change cut (_pay_cut), when the undo command says
## so and the track is closed: the count, what the ride has cost, and the
## charge, which the check gave (_cut_charge).
static func _put_back_cut(park: Park, r: Ride, command: Dictionary, charge: int) -> void:
	var t: TrackRide = r.track
	if not command.has("trains") or not t.is_circuit_complete():
		return
	var count: int = int(command["trains"])
	r.paid += vehicle_cost(r.def, t.cars, count) - vehicle_cost(r.def, t.cars, t.train_count)
	t.train_count = count
	if charge > 0:
		park.finance.add(park, "L16", -charge, r.id)


static func _photo_index(t: TrackRide, skip: int) -> int:
	for i: int in t.segments.size():
		if i != skip and t.segments[i].flags & TrackSegment.FLAG_PHOTO != 0:
			return i
	return -1


static func _height_over(park: Park, pos: Vector3) -> int:
	if park == null or park.world == null or park.world.width <= 0:
		return roundi(pos.y)
	return roundi(pos.y - park.world.ground_at(pos.x, pos.z))


# track_remove_last ----------------------------------------------------------------

func _check_remove(park: Park, r: Ride, t: TrackRide, command: Dictionary) -> CommandResult:
	if not (command.get("front", true) is bool) or not (command.get("undo", false) is bool):
		return CommandResult.failure("bad_value")
	var at_front: bool = command.get("front", true)
	var undo: bool = command.get("undo", false)
	# The undo of the piece that joined a gap (_apply_build): it is the piece
	# before the gap's loose pieces, which are a loose stretch again after.
	var gap: int = 0
	if command.has("gap"):
		if not at_front or not t.is_circuit_complete() or t.loose_count > 0 or t.line or t.shuttle() \
				or not CommandInput.has_int(command, "gap", 1, t.front_count - 1):
			return CommandResult.failure("bad_value")
		gap = int(command["gap"])
	var seg: TrackSegment = t.segments[t.front_count - gap] if gap > 0 else t.last_segment(at_front)
	if seg == null:
		return CommandResult.failure("empty")
	if command.has("piece") and CommandInput.get_string(command, "piece", "") != seg.piece:
		return CommandResult.failure("changed")
	if command.has("riders") and not CommandInput.has_int(command, "riders", 0, r.riders_total):
		return CommandResult.failure("bad_value")
	if undo and r.riders_total > riders_at(command):
		return CommandResult.failure("undo_blocked")
	# The count from before the piece closed the circuit, and the trains that
	# closing cut charged again (_apply_build).
	var charge: int = _cut_charge(r, t, command)
	if charge < 0:
		return CommandResult.failure("bad_value")
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	# A track effect on the piece goes with it, refunded by the same rule.
	var refund: int = refund_of(r, seg.cost, undo) + refund_of(r, seg.fx_cost, undo)
	var data: Dictionary = {"name": p.name if p != null else seg.piece, "refund": refund, "piece": seg.piece}
	return _with_charge(park, command, CommandResult.success(0, refund, data), charge)


## light: a batch's plain build or removal comes next (_light_next). The
## track is then refreshed only for that item's check (TrackRide
## refresh_ends), and the track's place in the world is left as it was: a
## piece's own track never blocks it (clearance), and the batch sets the
## place once, after its last item (_apply_batch).
func _apply_remove(park: Park, r: Ride, command: Dictionary, result: CommandResult, light: bool = false) -> CommandResult:
	var at_front: bool = command.get("front", true)
	var undo: bool = command.get("undo", false)
	var t: TrackRide = r.track
	var gap: int = CommandInput.get_int(command, "gap", 1, TrackRide.MAX_PIECES, 0)
	# The first piece of a loose stretch goes back there on undo.
	var was_loose: bool = not at_front and t.loose_count > 0
	# Taking away the piece that closed the circuit: the trains from before.
	_put_back_cut(park, r, command, result.cost)
	var seg: TrackSegment = t.remove_last(at_front, gap, not light)
	if light:
		t.refresh_ends()
	else:
		_set_elements(park, r)
	_sync_state(r)
	if result.refund > 0:
		park.finance.add(park, "L20" if undo else "L16", result.refund, r.id)
	r.paid = maxi(0, r.paid - seg.cost - seg.fx_cost)
	var back: Dictionary = track_build(r.id, at_front, seg.piece, modifier_of(seg), seg.brake_speed)
	if seg.origin == TrackSegment.ORIGIN_CLOSE:
		back["close"] = true
	if was_loose:
		back["loose"] = true
	if not undo:
		# Putting the piece back charges back its own refund and its
		# effect's, and the effect comes back with it.
		_restore_fields(back, seg, result.refund)
	else:
		# The roll back of an undo: builds again at today's price, and is
		# marked so it is not a purchase once the undo's sum was checked.
		back["undo"] = true
	result.inverse = [back]
	return result


# track_cut ----------------------------------------------------------------------

func _check_cut(r: Ride, t: TrackRide, command: Dictionary) -> CommandResult:
	if not CommandInput.has_int(command, "from", 1, TrackRide.MAX_PIECES) or not CommandInput.has_int(command, "to", 1, TrackRide.MAX_PIECES):
		return CommandResult.failure("bad_value")
	var i: int = int(command["from"])
	var j: int = int(command["to"])
	var why: String = t.cut_refusal(i, j)
	if why != "":
		return CommandResult.failure(why, {"from": i, "to": j})
	# Each piece and its track effect, as Demolish last refunds them.
	var refund: int = 0
	for k: int in range(i, j + 1):
		refund += refund_of(r, t.segments[k].cost, false) + refund_of(r, t.segments[k].fx_cost, false)
	return CommandResult.success(0, refund, {"pieces": j - i + 1, "refund": refund, "from": i, "to": j})


func _apply_cut(park: Park, r: Ride, command: Dictionary, result: CommandResult) -> CommandResult:
	var t: TrackRide = r.track
	var i: int = int(command["from"])
	var j: int = int(command["to"])
	# The undo puts each piece back as Demolish last's undo does, in an order
	# that builds on what is there: the pieces built forward from the near
	# end on, then the others from the far side of the gap in, each at its
	# own end (and a loose one before the loose stretch).
	var restores: Array = []
	var forward_end: int = t.front_count + t.loose_count
	var near: int = t.front_count
	for k: int in range(i, mini(j, near) + 1):
		restores.append(_restore_of(r, t.segments[k], true, false))
	for k: int in range(j, maxi(i, near + 1) - 1, -1):
		restores.append(_restore_of(r, t.segments[k], false, k <= forward_end))
	var worth: int = 0
	for seg: TrackSegment in t.cut(i, j):
		worth += seg.cost + seg.fx_cost
	_set_elements(park, r)
	_sync_state(r)
	if result.refund > 0:
		park.finance.add(park, "L16", result.refund, r.id)
	r.paid = maxi(0, r.paid - worth)
	# A batch holds at most MAX_BATCH builds: a longer span undoes in several,
	# run one after another (ToolHost.undo).
	var inverse: Array[Dictionary] = []
	for at: int in range(0, restores.size(), MAX_BATCH):
		inverse.append(track_batch(r.id, restores.slice(at, at + MAX_BATCH)))
	result.data["gap"] = t.has_gap()
	result.inverse = inverse
	return result


## The build that puts a cut piece back as it was (_restore_fields), at the
## front or the back end, or before the loose stretch.
static func _restore_of(r: Ride, seg: TrackSegment, at_front: bool, loose: bool) -> Dictionary:
	var back: Dictionary = track_build(r.id, at_front, seg.piece, modifier_of(seg), seg.brake_speed)
	if seg.origin == TrackSegment.ORIGIN_CLOSE:
		back["close"] = true
	if loose:
		back["loose"] = true
	_restore_fields(back, seg, refund_of(r, seg.cost, false) + refund_of(r, seg.fx_cost, false))
	return back


# track_finish and track_operation ------------------------------------------------

func _check_shuttle(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _tracked(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var why_not: CommandResult = _editable(r)
	if why_not != null:
		return why_not
	var t: TrackRide = r.track
	# The undo of a change that cut trains puts them back (_pay_cut). Either
	# change leaves the track open then, so all of them stay.
	var charge: int = _cut_charge(r, t, command)
	if charge < 0:
		return CommandResult.failure("bad_value")
	if str(command["type"]) == "track_operation":
		var op: Variant = command.get("operation")
		if not (op is String):
			return CommandResult.failure("bad_value")
		if not t.modes().has(op):
			return CommandResult.failure("not_for_type")
		if op == t.operation:
			return CommandResult.failure("bad_value")
		return _with_charge(park, command, CommandResult.success(0, 0, {"operation": op}), charge)
	if not (command.get("done") is bool):
		return CommandResult.failure("bad_value")
	if not t.shuttle():
		return CommandResult.failure("not_shuttle")
	var done: bool = command["done"]
	if done == t.shuttle_done:
		return CommandResult.failure("bad_value")
	if done:
		var shape: String = t.shuttle_shape()
		if shape != "":
			return CommandResult.failure(shape)
	return _with_charge(park, command, CommandResult.success(0, 0, {"done": done}), charge)


func _apply_shuttle(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _tracked(park, command)
	var t: TrackRide = r.track
	_put_back_cut(park, r, command, _cut_charge(r, t, command))
	var back: Dictionary = {}
	if str(command["type"]) == "track_operation":
		back = track_operation(r.id, t.operation)
		t.operation = str(command["operation"])
		t.shuttle_done = false
	else:
		t.shuttle_done = command["done"]
		back = track_finish(r.id, not t.shuttle_done)
	var old_trains: int = t.train_count
	t.refresh()
	# A finished shuttle runs one train (max_trains): the others are paid back.
	var train_back: int = _pay_cut(park, r, old_trains, back)
	if train_back > 0:
		result.refund += train_back
		result.data["train_refund"] = train_back
	_sync_state(r)
	result.inverse = [back]
	return result


# track_fx ----------------------------------------------------------------------

## Why the piece at this index of the ride cannot take an effect of this
## kind (TrackSegment.FX_JETS to FX_SOUND), or "" when it can: "unknown_id",
## "bad_value", "not_for_type" (the type may not have this kind:
## TrackRide.fx_allowed), "fx_station",
## "fx_straight_only" (a light tunnel: straight, flat or gently sloped),
## "fx_underground" (jets and confetti), "fx_limit" (TrackRide.FX_MAX on the
## ride already, this piece not among them). For the card's greyed kinds.
## Money is not asked here. Pure.
static func fx_refusal(park: Park, ride_id: int, segment: int, kind: int) -> String:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or r.def == null:
		return "unknown_id"
	var t: TrackRide = r.track
	if segment < 0 or segment >= t.segments.size() or kind <= TrackSegment.FX_NONE or kind >= TrackRide.FX_COST.size():
		return "bad_value"
	if not t.fx_allowed(kind):
		return "not_for_type"
	var seg: TrackSegment = t.segments[segment]
	if segment == 0 or (seg.flags & TrackSegment.FLAG_STATION) != 0:
		return "fx_station"
	var why: String = TrackRide.fx_shape_refusal(TrackCatalog.piece(seg.piece), kind)
	if why != "":
		return why
	if kind == TrackSegment.FX_JETS or kind == TrackSegment.FX_CONFETTI:
		for box: Array in seg.boxes:
			if Underground.box_state(park.world, box) != Underground.SURFACE:
				return "fx_underground"
	if seg.fx == TrackSegment.FX_NONE and t.fx_count() >= TrackRide.FX_MAX:
		return "fx_limit"
	return ""


## The check of track_fx. An undo carries its money in "cash" (paid out, less
## than 0 for a charge): taking an effect off pays back no more than it cost;
## putting one back charges no more than its price and no less than taking it
## off would refund now, so going back and forth never gains anything.
func _check_fx(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _tracked(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var t: TrackRide = r.track
	if not CommandInput.has_int(command, "segment", 0, t.segments.size() - 1) \
			or not CommandInput.has_int(command, "kind", TrackSegment.FX_NONE, TrackRide.FX_COST.size() - 1) \
			or not CommandInput.has_int(command, "sound", TrackSegment.SOUND_HORN, TrackSegment.SOUND_CHIMES):
		return CommandResult.failure("bad_value")
	var index: int = int(command["segment"])
	var kind: int = int(command["kind"])
	var sound: int = int(command["sound"]) if kind == TrackSegment.FX_SOUND else TrackSegment.SOUND_HORN
	var seg: TrackSegment = t.segments[index]
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	var data: Dictionary = {"name": p.name if p != null else seg.piece, "segment": index, "kind": kind}
	if kind == seg.fx and sound == seg.fx_sound:
		return CommandResult.failure("bad_value", data)
	if kind != TrackSegment.FX_NONE:
		var why: String = fx_refusal(park, r.id, index, kind)
		if why != "":
			return CommandResult.failure(why, data)
	if command.has("cash"):
		if not CommandInput.has_int(command, "cash", -MAX_CENTS, MAX_CENTS):
			return CommandResult.failure("bad_value")
		var cash: int = int(command["cash"])
		if kind == TrackSegment.FX_NONE:
			if cash < 0 or cash > seg.fx_cost:
				return CommandResult.failure("bad_value", {"field": "cash"})
			data["refund"] = cash
			return CommandResult.success(0, cash, data)
		var price: int = TrackRide.FX_COST[kind]
		if seg.fx != TrackSegment.FX_NONE or -cash > price or -cash < refund_of(r, price, false):
			return CommandResult.failure("bad_value", {"field": "cash"})
		if not WorldArea.sum_checked(command) and not park.finance.can_pay(-cash):
			data["cash"] = park.finance.cash
			return CommandResult.failure("no_cash", data, -cash)
		data["cost"] = -cash
		return CommandResult.success(-cash, 0, data)
	# Only the sound changes: free.
	if kind == seg.fx:
		return CommandResult.success(0, 0, data)
	var cost: int = TrackRide.FX_COST[kind]
	var refund: int = refund_of(r, seg.fx_cost, false) if seg.fx != TrackSegment.FX_NONE else 0
	if cost > 0:
		data["cost"] = cost
	if refund > 0:
		data["refund"] = refund
	if cost > refund and not park.finance.can_pay(cost - refund):
		data["cash"] = park.finance.cash
		return CommandResult.failure("no_cash", data, cost - refund)
	return CommandResult.success(cost, refund, data)


func _apply_fx(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _tracked(park, command)
	var t: TrackRide = r.track
	var index: int = int(command["segment"])
	var kind: int = int(command["kind"])
	var sound: int = int(command["sound"]) if kind == TrackSegment.FX_SOUND else TrackSegment.SOUND_HORN
	var seg: TrackSegment = t.segments[index]
	var old_kind: int = seg.fx
	var old_sound: int = seg.fx_sound
	var undo: bool = command.has("cash")
	if result.refund > 0:
		park.finance.add(park, "L20" if undo else "L16", result.refund, r.id)
	if result.cost > 0:
		park.finance.add(park, "L20", -result.cost, r.id)
	var inverse: Array[Dictionary] = []
	if kind == old_kind:
		# The sound alone.
		inverse.append(track_fx(r.id, index, old_kind, old_sound))
	else:
		if old_kind != TrackSegment.FX_NONE:
			r.paid = maxi(0, r.paid - seg.fx_cost)
		var paid: int = result.cost
		r.paid += paid
		if kind != TrackSegment.FX_NONE:
			var off: Dictionary = track_fx(r.id, index, TrackSegment.FX_NONE)
			off["cash"] = paid
			inverse.append(off)
		if old_kind != TrackSegment.FX_NONE:
			var again: Dictionary = track_fx(r.id, index, old_kind, old_sound)
			again["cash"] = -result.refund
			inverse.append(again)
		seg.fx_cost = paid if kind != TrackSegment.FX_NONE else 0
	seg.fx = kind
	seg.fx_sound = sound
	t.fx_version += 1
	# The bonus counts the effects (B_effects, RATINGS 9.7). The track, the
	# test and E, I and N before the bonus stay as they are.
	r.bonus_dirty = true
	result.inverse = inverse
	return result


# track_batch -------------------------------------------------------------------

## A track_batch command's check, made a few items at a time for a long
## batch (TrackFinisher): batch_check() starts one, check_on() goes on with
## it. result is null until the answer is known.
class BatchCheck extends RefCounted:
	var r: Ride = null
	var list: Array = []
	## The track as the items before next leave it.
	var plan: TrackRide = null
	var cost: int = 0
	var refund: int = 0
	var checked: bool = false
	var modifies: bool = false
	var mixed: bool = false
	var touched: Dictionary = {}
	var joined: bool = false
	var next: int = 0
	var result: CommandResult = null


func _check_batch(park: Park, command: Dictionary) -> CommandResult:
	var bc: BatchCheck = batch_check(park, command)
	while bc.result == null:
		_batch_on(park, bc, MAX_BATCH)
	return bc.result


## The check of a track_batch command, started: what is checked before its
## items, and a copy of the track for them. The items come in check_on().
## Pure.
func batch_check(park: Park, command: Dictionary) -> BatchCheck:
	var bc: BatchCheck = BatchCheck.new()
	var r: Ride = _tracked(park, command)
	if r == null:
		bc.result = CommandResult.failure("unknown_id")
		return bc
	var why_not: CommandResult = _editable(r)
	if why_not != null:
		bc.result = why_not
		return bc
	var list: Array = CommandInput.get_array(command, "commands", MAX_BATCH)
	if list.is_empty():
		bc.result = CommandResult.failure("bad_value")
		return bc
	bc.r = r
	bc.list = list
	bc.plan = r.track.plan_copy()
	# An undo's sum was checked once by the tool host: its undo steps skip
	# their own cash checks, here and in the items' own checks.
	bc.checked = WorldArea.sum_checked(command)
	# A batch of modifier changes (a repair, or its undo) is that alone, each
	# piece once: they act on the built track, which builds would renumber.
	# A finish (TrackFinisher) is the one other batch with them: it puts the
	# chain on built pieces first, and may set the launch speed, then takes
	# pieces off the front and builds the way home, and its undo puts them
	# back in the other order. So its settings all come before the first
	# build or removal, or all after the last, and each modifier change is on
	# a front piece that no removal of the batch takes away. Those keep their
	# places through the whole batch. A speed is set in a finish only.
	var modifies: bool = false
	var speeds: bool = false
	var shapes: bool = false
	for item: Variant in list:
		if item is Dictionary:
			var kind: String = str((item as Dictionary).get("type", ""))
			if kind == "track_modify":
				modifies = true
			elif kind == "track_speed":
				speeds = true
			else:
				shapes = true
	bc.modifies = modifies
	bc.mixed = (modifies or speeds) and shapes
	if (speeds and not shapes) or (bc.mixed and not _finish_order(r.track, list)):
		bc.result = CommandResult.failure("bad_value")
	return bc


## Checks up to n more items of a batch check (batch_check), as check()
## does. True once bc.result is known. Pure: only bc changes. Park.check()
## also looks through the map's own trees (TreeClearing) while it checks;
## this does not, so for a batch whose pieces meet no scenery, as a finish's
## never do (the closer and its leads keep clear of everything), the answer
## is the same.
func check_on(park: Park, bc: BatchCheck, n: int) -> bool:
	if bc.result == null:
		_batch_on(park, bc, n)
	return bc.result != null


## The next n items of a batch check, at least one; the answer once the last
## is checked.
func _batch_on(park: Park, bc: BatchCheck, n: int) -> void:
	var r: Ride = bc.r
	var plan: TrackRide = bc.plan
	var list: Array = bc.list
	var end: int = mini(list.size(), bc.next + maxi(1, n))
	# The plan keeps the loose stretch of a gap it joins apart (TrackRide
	# refresh), so nothing may follow the piece that joins one.
	while bc.next < end:
		var i: int = bc.next
		bc.next += 1
		var item: Variant = list[i]
		if not (item is Dictionary) or bc.joined:
			bc.result = CommandResult.failure("bad_value", {"index": i})
			return
		var sub: Dictionary = _item(item, bc.checked)
		if CommandInput.get_int(sub, "ride", 0, 2147483647, -1) != r.id:
			bc.result = CommandResult.failure("bad_value", {"index": i})
			return
		var res: CommandResult
		match CommandInput.get_string(sub, "type", ""):
			"track_build":
				res = _check_build(park, r, plan, sub)
				if res.ok:
					var at_front: bool = sub.get("front", true)
					var loose: bool = CommandInput.get_bool(sub, "loose")
					var p: TrackPiece = TrackCatalog.piece(str(sub["piece"]))
					var seg: TrackSegment = plan.make_loose(p) if loose else plan.make_segment(p, at_front)
					seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | modifier_flag(CommandInput.get_string(sub, "modifier", ""))
					# An effect put back counts toward the most a ride may have.
					if sub.has("restore") and sub.has("restore_fx"):
						seg.fx = int(sub["restore_fx"])
					# Before a plain build or removal the copy is refreshed
					# only for its check (_light_next).
					var light: bool = _light_next(list, i, plan)
					if loose:
						plan.add_loose(seg, not light)
					else:
						plan.add_segment(seg, at_front, not light)
					if light:
						plan.refresh_ends()
					bc.joined = plan.is_circuit_complete() and plan.loose_count > 0
			"track_remove_last":
				res = _check_remove(park, r, plan, sub)
				if res.ok:
					var light: bool = _light_next(list, i, plan)
					plan.remove_last(sub.get("front", true), CommandInput.get_int(sub, "gap", 1, TrackRide.MAX_PIECES, 0), not light)
					if light:
						plan.refresh_ends()
			"track_modify":
				# Checked on the track as it is: an undo of two that each cut trains could be refused (no game path makes one).
				var at: int = CommandInput.get_int(sub, "segment", 1, 1000000, -1)
				if at < 0 or bc.touched.has(at):
					bc.result = CommandResult.failure("bad_value", {"index": i})
					return
				bc.touched[at] = true
				res = _check_modify(park, sub)
			"track_speed":
				var which: String = "speed:" + CommandInput.get_string(sub, "which", "")
				if bc.touched.has(which):
					bc.result = CommandResult.failure("bad_value", {"index": i})
					return
				bc.touched[which] = true
				res = _check_speed(park, sub)
			_:
				bc.result = CommandResult.failure("bad_value", {"index": i})
				return
		if bc.modifies and not bc.mixed and str(sub["type"]) != "track_modify":
			bc.result = CommandResult.failure("bad_value", {"index": i})
			return
		if not res.ok:
			res.data["index"] = i
			bc.result = res
			return
		# The items run in order, each paid from what the ones before it
		# left, so the cash is checked the same way.
		bc.cost += res.cost
		if res.cost > 0 and not (bc.checked and _undo_step(sub)) and not park.finance.can_pay(bc.cost - bc.refund):
			bc.result = CommandResult.failure("no_cash", {"cost": bc.cost, "pieces": list.size(), "index": i, "cash": park.finance.cash}, bc.cost)
			return
		bc.refund += res.refund
	if bc.next >= list.size():
		bc.result = CommandResult.success(bc.cost, bc.refund, {"cost": bc.cost, "pieces": list.size(), "closes": plan.is_circuit_complete()})


func _apply_batch(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _tracked(park, command)
	var list: Array = CommandInput.get_array(command, "commands", MAX_BATCH)
	var checked: bool = WorldArea.sum_checked(command)
	var undo_list: Array = []
	# A row of plain builds and removals refreshes the track fully once, at
	# its last piece (_light_next), and a removal in it leaves the track's
	# place in the world to be set once, after the last item (stale).
	var light: bool = false
	var stale: bool = false
	for i: int in list.size():
		var sub: Dictionary = _item(list[i], checked)
		var res: CommandResult = check(park, sub)
		if not res.ok:
			# Not after the batch check, but should it happen, put back what
			# was done, newest first, and fail as a whole.
			if light:
				r.track.refresh()
			if stale:
				_set_elements(park, r)
			for inv: Variant in undo_list:
				apply(park, inv)
			res.data["index"] = i
			return res
		light = _light_next(list, i, r.track)
		match str(sub["type"]):
			"track_build":
				res = _apply_build(park, r, sub, res, light)
			"track_remove_last":
				res = _apply_remove(park, r, sub, res, light)
				stale = light
			"track_modify":
				res = _apply_modify(park, sub, res)
			"track_speed":
				res = _apply_speed(park, sub, res)
		# Trains a closing piece or a block taken off cut, paid back (_pay_cut).
		result.refund += int(res.data.get("train_refund", 0))
		for inv: Dictionary in res.inverse:
			undo_list.push_front(inv)
	if stale:
		_set_elements(park, r)
	result.inverse = [track_batch(r.id, undo_list)]
	return result


## True when item i of a batch (list) may leave the rest of its refresh of
## the track t to the items after it: a build or removal, on a track that
## is no line and no shuttle, with a plain build at the front end next
## (_build_follows) or a plain removal (no gap, no trains to put back).
## Those checks read of the refreshed track only whether the ends meet and
## the highest and lowest rail (TrackRide.refresh_ends); the rest they take
## from the pieces and the counts. The last item of a row refreshes fully,
## so the track ends as if each piece had. Pure.
static func _light_next(list: Array, i: int, t: TrackRide) -> bool:
	if i < 0 or i >= list.size() or not (list[i] is Dictionary):
		return false
	var item: Dictionary = list[i]
	var kind: String = CommandInput.get_string(item, "type", "")
	if kind != "track_build" and kind != "track_remove_last":
		return false
	if _build_follows(list, i, t):
		return true
	if t.line or t.shuttle() or i + 1 >= list.size() or not (list[i + 1] is Dictionary):
		return false
	var next: Dictionary = list[i + 1]
	return CommandInput.get_string(next, "type", "") == "track_remove_last" and not next.has("gap") and not next.has("trains") and not next.has("train_cash")


## A batch item as its own command: marked "sum_checked" when the batch is,
## so an undo step in it skips its cash check too (only undo steps read it).
static func _item(item: Dictionary, checked: bool) -> Dictionary:
	if not checked:
		return item
	var marked: Dictionary = item.duplicate(true)
	marked["sum_checked"] = true
	return marked


## True when a batch of settings (modifier changes and speeds), builds and
## removals is one a finish makes, or its undo (see _check_batch): on a
## track with no gap, every build and removal at the front end and none of
## them across a gap, the settings all before the first of those (a finish,
## so only on a track not yet closed) or all after the last (its undo), and
## each modifier change on a front piece the batch's removals leave in place.
## Pure.
static func _finish_order(t: TrackRide, list: Array) -> bool:
	if t.loose_count > 0:
		return false
	var first_shape: int = -1
	var last_shape: int = -1
	var removals: int = 0
	for i: int in list.size():
		if not (list[i] is Dictionary):
			return false
		var item: Dictionary = list[i]
		if ["track_modify", "track_speed"].has(str(item.get("type", ""))):
			continue
		if not (item.get("front", true) is bool) or not bool(item.get("front", true)) or item.has("loose") or item.has("gap"):
			return false
		if first_shape < 0:
			first_shape = i
		last_shape = i
		if str(item.get("type", "")) == "track_remove_last":
			removals += 1
	var before: bool = true
	var after: bool = true
	for i: int in list.size():
		var item: Dictionary = list[i]
		var kind: String = str(item.get("type", ""))
		if kind != "track_modify" and kind != "track_speed":
			continue
		if i > first_shape:
			before = false
		if i < last_shape:
			after = false
		if kind == "track_modify" and not CommandInput.has_int(item, "segment", 1, t.front_count - removals):
			return false
	return (before and not t.is_circuit_complete()) or after


# track_engineer ----------------------------------------------------------------

func _check_engineer(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _tracked(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var why_not: CommandResult = _editable(r)
	if why_not != null:
		return why_not
	var steps: Array = CommandInput.get_array(command, "steps", MAX_BATCH)
	if steps.is_empty() or not CommandInput.has_int(command, "fee", -TrackEngineer.FEE_MAX, TrackEngineer.FEE_MAX):
		return CommandResult.failure("bad_value")
	var undo: bool = CommandInput.get_bool(command, "undo")
	var fee: int = int(command["fee"])
	var checked: bool = WorldArea.sum_checked(command)
	if undo:
		if fee > 0:
			return CommandResult.failure("bad_value", {"field": "fee"})
	elif checked:
		# Only an undo has its sum checked by the tool host (ToolHost.undo).
		# A change always has its sum checked here.
		return CommandResult.failure("bad_value", {"field": "sum_checked"})
	elif fee != TrackEngineer.fee(park, r.id) or CommandInput.get_string(command, "key", "") != TrackEngineer.key_of(r.track):
		return CommandResult.failure("engineer_stale")
	elif CommandInput.get_bool(command, "calm") and not TrackEngineer.can_calm(park, r.id):
		# A calmer ride was found for a ride that passed its test and that
		# few guests would ride. Opened, tested again or changed since, it
		# is not that ride any more.
		return CommandResult.failure("engineer_stale")
	var cost: int = maxi(fee, 0)
	var refund: int = maxi(-fee, 0)
	# The steps run in order, so each is checked on a planning copy that has
	# the ones before it: a swap cuts a piece out and builds others in its
	# place, and the steps after it count pieces as they are then. A change
	# is paid as a whole: its steps leave the cash to the sum at the end, so
	# what a cut pays back counts for the builds after it.
	var plan: TrackRide = r.track.plan_copy()
	var shaped: bool = false
	var touched: Dictionary = {}
	var pieces_touched: Dictionary = {}
	for i: int in steps.size():
		var item: Variant = steps[i]
		if not (item is Dictionary):
			return CommandResult.failure("bad_value", {"index": i})
		var sub: Dictionary = _item(item, checked)
		var kind: String = CommandInput.get_string(sub, "type", "")
		if not ENGINEER_STEPS.has(kind) or CommandInput.get_int(sub, "ride", 0, 2147483647, -1) != r.id:
			return CommandResult.failure("bad_value", {"index": i})
		# A change is made of plain steps. The steps that carry their money or
		# put a piece back belong to its undo.
		if not undo and _undo_step(sub):
			return CommandResult.failure("bad_value", {"index": i})
		if kind == "track_modify":
			# Each piece at most once between two changes of shape.
			var what: String = str(sub.get("segment", ""))
			if pieces_touched.has(what):
				return CommandResult.failure("bad_value", {"index": i})
			pieces_touched[what] = true
		elif kind == "track_speed" or kind == "track_trains":
			var which: String = kind + ":" + str(sub.get("which", ""))
			if touched.has(which):
				return CommandResult.failure("bad_value", {"index": i})
			touched[which] = true
		var res: CommandResult = _engineer_step(park, r, plan, sub, not undo)
		if not res.ok:
			res.data["index"] = i
			return res
		cost += res.cost
		# A cut, or a plain build, that a plain build comes next after leaves
		# the rest of its refresh to that build (_build_follows).
		var light: bool = (kind == "track_cut" or (kind == "track_build" and not sub.has("loose") and not sub.has("restore"))) and _build_follows(steps, i, plan)
		refund += res.refund + _plan_step(r, plan, sub, res, light)
		if kind == "track_cut" or kind == "track_build" or kind == "track_remove_last":
			shaped = true
			pieces_touched = {}
	# A change of shape must leave the circuit closed.
	if shaped and not plan.is_circuit_complete():
		return CommandResult.failure("bad_value", {"field": "steps"})
	if not undo and not park.finance.can_pay(cost - refund):
		return CommandResult.failure("no_cash", {"cost": cost - refund, "cash": park.finance.cash}, cost - refund)
	return CommandResult.success(cost, refund, {"cost": cost - refund, "fee": fee})


## One step of a park engineer's change, checked on t: the planning copy in
## the check, the ride's own track in the apply. whole leaves the cash to
## the sum of the whole change (_check_build).
func _engineer_step(park: Park, r: Ride, t: TrackRide, sub: Dictionary, whole: bool) -> CommandResult:
	match str(sub["type"]):
		"track_modify":
			return _check_modify(park, sub, t, whole)
		"track_speed":
			return _check_speed(park, sub)
		"track_trains":
			return _check_trains(park, sub, t, whole)
		"track_cut":
			return _check_cut(r, t, sub)
		"track_build":
			return _check_build(park, r, t, sub, whole)
		"track_remove_last":
			return _check_remove(park, r, t, sub)
	return CommandResult.failure("bad_value")


## True when step i of an engineer's change (or item i of a batch,
## _light_next) is followed by a plain build at
## the front end (not loose, not put back) of a piece that is no platform and
## no trapdoor, on a track that is no line and no shuttle. That build's check
## reads only whether the ends meet and the highest and lowest rail
## (TrackRide.refresh_ends) of the planning copy, and its own step refreshes
## the copy fully after it, or leaves that in turn to a build after it. So
## a cut, or a build that does not close the circuit, before it leaves the
## rest of its refresh to it: a swap of many curves is checked in about half
## the time.
static func _build_follows(steps: Array, i: int, plan: TrackRide) -> bool:
	if plan.line or plan.shuttle() or i + 1 >= steps.size() or not (steps[i + 1] is Dictionary):
		return false
	var next: Dictionary = steps[i + 1]
	if CommandInput.get_string(next, "type", "") != "track_build" or next.has("loose") or next.has("restore"):
		return false
	if not (next.get("front", true) is bool) or not bool(next.get("front", true)):
		return false
	var p: TrackPiece = TrackCatalog.piece(CommandInput.get_string(next, "piece", ""))
	return p != null and p.family != "platform" and p.family != "tilt"


## Does a checked step (res) to the planning copy of an engineer's change, as
## its apply does to the ride's track, so the steps after it are checked on
## the track as it will be then. Returns what the trains it cuts are paid
## back (_pay_cut), so the check's sum is what the change really pays.
## light: a cut, or a build that does not close the circuit, that a build
## at the front end comes next after (_build_follows): it leaves the rest of
## its refresh to that build.
static func _plan_step(r: Ride, plan: TrackRide, sub: Dictionary, res: CommandResult, light: bool = false) -> int:
	var before: int = plan.train_count
	match str(sub["type"]):
		"track_modify":
			_plan_put_back(plan, sub)
			before = plan.train_count
			_plan_modify(plan, sub, r.def)
		"track_trains":
			plan.train_count = int(sub["trains"])
			plan.cars = int(sub["cars"])
			plan.refresh()
			return 0
		"track_cut":
			if light:
				plan.cut(int(sub["from"]), int(sub["to"]), false)
				plan.refresh_ends()
			else:
				plan.cut(int(sub["from"]), int(sub["to"]))
			return 0
		"track_build":
			var loose: bool = CommandInput.get_bool(sub, "loose")
			var p: TrackPiece = TrackCatalog.piece(str(sub["piece"]))
			var seg: TrackSegment = plan.make_loose(p) if loose else plan.make_segment(p, sub.get("front", true))
			var modifier: String = CommandInput.get_string(sub, "modifier", "")
			seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | modifier_flag(modifier)
			if modifier == "brake" or modifier == "block":
				seg.brake_speed = CommandInput.get_int(sub, "brake_speed", 0, MAX_BRAKE, 0)
			seg.cost = int(res.data["restore_cost"]) if sub.has("restore") else res.cost
			# An effect put back (an undo) counts toward the most a ride
			# may have.
			if sub.has("restore") and sub.has("restore_fx"):
				seg.fx = int(sub["restore_fx"])
			if loose:
				plan.add_loose(seg)
				_plan_join(plan)
			elif plan.line or plan.shuttle():
				plan.add_segment(seg, sub.get("front", true))
				_plan_join(plan)
			else:
				# The join as _plan_join makes it, with one refresh after it
				# and none before: a refresh is worked out from the pieces
				# alone, so the copy ends the same.
				plan.add_segment(seg, sub.get("front", true), false)
				if plan.loose_count > 0 and plan.ends_meet():
					plan.front_count += plan.loose_count
					plan.back_count -= plan.loose_count
					plan.loose_count = 0
				# Not closed yet, with a plain build next: that build refreshes.
				if light and not plan.ends_meet():
					plan.refresh_ends()
				else:
					plan.refresh()
		"track_remove_last":
			_plan_put_back(plan, sub)
			plan.remove_last(sub.get("front", true), CommandInput.get_int(sub, "gap", 1, TrackRide.MAX_PIECES, 0))
			return 0
		_:
			return 0
	# Closing the circuit, or taking a block brake off, cuts the trains to
	# what fits (TrackRide.refresh, which a planning copy leaves out).
	if not plan.is_circuit_complete():
		return 0
	plan.train_count = clampi(plan.train_count, 1, plan.max_trains())
	if plan.train_count >= before:
		return 0
	return refund_of(r, vehicle_cost(r.def, plan.cars, before) - vehicle_cost(r.def, plan.cars, plan.train_count), false)


## The trains an undo step puts back (_put_back_cut), on the planning copy.
static func _plan_put_back(plan: TrackRide, sub: Dictionary) -> void:
	if sub.has("trains") and plan.is_circuit_complete():
		plan.train_count = int(sub["trains"])


## A modifier step on the planning copy of an engineer's change, so the
## steps after it see it, with what the piece has cost after it (a cut
## after it pays back by that). The segment is copied: the copy shares them.
static func _plan_modify(plan: TrackRide, sub: Dictionary, ride_def: RideDef) -> void:
	var index: int = int(sub["segment"])
	var seg: TrackSegment = plan.segments[index].copy()
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	var modifier: String = CommandInput.get_string(sub, "modifier", "")
	var change: int = int(sub["cost_change"]) if sub.has("cash") else piece_cost(ride_def, p, modifier) - piece_cost(ride_def, p, modifier_of(seg))
	seg.cost = maxi(0, seg.cost + change)
	seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | modifier_flag(modifier)
	seg.brake_speed = CommandInput.get_int(sub, "brake_speed", 0, MAX_BRAKE, 0) if modifier == "brake" or modifier == "block" else 0
	plan.segments[index] = seg
	plan.refresh()


## A planning copy keeps the loose stretch of a gap it joined apart; the
## real track makes it part of the front (TrackRide.refresh). The same here,
## so the steps after the join count pieces as the track will.
static func _plan_join(plan: TrackRide) -> void:
	if plan.is_circuit_complete() and plan.loose_count > 0:
		plan.front_count += plan.loose_count
		plan.back_count -= plan.loose_count
		plan.loose_count = 0
		plan.refresh()


func _apply_engineer(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _tracked(park, command)
	var steps: Array = CommandInput.get_array(command, "steps", MAX_BATCH)
	var checked: bool = WorldArea.sum_checked(command)
	var whole: bool = not CommandInput.get_bool(command, "undo")
	var fee: int = int(command["fee"])
	var cost: int = maxi(fee, 0)
	var refund: int = maxi(-fee, 0)
	var undo_list: Array = []
	for i: int in steps.size():
		var sub: Dictionary = _item(steps[i], checked)
		# Checked again on the track as the steps before left it. A change
		# was paid for as a whole (_check_engineer), so a charge before a
		# refund never stops it here.
		var res: CommandResult = _engineer_step(park, r, r.track, sub, whole)
		if not res.ok:
			# Not after the check, but should it happen, put back what was
			# done, newest first, and fail as a whole. Putting back is never
			# a purchase.
			for inv: Variant in undo_list:
				apply(park, _item(inv, true))
			res.data["index"] = i
			return res
		match str(sub["type"]):
			"track_modify":
				res = _apply_modify(park, sub, res)
			"track_speed":
				res = _apply_speed(park, sub, res)
			"track_trains":
				res = _apply_trains(park, sub, res)
			"track_cut":
				res = _apply_cut(park, r, sub, res)
			"track_build":
				res = _apply_build(park, r, sub, res)
			"track_remove_last":
				res = _apply_remove(park, r, sub, res)
		# What the step really paid and paid back, the trains it cut too.
		cost += res.cost
		refund += res.refund
		# Each step's undo, in its own order (a cut's builds come as
		# batches: their items, one by one), goes before the undos of the
		# steps before it.
		var block: Array = []
		for inv: Dictionary in res.inverse:
			if str(inv.get("type", "")) == "track_batch":
				block.append_array(inv["commands"])
			else:
				block.append(inv)
		block.append_array(undo_list)
		undo_list = block
	if fee != 0:
		park.finance.add(park, "L20", -fee, r.id)
	result.cost = cost
	result.refund = refund
	result.data["cost"] = cost - refund
	var back: Dictionary = {"type": "track_engineer", "ride": r.id, "undo": true, "fee": -fee, "steps": undo_list}
	result.inverse = [back]
	return result


# track_modify ------------------------------------------------------------------

## on: the track to check it on, when not the ride's own (the planning
## copy of a park engineer's change). whole as for _check_build.
func _check_modify(park: Park, command: Dictionary, on: TrackRide = null, whole: bool = false) -> CommandResult:
	var r: Ride = _tracked(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var why_not: CommandResult = _editable(r)
	if why_not != null:
		return why_not
	var t: TrackRide = on if on != null else r.track
	if not CommandInput.has_int(command, "segment", 1, t.segments.size() - 1):
		return CommandResult.failure("bad_value")
	var index: int = int(command["segment"])
	var seg: TrackSegment = t.segments[index]
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	var modifier: String = CommandInput.get_string(command, "modifier", "")
	var brake: int = CommandInput.get_int(command, "brake_speed", 0, MAX_BRAKE, -1)
	if p == null or MODIFIERS.find(modifier) < 0 or brake < 0:
		return CommandResult.failure("bad_value")
	if not modifier.is_empty():
		var refusal: CommandResult = _family_refusal(park, r.def, TrackBuilder.modifier_family(modifier))
		if refusal != null:
			return refusal
		# Train direction: a reversed piece runs from its far end.
		if not TrackBuilder.modifier_fits(r.def, p, not seg.reversed, modifier):
			return CommandResult.failure("bad_value")
		if modifier == "photo" and _photo_index(t, index) >= 0:
			return CommandResult.failure("one_photo")
	var old_mod: String = modifier_of(seg)
	var data: Dictionary = {"name": p.name, "segment": index}
	var diff: int = piece_cost(r.def, p, modifier) - piece_cost(r.def, p, old_mod)
	# The undo of a change that cut trains puts them back (_pay_cut), and only
	# as many as fit once the change is made, so none is paid for and lost.
	var charge: int = _cut_charge(r, t, command)
	if charge < 0:
		return CommandResult.failure("bad_value")
	var new_flags: int = (seg.flags & TrackSegment.FLAG_STATION) | modifier_flag(modifier)
	if command.has("trains") and t.is_circuit_complete() and int(command["trains"]) > t.max_trains_if(index, new_flags):
		return CommandResult.failure("bad_value")
	if command.has("cash"):
		return _with_charge(park, command, _check_undo_cash(park, r, command, diff, data), charge)
	if diff > 0:
		data["cost"] = diff
		if not whole and not park.finance.can_pay(diff):
			data["cash"] = park.finance.cash
			return CommandResult.failure("no_cash", data, diff)
		return _with_charge(park, command, CommandResult.success(diff, 0, data), charge, whole)
	var refund: int = refund_of(r, -diff, false)
	data["refund"] = refund
	return _with_charge(park, command, CommandResult.success(0, refund, data), charge, whole)


func _apply_modify(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _tracked(park, command)
	var t: TrackRide = r.track
	var index: int = int(command["segment"])
	var seg: TrackSegment = t.segments[index]
	var old_mod: String = modifier_of(seg)
	var old_brake: int = seg.brake_speed
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	var modifier: String = CommandInput.get_string(command, "modifier", "")
	var train_charge: int = _cut_charge(r, t, command)
	var cash: int = 0
	var cost_change: int = 0
	var ledger: String = "L20"
	if command.has("cash"):
		cash = int(command["cash"])
		cost_change = int(command["cost_change"])
		ledger = "L20" if str(command.get("ledger", "L20")) == "L20" else "L16"
	else:
		var diff: int = piece_cost(r.def, p, modifier) - piece_cost(r.def, p, old_mod)
		cost_change = diff
		if diff > 0:
			cash = -diff
		else:
			cash = result.refund
			ledger = "L16"
	if cash != 0:
		park.finance.add(park, ledger, cash, r.id)
	seg.cost = maxi(0, seg.cost + cost_change)
	r.paid = maxi(0, r.paid + cost_change)
	# The trains a change cut, put back by its undo (_pay_cut).
	_put_back_cut(park, r, command, train_charge)
	seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | modifier_flag(modifier)
	seg.brake_speed = CommandInput.get_int(command, "brake_speed", 0, MAX_BRAKE, 0) if modifier == "brake" or modifier == "block" else 0
	var old_trains: int = t.train_count
	t.refresh()
	var back: Dictionary = track_modify(r.id, index, old_mod, old_brake)
	back["cash"] = -cash
	back["cost_change"] = -cost_change
	back["ledger"] = ledger
	# A block brake taken off leaves room for fewer trains (refresh): the
	# others are paid back.
	var train_back: int = _pay_cut(park, r, old_trains, back)
	if train_back > 0:
		result.refund += train_back
		result.data["train_refund"] = train_back
	result.inverse = [back]
	return result


## The check of an undo of track_modify or track_trains, which carries its
## money: "cash" paid out (less than 0 for a charge) and "cost_change" to
## what the ride has cost. diff is what the change costs by today's prices,
## and cost_change must be that. Going to the cheaper choice pays back at
## most the whole difference. Going to the dearer one charges no more than
## the whole difference and no less than going back would refund now, so
## changing back and forth never gains anything.
func _check_undo_cash(park: Park, r: Ride, command: Dictionary, diff: int, data: Dictionary) -> CommandResult:
	if not CommandInput.has_int(command, "cash", -MAX_CENTS, MAX_CENTS) or not CommandInput.has_int(command, "cost_change", diff, diff):
		return CommandResult.failure("bad_value")
	var cash: int = int(command["cash"])
	if (diff <= 0 and (cash < 0 or cash > -diff)) or (diff > 0 and (cash < -diff or cash > -refund_of(r, diff, false))):
		return CommandResult.failure("bad_value", {"field": "cash"})
	# Only undos carry their money, so only "sum_checked" says more here.
	if cash < 0 and not WorldArea.sum_checked(command) and not park.finance.can_pay(-cash):
		data["cash"] = park.finance.cash
		return CommandResult.failure("no_cash", data, -cash)
	return CommandResult.success(maxi(0, -cash), maxi(0, cash), data)


# track_trains ------------------------------------------------------------------

## on and whole as for _check_modify.
func _check_trains(park: Park, command: Dictionary, on: TrackRide = null, whole: bool = false) -> CommandResult:
	var r: Ride = _tracked(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var why_not: CommandResult = _editable(r)
	if why_not != null:
		return why_not
	var t: TrackRide = on if on != null else r.track
	var tr: Dictionary = r.def.track
	var cars_min: int = maxi(1, int(_f(tr, "cars_min", 1.0)))
	var cars_max: int = maxi(cars_min, int(_f(tr, "cars_max", 8.0)))
	if not CommandInput.has_int(command, "cars", cars_min, cars_max):
		return CommandResult.failure("bad_value", {"max": t.max_trains()})
	# The room counted with the new car count: longer trains need more room,
	# so the player never pays for a train that would not fit (refresh).
	var most: int = t.max_trains_with(int(command["cars"]))
	# An undo brings back the count the ride had. On an open track that may
	# be more than the room: a new ride starts with its type's count, and
	# only closing the circuit cuts it to what fits (paid back, _pay_cut).
	if command.has("cash") and not t.is_circuit_complete():
		most = t.type_trains_max()
	if not CommandInput.has_int(command, "trains", 1, most):
		# More than the blocks make room for, where the type would take them:
		# another block brake makes room for one more, or another lift, whose
		# top is a block too (DESIGN 10.6). Block brakes still to be researched
		# have their own reason, which says when another lift would do.
		if t.is_circuit_complete() and not t.shuttle() and t.spacing <= 0.0 and CommandInput.has_int(command, "trains", most + 1, t.type_trains_max()):
			# There are blocks enough, but some are closer together than a
			# train is long, so they make no room for one (clear_holds).
			if int(command["trains"]) <= t.block_trains_with(int(command["cars"])):
				return CommandResult.failure("blocks_too_close", {"max": most})
			var blocks: String = TrackBuilder.family_state(park, r.def, "block_brakes")
			var lift: bool = TrackBuilder.family_state(park, r.def, "chain_lift") == "ok"
			if blocks == "ok":
				return CommandResult.failure("trains_need_block", {"max": most})
			if blocks == "research":
				return CommandResult.failure("trains_need_block_research", {"max": most, "lift": lift})
			if lift:
				return CommandResult.failure("trains_need_lift", {"max": most})
		return CommandResult.failure("bad_value", {"max": most})
	var data: Dictionary = {}
	var diff: int = vehicle_cost(r.def, int(command["cars"]), int(command["trains"])) - vehicle_cost(r.def, t.cars, t.train_count)
	if command.has("cash"):
		return _check_undo_cash(park, r, command, diff, data)
	if diff > 0:
		data["cost"] = diff
		if not whole and not park.finance.can_pay(diff):
			data["cash"] = park.finance.cash
			return CommandResult.failure("no_cash", data, diff)
		return CommandResult.success(diff, 0, data)
	var refund: int = refund_of(r, -diff, false)
	data["refund"] = refund
	return CommandResult.success(0, refund, data)


func _apply_trains(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _tracked(park, command)
	var t: TrackRide = r.track
	var old_trains: int = t.train_count
	var old_cars: int = t.cars
	var cash: int = 0
	var paid_change: int = 0
	var ledger: String = "L20"
	if command.has("cash"):
		cash = int(command["cash"])
		paid_change = int(command["cost_change"])
		ledger = "L20" if str(command.get("ledger", "L20")) == "L20" else "L16"
	else:
		var diff: int = vehicle_cost(r.def, int(command["cars"]), int(command["trains"])) - vehicle_cost(r.def, old_cars, old_trains)
		paid_change = diff
		if diff > 0:
			cash = -diff
		else:
			cash = result.refund
			ledger = "L16"
	if cash != 0:
		park.finance.add(park, ledger, cash, r.id)
	r.paid = maxi(0, r.paid + paid_change)
	t.train_count = int(command["trains"])
	t.cars = int(command["cars"])
	t.refresh()
	var back: Dictionary = track_trains(r.id, old_trains, old_cars)
	back["cash"] = -cash
	back["cost_change"] = -paid_change
	back["ledger"] = ledger
	result.inverse = [back]
	return result


# Speeds -------------------------------------------------------------------------

## The lowest and highest speed a player may set, in tenths of a meter per
## second, from the type's data: lift_min and lift_max when it has a chain
## lift, launch_min and launch_max when it has a launch, drive_min and
## drive_max when its vehicles are powered or carried by a current. (0, 0)
## when the type has no such speed.
static func speed_limits(ride_def: RideDef, which: String) -> Vector2i:
	if ride_def == null:
		return Vector2i.ZERO
	var tr: Dictionary = ride_def.track
	if which == "drive":
		if not ["powered", "current"].has(str(tr.get("drive", ""))):
			return Vector2i.ZERO
	else:
		var families: Variant = tr.get("families", [])
		var family: String = {"lift": "chain_lift", "launch": "launch"}.get(which, "")
		if family.is_empty() or not (families is Array and (families as Array).has(family)):
			return Vector2i.ZERO
	var fallback: float = 4.5 if which == "lift" else 0.0
	var lo: int = roundi(_f(tr, which + "_min", fallback) * 10.0)
	var hi: int = roundi(_f(tr, which + "_max", fallback) * 10.0)
	if lo <= 0 or hi < lo:
		return Vector2i.ZERO
	return Vector2i(lo, hi)


## The speed set now, in tenths of a meter per second.
static func speed_of(t: TrackRide, which: String) -> int:
	match which:
		"lift":
			return roundi(t.lift_speed * 10.0)
		"drive":
			return roundi(t.drive_speed * 10.0)
	return roundi(t.launch_speed * 10.0)


func _check_speed(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _tracked(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var why_not: CommandResult = _editable(r)
	if why_not != null:
		return why_not
	var limits: Vector2i = speed_limits(r.def, str(command.get("which", "")))
	if limits.y <= 0:
		return CommandResult.failure("bad_value")
	if not CommandInput.has_int(command, "speed", limits.x, limits.y):
		return CommandResult.failure("bad_value", {"min": limits.x, "max": limits.y})
	return CommandResult.success(0, 0, {})


func _apply_speed(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _tracked(park, command)
	var which: String = str(command["which"])
	var old: int = speed_of(r.track, which)
	var v: float = float(int(command["speed"])) / 10.0
	match which:
		"lift":
			r.track.lift_speed = v
		"drive":
			r.track.drive_speed = v
		_:
			r.track.launch_speed = v
	# A new version: the ride needs a new test.
	r.track.refresh()
	result.inverse = [track_speed(r.id, which, old)]
	return result
