# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackLap
extends RefCounted
## Records the first train's first lap of a test, at the middle of the train
## (RATINGS 2). g values are averaged over a moving 0.25 s window before any
## maximum or minimum is taken.

## Physics substeps in 0.25 s at 200 substeps per second.
const WINDOW: int = 50
## The middle sample of a window, counted from its oldest.
const MIDDLE: int = 25
## Airtime counts while the averaged vertical g is below this...
const AIR_G: float = 0.2
## ...and the train is faster than this, in m/s.
const AIR_SPEED: float = 3.0
## A drop is at least this many meters from a high point to the next low.
const DROP_MIN: float = 4.0
## A descent ends when the track rises again by more than this.
const DROP_END: float = 1.0
## Values a piece of front_state(), in this order: time, top_speed, g_v_max,
## g_v_min, g_lat, airtime, drops, biggest_drop, inversions, the high and
## the low of the descent the middle of the train is on, 1 while upright
## else 0, splash, and the vertical and sideways g of the window then (1
## and 0 while it was not yet full, and no time: 0, else 1).
const FRONT_STATE: int = 16
## How long the g of a walk is averaged over, in seconds: the time of a
## window of samples.
const WALK_WINDOW: float = 0.25

var active: bool = false
var done: bool = false
var time: float = 0.0
var top_speed: float = 0.0
var g_v_max: float = 1.0
var g_v_min: float = 1.0
var g_lat: float = 0.0
var airtime: float = 0.0
var drops: int = 0
var biggest_drop: float = 0.0
var inversions: int = 0
var splash: float = 0.0
var _gv: PackedFloat64Array = PackedFloat64Array()
var _gl: PackedFloat64Array = PackedFloat64Array()
var _at: int = 0
var _filled: int = 0
var _hi: float = 0.0
var _lo: float = 0.0
var _upright: bool = true

## Peaks by piece, for the piece that hurts (TrackArea.sore_spots), indexed
## like the track's segments. win_*: the averaged g of the windows whose
## middle sample was on the piece, the values the peaks above are the most
## of. now_*: the g of single samples on the piece, not averaged, which
## tell the piece that bends from its straight neighbour. lat is the most
## sideways either way, hi and lo the most and least vertical. A piece with
## no sample keeps lat 0, hi -1e9 and lo 1e9. Not saved.
var win_lat: PackedFloat64Array = PackedFloat64Array()
var win_hi: PackedFloat64Array = PackedFloat64Array()
var win_lo: PackedFloat64Array = PackedFloat64Array()
var now_lat: PackedFloat64Array = PackedFloat64Array()
var now_hi: PackedFloat64Array = PackedFloat64Array()
var now_lo: PackedFloat64Array = PackedFloat64Array()
## The speed of the middle of the train at its first sample on each piece,
## in m/s, or -1 where it never came. Not saved.
var in_speed: PackedFloat64Array = PackedFloat64Array()
## The speed of the front of the train as it came onto each piece, in m/s,
## or -1 where it never came: how fast a train meets a block brake
## (TrackRide.short_blocks). Not saved.
var front_in: PackedFloat64Array = PackedFloat64Array()
## True while the peaks by piece cover the whole lap so far: it began here
## with its pieces counted and every sample named its piece. False after a
## load, which keeps no peaks by piece.
var by_piece: bool = false
var _seg: PackedInt32Array = PackedInt32Array()
## The lap so far as the front of the train came onto each piece,
## FRONT_STATE values a piece, set with front_in. Not saved.
var _front: PackedFloat64Array = PackedFloat64Array()
## A walk's window (walk_sample): per step its time and its g times its time,
## oldest first from _w_at, and their sums from _w_at on.
var _w_dt: PackedFloat64Array = PackedFloat64Array()
var _w_gv: PackedFloat64Array = PackedFloat64Array()
var _w_gl: PackedFloat64Array = PackedFloat64Array()
var _w_at: int = 0
var _w_sdt: float = 0.0
var _w_sgv: float = 0.0
var _w_sgl: float = 0.0


## pieces: how many segments the track has, for the peaks by piece (0:
## none kept).
func begin(height: float, pieces: int = 0) -> void:
	active = true
	done = false
	time = 0.0
	top_speed = 0.0
	g_v_max = 1.0
	g_v_min = 1.0
	g_lat = 0.0
	airtime = 0.0
	drops = 0
	biggest_drop = 0.0
	inversions = 0
	splash = 0.0
	_gv = PackedFloat64Array()
	_gv.resize(WINDOW)
	_gv.fill(1.0)
	_gl = PackedFloat64Array()
	_gl.resize(WINDOW)
	_gl.fill(0.0)
	_at = 0
	_filled = 0
	_hi = height
	_lo = height
	_upright = true
	_seg = PackedInt32Array()
	_seg.resize(WINDOW)
	_seg.fill(-1)
	var n: int = maxi(pieces, 0)
	win_lat = PackedFloat64Array()
	win_lat.resize(n)
	win_lat.fill(0.0)
	now_lat = win_lat.duplicate()
	win_hi = PackedFloat64Array()
	win_hi.resize(n)
	win_hi.fill(-1.0e9)
	now_hi = win_hi.duplicate()
	win_lo = PackedFloat64Array()
	win_lo.resize(n)
	win_lo.fill(1.0e9)
	now_lo = win_lo.duplicate()
	in_speed = PackedFloat64Array()
	in_speed.resize(n)
	in_speed.fill(-1.0)
	front_in = in_speed.duplicate()
	_front = PackedFloat64Array()
	_front.resize(n * FRONT_STATE)
	by_piece = n > 0


## The front of the train came onto piece seg at speed (m/s). The first
## time counts.
func front_came(seg: int, speed: float) -> void:
	if active and seg >= 0 and seg < front_in.size() and front_in[seg] < 0.0:
		front_in[seg] = absf(speed)
		var at: int = seg * FRONT_STATE
		if at + FRONT_STATE <= _front.size():
			_front[at] = time
			_front[at + 1] = top_speed
			_front[at + 2] = g_v_max
			_front[at + 3] = g_v_min
			_front[at + 4] = g_lat
			_front[at + 5] = airtime
			_front[at + 6] = float(drops)
			_front[at + 7] = biggest_drop
			_front[at + 8] = float(inversions)
			_front[at + 9] = _hi
			_front[at + 10] = _lo
			_front[at + 11] = 1.0 if _upright else 0.0
			_front[at + 12] = splash
			if _filled == WINDOW:
				var sv: float = 0.0
				var sl: float = 0.0
				for i: int in WINDOW:
					sv += _gv[i]
					sl += _gl[i]
				_front[at + 13] = sv / WINDOW
				_front[at + 14] = sl / WINDOW
				_front[at + 15] = 1.0
			else:
				_front[at + 13] = 1.0
				_front[at + 14] = 0.0
				_front[at + 15] = 0.0


## The lap so far as the front of the train came onto piece seg, as
## FRONT_STATE says, for resume(); empty where it never came.
func front_state(seg: int) -> PackedFloat64Array:
	if seg < 0 or seg >= front_in.size() or front_in[seg] < 0.0 or (seg + 1) * FRONT_STATE > _front.size():
		return PackedFloat64Array()
	return _front.slice(seg * FRONT_STATE, (seg + 1) * FRONT_STATE)


## Goes on from a lap as front_state() held it, for a walk (walk_sample).
## No peaks by piece.
func resume(state: PackedFloat64Array) -> void:
	begin(0.0)
	_w_dt = PackedFloat64Array()
	_w_gv = PackedFloat64Array()
	_w_gl = PackedFloat64Array()
	_w_at = 0
	_w_sdt = 0.0
	_w_sgv = 0.0
	_w_sgl = 0.0
	if state.size() != FRONT_STATE:
		return
	time = state[0]
	top_speed = state[1]
	g_v_max = state[2]
	g_v_min = state[3]
	g_lat = state[4]
	airtime = state[5]
	drops = int(state[6])
	biggest_drop = state[7]
	inversions = int(state[8])
	_hi = state[9]
	_lo = state[10]
	_upright = state[11] > 0.5
	splash = state[12]
	# The window as it was: one step of its time, so the walk's first steps
	# are averaged with what came before them, as the test averages them.
	if state[15] > 0.5:
		_w_dt.append(WALK_WINDOW)
		_w_gv.append(state[13] * WALK_WINDOW)
		_w_gl.append(state[14] * WALK_WINDOW)
		_w_sdt = WALK_WINDOW
		_w_sgv = state[13] * WALK_WINDOW
		_w_sgl = state[14] * WALK_WINDOW


## One step of a walk (TrackRide.lap_rest) at the middle of the train, dt
## seconds long, in place of the samples it stands for. As sample(), with g
## averaged over the steps of the last WALK_WINDOW seconds, weighed by
## their time, and no peaks by piece.
func walk_sample(dt: float, speed: float, gv: float, gl: float, height: float, up_y: float) -> void:
	if not active or dt <= 0.0:
		return
	time += dt
	top_speed = maxf(top_speed, absf(speed))
	_w_dt.append(dt)
	_w_gv.append(gv * dt)
	_w_gl.append(gl * dt)
	_w_sdt += dt
	_w_sgv += gv * dt
	_w_sgl += gl * dt
	# The oldest steps leave the window, the last of them only in part.
	var excess: float = _w_sdt - WALK_WINDOW
	while excess > 0.0 and _w_at < _w_dt.size() - 1:
		var old: float = _w_dt[_w_at]
		if old <= excess:
			_w_sdt -= old
			_w_sgv -= _w_gv[_w_at]
			_w_sgl -= _w_gl[_w_at]
			_w_at += 1
			excess -= old
		else:
			var gone: float = excess / old
			_w_sdt -= excess
			_w_sgv -= _w_gv[_w_at] * gone
			_w_sgl -= _w_gl[_w_at] * gone
			_w_gv[_w_at] *= 1.0 - gone
			_w_gl[_w_at] *= 1.0 - gone
			_w_dt[_w_at] = old - excess
			excess = 0.0
	var av: float = _w_sgv / _w_sdt
	var al: float = absf(_w_sgl / _w_sdt)
	g_v_max = maxf(g_v_max, av)
	g_v_min = minf(g_v_min, av)
	g_lat = maxf(g_lat, al)
	if av < AIR_G and absf(speed) > AIR_SPEED:
		airtime += dt
	if height < _lo:
		_lo = height
	if height > _lo + DROP_END:
		_end_descent()
		_hi = height
		_lo = height
	elif height > _hi:
		_hi = height
		_lo = height
	if _upright and up_y < -0.1:
		_upright = false
		inversions += 1
	elif not _upright and up_y > 0.1:
		_upright = true


## One physics substep at the middle of the train. pool is true while the
## middle of the train is on a splash pool piece. seg: the segment under the
## middle of the train, for the peaks by piece (-1: not known).
func sample(dt: float, speed: float, gv: float, gl: float, height: float, up_y: float, pool: bool = false, seg: int = -1) -> void:
	if not active:
		return
	time += dt
	top_speed = maxf(top_speed, absf(speed))
	if pool:
		splash = maxf(splash, absf(speed))
	_gv[_at] = gv
	_gl[_at] = gl
	if by_piece:
		if seg >= 0 and seg < now_lat.size():
			_seg[_at] = seg
			if in_speed[seg] < 0.0:
				in_speed[seg] = absf(speed)
			now_lat[seg] = maxf(now_lat[seg], absf(gl))
			now_hi[seg] = maxf(now_hi[seg], gv)
			now_lo[seg] = minf(now_lo[seg], gv)
		else:
			by_piece = false
	_at = (_at + 1) % WINDOW
	_filled = mini(_filled + 1, WINDOW)
	if _filled == WINDOW:
		var sv: float = 0.0
		var sl: float = 0.0
		for i: int in WINDOW:
			sv += _gv[i]
			sl += _gl[i]
		var av: float = sv / WINDOW
		var al: float = absf(sl / WINDOW)
		g_v_max = maxf(g_v_max, av)
		g_v_min = minf(g_v_min, av)
		g_lat = maxf(g_lat, al)
		if by_piece:
			# _at is the oldest sample now.
			var mid: int = _seg[(_at + MIDDLE) % WINDOW]
			if mid >= 0:
				win_lat[mid] = maxf(win_lat[mid], al)
				win_hi[mid] = maxf(win_hi[mid], av)
				win_lo[mid] = minf(win_lo[mid], av)
		if av < AIR_G and absf(speed) > AIR_SPEED:
			airtime += dt
	if height < _lo:
		_lo = height
	if height > _lo + DROP_END:
		_end_descent()
		_hi = height
		_lo = height
	elif height > _hi:
		_hi = height
		_lo = height
	if _upright and up_y < -0.1:
		_upright = false
		inversions += 1
	elif not _upright and up_y > 0.1:
		_upright = true


## The highest the middle of the train has been on the climb it is on,
## counted from when it came more than DROP_END up from the last low point:
## on a climb a train rolled back from, how high it got.
func high() -> float:
	return _hi


func _end_descent() -> void:
	if _hi - _lo >= DROP_MIN:
		drops += 1
		biggest_drop = maxf(biggest_drop, _hi - _lo)


## Closes the lap and returns what it measured.
func finish(length: float, lap_time: float, max_height: float) -> RideMeasurements:
	_end_descent()
	_hi = _lo
	active = false
	done = true
	var m: RideMeasurements = RideMeasurements.new()
	m.top_speed = top_speed
	m.lap_time = maxf(1.0, lap_time)
	m.length = length
	m.average_speed = length / m.lap_time
	m.g_vertical_max = g_v_max
	m.g_vertical_min = g_v_min
	m.g_lateral = g_lat
	m.airtime = airtime
	m.drops = drops
	m.biggest_drop = biggest_drop
	m.inversions = inversions
	m.max_height = max_height
	m.splash_speed = splash
	return m


const _FLOATS: PackedStringArray = ["time", "top_speed", "g_v_max", "g_v_min", "g_lat", "airtime", "biggest_drop", "hi", "lo"]


## Floats are saved exactly (TrackCodec).
func to_dict() -> Dictionary:
	var values: Array[float] = [time, top_speed, g_v_max, g_v_min, g_lat, airtime, biggest_drop, _hi, _lo]
	var out: Dictionary = {
		"active": active, "done": done, "drops": drops, "inversions": inversions,
		"gv": TrackCodec.texts(_gv), "gl": TrackCodec.texts(_gl), "at": _at, "filled": _filled,
		"upright": _upright,
	}
	for i: int in _FLOATS.size():
		out[_FLOATS[i]] = TrackCodec.text(values[i])
	out["splash"] = TrackCodec.text(splash)
	return out


## False when a field is missing or out of range.
func from_dict(d: Dictionary) -> bool:
	var values: Array[float] = []
	for key: String in _FLOATS:
		var x: float = TrackCodec.read(d.get(key), -1.0e7, 1.0e7)
		if is_nan(x):
			return false
		values.append(x)
	for key: String in ["drops", "inversions"]:
		if not CommandInput.has_int(d, key, 0, 1000000):
			return false
	if not CommandInput.has_int(d, "at", 0, WINDOW - 1) or not CommandInput.has_int(d, "filled", 0, WINDOW):
		return false
	var gv: PackedFloat64Array = TrackCodec.read_list(d.get("gv"), WINDOW, -1.0e4, 1.0e4)
	var gl: PackedFloat64Array = TrackCodec.read_list(d.get("gl"), WINDOW, -1.0e4, 1.0e4)
	if gv.size() != WINDOW or gl.size() != WINDOW:
		return false
	_gv = gv
	_gl = gl
	active = CommandInput.get_bool(d, "active")
	done = CommandInput.get_bool(d, "done")
	time = values[0]
	top_speed = values[1]
	g_v_max = values[2]
	g_v_min = values[3]
	g_lat = values[4]
	airtime = values[5]
	biggest_drop = values[6]
	_hi = values[7]
	_lo = values[8]
	drops = int(d["drops"])
	inversions = int(d["inversions"])
	_at = int(d["at"])
	_filled = int(d["filled"])
	_upright = CommandInput.get_bool(d, "upright", true)
	# Saves from before the splash pool counted have no splash.
	var s: float = TrackCodec.read(d.get("splash"), 0.0, 1.0e4)
	splash = 0.0 if is_nan(s) else s
	return true
