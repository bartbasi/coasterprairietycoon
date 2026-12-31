# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackStation
extends RefCounted
## One more station of a transport ride (DESIGN 9.5): its gates and its line.
## The station itself is a run of platform pieces on the track
## (TrackRide.station_tiles). Station 0's gates and line are the ride's own
## fields; Ride.platforms[i] holds station i + 1.

## Entrance and exit tiles, (-1, -1) while not placed. The direction points
## from the gate tile away from the platform, toward its path.
var entrance: Vector2i = Vector2i(-1, -1)
var entrance_dir: int = 0
var exit: Vector2i = Vector2i(-1, -1)
var exit_dir: int = 0
## Path node where guests join the line, and the node riders step out on.
## 0 while not connected. Worked out again from the paths, never saved.
var join_node: int = 0
var exit_node: int = 0
## Queue path nodes from the entrance outward, then the guests in line,
## front first.
var queue_nodes: PackedInt32Array = PackedInt32Array()
var queue: PackedInt32Array = PackedInt32Array()


## A boarding point: both gates joined to paths.
func boarding() -> bool:
	return join_node != 0 and exit_node != 0


func to_dict() -> Dictionary:
	return {
		"entrance": SimRead.tile_to(entrance), "entrance_dir": entrance_dir,
		"exit": SimRead.tile_to(exit), "exit_dir": exit_dir, "queue": Array(queue),
	}


## Reads a saved station. A gate that does not read is not built, and a bad
## guest id in the line is skipped, as the ride's own fields are.
static func from_dict(d: Dictionary, max_line: int) -> TrackStation:
	var s: TrackStation = TrackStation.new()
	var at: Variant = SimRead.tile(d.get("entrance"))
	var out: Variant = SimRead.tile(d.get("exit"))
	s.entrance = at if at != null else Vector2i(-1, -1)
	s.exit = out if out != null else Vector2i(-1, -1)
	s.entrance_dir = SimRead.int_at(d, "entrance_dir", 0, 3, 0)
	s.exit_dir = SimRead.int_at(d, "exit_dir", 0, 3, 0)
	for guest_id: int in SimRead.ints_kept(d.get("queue"), 1, 2147483647, max_line):
		if not s.queue.has(guest_id):
			s.queue.append(guest_id)
	return s
