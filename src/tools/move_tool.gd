# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name MoveTool
extends DesignTool
## Moves a whole ride (UX 5.11, DESIGN 9.3): a coaster with all its track, or
## a flat ride. The ride's own ghost starts where it stands, and moves the way
## a ready made coaster's ghost does (DesignTool): drag it or tap a tile, Turn,
## Higher and Lower. The ghost goes exactly where the finger put it, red with
## its reason where it does not fit. Only then the button offers Nearest
## place: a look over frames, never farther than MOVE_NEAR tiles from there,
## that checks every spot in order of distance. Each change of tile, turn or height asks
## RideMove's check, which is pure. The ride stays where it is, marked, until
## Move. Move is one command and one undo entry; the queue is joined again in
## the same undo step when a path is near (ToolHost.connect_ride).
##
## A ride that is not empty yet: the tool says what it waits for, and the
## ghost comes by itself once the ride is empty.

## Sent after the ride moved, with its id.
signal moved(ride_id: int)

const RideViewScript = preload("res://src/render/ride_view.gd")
const SceneryViewScript = preload("res://src/render/scenery_view.gd")

## While a finger drags the ghost, a frame does one thing at most: the check of
## the tile the finger is on, the pieces of a place that does not fit, or the
## ghost of the place last checked. The gates' ghosts wait until the finger
## lifts. On the dev PC, for a 103 piece coaster, the check takes up to 23 ms,
## the pieces up to 13 ms and the ghost's drawing (ParkView) up to 26 ms.

## The card before the ghost has moved.
const START_WORDS: String = "Drag it to its new place, or tap Turn."
const WAIT_RIDERS: String = "Waiting for the riders to get off. Then you can move it."
const WAIT_PAUSED: String = "Riders are still on. They get off when the game runs."
const WAIT_TEST: String = "Waiting for the test to end. Then you can move it."
const LOOKING_WAY: String = "Looking for a way to join it..."
## After a move, while the plan of its join still looks: the card that
## follows has the price, or (from the builder) the ride's page has Connect.
const LOOKING_PATH: String = "Its queue isn't joined yet. The card shows what joining it costs."
const LOOKING_PAGE: String = "Its queue isn't joined yet. Connect for me on its page joins it."
const JOINED_AGAIN: String = "With its queue joined again."
## The button where the ghost does not fit, and how far its look goes.
const NEAREST: String = "Nearest place"
const MOVE_NEAR: int = 5
## Full checks the look may spend: every spot and turn within MOVE_NEAR for a
## flat ride (each check is quick), the nearest ones for a tracked ride.
const FLAT_CHECKS: int = 4 * (2 * MOVE_NEAR + 1) * (2 * MOVE_NEAR + 1)
const TRACK_CHECKS: int = 120
## After the look moved the ghost, the button waits this long (ms) before it
## moves the ride, so a quick second tap on Nearest place pays for nothing unseen.
const NEAREST_GUARD_MS: int = 500
## Refusals that no other place mends: the button stays Move, off.
const NOT_PLACE: PackedStringArray = ["no_change", "no_cash", "unknown_id", "bad_value", "not_closed", "not_empty",
	"testing", "broken", "crashed", "overhaul", "demolishing", "not_for_type", "changed", "undo_blocked"]

var ride_id: int = 0
## Opened from the track builder: Move and Cancel go back to it.
var from_builder: bool = false
## The ride was open until the player chose Close and move: after the move it
## opens again by itself when it can, and so it does when the tool is left.
var reopen: bool = false
## True while the ride is not empty yet (RideMove.busy).
var waiting: bool = false
## Full checks of a place so far, and ghosts made from the ride's pieces. Only
## counted, for tests.
var checks_run: int = 0
var ghosts_made: int = 0
## The worst time one frame spent on the ghost while a finger dragged it (us),
## for tests and the bench.
var worst_drag_us: int = 0
## Frames of a drag that did work, and those of them over 25 ms (us).
var drag_frames: int = 0
var drag_frames_over: int = 0
const OVER_US: int = 25000
## Of that frame's work: the worst check, and the worst rest (the ghost and
## the card), in us.
var worst_check_us: int = 0
var worst_rest_us: int = 0
var _last_check_us: int = 0
## Of the rest: the worst ghost drawing (_show), and its parts, in us.
var worst_show_us: int = 0
var show_parts: Dictionary = {}

var _check_due: bool = false
var _ghost_due: bool = false
var _ghost_ok: bool = false
## In a drag, the pieces of a place that does not fit are made in a frame of
## their own, and drawn in the next: [anchor, z, rot] and the pieces.
var _made_key: Array = []
var _made_segs: Array[TrackSegment] = []
var _frame_t0: int = -1
## True while the check runs in a frame of a drag: its ghost waits a frame.
var _drag_check: bool = false
## True when the ghost up now was drawn without its gates (in a drag).
var _gates_left: bool = false
## The pieces of the last place that fit, as the check made them, and where.
var _plan_key: Array = []
var _plan_segs: Array[TrackSegment] = []
## The ride as the ghost was made from it: its track version and its place.
var _seen: Array = []
var _wait_why: String = ""
## True once Move ran: the tool only waits to close.
var _done: bool = false
## The ride was testing, set to open when it passes: the move clears that, so
## the tool closes it again the moment it opens (no command clears it alone).
var _close_on_open: bool = false
## The tool closed the ride when its test opened it: leaving without a move
## opens it again, as the player had set it.
var _closed_it: bool = false
## The last frame's time, and until when confirm() waits after Nearest place.
var _now_ms: int = 0
var _guard_until_ms: int = -1
## The place where Nearest place found nothing: the button is Move, off, there.
var _near_failed: Array = []


func tool_name() -> String:
	return "move_ride"


func begin() -> void:
	# A tap puts the ghost where it was tapped. The look nearby waits for Nearest place.
	near_search = false
	near_limit = MOVE_NEAR
	check_spread = 0
	extra_checks = false
	waiting = true
	var r: Ride = _ride()
	_close_on_open = r != null and r.state == Ride.State.TESTING and r.open_after_test
	_poll_wait()


func _ride() -> Ride:
	var p: Park = park()
	return p.rides.ride(ride_id) if p != null and ride_id != 0 else null


## While waiting: is the ride free to move now? Starts the ghost when it is.
func _poll_wait() -> void:
	var r: Ride = _ride()
	if r == null:
		_gone()
		return
	var why: String = RideMove.busy(park(), r)
	if why == "not_closed" and _close_on_open and host != null:
		# It passed its test and opened by itself: the move asked first.
		_close_on_open = false
		_closed_it = host.run(RideArea.ride_close(ride_id), "Close", ride_id, false).ok
		why = RideMove.busy(park(), r)
	if r.state != Ride.State.TESTING:
		_close_on_open = false
	if why.is_empty():
		waiting = false
		_wait_why = ""
		_start_ghost()
		return
	var words: String = wait_words(park(), r, why, host != null and host.paused())
	if words != _text or why != _wait_why:
		_wait_why = why
		_text = words
		changed.emit()
		if host != null:
			host.info_changed.emit()


## What the strip says while the ride is not free to move yet. Riders and a
## test end by themselves; the rest is said as the reason it can't move.
static func wait_words(p: Park, r: Ride, why: String, paused: bool) -> String:
	match why:
		"not_empty":
			return WAIT_PAUSED if paused else WAIT_RIDERS
		"testing":
			return WAIT_TEST
	return ToolText.move_reason(p, CommandResult.failure(why, {"ride": r.id, "index": -1}))


## The ride is gone (demolished, or an undo took it away).
func _gone() -> void:
	waiting = false
	_unfaint()
	say("That ride isn't there any more.")
	if host != null:
		host.close_tool.call_deferred()


## The ghost of the ride where it stands now, facing as it does.
func _start_ghost() -> void:
	var r: Ride = _ride()
	var p: Park = park()
	if r == null or p == null:
		return
	if host != null and host.view != null:
		host.view.set_ride_faint(ride_id)
	design = ghost_design(p, r)
	_boxes_by_rot.clear()
	_station_rises = PackedInt32Array()
	_plan_key = []
	_plan_segs = []
	_made_key = []
	_made_segs = []
	_exact.clear()
	look_for_join = r.track != null and not design.gates.is_empty()
	var place: Array[int] = RideMove.place_of(r)
	rot = place[3]
	var anchor: Vector2i = Vector2i(place[0], place[1])
	if r.track == null:
		# A flat ride's command names its corner: the turn's anchor is where the
		# footprint, turned, starts at that corner.
		anchor -= design.footprint(Vector2i.ZERO, rot).position
	var mid: Vector2i = design.box.position + design.box.size / 2
	_tile = anchor + TrackDesign.turn(mid, rot)
	lift = place[2] - p.world.tile_low(anchor) if r.track != null and p.world.in_map(anchor) else 0
	_start = _tile
	_seen = _seen_key(r)
	_recheck()
	fit_view()
	_refit_until_ms = Time.get_ticks_msec() + REFIT_MS
	_look_again.call_deferred()
	if host != null:
		host.info_changed.emit()


## What tells the ghost the ride changed under it: its track's version and
## where it stands. A move replaces the ride's TrackRide, so the ghost is made
## again from the ride as it is then.
func _seen_key(r: Ride) -> Array:
	return [r.track.version if r.track != null else -1, RideMove.place_of(r)]


## True when the ghost still stands for the ride as it is. Else the ghost is
## made again where the ride stands now (an undo moved it, a piece came off).
func _still_there() -> bool:
	var r: Ride = _ride()
	if r == null:
		_gone()
		return false
	if _seen_key(r) == _seen:
		return true
	_drop_search_quiet()
	waiting = true
	_poll_wait()
	return false


func _drop_search_quiet() -> void:
	searching = false
	_near = false
	_stage = Stage.DONE
	_found = {}
	_check_due = false
	_ghost_due = false


## The layout facts the ghost needs (DesignTool): the tiles the ride covers in
## its station's frame, how high it reaches, and its gates, from the ride as it
## stands. A flat ride's box is its footprint before any turn. Pure.
static func ghost_design(p: Park, r: Ride) -> TrackDesign:
	var d: TrackDesign = TrackDesign.new()
	d.name = r.name
	d.ride_def = r.def
	d.ride = r.def.id if r.def != null else ""
	if r.track == null:
		d.station_length = 1
		d.box = Rect2i(Vector2i.ZERO, r.def.footprint if r.def != null else Vector2i.ONE)
		d.high = r.def.clearance if r.def != null else 4
		return d
	var t: TrackRide = r.track
	d.station_length = t.station_length
	var back: int = posmod(-t.station_dir, 4)
	var lo: Vector2i = Vector2i(1 << 20, 1 << 20)
	var hi: Vector2i = Vector2i(-(1 << 20), -(1 << 20))
	var top: int = 0
	var bottom: int = 0
	for seg: TrackSegment in t.segments:
		for box: Array in seg.boxes:
			var v: Vector2i = TrackDesign.turn(Vector2i(int(box[0]), int(box[1])) - t.station_tile, back)
			lo = lo.min(v)
			hi = hi.max(v)
			bottom = mini(bottom, int(box[2]) - t.station_z)
			top = maxi(top, int(box[3]) - t.station_z)
	if lo.x > hi.x:
		lo = Vector2i.ZERO
		hi = Vector2i.ZERO
	d.box = Rect2i(lo, hi - lo + Vector2i.ONE)
	d.high = top
	d.low = bottom
	for s: int in p.rides.station_count(r):
		for which: String in RideMove.GATES:
			var tile: Vector2i = RideArea._gate(r, which, s)
			if tile.x < 0:
				continue
			var v2: Vector2i = TrackDesign.turn(tile - t.station_tile, back)
			d.gates.append({"which": which, "station": s, "x": v2.x, "y": v2.y,
				"dir": posmod(RideArea._gate_dir(r, which, s) - t.station_dir, 4)})
	return d


## The boxes of the ride's own track turned to r (DesignTool's way search),
## from its pieces as they stand: whole tiles and quarter turns, so exact.
func _relative_boxes(r: int) -> PackedInt32Array:
	if _boxes_by_rot.has(r):
		return _boxes_by_rot[r]
	var out: PackedInt32Array = PackedInt32Array()
	var ride: Ride = _ride()
	if ride == null or ride.track == null:
		_boxes_by_rot[r] = out
		return out
	var t: TrackRide = ride.track
	var turn: int = posmod(r - t.station_dir, 4)
	_station_rises = PackedInt32Array()
	for st: int in park().rides.station_count(ride):
		_station_rises.append(t.station_ground(st) - t.station_z)
	for seg: TrackSegment in t.segments:
		for box: Array in seg.boxes:
			var v: Vector2i = TrackDesign.turn(Vector2i(int(box[0]), int(box[1])) - t.station_tile, turn)
			out.append(v.x)
			out.append(v.y)
			out.append(int(box[2]) - t.station_z)
			out.append(int(box[3]) - t.station_z)
			out.append(int(box[4]) - t.station_z)
	_boxes_by_rot[r] = out
	return out


## The corner a flat ride's command names, for the ghost's anchor s at turn r.
func _corner_of(s: Vector2i, r: int) -> Vector2i:
	return design.footprint(s, r).position


func _check_at(p: Park, s: Vector2i, z: int, r: int) -> CommandResult:
	checks_run += 1
	var t0: int = Time.get_ticks_usec()
	var res: CommandResult = _check_now(p, s, z, r)
	_last_check_us = Time.get_ticks_usec() - t0
	return res


func _check_now(p: Park, s: Vector2i, z: int, r: int) -> CommandResult:
	var ride: Ride = _ride()
	if ride == null:
		return CommandResult.failure("unknown_id")
	if ride.track == null:
		var corner: Vector2i = _corner_of(s, r)
		return p.check(RideMove.ride_move(ride_id, corner.x, corner.y, -1, r))
	var plan: Dictionary = RideMove.plan_move(p, RideMove.ride_move(ride_id, s.x, s.y, z, r))
	var res: CommandResult = plan["result"]
	if res.ok and plan.get("segs") is Array:
		_plan_key = [s, z, r]
		_plan_segs = plan["segs"]
	return res


func command() -> Dictionary:
	var r: Ride = _ride()
	var s: Vector2i = station_tile()
	if r != null and r.track == null:
		var corner: Vector2i = _corner_of(s, rot)
		return RideMove.ride_move(ride_id, corner.x, corner.y, -1, rot)
	return RideMove.ride_move(ride_id, s.x, s.y, platform_z(), rot)


func can_lift() -> bool:
	var r: Ride = _ride()
	return r != null and r.track != null


func _lift_by(delta: int) -> bool:
	if not can_lift():
		return false
	return super._lift_by(delta)


## Platform height: a flat ride stands on the ground.
func platform_z() -> int:
	if not can_lift():
		var p: Park = park()
		var c: Vector2i = _corner_of(station_tile(), rot) if design != null else Vector2i.ZERO
		return p.world.tile_low(c) if p != null and p.world.in_map(c) else 0
	return super.platform_z()


# Input ------------------------------------------------------------------------

func tap(at: Vector2) -> void:
	if waiting or design == null:
		return
	super.tap(at)


func rotate() -> void:
	if waiting or design == null:
		return
	super.rotate()


func move_height(delta: int) -> void:
	if waiting or design == null:
		return
	if not can_lift():
		say("A flat ride stands on the ground.")
		return
	super.move_height(delta)


## A drag only moves the ghost's tile: the check for it runs once in the frame
## (frame()), so a finger crossing several tiles in a frame costs one check.
func _move_to(at: Vector2) -> void:
	var t: Vector2i = tile_at(at)
	var p: Park = park()
	if p == null or not p.world.in_map(t) or t == _tile:
		return
	_tile = t
	if _moving:
		_check_due = true
		return
	_recheck()


func drag_end(at: Vector2) -> void:
	super.drag_end(at)
	if _check_due:
		_run_due_check()
	elif _ghost_due or _gates_left:
		_show(_ghost_ok if _ghost_due else _result != null and _result.ok)


func drag_cancel() -> void:
	_check_due = false
	super.drag_cancel()


func cancel() -> bool:
	if _moving:
		drag_cancel()
		return true
	if searching and _near:
		_stop_nearest()
		return true
	if from_builder and host != null:
		host.edit_track.call_deferred(ride_id, false)
		return true
	return false


func frame(now_ms: int) -> void:
	_now_ms = now_ms
	if _done:
		return
	if waiting:
		_poll_wait()
		return
	if not _still_there():
		return
	# One thing a frame: the pieces of the last check, then its ghost, then
	# the next check.
	if _ghost_due:
		var t0: int = Time.get_ticks_usec()
		if _moving and not _pieces_ready(_ghost_ok):
			_make_pieces()
		else:
			_show(_ghost_ok)
		if _moving:
			_count_drag(Time.get_ticks_usec() - t0)
		return
	if _check_due:
		_run_due_check()
		return
	super.frame(now_ms)


func _run_due_check() -> void:
	_check_due = false
	_frame_t0 = Time.get_ticks_usec()
	_last_check_us = 0
	_drag_check = _moving
	_recheck(not _moving)
	_drag_check = false
	var took: int = Time.get_ticks_usec() - _frame_t0
	if _moving:
		_count_drag(took)
		worst_check_us = maxi(worst_check_us, _last_check_us)
		worst_rest_us = maxi(worst_rest_us, took - _last_check_us)
	_frame_t0 = -1


func _count_drag(took: int) -> void:
	worst_drag_us = maxi(worst_drag_us, took)
	drag_frames += 1
	if took > OVER_US:
		drag_frames_over += 1


## The ride in hand is drawn as usual again.
func _unfaint() -> void:
	if host != null and host.view != null and host.view.faint_ride() == ride_id:
		host.view.set_ride_faint(0)


## Leaving without a move after the tool closed the ride, or after the player
## chose Close and move: it opens again as it was, or the player hears that it
## stays closed.
func _open_again() -> void:
	if not (_closed_it or reopen) or _done or host == null:
		return
	_closed_it = false
	reopen = false
	var r: Ride = _ride()
	var p: Park = park()
	if r == null or p == null or r.state != Ride.State.CLOSED:
		return
	var open: Dictionary = RideArea.ride_open(ride_id)
	if p.check(open).ok and host.run(open, "Open", ride_id, false).ok:
		return
	host.notice.emit("%s stays closed." % r.name, false)


func refresh() -> void:
	if _done:
		return
	if waiting:
		_poll_wait()
		return
	if _still_there() and not searching:
		_recheck()


func end() -> void:
	_open_again()
	_unfaint()
	super.end()
	design = null


# The card -----------------------------------------------------------------------

func _problem_text(p: Park, res: CommandResult) -> String:
	if res.error == "no_change":
		return START_WORDS
	var r: Ride = _ride()
	if res.error == "off_map":
		return edge_words(res, r != null and r.track != null)
	var base: String = ToolText.move_reason(p, res)
	var index: int = int(res.data.get("index", -1))
	if r == null or r.track == null or index < 0:
		return base
	return problem_words_with(res, base)


## Past the map's edge: the ghost's middle is where the finger is, so the part
## that is out is named (a coaster's station often lies far from its middle),
## and what to do. Pure.
static func edge_words(res: CommandResult, tracked: bool) -> String:
	var index: int = int(res.data.get("index", -1))
	var part: String = "Part of it"
	if tracked and index == 0:
		part = "Its station"
	elif tracked and index > 0:
		var piece: String = str(res.data.get("piece", ""))
		part = "Piece %d, %s," % [index, piece] if not piece.is_empty() else "Piece %d" % index
	return "%s would be past the edge of the map. Move it away from the edge." % part


## The refusal led by where it is, as a design's: "Station: ..." or
## "Piece 12, Left turn: ...". Pure.
static func problem_words_with(res: CommandResult, base: String) -> String:
	var index: int = int(res.data.get("index", -1))
	if index == 0:
		return "Station: %s" % base
	if index > 0:
		var piece: String = str(res.data.get("piece", ""))
		return "Piece %d, %s: %s" % [index, piece, base] if not piece.is_empty() else "Piece %d: %s" % [index, base]
	return base


## The card for a place that fits: what the move costs, the gates that stay
## behind, and whether the queue can be joined again from here.
func _compose(p: Park) -> void:
	var join: int = join_shown()
	_text = money_words(p, _result, maxi(join, 0))
	var off: Array = _result.data.get("gates_off", []) as Array
	if join >= 0:
		_text += " " + JOINED_AGAIN
	elif not off.is_empty():
		_text += " " + gates_off_words(off)
	elif _needs_join() and (_look_due_ms >= 0 or _lk_active):
		_text += " " + LOOKING_WAY
	elif _needs_join() and not _home.is_empty() and join_unsure:
		_text += " It may not join a path from here."
	if not _near_note.is_empty():
		_text = (_near_note + " " + _text).strip_edges()
	if r_is_tracked() and platform_z() > 0 and p.world.tile_low(station_tile()) != platform_z():
		_text += " Station at %d m." % platform_z()
	if not ToolText.clears(_result).is_empty():
		_text += " " + ToolText.clears(_result)


func r_is_tracked() -> bool:
	var r: Ride = _ride()
	return r != null and r.track != null


## Free, what it costs, or what comes back, with join (cents) for the queue
## and paths when the button includes them. Pure.
static func money_words(p: Park, res: CommandResult, join: int = 0) -> String:
	if p.finance == null or not p.finance.enabled:
		return "It fits here."
	var net: int = res.cost - res.refund + join
	if net > 0:
		return "Moving it costs %s." % ToolText.money(net)
	if net < 0:
		return "Free to move. %s comes back for shorter supports." % ToolText.money(-net)
	return "Free to move."


## The gates that do not fit at the new place, said by name. Pure.
static func gates_off_words(off: Array) -> String:
	var entrance: bool = false
	var exit: bool = false
	for item: Variant in off:
		if item is Dictionary and str((item as Dictionary).get("which", "")) == "exit":
			exit = true
		else:
			entrance = true
	if entrance and exit:
		return "Its entrance and exit don't fit here. Place them again after."
	return "Its %s doesn't fit here. Place it again after." % ("exit" if exit else "entrance")


## The button: "Move, $577" with the queue and paths when they are in the
## price, "Move, free", "Move, $40 back", or "Move" with money off. Pure.
static func move_label(p: Park, res: CommandResult, join: int) -> String:
	if p == null or res == null or not res.ok or p.finance == null or not p.finance.enabled:
		return "Move"
	var net: int = res.cost - res.refund + maxi(join, 0)
	if net > 0:
		return "Move, %s" % ToolText.money(net)
	if net < 0:
		return "Move, %s back" % ToolText.money(-net)
	return "Move, free"


## The queue and paths are in the price only where they will be joined at
## once: a whole ride with both gates, once the look found a way. A flat ride
## (no look), a ride in the making, a look still running or one that found
## no way: the move alone (ToolHost.JOIN_UNKNOWN), and the join waits as its
## own offer (the next step's Connect, or Connect for me). Pure.
func join_shown() -> int:
	if not _needs_join():
		return ToolHost.JOIN_UNKNOWN
	if _result != null and _result.ok and not (_result.data.get("gates_off", []) as Array).is_empty() and not _exact.has(_place_key()):
		return ToolHost.JOIN_UNKNOWN
	var j: int = super.join_shown()
	return j if j >= 0 or _exact.has(_place_key()) else ToolHost.JOIN_UNKNOWN


## True when the game's own plan can join the ride at a new place: complete,
## with both gates, and its look for a way on.
func _needs_join() -> bool:
	var r: Ride = _ride()
	if r == null or not look_for_join:
		return false
	if r.track != null and not r.track.is_circuit_complete():
		return false
	return r.entrance.x >= 0 and r.exit.x >= 0


func info() -> Dictionary:
	var out: Dictionary = super.info()
	out["label"] = move_label(park(), _result, join_shown()) if not waiting and design != null else "Move"
	out["cost"] = maxi(0, price_shown()) if not waiting and design != null else 0
	out["refund"] = 0
	if waiting or design == null:
		out["ok"] = false
		out["can_confirm"] = false
		out["can_rotate"] = false
		out["text"] = _text
		out["height"] = 0
	out.erase("extra_label")
	if _can_look_near():
		out["label"] = NEAREST
		out["can_confirm"] = true
	return out


# The ghost ----------------------------------------------------------------------

func _show(ok: bool) -> void:
	var t0: int = Time.get_ticks_usec()
	_show_now(ok)
	worst_show_us = maxi(worst_show_us, Time.get_ticks_usec() - t0)


func _part(name_text: String, t0: int) -> int:
	var now: int = Time.get_ticks_usec()
	show_parts[name_text] = maxi(int(show_parts.get(name_text, 0)), now - t0)
	return now


func _show_now(ok: bool) -> void:
	if host == null or host.view == null or design == null:
		return
	var tp: int = Time.get_ticks_usec()
	var r: Ride = _ride()
	if r == null:
		return
	var s: Vector2i = station_tile()
	var z: int = platform_z()
	if _drag_check:
		# The check used this frame: the ghost of this place comes next frame,
		# the old one faint until then.
		_ghost_due = true
		_ghost_ok = ok
		host.view.set_ghost_faint(true)
		return
	var segs: Array[TrackSegment] = []
	if r.track != null:
		if ok and _plan_key == [s, z, rot]:
			segs = _plan_segs
		elif _made_key == [s, z, rot]:
			segs = _made_segs
		else:
			segs = moved_pieces(r, s, z, rot)
	tp = _part("pieces", tp)
	_ghost_due = false
	host.view.clear_ghost()
	tp = _part("clear", tp)
	# The ride itself stays where it is, drawn faint (set_ride_faint).
	if r.track != null:
		host.view.show_ghost_track(segs, ok, r.def)
		tp = _part("track", tp)
	else:
		var corner: Vector2i = _corner_of(s, rot)
		var probe: Ride = Ride.new()
		probe.id = r.id
		probe.def = r.def
		probe.rot = rot
		probe.tile = corner
		probe.base_z = z
		var c: Vector3 = RideViewScript.ride_center(probe)
		host.view.show_ghost_model(r.def.model, RideViewScript.ride_params(r), Transform3D(Basis(Vector3.UP, SceneryViewScript.rot_yaw(rot)), c), ok, r.paint)
	var off: Array = _result.data.get("gates_off", []) as Array if _result != null and _result.ok else []
	var at: Vector2i = s if r.track != null else _corner_of(s, rot)
	_gates_left = _moving
	for g: Dictionary in gate_places(park(), r, at, z, rot) if not _moving else [] as Array[Dictionary]:
		var gone: bool = false
		for item: Variant in off:
			if item is Dictionary and str((item as Dictionary).get("which", "")) == str(g["which"]) and int((item as Dictionary).get("station", 0)) == int(g["station"]):
				gone = true
		var tile: Vector2i = g["tile"]
		var pos: Vector3 = Vector3((tile.x + 0.5) * World.TILE, float(int(g["level"])), (tile.y + 0.5) * World.TILE)
		host.view.show_ghost_gate(pos, int(g["dir"]), str(g["which"]) == "exit", ok and not gone, str(r.def.model_params.get("gate_look", "")))
	tp = _part("gates", tp)
	host.mark_trees(_result)
	if not ok:
		var spot: Vector2i = _problem_tile()
		if spot.x >= 0:
			host.view.show_build_ring(tile_center(spot), true)
	_part("marks", tp)


## True when the ghost of the place last checked has its pieces: from the
## check when it fits, or made already.
func _pieces_ready(ok: bool) -> bool:
	var r: Ride = _ride()
	if r == null or r.track == null or design == null:
		return true
	var key: Array = [station_tile(), platform_z(), rot]
	return (ok and _plan_key == key) or _made_key == key


func _make_pieces() -> void:
	var r: Ride = _ride()
	if r == null or r.track == null:
		return
	var s: Vector2i = station_tile()
	var z: int = platform_z()
	_made_segs = moved_pieces(r, s, z, rot)
	_made_key = [s, z, rot]


## The ride's pieces as they would stand with the ghost's anchor at s, the
## platform at z, facing r (RideMove.moved_segment). Pure.
func moved_pieces(r: Ride, s: Vector2i, z: int, rr: int) -> Array[TrackSegment]:
	var out: Array[TrackSegment] = []
	var t: TrackRide = r.track
	var turn: int = posmod(rr - t.station_dir, 4)
	for i: int in t.segments.size():
		var made: TrackSegment = RideMove.moved_segment(t, i, s, turn, z - t.station_z)
		if made != null:
			out.append(made)
	ghosts_made += 1
	return out


## Where each gate of the ride would stand with the ride moved to at (the
## command's x and y: a tracked ride's first station tile, a flat ride's
## corner), z and rr: {which, station, tile, dir, level}, as RideMove takes
## them along. Pure.
static func gate_places(p: Park, r: Ride, at: Vector2i, z: int, rr: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if r.track != null:
		var t: TrackRide = r.track
		var turn: int = posmod(rr - t.station_dir, 4)
		for st: int in p.rides.station_count(r):
			for which: String in RideMove.GATES:
				var tile: Vector2i = RideArea._gate(r, which, st)
				if tile.x < 0:
					continue
				out.append({"which": which, "station": st, "tile": at + TrackDesign.turn(tile - t.station_tile, turn),
					"dir": posmod(RideArea._gate_dir(r, which, st) + turn, 4), "level": t.station_ground(st) + z - t.station_z})
		return out
	var turns: int = posmod(rr - r.rot, 4)
	var size: Vector2i = r.def.footprint if r.rot % 2 == 0 else Vector2i(r.def.footprint.y, r.def.footprint.x)
	for which2: String in RideMove.GATES:
		var gt: Vector2i = RideArea._gate(r, which2, 0)
		if gt.x < 0:
			continue
		out.append({"which": which2, "station": 0, "tile": at + RideMove.flat_turn(gt - r.tile, size, turns),
			"dir": posmod(RideArea._gate_dir(r, which2, 0) - turns, 4), "level": z})
	return out


# Move -----------------------------------------------------------------------------

func confirm() -> void:
	if _done or waiting or design == null or _tile.x < 0:
		return
	if _check_due:
		_run_due_check()
	if _guard_until_ms >= 0 and _now_ms < _guard_until_ms:
		return
	if _result == null or not _result.ok:
		if _can_look_near():
			nearest()
			return
		say(_text)
		return
	var r: Ride = _ride()
	if r == null:
		_gone()
		return
	var name_now: String = r.name
	var shown: int = price_shown()
	var join_was: int = join_shown()
	var cash_before: int = park().finance.cash
	var out: Dictionary = host.run_joined(command(), "Move %s" % name_now, ride_id, join_was, _result.cost - _result.refund)
	var done: CommandResult = out["result"]
	if not done.ok:
		return
	if bool(out["dearer"]):
		_recheck()
		say(dearer_words(park(), "Move", shown, price_shown()))
		return
	if bool(out["back"]):
		# The queue and paths did not cost what the button showed: nothing
		# moved, and the button shows the true price now.
		_exact[_place_key()] = int(out["join"])
		_compose(park())
		say(reprice_words(park(), "Move", shown, price_shown(), int(out["join"])))
		changed.emit()
		return
	_done = true
	_unfaint()
	var off: Array = done.data.get("gates_off", []) as Array
	var p: Park = park()
	var line: String = "Moved %s." % name_now
	var linked: bool = r.entrance.x >= 0 and r.exit.x >= 0 and RideLink.problem(p, r).is_empty()
	if linked:
		line += " Its queue is joined again."
		var spent: int = cash_before - p.finance.cash
		if bool(out["joined"]) and spent < shown and p.finance != null and p.finance.enabled:
			line += " " + less_words(spent)
		if reopen or _closed_it:
			line += " " + _open_after_move(r)
	elif host.joining(ride_id):
		# The join the button showed comes by itself once its plan is there (ToolHost._finish_join).
		line += " " + JOINING
		if reopen or _closed_it:
			host.reopen_after_join(ride_id)
	else:
		line += " " + connect_words(p, host.plan_connect(ride_id), off, not from_builder)
	_closed_it = false
	say(line, true)
	moved.emit(ride_id)
	if from_builder:
		host.edit_track.call_deferred(ride_id)
	else:
		host.close_tool.call_deferred()
		if not linked:
			# The Connect card, with its price and Connect for me (or Connect
			# and open), as after placing a ride.
			host.offer_queue.call_deferred(ride_id)


## After a move that left the queue joined: the ride that was open before
## opens again, or the words say it stays closed and what opens it.
func _open_after_move(r: Ride) -> String:
	var p: Park = park()
	var open: Dictionary = RideArea.ride_open(r.id)
	var can: CommandResult = p.check(open)
	if can.ok and host.run(open, "Open", r.id, false).ok:
		# Its Undo closes it first, then moves it back (ToolHost.undo).
		host.mark_reopened(r.id)
		return "It is open again."
	return closed_words(p, can)


## One sentence: the ride stays closed, and what to do to open it. Pure.
static func closed_words(p: Park, why: CommandResult) -> String:
	if why == null or why.ok:
		return "It stays closed. Tap Open on its page."
	if why.error == "needs_test":
		return "It stays closed until it passes a test. Tap Test on its page."
	var reason: String = ToolText.reason(p, why).strip_edges()
	if reason.is_empty():
		return "It stays closed. Tap Open on its page."
	if not reason.ends_with("."):
		reason += "."
	return "It stays closed: %s Then tap Open on its page." % reason


## After a move that left the queue not joined: what Connect for me does and
## its price, from the game's own plan (ToolHost.plan_connect), or why it
## can't, with the gates that did not come along. Pure.
## card: the Connect card follows these words.
## After a move whose join the button showed is still being looked for.
const JOINING: String = "Connecting its queue to the paths..."


static func connect_words(p: Park, plan: Dictionary, off: Array, card: bool = true) -> String:
	# The plan may still be looking (RideLink): no price yet, and nothing
	# about the way, which may well be there.
	if bool(plan.get("looking", false)):
		return LOOKING_PATH if card else LOOKING_PAGE
	if bool(plan.get("ok", false)) and not (plan.get("commands", []) as Array).is_empty():
		var cost: int = int(plan.get("cost", 0))
		var priced: bool = p.finance != null and p.finance.enabled and cost > 0
		if priced and not p.finance.can_pay(cost):
			return "Its queue isn't joined. Joining it costs %s, more than the park has." % ToolText.money(cost)
		var what: String = "puts back its entrance and exit and joins them" if not off.is_empty() else "joins its queue"
		return "Connect for me %s%s." % [what, " for %s" % ToolText.money(cost) if priced else ""]
	if not off.is_empty():
		return gates_off_words(off)
	return "Its queue isn't joined to a path."


# Nearest place --------------------------------------------------------------------

## True where the ghost does not fit for a reason another place could mend,
## and the look from here has not come back empty already.
func _can_look_near() -> bool:
	return (not _done and not waiting and design != null and not searching and not _moving and _tile.x >= 0
		and _result != null and not _result.ok and not NOT_PLACE.has(_result.error) and _place_key() != _near_failed)


## Nearest place: the look for the nearest spot that fits, within MOVE_NEAR
## tiles of the ghost, every spot and turn in order of distance (DesignTool's
## search after a refused tap). A tap or Cancel while it runs stops it.
func nearest() -> void:
	if not _can_look_near():
		return
	var r: Ride = _ride()
	max_checks = FLAT_CHECKS if r != null and r.track == null else TRACK_CHECKS
	near_search = true
	_look_near()
	near_search = false


func _near_done() -> void:
	super._near_done()
	# _recheck() has used up _found: the ghost fits now only where it landed.
	if _result != null and _result.ok:
		_guard_until_ms = _now_ms + NEAREST_GUARD_MS
	else:
		_near_failed = _place_key()


## Cancel while Nearest place looks: the ghost stays where it was.
func _stop_nearest() -> void:
	searching = false
	_near = false
	_stage = Stage.DONE
	_found = {}
	rot = int(_near_saved["rot"])
	lift = int(_near_saved["lift"])
	_tile = _near_saved["tile"]
	no_room = bool(_near_saved["no_room"])
	_apply_held()
	_recheck()
	if host != null:
		host.info_changed.emit()
