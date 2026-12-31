# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackQueries
extends RefCounted
## The track tool's questions to TrackBuilder, as instance calls. The game
## uses this as it is; tests swap in a stand-in so the tool can be tested
## before and apart from the piece catalog. Every call is pure.

const TrackBuilderScript: GDScript = preload("res://src/sim/track/track_builder.gd")

## 1 when TrackBuilder has estimate(), 0 when not, -1 before the first look.
static var _estimate_known: int = -1

## Samples per meter of track when heading() replays the guesses into a lap
## record, with a floor and a ceiling per piece.
const HEAD_SAMPLES_PER_M: float = 1.0
const HEAD_SAMPLES_MIN: int = 3
const HEAD_SAMPLES_MAX: int = 12

## heading()'s share of one call, in microseconds: a long track judged for
## the first time (the builder opened on a built ride, a route of many
## pieces) is spread over frames, a few guesses at a time.
const HEAD_BUDGET_US: int = 4000

## heading()'s memo: the ride, its segments (instance ids) and one guess per
## segment, so a built piece costs one guess walk and an undo none.
var _head_ride: int = 0
var _head_ids: PackedInt64Array = PackedInt64Array()
var _head_rows: Array[Dictionary] = []
var _head_out: Dictionary = {}
var _head_pending: bool = false
var _head_train: PackedInt64Array = PackedInt64Array()


func next_piece(park: Park, ride_id: int, at_front: bool, wanted: Dictionary) -> Dictionary:
	return TrackBuilder.next_piece(park, ride_id, at_front, wanted)


func preview(park: Park, command: Dictionary) -> Array[TrackSegment]:
	return TrackBuilder.preview(park, command)


func options(park: Park, ride_id: int, at_front: bool) -> Dictionary:
	return TrackBuilder.options(park, ride_id, at_front)


func close_circuit(park: Park, ride_id: int) -> Dictionary:
	var cmd: Dictionary = TrackBuilder.close_circuit(park, ride_id)
	if cmd.is_empty() and stalls_before_end(park, ride_id):
		cmd = TrackBuilder.route_command(park, ride_id, plain_route(park, ride_id))
	return cmd


## True when the closing search gives up at once because the train stops on
## the built track before its open end (TrackCloser.walled "stall"). Close
## circuit must still close then, as it did before that check: the way home
## is built unjudged, the test fails where the train stops, and the failed
## test offers its repair (a lift over the top). Pure.
static func stalls_before_end(park: Park, ride_id: int) -> bool:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or r.track.line or r.track.is_circuit_complete() or r.track.segments.size() < 1:
		return false
	return TrackCloser.walled(park, r) == "stall"


## The shortest way home as found, not judged (TrackCloser gentle_first
## false). Pure.
static func plain_route(park: Park, ride_id: int) -> PackedStringArray:
	return TrackCloser.new(park, ride_id, false).run_all()


## How far apart the open ends may be for a way back to be worth looking for,
## in meters: along the ground, and in height. Along the ground 60 tiles:
## from that far Close circuit still finds a way home in about half a second
## of steps at most on the dev PC (tests/track/close_far_bench.gd: 40 to 60
## ms from a flat run, 0.4 to 0.5 s from a high or a fast end); from 80
## tiles it took up to 1.4 s, so that stays out.
const CLOSE_REACH: float = 240.0
## The closing search may use 20 pieces and gentle slopes. Say two are curves
## for the way back: then 2 m into the slope, 14 gentle pieces of 2 m and 2 m
## out of it come down 32 m. (Review L5: at 14 m a route that existed was
## never offered.)
const CLOSE_RISE: float = 32.0


## True when the open ends are near enough to offer Close circuit. Cheap, so
## the window can ask on every refresh. The search itself can take a second
## on a phone, so it runs only when the player asks for it.
func may_close(park: Park, ride_id: int) -> bool:
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null or ride.track == null or ride.track.segments.size() < 3 or ride.track.is_circuit_complete():
		return false
	# A shuttle never closes: it is finished (TrackTool.finish_shuttle).
	if ride.track.shuttle():
		return false
	var front: Variant = build_point(park, ride_id, true).get("pos")
	var back: Variant = build_point(park, ride_id, false).get("pos")
	if not (front is Vector3 and back is Vector3):
		return false
	var gap: Vector3 = front - back
	return absf(gap.y) <= CLOSE_RISE and Vector2(gap.x, gap.z).length() <= CLOSE_REACH


## Pieces past the station before Finish it for me shows.
const FINISH_MIN: int = 3


## True when "Finish it for me" is offered: a coaster track that is open, with
## a few pieces past the station. Too high or too far is no reason to hide it:
## the finisher deals with that (TrackFinisher). A shuttle never finishes this
## way and a line keeps Close (may_close). Cheap. Pure.
func may_finish(park: Park, ride_id: int) -> bool:
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null or ride.track == null or ride.track.is_circuit_complete():
		return false
	if ride.track.shuttle() or ride.track.line:
		return false
	return ride.track.segments.size() - 1 >= FINISH_MIN


func build_point(park: Park, ride_id: int, at_front: bool) -> Dictionary:
	return TrackBuilder.build_point(park, ride_id, at_front)


## How the next piece would ride: {"speed": m/s at its start, "g_lat",
## "g_vert", "stalls": bool}. {} when the builder can't say yet. Pure.
func estimate(park: Park, command: Dictionary) -> Dictionary:
	if not _has_estimate():
		return {}
	var out: Variant = TrackBuilderScript.call(&"estimate", park, command)
	return out if out is Dictionary else {}



## How a whole batch of pieces from the front would ride (the way home the
## builder found, say): the worst of what a rider feels on any of them,
## {"g_lat", "g_vert", "stalls", "at": index of the worst piece}, or {}.
## Tries the pieces on a planning copy, so the real track never changes.
func route_estimate(park: Park, command: Dictionary) -> Dictionary:
	if str(command.get("type", "")) != "track_batch":
		return {}
	var r: Ride = park.rides.ride(CommandInput.get_int(command, "ride", 0, 2147483647, 0))
	if r == null or r.track == null or r.track.is_circuit_complete():
		return {}
	var plan: TrackRide = r.track.plan_copy()
	var out: Dictionary = {"g_lat": 0.0, "g_vert": 1.0, "stalls": false, "at": -1}
	var worst: float = -1.0
	var i: int = 0
	for item: Variant in CommandInput.get_array(command, "commands", TrackArea.MAX_BATCH):
		if not (item is Dictionary) or str((item as Dictionary).get("type", "")) != "track_build" or not CommandInput.get_bool(item as Dictionary, "front", true):
			return {}
		var sub: Dictionary = item
		var p: TrackPiece = TrackCatalog.piece(str(sub.get("piece", "")))
		if p == null or plan.is_circuit_complete() or not plan.fits(p, true):
			return {}
		var modifier: String = str(sub.get("modifier", ""))
		var g: Dictionary = plan.guess(p, modifier == "lift")
		var g_lat: float = float(g.get("g_lat", 0.0))
		var g_vert: float = float(g.get("g_vert", 1.0))
		out["stalls"] = bool(out["stalls"]) or (bool(g.get("stalls", false)) and modifier != "brake")
		out["g_lat"] = maxf(float(out["g_lat"]), g_lat)
		out["g_vert"] = maxf(float(out["g_vert"]), g_vert)
		var over: float = maxf(g_lat / 1.4, g_vert / 4.5)
		if over > worst:
			worst = over
			out["at"] = i
		var seg: TrackSegment = plan.make_segment(p, true)
		seg.flags = TrackArea.modifier_flag(modifier)
		plan.add_segment(seg, true)
		i += 1
	return out


## Where a coaster is heading, from the track built so far: the ratings its
## test would give if the ride ended here (UX 4.10 "Heading for"), {} when
## there is too little to say. {"excitement", "intensity", "nausea" (in
## hundredths), "suits" (RideMath.suits_percent), "drop" (biggest drop in m),
## "g_lat", "g_vert", "g_vert_min", "top_speed"}.
## Each front piece is guessed once, on a planning copy of the pieces before
## it (TrackRide.guess), and kept until those pieces change; the guesses are
## then replayed into a TrackLap like the real test's, and rated with
## TrackRatings.compute. Pure: the real track never changes. A track built
## from its back end too is not judged.
## budget_us: how long this call may guess (0: no limit). Until every piece
## is guessed it returns {} and heading_pending() is true; the next call goes
## on where it stopped.
func heading(park: Park, ride_id: int, budget_us: int = HEAD_BUDGET_US) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or r.def == null:
		return {}
	var t: TrackRide = r.track
	if t.segments.size() < 2 or t.back_count > 0 or t.drive != "":
		return {}
	# What each guess reads: the piece, and its lift, brake or block and
	# brake speed (changed in place by track_modify), three numbers a piece.
	# The train settings change every guess.
	var ids: PackedInt64Array = PackedInt64Array()
	for seg: TrackSegment in t.segments:
		ids.append(seg.get_instance_id())
		ids.append(seg.flags)
		ids.append(seg.brake_speed)
	var train: PackedInt64Array = PackedInt64Array([t.train_count, t.cars, roundi(t.lift_speed * 10.0),
		roundi(t.launch_speed * 10.0), roundi(t.drive_speed * 10.0)])
	if ride_id == _head_ride and ids == _head_ids and train == _head_train:
		return _head_out
	var keep: int = 0
	if ride_id == _head_ride and train == _head_train:
		# Guessed again from the first piece that changed on.
		while 3 * keep + 2 < mini(ids.size(), _head_ids.size()) and ids[3 * keep] == _head_ids[3 * keep] \
				and ids[3 * keep + 1] == _head_ids[3 * keep + 1] and ids[3 * keep + 2] == _head_ids[3 * keep + 2]:
			keep += 1
	_head_rows.resize(maxi(keep, 1))
	_head_rows[0] = {}
	var started: int = Time.get_ticks_usec()
	for k: int in range(maxi(keep, 1), t.segments.size()):
		if budget_us > 0 and k > maxi(keep, 1) and Time.get_ticks_usec() - started > budget_us:
			break
		var seg: TrackSegment = t.segments[k]
		var p: TrackPiece = TrackCatalog.piece(seg.piece)
		if p == null:
			# A piece the catalog does not know: nothing to say.
			_head_ride = 0
			_head_ids = PackedInt64Array()
			_head_rows.clear()
			_head_pending = false
			_head_out = {}
			return {}
		var plan: TrackRide = t.plan_copy()
		plan.segments = t.segments.slice(0, k)
		plan.front_count = k - 1
		plan.back_count = 0
		plan.loose_count = 0
		plan.refresh()
		var g: Dictionary = plan.guess(p, seg.flags & TrackSegment.FLAG_LIFT != 0)
		var v_end: float = float(g.get("speed", 0.0))
		# guess() leaves the extra piece's own brakes out: a trim or block
		# brake leaves the train at its speed or slower.
		if seg.flags & TrackSegment.FLAG_BRAKE != 0:
			v_end = minf(v_end, float(seg.brake_speed if seg.brake_speed > 0 else TrackRide.DEFAULT_BRAKE) / 10.0)
		elif seg.flags & TrackSegment.FLAG_BLOCK != 0:
			v_end = minf(v_end, float(seg.brake_speed if seg.brake_speed > 0 else TrackRide.BLOCK_RELEASE) / 10.0)
		_head_rows.append({"v": v_end, "lat": float(g.get("g_lat", 0.0)),
			"gv": float(g.get("g_vert", 1.0)), "gv_min": float(g.get("g_vert_min", 1.0))})
	_head_ride = ride_id
	_head_train = train
	if _head_rows.size() < t.segments.size():
		# Not done: keep what is guessed, for the next call.
		_head_ids = ids.slice(0, 3 * _head_rows.size())
		_head_pending = true
		_head_out = {}
		return {}
	_head_pending = false
	_head_ids = ids
	_head_out = _rate_heading(t, r.def)
	return _head_out


## True while heading() has pieces left to guess for the last ride it saw.
func heading_pending() -> bool:
	return _head_pending


## Replays the kept guesses along the track into a lap record like the real
## test's, and rates it. The lap record finds the drops and the inversions
## from the rail; the forces are each piece's peaks from guess(). The real
## lap averages them over a quarter second, which is shorter than most
## pieces, so a peak stands for its piece (in tight loops it reads a little
## high). Cars that hang free swing out, as in the real lap.
func _rate_heading(t: TrackRide, def: RideDef) -> Dictionary:
	if _head_rows.size() < 2:
		return {}
	var lap: TrackLap = TrackLap.new()
	lap.begin(t.segments[0].height_at(0.0))
	var swings: bool = t.swings()
	var v: float = TrackRide.STATION_SPEED
	var time: float = 0.0
	var length: float = 0.0
	var top: float = 0.0
	var worst: Vector3 = Vector3(0.0, 1.0, 1.0)
	var air: float = 0.0
	for k: int in _head_rows.size():
		var seg: TrackSegment = t.segments[k]
		var row: Dictionary = _head_rows[k]
		var v_out: float = maxf(0.5, float(row.get("v", TrackRide.STATION_SPEED)))
		var gv_hi: float = float(row.get("gv", 1.0))
		var gv_lo: float = float(row.get("gv_min", 1.0))
		var gl: float = float(row.get("lat", 0.0))
		if swings:
			var phi: float = clampf(atan2(gl, maxf(gv_hi, 0.0)), -TrackRide.MAX_SWING, TrackRide.MAX_SWING)
			var seat: float = gv_hi * cos(phi) + gl * sin(phi)
			gl = absf(gl * cos(phi) - gv_hi * sin(phi) + sin(phi))
			gv_hi = maxf(gv_hi, seat)
		worst = Vector3(maxf(worst.x, gl), maxf(worst.y, gv_hi), minf(worst.z, gv_lo))
		if gv_lo < TrackLap.AIR_G and v_out > TrackLap.AIR_SPEED:
			# Light on a crest for about half the piece.
			air += 0.5 * seg.length / maxf(0.5, 0.5 * (v + v_out))
		var n: int = clampi(ceili(seg.length * HEAD_SAMPLES_PER_M), HEAD_SAMPLES_MIN, HEAD_SAMPLES_MAX)
		for j: int in n:
			var f: float = (float(j) + 0.5) / float(n)
			var speed: float = maxf(0.5, lerpf(v, v_out, f))
			var dt: float = seg.length / float(n) / speed
			lap.sample(dt, speed, 1.0, 0.0, seg.height_at(seg.length * f), seg.frame_at(seg.length * f).basis.y.y)
			time += dt
		length += seg.length
		top = maxf(top, v_out)
		v = v_out
	var m: RideMeasurements = lap.finish(length, time, 0.0)
	m.top_speed = top
	m.g_vertical_max = worst.y
	m.g_vertical_min = worst.z
	m.g_lateral = worst.x
	m.airtime = air
	var rated: Dictionary = TrackRatings.compute(m, def.track, 0.0)
	var i_rating: int = int(rated.get("intensity", -1))
	var n_rating: int = int(rated.get("nausea", -1))
	return {"excitement": int(rated.get("excitement", -1)), "intensity": i_rating, "nausea": n_rating,
		"suits": RideMath.suits_percent(i_rating, n_rating), "drop": m.biggest_drop,
		"g_lat": worst.x, "g_vert": worst.y, "g_vert_min": worst.z, "top_speed": top}


## TrackBuilder.estimate() is being added by the coaster-engineer. Until it is
## there, the tool shows no speed and gives no warning.
static func _has_estimate() -> bool:
	if _estimate_known < 0:
		_estimate_known = 0
		for m: Dictionary in TrackBuilderScript.get_script_method_list():
			if str(m.get("name", "")) == "estimate":
				_estimate_known = 1
				break
	return _estimate_known == 1


## What a rider feels on one piece at a steady speed: {"g_lat", "g_vert"},
## or {} for an unknown piece. Cheap: the piece keeps its numbers per m/s.
func forces(piece_id: String, speed: float) -> Dictionary:
	var p: TrackPiece = TrackCatalog.piece(piece_id)
	if p == null:
		return {}
	var f: Vector3 = p.forces(speed)
	return {"g_lat": f.x, "g_vert": f.y}


## The curve piece a target turns on once its slope and lean are reached, or ""
## when the type has none. The next piece itself may be a lean transition, so
## this is the one to judge a curve by.
func turn_piece(park: Park, ride_id: int, wanted: Dictionary) -> String:
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null or ride.def == null:
		return ""
	return TrackBuilder.choose(park, ride.def, int(wanted.get("slope", 0)), int(wanted.get("bank", 0)), wanted)
