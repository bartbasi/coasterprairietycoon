# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackTrain
extends RefCounted
## One train on its circuit (TrackRide): where its front is, how fast it goes
## and what it is doing. Distances are meters from the station's back edge,
## along the track in train order.

enum Phase { STATION, DEPART, RUN, ARRIVE }

## Meters from the station's back edge to the front of the first car.
var front: float = 0.0
## m/s along the track, negative when rolling back.
var speed: float = 0.0
var phase: Phase = Phase.STATION
## Seconds spent nearly still away from the station, a lift or a brake.
var stall: float = 0.0
## Seconds since it was dispatched.
var lap_time: float = 0.0
## Dispatched and not yet back.
var dispatched: bool = false
## Laps finished since the trains were last reset.
var laps: int = 0
## Stopped where it stands after a fault.
var frozen: bool = false
## Pulled back to the station after a fault, ignoring gravity.
var towed: bool = false
## Where the front was at the start of this tick, for drawing between ticks.
## Not saved: a loaded park draws from the saved place.
var prev_front: float = 0.0
## True on the tick it came back and stopped. Cleared when the next tick starts.
var returned: bool = false
## The last substep's change of speed, m/s^2, for rider_g(). The physics
## never reads it, so it is not saved.
var accel: float = 0.0
## Where TrackRide's step looks first for the segments under the front, the
## rear and the middle (the lap's sample, TrackRide._measure): where they
## were a substep ago. Only a hint, any value gives the same step, so not
## saved.
var front_seg: int = 0
var rear_seg: int = 0
var mid_seg: int = 0
## The station it stands at or last left: 0 for the first piece, then each
## run of platform pieces along the track (a transport ride, DESIGN 9.5).
var stop: int = 0
## True on the tick it stopped at a platform. Cleared when the next tick starts.
var stopped: bool = false
## A race kart (DESIGN 9.5): waiting on the grid for the start; laps still to
## run in this race; the place it finished in, 0 while racing or never.
var grid: bool = false
var laps_left: int = 0
var place: int = 0
## A shuttle run (TrackRide.shuttle): 0 in the station, then the pass it is
## on: odd going forward, even going back. Pass 1 leaves the station, pass 2
## comes back through it, pass 3 and later head home to the station.
var pass_no: int = 0


## Floats are saved exactly (TrackCodec). The platform fields are only
## written when set, so other rides save as they always did.
func to_dict() -> Dictionary:
	var d: Dictionary = {
		"front": TrackCodec.text(front), "speed": TrackCodec.text(speed), "phase": int(phase),
		"stall": TrackCodec.text(stall), "lap_time": TrackCodec.text(lap_time),
		"dispatched": dispatched, "laps": laps, "frozen": frozen, "towed": towed, "returned": returned,
	}
	if stop != 0:
		d["stop"] = stop
	if stopped:
		d["stopped"] = true
	if grid:
		d["grid"] = true
	if laps_left != 0:
		d["laps_left"] = laps_left
	if place != 0:
		d["place"] = place
	if pass_no != 0:
		d["pass"] = pass_no
	return d


## False when a field is missing or out of range.
func from_dict(d: Dictionary, total: float) -> bool:
	var ff: float = TrackCodec.read(d.get("front"), 0.0, maxf(total, 0.0))
	var vv: float = TrackCodec.read(d.get("speed"), -500.0, 500.0)
	var ss: float = TrackCodec.read(d.get("stall"), 0.0, 1.0e6)
	var tt: float = TrackCodec.read(d.get("lap_time"), 0.0, 1.0e7)
	if is_nan(ff) or is_nan(vv) or is_nan(ss) or is_nan(tt):
		return false
	if not CommandInput.has_int(d, "phase", 0, Phase.ARRIVE) or not CommandInput.has_int(d, "laps", 0, 1000000000):
		return false
	front = ff
	speed = vv
	phase = int(d["phase"]) as Phase
	stall = ss
	lap_time = tt
	laps = int(d["laps"])
	dispatched = CommandInput.get_bool(d, "dispatched")
	frozen = CommandInput.get_bool(d, "frozen")
	towed = CommandInput.get_bool(d, "towed")
	returned = CommandInput.get_bool(d, "returned")
	stop = CommandInput.get_int(d, "stop", 0, 3, 0)
	stopped = CommandInput.get_bool(d, "stopped")
	grid = CommandInput.get_bool(d, "grid")
	laps_left = CommandInput.get_int(d, "laps_left", 0, 8, 0)
	place = CommandInput.get_int(d, "place", 0, 64, 0)
	pass_no = CommandInput.get_int(d, "pass", 0, 1000000, 0)
	prev_front = front
	accel = 0.0
	return true
