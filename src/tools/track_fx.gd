# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackFx
extends RefCounted
## What the effects card shows for one built piece of coaster track (UX 4.22,
## FEATURES F20), and the one command each of its buttons sends. Pure reads:
## the card sends the command through ToolHost.run, so it has one undo.

## Button words by kind (TrackSegment.FX_*). Index 0 is "no effect".
const NAMES: PackedStringArray = ["None", "Water jets", "Fog", "Confetti", "Light tunnel", "Sound effect"]
## The sounds of a sound effect (TrackSegment.SOUND_*), in the button's cycle.
const SOUNDS: PackedStringArray = ["Horn", "Whoosh", "Roar", "Chimes"]


## The five buttons for the piece at index segment: each {"kind", "name",
## "cost" (cents, what setting it charges), "run" (cents a month), "on" (set
## on this piece now), "why" (words for a greyed button, "" when it can be
## set)}. Empty when the piece is not a built piece of a coaster. Pure.
static func options(park: Park, ride_id: int, segment: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or segment < 0 or segment >= r.track.segments.size():
		return out
	var seg: TrackSegment = r.track.segments[segment]
	for kind: int in range(TrackSegment.FX_JETS, TrackSegment.FX_SOUND + 1):
		var code: String = TrackArea.fx_refusal(park, ride_id, segment, kind)
		if code == "not_for_type":
			continue
		var on: bool = seg.fx == kind
		var cost: int = 0
		if code == "" and not on:
			cost = park.check(TrackArea.track_fx(ride_id, segment, kind, seg.fx_sound)).cost
		out.append({"kind": kind, "name": NAMES[kind], "cost": cost, "run": TrackRide.FX_RUN[kind],
			"on": on, "why": words(code)})
	return out


## The command for a button. Tapping the kind that is on takes it off; on a
## sound effect that is on, the tap goes to the next sound instead, and the
## card's "Remove" button sends kind FX_NONE.
static func command(park: Park, ride_id: int, segment: int, kind: int) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null or segment < 0 or segment >= r.track.segments.size():
		return {}
	var seg: TrackSegment = r.track.segments[segment]
	if kind == seg.fx and kind == TrackSegment.FX_SOUND:
		return TrackArea.track_fx(ride_id, segment, kind, (seg.fx_sound + 1) % SOUNDS.size())
	if kind == seg.fx:
		return TrackArea.track_fx(ride_id, segment, TrackSegment.FX_NONE)
	return TrackArea.track_fx(ride_id, segment, kind, seg.fx_sound)


## The undo label for a button's command.
static func label(park: Park, ride_id: int, segment: int, kind: int) -> String:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	var name: String = r.name if r != null and not r.name.is_empty() else "Track"
	if r == null or r.track == null or segment < 0 or segment >= r.track.segments.size():
		return name
	var seg: TrackSegment = r.track.segments[segment]
	if kind == seg.fx and kind == TrackSegment.FX_SOUND:
		return "%s, sound: %s" % [name, SOUNDS[(seg.fx_sound + 1) % SOUNDS.size()].to_lower()]
	if kind == seg.fx or kind == TrackSegment.FX_NONE:
		return "%s, effect removed" % name
	return "%s, %s" % [name, NAMES[kind].to_lower()]


## The card's title line: "Effects: 2 of 4 on this ride."
static func count_line(park: Park, ride_id: int) -> String:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	var n: int = r.track.fx_count() if r != null and r.track != null else 0
	return "Effects: %d of %d on this ride." % [n, TrackRide.FX_MAX]


## Words for a greyed button, from TrackArea.fx_refusal's code.
static func words(code: String) -> String:
	match code:
		"":
			return ""
		"fx_station":
			return "Not on the station."
		"fx_straight_only":
			return "Only on straight track, flat or gently sloped."
		"fx_underground":
			return "Not underground."
		"fx_limit":
			return "Four effects already. Take one off first."
		"not_for_type":
			return "This ride has no effects."
	return "Can't go here."
