# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Guest
extends RefCounted
## One guest (DESIGN 7.1). Needs are in thousandths: 0 to 1,000,000.

enum State { ARRIVING, AT_GATE, WANDERING, WALKING, QUEUING, RIDING, USING, SITTING, SICK, LEAVING, GONE }
## FOUNTAIN: a drinking fountain, goal_id its key, node id * 4 + edge
## (FEATURES F25). BENCH is any seat: a bench or a table (F23).
enum Goal { NONE, RIDE, STALL, BENCH, EXIT, FOUNTAIN }

var id: int = 0
var name: String = ""
var state: State = State.ARRIVING
var goal: Goal = Goal.NONE
var goal_id: int = 0
## The path node the guest is on or walking to, and where it walks from.
var node: int = 0
var from_node: int = 0
## Movement segment: from a at tick t0 to b at tick t1 (ARCHITECTURE 8.1).
var seg_a: Vector3 = Vector3.ZERO
var seg_b: Vector3 = Vector3.ZERO
var seg_t0: int = 0
var seg_t1: int = 0
var cash: int = 0
var spent: int = 0
var hunger: int = 0
var thirst: int = 0
var restroom: int = 0
var nausea: int = 0
var energy: int = 1000000
var happiness: int = 700000
var thrill_class: int = 1
## Hundredths.
var intensity_low: int = 0
var intensity_high: int = 600
var nausea_class: int = 1
## Percent, 90 to 140.
var price_tolerance: int = 115
var patience_s: int = 250
var max_visit_s: int = 1600
var arrived_tick: int = 0
## Item ids held, and the food or drink in hand ("" for none).
var items: PackedStringArray = PackedStringArray()
var holding: String = ""
## The recipe of the food or drink in hand, kept until its container is gone
## (FEATURES F9). "" for the house recipe. Saved only when not "".
var recipe: String = ""
var rides_ridden: Dictionary[int, int] = {}
## Last five, newest first: {"id": "T01", "subject": int, "tick": int}.
var thoughts: Array[Dictionary] = []
var lost_s: int = 0
var stranded_s: int = 0
var queue_start_tick: int = 0
var atm_uses: int = 0
var leave_reason: String = ""
## Look: an index the view turns into colors.
var look: int = 0
## Reserved for Phase 5 so saves keep their shape.
var voucher: String = ""
## The group it came with (DESIGN 7.18): the first member's id, 0 alone.
var group_id: int = 0
## 0 child, 1 teen, 2 adult (GuestGroups.AGE_*).
var age_band: int = 2
var vip: int = 0
## The group leader this member walks beside, copying its moves; 0 when it
## walks on its own.
var follow: int = 0
## 0 with its group (or alone), 1 apart from it (in a line, on a ride, at a
## stall, or on the way back), 2 waiting for the others (GuestGroups).
var group_wait: int = 0
## When its wait for the others began.
var wait_tick: int = 0
## Rides in a row it waited out while others of its group rode (7.18). Its
## wishes weigh more in the leader's next ride choice; 0 again once it rides.
var group_turns: int = 0
## The vehicle stop (RideStore._visit_key) this member's group let go by for
## want of seats, 0 for none. At the next vehicle it boards as seats allow.
var passed_over: int = 0

## Working state below. All of it is saved (ARCHITECTURE 5.8).
## Past the gate and counted in the park.
var inside: bool = false
## The tick of this guest's pending wake in the timing wheel, -1 for none.
var wake_tick: int = -1
## Tick the current state began (watchdogs for RIDING and USING).
var state_tick: int = 0
## Path node the goal is reached at, when it started, and the walking
## distance then (getting lost, 7.15).
var goal_node: int = 0
var goal_tick: int = 0
var goal_dist: int = 0
## Steps to a bench, found by a short search. Front first.
var route: PackedInt32Array = PackedInt32Array()
## Next tick a wandering guest decides again, and next 10 s urgent check.
var decide_tick: int = 0
## The food or drink in hand is finished at this tick.
var eat_end_tick: int = 0
## Hunger was 500 or more when the food was bought (T32).
var ate_hungry: bool = false
## An empty container in hand, and how long it has been carried.
var container: bool = false
var container_s: int = 0
## Stall def id of the last food or drink bought (variety, 7.8).
var last_item: String = ""
## What the guest paid for its last ride (T08).
var paid_last: int = 0
var unhappy_s: int = 0
## The need it could not find a fix for, and since when (T22, T27 to T29).
## 0 none, 1 restroom, 2 thirst, 3 hunger, 4 nausea, 5 energy.
var want_need: int = 0
var want_since: int = 0
## The goal it was just turned away from, skipped at the next decision.
var refused_goal: int = 0
var refused_id: int = 0
## Recent refusals it remembers for a while, so it does not turn back and
## forth between two places it refuses: goal, id and the tick it forgets,
## three numbers each, oldest first (GuestStore.REFUSALS_KEPT at most).
var refusals: PackedInt64Array = PackedInt64Array()
var sick_pending: bool = false
## Wait over patience thought fired for this queue (T11).
var queue_warned: bool = false
## Inside an entertainer's radius at the last once per second update, so T48
## fires once on entering (7.22).
var cheered: bool = false
## Rides it had the queue screen thought for this visit (T49, once a ride).
var screened: PackedInt32Array = PackedInt32Array()
## True while its umbrella is open in the rain (7.12, T41). The view may draw it.
var umbrella_open: bool = false
## Rides it already had a "looks too intense / queasy" thought about.
var seen_skips: PackedInt32Array = PackedInt32Array()
## Stall id to the tick of its last impulse roll there (7.11).
var impulse_ticks: Dictionary[int, int] = {}
## The ride it rode last (T26).
var last_ride: int = 0
## Tile index it is counted on for crowding (7.22), -1 when not counted.
var crowd_tile: int = -1
## The stall the food in hand came from (T32).
var food_stall: int = 0
## The path graph version at which a route to the entrance was last seen,
## -1 to check again (the stranded rule, 7.15).
var path_version: int = -1
## Watching a fireworks show until this tick, -1 when not (DESIGN 19.4).
var watch_until: int = -1


## Position at a tick plus a fraction of a tick. Pure.
func position_at(tick: int, fraction: float = 0.0) -> Vector3:
	if seg_t1 <= seg_t0:
		return seg_b
	return seg_a.lerp(seg_b, clampf((tick - seg_t0 + fraction) / float(seg_t1 - seg_t0), 0.0, 1.0))


## False while on a ride or inside a building, when the view draws it elsewhere.
func is_on_path() -> bool:
	return state != State.RIDING and state != State.GONE


func has_item(item: String) -> bool:
	return items.has(item)
