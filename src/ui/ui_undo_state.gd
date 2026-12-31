# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiUndoState
extends RefCounted
## Tells the Undo buttons the truth: whether a press would work now, and when
## it would not, one short sentence on what to do. The answer is worked out
## again only when the undo stack, the builder's ride or a ride's state changed
## (a cheap key), not on every refresh. While money is what is missing, the
## cash counts too, so the button wakes up once there is enough. A button that would only refuse looks
## quiet (disabled) and says the sentence when pressed.

const NOTHING: String = "Nothing to undo."
const OTHER_RIDE: String = "The last change was on another ride. Close this builder, then undo."
const STOP_TEST: String = "Stop the test first, then undo."
const CLOSE_RIDE: String = "Close the ride first, then undo."

var _tools: ToolHost = null
var _serial: int = 0
var _key: String = ""
var _ok: bool = false
var _reason: String = NOTHING
## The last answer was no because undoing costs more than the cash.
var _short: bool = false
## How many times the answer was worked out (for the tests).
var looked: int = 0


## {"ok": bool, "reason": String}. reason is "" when a press works.
func state(tools: ToolHost, park: Park) -> Dictionary:
	if tools == null or park == null:
		return {"ok": false, "reason": NOTHING}
	if tools != _tools:
		if _tools != null and is_instance_valid(_tools) and _tools.undo_changed.is_connected(_stack_changed):
			_tools.undo_changed.disconnect(_stack_changed)
		_tools = tools
		_tools.undo_changed.connect(_stack_changed)
		_key = ""
	var key: String = _key_of(tools, park)
	if key != _key:
		looked += 1
		_work_out(tools, park)
		# After the answer: whether the cash counts depends on it.
		_key = _key_of(tools, park)
	return {"ok": _ok, "reason": _reason}


func _stack_changed() -> void:
	_serial += 1


## The stack, the builder's ride and every ride that is not closed or being
## built: a change to any of them can turn the answer. So can the cash, but
## only while it is too little.
func _key_of(tools: ToolHost, park: Park) -> String:
	var key: String = "%d|%d" % [_serial, tools.track.ride_id if tools.track != null else -1]
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state != Ride.State.CLOSED and r.state != Ride.State.BUILDING:
			key += "|%d:%d" % [id, int(r.state)]
	if _short:
		key += "|$%d" % park.finance.cash
	# Guests on the ride the newest step closes first (ToolHost.guests_at): the
	# answer turns when the last has left its line and seat. One ride, no loop.
	var closes: Ride = park.rides.ride(tools.undo_closes())
	if closes != null:
		key += "|g%d" % int(ToolHost.guests_at(closes))
	# Riders aboard the builder's ride: the answer turns when they have left.
	if tools.track != null and tools.track.waiting_kind() != TrackTool.Wait.NONE:
		key += "|waits%d" % tools.track.waiting_kind()
	return key


func _work_out(tools: ToolHost, park: Park) -> void:
	_ok = true
	_reason = ""
	_short = false
	var text: String = tools.undo_text()
	if not tools.can_undo():
		_ok = false
		_reason = OTHER_RIDE if text.begins_with("The last change was not") else NOTHING
		return
	# Riders aboard the builder's ride: the same words as the strip.
	if tools.track != null and not tools.track.waiting_words().is_empty():
		_ok = false
		_reason = tools.track.waiting_words()
		return
	# Only a refusal that a press would meet. "Can't undo X: ... Undo skips it."
	# still works (the press drops the entry), so it stays a normal button.
	if not text.begins_with("Can't undo: "):
		return
	_ok = false
	_reason = text
	_short = text.contains("Undoing it costs ")
	if text.begins_with("Can't undo: Close "):
		_reason = CLOSE_RIDE
		for id: int in park.rides.ids:
			var r: Ride = park.rides.ride(id)
			if r != null and r.state == Ride.State.TESTING and text.begins_with("Can't undo: Close %s to" % (r.name if not r.name.is_empty() else "the ride")):
				_reason = STOP_TEST
				break
