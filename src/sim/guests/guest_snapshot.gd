# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GuestSnapshot
extends RefCounted
## The guests of one moment, copied into typed arrays for a save that ends
## on a worker thread (save slicing plan, 2026-12-24). The main thread pays
## only for reading the fields; the worker builds the very dictionaries
## GuestStore.to_dict() would have made, byte for byte.
##
## begin() takes everything but the guests at once. take() then copies the
## guests a few at a time, so the copy can be spread over frames. The park
## must not change from begin() until is_done(): the caller holds the ticks
## and finishes the copy before any command (take_rest()). A guest that is
## gone by then marks the copy broken, and a broken copy is never saved.
##
## Every Guest field that is a plain value is listed below, by type. The
## test by reflection (tests/sim/guests/test_guest_snapshot.gd) sets every
## property of a Guest and fails when a field is missing here.

const INTS: PackedStringArray = [
	"id", "state", "goal", "goal_id", "node", "from_node", "seg_t0", "seg_t1",
	"cash", "spent", "hunger", "thirst", "restroom", "nausea", "energy",
	"happiness", "thrill_class", "intensity_low", "intensity_high",
	"nausea_class", "price_tolerance", "patience_s", "max_visit_s",
	"arrived_tick", "lost_s", "stranded_s", "queue_start_tick", "atm_uses",
	"look", "group_id", "age_band", "vip", "follow", "group_wait", "wait_tick",
	"group_turns", "passed_over", "wake_tick", "state_tick", "goal_node",
	"goal_tick", "goal_dist", "decide_tick", "eat_end_tick", "container_s",
	"paid_last", "unhappy_s", "want_need", "want_since", "refused_goal",
	"refused_id", "last_ride", "crowd_tile", "food_stall", "path_version",
	"watch_until",
]
const BOOLS: PackedStringArray = [
	"inside", "ate_hungry", "container", "sick_pending", "queue_warned",
	"cheered", "umbrella_open",
]
const STRINGS: PackedStringArray = [
	"name", "holding", "recipe", "leave_reason", "voucher", "last_item",
]
const VECTORS: PackedStringArray = [
	"seg_a", "seg_b",
]
const LISTS_32: PackedStringArray = [
	"route", "screened", "seen_skips",
]
const LISTS_64: PackedStringArray = [
	"refusals",
]
const LISTS_TEXT: PackedStringArray = [
	"items",
]
const COUNTS: PackedStringArray = [
	"rides_ridden", "impulse_ticks",
]

## Everything of GuestStore.to_dict() but "guests", from begin().
var head: Dictionary = {}
## True once a guest went missing while the copy was being taken.
var broken: bool = false

var _ids: PackedInt32Array = PackedInt32Array()
var _next: int = 0
var _ints: PackedInt64Array = PackedInt64Array()
var _bools: PackedByteArray = PackedByteArray()
var _strings: PackedStringArray = PackedStringArray()
var _vectors: PackedVector3Array = PackedVector3Array()
var _flat_32: PackedInt32Array = PackedInt32Array()
var _flat_64: PackedInt64Array = PackedInt64Array()
var _flat_text: PackedStringArray = PackedStringArray()
## Three values per thought: id, subject, tick, as the guest holds them.
var _thoughts: Array = []


## Starts a copy of the store as it is now. Takes no guest yet.
func begin(store: GuestStore) -> void:
	broken = false
	_next = 0
	_ids = store.ids.duplicate()
	var n: int = _ids.size()
	_ints = PackedInt64Array()
	_ints.resize(n * INTS.size())
	_bools = PackedByteArray()
	_bools.resize(n * BOOLS.size())
	_strings = PackedStringArray()
	_strings.resize(n * STRINGS.size())
	_vectors = PackedVector3Array()
	_vectors.resize(n * VECTORS.size())
	_flat_32 = PackedInt32Array()
	_flat_64 = PackedInt64Array()
	_flat_text = PackedStringArray()
	_thoughts = []
	head = _head_of(store)


## Everything to_dict() writes except the guests.
static func _head_of(store: GuestStore) -> Dictionary:
	return store.to_dict(false)


## How many guests are left to copy.
func left() -> int:
	return _ids.size() - _next


func is_done() -> bool:
	return _next >= _ids.size()


## Copies up to count more guests. True when every guest is copied.
func take(store: GuestStore, count: int) -> bool:
	var stop: int = mini(_ids.size(), _next + maxi(count, 0))
	for i: int in range(_next, stop):
		var g: Guest = store.by_id.get(_ids[i])
		if g == null:
			broken = true
			continue
		var b: int = i * INTS.size()
		_ints[b + 0] = g.id
		_ints[b + 1] = int(g.state)
		_ints[b + 2] = int(g.goal)
		_ints[b + 3] = g.goal_id
		_ints[b + 4] = g.node
		_ints[b + 5] = g.from_node
		_ints[b + 6] = g.seg_t0
		_ints[b + 7] = g.seg_t1
		_ints[b + 8] = g.cash
		_ints[b + 9] = g.spent
		_ints[b + 10] = g.hunger
		_ints[b + 11] = g.thirst
		_ints[b + 12] = g.restroom
		_ints[b + 13] = g.nausea
		_ints[b + 14] = g.energy
		_ints[b + 15] = g.happiness
		_ints[b + 16] = g.thrill_class
		_ints[b + 17] = g.intensity_low
		_ints[b + 18] = g.intensity_high
		_ints[b + 19] = g.nausea_class
		_ints[b + 20] = g.price_tolerance
		_ints[b + 21] = g.patience_s
		_ints[b + 22] = g.max_visit_s
		_ints[b + 23] = g.arrived_tick
		_ints[b + 24] = g.lost_s
		_ints[b + 25] = g.stranded_s
		_ints[b + 26] = g.queue_start_tick
		_ints[b + 27] = g.atm_uses
		_ints[b + 28] = g.look
		_ints[b + 29] = g.group_id
		_ints[b + 30] = g.age_band
		_ints[b + 31] = g.vip
		_ints[b + 32] = g.follow
		_ints[b + 33] = g.group_wait
		_ints[b + 34] = g.wait_tick
		_ints[b + 35] = g.group_turns
		_ints[b + 36] = g.passed_over
		_ints[b + 37] = g.wake_tick
		_ints[b + 38] = g.state_tick
		_ints[b + 39] = g.goal_node
		_ints[b + 40] = g.goal_tick
		_ints[b + 41] = g.goal_dist
		_ints[b + 42] = g.decide_tick
		_ints[b + 43] = g.eat_end_tick
		_ints[b + 44] = g.container_s
		_ints[b + 45] = g.paid_last
		_ints[b + 46] = g.unhappy_s
		_ints[b + 47] = g.want_need
		_ints[b + 48] = g.want_since
		_ints[b + 49] = g.refused_goal
		_ints[b + 50] = g.refused_id
		_ints[b + 51] = g.last_ride
		_ints[b + 52] = g.crowd_tile
		_ints[b + 53] = g.food_stall
		_ints[b + 54] = g.path_version
		_ints[b + 55] = g.watch_until
		var c: int = i * BOOLS.size()
		_bools[c + 0] = 1 if g.inside else 0
		_bools[c + 1] = 1 if g.ate_hungry else 0
		_bools[c + 2] = 1 if g.container else 0
		_bools[c + 3] = 1 if g.sick_pending else 0
		_bools[c + 4] = 1 if g.queue_warned else 0
		_bools[c + 5] = 1 if g.cheered else 0
		_bools[c + 6] = 1 if g.umbrella_open else 0
		var s: int = i * STRINGS.size()
		_strings[s + 0] = g.name
		_strings[s + 1] = g.holding
		_strings[s + 2] = g.recipe
		_strings[s + 3] = g.leave_reason
		_strings[s + 4] = g.voucher
		_strings[s + 5] = g.last_item
		var v: int = i * VECTORS.size()
		_vectors[v + 0] = g.seg_a
		_vectors[v + 1] = g.seg_b
		_flat_32.append(g.route.size())
		_flat_32.append_array(g.route)
		_flat_32.append(g.screened.size())
		_flat_32.append_array(g.screened)
		_flat_32.append(g.seen_skips.size())
		_flat_32.append_array(g.seen_skips)
		_flat_64.append(g.refusals.size())
		_flat_64.append_array(g.refusals)
		_flat_32.append(g.items.size())
		_flat_text.append_array(g.items)
		_flat_64.append(g.rides_ridden.size())
		for key: int in g.rides_ridden:
			_flat_64.append(key)
			_flat_64.append(g.rides_ridden[key])
		_flat_64.append(g.impulse_ticks.size())
		for key: int in g.impulse_ticks:
			_flat_64.append(key)
			_flat_64.append(g.impulse_ticks[key])
		_flat_32.append(g.thoughts.size())
		for t: Dictionary in g.thoughts:
			_thoughts.append(t.get("id"))
			_thoughts.append(t.get("subject"))
			_thoughts.append(t.get("tick"))
	_next = stop
	return is_done()


## Copies every guest still left, at once: before a command, a pause save
## or a quit.
func take_rest(store: GuestStore) -> void:
	take(store, left())


## The guest records, as GuestStore._guest_out() makes them, in id order.
## For the worker thread: it reads only this copy. Each guest is put back
## together as a Guest and handed to a GuestStore of its own, so the format
## has one source.
func guests_out() -> Array:
	if broken or not is_done():
		return []
	var maker: GuestStore = GuestStore.new()
	var out: Array = []
	var at_32: int = 0
	var at_64: int = 0
	var at_text: int = 0
	var at_thought: int = 0
	for i: int in _ids.size():
		var g: Guest = Guest.new()
		for k: int in INTS.size():
			g.set(INTS[k], _ints[i * INTS.size() + k])
		for k: int in BOOLS.size():
			g.set(BOOLS[k], _bools[i * BOOLS.size() + k] == 1)
		for k: int in STRINGS.size():
			g.set(STRINGS[k], _strings[i * STRINGS.size() + k])
		for k: int in VECTORS.size():
			g.set(VECTORS[k], _vectors[i * VECTORS.size() + k])
		for field: String in LISTS_32:
			var n: int = _flat_32[at_32]
			g.set(field, _flat_32.slice(at_32 + 1, at_32 + 1 + n))
			at_32 += 1 + n
		for field: String in LISTS_64:
			var n: int = _flat_64[at_64]
			g.set(field, _flat_64.slice(at_64 + 1, at_64 + 1 + n))
			at_64 += 1 + n
		for field: String in LISTS_TEXT:
			var n: int = _flat_32[at_32]
			g.set(field, _flat_text.slice(at_text, at_text + n))
			at_32 += 1
			at_text += n
		for field: String in COUNTS:
			var n: int = _flat_64[at_64]
			var counts: Dictionary[int, int] = {}
			for j: int in n:
				counts[_flat_64[at_64 + 1 + 2 * j]] = _flat_64[at_64 + 2 + 2 * j]
			g.set(field, counts)
			at_64 += 1 + 2 * n
		var count: int = _flat_32[at_32]
		at_32 += 1
		var thoughts: Array[Dictionary] = []
		for j: int in count:
			var p: int = at_thought + 3 * j
			thoughts.append({"id": _thoughts[p], "subject": _thoughts[p + 1], "tick": _thoughts[p + 2]})
		at_thought += 3 * count
		g.thoughts = thoughts
		out.append(maker._guest_out(g))
	return out


## What GuestStore.to_dict() would have given at begin(): head plus the
## guests. For the worker thread. {} for a broken or unfinished copy.
func to_dict() -> Dictionary:
	if broken or not is_done():
		return {}
	var out: Dictionary = head.duplicate(true)
	out["guests"] = guests_out()
	return out
