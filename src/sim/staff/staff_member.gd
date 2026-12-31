# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StaffMember
extends RefCounted
## One member of staff (DESIGN 12). Kinds: "handyman", "mechanic", "security"
## and, from Phase 3, "entertainer".

enum State { WANDERING, WALKING, WORKING }

var id: int = 0
var kind: String = "handyman"
var name: String = ""
var state: State = State.WANDERING
## "sweep", "empty_bin", "repair_item", "repair", "inspect", "train" or "".
## "repair" is a mechanic fixing a ride; "repair_item" a handyman fixing a
## path item; "train" is walking to the entrance for training, then away for
## a day (DESIGN 12.6).
var job: String = ""
var job_target: int = 0
var node: int = 0
var from_node: int = 0
var seg_a: Vector3 = Vector3.ZERO
var seg_b: Vector3 = Vector3.ZERO
var seg_t0: int = 0
var seg_t1: int = 0
var work_end: int = 0
var level: int = 1
var hired_tick: int = 0
var jobs_done: int = 0

## Working state below. All of it is saved (ARCHITECTURE 5.8).
## The tick of the pending wake in the staff timing wheel, -1 for none.
var wake_tick: int = -1
## Path node the job is done at, and the steps there (handymen). Mechanics
## follow the route field to the ride's exit instead.
var job_node: int = 0
var route: PackedInt32Array = PackedInt32Array()
## An idle handyman looks for work again at this tick.
var next_search: int = 0
## Security guards: the tile their deterrence square is centered on and its
## radius, as counted in the store's cover grid (DESIGN 7.22, 12.4).
## (-1, -1) for none.
var cover: Vector2i = Vector2i(-1, -1)
var cover_r: int = 0
## Patrol zone (DESIGN 12.7): zone cell codes (cell y * 32 + cell x, cells of
## 4 by 4 tiles), ascending. Empty means the whole park.
var zone: PackedInt32Array = PackedInt32Array()
## Handyman duties (DESIGN 12.2) as bits of StaffStore.DUTIES. All on at hire.
var duties: int = 63
## Outside its zone with no way back found: look again at this tick.
var zone_retry: int = 0
## Entertainers: the costume worn (DESIGN 12.5, 18.6), one of
## StaffStore.COSTUMES. Cosmetic only.
var costume: String = StaffStore.PLAIN_COSTUME

## Not saved. What the park looked like when a full search found no work:
## guest dirt count, path version, command count and job releases. While all
## four match, a new search would find nothing again, so it is skipped.
var quiet: PackedInt64Array = PackedInt64Array([-1, -1, -1, -1])


func position_at(tick: int, fraction: float = 0.0) -> Vector3:
	if seg_t1 <= seg_t0:
		return seg_b
	return seg_a.lerp(seg_b, clampf((tick - seg_t0 + fraction) / float(seg_t1 - seg_t0), 0.0, 1.0))
