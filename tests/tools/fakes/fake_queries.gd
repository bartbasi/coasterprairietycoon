# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends TrackQueries
## Stands in for TrackBuilder. The next piece names the target it was built
## toward, so tests can see what the tool asked for.

var opts: Dictionary = {}
var route: Dictionary = {}
var asked_front: Array[bool] = []


func next_piece(park: Park, ride_id: int, at_front: bool, wanted: Dictionary) -> Dictionary:
	asked_front.append(at_front)
	var turn: int = int(wanted["turn"])
	var slope: int = int(wanted["slope"])
	if turn != 0 and absi(slope) >= 2:
		return {}
	var modifier: String = str(wanted["modifier"])
	if modifier == "lift" and slope <= 0:
		modifier = ""
	var element: String = str(wanted["element"])
	var piece: String = element if not element.is_empty() else "t%d_s%d_b%d_%s" % [turn, slope, int(wanted["bank"]), wanted["size"]]
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		return {}
	return TrackArea.track_build(ride_id, at_front, piece, modifier, int(wanted["brake_speed"]))


func preview(_park: Park, command: Dictionary) -> Array[TrackSegment]:
	var out: Array[TrackSegment] = []
	if command.get("type", "") == "track_batch":
		for i: int in (command["commands"] as Array).size():
			out.append(TrackSegment.new())
	else:
		out.append(TrackSegment.new())
	return out


func options(_park: Park, _ride_id: int, _at_front: bool) -> Dictionary:
	return opts


func close_circuit(_park: Park, _ride_id: int) -> Dictionary:
	searches += 1
	return route


func may_close(_park: Park, _ride_id: int) -> bool:
	return not route.is_empty() or near


func may_finish(_park: Park, _ride_id: int) -> bool:
	return not route.is_empty() or near


## Set to offer Close circuit while route is empty.
var near: bool = false
## Counts the searches, which must only follow a tap.
var searches: int = 0


func build_point(park: Park, ride_id: int, at_front: bool) -> Dictionary:
	var ride: Ride = park.rides.ride(ride_id)
	var n: int = ride.track.segments.size() if ride != null else 0
	return {"pos": Vector3(n * 4.0, 6.0, 0.0 if at_front else 40.0), "dir": 1}


## The train's speed for estimate(), m/s. Below 0, estimate() knows nothing.
var speed: float = -1.0
var g_vert: float = 1.0
var stalls: bool = false
## Every command estimate() was asked about.
var estimated: Array[Dictionary] = []


## A rough stand-in: sideways g is v squared over the curve's radius, less a
## fixed amount for each lean step.
func estimate(_park: Park, command: Dictionary) -> Dictionary:
	estimated.append(command)
	if speed < 0.0:
		return {}
	var g_lat: float = float(forces(str(command.get("piece", "")), speed).get("g_lat", 0.0))
	return {"speed": speed, "g_lat": g_lat, "g_vert": g_vert, "stalls": stalls}


func forces(piece_id: String, at_speed: float) -> Dictionary:
	var g_lat: float = 0.0
	var parts: PackedStringArray = piece_id.split("_")
	if parts.size() == 4 and parts[0] != "t0":
		var radius: float = {"tight": 4.0, "small": 8.0, "medium": 12.0, "large": 20.0}.get(parts[3], 12.0)
		var lean: int = absi(int(parts[2].substr(1)))
		g_lat = maxf(0.0, at_speed * at_speed / (radius * 9.81) - 0.6 * lean)
	return {"g_lat": g_lat, "g_vert": g_vert}


func turn_piece(_park: Park, _ride_id: int, wanted: Dictionary) -> String:
	return "t%d_s%d_b%d_%s" % [int(wanted["turn"]), int(wanted["slope"]), int(wanted["bank"]), wanted["size"]]

