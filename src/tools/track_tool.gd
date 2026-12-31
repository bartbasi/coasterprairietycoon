# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackTool
extends ParkTool
## The track builder's selection and actions (UX 4). The builder panel reads
## and calls this. It never touches the park itself: it checks through
## Park.check() and builds through host.run(), which calls Park.execute().
##
## The signal `changed` is inherited from ParkTool: it fires whenever the
## selection, the ghost, the readout or the options may have changed.
##
## For the panel:
## - Hold to repeat on Build: call build() on press, then every 250 ms after
##   the first 400 ms call can_repeat() and stop when it is false, else build().
##   Demolish last repeats the same way with no extra check.
## - context_label() and context_action() drive the one context button.
## - build_label() is the Build button's text.
## - demolish_warning() is not empty once per session for an opened ride: show
##   the card, and on Demolish set demolish_confirmed = true, then demolish_last().

const SIZES: PackedStringArray = ["tight", "small", "medium", "large"]
const STATION_MIN: int = 2
const STATION_MAX: int = 12
const STATION_START: int = 6
## How far from the view's middle the first station spot may be, in tiles.
const STATION_SEARCH: int = 16
## Height kept clear above a station tile when looking for its first spot.
const STATION_CLEARANCE: int = 4
## Months of the ledger summed for the ride's total cost.
const SPENT_MONTHS: int = 60
## Info strip warning when the next piece comes this close to the height limit.
const NEAR_LIMIT_M: int = 4
## The warning while the next piece goes wholly under the ground (UX 4.9).
const TUNNEL_WARNING: String = "Tunnel: costs more underground."
## Above these the ratings call the ride too intense (RATINGS X03 and X01), so
## the strip warns before the piece is built.
const MAX_G_LAT: float = 1.4
const MAX_G_VERT: float = 4.5

var ride_id: int = 0
## True while the station is still being placed.
var placing_station: bool = false
## The kept selection, shaped like TrackBuilder.target().
var selection: Dictionary = {}
var at_front: bool = true

## The coaster type being built.
var def_id: String = ""
## Bank follows turn (UX 4.4, a setting, on by default).
var bank_follows_turn: bool = true
## Open after test (UX 4.20), off by default.
var open_after_test: bool = false
var demolish_confirmed: bool = false
## Built piece the player tapped for the piece popover (UX 4.18), -1 for none.
var selected_segment: int = -1
## Cut out (UX 4.18): the player picks a first and a last piece, sees the span
## and its refund, then Cut out takes it away as one command and one undo.
var _cut_mode: bool = false
var _cut_from: int = -1
var _cut_to: int = -1
var _cut_result: CommandResult = null
var _cut_text: String = ""
## True when the strip's cut words are a refusal, not a prompt.
var _cut_bad: bool = false
## The strip's words while the track has a gap, set by a cut.
var _gap_words: String = ""
## Swapped by tests.
var queries: TrackQueries = TrackQueries.new()
## Entrance and exit placement once the circuit is closed (UX 4.19).
var gates: GateTool

# Station placement.
var _station_center: Vector2i = Vector2i(-1, -1)
var _station_dir: int = 1
var _station_raise: int = 0
var _station_length: int = STATION_START
## The amber line for a station ghost that fits but that no way back can
## reach (station_warning), and the ghost and land it was worked out for:
## it is worked out again only when the ghost moves, turns, changes length
## or height, or the ground under it changes.
var _walled_key: Array = []
var _walled_text: String = ""
## A ghost whose line waits for the finger to rest (its key, as _walled_key),
## and when it last moved, on the UI clock. A dragging finger moves the ghost
## several times a second, and TrackCloser.station_walled takes up to about
## 4 ms on the PC (a 49 piece type, every piece researched, boxed in on the
## hills of Cinderpeak Caldera): during a drag the line is worked out only
## once the ghost rests for WALLED_REST_MS or the finger lets go. A tap, a
## turn or a button works it out at once.
var _walled_wait: Array = []
var _walled_moved_ms: int = 0
var _dragging: bool = false
const WALLED_REST_MS: int = 250
## When the first spot that fits would warn (station_warning), the station's
## first spot looks on at the next SPOT_LOOKS places and headings, nearest
## first, and asks the ghost about up to SPOT_TRIES more that fit, before it
## keeps the first. A look is a few reads of the search's notes (_spot_note);
## an asking takes about 1 ms on the PC, 18 ms at the most seen
## (TrackCloser.station_walled). The first spot's own asking costs nothing
## extra: the ghost needs it anyway, and keeps it. Tries 0 take the first spot
## that fits, warned or not (benches).
const SPOT_TRIES: int = 2
const SPOT_LOOKS: int = 6
var _spot_tries: int = SPOT_TRIES
var _spot_looks: int = SPOT_LOOKS
## The spots the last search for a first spot asked the ghost about, and the
## microseconds it took after the first that warned, by the UI clock (benches).
var _spot_judged: int = 0
var _spot_extra_us: int = 0

# The ghost.
var _ghost_cmd: Dictionary = {}
var _ghost_result: CommandResult
var _ghost_segments: Array[TrackSegment] = []
## TrackBuilder.estimate() for the ghost piece, or {} when there is none.
var _estimate: Dictionary = {}
## ghost_feel, kept for the track and the ghost it was worked out for, and
## the copy of the track with the chain on it was guessed on, if any.
var _feel_key: Array = []
var _feel: Dictionary = {}
var _feel_copy: TrackRide = null
## lean_hint, kept under the same key as ghost_feel: the panel asks for it
## several times a refresh.
var _lean_key: Array = []
var _lean: Dictionary = {}
var _reason: String = ""
## One line about an automatic change, such as "Lift off: the track goes down here."
var _note: String = ""
## "Heading for" (UX 4.10): words for the intensity a coaster is heading for,
## in hundredths, from the top of each band.
const HEAD_WORDS: Array = [[300, "gentle"], [500, "lively"], [650, "thrilling"], [800, "a bit wild"], [950, "wild"], [100000, "too wild"]]
## ...and for the share of guests it suits, from the bottom of each band.
const SUITS_WORDS: Array = [[90, "nearly all"], [65, "most"], [40, "about half"], [20, "some"], [0, "few"]]
## Below this share the line adds what would suit more guests.
const SUITS_TIP_BELOW: int = 50
## The strip, when the way home turns or dips too hard for the train's speed.
const ROUTE_SHARP: String = "This way home turns too sharply. Guests won't ride it."
const ROUTE_STALL: String = "The train may not make it over this way home."
const ROUTE_DIP: String = "This way home dips too hard. Guests won't ride it."
## ...and when the train stops on a climb before it: the piece where the climb
## starts, and what to do once the way is built.
const ROUTE_LIFT: String = "The train stops on the climb at piece %d. Build this way home, then %s."
## The strip, when the chain stops while the track still climbs.
const LIFT_SHORT: String = "Keep the lift on until the top."
## The ghost goes down so low that no way to flat fits above the ground after
## it (UX 4.9): the dead end is told before it is built.
const TOO_LOW: String = "Too low to level out after this piece. Pick Flat now."
## Places the stall warning was said already ("ride:segment").
var _stall_said: Dictionary[String, bool] = {}
## The hold on Build is told once a run, after the third tap in a row on the
## same selection, and never to a player who held it already (UX 4.12).
static var hold_told: bool = false
const HOLD_TIP: String = "Tip: hold Build to lay several pieces."
## Builds closer than this are a held Build repeating (it repeats after 400
## ms, then every 250), or a player fast enough not to need the tip. Only
## builds at least TAP_GAP_MS apart count as separate taps.
const HOLD_GAP_MS: int = 450
const TAP_GAP_MS: int = 600
var _row_taps: int = 0
var _row_last_ms: int = -1
var _row_selection: Dictionary = {}
var _before_element: Dictionary = {}
var _last_was_element: bool = false

# Finish it for me (UX 4.16).
## The style asked for. Every tap on the button starts at Simple and it is never
## remembered as anything else.
var finish_style: int = TrackFinisher.Style.SIMPLE
## Which finish of the style: 0 the best, "Another one" steps it (Gentle and Wild).
var finish_variant: int = 0
## The chips show from the tap until the player cancels, builds, or changes the
## track: while the search runs, with a route, and after a search found no way.
var _finish_open: bool = false
## The track key of a search that found nothing, and the words for it.
var _finish_failed_key: Array = []
var _finish_words: String = ""
var _finisher: TrackFinisher = null
## Tests: makes the finisher, called with park, ride id, style and variant.
var finisher_factory: Callable = Callable()
## What the last finish found: pieces to lay, pieces to take off first, the guess.
var _finish_pieces: int = 0
var _finish_take_off: int = 0
var _finish_guess: Dictionary = {}
## What the finish adds besides the pieces, for the strip (TrackFinisher.adds):
## the new chain pieces as the player counts them, the brakes, and the change
## of the launch speed in m/s.
var _finish_chain: PackedInt32Array = PackedInt32Array()
var _finish_brakes: int = 0
var _finish_trims: PackedInt32Array = PackedInt32Array()
var _finish_launch: float = 0.0
var _finish_under: int = 0
## True when the finish on screen is Simple's, because a Gentle or Wild one found
## no room (TrackFinisher.plain). The style asked for stays in finish_style.
var _finish_plain: bool = false
## Why it is plain (TrackFinisher.plain_why): "wild_enough", "not_found" or "".
var _finish_plain_why: String = ""
## True when the finisher says the finish on screen has no other one after it.
var _finish_no_more: bool = false
## The keys of the finishes "Another one" has gone through, in the style now
## chosen, for this track at this end (TrackFinisher.shown). Never Simple's, and
## empty again when the style changes, the track changes or the strip closes.
## The button that starts Finish it for me turns into Cancel under the same
## finger. Its Cancel is ignored for this long after that tap (the tools' clock,
## never the sim's). Back and Close work at once.
const CANCEL_GRACE_MS: int = 400
var _finish_tap_ms: int = -1000000
var _shown_keys: Array = []
var _shown_for: Array = []
## Simple's finish of this track, kept from the Simple search (TrackFinisher.
## base_out) and handed to every Gentle or Wild search and "Another one", so
## the finisher does not look for Simple's way again. For this track and end
## only (_base_for). A change of style keeps it.
var _base: Dictionary = {}
var _base_for: Array = []
## The styles that can not be done for the track as it is (_barred_for), as
## the searches already run found: style -> why, "no_way" (Simple's search
## found no way back, and every style starts from Simple's finish),
## "not_found" (the style's own search found none of its own) or
## "wild_enough" (Simple's is already as wild as guests can take). The
## track's next change forgets them (barred_styles).
var _barred: Dictionary = {}
var _barred_for: Array = []
## What each style's finish found for this track is worth, for the chips: {style:
## {"pieces", "price" (what Build charges, cents), "excitement" (hundredths, -1 when
## not guessed), "money"}}. Kept when a search ends with a finish of its own; they
## stand for the same key as _barred (finish_state "facts"). No search is made for them.
var _facts: Dictionary = {}
var _facts_for: Array = []
var _route_mode: bool = false
var _route_cmd: Dictionary = {}
var _route_key: Array = []
## The judged route (TrackQueries.route_estimate) and the route it is for: a
## refresh in route mode reads it again instead of walking the train again.
var _route_est: Dictionary = {}
var _route_est_for: Array = []
## Tests and the screenshot scenes: run the closing search inside the tap
## instead of after one drawn frame.
var search_at_once: bool = false
## A closing search is waiting for its frame (see close_circuit).
var _searching: bool = false
var _search_wait: int = 0
var _search_key: Array = []
## What a style that fails is barred for (_bar_key), taken when the search began,
## so ground, land or research that change during a search do not leave a stale
## grey chip. Empty: _bar_key(_search_key) is taken when a style is barred.
var _search_bar_key: Array = []
## True for a search the player asked for again (another style): the route found
## earlier for this track does not stand in for it.
var _redo: bool = false
## The track key of the last closing search that found no way back, so the
## context button can offer the stall repair for exactly that track.
var _no_route_key: Array = []
## What context_quiet() last worked out, and for which track and world.
var _quiet_key: Array = []
var _quiet: bool = false
## What bare_station_words() last worked out, and for which track, world
## and undo step.
var _bare_key: Array = []
var _bare_words: String = ""
## The rough spots of the last test (TrackArea.sore_spots), worked out a few
## ticks a frame, and which one the player is looking at (UX 4.20).
const SORE_TICKS: int = 240
var _sore: Array[Dictionary] = []
var _sore_key: Array = []
var _sore_at: int = -1
var _short: Dictionary = {}
var _short_key: Array = []
## The park the finisher that runs a share of each frame reads (see _search_slice).
var _closer_park: Park = null
## Why the last search found no way back ("low", "dead_end" and the like),
## for the words; "" when it found one.
var _search_why: String = ""
## The closing search's share of a frame, in microseconds. It runs a few
## nodes at a time (TrackCloser.STEP) until the share is used, so the frame
## stays short on a phone too. The route does not depend on the share.
const SEARCH_SHARE_US: int = 8000
## A search that is still going after SEARCH_QUICK_MS (by the UI clock) takes
## SEARCH_LATE_US a frame: the player is waiting for it, and 30 frames a second
## are fine for that. Short searches stay smooth. The route does not depend on
## either share.
const SEARCH_QUICK_MS: int = 300
const SEARCH_LATE_US: int = 22000
## The UI clock when the search began.
var _search_began_ms: int = 0


func tool_name() -> String:
	return "track"


func begin() -> void:
	_dragging = false
	if ride_id == 0:
		placing_station = true
		_station_dir = _screen_long_axis_dir()
		_station_center = _find_station_spot()
	else:
		placing_station = false
		if selection.is_empty():
			selection = _default_selection()
	if host != null:
		host.zoom_at_least(40.0)
		host.follow = true
	refresh()
	_follow_build_point(true)


func end() -> void:
	_searching = false
	_finisher = null
	if host != null and host.view != null:
		host.view.show_piece(0, -1)
	super.end()
	if gates != null:
		gates = null


func wants_drag(at: Vector2) -> bool:
	if not placing_station:
		return false
	var t: Vector2i = tile_at(at)
	for s: Vector2i in station_tiles():
		if absi(s.x - t.x) <= 1 and absi(s.y - t.y) <= 1:
			return true
	return false


func tap(at: Vector2) -> void:
	if placing_station:
		var t: Vector2i = _station_tile(at)
		if park().world.in_map(t):
			_station_center = t
			refresh()
		return
	var hit: Dictionary = {}
	if _cut_mode:
		# Cut out comes before the entrance and exit spots: a tap picks track.
		hit = pick(at)
		if str(hit.get("kind", "")) == "track" and int(hit.get("id", 0)) == ride_id:
			cut_tap(int(hit.get("segment", -1)))
		return
	if gates != null and gates.pending():
		gates.tap(at)
		return
	hit = pick(at)
	if str(hit.get("kind", "")) == "track" and int(hit.get("id", 0)) == ride_id:
		selected_segment = int(hit.get("segment", -1))
		changed.emit()
		return
	# A stray tap never leaves the builder (UX 4.6).


func long_press(at: Vector2) -> void:
	var hit: Dictionary = pick(at)
	var kind: String = str(hit.get("kind", ""))
	if kind.is_empty():
		return
	var p: Park = park()
	var name: String = kind
	match kind:
		"ride", "track":
			var r: Ride = p.rides.ride(int(hit.get("id", 0)))
			name = r.name if r != null else "a ride"
		"stall":
			var s: Stall = p.stalls.stall(int(hit.get("id", 0)))
			name = s.name if s != null else "a stall"
	say(name.capitalize() if name == kind else name)


func drag_start(at: Vector2) -> void:
	drag_move(at)


func drag_move(at: Vector2) -> void:
	if placing_station:
		var t: Vector2i = _station_tile(at)
		if park().world.in_map(t) and t != _station_center:
			_dragging = true
			_station_center = t
			refresh()


func drag_end(_at: Vector2) -> void:
	_end_drag()


func drag_cancel() -> void:
	_end_drag()


## The finger let go: the station ghost's line is worked out where it stopped.
func _end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	if placing_station and not _walled_wait.is_empty() and _ghost_result != null and _ghost_result.ok:
		_work_walled()
		changed.emit()


## The tile under the finger for the station. Below the ground, seen through
## the Underground view, it is found at the station's floor.
func _station_tile(at: Vector2) -> Vector2i:
	if host != null and host.build_point_below() and not _ghost_cmd.is_empty():
		return tile_at_height(at, float(int(_ghost_cmd.get("z", 0))))
	return tile_at(at)


func rotate() -> void:
	if placing_station:
		_station_dir = (_station_dir + 1) % 4
		refresh()


func confirm() -> void:
	if _cut_mode:
		cut_out()
		return
	build()


## Leaves the builder: false, so the host closes the tool.
func cancel() -> bool:
	if _cut_mode:
		# Back or Cancel leaves Cut out with nothing changed.
		_leave_cut()
		refresh()
		return true
	if _searching:
		_drop_search()
		refresh()
		return true
	if _route_mode:
		_route_mode = false
		_finish_open = false
		_forget_base()
		refresh()
		return true
	if _finish_open:
		# The chips after a search that found nothing: Back puts them away.
		_finish_open = false
		_finish_words = ""
		_forget_base()
		refresh()
		return true
	if selected_segment >= 0:
		selected_segment = -1
		changed.emit()
		return true
	return false


func info() -> Dictionary:
	var r: Dictionary = readout()
	return {
		"ok": r["ok"], "cost": r["cost"], "refund": int(r.get("refund", 0)), "text": r["line1"],
		"can_confirm": cut_ready() if _cut_mode else r["ok"], "can_rotate": placing_station, "label": build_label(),
	}


## One control: key is "turn", "slope", "bank", "size", "element",
## "modifier" or "brake_speed".
func select(key: String, value: Variant) -> void:
	if placing_station:
		_select_station(key, value)
		return
	if selection.is_empty():
		selection = _default_selection()
	_route_mode = false
	_searching = false
	_note = ""
	match key:
		"turn":
			var turn: int = clampi(int(value), -1, 1)
			if turn != 0 and turn == int(selection["turn"]):
				selection["size"] = _next_size(str(selection["size"]))
			else:
				selection["turn"] = turn
				if bank_follows_turn:
					if turn == 0:
						selection["bank"] = 0
					elif _allowed("banks", 1):
						selection["bank"] = turn
				if turn != 0:
					_suit_speed()
		"slope":
			var slope: int = clampi(int(value), -3, 3)
			var cur: int = int(selection["slope"])
			if absi(slope) == 2 and cur == slope:
				if _allowed("slopes", slope + signi(slope)):
					slope += signi(slope)
				else:
					var why: String = slope_reason(slope + signi(slope))
					if not why.is_empty():
						say(why)
			selection["slope"] = slope
			_lift_for_climb()
		"bank":
			var bank: int = clampi(int(value), -2, 2)
			var cur_bank: int = int(selection["bank"])
			if absi(bank) == 1 and cur_bank == bank and _allowed("banks", 2):
				bank *= 2
			selection["bank"] = bank
		"size":
			selection["size"] = str(value)
		"element":
			var element: String = str(value)
			if element.is_empty() or element == str(selection["element"]):
				if not _before_element.is_empty():
					selection = _before_element.duplicate()
				selection["element"] = ""
				_before_element = {}
			else:
				if str(selection["element"]).is_empty():
					_before_element = selection.duplicate()
				selection["element"] = element
				# Every element has a left and a right. Show the one the ghost
				# is, so Left or Right flips it (UX 4.14).
				if int(selection["turn"]) == 0:
					selection["turn"] = 1
		"modifier":
			var modifier: String = str(value)
			selection["modifier"] = "" if modifier == str(selection["modifier"]) else modifier
			# A lift needs a climb: asking for one on flat track picks Up too.
			# Not while the track still climbs: then the piece that levels out
			# takes the chain over the top (UX 4.15, "Keep the lift on").
			if str(selection["modifier"]) == "lift" and int(selection["slope"]) <= 0 and _allowed("slopes", 1) and str(selection["element"]).is_empty() and not _end_climbs():
				selection["slope"] = 1
				_note = "Lift on, and Up picked."
		"brake_speed":
			selection["brake_speed"] = clampi(int(value), 0, 300)
	if key == "turn" or key == "size":
		_fit_bank()
	refresh()


## One step up or down the slope ladder, for the R and F keys.
func step_slope(by: int) -> void:
	if placing_station:
		_select_station("slope", by)
		return
	if selection.is_empty():
		selection = _default_selection()
	var slope: int = clampi(int(selection["slope"]) + by, -3, 3)
	while absi(slope) == 3 and not _allowed("slopes", slope) and slope != 0:
		slope -= signi(slope)
	selection["slope"] = slope
	_lift_for_climb()
	_route_mode = false
	_searching = false
	refresh()


## Picking Up turns the chain lift on, with the first climbing piece
## included, on any ride that has one: always for boats and rafts, which
## climb only on the chain, and on the first climb of a coaster (no lift or
## launch on the track yet), the one a train leaving the station can never
## make on its own. The chip shows it on, and one tap takes it off.
func _lift_for_climb() -> void:
	if int(selection["slope"]) <= 0 or not str(selection["modifier"]).is_empty() or not str(selection["element"]).is_empty():
		return
	var d: RideDef = _shown_def()
	if d == null or not has_family("chain_lift"):
		return
	if str(d.track.get("drive", "")) == "current":
		selection["modifier"] = "lift"
		_note = "Lift on: %s climb only on the chain." % vehicles()
		return
	if str(d.track.get("drive", "")) != "" or not at_front or not _no_lift_yet():
		return
	selection["modifier"] = "lift"
	_note = "Lift on for the first climb. Tap Lift to take it off."


## True when the end being built still points up.
func _end_climbs() -> bool:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or ride.track.segments.is_empty():
		return false
	return int(ride.track.end_state(at_front).get("slope", 0)) > 0


## True when no piece of the track has a chain lift or a launch yet.
func _no_lift_yet() -> bool:
	var ride: Ride = _ride()
	if ride == null or ride.track == null:
		return false
	for seg: TrackSegment in ride.track.segments:
		if seg.flags & (TrackSegment.FLAG_LIFT | TrackSegment.FLAG_LAUNCH) != 0:
			return false
	return true


## TrackBuilder.options() for this ride and end.
func options() -> Dictionary:
	if ride_id == 0:
		return {}
	return queries.options(park(), ride_id, at_front)


## Builds the next piece. Returns false when nothing was built. Safe to call
## many times a second: it builds the ghost the last refresh() checked, and
## Park.execute() checks it again.
func build() -> bool:
	_last_was_element = false
	if placing_station:
		return _build_station()
	var ride: Ride = _ride()
	if ride == null or _searching:
		return false
	if _closed(ride):
		# With the circuit closed, Build places the suggested entrance or exit.
		if gates != null and gates.pending():
			var before: int = int(ride.entrance.x >= 0) + int(ride.exit.x >= 0)
			gates.confirm()
			return int(ride.entrance.x >= 0) + int(ride.exit.x >= 0) > before
		return false
	if _waits():
		return false
	if _ghost_cmd.is_empty() or _ghost_result == null or not _ghost_result.ok:
		say(_reason if not _reason.is_empty() else "Nothing to build here.")
		return false
	var was_route: bool = _route_mode
	var was_finish: bool = was_route and uses_finisher()
	# The element is used up only by its own piece. The pieces that lead up to
	# it (a lean change before a helix, a level out before a loop) leave it set.
	var was_element: bool = _ghost_is_element()
	var label: String = "%s, %s" % [ride.name if not ride.name.is_empty() else "Track", _piece_name(_ghost_cmd)]
	var had_gap: bool = ride.track != null and ride.track.loose_count > 0
	var result: CommandResult = host.run(_ghost_cmd, label, ride_id)
	if had_gap and not _gap_words.is_empty():
		_gap_words = GAP_WORDS
	if not result.ok:
		refresh()
		return false
	if was_route:
		_route_mode = false
		# Simple is chosen again the next time the finish opens, whatever was built.
		finish_style = TrackFinisher.Style.SIMPLE
		finish_variant = 0
		_finish_plain = false
		_finish_plain_why = ""
		_finish_no_more = false
		_forget_shown()
		_forget_base()
	if was_element:
		selection = _before_element.duplicate() if not _before_element.is_empty() else _default_selection()
		selection["element"] = ""
		_before_element = {}
		_last_was_element = true
	refresh()
	_follow_build_point(false)
	if _closed(ride):
		_start_gates()
		if gates != null and gates.pending():
			say("Circuit closed. Place the entrance and exit, then Test.", true)
		else:
			# The gap is joined: the entrance and exit still stand.
			say("Circuit closed. " + NEEDS_TEST, true)
		if was_finish:
			_fit_ride()
	elif not was_route and not was_element:
		_tell_hold()
	return true


## The panel says a Build came from a held button: the player knows the hold
## and is never told about it. The timing in _tell_hold is only a fallback for
## a panel that does not call this.
func note_held() -> void:
	hold_told = true


## Says HOLD_TIP once: on the third Build in a row with the same selection,
## when none of them came from a held button.
func _tell_hold() -> void:
	if hold_told or host == null:
		return
	var now: int = host.now_ms()
	var gap: int = now - _row_last_ms if _row_last_ms >= 0 else 1 << 30
	_row_last_ms = now
	if gap < HOLD_GAP_MS:
		hold_told = true
		return
	if gap < TAP_GAP_MS:
		return
	if selection != _row_selection:
		_row_selection = selection.duplicate()
		_row_taps = 0
	_row_taps += 1
	if _row_taps >= 3:
		hold_told = true
		say(HOLD_TIP, true)


## True when the ghost is the element piece itself, not a step toward it. A
## piece the catalog does not know counts as the element (stand-in queries).
func _ghost_is_element() -> bool:
	var element: String = str(selection.get("element", ""))
	if element.is_empty() or _route_mode:
		return false
	var piece: TrackPiece = TrackCatalog.piece(str(_ghost_cmd.get("piece", "")))
	return piece == null or piece.family == str(TrackBuilder.ELEMENT_FAMILY.get(element, element))


## True when a held Build may build another piece now (UX 4.12): stops before
## a refused piece, after an element, when the circuit closes, when cash runs
## short, and before a piece that rides too rough (rough_piece).
func can_repeat() -> bool:
	if placing_station or _last_was_element or _route_mode or _searching:
		return false
	if not str(selection.get("element", "")).is_empty():
		return false
	var ride: Ride = _ride()
	if ride == null or _closed(ride):
		return false
	# A held Build stops before a piece that leaves no room to level out, and
	# before one that rides too rough.
	if no_room_to_level() or rough_piece():
		return false
	return not _ghost_cmd.is_empty() and _ghost_result != null and _ghost_result.ok


func demolish_last() -> void:
	if placing_station or _ride() == null:
		return
	# Riders aboard: no question about the refund, only the wait.
	if _waits():
		return
	if not demolish_warning().is_empty():
		say(demolish_warning())
		return
	var ride: Ride = _ride()
	host.run(TrackArea.track_remove_last(ride_id, at_front), "%s, demolish piece" % ride.name, ride_id)
	refresh()
	_follow_build_point(false)


## Not empty when Demolish last needs the player's yes first (UX 4.13).
func demolish_warning() -> String:
	var ride: Ride = _ride()
	if ride == null or demolish_confirmed or ride.opened_tick < 0 or not waiting_words().is_empty():
		return ""
	return "Demolishing refunds 50%. Continue?"


## False while the track has a gap (UX 4.18): it is built on from the near
## end only, so the panel hides Switch end.
func can_switch_end() -> bool:
	var ride: Ride = _ride()
	return not placing_station and not _cut_mode and ride != null and ride.track != null and ride.track.loose_count == 0


func switch_end() -> void:
	if not can_switch_end():
		return
	at_front = not at_front
	_route_mode = false
	_searching = false
	refresh()
	_follow_build_point(true)


## True when Close circuit is worth offering. It does not search: that waits
## for the tap (see close_circuit).
func can_close() -> bool:
	var ride: Ride = _ride()
	if placing_station or ride == null or _closed(ride):
		return false
	# A shuttle never closes: it is finished (context action "finish").
	if ride.track != null and ride.track.shuttle():
		return false
	if uses_finisher() and queries.has_method(&"may_finish"):
		return queries.may_finish(park(), ride_id)
	return queries.may_close(park(), ride_id)


## True for a track the Finish it for me button and its three styles are for:
## not a shuttle (it is finished) and not a line (it keeps Close).
func uses_finisher() -> bool:
	var ride: Ride = _ride()
	return ride != null and ride.track != null and not ride.track.line and not ride.track.shuttle()


## Draws the finish on screen faint while another is looked for (on), or normal.
## The next show of the ghost is normal by itself; this is for the search that
## ends with the old finish staying, or with no ghost.
func _faint(on: bool) -> void:
	if host != null and host.view != null:
		host.view.set_ghost_faint(on)


## Forgets Simple's finish kept for the next searches.
func _forget_base() -> void:
	_base = {}
	_base_for = []


## Forgets the finishes "Another one" has shown.
func _forget_shown() -> void:
	_shown_keys = []
	_shown_for = []


## Stops a search that is running: nothing of it is kept, not even the finish that
## was on screen, and the chips go. Cancel and Back both end here.
func _drop_search() -> void:
	_searching = false
	_redo = false
	_finisher = null
	_closer_park = null
	_route_mode = false
	_finish_open = false
	_finish_words = ""
	_finish_plain = false
	_finish_plain_why = ""
	_finish_no_more = false
	_forget_shown()
	_forget_base()
	finish_style = TrackFinisher.Style.SIMPLE
	finish_variant = 0
	_faint(false)


## True while the style chips show (UX 4.16).
func finish_open() -> bool:
	var ride: Ride = _ride()
	return _finish_open and uses_finisher() and not placing_station and ride.track != null and not ride.track.is_circuit_complete()


## Looks for another style of finish at once: the old search is dropped and the
## old ghost stays until the new route is found. Simple, Gentle or Wild.
func choose_finish(style: int) -> void:
	if not finish_open() or _ride() == null:
		return
	if style < TrackFinisher.Style.SIMPLE or style > TrackFinisher.Style.WILD or not ToolText.finish_styles().has(style):
		return
	finish_style = style
	finish_variant = 0
	_forget_shown()
	_start_search()


## "Another one": the next finish of a Gentle or Wild style. Simple has only one.
func another_finish() -> void:
	# Not while a search runs: it would only start the search again.
	if not can_another() or _finish_no_more or _searching:
		return
	finish_variant += 1
	_start_search()


## True when Another one is offered: a Gentle or Wild finish is shown or being
## looked for.
func can_another() -> bool:
	return finish_open() and finish_style != TrackFinisher.Style.SIMPLE and (_route_mode or _searching) and not _finish_plain


## What the chips and the strip need to know about the finish.
func finish_state() -> Dictionary:
	return {
		"open": finish_open(), "style": finish_style, "variant": finish_variant, "searching": _searching,
		"found": _route_mode, "pieces": _finish_pieces, "take_off": _finish_take_off if _route_mode else 0,
		"guess": _finish_guess if _route_mode else {}, "another": can_another(),
		"plain": _finish_plain and _route_mode and not _searching, "plain_why": _finish_plain_why if _finish_plain and _route_mode and not _searching else "", "no_more": _finish_no_more and _route_mode and not _searching,
		"words": ToolText.finish_style_words(finish_style),
		"shown_words": ToolText.finish_style_words(TrackFinisher.Style.SIMPLE if _finish_plain and _route_mode and not _searching else finish_style),
		"shown_style": TrackFinisher.Style.SIMPLE if _finish_plain and _route_mode and not _searching else finish_style,
		"styles": ToolText.finish_styles(), "choice": ToolText.finish_has_choice(),
		"barred": barred_styles(), "facts": _facts_now(),
	}


## Looks for a way back to the station and shows it as one ghost; Build then
## builds it as one batch. Says so when there is none.
## A second call goes back to piece by piece (UX 4.16).
## The search can take a second on a phone, so the tap only asks for it: the
## strip says "Looking for a way back..." and the search runs in the next
## frame(), after that frame is drawn. More taps meanwhile are ignored. Set
## search_at_once, or call finish_search(), to run it at once.
func close_circuit() -> void:
	if _searching:
		return
	if _route_mode:
		_route_mode = false
		refresh()
		return
	if not can_close():
		refresh()
		return
	# Every tap starts at Simple, whatever was chosen last time.
	finish_style = TrackFinisher.Style.SIMPLE
	finish_variant = 0
	_forget_shown()
	_forget_base()
	_finish_tap_ms = host.now_ms() if host != null else 0
	_finish_open = true
	_start_search()


## Begins a search for the style and variant now chosen. The first frame after
## it draws "Looking for a way...", the next ones search a share each.
func _start_search() -> void:
	_searching = true
	_search_wait = 1
	_search_began_ms = host.now_ms() if host != null else 0
	_search_key = _track_key()
	_search_bar_key = _bar_key(_search_key)
	_search_why = ""
	_finish_words = ""
	_finish_failed_key = []
	_finish_plain = false
	_finish_plain_why = ""
	_finish_no_more = false
	_finisher = null
	_redo = true
	# The finish on screen is the old answer now: drawn faint until the new one shows.
	if _route_mode:
		_faint(true)
	if search_at_once:
		finish_search()
		return
	changed.emit()


## The oldest of the player's last pieces that a finish takes off first, the
## one the pin marks, or -1.
func take_off_mark() -> int:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or _finish_take_off <= 0:
		return -1
	var t: TrackRide = ride.track
	var n: int = _finish_take_off
	if at_front:
		return maxi(1, t.front_count - n + 1)
	return mini(t.segments.size() - 1, t.segments.size() - t.back_count + n - 1)


## The ghost of a finish: its pieces come off, its chain and launch speed
## change no shape, and what it builds is drawn, in the order of its batch
## (TrackBuilder.preview_finish). Pure.
func _finish_preview(command: Dictionary) -> Array[TrackSegment]:
	return TrackBuilder.preview_finish(park(), command)


## Reads what a finish adds from the finisher: the chain on new pieces only
## (one the track has already is not said), the brakes and the launch change.
## A finisher with no adds (a test double) is read from lifted and the route.
func _read_adds(finisher: TrackFinisher) -> void:
	var adds: Dictionary = finisher.adds
	var ride: Ride = _ride()
	var chain: PackedInt32Array = PackedInt32Array()
	var brakes: int = 0
	var trims: PackedInt32Array = PackedInt32Array()
	var launch: float = 0.0
	var under: int = 0
	if adds.is_empty():
		for k: int in finisher.lifted:
			chain.append(k + 1)
		for k: int in finisher.trimmed:
			trims.append(k + 1)
		for step: String in finisher.route:
			# "straight:brake" or "straight:brake:<tenths>" (a trim of its own speed).
			if step.get_slice(":", 1) == "brake":
				brakes += 1
	else:
		trims = adds.get("trims", PackedInt32Array())
		for n: int in adds.get("chain", PackedInt32Array()):
			var old: bool = false
			if ride != null and ride.track != null and n - 1 < ride.track.segments.size() and n - 1 < ride.track.front_count - finisher.take_off:
				old = (ride.track.segments[n - 1] as TrackSegment).flags & TrackSegment.FLAG_LIFT != 0
			if not old:
				chain.append(n)
		brakes = int(adds.get("brakes", 0))
		# The pieces under the ground come from the finisher when it counts them.
		var deep: Variant = adds.get("under", 0)
		if deep is int or deep is float:
			under = clampi(int(deep), 0, 100000)
		var want: float = float(adds.get("launch", 0.0))
		if want > 0.0 and ride != null and ride.track != null:
			launch = want - ride.track.launch_speed
	_finish_chain = chain
	_finish_brakes = brakes
	_finish_trims = trims
	_finish_launch = launch
	_finish_under = under


## True while a closing search waits for its frame.
func is_searching() -> bool:
	return _searching


## Runs a waiting closing search now. Dropped when the track or the end
## changed since the tap.
func finish_search() -> void:
	if not _searching:
		return
	_searching = false
	_redo = false
	if _ride() != null and _track_key() == _search_key:
		_route_mode = not _close_route().is_empty()
		_finish_words = ""
		_finish_failed_key = []
		if _route_mode:
			var steps: Array = _route_cmd.get("commands", []) as Array
			if _finisher == null:
				# A stand-in for the queries, a line or a shuttle: the route as it is.
				_finish_pieces = steps.size()
				_finish_take_off = 0
				_finish_guess = {}
				_finish_chain = PackedInt32Array()
				_finish_brakes = 0
				_finish_trims = PackedInt32Array()
				_finish_launch = 0.0
				_finish_under = 0
		else:
			_no_route_key = _search_key
			_finish_failed_key = _search_key
			_finish_words = _no_way_back()
			say(_finish_words)
	refresh()
	# Whatever is drawn now is the answer: never left faint.
	_faint(false)
	if _route_mode:
		_note_facts()
		_fit_finish()


## Keeps the facts of the finish now on show for its style (_facts), once the
## ghost has its price. A style that fell back to Simple's finish keeps none.
func _note_facts() -> void:
	var fact: Dictionary = _live_fact()
	if fact.is_empty():
		return
	var key: Array = _search_bar_key if not _search_bar_key.is_empty() else _bar_key(_search_key)
	if _facts_for != key:
		_facts = {}
		_facts_for = key
	_facts[finish_style] = fact


## The facts of the finish on show, {} while there is none of its own to tell.
## Pure.
func _live_fact() -> Dictionary:
	if not _route_mode or _searching or _finish_plain or _finisher == null or _ghost_result == null or not _ghost_result.ok:
		return {}
	var p: Park = park()
	return {
		"pieces": _finish_pieces, "price": _ghost_result.cost - _ghost_result.refund,
		"excitement": int(_finish_guess.get("excitement", -1)), "money": p != null and p.finance.enabled,
	}


## The facts of each style's finish known for the track as it is: {style: fact}.
## The one on show is read live. Pure.
func _facts_now() -> Dictionary:
	var out: Dictionary = {}
	if not _facts_for.is_empty() and _facts_for == _bar_key(_track_key()):
		out = _facts.duplicate(true)
	var live: Dictionary = _live_fact()
	if not live.is_empty():
		out[finish_style] = live
	return out


## TrackFinisher.plain_why, read by name so this runs before the finisher has it
## ("" then).
func _plain_why_of(finisher: TrackFinisher) -> String:
	var why: Variant = finisher.get("plain_why")
	return str(why) if why != null else ""


## Style can not be done for the track the last search was for, and why
## (see _barred); "" when it can.
func _bar(style: int, why: String) -> void:
	var key: Array = _search_bar_key if not _search_bar_key.is_empty() else _bar_key(_search_key)
	if _barred_for != key:
		_barred = {}
		_barred_for = key
	if why.is_empty():
		_barred.erase(style)
	else:
		_barred[style] = why


## What a style that can not be done is known for: the track (track_key, as
## _track_key() gives it) and the ground, land, map edge and research.
func _bar_key(track_key: Array) -> Array:
	var p: Park = park()
	if p == null or track_key.is_empty():
		return []
	return track_key + [p.world.shape_version, p.world.land_version, p.world.edge_version, p.research.done.size()]


## The styles whose chips say before a tap that they can not be done for
## the track as it is: {style: why in words}, from the searches already run
## for it (_barred). Empty once the track, the ground, the land, the map
## edge or the research change. A tap on such a chip still searches: the
## panel greys the chip and says why.
func barred_styles() -> Dictionary:
	var out: Dictionary = {}
	if _barred_for.is_empty() or _barred_for != _bar_key(_track_key()):
		return out
	for style: int in [TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]:
		if _barred.has(style):
			out[style] = ToolText.finish_barred_words(style, str(_barred[style]))
	return out


## The share of this frame the search may use, in microseconds.
func _search_share_us() -> int:
	if host != null and host.now_ms() - _search_began_ms >= SEARCH_QUICK_MS:
		return SEARCH_LATE_US
	return SEARCH_SHARE_US


## One frame's share of a waiting closing search: the real search runs a
## share per frame (TrackCloser) and finishes with the same route as
## TrackQueries.close_circuit. A stand-in for the queries (tests), a line, or
## a route already found for this track goes at once (finish_search).
func _search_slice() -> void:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or _track_key() != _search_key:
		_finisher = null
		finish_search()
		return
	if queries.get_script() != TrackQueries or ride.track.line or (_search_key == _route_key and not _redo):
		_finisher = null
		finish_search()
		return
	var t0: int = Time.get_ticks_usec()
	# The finisher looks for the style asked for (TrackFinisher). It deals with a
	# train that stops on a climb (a chain goes on) and with an end it cannot
	# close from (the last pieces come off first).
	if _finisher == null or _closer_park != park():
		if finisher_factory.is_valid():
			_finisher = finisher_factory.call(park(), ride_id, finish_style, finish_variant) as TrackFinisher
		else:
			_finisher = TrackFinisher.new(park(), ride_id, finish_style, finish_variant)
		_closer_park = park()
		# Another one skips the finishes already shown in this style (Simple has one).
		if finish_style != TrackFinisher.Style.SIMPLE and _shown_for == _search_key:
			_finisher.shown = _shown_keys.duplicate()
		# Gentle, Wild and Another one start from Simple's finish already found.
		if finish_style != TrackFinisher.Style.SIMPLE and not _base.is_empty() and _base_for == _search_key:
			_finisher.base = _base.duplicate(true)
	var share: int = _search_share_us()
	while not _finisher.step():
		if Time.get_ticks_usec() - t0 >= share:
			return
	if _finisher.no_more and _route_mode and not _route_cmd.is_empty():
		# Nothing else to show: the finish on screen stays, with its price and its
		# Build, and Another one goes off for this style.
		_finisher = null
		_closer_park = null
		_searching = false
		_redo = false
		finish_variant = maxi(0, finish_variant - 1)
		_finish_no_more = true
		say("No other %s finish found." % ToolText.finish_style_name(finish_style))
		refresh()
		_faint(false)
		return
	finish_variant = _finisher.variant
	var found: PackedStringArray = _finisher.route
	_closer_park = null
	_route_key = _search_key
	if found.is_empty():
		_search_why = _finisher.why
		_route_cmd = {}
		_finisher = null
		# No way back for Simple: none for the styles either, which start
		# from Simple's finish.
		if finish_style == TrackFinisher.Style.SIMPLE:
			_bar(TrackFinisher.Style.GENTLE, "no_way")
			_bar(TrackFinisher.Style.WILD, "no_way")
	else:
		_search_why = ""
		_route_cmd = _finisher.command()
		_finish_pieces = found.size()
		_finish_take_off = _finisher.take_off
		_finish_guess = _finisher.guess
		_finish_plain = _finisher.plain
		_finish_plain_why = _plain_why_of(_finisher) if _finisher.plain else ""
		_finish_no_more = false
		# A style that found none of its own here finds none on the next tap
		# either: its chip says so until the track or the ground changes.
		if finish_style != TrackFinisher.Style.SIMPLE:
			_bar(finish_style, (_finish_plain_why if _finish_plain_why != "" else "not_found") if _finish_plain else "")
		# A Simple search keeps its finish for the styles that come after it.
		if finish_style == TrackFinisher.Style.SIMPLE:
			_base = _finisher.base_out()
			_base_for = _search_key.duplicate() if not _base.is_empty() else []
		# The finish now on screen is the first of the list for its style.
		if finish_style != TrackFinisher.Style.SIMPLE and not _finish_plain:
			var key: String = _finisher.finish_key()
			if _shown_for != _search_key:
				_forget_shown()
			_shown_for = _search_key.duplicate()
			if not key.is_empty() and not _shown_keys.has(key):
				_shown_keys.append(key)
		_read_adds(_finisher)
	finish_search()


## Why the search found no way back, in words. When the end being built points
## away from the other end of the track, the first thing to do is to turn.
func _no_way_back() -> String:
	# A walled end is told first: no search can get past it (TrackCloser).
	var ride: Ride = _ride()
	if park() != null and ride != null and ride.track != null and not ride.track.segments.is_empty():
		var walled: String = TrackCloser.walled(park(), ride)
		match walled:
			"front", "station":
				return walled_words(walled, TrackCloser.walled_by(park(), ride), ride.track.front_count == 0 and ride.track.back_count == 0, _placed())
			"high":
				return "Come down below 64 m first."
			"low":
				return LOW_WORDS
			"dead_end":
				return DEAD_END_WORDS
			"vertical":
				var up: bool = int(ride.track.end_state(true).get("slope", 0)) > 0
				return "The track points straight %s. Level it out first." % ("up" if up else "down")
			"stall":
				var fix: Dictionary = stall_fix()
				if not fix.is_empty():
					return "The train stops before the end. Tap %s." % str(fix.get("label", "Lift"))
				var at: int = int(ride.track.guess().get("stall_at", -1))
				if at >= 0 and at < ride.track.segments.size():
					return "The train stops on piece %d. Make the hill before it higher." % (at + 1)
				return "The train stops before the end. Make the hill before it higher."
	match _search_why:
		"low":
			return LOW_WORDS
		"dead_end":
			return DEAD_END_WORDS
		"land":
			return LAND_WORDS if _land_for_sale() else FENCE_WORDS
		"far":
			# The searches ran out before they found a way: a shorter one
			# is found, so the words say how to make it shorter.
			if end_points_away():
				return FAR_TURN_WORDS
			if ride != null and ride.track != null and not ride.track.segments.is_empty() \
					and int(ride.track.end_state(true)["z"]) - ride.track.station_z >= TrackBuilder.CLOSE_HIGH:
				return FAR_HIGH_WORDS
			return FAR_WORDS
	if finish_style != TrackFinisher.Style.SIMPLE and uses_finisher():
		return "No %s finish here. Try Simple, or take a piece or two off." % ("gentle" if finish_style == TrackFinisher.Style.GENTLE else "wild")
	if end_points_away():
		return "No way back yet. Turn toward the station first."
	return "No way back from here. Take a piece or two off, then try again."


## How the built station can go somewhere else (walled_words): Undo when one
## Undo takes the station back (its step is the newest), else Demolish. Pure.
func _placed() -> Placed:
	return Placed.UNDO if host != null and host.undo_takes_ride(ride_id) else Placed.DEMOLISH


## True while Finish it for me is known not to work: no way back can end at
## the station's back, and what stands there is not the ride's own track
## (TrackCloser.walled "station", walled_by), as the strip says when tapped.
## A finish takes pieces off the open end by itself, so an open end walled in
## or the ride's own track in the way may still be finished. The panel then
## shows the button quiet, not orange; a tap still says why. Worked out
## again only when the track, the ground or what stands on it, the land or
## the research change.
func context_quiet() -> bool:
	if context_action() != "close":
		return false
	var p: Park = park()
	var key: Array = _track_key() + [p.world.shape_version, p.world.land_version, p.world.edge_version, p.research.done.size()]
	if key != _quiet_key:
		_quiet_key = key
		var ride: Ride = _ride()
		_quiet = TrackCloser.walled(p, ride) == "station" and TrackCloser.walled_by(p, ride) != "track"
	return _quiet


## The line of a station built with no piece after it yet, where no way back
## can come (TrackCloser.walled, as walled_words says it for the built
## station), "" where one can: the strip says it at once, before any piece
## is laid and also when the next piece does not fit (QA ninth round,
## finding 6). Never in the tutorial park, as the station ghost's warning.
## Worked out again only when the track, the ground, the land, the map edge,
## the research or what one Undo takes back change.
func bare_station_words() -> String:
	var ride: Ride = _ride()
	if placing_station or ride == null or ride.track == null or not uses_finisher():
		return ""
	var t: TrackRide = ride.track
	if t.segments.is_empty() or t.front_count != 0 or t.back_count != 0 or t.is_circuit_complete():
		return ""
	var p: Park = park()
	if Tutorial.is_tutorial(p):
		return ""
	var placed: Placed = _placed()
	var key: Array = _track_key() + [p.world.shape_version, p.world.land_version, p.world.edge_version, p.research.done.size(), placed]
	if key != _bare_key:
		_bare_key = key
		var walled: String = TrackCloser.walled(p, ride)
		_bare_words = walled_words(walled, TrackCloser.walled_by(p, ride), true, placed) if walled == "front" or walled == "station" else ""
	return _bare_words


## True when any tile of the park is for sale (World.is_for_sale). Pure.
func _land_for_sale() -> bool:
	var w: World = park().world
	if w.sale.size() != w.owned.size():
		return false
	for i: int in w.sale.size():
		if w.sale[i] > 0 and w.owned[i] == 0:
			return true
	return false


## Where the station stands, for what walled_words says to do: still a ghost,
## which the player just moves; built, and one Undo takes it back; built,
## and only Demolish does.
enum Placed { GHOST, UNDO, DEMOLISH }


## The words for an end no way back can reach (TrackCloser.walled "front"
## for the open end, "station" for the station's back), by what stands in
## the way (TrackCloser.walled_by): what is wrong, then what to do, naming
## the tool that does it. bare: the station alone, so no piece can come off.
## A built station cannot be moved (placed, QA eighth round finding 3): the
## tool that clears the cause comes first where one does (Land, Demolish),
## then Undo when one Undo takes the station back, then Demolish. Each fits
## the strip on one line at 100 % text (tests/tools/test_track_walled.gd).
static func walled_words(code: String, by: String, bare: bool, placed: Placed = Placed.GHOST) -> String:
	var ghost: bool = placed == Placed.GHOST
	var again: String = "Move the station."
	if placed == Placed.UNDO:
		again = "Undo, then place it somewhere else."
	elif placed == Placed.DEMOLISH:
		again = "Demolish it and build it somewhere else."
	if code == "station":
		match by:
			"hill":
				return "The ground behind the station is too high. Lower it with Land."
			"land":
				return "Your land ends behind the station. Buy more with Land."
			"fence":
				return ("The land behind the station is not for sale. " if ghost else "No land to buy behind. ") + again
			"edge":
				return ("The park ends behind the station. " if ghost else "The park ends behind. ") + again
			"water":
				return "Water behind the station blocks the way in. " + (again if ghost else "Drain it with Land.")
			"scenery":
				return "Scenery stands behind the station. Clear it with Demolish."
			"built":
				return "A path or ride stands behind the station. " + (again if ghost else "Clear it with Demolish.")
			"track":
				if not bare:
					return "Your track blocks the way into the station. Take pieces off."
		return ("No room for track just behind the station. " if ghost else "No room behind it. ") + again
	if bare:
		match by:
			"hill":
				return "The hill is right in front of the station. " + (again if ghost else "Lower it with Land.")
			"land":
				return "Your land ends in front of the station. Buy more with Land."
			"fence":
				return ("The land ahead is not for sale. " if ghost else "No land for sale ahead. ") + again
			"edge":
				return ("The park ends in front of the station. " if ghost else "The park ends ahead. ") + again
			"water":
				return "Water is right in front of the station. " + (again if ghost else "Drain it with Land.")
			"scenery":
				return "Scenery stands in front of the station. Clear it with Demolish."
			"built":
				return "A path or ride is in front of the station. " + (again if ghost else "Clear it with Demolish.")
		return ("No room in front of the station. " if ghost else "No room ahead. ") + again
	match by:
		"hill":
			return "The hill is in the way. Lower it with Land, or take a piece off."
		"land":
			return "Your land ends here. Buy more with Land, or take a piece off."
		"fence":
			return "The land ahead is not for sale. Take a piece or two off and turn."
		"edge":
			return "The park ends here. Take a piece or two off and turn."
		"water":
			return "Water is in the way. Take a piece or two off and turn."
		"scenery":
			return "Scenery is in the way. Clear it with Demolish, or take a piece off."
		"built":
			return "A path or ride is in the way. Take a piece off and turn."
		"track":
			return "The track runs into itself. Take a piece or two off."
		"height":
			return "The track is at its height limit. Take pieces off and level out."
		"low":
			return LOW_WORDS
	return "No room for track at this end. Take a piece off and turn."


## True when the end being built heads away from the other end of the track
## (the station side). Pure: it compares the end's heading with where the
## other end is.
func end_points_away() -> bool:
	if ride_id == 0 or park() == null:
		return false
	var here: Dictionary = queries.build_point(park(), ride_id, at_front)
	var there: Dictionary = queries.build_point(park(), ride_id, not at_front)
	if not (here.get("pos") is Vector3 and there.get("pos") is Vector3):
		return false
	var gap: Vector3 = (there["pos"] as Vector3) - (here["pos"] as Vector3)
	var dir: Vector2i = World.DIRS[posmod(int(here["dir"]), 4)]
	return float(dir.x) * gap.x + float(dir.y) * gap.z < 0.0


## What holds the track fixed now: Wait.NONE when nothing does. It follows
## TrackArea._editable step by step: a ride that is not closed or being built
## (open, broken, crashed) is refused first, then riders, then a train that
## stands stopped by a fault or is on the move. Riders and a moving train wait
## for the game to run (PAUSED when it does not). A test has its own words
## and Stop test, so it is none. Riders never need an exit to get off: a cut
## exit lets them out on the nearest path.
func waiting_kind() -> int:
	var ride: Ride = _ride()
	if placing_station or ride == null or ride.track == null or _testing(ride):
		return Wait.NONE
	if ride.state == Ride.State.CRASHED:
		return Wait.CRASHED
	if ride.state == Ride.State.BROKEN:
		return Wait.BROKEN
	if ride.state != Ride.State.BUILDING and ride.state != Ride.State.CLOSED:
		return Wait.OPEN
	var riders: bool = ride.rider_count() > 0
	var stopped: bool = false
	var moving: bool = false
	for train: TrackTrain in ride.track.trains:
		if train.frozen:
			stopped = true
		elif absf(train.speed) > 0.01:
			moving = true
	if not riders and stopped:
		return Wait.STOPPED
	if not riders and not moving:
		return Wait.NONE
	if host != null and host.paused():
		return Wait.PAUSED
	return Wait.RIDERS if riders else Wait.TRAIN


## The words for waiting_kind(), else "". Every edit of the track waits for this
## to be empty: the strip says it, the buttons that would be refused are off and
## say it, and the builder is ready again by itself when the way is clear.
func waiting_words() -> String:
	var kind: int = waiting_kind()
	match kind:
		Wait.RIDERS:
			return WAIT_RIDERS
		Wait.TRAIN:
			return WAIT_TRAIN
		Wait.PAUSED:
			var ride: Ride = _ride()
			var press: String = "Tap Play" if touch_words else "Click Play"
			if ride != null and ride.rider_count() > 0:
				return "Riders are on the train. %s so they can get off." % press
			return "The train is still moving. %s so it can stop." % press
		Wait.BROKEN:
			var p: Park = park()
			if p != null and p.staff != null and p.staff.count_of("mechanic") == 0:
				return broken_hire_words(p)
			return WAIT_BROKEN
		Wait.CRASHED:
			return WAIT_CRASHED
		Wait.STOPPED:
			return WAIT_STOPPED
		Wait.OPEN:
			var ride2: Ride = _ride()
			return "Close %s to change its track." % (ride2.name if ride2 != null and not ride2.name.is_empty() else "the ride")
	return ""


## True, after saying why, while the track cannot be changed yet.
func _waits() -> bool:
	var words: String = waiting_words()
	if words.is_empty():
		return false
	say(words)
	return true


func start_test() -> void:
	var ride: Ride = _ride()
	if ride == null:
		return
	# A test run is what resets a train that stopped after a fault.
	if waiting_kind() != Wait.STOPPED and _waits():
		return
	if not _closed(ride):
		say("Close the circuit first.")
		return
	var result: CommandResult = host.run(RideArea.ride_test(ride_id, open_after_test), "", ride_id, false)
	if result.ok:
		host.follow = true
		say("Test starts when the game runs." if host.paused() else "Test started.", true)
	changed.emit()


func stop_test() -> void:
	if _ride() == null:
		return
	host.run(RideArea.ride_close(ride_id), "", ride_id, false)
	changed.emit()


## The context button: "close", "cancel_route", "test", "stop_test", "hire"
## or "".
func context_action() -> String:
	var ride: Ride = _ride()
	if placing_station or ride == null:
		return ""
	if _testing(ride):
		return "stop_test"
	# Broken down and nobody to fix it: one tap hires a mechanic, as on the ride
	# page. The test waits for the repair.
	if needs_mechanic():
		return "hire"
	if _closed(ride):
		# After a failed test with a one tap repair, the repair comes first:
		# the same test again would fail the same way.
		# A train stopped by a fault: only a test run brings the trains home.
		if waiting_kind() == Wait.STOPPED:
			return "test"
		if not repair().is_empty():
			return "repair"
		return "test"
	if _route_mode or (_searching and _finish_open and uses_finisher()):
		return "cancel_route"
	# A shuttle is finished, never closed. The button shows from the first
	# piece on, and says what is still missing until the track is ready.
	if ride.track != null and ride.track.shuttle():
		return "finish" if ride.track.front_count + ride.track.back_count >= 1 else ""
	# Close found no way back because the train stops first: the chain that
	# carries it on comes before trying again (TrackArea.stall_repair).
	if not _no_route_key.is_empty() and _no_route_key == _track_key() and not stall_fix().is_empty():
		return "stall_repair"
	if can_close():
		return "close"
	# A climb the train cannot make, when there is nothing to close yet. Once
	# closed, a failed test offers the same chain as its repair.
	if stall_climb() >= 0:
		return "lift_climb"
	return ""


## A built climb where the guess says the train stops, that a chain can fix
## (TrackArea.lift_climb), or -1. The context button then offers it.
func stall_climb() -> int:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or _estimate.is_empty() or not bool(_estimate.get("stalls", false)):
		return -1
	var at: int = int(_estimate.get("stall_at", -1))
	if at < 0 or at >= ride.track.segments.size():
		return -1
	if TrackArea.lift_climb(park(), ride_id, at).is_empty():
		return -1
	return at


## Puts the chain on the climb where the train stops, as one undo.
func lift_stall_climb() -> bool:
	var at: int = stall_climb()
	if at < 0 or host == null:
		return false
	var list: Array[Dictionary] = TrackArea.lift_climb(park(), ride_id, at)
	if not host.run_many(list, "Make this climb a lift", ride_id):
		return false
	say("Lift added on that climb.", true)
	refresh()
	return true


## True while the ride stands broken down and no mechanic works in the park
## (WAIT_BROKEN_HIRE). Pure.
func needs_mechanic() -> bool:
	var p: Park = park()
	return waiting_kind() == Wait.BROKEN and p != null and p.staff != null and p.staff.count_of("mechanic") == 0


## Why the builder waits while nobody can repair the ride, with the wage of a
## mechanic: the button beside it only names the fee. Pure.
static func broken_hire_words(p: Park) -> String:
	if p.finance == null or not p.finance.enabled:
		return WAIT_BROKEN_HIRE
	return WAIT_BROKEN_WAGE % ToolText.money(p.staff.wage("mechanic", 1))


## Hires a mechanic, as the ride page does: they go to the broken ride on their
## own. Not an undo step: staff are let go on the Staff page. A refusal (no
## cash) says why.
func hire_mechanic() -> bool:
	if host == null or not needs_mechanic():
		return false
	var done: CommandResult = host.run(StaffArea.staff_hire("mechanic"), "Hire a mechanic", 0, false)
	if not done.ok:
		return false
	var ride: Ride = _ride()
	say("Hired a mechanic. They will go to %s." % (ride.name if ride != null and not ride.name.is_empty() else "the ride"), true)
	refresh()
	return true


## TrackArea.repair() for this ride's last failed test, or {}. Pure.
func repair() -> Dictionary:
	if ride_id == 0 or park() == null:
		return {}
	return TrackArea.repair(park(), ride_id)


## TrackArea.stall_repair() for an open track the train cannot get to the
## end of, or {}. Pure.
func stall_fix() -> Dictionary:
	if ride_id == 0 or park() == null:
		return {}
	return TrackArea.stall_repair(park(), ride_id)


## Runs the stall repair as one action and one undo. Close circuit is next.
func run_stall_repair() -> bool:
	var fix: Dictionary = stall_fix()
	if fix.is_empty() or host == null:
		return false
	var done: CommandResult = host.run(fix["command"], str(fix["label"]), ride_id)
	if not done.ok:
		return false
	say("Done. Now tap Finish it for me.", true)
	refresh()
	return true


## Runs the repair as one action and one undo, then a new test at once.
func run_repair() -> bool:
	var fix: Dictionary = repair()
	if fix.is_empty() or host == null:
		return false
	var done: CommandResult = host.run(fix["command"], str(fix["label"]), ride_id)
	if not done.ok:
		say(ToolText.reason(park(), done))
		return false
	refresh()
	start_test()
	return true


func context_label() -> String:
	match context_action():
		"repair":
			var fix: Dictionary = repair()
			var cost: int = park().check(fix["command"]).cost if not fix.is_empty() else 0
			if park().finance != null and park().finance.enabled and cost > 0:
				return "%s, %s" % [str(fix.get("label", "")), ToolText.money(cost)]
			return str(fix.get("label", ""))
		"lift_climb":
			return "Make this climb a lift"
		"stall_repair":
			var fix: Dictionary = stall_fix()
			var cost: int = park().check(fix["command"]).cost if not fix.is_empty() else 0
			if park().finance != null and park().finance.enabled and cost > 0:
				return "%s, %s" % [str(fix.get("label", "")), ToolText.money(cost)]
			return str(fix.get("label", ""))
		"stop_test":
			return "Stop test"
		"hire":
			# What the tap takes, as on the ride page. The wage is in the waiting words.
			return NextStep.hire_button(park(), "mechanic")
		"test":
			return "Test"
		"cancel_route":
			return "Cancel"
		"close":
			return FINISH_BUTTON if uses_finisher() else ("Close circuit" if noun() == "coaster" else "Close the track")
		"finish":
			return "Finish the track"
	return ""


## Runs whatever the context button shows.
func run_context() -> void:
	var action: String = context_action()
	var test_frees: bool = action == "test" and waiting_kind() == Wait.STOPPED
	if not ["stop_test", "cancel_route", "hire"].has(action) and not test_frees and _waits():
		return
	match context_action():
		"hire":
			hire_mechanic()
		"repair":
			run_repair()
		"lift_climb":
			lift_stall_climb()
		"stall_repair":
			run_stall_repair()
		"stop_test":
			stop_test()
		"test":
			start_test()
		"cancel_route":
			cancel_finish()
		"close":
			close_circuit()
		"finish":
			finish_shuttle()


## True while a Cancel of Finish it for me is ignored: the first 400 ms after
## the tap that started it. The screen gives the small refused sound then.
func cancel_waits() -> bool:
	return context_action() == "cancel_route" and host != null and host.now_ms() - _finish_tap_ms < CANCEL_GRACE_MS


## Cancel of Finish it for me: a search that runs stops, a finish on screen goes.
## Nothing is built and the track stays as it was.
func cancel_finish() -> void:
	# A second tap of the same finger, a moment after the first, is not a Cancel.
	if cancel_waits():
		return
	if _searching:
		_drop_search()
		refresh()
		return
	close_circuit()


func build_label() -> String:
	if _searching and _finish_open and not _cut_mode and not placing_station:
		# The finish on screen is the old one and not for sale: Build waits.
		return "Build"
	if _cut_mode:
		return cut_label()
	if placing_station:
		# Short enough to show under the hammer on the big button. The cost
		# is on the strip ("Station, 6 tiles. $1,396.").
		return "Build station"
	if gates != null and gates.pending():
		return "Place %s" % gates.which
	if _route_mode:
		var n: int = (_route_cmd.get("commands", []) as Array).size()
		# A finish may also take pieces off and put chains on: the label says
		# how many pieces it lays.
		if uses_finisher() and _finish_pieces > 0:
			n = _finish_pieces
		return "Build %s" % ToolText.count(n, "piece", "pieces")
	if _ghost_result != null and _ghost_result.ok and bool(_ghost_result.data.get("closes", false)):
		return "Build and close"
	return "Build"


## Modifier or speed of a built piece (UX 4.18). One command, one undo entry.
func set_piece_modifier(modifier: String, brake_speed: int) -> void:
	var ride: Ride = _ride()
	if ride == null or selected_segment < 0 or _waits():
		return
	host.run(TrackArea.track_modify(ride_id, selected_segment, modifier, brake_speed), "%s, piece change" % ride.name, ride_id)
	refresh()


## The tapped piece for its popover: {"segment", "piece", "flags",
## "brake_speed", "editable"}, or {} when none.
func piece_info() -> Dictionary:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or selected_segment < 0 or selected_segment >= ride.track.segments.size():
		return {}
	var seg: TrackSegment = ride.track.segments[selected_segment]
	return {
		"segment": selected_segment, "piece": seg.piece, "flags": seg.flags,
		"brake_speed": seg.brake_speed, "editable": ride.state == Ride.State.CLOSED or ride.state == Ride.State.BUILDING,
	}


## Two ready lines for the info strip, and the live readouts:
## {"line1", "line2", "ok": bool, "cost": int, "spent": int,
##  "length": float, "height": float, "pieces": int, "closed": bool,
##  "testing": bool}
## Also "warning": String (a warning line, Build stays enabled) and
## "backward": bool.
func readout() -> Dictionary:
	var p: Park = park()
	var ride: Ride = _ride()
	var ok: bool = _ghost_result != null and _ghost_result.ok
	var cost: int = _ghost_result.cost if _ghost_result != null else 0
	var out: Dictionary = {
		"line1": "", "line2": "", "ok": ok, "cost": cost, "spent": 0, "length": 0.0,
		"height": 0.0, "pieces": 0, "closed": false, "testing": false, "warning": "",
		"backward": not at_front,
	}
	var money_on: bool = p.finance.enabled
	if placing_station:
		var where: String = ToolText.count(_station_length, "tile", "tiles")
		var deep: int = below_m()
		if deep > 0:
			where += ". %d m below ground" % deep
		elif _station_raise != 0:
			where += ". %d m %s" % [absi(_station_raise), "up" if _station_raise > 0 else "down"]
		if ok:
			out["line1"] = "Station, %s.%s" % [where, (" %s." % ToolText.money(cost)) if money_on else ""]
			if not ToolText.clears(_ghost_result).is_empty():
				out["line1"] += " " + ToolText.clears(_ghost_result)
		else:
			out["line1"] = _reason
		out["line2"] = "Cash %s." % ToolText.money(p.finance.cash) if money_on else ""
		# No way back from here: the strip says why in line 1 and keeps the
		# price in line 2.
		out["warning"] = station_warning()
		if not str(out["warning"]).is_empty() and money_on:
			out["line2"] = "Station %s. Cash %s." % [ToolText.money(cost), ToolText.money(p.finance.cash)]
		return out
	if ride == null:
		return out
	if _cut_mode:
		out["line1"] = _cut_text
		out["ok"] = not _cut_bad
		out["cost"] = 0
		out["refund"] = _cut_result.refund if cut_ready() else 0
		out["line2"] = "Tap the first and the last piece to take out. Cancel leaves it as it is."
		return out
	var tr: TrackRide = ride.track
	var spent: int = _spent()
	out["spent"] = spent
	if tr != null:
		out["length"] = tr.length()
		out["height"] = tr.max_height()
		out["pieces"] = tr.segments.size()
		out["closed"] = tr.is_circuit_complete()
	out["testing"] = _testing(ride)
	var prefix: String = "" if at_front else "Building backward: "
	var failed: String = failed_words()
	if out["closed"]:
		var done_words: String = "Track finished." if tr.shuttle() else "Circuit closed."
		out["line1"] = done_words if not out["testing"] else "Testing."
		if not failed.is_empty():
			out["line1"] = failed
		if gates != null and gates.pending():
			out["line1"] = "%s Tap a marked tile for the %s, or Build for the one shown." % [done_words, gates.which]
			out["ok"] = not gates.spots.is_empty()
			if gates.spots.is_empty():
				# No spot beside the ride: a real refusal, and the words say so.
				out["line1"] = "%s %s" % [done_words, str(gates.info().get("text", "No room for the %s beside this ride." % gates.which))]
	elif _searching:
		out["line1"] = ToolText.finish_looking(finish_style) if _finish_open and uses_finisher() else "Looking for a way..."
		out["ok"] = false
	elif ok:
		var parts: PackedStringArray = PackedStringArray()
		parts.append(_piece_name(_ghost_cmd) if not _route_mode else "Route to the station")
		if money_on:
			parts.append(ToolText.money(cost))
		var end: int = _end_height()
		var deep: int = below_m()
		if deep > 0:
			parts.append("Ends %d m below ground" % deep)
		elif end > -9999:
			parts.append("Ends at %d m" % end)
		parts.append("OK")
		out["line1"] = prefix + ". ".join(parts) + "."
		if not ToolText.clears(_ghost_result).is_empty():
			out["line1"] += " " + ToolText.clears(_ghost_result)
		var rough: String = rough_text()
		if no_room_to_level():
			out["warning"] = TOO_LOW
		elif not rough.is_empty():
			out["warning"] = rough
		elif _ghost_result.data.has("left") and int(_ghost_result.data["left"]) <= NEAR_LIMIT_M:
			out["warning"] = "%d m below this %s's height limit." % [int(_ghost_result.data["left"]), noun()]
		elif _ghost_result.data.has("warning"):
			out["warning"] = str(_ghost_result.data["warning"])
		elif digs():
			out["warning"] = TUNNEL_WARNING
	else:
		out["line1"] = prefix + _reason
	# A station built where no way back can come says so at once in the
	# warning, as its ghost did, whether the next piece fits or not, over any
	# warning about that piece: no circuit can come while it stands there.
	# Line 1 still tells about the piece. Worked out once for each state of
	# the park (bare_station_words).
	if not bool(out["closed"]) and not _searching:
		var bare: String = bare_station_words()
		if not bare.is_empty():
			out["warning"] = bare
	# Finish it for me: what it lays, what it costs, how it will ride (UX 4.16).
	# A finish that takes off more than a third of the player's own pieces says
	# so first, and line two starts with what it lays and costs
	# (ToolText.finish_takes_most).
	var own: int = ride.track.front_count + ride.track.back_count if ride != null and ride.track != null else 0
	var net: int = cost - (_ghost_result.refund if _ghost_result != null else 0)
	var finishing: bool = _route_mode and ok and not _searching and not bool(out["closed"]) and uses_finisher()
	if finishing:
		var refunded: int = _ghost_result.refund if _ghost_result != null else 0
		# What Build really charges is the cost less what the pieces taken off pay back.
		out["line1"] = prefix + ToolText.finish_line1(_finish_pieces, cost - refunded, money_on, _finish_take_off, false, own)
		out["line1_short"] = prefix + ToolText.finish_line1(_finish_pieces, cost - refunded, money_on, _finish_take_off, true, own)
		var adds: String = ToolText.finish_adds(_finish_chain, _finish_brakes, _finish_launch, _finish_trims, _finish_under)
		if not adds.is_empty():
			out["line1"] = str(out["line1"]) + " " + adds
			out["line1_short"] = str(out["line1_short"]) + " " + adds
		if not _finish_guess.is_empty():
			out["warning"] = ""
	elif _finish_open and not _route_mode and not _searching and not _finish_words.is_empty() and ok:
		out["warning"] = _finish_words
	if not _note.is_empty() and bool(out["ok"]):
		out["line1"] = _note + " " + str(out["line1"])
	# Line 2: where the ride is heading first, then the train's speed where
	# the next piece starts, the ride's cost and cash last, so a narrow strip
	# (200 % text) cuts cash first and the heading last (UX 4.10).
	var parts2: PackedStringArray = PackedStringArray()
	out["heading"] = heading_text()
	if not str(out["heading"]).is_empty():
		parts2.append(str(out["heading"]))
	out["speed"] = -1.0
	if _estimate.get("speed") is float or _estimate.get("speed") is int:
		out["speed"] = float(_estimate["speed"])
		if not out["closed"]:
			parts2.append("About %d m/s here." % roundi(float(out["speed"])))
	parts2.append("Ride %s." % ToolText.money(spent) if money_on else "%s." % ToolText.count(int(out["pieces"]), "piece", "pieces"))
	if money_on:
		parts2.append("Cash %s." % ToolText.money(p.finance.cash))
	out["line2"] = " ".join(parts2)
	# While it looks, the strip says only that: no old numbers beside it.
	out["searching"] = _searching and not bool(out["closed"])
	if bool(out["searching"]):
		out["line2"] = ""
		# With a choice of styles the strip says which one it looks for and how to stop.
		if _finish_open and uses_finisher() and ToolText.finish_has_choice():
			out["line2"] = ToolText.finish_looking_words(finish_style)
	if finishing:
		var plain_style: int = finish_style if _finish_plain else -1
		var finish_words: String = ToolText.finish_line2(_finish_take_off, _finish_guess, false, plain_style, false, _finish_plain_why, own, _finish_pieces, net, money_on)
		if not finish_words.is_empty():
			out["line2"] = finish_words
			out["line2_short"] = ToolText.finish_line2(_finish_take_off, _finish_guess, true, plain_style, false, _finish_plain_why, own, _finish_pieces, net, money_on)
			out["line2_least"] = ToolText.finish_line2(_finish_take_off, _finish_guess, true, plain_style, true, _finish_plain_why, own, _finish_pieces, net, money_on)
			# The plain words are two sentences that stay together.
			out["line2_keep"] = ToolText.finish_line2_keep(_finish_plain, _finish_take_off, own)
		if _finish_no_more:
			var more: String = "No other one found."
			# Both forms are read before either gets the sentence in front.
			var base: String = str(out["line2"])
			var base_short: String = str(out.get("line2_short", base))
			out["line2"] = "%s %s" % [more, base]
			out["line2_short"] = "%s %s" % [more, base_short]
			out["line2_least"] = more
	# An element is on its way: say how to flip it (UX 4.14).
	if not str(selection.get("element", "")).is_empty() and ok and not _route_mode:
		out["line2"] = "Left or Right flips it. Build places it."
	# A closed circuit that was never tested, or changed since (UX 4.18). One
	# whose test failed says why instead, until the first change.
	if out["closed"] and not out["testing"] and failed.is_empty() and (gates == null or not gates.pending()) and (ride.needs_test or tr.measurements == null):
		out["line2"] = NEEDS_TEST + " " + str(out["line2"])
	# A block brake too short for the train the test sent onto it: below
	# any refusal, so on line 2 of a closed track.
	if out["closed"] and not out["testing"] and (gates == null or not gates.pending()):
		var block: Dictionary = short_block()
		if not block.is_empty():
			out["line2"] = short_block_words(block)
			out["short_block"] = int(block["segment"])
	# A shuttle says what it still needs to be finished.
	if tr != null and tr.shuttle() and not out["closed"]:
		var next: String = shuttle_next_step()
		out["line2"] = next if not next.is_empty() else "Ready: tap Finish the track."
		if next.is_empty() and not ok:
			out["line1"] = "Ready to finish."
	# Both spikes stand and few brakes meet the train at the station: a hint,
	# never a block.
	if tr != null and tr.shuttle() and not out["testing"] and (not out["closed"] or ride.needs_test or tr.measurements == null) and shuttle_brakes_short():
		out["line2"] = BRAKE_HINT
	# A gap left by Cut out (UX 4.18).
	if tr != null and tr.loose_count > 0 and not out["closed"]:
		out["line2"] = _gap_words if not _gap_words.is_empty() else GAP_WORDS
	# Riders aboard: the strip says it and stays until the train is empty.
	var waiting: String = waiting_words()
	if not waiting.is_empty():
		out["line1"] = waiting
		out["ok"] = false
		out["waiting"] = true
		out["warning"] = ""
	return out


## Says "The train may not make it up here." once for each place the guess
## stops the train, so the player hears it as it happens and not again on
## every tap. The strip keeps showing it while it holds.
func _say_stall_once() -> void:
	if not bool(_estimate.get("stalls", false)):
		return
	# A shuttle's train is meant to stop on its spikes and roll back.
	var ride: Ride = _ride()
	if ride != null and ride.track != null and ride.track.shuttle():
		return
	var key: String = "%d:%d" % [ride_id, int(_estimate.get("stall_at", -1))]
	if _stall_said.has(key):
		return
	_stall_said[key] = true
	var words: String = "The train may not make it up here."
	if stall_climb() >= 0:
		words += " Tap Make this climb a lift."
	say(words)


## True when the ghost piece is one the lift's drive carries the train over
## after the chain (TrackRide.lift_carries), built on from the front end.
func _lift_drives_ghost() -> bool:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or not at_front or _ghost_cmd.is_empty() or str(_ghost_cmd.get("type", "")) != "track_build":
		return false
	return ride.track.lift_carries(TrackCatalog.piece(str(_ghost_cmd.get("piece", ""))))


## True when the ghost piece still climbs, has no chain, and the piece
## before it has one, and the lift's drive does not carry the train over it
## either: a lift that stops below the crest. The drive carries a coaster's
## train on to the top (TrackRide.lift_carries), so this is for boats, which
## climb only on the chain.
func lift_ends_short() -> bool:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or not at_front or _ghost_cmd.is_empty() or str(_ghost_cmd.get("type", "")) != "track_build":
		return false
	if str(_ghost_cmd.get("modifier", "")) == "lift" or not has_family("chain_lift"):
		return false
	var t: TrackRide = ride.track
	if t.segments.is_empty() or t.front_count < 0 or t.front_count >= t.segments.size():
		return false
	var last: TrackSegment = t.segments[t.front_count]
	if last.flags & TrackSegment.FLAG_LIFT == 0 or _lift_drives_ghost():
		return false
	return int(t.end_state(true).get("slope", 0)) > 0


## What a rider feels on the ghost piece at the speed the train comes to it,
## by TrackRide.guess: {"speed" m/s, "g_lat", "g_vert" g, "lifted": true when
## the train stops on a climb with no chain before it gets here, and this is
## the guess for the ride with the chain on that climb (TrackCloser
## lifted_copy), as Close circuit judges it}. {} when there is no guess: not
## a piece at the front end, or the train stops even with the chain on.
## Pure, and kept until the track or the ghost changes.
func ghost_feel() -> Dictionary:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or placing_station or _route_mode or not at_front or _ghost_cmd.is_empty() \
			or str(_ghost_cmd.get("type", "")) != "track_build":
		return {}
	var key: Array = _track_key() + [_ghost_cmd]
	if key == _feel_key:
		return _feel
	_feel_key = key
	_feel = {}
	_feel_copy = null
	var p: TrackPiece = TrackCatalog.piece(str(_ghost_cmd.get("piece", "")))
	if p == null or ride.track.is_circuit_complete():
		return _feel
	var lift: bool = str(_ghost_cmd.get("modifier", "")) == "lift"
	var t: TrackRide = ride.track
	var g: Dictionary = t.guess(p, lift)
	var lifted: bool = false
	if bool(g["stalls"]):
		var copy: TrackRide = TrackCloser.lifted_copy(park(), ride, PackedInt32Array())
		if copy == null:
			return _feel
		g = copy.guess(p, lift)
		if bool(g["stalls"]):
			return _feel
		_feel_copy = copy
		lifted = true
	_feel = {"speed": float(g["speed"]), "g_lat": float(g["g_lat"]), "g_vert": float(g["g_vert"]), "lifted": lifted}
	return _feel


## True when a rider would feel the ghost piece too hard (ghost_feel):
## sideways past MAX_G_LAT or into the seat past MAX_G_VERT. A held Build
## stops before such a piece (can_repeat); a tap still builds it.
func rough_piece() -> bool:
	var feel: Dictionary = ghost_feel()
	return not feel.is_empty() and (float(feel["g_lat"]) > MAX_G_LAT or float(feel["g_vert"]) > MAX_G_VERT)


## For the strip, when the ghost is a flat small, medium or large curve the
## train takes too hard sideways (ghost_feel past MAX_G_LAT): the leaning
## curve that takes it best and what it costs. {} otherwise, and where the
## type has no leaning curve. Else {"speed": m/s, "g_lat": g on the ghost,
## "lean": the leaning curve's piece id, "lean_g_lat" and "lean_g_vert": g
## on it, "cures": true when it takes the curve within MAX_G_LAT (and
## MAX_G_VERT), "cost": what it costs here, "more": what it costs more than
## the ghost, "lifted": as ghost_feel, "text": a line for the strip}. Of the
## leans the type has (1 and 2), the one with the least sideways force that
## stays within MAX_G_VERT. The price is what it costs whether or not the
## park has the cash now (Build says when it has not). use_lean_curve()
## picks it. Pure, and kept until the track or the ghost changes, as
## ghost_feel is.
func lean_hint() -> Dictionary:
	var feel: Dictionary = ghost_feel()
	if feel.is_empty() or float(feel["g_lat"]) <= MAX_G_LAT:
		return {}
	if _lean_key == _feel_key:
		return _lean
	_lean_key = _feel_key
	_lean = _lean_hint_now(feel)
	return _lean


## lean_hint, worked out for the ghost_feel given.
func _lean_hint_now(feel: Dictionary) -> Dictionary:
	var ride: Ride = _ride()
	var flat: TrackPiece = TrackCatalog.piece(str(_ghost_cmd.get("piece", "")))
	if TrackCatalog.lean_curve_of(flat, 1) == null:
		return {}
	var t: TrackRide = _feel_copy if bool(feel["lifted"]) and _feel_copy != null else ride.track
	var p: Park = park()
	var best: TrackPiece = null
	var best_g: Dictionary = {}
	for level: int in [1, 2]:
		var q: TrackPiece = TrackCatalog.lean_curve_of(flat, level)
		if q == null or not TrackBuilder.piece_allowed(p, ride.def, q):
			continue
		var g: Dictionary = t.guess(q)
		if bool(g["stalls"]) or float(g["g_vert"]) > MAX_G_VERT:
			continue
		if best == null or float(g["g_lat"]) < float(best_g["g_lat"]):
			best = q
			best_g = g
	if best == null:
		return {}
	var cmd: Dictionary = _ghost_cmd.duplicate()
	cmd["piece"] = best.id
	var res: CommandResult = p.check(cmd)
	# Short of cash is no reason against the piece, and keeps its price.
	var fits: bool = res.ok or res.error == "no_cash"
	var cost: int = res.cost if fits else 0
	var ghost_cost: int = _ghost_result.cost if _ghost_result != null and (_ghost_result.ok or _ghost_result.error == "no_cash") else 0
	var out: Dictionary = {
		"speed": float(feel["speed"]), "g_lat": float(feel["g_lat"]), "lean": best.id, "lean_g_lat": float(best_g["g_lat"]),
		"lean_g_vert": float(best_g["g_vert"]), "cures": fits and float(best_g["g_lat"]) <= MAX_G_LAT, "cost": cost,
		"more": maxi(0, cost - ghost_cost), "lifted": bool(feel["lifted"]), "text": "",
	}
	var kmh: int = roundi(float(feel["speed"]) * 3.6)
	if bool(out["cures"]):
		out["text"] = "Too sharp at %d km/h. A leaning curve takes it%s." % [kmh, (", for %s more" % ToolText.money(int(out["more"]))) if p.finance.enabled else ""]
	else:
		out["text"] = "Too sharp at %d km/h, even leaning. Slow the train first%s." % [kmh, "" if flat.size == "large" else ", or use a larger curve"]
	return out


## Picks the leaning curve lean_hint offers for the ghost, as an element
## (TrackBuilder.choose "lean_curve"): the next Build builds it and the
## selection goes back to what it was. False when there is none.
func use_lean_curve() -> bool:
	var hint: Dictionary = lean_hint()
	if hint.is_empty():
		return false
	var q: TrackPiece = TrackCatalog.piece(str(hint["lean"]))
	if q == null:
		return false
	select("element", "lean_curve")
	selection["turn"] = q.hand
	selection["size"] = q.size
	selection["bank"] = q.hand * TrackCatalog.lean_level(q)
	refresh()
	return str(_ghost_cmd.get("piece", "")) == q.id


## The strip's warning when the ghost piece would ride too rough or the train
## might not make it, with what to do about it. "" when it rides fine. A
## warning never stops a tapped Build; a held one stops before a piece that
## rides too rough (rough_piece).
func rough_text() -> String:
	if lift_ends_short():
		return LIFT_SHORT
	if _estimate.is_empty():
		return ""
	if bool(_estimate.get("route", false)):
		return _route_rough()
	if bool(_estimate.get("stalls", false)):
		# Over a loop or another element a lift does not help: say what does.
		var p: TrackPiece = TrackCatalog.piece(str(_ghost_cmd.get("piece", "")))
		if p != null and not p.element.is_empty():
			var word: String = ToolText.element_word(p.element)
			return "The train may not make it over this %s. Build a higher hill first, or pick a smaller %s." % [word, word]
		return "The train may not make it up here."
	if float(_estimate.get("g_lat", 0.0)) > MAX_G_LAT:
		var lean: bool = int(selection.get("turn", 0)) != 0 and _allowed("banks", absi(int(selection.get("bank", 0))) + 1)
		var larger: bool = _larger_size(str(selection.get("size", ""))) != ""
		if lean and larger:
			return "Too sharp at this speed. Lean it, or use a larger curve."
		if lean:
			return "Too sharp at this speed. Lean it more."
		if larger:
			return "Too sharp at this speed. Use a larger curve."
		return "Too sharp at this speed. Slow the train first."
	if float(_estimate.get("g_vert", 0.0)) > MAX_G_VERT:
		return "Too hard a dip at this speed. Change slope more gently."
	return ""


## The first block brake the last test found too short to stop a train
## (TrackRide.short_blocks): {"segment", "speed", "most", "g"}, or {} when
## there is none, before a test of the track as it is now, while that test is
## still being worked out again after a load (a share a frame, as
## rough_spots), and on a track that never runs two trains. Kept until the
## track or its test changes.
func short_block() -> Dictionary:
	var ride: Ride = _ride()
	if ride == null or ride.track == null:
		return {}
	var t: TrackRide = ride.track
	var key: Array = _track_key() + [t.test_state, t.train_count]
	if key != _short_key:
		_short = {}
		if t.train_count >= 2 or t.max_trains() >= 2:
			var list: Array[Dictionary] = t.short_blocks(SORE_TICKS)
			if not list.is_empty():
				_short = list[0]
		_short_key = key if not t.record_pending() else []
	return _short


## A short block brake in words, its speed in km/h.
static func short_block_words(info: Dictionary) -> String:
	return "This block is too short to stop a train at %d km/h. Make it longer or slow the train first." % roundi(float(info.get("speed", 0.0)) * 3.6)


## Goes to the short block brake: selects its piece, brings it into view and
## says what is wrong. False when there is none.
func show_short_block() -> bool:
	var info: Dictionary = short_block()
	var ride: Ride = _ride()
	if info.is_empty() or ride == null:
		return false
	var i: int = int(info["segment"])
	if i < 0 or i >= ride.track.segments.size():
		return false
	selected_segment = i
	if host != null:
		host.follow_to(ride.track.segments[i].frame_at(ride.track.segments[i].length * 0.5).origin, true)
	say(short_block_words(info), true)
	changed.emit()
	return true


## The rough spots the last test found, worst first, each {"segment", "kind",
## "value", "limit", "cure", "by"} (TrackArea.sore_spots). Empty before a
## test of the track as it is now, and while the test's peaks are still being
## worked out (rough_pending). Kept until the track changes.
func rough_spots() -> Array[Dictionary]:
	if ride_id == 0 or park() == null:
		return []
	var key: Array = _track_key()
	if key != _sore_key:
		_sore = TrackArea.sore_spots(park(), ride_id, SORE_TICKS)
		_sore_key = key if not TrackArea.sore_pending(park(), ride_id) else []
		_sore_at = -1
	return _sore


## True while the last test's peaks are still being worked out.
func rough_pending() -> bool:
	return ride_id != 0 and park() != null and TrackArea.sore_pending(park(), ride_id)


## Goes to the next rough spot, round to the first after the last: selects
## its piece, brings it into view and says what is wrong and what to do.
## Returns the spot, or {} when there are none.
func next_rough(step: int = 1) -> Dictionary:
	var list: Array[Dictionary] = rough_spots()
	if list.is_empty():
		say("No rough spots: it rides well." if not rough_pending() else "Looking at the test...")
		return {}
	_sore_at = posmod(_sore_at + step, list.size()) if _sore_at >= 0 else (0 if step > 0 else list.size() - 1)
	var spot: Dictionary = list[_sore_at]
	var ride: Ride = _ride()
	var i: int = int(spot["segment"])
	if ride != null and ride.track != null and i >= 0 and i < ride.track.segments.size():
		selected_segment = i
		if host != null:
			host.follow_to(ride.track.segments[i].frame_at(ride.track.segments[i].length * 0.5).origin, true)
	say("%d of %d. %s" % [_sore_at + 1, list.size(), rough_words(spot)], true)
	changed.emit()
	return spot


## One rough spot in words: what is wrong, then the one change that helps.
static func rough_words(spot: Dictionary) -> String:
	var what: String = ""
	match str(spot.get("kind", "")):
		"lateral":
			what = "Too sharp here: %.1f g sideways, guests take %.1f." % [float(spot.get("value", 0.0)), float(spot.get("limit", 0.0))]
		"vertical_up":
			what = "Too hard a dip here: %.1f g, guests take %.1f." % [float(spot.get("value", 0.0)), float(spot.get("limit", 0.0))]
		"vertical_down":
			what = "Riders lift out of their seats here: %.1f g." % float(spot.get("value", 0.0))
		"slow":
			what = "The train nearly stops here."
		_:
			what = "This piece rides rough."
	var cure: String = ""
	match str(spot.get("cure", "")):
		"bank":
			cure = "Lean this turn more."
		"wider":
			cure = "Use a larger curve here."
		"longer":
			cure = "Use a longer slope change here."
		"brakes":
			cure = "Put trim brakes before it."
		"lift":
			cure = "Put the lift on this climb."
		_:
			cure = "Build a steeper drop before it." if str(spot.get("kind", "")) == "slow" else "Slow the train before it."
	return "%s %s" % [what, cure]


## The quiet part of the strip on where the coaster is heading, from what is
## built (TrackQueries.heading, kept until the track changes): "Heading for:
## a bit wild. Suits about half." Empty before the first drop, while placing
## the station, while a route shows and while the guesses are not all in.
## Below half the guests it adds one tip from the force that drives it.
func heading_text() -> String:
	if placing_station or _route_mode or ride_id == 0 or park() == null:
		return ""
	var h: Dictionary = queries.heading(park(), ride_id)
	if h.is_empty() or float(h.get("drop", 0.0)) < TrackLap.DROP_MIN or int(h.get("intensity", -1)) < 0:
		return ""
	var wild: String = ""
	for band: Array in HEAD_WORDS:
		if int(h["intensity"]) < int(band[0]):
			wild = str(band[1])
			break
	var suits: int = int(h.get("suits", -1))
	var share: String = ""
	for band: Array in SUITS_WORDS:
		if suits >= int(band[0]):
			share = str(band[1])
			break
	var words: String = "Heading for: %s. Suits %s." % [wild, share]
	if suits >= 0 and suits < SUITS_TIP_BELOW:
		if float(h.get("g_lat", 0.0)) > 1.0:
			words += " Wider, leaning turns help."
		elif float(h.get("g_vert", 1.0)) > 3.5:
			words += " Gentler dips help."
		elif float(h.get("g_vert_min", 1.0)) < -0.5:
			words += " Rounder hilltops help."
		else:
			words += " A lower drop helps."
	return words


## The strip's warning when the way home rides too rough. The route search
## takes the shortest way when no gentle one is near, and a tight turn at
## full speed makes a coaster nobody will ride. The player can still build
## it, or build a wider, leaning turn first.
func _route_rough() -> String:
	if bool(_estimate.get("stalls", false)):
		var lift: String = route_lift_words()
		return lift if not lift.is_empty() else ROUTE_STALL
	if float(_estimate.get("g_lat", 0.0)) > MAX_G_LAT:
		return ROUTE_SHARP
	if float(_estimate.get("g_vert", 0.0)) > MAX_G_VERT:
		return ROUTE_DIP
	return ""


## In route mode, when a train stops on a built climb before it reaches the
## way home and that climb can take the chain (TrackArea.stall_repair):
## words that say the climb needs it. Close judged the way home as if it had
## it (TrackCloser.lifted), so the way is good once it does; the chain is
## put on after the circuit is closed, by the player, the next step line or
## the engineer. "" otherwise.
func route_lift_words() -> String:
	if not _route_mode:
		return ""
	var fix: Dictionary = stall_fix()
	if fix.is_empty():
		return ""
	var steps: Array = (fix["command"] as Dictionary).get("commands", [])
	if steps.is_empty():
		return ""
	var piece: int = int((steps[0] as Dictionary).get("segment", 0)) + 1
	var todo: String = "carry the lift over the top" if str(fix.get("label", "")) == "Carry the lift over the top" else "make that climb a lift"
	return ROUTE_LIFT % [piece, todo]


## Every tile of the station ghost while placing it.
## The way the station being placed points (0 north to 3 west).
func station_dir() -> int:
	return _station_dir


func station_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var first: Vector2i = _station_first()
	for i: int in _station_length:
		out.append(first + World.DIRS[_station_dir] * i)
	return out


func refresh() -> void:
	_ghost_cmd = {}
	_ghost_result = null
	_ghost_segments = []
	_estimate = {}
	_reason = ""
	if placing_station:
		_refresh_station()
		changed.emit()
		return
	var ride: Ride = _ride()
	if ride == null:
		# The station was undone: back to placing one.
		ride_id = 0
		placing_station = true
		if _station_center.x < 0:
			_station_center = center_tile()
		_refresh_station()
		changed.emit()
		return
	if _cut_mode:
		_refresh_cut()
		changed.emit()
		return
	if ride.track != null and ride.track.loose_count == 0:
		_gap_words = ""
	if _closed(ride):
		if host != null and host.view != null:
			host.view.clear_ghost()
		if gates != null and gates.pending():
			gates.refresh()
		changed.emit()
		return
	# The track is open again (a cut, an Undo): the entrance and exit spots
	# wait until it is closed, so Build builds track.
	gates = null
	var p: Park = park()
	if _searching and _track_key() != _search_key:
		# The track changed under a waiting search (an undo, say): drop it.
		_searching = false
	if _route_mode:
		# A route stays only for the track it was found for. An undo or any
		# other change leaves route mode; it never searches again by itself.
		if _track_key() == _route_key and not _route_cmd.is_empty():
			_ghost_cmd = _route_cmd
		else:
			_route_mode = false
	# The chips stay while a search runs, with a route, and after a search found
	# nothing for this very track. Any other change puts them away.
	if _finish_open and not _route_mode and not _searching and _finish_failed_key != _track_key():
		_finish_open = false
		_finish_words = ""
		_forget_shown()
		_forget_base()
	# A changed track (a piece built, taken off, an undo) drops Simple's finish too.
	if not _base.is_empty() and _base_for != _track_key():
		_forget_base()
	# A changed track (a piece built, taken off, an undo) starts the list again.
	if not _shown_keys.is_empty() and _shown_for != _track_key():
		_forget_shown()
	if not _route_mode:
		_ghost_cmd = queries.next_piece(p, ride_id, at_front, selection)
		# Automatic rule 1: a modifier the next piece cannot carry turns off.
		# Not the lift while its drive carries the train on over the piece
		# (TrackRide.lift_carries): it stays on while the track climbs and over
		# the top, and turns off at the first piece down.
		var wanted_mod: String = str(selection.get("modifier", ""))
		if not wanted_mod.is_empty() and not _ghost_cmd.is_empty() and str(_ghost_cmd.get("modifier", "")) != wanted_mod and not (wanted_mod == "lift" and _lift_drives_ghost()):
			selection["modifier"] = ""
			var ghost: TrackPiece = TrackCatalog.piece(str(_ghost_cmd.get("piece", "")))
			var why_off: String = "it can't go on this piece"
			if wanted_mod == "lift" and (ghost == null or not ghost.turns_over()):
				why_off = "the track goes down here" if int(selection.get("slope", 0)) < 0 else "the climb is done"
			_note = "%s off: %s." % [wanted_mod.capitalize(), why_off]
	if _ghost_cmd.is_empty():
		_reason = _no_piece_text()
		if host != null and host.view != null:
			host.view.clear_ghost()
		changed.emit()
		return
	_ghost_result = p.check(_ghost_cmd)
	if not _ghost_result.ok:
		_reason = _refusal_text(p, _ghost_result)
	if str(_ghost_cmd.get("type", "")) == "track_build":
		_estimate = queries.estimate(p, _ghost_cmd)
		_say_stall_once()
	elif _route_mode and _ghost_result.ok:
		var judged_for: Array = [_track_key(), _ghost_cmd]
		if _route_est_for != judged_for:
			_route_est = queries.route_estimate(p, _ghost_cmd)
			_route_est["route"] = true
			_route_est_for = judged_for
		_estimate = _route_est
	_ghost_segments = queries.preview(p, _ghost_cmd)
	if _route_mode and uses_finisher() and queries.get_script() == TrackQueries:
		_ghost_segments = _finish_preview(_ghost_cmd)
	if host != null and host.view != null:
		host.view.clear_ghost()
		host.view.show_ghost_track(_ghost_segments, _ghost_result.ok, _shown_def())
		host.mark_trees(_ghost_result)
		# A refresh while another finish is looked for draws the old one faint again.
		if _searching and _route_mode:
			_faint(true)
	_keep_ghost_in_view()
	_follow_below()
	changed.emit()


# Underground (DESIGN 5.9, UX 4.8 and 4.9) ---------------------------------------

## The point the view follows under the ground: the end of the ghost, else
## the build point, else the middle of the station being placed.
## Vector3.INF when there is none.
func below_point() -> Vector3:
	if not _ghost_segments.is_empty():
		var last: TrackSegment = _ghost_segments[_ghost_segments.size() - 1]
		return last.frame_at(last.length).origin
	if placing_station:
		if _ghost_cmd.is_empty():
			return Vector3.INF
		var z: float = float(int(_ghost_cmd.get("z", 0)))
		return Vector3((_station_center.x + 0.5) * World.TILE, z, (_station_center.y + 0.5) * World.TILE)
	if ride_id == 0 or _closed(_ride()):
		return Vector3.INF
	var bp: Dictionary = queries.build_point(park(), ride_id, at_front)
	return bp["pos"] if bp.get("pos") is Vector3 else Vector3.INF


## Meters from the lowest corner of the ground down to below_point(): "6 m
## below ground" (UX 4.8). 0 on or above the ground, and in a park without
## underground building.
func below_m() -> int:
	var p: Park = park()
	if not Underground.allowed(p):
		return 0
	var at: Vector3 = below_point()
	if not at.is_finite():
		return 0
	var tile: Vector2i = Vector2i(floori(at.x / World.TILE), floori(at.z / World.TILE))
	return Underground.depth(p.world, tile, floori(at.y + 0.01))


## True when the next piece goes wholly under the ground, so it costs more
## (ECONOMY 2.4): the warning "Tunnel: costs more underground." (UX 4.9).
func digs() -> bool:
	var p: Park = park()
	if not Underground.allowed(p) or placing_station:
		return false
	for seg: TrackSegment in _ghost_segments:
		if Underground.fully_below(p.world, seg):
			return true
	return false


## The Underground view turns on by itself while the build point is below
## the ground, and goes back to the player's switch when it comes up.
func _follow_below() -> void:
	if host != null:
		host.show_below(below_m() > 0, below_point())


## Keeps the train in view during a test (UX 4.20).
func frame(_now_ms: int) -> void:
	# The mark on the selected piece. Cheap while nothing changed.
	if host != null and host.view != null:
		host.view.show_piece(ride_id, selected_segment if selected_segment >= 0 or not _route_mode or _finish_take_off <= 0 else take_off_mark())
	if ride_id != 0 and park() != null and TrackArea.sore_pending(park(), ride_id):
		# The test is run again on a copy for its peaks, a share a frame.
		_sore_key = []
		rough_spots()
		if not TrackArea.sore_pending(park(), ride_id):
			changed.emit()
	if ride_id != 0 and queries.heading_pending():
		# A long track's "Heading for" is guessed a few pieces a frame.
		queries.heading(park(), ride_id)
		if not queries.heading_pending():
			changed.emit()
	if _searching:
		# The first frame after the tap draws the message; the next ones search.
		if _search_wait > 0:
			_search_wait -= 1
		else:
			_search_slice()
	var ride: Ride = _ride()
	if ride == null or ride.track == null or not _testing(ride) or host == null or not host.follow:
		return
	host.keep_in_view(ride.track.car_transform(0, 0).origin)


## After a change of the ghost: when it left the free view, bring it back.
func _keep_ghost_in_view() -> void:
	if host == null or ride_id == 0 or _ghost_segments.is_empty() or not host.follow:
		return
	# A finish is framed whole, once, when it is found (_fit_finish).
	if _route_mode and uses_finisher():
		return
	var cam: CameraRig = host.camera()
	if cam == null or cam.camera() == null or not cam.camera().is_inside_tree():
		return
	var bp: Dictionary = queries.build_point(park(), ride_id, at_front)
	if not (bp.get("pos") is Vector3):
		return
	var last: TrackSegment = _ghost_segments[_ghost_segments.size() - 1]
	var free: Rect2 = host.free_view().grow(-minf(host.free_view().size.x, host.free_view().size.y) * 0.08)
	if free.has_point(cam.to_screen(bp["pos"] as Vector3)) and free.has_point(cam.to_screen(last.frame_at(last.length).origin)):
		return
	_fit_ghost()


## The coaster being built, for the look of the preview.
func _shown_def() -> RideDef:
	var ride: Ride = _ride()
	return ride.def if ride != null else park().defs.ride(def_id)


## Shuttles (DESIGN 9.5) --------------------------------------------------------

## What a shuttle track still needs before Finish the track, as the next step
## in words, or "" when it is ready (or the ride is not a shuttle). Pure.
func shuttle_next_step() -> String:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or not ride.track.shuttle() or _closed(ride):
		return ""
	var t: TrackRide = ride.track
	match t.shuttle_shape():
		"":
			return ""
		"shuttle_closed":
			return "The two ends meet. A shuttle needs two spikes that stay apart: take a piece off."
		"no_launch":
			return "Add a launch: tap Extras, choose Launch, then build a straight."
	# A spike is missing: the end being built first, then the other one.
	var front_ok: bool = t.front_count >= 1 and t.segments[t.front_count].slope_out >= 2
	var back_ok: bool = t.back_count >= 1 and t.segments[t.front_count + 1].slope_in <= -2
	if front_ok if at_front else back_ok:
		return "Now the other end: tap Switch end and add a spike there."
	return "Add a spike at this end: Steep up, then build until it climbs steeply."


## Brake pieces a shuttle wants next to its station: one for each 4 m/s of
## launch speed (6 at the usual 24 m/s). The train comes home at up to the
## launch speed, less what the spikes and the air take, and a brake takes
## off 5 m/s each second (TrackRide.BRAKE_DECEL). A plain rule, checked on
## the twin spike: 2 pieces let it in too fast, 6 stop it.
const SHUTTLE_BRAKE_PER_MS: float = 4.0
const BRAKE_HINT: String = "Add brakes next to the station so the train comes in slowly."


## True when a shuttle has both spikes and its launch (shuttle_shape() is "")
## but fewer brake pieces next to the station than SHUTTLE_BRAKE_PER_MS asks
## for. Pure.
func shuttle_brakes_short() -> bool:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or not ride.track.shuttle() or ride.track.shuttle_shape() != "":
		return false
	var t: TrackRide = ride.track
	var want: int = ceili(t.launch_speed / SHUTTLE_BRAKE_PER_MS)
	return station_brakes() < want


## The brake pieces in an unbroken row from the station, on both sides. Pure.
func station_brakes() -> int:
	var ride: Ride = _ride()
	if ride == null or ride.track == null:
		return 0
	var t: TrackRide = ride.track
	var n: int = 0
	for k: int in range(1, t.front_count + 1):
		if t.segments[k].flags & TrackSegment.FLAG_BRAKE == 0:
			break
		n += 1
	for k: int in range(t.segments.size() - 1, t.front_count, -1):
		if t.segments[k].flags & TrackSegment.FLAG_BRAKE == 0:
			break
		n += 1
	return n


## Finish the track for a shuttle: one command, one undo. When something is
## missing it says what, and nothing is built. False when nothing happened.
func finish_shuttle() -> bool:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or not ride.track.shuttle() or _closed(ride) or host == null:
		return false
	var next: String = shuttle_next_step()
	if not next.is_empty():
		say(next)
		return false
	if _waits():
		return false
	var name: String = ride.name if not ride.name.is_empty() else "Track"
	_note = ""
	var result: CommandResult = host.run(TrackArea.track_finish(ride_id), "%s, finish the track" % name, ride_id)
	if not result.ok:
		say(ToolText.reason(park(), result))
		refresh()
		return false
	refresh()
	_start_gates()
	if gates != null and gates.pending():
		say("Track finished. Place the entrance and exit, then Test.", true)
	else:
		say("Track finished. " + NEEDS_TEST, true)
	return true


## Cut out (UX 4.18) -----------------------------------------------------------

const FINISH_BUTTON: String = "Finish it for me"
const GAP_WORDS: String = "Gap in the track. Build on, then tap Finish it for me."
const LOW_WORDS: String = "Too low to level out here. Take a piece off."
const DEAD_END_WORDS: String = "No way fits from here. Take a piece or two off and turn."
## When the land's edge cuts the open end off from the station ("land"),
## and the park has land for sale (LAND_WORDS) or none (FENCE_WORDS).
const LAND_WORDS: String = "Your land cuts this end off. Buy more with Land, or turn."
const FENCE_WORDS: String = "Your land cuts this end off. Take a piece or two off and turn."
## When the closing search runs out before it finds a way ("far").
const FAR_WORDS: String = "The way back is too long to find. Build closer to the station."
const FAR_TURN_WORDS: String = "The way back is too long to find. Turn toward the station."
const FAR_HIGH_WORDS: String = "The way back is too long to find. Come down, then build closer."
enum Wait { NONE, RIDERS, TRAIN, PAUSED, BROKEN, CRASHED, STOPPED, OPEN }
## True for touch words ("Tap Play"), false for the mouse ("Click Play"). The
## panel sets it.
var touch_words: bool = true
const WAIT_BROKEN: String = "The ride has broken down. A mechanic has to fix it first."
const WAIT_BROKEN_HIRE: String = "The ride has broken down and no mechanic works here. Hire one to fix it."
const WAIT_BROKEN_WAGE: String = "The ride has broken down and no mechanic works here. One costs %s a month."
const WAIT_STOPPED: String = "A train stopped on the track. Run a test to bring the trains home."
const WAIT_CRASHED: String = "The train crashed. Clear it in the ride panel first."
## What the builder says while riders (or a train on the move) hold the track.
const WAIT_RIDERS: String = "Waiting for the riders to get off."
const WAIT_TRAIN: String = "Waiting for the train to stop."
const NEEDS_TEST: String = "It needs a test before it opens."


## Why the last test failed, while the track is still as it was then (no
## piece, modifier or speed changed since): the strip says it on its main
## line in place of "Circuit closed." and NEEDS_TEST, until the first
## change. "" otherwise.
func failed_words() -> String:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or ride.test_fail.is_empty() or _testing(ride):
		return ""
	var tr: TrackRide = ride.track
	if not tr.is_circuit_complete() or tr.test_state != TrackRide.TestState.FAILED or not tr.test_is_current():
		return ""
	return ride.test_fail


## True while the player is picking pieces to cut out.
func cutting() -> bool:
	return _cut_mode


## Starts Cut out. A piece already chosen (tapped for its popover) is the
## first piece; else the next tap chooses it.
func start_cut() -> void:
	var ride: Ride = _ride()
	if placing_station or ride == null or ride.track == null:
		return
	_cut_mode = true
	_route_mode = false
	_searching = false
	_cut_from = selected_segment if selected_segment >= 1 and selected_segment < ride.track.segments.size() else -1
	_cut_to = -1
	refresh()


## A tap on a built piece while cutting: the first tap picks the first piece,
## the next one the last (the same piece again cuts just that one), and a tap
## after that moves the last piece.
func cut_tap(segment: int) -> void:
	var ride: Ride = _ride()
	if not _cut_mode or ride == null or ride.track == null or segment < 0 or segment >= ride.track.segments.size():
		return
	if ride.track.segments[segment].flags & TrackSegment.FLAG_STATION != 0:
		# The station never goes: say so and keep what was chosen.
		_cut_result = null
		_cut_text = ToolText.reason(park(), CommandResult.failure("station"))
		_cut_bad = true
		changed.emit()
		return
	# selected_segment stays: a new one would open the piece's effects card.
	if _cut_from < 0:
		_cut_from = segment
	else:
		_cut_to = segment
	refresh()


## The span chosen so far, first and last piece in ride order, or (-1, -1)
## before the second tap.
func cut_span() -> Vector2i:
	if _cut_from < 0 or _cut_to < 0:
		return Vector2i(-1, -1)
	return Vector2i(mini(_cut_from, _cut_to), maxi(_cut_from, _cut_to))


## True when the chosen span can be cut out now.
func cut_ready() -> bool:
	return _cut_mode and _cut_result != null and _cut_result.ok


## The button's words while cutting: "Cut out 9 pieces".
func cut_label() -> String:
	if not cut_ready():
		return "Cut out"
	return "Cut out %s" % ToolText.count(int(_cut_result.data.get("pieces", 0)), "piece", "pieces")


## Takes the chosen span out: one command, one undo. The build point goes to
## the near end of the gap. False when nothing was cut.
func cut_out() -> bool:
	var ride: Ride = _ride()
	if not cut_ready() or ride == null or _waits():
		return false
	var span: Vector2i = cut_span()
	var pieces: int = span.y - span.x + 1
	var name: String = ride.name if not ride.name.is_empty() else "Track"
	var result: CommandResult = host.run(TrackArea.track_cut(ride_id, span.x, span.y), "%s, cut out %s" % [name, ToolText.count(pieces, "piece", "pieces")], ride_id)
	if not result.ok:
		_cut_text = ToolText.reason(park(), result)
		refresh()
		return false
	_leave_cut()
	at_front = true
	if bool(result.data.get("gap", false)):
		_gap_words = "Gap of %s. Build on, then tap Finish it for me." % ToolText.count(pieces, "piece", "pieces")
		say(_gap_words, true)
	else:
		say("Took out %s." % ToolText.count(pieces, "piece", "pieces"), true)
	refresh()
	_follow_build_point(true)
	return true


func _leave_cut() -> void:
	_cut_mode = false
	_cut_from = -1
	_cut_to = -1
	_cut_result = null
	_cut_text = ""
	_cut_bad = false
	selected_segment = -1


## Checks the chosen span and marks it: the tiles under it hatched, as for
## Demolish, with the piece count and refund on the strip; a refused span
## says why before anything happens.
func _refresh_cut() -> void:
	var ride: Ride = _ride()
	_cut_result = null
	_cut_bad = false
	if host != null and host.view != null:
		host.view.clear_ghost()
	if ride == null or ride.track == null:
		_cut_text = ""
		return
	if _cut_from < 0:
		_cut_text = "Tap the first piece to take out."
		return
	var span: Vector2i = cut_span()
	if span.x < 0:
		_cut_text = "Now tap the last piece to take out, or the same one again for just that piece."
		_mark_span(ride.track, Vector2i(_cut_from, _cut_from))
		return
	_cut_result = park().check(TrackArea.track_cut(ride_id, span.x, span.y))
	if not _cut_result.ok:
		_cut_text = ToolText.reason(park(), _cut_result)
		_cut_bad = true
		return
	var words: String = ToolText.count(int(_cut_result.data.get("pieces", span.y - span.x + 1)), "piece", "pieces")
	if park().finance.enabled:
		words += ", refund %s" % ToolText.money(_cut_result.refund)
	_cut_text = words + ". Tap Cut out."
	_mark_span(ride.track, span)


## Hatches the tiles under pieces a to b, as Demolish marks what it takes,
## and draws the rails and supports of those pieces over everything in red
## and cream stripes with a mark at both ends, so a span high in the air
## reads too.
func _mark_span(t: TrackRide, span: Vector2i) -> void:
	if host == null or host.view == null:
		return
	host.view.show_tiles(span_tiles(t, span), false)
	host.view.show_track_span(ride_id, span.x, span.y)


## The ground tiles under pieces a to b, each once. Pure.
static func span_tiles(t: TrackRide, span: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: int in range(maxi(0, span.x), mini(span.y, t.segments.size() - 1) + 1):
		var seg: TrackSegment = t.segments[k]
		var d: float = 0.0
		while d <= seg.length:
			var at: Vector3 = seg.position_at(d)
			var tile: Vector2i = Vector2i(floori(at.x / World.TILE), floori(at.z / World.TILE))
			if not out.has(tile):
				out.append(tile)
			d += World.TILE * 0.5
	return out


func _ride() -> Ride:
	if ride_id == 0 or park() == null:
		return null
	return park().rides.ride(ride_id)


func _closed(ride: Ride) -> bool:
	return ride.track != null and ride.track.is_circuit_complete()


func _testing(ride: Ride) -> bool:
	return ride.state == Ride.State.TESTING or (ride.track != null and ride.track.test_state == TrackRide.TestState.RUNNING)


func _default_selection() -> Dictionary:
	var size: String = "medium" if _allowed("sizes", "medium") else "small"
	# Types with long slope changes start on the large size, which picks them
	# (TrackBuilder.choose): a tall, fast coaster needs the long bends.
	if has_family("long_slope") and _allowed("sizes", "large"):
		size = "large"
	return TrackBuilder.target(0, 0, 0, size)


## The words for a refused piece. Steep climbs get the type's own sentence.
func _refusal_text(p: Park, result: CommandResult) -> String:
	if result.error == "terrain" and not placing_station and _going_down():
		# Going down into the ground there is no "higher". A steeper slope
		# than the end's has a gentler way on; else the drop has to level out
		# sooner.
		var ride: Ride = _ride()
		var end_slope: int = int(ride.track.end_state(at_front)["slope"]) if ride != null and ride.track != null else 0
		# Only a steep drop (-2 or -3) has a gentler Down to pick. Down itself, on a
		# level end, has no gentler way but Flat.
		if int(selection.get("slope", 0)) < end_slope and int(selection.get("slope", 0)) < -1:
			return "The ground is in the way of a steeper drop. Pick Down, or Flat to level out."
		return "The ground is in the way. Undo the last piece, then pick Flat one piece sooner."
	if result.error == "too_steep":
		return "Too steep a climb for %s. Use a gentler slope, or build it going down." % vehicles()
	# The shared sentences say "coaster": a boat or kart ride is a ride.
	return ToolText.reason(p, result).replace("this coaster", "this %s" % noun())


## True when the ghost piece ends going down lower above the ground than the
## gentlest way back to flat needs, in a park that can't dig (with
## underground building the track would go on in a tunnel). Pure.
func no_room_to_level() -> bool:
	if placing_station or _route_mode or _ghost_result == null or not _ghost_result.ok:
		return false
	if park() == null or park().world.underground:
		return false
	var p: TrackPiece = TrackCatalog.piece(str(_ghost_cmd.get("piece", "")))
	if p == null or p.slope_out >= 0:
		return false
	var end: int = _end_height()
	# With the large size kept from a curve, Flat picks the long slope changes
	# (TrackBuilder.next_piece), so the way back to flat is longer.
	var long: bool = str(selection.get("size", "")) == "large"
	return end > -9999 and end < level_out_drop(p.slope_out, long)


## Meters the track drops from this downward slope back to flat, with the
## shortest transition pieces, or the long ones where they exist when long is
## set. Pure.
static func level_out_drop(slope: int, long: bool = false) -> int:
	var need: int = 0
	var s: int = slope
	while s < 0:
		var id: String = "slope_m%d_%s" % [-s, "0" if s == -1 else "m%d" % (-s - 1)]
		var q: TrackPiece = TrackCatalog.piece(id)
		if long and TrackCatalog.piece(id + "_long") != null:
			q = TrackCatalog.piece(id + "_long")
		if q == null:
			return need
		need += absi(q.rise)
		s += 1
	return need


## True when the open end runs downhill, or the ghost goes lower than it.
func _going_down() -> bool:
	var ride: Ride = _ride()
	if ride == null or ride.track == null or ride.track.segments.is_empty():
		return false
	var e: Dictionary = ride.track.end_state(at_front)
	if int(e["slope"]) < 0:
		return true
	return _ghost_result != null and _ghost_result.data.has("end_height") and int(_ghost_result.data["end_height"]) < int(e["z"])


## What rides on the track, for sentences: "boats", "karts", "trains".
func vehicles() -> String:
	var d: RideDef = _shown_def()
	if d == null:
		return "trains"
	if str(d.track.get("drive", "")) == "current":
		return "rafts" if d.id == "river_rapids" else "boats"
	if d.id == "go_karts":
		return "karts"
	if d.id == "mini_railway":
		return "trains"
	if d.id == "monorail":
		return "cars"
	if d.category == "coaster":
		return "trains"
	return "cars"


## "coaster" for a coaster type and "ride" for the other tracked rides (karts,
## boats, a monorail), for the sentences that name what is being built.
func noun() -> String:
	var d: RideDef = _shown_def()
	return "coaster" if d == null or d.category == "coaster" else "ride"


## True when the coaster type being built lists this track family (the type
## definition, def.track["families"]).
func has_family(family: String) -> bool:
	var d: RideDef = _shown_def()
	if d == null:
		return false
	var list: Variant = d.track.get("families")
	return list is Array and (list as Array).has(family)


## The speeds the player may set on the ride being built: one entry for each of
## "lift", "launch" and "drive" the type has. {"which", "min", "max", "now"},
## all in tenths of a meter per second. Empty when the type has none.
func speeds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ride: Ride = _ride()
	var d: RideDef = _shown_def()
	if d == null:
		return out
	for which: String in ["launch", "lift", "drive"]:
		var limits: Vector2i = TrackArea.speed_limits(d, which)
		if limits.y <= 0:
			continue
		var now: int = TrackArea.speed_of(ride.track, which) if ride != null and ride.track != null else limits.x
		out.append({"which": which, "min": limits.x, "max": limits.y, "now": clampi(now, limits.x, limits.y)})
	return out


## Sets one of the speeds, in tenths of a meter per second. One undo entry.
func set_speed(which: String, tenths: int) -> bool:
	var ride: Ride = _ride()
	if ride == null or _waits():
		return false
	var result: CommandResult = host.run(TrackArea.track_speed(ride_id, which, tenths), "%s, speed" % ride.name, ride_id)
	if result.ok:
		changed.emit()
	return result.ok


## Whether a value is allowed by TrackBuilder.options(). Unknown means allowed.
func _allowed(group: String, value: Variant) -> bool:
	var opts: Dictionary = options()
	var entry: Variant = opts.get(group)
	if entry == null:
		return true
	if entry is Array:
		var list: Array = entry
		return list.has(value) or list.has(str(value))
	if entry is PackedStringArray:
		return (entry as PackedStringArray).has(str(value))
	if entry is Dictionary:
		var d: Dictionary = entry
		var state: Variant = d.get(value, d.get(str(value)))
		if state == null:
			return false
		if state is bool:
			return state
		if state is Dictionary:
			return str((state as Dictionary).get("state", "ok")) == "ok"
		return str(state) == "ok"
	return true


## The next allowed size above this one, or "".
func _larger_size(current: String) -> String:
	var i: int = SIZES.find(current)
	for j: int in range(i + 1, SIZES.size()):
		if _allowed("sizes", SIZES[j]):
			return SIZES[j]
	return ""


## On picking a curve, starts it at a size and lean that ride well at the
## estimated speed (UX 4.10): the size picked so far first, leaning more
## before going larger. When nothing rides well, the gentlest is kept. Only
## lean that the type allows, and none added when bank does not follow turn.
## The player can still change both.
## One estimate gives the speed at the build point; each candidate curve is
## then judged by its own forces at that speed, which is cheap (review L6).
func _suit_speed() -> void:
	if ride_id == 0 or selection.is_empty():
		return
	var p: Park = park()
	var first: Dictionary = queries.next_piece(p, ride_id, at_front, selection)
	if first.is_empty():
		return
	var est: Dictionary = queries.estimate(p, first)
	if not (est.get("speed") is float or est.get("speed") is int):
		return
	var speed: float = float(est["speed"])
	var turn: int = int(selection["turn"])
	var sizes: PackedStringArray = PackedStringArray([str(selection["size"])])
	var bigger: String = _larger_size(str(selection["size"]))
	while not bigger.is_empty():
		sizes.append(bigger)
		bigger = _larger_size(bigger)
	var banks: Array[int] = [int(selection["bank"])]
	if bank_follows_turn:
		for lean: int in [1, 2]:
			if lean > absi(banks[0]) and _allowed("banks", lean):
				banks.append(lean * turn)
	var best: Dictionary = {}
	var best_g: float = INF
	for size: String in sizes:
		for bank: int in banks:
			var wanted: Dictionary = selection.duplicate()
			wanted["size"] = size
			wanted["bank"] = bank
			var piece: String = queries.turn_piece(p, ride_id, wanted)
			if piece.is_empty():
				continue
			var f: Dictionary = queries.forces(piece, speed)
			if f.is_empty():
				continue
			var g: float = float(f.get("g_lat", 0.0))
			if g <= MAX_G_LAT and float(f.get("g_vert", 0.0)) <= MAX_G_VERT:
				selection["size"] = size
				selection["bank"] = bank
				return
			if g < best_g:
				best_g = g
				best = {"size": size, "bank": bank}
	if not best.is_empty():
		selection["size"] = best["size"]
		selection["bank"] = best["bank"]


## A curve size with no leaning version (the tight curve) drops the lean that
## Bank follows turn gave it, or the ghost would have no piece after the lean
## change. Only lean this size and type have is kept.
func _fit_bank() -> void:
	if ride_id == 0 or selection.is_empty() or int(selection.get("turn", 0)) == 0 or not str(selection.get("element", "")).is_empty():
		return
	var bank: int = int(selection["bank"])
	while bank != 0:
		var wanted: Dictionary = selection.duplicate()
		wanted["bank"] = bank
		if not queries.turn_piece(park(), ride_id, wanted).is_empty():
			break
		bank -= signi(bank)
	selection["bank"] = bank


func _next_size(current: String) -> String:
	var allowed: PackedStringArray = PackedStringArray()
	for s: String in SIZES:
		if _allowed("sizes", s):
			allowed.append(s)
	if allowed.is_empty():
		return current
	var i: int = allowed.find(current)
	return allowed[(i + 1) % allowed.size()]


func _select_station(key: String, value: Variant) -> void:
	match key:
		"turn":
			var turn: int = int(value)
			if turn == 0:
				_station_dir = (_station_dir + 2) % 4
			else:
				_station_dir = (_station_dir + (1 if turn > 0 else 3)) % 4
		"slope":
			_station_raise += signi(int(value))
		"bank":
			var bank: int = int(value)
			if bank == 0:
				_station_length = STATION_START
			else:
				_station_length = clampi(_station_length + signi(bank), STATION_MIN, STATION_MAX)
	refresh()


func _station_first() -> Vector2i:
	@warning_ignore("integer_division")
	return _station_center - World.DIRS[_station_dir] * ((_station_length - 1) / 2)


func _station_command() -> Dictionary:
	var first: Vector2i = _station_first()
	var w: World = park().world
	var base: int = 0
	for t: Vector2i in station_tiles():
		if w.in_map(t):
			base = maxi(base, w.tile_top(t))
	return TrackArea.track_start(def_id, first.x, first.y, maxi(base + _station_raise, 0), _station_dir, _station_length)


func _refresh_station() -> void:
	var p: Park = park()
	if _station_center.x < 0:
		_station_center = center_tile()
	_ghost_cmd = _station_command()
	_ghost_result = p.check(_ghost_cmd)
	_reason = "" if _ghost_result.ok else ToolText.reason(p, _ghost_result)
	_walled_station()
	_ghost_segments = queries.preview(p, _ghost_cmd)
	if host != null and host.view != null:
		host.view.clear_ghost()
		# One ghost at a time: the station pieces, else the tiles it covers.
		if not _ghost_segments.is_empty():
			host.view.show_ghost_track(_ghost_segments, _ghost_result.ok, _shown_def())
		else:
			host.view.show_tiles(station_tiles(), _ghost_result.ok)
		host.mark_trees(_ghost_result)
	_follow_below()


## The amber line for the station ghost, or "": the end of a station put here
## that no way back can reach, and what stands in the way, as the builder says
## it once the station is built (walled_words). Build station stays on: it
## is a warning, not a refusal. Only for a ghost that fits, and never in the
## tutorial park, whose card asks for one spot and whose marked spot always
## closes. Shuttles and lines never close: TrackCloser.station_walled says
## nothing for them.
func station_warning() -> String:
	if not placing_station or _ghost_result == null or not _ghost_result.ok:
		return ""
	# The panel asks a few times a second: a ghost that has rested gets its line.
	if not _walled_wait.is_empty() and (not _dragging or Time.get_ticks_msec() - _walled_moved_ms >= WALLED_REST_MS):
		_work_walled()
	return _walled_text


func _walled_station() -> void:
	var p: Park = park()
	if _ghost_result == null or not _ghost_result.ok:
		return
	if Tutorial.is_tutorial(p):
		_walled_key = []
		_walled_wait = []
		_walled_text = ""
		return
	var key: Array = _walled_key_of(_ghost_cmd)
	if key == _walled_key:
		_walled_wait = []
		return
	# The old line was for another spot.
	_walled_key = []
	_walled_text = ""
	_walled_wait = key
	_walled_moved_ms = Time.get_ticks_msec()
	if not _dragging:
		_work_walled()


## The key a station ghost's line is kept under: its command, and the ground,
## land, map edge and research it was worked out for.
func _walled_key_of(command: Dictionary) -> Array:
	var p: Park = park()
	return [command.duplicate(), p.world.shape_version, p.world.land_version, p.world.edge_version, p.research.done.size()]


## Works out the line for the ghost that waits (_walled_wait).
func _work_walled() -> void:
	var walled: Dictionary = TrackCloser.station_walled(park(), _walled_wait[0])
	_walled_key = _walled_wait
	_walled_wait = []
	_walled_text = "" if walled.is_empty() else walled_words(str(walled["end"]), str(walled["by"]), true)


func _build_station() -> bool:
	if _ghost_result == null or not _ghost_result.ok:
		say(_reason if not _reason.is_empty() else "The station can't go here.")
		return false
	var name: String = park().defs.ride(def_id).name if park().defs.ride(def_id) != null else "Ride"
	var result: CommandResult = host.run(_ghost_cmd, "%s, station" % name, 0)
	if not result.ok:
		refresh()
		return false
	ride_id = int(result.data.get("id", 0))
	host.retag_undo(0, ride_id)
	placing_station = false
	at_front = true
	selection = _default_selection()
	refresh()
	_follow_build_point(true)
	return ride_id != 0


## The station's first spot: the free, level, owned place nearest the middle of
## the free view, along the screen's long axis or turned a quarter when only
## that fits. Searched in rings, first for a spot with open land in front of
## the station and to one side (ROOM_AHEAD), so Build station is the only
## touch most players need (UX 4.3); then for any spot that fits. Falls back
## to the middle when none is near. A spot the ghost would warn about
## (station_warning) is passed over for a near one that fits and does not
## (SPOT_LOOKS, SPOT_TRIES), else kept; not in the tutorial park, whose card
## asks for its own spot.
func _find_station_spot() -> Vector2i:
	return _station_spot_near(center_tile())


## The search of _find_station_spot around center. Leaves _station_center and
## _station_dir at the spot, and the ghost's line for it worked out when it
## was judged. What each tile near holds is noted first, in one pass
## (_spot_note), so each spot is a few reads and the search stays inside one
## frame on a hill too.
func _station_spot_near(center: Vector2i) -> Vector2i:
	_spot_note(center)
	var spot: Vector2i = _spot_search(center)
	_spot_states = PackedInt32Array()
	_spot_sums = PackedInt32Array()
	return spot


## The rings of _station_spot_near, read from the notes _spot_note made.
func _spot_search(center: Vector2i) -> Vector2i:
	var p: Park = park()
	var start_dir: int = _station_dir
	var judge: bool = _spot_tries > 0 and not Tutorial.is_tutorial(p)
	_spot_judged = 0
	_spot_extra_us = 0
	var warned_at: int = 0
	# The first spot that fits while it warns: [center, dir, key, line].
	var first: Array = []
	var judged: Array = []
	var looks: int = 0
	# Per place and heading: 0 not asked yet, 1 no, 2 yes. Being level and the
	# command check are the same in both rounds, so the second asks neither again.
	var square: int = 2 * STATION_SEARCH + 1
	var level: PackedByteArray = PackedByteArray()
	level.resize(square * square * 2)
	level.fill(0)
	var allowed: PackedByteArray = level.duplicate()
	for need_room: bool in [true, false]:
		for r: int in STATION_SEARCH + 1:
			for at: Vector2i in _ring(center, r):
				if not p.world.in_map(at):
					continue
				_station_center = at
				var k: int = ((at.y - center.y + STATION_SEARCH) * square + at.x - center.x + STATION_SEARCH) * 2
				for turn: int in 2:
					_station_dir = (start_dir + turn) % 4
					if not first.is_empty():
						looks += 1
						if looks > _spot_looks:
							_spot_extra_us = Time.get_ticks_usec() - warned_at
							return _first_spot(first)
					# The quick look first: most places on a hill end there.
					if level[k + turn] == 0:
						level[k + turn] = 2 if _spot_level() else 1
					if level[k + turn] == 1:
						continue
					if need_room and not _spot_room():
						continue
					if allowed[k + turn] == 0:
						allowed[k + turn] = 2 if _station_allowed() else 1
					if allowed[k + turn] == 1:
						continue
					if not judge:
						return _station_center
					# A spot with room was judged in the first round.
					if judged.has([_station_center, _station_dir]):
						continue
					judged.append([_station_center, _station_dir])
					_spot_judged += 1
					_walled_wait = _walled_key_of(_station_command())
					_work_walled()
					if _walled_text.is_empty():
						if not first.is_empty():
							_spot_extra_us = Time.get_ticks_usec() - warned_at
						return _station_center
					if first.is_empty():
						first = [_station_center, _station_dir, _walled_key, _walled_text]
						warned_at = Time.get_ticks_usec()
					if _spot_judged > _spot_tries:
						_spot_extra_us = Time.get_ticks_usec() - warned_at
						return _first_spot(first)
	if not first.is_empty():
		_spot_extra_us = Time.get_ticks_usec() - warned_at
		return _first_spot(first)
	_station_dir = start_dir
	_station_center = center
	return center


## The tiles on the square ring r tiles out from center, in the order the
## search has always looked at them: row by row from the top, left to right.
static func _ring(center: Vector2i, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(center.y - r, center.y + r + 1):
		if absi(y - center.y) == r:
			for x: int in range(center.x - r, center.x + r + 1):
				out.append(Vector2i(x, y))
		else:
			out.append(Vector2i(center.x - r, y))
			out.append(Vector2i(center.x + r, y))
	return out


## The first spot search's notes on the tiles round its middle (_spot_note):
## -1 not clear, else the tile's low corner times 2, plus 1 when the tile is
## level. Clear is what _station_level and _room_ahead ask of each tile: on
## the map, the park's, dry, and World.blocker finds nothing from its low
## corner up STATION_CLEARANCE. And how many tiles are not clear in the
## rectangle from the square's corner to each tile (a summed table, one row
## and column wider), so the room ahead of a spot is a few reads. The square
## reaches as far as the room ahead of the search's farthest spot.
var _spot_states: PackedInt32Array = PackedInt32Array()
var _spot_sums: PackedInt32Array = PackedInt32Array()
var _spot_origin: Vector2i = Vector2i.ZERO
var _spot_side: int = 0


## Notes every tile of the search square round center. The tests of
## World.blocker from the low corner, read from the world's arrays, about five
## times as fast as through its functions: on the map, the park's, dry, not
## cut into a slope (unless the park builds under the ground), and no element
## in the way (tests/tools/test_track_walled.gd holds it to the plain checks).
## 2 to 4 ms on the PC. Pure but for the notes.
func _spot_note(center: Vector2i) -> void:
	var w: World = park().world
	@warning_ignore("integer_division")
	var back: int = (_station_length - 1) / 2
	var reach: int = STATION_SEARCH + maxi(_station_length + ROOM_AHEAD - 1 - back, ROOM_SIDE)
	_spot_origin = center - Vector2i(reach, reach)
	_spot_side = 2 * reach + 1
	var n: int = _spot_side
	_spot_states.resize(n * n)
	_spot_sums.resize((n + 1) * (n + 1))
	_spot_sums.fill(0)
	var owned: PackedByteArray = w.owned
	var water: PackedInt32Array = w.water
	var corners: PackedInt32Array = w.corners
	var cw: int = w.width + 1
	for y: int in n:
		var ty: int = _spot_origin.y + y
		var row: int = 0
		for x: int in n:
			var tx: int = _spot_origin.x + x
			var s: int = -1
			if tx >= 0 and ty >= 0 and tx < w.width and ty < w.height and owned[ty * w.width + tx] == 1:
				var c: int = ty * cw + tx
				var low: int = mini(mini(corners[c], corners[c + 1]), mini(corners[c + cw], corners[c + cw + 1]))
				var top: int = maxi(maxi(corners[c], corners[c + 1]), maxi(corners[c + cw], corners[c + cw + 1]))
				if water[ty * w.width + tx] <= low and (low >= top or w.underground) and w.element_blocker(Vector2i(tx, ty), low, low + STATION_CLEARANCE).is_empty():
					s = low * 2 + (1 if low == top else 0)
			_spot_states[y * n + x] = s
			if s < 0:
				row += 1
			_spot_sums[(y + 1) * (n + 1) + x + 1] = _spot_sums[y * (n + 1) + x + 1] + row


## _station_level from the notes: every station tile clear, level and at the
## first one's height, so all of them noted the same. Pure.
func _spot_level() -> bool:
	var fwd: Vector2i = World.DIRS[_station_dir]
	var at: Vector2i = _station_first() - _spot_origin
	var i: int = at.y * _spot_side + at.x
	var s: int = _spot_states[i]
	if s < 0 or (s & 1) == 0:
		return false
	var step: int = fwd.y * _spot_side + fwd.x
	for k: int in range(1, _station_length):
		i += step
		if _spot_states[i] != s:
			return false
	return true


## _room_ahead from the notes, for a spot _spot_level found level: the band
## on either side is the rectangle from the station's first tile to its far
## corner, less the station's own tiles, which are clear. Pure.
func _spot_room() -> bool:
	var fwd: Vector2i = World.DIRS[_station_dir]
	var first: Vector2i = _station_first() - _spot_origin
	var far: Vector2i = first + fwd * (_station_length + ROOM_AHEAD - 1)
	for side: int in [1, 3]:
		var corner: Vector2i = far + World.DIRS[(_station_dir + side) % 4] * ROOM_SIDE
		if _spot_count(Vector2i(mini(first.x, corner.x), mini(first.y, corner.y)), Vector2i(maxi(first.x, corner.x), maxi(first.y, corner.y))) == 0:
			return true
	return false


## How many tiles from lo to hi (both in, square coordinates) are not clear.
func _spot_count(lo: Vector2i, hi: Vector2i) -> int:
	var n: int = _spot_side + 1
	return _spot_sums[(hi.y + 1) * n + hi.x + 1] - _spot_sums[lo.y * n + hi.x + 1] - _spot_sums[(hi.y + 1) * n + lo.x] + _spot_sums[lo.y * n + lo.x]


## Puts the station back at the first spot that fits, with its line.
func _first_spot(first: Array) -> Vector2i:
	_station_center = first[0]
	_station_dir = int(first[1])
	_walled_key = first[2]
	_walled_text = str(first[3])
	return _station_center


## Tiles of open land the first station spot wants in front of its front end,
## and beside the station and that run on one side, for a first hill and a
## turn (UX 4.3).
const ROOM_AHEAD: int = 10
const ROOM_SIDE: int = 6


## True when the land in front of the station, ROOM_AHEAD tiles long, and a
## band ROOM_SIDE tiles wide beside the station and that run, on its left or
## its right, is on the map, owned, dry and has nothing built on it. Pure.
func _room_ahead() -> bool:
	var w: World = park().world
	var fwd: Vector2i = World.DIRS[_station_dir]
	var first: Vector2i = _station_first()
	for side: int in [1, 3]:
		var right: Vector2i = World.DIRS[(_station_dir + side) % 4]
		var open: bool = true
		for a: int in range(0, _station_length + ROOM_AHEAD):
			for b: int in range(0, ROOM_SIDE + 1):
				if a < _station_length and b == 0:
					continue
				var t: Vector2i = first + fwd * a + right * b
				if not w.in_map(t) or not w.is_owned(t) or w.is_water(t):
					open = false
					break
				var z: int = w.tile_low(t)
				if not w.blocker(t, z, z + STATION_CLEARANCE).is_empty():
					open = false
					break
			if not open:
				break
		if open:
			return true
	return false


## True when every station tile is on the map, owned, level at one height, dry
## and clear, and the command check does not refuse the spot itself. A refusal
## for money still fits: the strip then says what it costs.
func _station_fits() -> bool:
	return _station_level() and _station_allowed()


## The command check part of _station_fits. Pure.
func _station_allowed() -> bool:
	var r: CommandResult = park().check(_station_command())
	return r.ok or r.error in ["no_cash", "not_built", "unknown_command"]


## The quick part of _station_fits, a few microseconds: every station tile
## on the map, owned, level at one height, dry and clear. Pure.
func _station_level() -> bool:
	var w: World = park().world
	var z: int = -1
	for t: Vector2i in station_tiles():
		if not w.in_map(t) or not w.is_owned(t) or w.is_water(t):
			return false
		var low: int = w.tile_low(t)
		if low != w.tile_top(t) or (z >= 0 and low != z):
			return false
		z = low
		if not w.blocker(t, z, z + STATION_CLEARANCE).is_empty():
			return false
	return true


## The world direction that runs toward the screen's lower right.
func _screen_long_axis_dir() -> int:
	if host == null or host.camera() == null:
		return 1
	var cam: CameraRig = host.camera()
	var mid: Vector2 = host.free_view_center()
	var a: Vector3 = cam.ground_point(mid)
	var b: Vector3 = cam.ground_point(mid + Vector2(100, 100))
	var d: Vector3 = b - a
	if absf(d.x) >= absf(d.z):
		return 1 if d.x >= 0.0 else 3
	return 2 if d.z >= 0.0 else 0


func _close_route() -> Dictionary:
	var ride: Ride = _ride()
	if ride == null or ride.track == null:
		return {}
	var key: Array = _track_key()
	if key != _route_key:
		_route_key = key
		_route_cmd = queries.close_circuit(park(), ride_id)
	return _route_cmd


## What a closing route depends on: the ride, its track's version, the end.
func _track_key() -> Array:
	var ride: Ride = _ride()
	if ride == null or ride.track == null:
		return []
	return [ride_id, ride.track.version, at_front, ride.track.segments.size()]


func _start_gates() -> void:
	if host == null:
		return
	gates = GateTool.new()
	gates.host = host
	gates.ride_id = ride_id
	gates.changed.connect(_on_gates_changed)
	gates.finished.connect(_on_gates_finished)
	gates.begin()


func _on_gates_changed() -> void:
	changed.emit()


func _on_gates_finished(_id: int) -> void:
	say("Entrance and exit placed. Tap Test.", true)
	host.offer_queue(ride_id)


func _follow_build_point(force: bool) -> void:
	if host == null or ride_id == 0:
		if host != null and placing_station and _station_center.x >= 0:
			host.follow_to(tile_center(_station_center), force)
		return
	var bp: Dictionary = queries.build_point(park(), ride_id, at_front)
	if bp.get("pos") is Vector3:
		# The middle of the build point and the end of the ghost, so neither
		# ends up under the control groups.
		host.follow_to(_between(bp["pos"] as Vector3), force)
		_fit_ghost()


## The point halfway from the build point to the end of the ghost piece, or
## the build point when there is no ghost.
func _between(build_point: Vector3) -> Vector3:
	if _ghost_segments.is_empty() or placing_station:
		return build_point
	var last: TrackSegment = _ghost_segments[_ghost_segments.size() - 1]
	var far: Vector3 = last.frame_at(last.length).origin
	return build_point.lerp(far, 0.5)


## Keeps the whole ghost in the free view (UX 4.11): when the build point and
## the end of the ghost are more than 80% of the free view apart, zooms out
## just enough and stays there, and when either sits outside it, recenters.
func _fit_ghost() -> void:
	if host == null or placing_station or _ghost_segments.is_empty() or ride_id == 0:
		return
	var cam: CameraRig = host.camera()
	if cam == null or cam.camera() == null or not cam.camera().is_inside_tree():
		return
	var bp: Dictionary = queries.build_point(park(), ride_id, at_front)
	if not (bp.get("pos") is Vector3):
		return
	var free: Rect2 = host.free_view()
	if free.size.x < 10.0 or free.size.y < 10.0:
		return
	var last: TrackSegment = _ghost_segments[_ghost_segments.size() - 1]
	var a: Vector2 = cam.to_screen(bp["pos"] as Vector3)
	var b: Vector2 = cam.to_screen(last.frame_at(last.length).origin)
	var span: Vector2 = Vector2(absf(a.x - b.x), absf(a.y - b.y))
	var scale: float = minf(free.size.x * 0.8 / maxf(span.x, 1.0), free.size.y * 0.8 / maxf(span.y, 1.0))
	if scale < 1.0:
		cam.set_zoom(cam.zoom_dp * scale)
	if host.follow:
		host.follow_to(_between(bp["pos"] as Vector3), true)


## Frames a finish that was just found: the station, the open end and every new
## piece inside the free view (the room the strip, the chips and the button
## columns leave). When all of it is in view already nothing moves, so a tap on
## another chip does not make the picture jump. Otherwise it zooms out as far as
## it must and puts the whole of it in the middle of the free view.
func _fit_finish() -> void:
	if host == null or placing_station or _ghost_segments.is_empty() or ride_id == 0:
		return
	var cam: CameraRig = host.camera()
	var ride: Ride = _ride()
	if cam == null or cam.camera() == null or not cam.camera().is_inside_tree() or ride == null or ride.track == null:
		return
	var points: Array[Vector3] = []
	var station: TrackSegment = ride.track.segments[0]
	points.append(station.frame_at(0.0).origin)
	points.append(station.frame_at(station.length).origin)
	var bp: Dictionary = queries.build_point(park(), ride_id, at_front)
	if bp.get("pos") is Vector3:
		points.append(bp["pos"] as Vector3)
	for seg: TrackSegment in _ghost_segments:
		for k: int in 5:
			points.append(seg.frame_at(seg.length * float(k) * 0.25).origin)
	# All of the ride and the finish when that fits at the pinch's lowest zoom;
	# else the station, the open end and the finish, as far out as is readable.
	var whole: Array[Vector3] = points.duplicate()
	for seg: TrackSegment in ride.track.segments:
		for k: int in 5:
			whole.append(seg.frame_at(seg.length * float(k) * 0.25).origin)
	if not _fit_points(cam, whole, CameraRig.ZOOM_MIN, true):
		_fit_points(cam, points, CameraRig.ZOOM_FLOOR)


## After a finish is built: the whole ride in the free part of the screen, once.
func _fit_ride() -> void:
	if host == null or ride_id == 0:
		return
	var cam: CameraRig = host.camera()
	var ride: Ride = _ride()
	if cam == null or cam.camera() == null or not cam.camera().is_inside_tree() or ride == null or ride.track == null:
		return
	var points: Array[Vector3] = []
	for seg: TrackSegment in ride.track.segments:
		for k: int in 5:
			points.append(seg.frame_at(seg.length * float(k) * 0.25).origin)
	if points.is_empty():
		return
	_fit_points(cam, points, CameraRig.ZOOM_FLOOR)


## Frames some world points in the free part of the screen: zoom out when they
## do not fit (down to floor_dp), then centre them. With strict, nothing moves
## and the answer is false when they would not fit at floor_dp.
func _fit_points(cam: CameraRig, points: Array[Vector3], floor_dp: float = CameraRig.ZOOM_MIN, strict: bool = false) -> bool:
	var free: Rect2 = host.free_view()
	if free.size.x < 10.0 or free.size.y < 10.0:
		return true
	# The track and its supports have some width and height: keep a good margin.
	var room: Rect2 = free.grow(-minf(free.size.x, free.size.y) * 0.06)
	var box: Rect2 = _screen_box(cam, points)
	if room.encloses(box):
		return true
	var scale: float = minf(room.size.x / maxf(box.size.x, 1.0), room.size.y / maxf(box.size.y, 1.0))
	if strict and cam.zoom_dp * scale < floor_dp:
		return false
	if scale < 1.0:
		cam.set_zoom(cam.zoom_dp * scale, floor_dp)
		box = _screen_box(cam, points)
	var spot: Vector3 = cam.ground_point(box.get_center())
	host.follow_to(spot, true)
	return true


## The smallest rectangle on screen around some world points.
func _screen_box(cam: CameraRig, points: Array[Vector3]) -> Rect2:
	var box: Rect2 = Rect2(cam.to_screen(points[0]), Vector2.ZERO)
	for p: Vector3 in points:
		box = box.expand(cam.to_screen(p))
	return box


func _end_height() -> int:
	if _ghost_segments.is_empty():
		if _ghost_result != null and _ghost_result.data.has("end_height"):
			return int(_ghost_result.data["end_height"])
		return -99999
	var last: TrackSegment = _ghost_segments[_ghost_segments.size() - 1]
	var end: Vector3 = last.frame_at(last.length).origin
	var ground: float = park().world.ground_at(end.x, end.z) if park().world.width > 0 else 0.0
	return roundi(end.y - ground)


func _piece_name(cmd: Dictionary) -> String:
	if _ghost_result != null and _ghost_result.data.has("name"):
		return str(_ghost_result.data["name"])
	if cmd.get("type", "") == "track_batch":
		return ToolText.count((cmd.get("commands", []) as Array).size(), "piece", "pieces")
	var piece: String = str(cmd.get("piece", "piece")).replace("_", " ").strip_edges()
	var modifier: String = str(cmd.get("modifier", ""))
	var text: String = piece.capitalize() if not piece.is_empty() else "Piece"
	if not modifier.is_empty():
		text += ", " + modifier
	return text


## Why no piece goes toward the selection (UX 4.4). It says what is wrong in
## words and what to pick instead.
func _no_piece_text() -> String:
	var turn: int = int(selection.get("turn", 0))
	var slope: int = int(selection.get("slope", 0))
	var bank: int = int(selection.get("bank", 0))
	var element: String = str(selection.get("element", ""))
	if not element.is_empty():
		var state: Dictionary = element_state(element)
		if str(state.get("state", "ok")) != "ok" and not str(state.get("text", "")).is_empty():
			return str(state["text"])
		return "%s won't fit from here. Pick Flat and Level first, or another element." % TrackBuilder.family_name(element)
	if absi(slope) == 3:
		var why: String = slope_reason(slope)
		if not why.is_empty():
			return why
		return "This %s can't go vertical. Pick Steep." % noun()
	if turn != 0 and absi(slope) >= 2:
		var way: String = "climbing" if slope > 0 else "falling"
		var pick: String = "Up" if slope > 0 else "Down"
		return "This %s can't turn while %s steeply. Pick %s or Flat to turn." % [noun(), way, pick]
	if turn != 0 and bank != 0 and slope == 0 and str(selection.get("size", "")) == "tight":
		return "Tight curves can't lean. Pick Level, or a larger curve."
	if turn != 0 and slope != 0:
		return "This %s has no %s curve on a slope. Pick another size, or Flat to turn." % [noun(), str(selection.get("size", "")).to_lower()]
	if bank != 0 and slope != 0:
		return "A slope can't lean. Pick Level or Flat."
	if turn != 0 and bank != 0 and signi(bank) != turn:
		return "The track leans the other way. Pick Level, or lean into the curve."
	if turn != 0:
		return "This %s has no %s curve. Pick another size." % [noun(), str(selection.get("size", "")).to_lower()]
	return "No piece goes that way from here. Pick another direction or slope."


## Sets the slope target exactly, with no "tap again for the next step" (the
## slope list on the Steep buttons). value is -3 to 3.
func set_slope(value: int) -> void:
	if placing_station or _ride() == null:
		return
	if selection.is_empty():
		selection = _default_selection()
	selection["slope"] = clampi(value, -3, 3)
	_route_mode = false
	_searching = false
	_note = ""
	refresh()


## Why a modifier ("lift", "brake", "block", "launch", "photo") can't go on the
## next piece, in words, or "" when it fits or when no piece goes that way at
## all (the strip says that). Pure: it asks for the next piece and looks.
func modifier_reason(modifier: String) -> String:
	if placing_station or ride_id == 0 or selection.is_empty():
		return ""
	if not str(selection.get("element", "")).is_empty():
		return "Not on an element. Build it first."
	var wanted: Dictionary = selection.duplicate()
	wanted["modifier"] = modifier
	var cmd: Dictionary = queries.next_piece(park(), ride_id, at_front, wanted)
	if cmd.is_empty() or str(cmd.get("modifier", "")) == modifier:
		return ""
	var bp: Dictionary = queries.build_point(park(), ride_id, at_front)
	var level: bool = int(bp.get("slope", 0)) == 0 and int(bp.get("bank", 0)) == 0
	match modifier:
		"launch", "brake", "block":
			if not level:
				return "The track isn't level yet. Build until it is flat, then add it."
			return "Needs flat, straight track. Pick Flat and Straight."
		"photo":
			return "Needs straight track, flat or gentle."
		"lift":
			return "A lift needs a climb. Pick Up."
	return ""


## Why a slope step is not offered: "Needs research: Vertical slope." or ""
## when the type never has it (UX 4.9, rule 2). slope is -3 to 3.
func slope_reason(slope: int) -> String:
	var entry: Variant = options().get("slopes")
	if not (entry is Dictionary):
		return ""
	var v: Variant = (entry as Dictionary).get(slope)
	if v is Dictionary and str((v as Dictionary).get("state", "ok")) != "ok":
		return str((v as Dictionary).get("text", ""))
	return ""


## True when the next piece of this element would send riders upside down into
## the ground (a roll or corkscrew built too near it). A pure check of the
## piece the element would go as next: it runs when the element tray opens,
## not on every refresh. A lead-in piece before the element is not judged.
func element_too_low(element: String) -> bool:
	if ride_id == 0 or placing_station or park() == null:
		return false
	var wanted: Dictionary = selection.duplicate()
	wanted["element"] = element
	var cmd: Dictionary = queries.next_piece(park(), ride_id, at_front, wanted)
	if cmd.is_empty() or str(cmd.get("type", "")) != "track_build":
		return false
	var piece: TrackPiece = TrackCatalog.piece(str(cmd.get("piece", "")))
	if piece == null or piece.family != TrackBuilder.element_family(element):
		return false
	var result: CommandResult = park().check(cmd)
	return not result.ok and result.error == "below_ground"


## Why a slope the type has is not offered as a climb: boats and karts climb
## gently and drop steeply (track.climb_max). "" when it is offered, or the
## type never has it. slope is -3 to 3, as the buttons say it.
func climb_reason(slope: int) -> String:
	var d: RideDef = _shown_def()
	if d == null or slope == 0:
		return ""
	var family: String = ["gentle_slope", "steep_slope", "vertical_slope"][absi(slope) - 1]
	if not has_family(family):
		return ""
	var most: int = int(TrackArea._f(d.track, "climb_max", 3.0))
	var climbs: int = slope if at_front else -slope
	if climbs <= most:
		return ""
	var who: String = vehicles().capitalize()
	if most <= 0:
		return "%s can't climb here. They can only go down." % who
	return "%s only climb gently. Steep slopes go down." % who


## One entry of TrackBuilder.options()["elements"] by id: {"id", "name",
## "state", "text"}, or {} when the type never has it.
func element_state(element: String) -> Dictionary:
	var list: Variant = options().get("elements")
	if list is Array:
		for item: Variant in list:
			if item is Dictionary and str((item as Dictionary).get("id", "")) == element:
				return item
	return {}


func _spent() -> int:
	var p: Park = park()
	var total: int = 0
	var months: int = mini(p.clock.month_count(), SPENT_MONTHS)
	for m: int in months + 1:
		total += p.finance.source_total("L20", ride_id, m)
	return absi(total)
