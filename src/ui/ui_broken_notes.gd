# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiBrokenNotes
extends RefCounted
## Collects "a path item broke" events and turns them into at most one notice
## every so often, so a bad day does not flood the player (UX 7.5). Items that
## break within one short window are told as one line. An item that is fixed
## before the notice goes out is left out. Times are game ticks.

## Items that break this close together are one notice.
const WINDOW_TICKS: int = 8 * SimClock.TICKS_PER_SECOND
## At most one notice in this long.
const QUIET_TICKS: int = 45 * SimClock.TICKS_PER_SECOND

## Broken items waiting to be told, as node id * 4 + edge, in the order they broke.
var _pending: PackedInt32Array = PackedInt32Array()
var _first_tick: int = -1
var _last_notice_tick: int = -1000000


func add(key: int, tick: int) -> void:
	if _pending.has(key):
		return
	if _pending.is_empty():
		_first_tick = tick
	_pending.append(key)


func pending_count() -> int:
	return _pending.size()


## True when there is something to say and it is time to say it.
func due(tick: int) -> bool:
	return not _pending.is_empty() and tick - _first_tick >= WINDOW_TICKS and tick - _last_notice_tick >= QUIET_TICKS


## The notice for what is waiting: {"text", "node", "count"}, or {} when every
## waiting item was fixed or removed meanwhile. Clears the wait.
func make(park: Park, tick: int) -> Dictionary:
	var keys: PackedInt32Array = PackedInt32Array()
	for key: int in _pending:
		if park.world.item_broken(key / 4, key % 4):
			keys.append(key)
	_pending = PackedInt32Array()
	_first_tick = -1
	if keys.is_empty():
		return {}
	_last_notice_tick = tick
	var first: int = keys[0]
	var text: String
	if keys.size() == 1:
		text = "%s is broken." % item_name(park, first)
	else:
		text = "%d path items are broken, the first is %s." % [keys.size(), item_name(park, first).to_lower()]
	if not has_fixer(park):
		text += " No handyman is on duty to fix %s." % ("it" if keys.size() == 1 else "them")
	return {"text": text, "node": first / 4, "count": keys.size()}


## The name of the item on a path edge, such as "Park bench".
static func item_name(park: Park, key: int) -> String:
	var n: PathNode = park.world.paths.node(key / 4)
	if n == null or n.items[key % 4] == "":
		return "A path item"
	var def: SceneryDef = park.defs.scenery_item(n.items[key % 4])
	return def.name if def != null and not def.name.is_empty() else "A path item"


## True when a handyman who fixes broken things is on staff.
static func has_fixer(park: Park) -> bool:
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		if m != null and m.kind == "handyman" and StaffStore.has_duty(m, "repair_items"):
			return true
	return false


## Every broken item in the park, as node id * 4 + edge. A copy.
static func broken_keys(park: Park) -> PackedInt32Array:
	return park.world.broken_items()
