# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name DesignTool
extends ParkTool
## Places a saved track design (UX 5.10, DESIGN 4.4). The whole layout shows as
## one ghost. Tap a tile or drag to move it, Turn rotates it, Higher and Lower
## move the platform, Place builds the whole ride as one command and one undo
## entry. Every move asks DesignArea.check_design, which is pure, and the first
## problem is said in words with the number of the piece it is at.

## How far from a design's middle a tile still counts as "on the ghost" for a drag.
const GRAB_MARGIN: int = 1
## How far from the middle of the view every tile is looked at, in tiles.
## Farther out every second tile is. The whole map is weighed.
const SEARCH_RADIUS: int = 24
## How many full checks to spend on the best spots (see _find_start).
const MAX_START_CHECKS: int = 14
## A start spot whose gates are within this many steps of a path that leads to
## the park gate counts as easy to join. Each step beyond it costs FAR_COST
## tiles of distance from the middle of the view in the ranking. The most the
## game's own planner lays is 40 steps (RideLink.MAX_WAY).
const EASY_REACH: int = 8
const FAR_COST: int = 3
## Inside EASY_REACH each step from a gate front to such a path still costs this
## many tiles of distance from the middle of the view, so a spot whose gates
## face the path beats one whose gates face away from it.
const NEAR_COST: int = 2
## While a finger drags the ghost the look for a way to a path waits: it runs once
## the ghost has rested this long (ms) or the finger is up. Until then the card
## keeps its old hint, and the ghost never carries the words of another tile.
const JOIN_REST_MS: int = 150
## The sentences of _join_note. They take the place of "Drag to move it, or tap
## Turn." and stay short: the card is three lines on the Fold, and a longer one
## pushes the buttons over the speed bar. The sentence for gates left out is made
## by left_out_words().
const NOTE_RIDE_ONLY: String = "The price is for the ride only."
const NOTE_NO_WAY: String = "It may not join a path from here. " + NOTE_RIDE_ONLY
## While the look for a way runs: what the price on Place leaves out.
const NOTE_PENDING: String = "Queue and path cost extra."
## The easy way, once the button's price includes the queue and paths.
const JOINED_TOO: String = "With its queue joined to the paths."
## Beyond this the note says a path has to be laid to the gates.
const FAR_NOTE: int = 30
## Spots the full check looks at are at least this many tiles apart.
const CHECK_SPREAD: int = 4
## What each meter of slope under the station costs in the ranking, in tiles.
const SLOPE_COST: int = 6
## What a gate with no level ground beside the station costs, in tiles.
const GATE_COST: int = 20
## When nothing fits on the ground: how many of the best spots to try raised,
## and by how many meters.
const RAISE_SPOTS: int = 3
const RAISE_STEPS: Array[int] = [1, 2, 3, 4, 6]
## Room for a map tile coordinate in a sort key.
const KEY_STRIDE: int = 1024
## A ground height not worked out yet.
const UNKNOWN: int = -99999
## The start search runs in slices of about this many microseconds a frame
## (the one full check that starts a slice is not cut short).
const SLICE_US: int = 6000
## Said on the ghost bar while the search runs.
const LOOKING: String = "Looking for a good spot..."
## The card while a Turn or a height change waits for the search to end.
const LOOKING_HELD: String = "Looking for a good spot. Your change follows it."
## The look for a way to a path runs this long in a frame (us), one gate at least.
const LOOK_SLICE_US: int = 6000
enum Stage { PREP, RANK, CHECK, RAISE, DONE }
## A spot that fits is looked at for its joining (_looks_joinable): a way over
## free level ground from every gate to a path that leads to the park gate. A
## fit with no such way is held, and while one is held this many more spots are
## checked for one that has it.
const JOIN_EXTRA_CHECKS: int = 26
## Pass 1 of the search (nothing fit in pass 0) may check this many spots more
## than max_checks.
const EMPTY_EXTRA_CHECKS: int = 10
## A tap on a spot where it does not fit looks for the nearest spot that does,
## within this many tiles of the tap, with the same sliced search that finds the
## first spot. Nothing near: the ghost stays where it was tapped, with the reason.
const NEAR_LIMIT: int = 20
## What the card says while that search runs and after it moved the ghost.
const NEAR_LOOKING: String = "Looking for the nearest place it fits..."
const NEAR_MOVED: String = "Moved to the nearest place it fits."
const NEAR_TURNED: String = "Moved and turned to the nearest place it fits."
## Said when the look found nothing, so a tap at the edge of the water does not
## leave only the water's reason: it is the whole neighbourhood that has no room.
const NEAR_NONE: String = "No place within %d tiles of here fits it."
## Turn the look off (the designer's field has no paths to join).
var look_for_join: bool = true
## False switches the look for the nearest spot after a refused tap off (tests,
## and the move tool, which looks only when asked).
var near_search: bool = true
## How far from the tap that look goes, in tiles, and how far apart its full
## checks are spread (0 checks every spot in order, every turn of it).
var near_limit: int = NEAR_LIMIT
var check_spread: int = CHECK_SPREAD
## True while the running search is the one after a refused tap.
var _near: bool = false
## The ghost as the player left it, for when that search finds nothing.
var _near_saved: Dictionary = {}
## The words of a move the search made, shown on the card until the player moves it.
var _near_note: String = ""
var _near_keep: bool = false
## Emitted with the new ride's id after the design is placed.
signal placed(ride_id: int)

var design: TrackDesign
## What the strip says in place of the hint on moving it: the coaster's excitement
## and whether it counts for the park's goal. The screen sets it. Empty says nothing.
var lead: String = ""
## True after the first drag or turn: the hint on moving it is then left out.
var _touched: bool = false
## True when the coaster counts for the park's goal: the strip shows a flag.
var lead_goal: bool = false
var rot: int = 0
## Meters above the ground at the station. The ghost starts on the ground.
var lift: int = 0
## True when the park screen takes over after Place: joins the gates to the
## paths, tests the ride and opens it (UiReadyRide). The tool then only places
## and closes.
var auto: bool = false
## True when the ride goes on to the track builder after it is placed.
var edit_after: bool = false
## How many full checks the start search may spend. Tests lower it.
var max_checks: int = MAX_START_CHECKS
## The cost per step inside EASY_REACH, and whether the search gets the extra
## checks below. Tests and the measuring script switch them to compare with the
## old search.
var near_cost: int = NEAR_COST
## The most a frame of the look for a way spends (us), one gate at least. A seam for tests.
var look_slice_us: int = LOOK_SLICE_US
var extra_checks: bool = true
## True when the ghost fits but the game has no sure way to join it to a path
## from here (a gate left out for steep ground, or no way found from a gate):
## the card says so before the player pays. Set by _recheck.
var join_unsure: bool = false
## The ride this tool placed, 0 until then.
var placed_id: int = 0
## What the last start search did, for tests and measuring: how many spots
## it ranked, how long that took in microseconds, and how many full checks.
var search_stats: Dictionary = {}
## The spot and result of the last full check that won the search.
var _found: Dictionary = {}
## True when the map has no spot with room for the whole layout.
var no_room: bool = false
## True while the start search runs in slices over the next frames.
var searching: bool = false
## Set by ToolHost.start_design(design, true) before begin(): search in slices
## instead of all at once. A test or a script that wants the spot at once calls
## finish_search().
var sliced: bool = false
var _stage: int = Stage.DONE
var _s_middle: Vector2i = Vector2i.ZERO
var _s_rot0: int = 0
var _s_began_us: int = 0
var _s_t0: int = 0
var _s_budget: int = -1
var _s_owned: PackedInt32Array = PackedInt32Array()
var _s_paths: PackedInt32Array = PackedInt32Array()
var _s_keys: PackedInt64Array = PackedInt64Array()
## The same spots ranked without NEAR_COST: the order the checks go in when the
## first ones find no fit at all (pass 1 of _check_step).
var _s_plain: PackedInt64Array = PackedInt64Array()
var _s_pass: int = 0
var _s_memo: PackedInt32Array = PackedInt32Array()
var _s_mid: Vector2i = Vector2i.ZERO
var _s_turn: int = -1
var _s_y: int = 0
var _s_y_end: int = 0
var _s_fronts: Array[Vector2i] = []
var _s_spots: Array[Vector2i] = []
var _s_back: Vector2i = Vector2i.ZERO
var _s_shift: Vector2i = Vector2i.ZERO
var _s_size: Vector2i = Vector2i.ZERO
var _s_i: int = 0
var _s_tried: Array[Vector2i] = []
## The spots pass 0 checked: pass 1 does not check one again, but keeps its own
## spread (what pass 0 found failing must not hide a spot pass 1 should try).
var _s_done: Array[Vector2i] = []
## Full checks done in all passes.
var _s_total: int = 0
var _s_spare: Dictionary = {}
var _s_k: int = 0
var _s_u: int = 0
var _s_result: Vector2i = Vector2i(-1, -1)
## The first fit with no clear way to a path (used when no spot has one).
var _s_fit: Dictionary = {}
## The path pieces that lead to the park gate and the steps to them, for the look.
var _s_nodes: Dictionary[int, bool] = {}
var _s_far: PackedInt32Array = PackedInt32Array()

## The map tile at the middle of the footprint.
var _tile: Vector2i = Vector2i(-1, -1)
var _result: CommandResult
var _text: String = ""
var _moving: bool = false
## Steps to the nearest path that leads to the park gate (see home_field).
var _home: PackedInt32Array = PackedInt32Array()
## The path edit count and park gate piece _home, _s_nodes and _s_far were worked
## out for (see _join_fresh).
## When the look for a way waits to run (ms on the host's clock, 0 is at once),
## or -1.
var _look_due_ms: int = -1
## The look for a way to a path, a gate a frame: running, the gate it is at, the
## tiles taken so far, the height it starts at, and what it has found. The words it
## ended with are in _look_note.
var _lk_active: bool = false
## The way search of the gate the look is at, under way (RideLink.WaySearch), or null.
var _lk_search: RideLink.WaySearch = null
var _lk_gate: int = 0
var _lk_taken: Dictionary[Vector2i, bool] = {}
## The ride's own tiles, the start of _lk_taken for each order of the gates.
var _lk_base: Dictionary[Vector2i, bool] = {}
## The gates in the order their ways are looked for, and whether the order was
## turned round after a gate had no way (the planner tries both orders).
var _lk_order: PackedInt32Array = PackedInt32Array()
var _lk_turned: bool = false
var _lk_no_loose: Dictionary[int, bool] = {}
var _lk_station: Vector2i = Vector2i.ZERO
var _lk_z: int = 0
var _lk_ok: bool = true
## What the ways found so far would cost to lay (cents): the entrance's queue and
## the exit's path, new pieces only, as the planner prices them (RideLink._way_cost).
var _lk_extra: int = 0
## The price of the queue and paths for the ghost where it stands, once the look
## has found a way for every gate, else -1 (not known: the look is not over, no way
## was found, or gates were left out). Shown on the card with "about"; the price
## on Place is the ride only.
var join_cost: int = -1
## The true price of the queue and paths at a place, once a Place (or Move)
## there found it was not the one shown and took itself back:
## [station tile, platform z, rot] -> cents, or ToolHost.JOIN_NONE. It wins
## over the look's figure for that place.
var _exact: Dictionary = {}
var _look_note: String = ""
## What the player asked for while the search ran: turns, and meters up (down).
## They are applied once it ends (see rotate() and move_height()).
var _held_turns: int = 0
var _held_lift: int = 0
var _s_lift0: int = 0
## The spot is to be checked in the next frame (after held changes were applied).
var _recheck_due: bool = false
var _join_version: int = -1
var _join_gate: int = -1
## Where the search put the ghost.
var _start: Vector2i = Vector2i(-1, -1)


func tool_name() -> String:
	return "place_design"


func begin() -> void:
	var p: Park = park()
	_exact.clear()
	if design == null or p == null:
		return
	var middle: Vector2i = center_tile()
	if not p.world.in_map(middle):
		@warning_ignore("integer_division")
		middle = Vector2i(p.world.width / 2, p.world.height / 2)
	_search_begin(middle)
	if sliced:
		# The bar says so at once, and the search goes on a few ms a frame.
		_tile = middle
		_result = null
		_text = LOOKING
		if host != null and host.view != null:
			host.view.clear_ghost()
		changed.emit()
		return
	finish_search()


## Runs the start search to its end now (tests, scripts, and a player who
## acts before it ends).
func finish_search() -> void:
	if not searching:
		return
	_s_budget = -1
	_search_step()
	_search_done()


## The search ended: the ghost goes where it found.
func _search_done() -> void:
	if _near:
		_near_done()
		return
	searching = false
	_tile = _s_result
	if _held_turns != 0 or _held_lift != 0:
		# The spot is checked again at the turn and height asked for, in the next
		# frame: the frame that ended the search has had its full check already.
		_apply_held()
		_start = _tile
		_recheck_due = true
		_text = LOOKING_HELD
		changed.emit()
	else:
		_start = _tile
		_recheck()
	fit_view()
	_refit_until_ms = Time.get_ticks_msec() + REFIT_MS
	# The tool bar and the panels settle a frame later and can change the free
	# view: look once more, and only move if something is out of view.
	_look_again.call_deferred()
	if host != null:
		host.info_changed.emit()


## The turns and height changes the player asked for during the search, once
## the ghost stands where the search put it (never before: the spot the search
## chooses does not depend on when they were asked).
func _apply_held() -> void:
	if _held_turns != 0:
		rot = (rot + _held_turns) % 4
		_pull_onto_map()
	var steps: int = absi(_held_lift)
	var sign_of: int = 1 if _held_lift > 0 else -1
	for i: int in steps:
		if not _lift_by(sign_of):
			break
	_held_turns = 0
	_held_lift = 0


## The player acted on the map while the search ran: it is dropped, and the
## ghost goes where they say, at the turn and height it began with.
func _drop_search() -> void:
	_near = false
	searching = false
	_stage = Stage.DONE
	rot = _s_rot0
	lift = _s_lift0
	_found = {}
	_recheck_due = false
	no_room = false
	_tile = Vector2i(-1, -1)
	if host != null:
		host.info_changed.emit()


## A slice of the search each frame while it runs, then, once it has ended, a
## slice of the look for a way to a path when one is due.
func frame(_now_ms: int) -> void:
	if not searching:
		var p: Park = park()
		if p != null and design != null and _tile.x >= 0:
			if _recheck_due or _join_stale(p):
				_recheck()
			elif _lk_active:
				_look_slice(p)
			elif _look_due_ms >= 0 and _now_ms >= _look_due_ms:
				_look_start(p)
		return
	_s_budget = SLICE_US
	_search_step()
	if _stage == Stage.DONE:
		_search_done()


## How much of the free view the whole layout may use on the first fit. The rest
## is margin, and room for the bars over the view.
const FIT_PART: float = 0.94
## The bars over the free view: the status row at the top, the tool bar at the
## bottom, in dp. A layout under them is out of view.
## Set by the screen once it gives the free view as the real gap between its top
## rows and its bottom bar. The view box then is that gap, with no guessed bars.
var free_is_exact: bool = false
## The screen's bars settle in the first moments: until this time (ms) a new
## free view looks at the ghost again. Later the player's own camera is left alone.
var _refit_until_ms: int = 0
const REFIT_MS: int = 2000
const TOP_BAR_DP: float = 64.0
const BOTTOM_BAR_DP: float = 96.0


## The part of the free view the layout should fill: the free view without the
## bars, and never less than half of its height.
func view_box() -> Rect2:
	var free: Rect2 = host.free_view()
	if free_is_exact:
		return free
	var k: float = host.px_per_dp()
	var top: float = minf(TOP_BAR_DP * k, free.size.y * 0.2)
	var bottom: float = minf(BOTTOM_BAR_DP * k, free.size.y * 0.25)
	return Rect2(free.position + Vector2(0.0, top), free.size - Vector2(0.0, top + bottom))


## The corners of the footprint at the ground and at the top of the track, in
## world space. Everything the ghost can reach lies inside this box.
func view_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var p: Park = park()
	if p == null or design == null or _tile.x < 0:
		return out
	var foot: Rect2i = footprint_rect()
	var top: float = float(platform_z() + maxi(design.high, 0))
	for corner: Vector2i in [foot.position, Vector2i(foot.end.x, foot.position.y), foot.end, Vector2i(foot.position.x, foot.end.y)]:
		var x: float = clampf(corner.x * World.TILE, 0.0, p.world.width * World.TILE)
		var z: float = clampf(corner.y * World.TILE, 0.0, p.world.height * World.TILE)
		var ground: float = p.world.ground_at(x, z)
		out.append(Vector3(x, ground, z))
		out.append(Vector3(x, maxf(ground, top), z))
	return out


## The screen box the points fill, in the camera's pixels.
func _screen_box(cam: CameraRig, points: Array[Vector3]) -> Rect2:
	var box: Rect2 = Rect2(cam.to_screen(points[0]), Vector2.ZERO)
	for point: Vector3 in points:
		box = box.expand(cam.to_screen(point))
	return box


## True when every point is inside the free view.
func in_view() -> bool:
	var cam: CameraRig = host.camera() if host != null else null
	var points: Array[Vector3] = view_points()
	if cam == null or points.is_empty():
		return true
	return view_box().encloses(_screen_box(cam, points))


## Zooms out (never in) until the whole layout fits with a margin, then puts
## it in the middle of the free view. The camera cuts, it does not ease, so
## the picture is right at once.
func fit_view() -> void:
	var cam: CameraRig = host.camera() if host != null else null
	var points: Array[Vector3] = view_points()
	if cam == null or points.is_empty():
		return
	var free: Rect2 = view_box()
	if free.size.x <= 1.0 or free.size.y <= 1.0:
		return
	var box: Rect2 = _screen_box(cam, points)
	var k: float = minf(free.size.x * FIT_PART / maxf(box.size.x, 1.0), free.size.y * FIT_PART / maxf(box.size.y, 1.0))
	if k < 1.0:
		cam.set_zoom(cam.zoom_dp * k)
		box = _screen_box(cam, points)
	var height: float = cam.focus.y
	var shift: Vector3 = cam.ground_point(box.get_center(), height) - cam.ground_point(free.get_center(), height)
	cam.focus_on(cam.focus + shift, true)


## After a turn or a height change: moves the camera only when the layout left
## the view. Never while a finger is dragging it.
## The screen found the true free view. A ghost fitted before that is looked at
## again, once, and zoomed out if the bars hide a part of it.
func use_exact_view() -> void:
	free_is_exact = true
	if not searching and Time.get_ticks_msec() < _refit_until_ms:
		keep_in_view()


func keep_in_view() -> void:
	if _moving or in_view():
		return
	fit_view()


func _look_again() -> void:
	if host != null and host.designing == self:
		keep_in_view()


## Where the ghost starts. The aim is a spot where one tap places the ride and
## the paths can be joined to it by the game. Every spot on the map is weighed,
## with all four turns (a big layout seldom fits the first way round, and a new
## player will not think to turn it): the whole footprint on owned land with no
## path inside it. Its gates should be within EASY_REACH tiles of a path that
## leads to the park gate. Each tile farther costs FAR_COST tiles of distance
## from the middle of the view, so a good spot near the view beats a perfect
## one across the map. The best spots get the slow full check: the first that
## fits with every gate in place wins, else the first that fits at all. Falls
## back to the best owned spot, which then says why it does not fit, and with
## no owned spot at all to the middle, with no_room set.
## The work is done by _search_step(), in slices when sliced is set.
func _search_begin(middle: Vector2i) -> void:
	searching = true
	_stage = Stage.PREP
	_s_middle = middle
	_s_rot0 = rot
	_s_lift0 = lift
	_held_turns = 0
	_held_lift = 0
	_s_began_us = Time.get_ticks_usec()
	_s_result = middle
	_s_budget = -1
	no_room = false
	search_stats = {"spots": 0, "rank_us": 0, "checks": 0, "slices": 0, "worst_us": 0}


## Works out the paths the ghost is weighed against: _home, _s_nodes and _s_far.
func _join_fill(p: Park) -> void:
	_home = home_field(p)
	_s_nodes = RideLink.reachable(p)
	_s_far = RideLink._distances(p, _s_nodes, null) if not _home.is_empty() else PackedInt32Array()
	_join_version = p.world.paths.version
	_join_gate = p.world.gate_node


## True when a path was laid, taken up or undone since _join_fill().
func _join_stale(p: Park) -> bool:
	return _join_version != p.world.paths.version or _join_gate != p.world.gate_node


## Looks at the paths again when they changed since the search (undo, a path
## laid by the game while the ghost is open), so the words and the price are
## never for paths that are not there. The few reads cost nothing when they did not.
func _join_fresh(p: Park) -> void:
	if _join_stale(p):
		_join_fill(p)


func _out_of_time() -> bool:
	return _s_budget >= 0 and Time.get_ticks_usec() - _s_t0 >= _s_budget


## Works on the search until it is done or the slice is used up. The one full
## check that is under way is never cut: it is a single call.
func _search_step() -> void:
	var p: Park = park()
	var w: World = p.world
	_s_t0 = Time.get_ticks_usec()
	while _stage != Stage.DONE:
		match _stage:
			Stage.PREP:
				_s_owned = _sums(w, false)
				_s_paths = _sums(w, true)
				_join_fill(p)
				_s_keys = PackedInt64Array()
				_s_plain = PackedInt64Array()
				_s_memo = PackedInt32Array()
				_s_memo.resize(w.width * w.height)
				_s_memo.fill(UNKNOWN)
				_s_mid = design.box.position + design.box.size / 2
				_s_turn = -1
				_s_y = 0
				_s_y_end = 0
				_stage = Stage.RANK
			Stage.RANK:
				_rank_step(w)
			Stage.CHECK:
				_check_step(p)
			Stage.RAISE:
				_raise_step(p)
		if _stage != Stage.DONE and _out_of_time():
			break
	var took: int = Time.get_ticks_usec() - _s_t0
	search_stats["slices"] = int(search_stats["slices"]) + 1
	search_stats["worst_us"] = maxi(int(search_stats["worst_us"]), took)


## One row of the ranking, or the start of the next turn, or the end of it.
func _rank_step(w: World) -> void:
	if _s_y >= _s_y_end:
		_s_turn += 1
		if _s_turn >= 4:
			_s_keys.sort()
			_s_plain.sort()
			_s_pass = 0
			search_stats["spots"] = _s_keys.size()
			search_stats["rank_us"] = Time.get_ticks_usec() - _s_began_us
			if _s_keys.is_empty():
				rot = _s_rot0
				no_room = true
				_s_result = _s_middle
				_stage = Stage.DONE
				return
			_s_i = 0
			_s_tried = []
			_s_done = []
			_s_total = 0
			_s_spare = {}
			_s_fit = {}
			_stage = Stage.CHECK
			return
		var r: int = (_s_rot0 + _s_turn) % 4
		_s_fronts = _gate_fronts(r)
		_s_spots = _gate_spots(r)
		# For a ghost centred on (x, y) the station is at (x, y) - back, and the
		# footprint starts at (x, y) + shift: the same for every tile.
		_s_back = TrackDesign.turn(_s_mid, r)
		var foot0: Rect2i = design.footprint(Vector2i.ZERO, r)
		_s_shift = foot0.position - _s_back
		_s_size = foot0.size
		_s_y = maxi(0, -_s_shift.y)
		_s_y_end = mini(w.height, w.height - _s_size.y - _s_shift.y + 1)
		if _near:
			# Only the rows and columns within near_limit of the tap are looked at.
			_s_y = maxi(_s_y, _s_middle.y - near_limit)
			_s_y_end = mini(_s_y_end, _s_middle.y + near_limit + 1)
		return
	var y: int = _s_y
	_s_y += 1
	var stride: int = w.width + 1
	var row0: int = (y + _s_shift.y) * stride
	var row1: int = (y + _s_shift.y + _s_size.y) * stride
	var r2: int = (_s_rot0 + _s_turn) % 4
	var x_from: int = maxi(0, -_s_shift.x)
	var x_to: int = mini(w.width, w.width - _s_size.x - _s_shift.x + 1)
	if _near:
		x_from = maxi(x_from, _s_middle.x - near_limit)
		x_to = mini(x_to, _s_middle.x + near_limit + 1)
	for x: int in range(x_from, x_to):
		var far: int = maxi(absi(x - _s_middle.x), absi(y - _s_middle.y))
		if _near and far > near_limit:
			continue
		# Near the middle every tile counts, farther out every second one.
		if far > SEARCH_RADIUS and ((x | y) & 1) != 0:
			continue
		var fx: int = x + _s_shift.x
		var gx: int = fx + _s_size.x
		if _s_owned[row1 + gx] - _s_owned[row0 + gx] - _s_owned[row1 + fx] + _s_owned[row0 + fx] != _s_size.x * _s_size.y:
			continue
		if _s_paths[row1 + gx] - _s_paths[row0 + gx] - _s_paths[row1 + fx] + _s_paths[row0 + fx] > 0:
			continue
		var station: Vector2i = Vector2i(x, y) - _s_back
		var reach: int = _reach_of(station, _s_fronts, w)
		var score: int = maxi(0, reach - EASY_REACH) * FAR_COST + far
		score += _slope_of(station, r2, w, _s_memo) * SLOPE_COST + _bad_gates(station, _s_spots, w, _s_memo) * GATE_COST
		_s_plain.append(((score * 4 + _s_turn) * KEY_STRIDE + y) * KEY_STRIDE + x)
		score += mini(reach, EASY_REACH) * near_cost
		_s_keys.append(((score * 4 + _s_turn) * KEY_STRIDE + y) * KEY_STRIDE + x)


## How many full checks one pass may spend. A fit that is held (one with no way
## to a path, or one that leaves a gate out) gives JOIN_EXTRA_CHECKS more spots
## to look for one that has a way. With no fit at all after max_checks spots,
## pass 1 starts, in the order without NEAR_COST (the spots nearest the middle,
## whatever way their gates face): the spots the old search would have tried,
## and EMPTY_EXTRA_CHECKS more, before the raised ones.
func _check_limit() -> int:
	if not extra_checks:
		return max_checks + (JOIN_EXTRA_CHECKS if not _s_fit.is_empty() else 0)
	if not _s_fit.is_empty() or not _s_spare.is_empty():
		return max_checks + JOIN_EXTRA_CHECKS
	return max_checks + (EMPTY_EXTRA_CHECKS if _s_pass == 1 else 0)


## One full check of the next best spot.
func _check_step(p: Park) -> void:
	while true:
		if not _check_pass(p):
			return
		if _stage != Stage.CHECK:
			return
		if _s_pass == 0 and extra_checks and _s_fit.is_empty() and _s_spare.is_empty():
			_s_pass = 1
			_s_i = 0
			_s_done = _s_tried
			_s_tried = []
			continue
		break
	_check_end()


## One pass over the ranked spots. False when the slice is used up (it goes on
## next frame); true when the pass is over or the search found its spot.
func _check_pass(p: Park) -> bool:
	var keys: PackedInt64Array = _s_keys if _s_pass == 0 else _s_plain
	while _s_i < keys.size() and _s_tried.size() < _check_limit():
		var key: int = keys[_s_i]
		_s_i += 1
		var at: Vector2i = Vector2i(key % KEY_STRIDE, (key / KEY_STRIDE) % KEY_STRIDE)
		# What fails at one spot mostly fails beside it too (a hill, a pond):
		# the checks are spread over the map.
		var near_miss: bool = _s_done.has(at)
		for before: Vector2i in _s_tried if check_spread > 0 else [] as Array[Vector2i]:
			if maxi(absi(before.x - at.x), absi(before.y - at.y)) < check_spread:
				near_miss = true
				break
		if near_miss:
			continue
		_s_tried.append(at)
		_s_total += 1
		search_stats["checks"] = _s_total
		rot = (_s_rot0 + (key / KEY_STRIDE / KEY_STRIDE) % 4) % 4
		_tile = at
		var s: Vector2i = station_tile()
		var res: CommandResult = _check_at(p, s, platform_z(), rot)
		if res.ok:
			var made: Dictionary = {"tile": _tile, "rot": rot, "lift": lift, "result": res}
			var leaves_out: bool = not (res.data.get("skipped", []) as Array).is_empty()
			if leaves_out:
				if _s_spare.is_empty() or _plain_key(_tile, rot, p.world) < _plain_key(_s_spare["tile"], int(_s_spare["rot"]), p.world):
					_s_spare = made
			elif not look_for_join or _looks_joinable(p):
				_found = made
				_s_result = _tile
				_stage = Stage.DONE
				return true
			elif _s_fit.is_empty() or _plain_key(_tile, rot, p.world) < _plain_key(_s_fit["tile"], int(_s_fit["rot"]), p.world):
				# Of the spots held, the one the plain order puts first: whether one
				# joins is not known, so the choice stays what it was before NEAR_COST.
				_s_fit = made
		# One check a turn when the slice is used up.
		if _out_of_time():
			return false
	return true


## The key of a ghost centred on a tile at turn r in the order of _s_plain (the
## ranking without NEAR_COST): the same score as _rank_step, then the turn, then
## y, then x, so a tie goes the way the plain order goes.
func _plain_key(centre: Vector2i, r: int, w: World) -> int:
	var far: int = maxi(absi(centre.x - _s_middle.x), absi(centre.y - _s_middle.y))
	var station: Vector2i = centre - TrackDesign.turn(_s_mid, r)
	var score: int = maxi(0, _reach_of(station, _gate_fronts(r), w) - EASY_REACH) * FAR_COST + far
	score += _slope_of(station, r, w, _s_memo) * SLOPE_COST + _bad_gates(station, _gate_spots(r), w, _s_memo) * GATE_COST
	return ((score * 4 + posmod(r - _s_rot0, 4)) * KEY_STRIDE + centre.y) * KEY_STRIDE + centre.x


## The checks are over: the first spot that fits, else the raised ones.
func _check_end() -> void:
	if not _s_fit.is_empty():
		# Nothing joins: the first spot that fits, and the plain sentence later.
		rot = int(_s_fit["rot"])
		_found = _s_fit
		_s_result = _s_fit["tile"]
		_stage = Stage.DONE
		return
	if not _s_spare.is_empty():
		rot = int(_s_spare["rot"])
		_found = _s_spare
		_s_result = _s_spare["tile"]
		_stage = Stage.DONE
		return
	# Nothing fits on the ground: the best few spots again with the station
	# raised, which clears hills and water below the track.
	_s_k = 0
	_s_u = 0
	_stage = Stage.RAISE


## True when every gate of the ghost at this spot has a way to a path that
## leads to the park gate, found by the planner's own way search from the gate
## over the ground as it is (slopes, ramps, bridges), with the ghost's own tiles
## and the ways already found for its other gates kept clear. It places nothing
## and copies nothing: no ride is made, only the way from a tile is looked for.
## It says yes only for what the planner can lay; a spot with no way may still
## be joinable (a hedge to open), so the first fit is kept for when no spot has
## one. Reads only.
func _looks_joinable(p: Park) -> bool:
	# The start search has the state of the look to itself: the card's look (which
	# steps across frames in the same variables) never runs while the search does.
	assert(not _lk_active, "the card's look is under way")
	_looks_begin(p)
	while not _looks_step(p):
		pass
	return _lk_ok


## Where the ride's boxes lie, for each turn, relative to its station tile and
## platform height: [dx, dy, from, to, rail] a box, flat. Worked out from the
## design alone (the planned track's own boxes, as DesignArea plans it, with no
## park), once for each turn.
var _boxes_by_rot: Dictionary[int, PackedInt32Array] = {}
## How far each station's platform stands above the first one's (station_ground), as
## the planned track has it. Filled with the boxes.
var _station_rises: PackedInt32Array = PackedInt32Array()
const BOX_ORIGIN: Vector2i = Vector2i(200, 200)
const BOX_BASE_Z: int = 100


func _relative_boxes(r: int) -> PackedInt32Array:
	if _boxes_by_rot.has(r):
		return _boxes_by_rot[r]
	var out: PackedInt32Array = PackedInt32Array()
	var t: TrackRide = TrackRide.new()
	t.setup(design.ride_def, BOX_ORIGIN, BOX_BASE_Z, r, design.station_length)
	for item: Array in design.front:
		var seg: TrackSegment = t.make_segment(TrackCatalog.piece(str(item[0])), true)
		t.add_segment(seg, true, false)
	for item: Array in design.back:
		var seg: TrackSegment = t.make_segment(TrackCatalog.piece(str(item[0])), false)
		t.add_segment(seg, false, false)
	# The pieces went in without a refresh: the stops (station_count) are found by it.
	t.refresh()
	_station_rises = PackedInt32Array()
	for st: int in t.station_count():
		_station_rises.append(t.station_ground(st) - BOX_BASE_Z)
	for seg: TrackSegment in t.segments:
		for box: Array in seg.boxes:
			out.append(int(box[0]) - BOX_ORIGIN.x)
			out.append(int(box[1]) - BOX_ORIGIN.y)
			out.append(int(box[2]) - BOX_BASE_Z)
			out.append(int(box[3]) - BOX_BASE_Z)
			out.append(int(box[4]) - BOX_BASE_Z)
	_boxes_by_rot[r] = out
	return out


## The tiles the ghost really takes up for the way search: where a box of its
## track would meet a path (at the height of the platform or of the ground
## there), and the tiles of its gates. Not the whole rectangle round it: the
## gates stand beside the station inside that rectangle, and so does the way
## from them. The ways the game plans stand on the same ground as the placed
## ride, so this matches what Connect for me then finds.
func _ride_tiles(p: Park) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	var w: World = p.world
	var boxes: PackedInt32Array = _relative_boxes(rot)
	var band: int = PathNode.CLEARANCE
	for i: int in range(0, boxes.size(), 5):
		var tile: Vector2i = _lk_station + Vector2i(boxes[i], boxes[i + 1])
		if out.has(tile) or not w.in_map(tile):
			continue
		var from: int = maxi(0, _lk_z + boxes[i + 2])
		var to: int = _lk_z + boxes[i + 3]
		var top: int = w.tile_top(tile)
		# A way ramps between the platform's height and the ground's, and a ramp
		# reaches SLOPE_RISE higher than a flat piece: every height between. Where
		# the two are level there is no ramp.
		var low: int = mini(_lk_z, top)
		var high: int = maxi(_lk_z, top) + band + (PathNode.SLOPE_RISE if top != _lk_z else 0)
		if from < high and to > low:
			out[tile] = true
	for g: Dictionary in design.gates:
		out[_lk_station + TrackDesign.turn(Vector2i(int(g["x"]), int(g["y"])), rot)] = true
	return out


## The look in steps, a gate each (_looks_step): sets it up. With nothing to
## look for (no gates, or no path to measure by) it is over at once, with yes.
func _looks_begin(p: Park) -> void:
	_lk_active = false
	_lk_search = null
	_lk_ok = true
	if _home.is_empty() or design.gates.is_empty():
		return
	var w: World = p.world
	_lk_extra = 0
	_lk_station = station_tile()
	if not w.in_map(_lk_station):
		_lk_ok = false
		return
	_lk_z = platform_z()
	_lk_taken = _ride_tiles(p)
	_lk_base = _lk_taken.duplicate()
	_lk_order = PackedInt32Array()
	for k: int in design.gates.size():
		_lk_order.append(k)
	_lk_turned = false
	_lk_no_loose = {}
	_lk_gate = 0
	_lk_active = true


## The way from the next gate, looked for for up to budget_us (a negative budget
## goes to its end; one piece of the search is looked at at least). True when the
## look is over (the answer is in _lk_ok): a gate had no way, or the last one had.
func _looks_step(p: Park, budget_us: int = -1) -> bool:
	if not _lk_active:
		return true
	if _lk_search == null:
		var g: Dictionary = design.gates[_lk_order[_lk_gate]]
		var gate: Vector2i = _lk_station + TrackDesign.turn(Vector2i(int(g["x"]), int(g["y"])), rot)
		var dir: int = posmod(int(g["dir"]) + rot, 4)
		# The gate stands at its own station's height (the sim's station_ground).
		_relative_boxes(rot)
		var at_station: int = int(g.get("station", 0))
		var level: int = _lk_z + (_station_rises[at_station] if at_station >= 0 and at_station < _station_rises.size() else 0)
		# A path that already leads home stands on the gate's front step: nothing to lay
		# (RideLink counts such a gate as joined, at no price).
		var at: PathNode = p.world.paths.node_at_edge(gate + World.DIRS[dir], (dir + 2) % 4, level)
		if at != null and at.kind == PathNode.KIND_PATH and (_s_nodes.is_empty() or _s_nodes.has(at.id)):
			return _gate_joined(p, [])
		# Each way keeps off the step in front of the other gates, as the planner does.
		var kept: Dictionary[Vector2i, bool] = _lk_taken.duplicate()
		for k: int in design.gates.size():
			if k != _lk_order[_lk_gate]:
				var other: Dictionary = design.gates[k]
				kept[_lk_station + TrackDesign.turn(Vector2i(int(other["x"]), int(other["y"])), rot) + World.DIRS[posmod(int(other["dir"]) + rot, 4)]] = true
		_lk_search = RideLink._way_search(p, gate, dir, level, null, kept, _s_nodes, _lk_no_loose, _s_far)
	if not _lk_search.run(budget_us):
		return false
	var way: Array = _lk_search.way()
	_lk_search = null
	if way.is_empty():
		# A way that comes after another may have been shut out by it: the planner
		# tries the other order too.
		if _lk_gate > 0 and not _lk_turned and design.gates.size() > 1:
			_lk_turned = true
			_lk_order.reverse()
			_lk_taken = _lk_base.duplicate()
			_lk_extra = 0
			_lk_gate = 0
			return false
		_lk_ok = false
		_lk_active = false
		return true
	return _gate_joined(p, way)


## The way for the gate at _lk_gate is known (empty when a path stands there already):
## keeps its tiles clear for the next gate and adds its price. True when it was
## the last gate.
func _gate_joined(p: Park, way: Array) -> bool:
	for step: Variant in way:
		var cell: Array = step as Array
		_lk_taken[Vector2i(int(cell[0]), int(cell[1]))] = true
	if not way.is_empty():
		var kind: int = PathNode.KIND_QUEUE if str((design.gates[_lk_order[_lk_gate]] as Dictionary).get("which", "entrance")) == "entrance" else PathNode.KIND_PATH
		# A long queue goes on as path past its first queue tiles, as the planner lays
		# it (RideLink._split_queue): priced the same way, so the button is the price.
		var cut: int = RideLink._queue_cut(p, way) if kind == PathNode.KIND_QUEUE else -1
		if cut >= 0:
			_lk_extra += RideLink._way_cost(p, way.slice(0, cut + 1), kind, PackedInt32Array(), 0)
			_lk_extra += RideLink._way_cost(p, way.slice(cut), PathNode.KIND_PATH, PackedInt32Array(), 0)
		else:
			_lk_extra += RideLink._way_cost(p, way, kind, PackedInt32Array(), 0)
	_lk_gate += 1
	if _lk_gate >= design.gates.size():
		_lk_active = false
		return true
	return false


## One raised check, or the end of the search.
func _raise_step(p: Park) -> void:
	var spots: int = mini(RAISE_SPOTS, _s_keys.size())
	if _s_k >= spots:
		var first: int = _s_keys[0]
		rot = (_s_rot0 + (first / KEY_STRIDE / KEY_STRIDE) % 4) % 4
		_s_result = Vector2i(first % KEY_STRIDE, (first / KEY_STRIDE) % KEY_STRIDE)
		_stage = Stage.DONE
		return
	var key: int = _s_keys[_s_k]
	rot = (_s_rot0 + (key / KEY_STRIDE / KEY_STRIDE) % 4) % 4
	_tile = Vector2i(key % KEY_STRIDE, (key / KEY_STRIDE) % KEY_STRIDE)
	var s: Vector2i = station_tile()
	var up: int = RAISE_STEPS[_s_u]
	var res: CommandResult = _check_at(p, s, clampi(p.world.tile_low(s) + up, 0, World.MAX_HEIGHT), rot)
	if res.ok:
		lift = up
		_found = {"tile": _tile, "rot": rot, "lift": lift, "result": res}
		_s_result = _tile
		_stage = Stage.DONE
		return
	_s_u += 1
	if _s_u >= RAISE_STEPS.size():
		_s_u = 0
		_s_k += 1


## The ground height at a tile on the map, worked out once per search.
func _low_of(t: Vector2i, w: World, memo: PackedInt32Array) -> int:
	var i: int = t.y * w.width + t.x
	if memo[i] == UNKNOWN:
		memo[i] = w.tile_low(t)
	return memo[i]


func _top_of(t: Vector2i, w: World) -> int:
	return w.tile_top(t)


## Where the gates stand, relative to the station's first tile, turned for r.
func _gate_spots(r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for g: Dictionary in design.gates:
		out.append(TrackDesign.turn(Vector2i(int(g["x"]), int(g["y"])), r))
	return out


## How many of the design's gates have no level ground at the height of the
## station here (DesignArea leaves those out, and the game can't place them).
func _bad_gates(station: Vector2i, spots: Array[Vector2i], w: World, memo: PackedInt32Array) -> int:
	if spots.is_empty() or not w.in_map(station):
		return 0
	var z: int = _low_of(station, w, memo)
	var bad: int = 0
	for off: Vector2i in spots:
		var t: Vector2i = station + off
		if not w.in_map(t) or _low_of(t, w, memo) != z or _top_of(t, w) != z:
			bad += 1
	return bad


## How much the ground rises and falls under the station's tiles, in meters.
## Gates need level ground, and a track that starts on a slope meets hills.
func _slope_of(station: Vector2i, r: int, w: World, memo: PackedInt32Array) -> int:
	var low: int = 1000
	var high: int = -1000
	for i: int in design.station_length:
		var t: Vector2i = station + World.DIRS[r] * i
		if not w.in_map(t):
			continue
		var h: int = _low_of(t, w, memo)
		low = mini(low, h)
		high = maxi(high, h)
	return maxi(0, high - low)


## Where the entrance and exit fronts stand, relative to the station's first
## tile, for a station facing r. A design with no gates stands for its station's
## middle.
func _gate_fronts(r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for g: Dictionary in design.gates:
		var at: Vector2i = TrackDesign.turn(Vector2i(int(g["x"]), int(g["y"])), r)
		out.append(at + World.DIRS[posmod(int(g["dir"]) + r, 4)])
	if out.is_empty():
		@warning_ignore("integer_division")
		out.append(World.DIRS[r] * (design.station_length / 2))
	return out


## The most steps from a gate front to a path that leads to the park gate, for
## a station at this tile. 0 when the park has no such path to measure by.
func _reach_of(station: Vector2i, fronts: Array[Vector2i], w: World) -> int:
	if _home.is_empty():
		return 0
	var worst: int = 0
	for off: Vector2i in fronts:
		var t: Vector2i = station + off
		var d: int = w.width + w.height
		if w.in_map(t):
			d = _home[t.y * w.width + t.x]
		worst = maxi(worst, d)
	return worst


## How far the ghost's gates are from a path that leads to the park gate, in
## steps. -1 when the park has no path to measure by.
func reach_now() -> int:
	var p: Park = park()
	if design == null or p == null or _home.is_empty() or _tile.x < 0:
		return -1
	return _reach_of(station_tile(), _gate_fronts(rot), p.world)


## Steps from every tile to the nearest path piece that leads to the park gate
## (all path pieces when the park has no gate), counted on the four sides of a
## tile and ignoring what stands in the way. Empty when there is no path.
static func home_field(p: Park) -> PackedInt32Array:
	var w: World = p.world
	var home: Dictionary[int, bool] = RideLink.reachable(p)
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(w.width * w.height)
	out.fill(w.width + w.height)
	var any: bool = false
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n.kind == PathNode.KIND_PATH and (home.is_empty() or home.has(id)) and w.in_map(n.tile):
			out[n.tile.y * w.width + n.tile.x] = 0
			any = true
	if not any:
		return PackedInt32Array()
	for y: int in w.height:
		for x: int in w.width:
			var i: int = y * w.width + x
			var v: int = out[i]
			if x > 0:
				v = mini(v, out[i - 1] + 1)
			if y > 0:
				v = mini(v, out[i - w.width] + 1)
			out[i] = v
	for y2: int in range(w.height - 1, -1, -1):
		for x2: int in range(w.width - 1, -1, -1):
			var j: int = y2 * w.width + x2
			var u: int = out[j]
			if x2 < w.width - 1:
				u = mini(u, out[j + 1] + 1)
			if y2 < w.height - 1:
				u = mini(u, out[j + w.width] + 1)
			out[j] = u
	return out


## The station tile for a ghost centred on tile at turn r (station_tile()
## for a turn not yet set).
func _station_for(tile: Vector2i, r: int) -> Vector2i:
	var mid: Vector2i = design.box.position + design.box.size / 2
	return tile - TrackDesign.turn(mid, r)


## Running sums over the map, (width + 1) by (height + 1): owned tiles, or
## tiles with a path or queue. A rectangle's count is then four reads.
static func _sums(w: World, of_paths: bool) -> PackedInt32Array:
	var stride: int = w.width + 1
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(stride * (w.height + 1))
	var marks: PackedByteArray = PackedByteArray()
	if of_paths:
		marks.resize(w.width * w.height)
		for id: int in w.paths.ids:
			var n: PathNode = w.paths.node(id)
			if w.in_map(n.tile):
				marks[n.tile.y * w.width + n.tile.x] = 1
	else:
		marks = w.owned
	for y: int in w.height:
		for x: int in w.width:
			var v: int = 1 if marks[y * w.width + x] == 1 else 0
			out[(y + 1) * stride + x + 1] = v + out[y * stride + x + 1] + out[(y + 1) * stride + x] - out[y * stride + x]
	return out


## Count inside rect, clipped to the map.
static func _sum(sums: PackedInt32Array, w: World, rect: Rect2i) -> int:
	var a: Vector2i = Vector2i(clampi(rect.position.x, 0, w.width), clampi(rect.position.y, 0, w.height))
	var b: Vector2i = Vector2i(clampi(rect.end.x, 0, w.width), clampi(rect.end.y, 0, w.height))
	if b.x <= a.x or b.y <= a.y:
		return 0
	var stride: int = w.width + 1
	return sums[b.y * stride + b.x] - sums[a.y * stride + b.x] - sums[b.y * stride + a.x] + sums[a.y * stride + a.x]


## True when every tile of the footprint is on the map and owned.
func _on_owned_land(p: Park) -> bool:
	var foot: Rect2i = footprint_rect()
	for ty: int in range(foot.position.y, foot.end.y):
		for tx: int in range(foot.position.x, foot.end.x):
			var t: Vector2i = Vector2i(tx, ty)
			if not p.world.in_map(t) or not p.world.is_owned(t):
				return false
	return true


## The tiles the design would cover, for tests and the free view.
## "10 by 34 tiles": the shorter side first, so a card, a list row and the
## ghost give the same words however the coaster is turned.
static func tiles_words(width: int, depth: int) -> String:
	return "%d by %d tiles" % [mini(width, depth), maxi(width, depth)]


func footprint_rect() -> Rect2i:
	return design.footprint(station_tile(), rot) if design != null else Rect2i()


## The map tile of the station's first tile for the ghost where it is now.
func station_tile() -> Vector2i:
	var mid: Vector2i = design.box.position + design.box.size / 2
	return _tile - TrackDesign.turn(mid, rot)


## Platform height for the ghost: the ground at the station plus the lift.
func platform_z() -> int:
	var p: Park = park()
	var s: Vector2i = station_tile()
	var ground: int = p.world.tile_low(s) if p != null and p.world.in_map(s) else 0
	return clampi(ground + lift, 0, World.MAX_HEIGHT)


func command() -> Dictionary:
	var s: Vector2i = station_tile()
	return DesignArea.design_place(design.to_dict(), s.x, s.y, platform_z(), rot)


func result() -> CommandResult:
	return _result


func wants_drag(at: Vector2) -> bool:
	if _tile.x < 0 or design == null or searching:
		return false
	var t: Vector2i = tile_at(at)
	return footprint_rect().grow(GRAB_MARGIN).has_point(t)


## A tap on the map says where the ghost goes: a search still running is dropped,
## so the tap never waits for it. The ghost has the turn and height it began with
## and the Turn and Higher the player asked for meanwhile (the card said they follow).
func tap(at: Vector2) -> void:
	if searching:
		var p: Park = park()
		var t: Vector2i = tile_at(at)
		if p == null or not p.world.in_map(t):
			return
		_drop_search()
		_tile = t
		_apply_held()
		_start = _tile
		_recheck()
		_look_near()
		return
	var before: Vector2i = _tile
	_move_to(at)
	if _tile != before:
		_look_near()


## A drag that starts while the search runs is not the ghost's: wants_drag() is
## false then, so the host gives it to the camera, and the view pans. That is meant.
## Only a tap drops the search.
func drag_start(at: Vector2) -> void:
	if searching:
		return
	_touched = true
	_moving = true
	_move_to(at)


func drag_move(at: Vector2) -> void:
	if _moving:
		_move_to(at)


func drag_end(_at: Vector2) -> void:
	_moving = false
	if _look_due_ms >= 0:
		_look_due_ms = 0


func drag_cancel() -> void:
	_moving = false
	_recheck()


func cancel() -> bool:
	if _moving:
		drag_cancel()
		return true
	return false


## During the search the turn is held and applied when the search ends.
func rotate() -> void:
	if searching:
		_held_turns = (_held_turns + 1) % 4
		_text = LOOKING_HELD
		changed.emit()
		return
	_touched = true
	rot = (rot + 1) % 4
	_pull_onto_map()
	_recheck()
	keep_in_view()


## A turn swings the layout round the middle of its box. When that puts part of
## it off the map, the whole layout moves in by the overshoot, so the ghost
## stays where the camera can show it. A layout bigger than the map stays put.
func _pull_onto_map() -> void:
	var p: Park = park()
	if p == null or design == null or _tile.x < 0:
		return
	var foot: Rect2i = footprint_rect()
	var shift: Vector2i = Vector2i.ZERO
	if foot.size.x <= p.world.width:
		shift.x = maxi(0, -foot.position.x) - maxi(0, foot.end.x - p.world.width)
	if foot.size.y <= p.world.height:
		shift.y = maxi(0, -foot.position.y) - maxi(0, foot.end.y - p.world.height)
	_tile += shift


## One meter up (1) or down (-1).
func move_height(delta: int) -> void:
	if searching:
		_held_lift += delta
		_text = LOOKING_HELD
		changed.emit()
		return
	if _lift_by(delta):
		_recheck()
		keep_in_view()


## Raises or lowers the platform by delta meters. False when that leaves the map's heights.
func _lift_by(delta: int) -> bool:
	var next: int = lift + delta
	var p: Park = park()
	var s: Vector2i = station_tile()
	var ground: int = p.world.tile_low(s) if p != null and p.world.in_map(s) else 0
	if ground + next < 0 or ground + next > World.MAX_HEIGHT:
		return false
	lift = next
	return true


func refresh() -> void:
	if not searching:
		_recheck()


func confirm() -> void:
	if _tile.x < 0 or design == null:
		return
	if _result == null or not _result.ok:
		say(_text)
		return
	# A look still waiting (a finger just left a drag): the player has not seen its
	# words yet, so a warning stops the placing and is shown first.
	if _look_due_ms >= 0 or _lk_active:
		finish_look()
		if join_unsure:
			return
	var result_now: CommandResult = null
	if auto:
		# The park screen joins the queue after this (UiReadyRide): the
		# button showed that price too, so the join happens here, for exactly
		# that, or nothing is placed and the button shows the true price.
		var shown_join: int = join_shown()
		var shown: int = price_shown()
		var cash_before: int = park().finance.cash
		var joined: Dictionary = host.run_joined(command(), "Design: %s" % design.name, 0, maxi(shown_join, ToolHost.JOIN_NONE), _result.cost - _result.refund)
		result_now = joined["result"]
		if bool(joined["dearer"]):
			_recheck()
			say(dearer_words(park(), "Place", shown, price_shown()))
			return
		if bool(joined["back"]):
			_exact[_place_key()] = int(joined["join"])
			_compose(park())
			say(reprice_words(park(), "Place", shown, price_shown(), int(joined["join"])))
			changed.emit()
			return
		# For the park screen's line after it (UiReadyRide): joined here, and
		# what it cost when that was less than shown.
		# The cash is the truth: what left it, said only when less than shown.
		var spent: int = cash_before - park().finance.cash
		var placed_ride: Ride = park().rides.ride(int(result_now.data.get("id", 0))) if result_now.ok else null
		var linked: bool = placed_ride != null and RideLink.problem(park(), placed_ride).is_empty()
		# A join still looked for is not paid yet (the Connect card has it): not "less than shown".
		var lower: bool = spent < shown and not bool(joined.get("looking", false))
		host.last_placed = {"ride": int(result_now.data.get("id", 0)), "joined": linked, "lower": lower, "spent": spent}
	else:
		result_now = host.run(command(), "Design: %s" % design.name)
	if not result_now.ok:
		return
	var id: int = int(result_now.data.get("id", 0))
	host.retag_undo(0, id)
	placed_id = id
	if auto:
		# The park screen goes on from here, with the tool closed: it joins the
		# gates, tests the ride and opens it, saying each step.
		placed.emit(id)
		host.close_tool.call_deferred()
		return
	var line: String = "Placed %s. Test it before it opens." % design.name
	var skipped: Array = result_now.data.get("skipped", [])
	# Gates that did not fit: the one tap places them with the paths when it
	# can (ToolHost.plan_connect), so its card comes at once. Else by hand, now.
	var next: String = after_place(id, skipped)
	if next == "offer" and not skipped.is_empty():
		line += " Its entrance and exit did not fit as drawn: Connect for me places them."
	elif not skipped.is_empty():
		line += " %s" % skipped_words(skipped)
	say(line, true)
	placed.emit(id)
	match next:
		"offer":
			host.close_tool.call_deferred()
			host.offer_queue.call_deferred(id)
		"gates":
			host.start_gates.call_deferred(id)
		_:
			host.close_tool.call_deferred()


## Place, then straight into the track builder (the quiet second button).
func confirm_and_edit() -> void:
	edit_after = true
	confirm()
	if placed_id == 0:
		edit_after = false


## What comes after a design is placed: "offer" the Connect card when its
## gates did not fit, or fit but touch no path, and one tap can join them
## (ToolHost.plan_connect), so the queue is laid before the test and Open
## works when it passes; "gates" to place skipped gates by hand; else
## "close". Pure.
func after_place(id: int, skipped: Array) -> String:
	var placed_ride: Ride = park().rides.ride(id) if park() != null else null
	if placed_ride == null:
		return "close"
	var cut_off: bool = not skipped.is_empty() or RideLink.problem(park(), placed_ride) != ""
	var made: Dictionary = host.plan_connect(id) if cut_off and host != null else {}
	# Still looking over the ground: the card waits for the plan.
	if cut_off and (bool(made.get("ok", false)) or bool(made.get("looking", false))):
		return "offer"
	return "gates" if not skipped.is_empty() else "close"


func info() -> Dictionary:
	var out: Dictionary = super.info()
	out["text"] = _text
	out["can_rotate"] = true
	out["height"] = platform_z() if design != null and _tile.x >= 0 else 0
	if _result != null:
		out["ok"] = _result.ok
		out["cost"] = _result.cost
		out["can_confirm"] = _result.ok
	var price: String = ToolText.cost_line(park(), _result) if _result != null and _result.ok else ""
	out["goal_mark"] = lead_goal
	out["join_unsure"] = join_unsure
	out["join_cost"] = join_cost
	out["label"] = "Place, %s" % price if not price.is_empty() else "Place"
	if auto and _result != null and _result.ok and park() != null and park().finance != null and park().finance.enabled:
		# The easy way joins the queue too: the button says the whole sum.
		out["label"] = "Place, %s" % ToolText.money(price_shown())
		out["cost"] = price_shown()
	if auto:
		out["extra_label"] = "Place and edit"
		out["extra_reason"] = "" if _result != null and _result.ok else (LOOKING if searching else "Move it to a spot where it fits first.")
	return out


## What to tell the player about gates that did not fit at this spot.
static func skipped_words(skipped: Array) -> String:
	var names: PackedStringArray = PackedStringArray()
	for item: Variant in skipped:
		var which: String = str((item as Dictionary).get("which", "gate")) if item is Dictionary else "gate"
		if not names.has(which):
			names.append(which)
	if names.is_empty():
		return ""
	var what: String = " and ".join(names)
	return "The %s did not fit here. Place %s by hand." % [what, "it" if names.size() == 1 and skipped.size() == 1 else "them"]


## The check of the ghost with its station's first tile at s, its platform at
## z, facing r. Pure. MoveTool asks another command here.
func _check_at(p: Park, s: Vector2i, z: int, r: int) -> CommandResult:
	return DesignArea.check_design(p, design, s.x, s.y, z, r)


## The card's words for a refusal (problem_words). MoveTool has its own.
func _problem_text(p: Park, res: CommandResult) -> String:
	return problem_words(p, res)


## True when Higher and Lower move the ghost. A flat ride stays on the ground.
func can_lift() -> bool:
	return true


## The refusal in words, led by where it is: "Station" or "Piece 12, Left turn".
static func problem_words(park_now: Park, outcome: CommandResult) -> String:
	var base: String = ToolText.reason(park_now, outcome)
	var index: int = int(outcome.data.get("index", -1))
	if index == 0:
		return "Station: %s" % base
	if index > 0:
		var piece: String = str(outcome.data.get("piece", ""))
		return "Piece %d, %s: %s" % [index, piece, base] if not piece.is_empty() else "Piece %d: %s" % [index, base]
	return base


## The track of the design at a place, one segment per piece, for the ghost and
## for pictures. Stops at the first piece that does not join.
static func plan(design_in: TrackDesign, station: Vector2i, z: int, dir: int) -> Array[TrackSegment]:
	var out: Array[TrackSegment] = []
	if design_in == null or design_in.ride_def == null:
		return out
	var t: TrackRide = TrackRide.new()
	t.setup(design_in.ride_def, station, z, dir, design_in.station_length)
	var all: Array[Array] = []
	for p: Array in design_in.front:
		all.append([p, true])
	for p: Array in design_in.back:
		all.append([p, false])
	for entry: Array in all:
		var item: Array = entry[0]
		var at_front: bool = entry[1]
		var piece: TrackPiece = TrackCatalog.piece(str(item[0]))
		if piece == null or t.is_circuit_complete() or not t.fits(piece, at_front):
			break
		var seg: TrackSegment = t.make_segment(piece, at_front)
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(str(item[1]))
		t.add_segment(seg, at_front)
	for seg2: TrackSegment in t.segments:
		out.append(seg2)
	return out


## After a tap on a spot where it does not fit: the search runs again, around
## the tapped tile, over the next frames. Never while a finger drags the ghost.
func _look_near() -> void:
	if not near_search or _moving or design == null or _result == null or _result.ok or _tile.x < 0 or park() == null:
		return
	_near_saved = {"rot": rot, "lift": lift, "tile": _tile, "no_room": no_room}
	_search_begin(_tile)
	_near = true
	_text = NEAR_LOOKING
	changed.emit()


## The search after a tap ended. A spot that fits within near_limit of the tap
## takes the ghost, with a few words and the camera kept on it. Else the ghost is
## as the player left it, with the same reason as before.
func _near_done() -> void:
	var landed: bool = not _found.is_empty()
	var turned: bool = false
	_near = false
	searching = false
	if landed:
		turned = int(_found["rot"]) != int(_near_saved["rot"])
		rot = int(_found["rot"])
		lift = int(_found["lift"])
		_tile = _found["tile"]
		_start = _tile
	else:
		rot = int(_near_saved["rot"])
		lift = int(_near_saved["lift"])
		_tile = _near_saved["tile"]
		_found = {}
	no_room = bool(_near_saved["no_room"])
	_apply_held()
	_near_keep = true
	_near_note = (NEAR_TURNED if turned else NEAR_MOVED) if landed else NEAR_NONE % near_limit
	_recheck()
	if landed:
		keep_in_view()
	if host != null:
		host.info_changed.emit()


func _move_to(at: Vector2) -> void:
	var t: Vector2i = tile_at(at)
	if not park().world.in_map(t) or t == _tile:
		return
	_tile = t
	# A drag moves the ghost tile after tile: the look for a way waits for rest.
	_recheck(not _moving)


func _recheck(look: bool = true) -> void:
	if _near_keep:
		_near_keep = false
	else:
		_near_note = ""
	_result = null
	join_unsure = false
	join_cost = -1
	_look_due_ms = -1
	_recheck_due = false
	_lk_active = false
	_lk_search = null
	_look_note = ""
	if design != null and park() != null:
		_join_fresh(park())
	if design == null or _tile.x < 0:
		_text = "Tap where it should go."
		if host != null and host.view != null:
			host.view.clear_ghost()
		changed.emit()
		return
	var p: Park = park()
	var s: Vector2i = station_tile()
	# The spot the search just checked is not checked twice.
	if not _found.is_empty() and _found["tile"] == _tile and int(_found["rot"]) == rot and int(_found["lift"]) == lift:
		_result = _found["result"]
	else:
		_result = _check_at(p, s, platform_z(), rot)
	_found = {}
	var ok: bool = _result.ok
	if ok:
		# The price is on the button already.
		# Gates left out are known already; the way to a path is looked for in the
		# frames that follow (at once, or after a rest while a finger drags).
		if look and look_for_join and not _skipped_now().is_empty() and not design.gates.is_empty() and not _home.is_empty():
			_look_note = left_out_words(_skipped_now()) + " " + NOTE_RIDE_ONLY
			join_unsure = true
		elif look_for_join and not design.gates.is_empty() and not _home.is_empty():
			_look_due_ms = 0 if look else _now_ms_of_host() + JOIN_REST_MS
		_compose(p)
	elif no_room and _tile == _start:
		_text = no_room_words()
	else:
		_text = _problem_text(p, _result)
	if not ok and not _near_note.is_empty():
		_text = "%s %s" % [_near_note, _text]
	_show(ok)
	changed.emit()


## True when the card has something to say about the price of the queue and paths:
## the park counts money, and there is a path to join (else the note on paths
## says what to do).
func _paid_extra(p: Park) -> bool:
	return p.finance != null and p.finance.enabled and look_for_join and not design.gates.is_empty() and not _home.is_empty() and (_look_due_ms >= 0 or _lk_active or join_cost >= 0)


## Where the ghost stands, as _exact keys it.
func _place_key() -> Array:
	return [station_tile(), platform_z(), rot]


## What the button shows for the queue and paths where the ghost stands
## (cents), ToolHost.JOIN_NONE for none, or ToolHost.JOIN_UNKNOWN while the
## look for a way runs. Pure.
func join_shown() -> int:
	if _result == null or not _result.ok or design == null or _tile.x < 0:
		return ToolHost.JOIN_NONE
	var key: Array = _place_key()
	if _exact.has(key):
		return int(_exact[key])
	if not look_for_join or design.gates.is_empty() or _home.is_empty():
		return ToolHost.JOIN_NONE
	if _look_due_ms >= 0 or _lk_active:
		return ToolHost.JOIN_UNKNOWN
	if not _skipped_now().is_empty() or join_unsure or join_cost < 0:
		return ToolHost.JOIN_NONE
	return join_cost


## The whole price on the button: the ride, and the queue and paths when the
## button includes them (cents, less what comes back). Pure.
func price_shown() -> int:
	if _result == null or not _result.ok:
		return 0
	return _result.cost - _result.refund + maxi(join_shown(), 0)


## The line when a Place or Move cost less than its button showed: spent is
## what left the cash (below zero when money came back). Pure.
static func less_words(spent: int) -> String:
	if spent > 0:
		return "It cost %s, less than shown." % ToolText.money(spent)
	if spent == 0:
		return "It cost nothing."
	return "You got %s back." % ToolText.money(-spent)


## The words when a Place or Move took itself back because it cost more than
## its check said when the button showed. Pure.
static func dearer_words(p: Park, verb: String, was: int, now: int) -> String:
	if p == null or p.finance == null or not p.finance.enabled:
		return "Something changed. Tap %s again." % verb
	return "It costs %s now, not %s. Tap %s again." % [ToolText.money(now), ToolText.money(was), verb]


## The words when a Place or Move took itself back because the queue and paths
## did not cost what the button showed. Pure.
static func reprice_words(p: Park, verb: String, was: int, now: int, join: int) -> String:
	var money_on: bool = p != null and p.finance != null and p.finance.enabled
	if join == ToolHost.JOIN_NONE:
		if money_on:
			return "No way to a path was found from here after all. %s now shows %s, for the ride alone. Tap it again." % [verb, ToolText.money(now)]
		return "No way to a path was found from here after all. Tap %s again for the ride alone." % verb
	if money_on:
		return "With its queue joined it costs %s here, not %s. Tap %s again." % [ToolText.money(now), ToolText.money(was), verb]
	return "Its queue can be joined from here after all. Tap %s again." % verb


## The card for a ghost that fits. Until the look for a way to a path has ended
## the hint on moving it stays.
func _compose(p: Park) -> void:
	var foot: Rect2i = footprint_rect()
	var s: Vector2i = station_tile()
	var join: String = _look_note
	var price_note: String = ""
	if auto and _exact.has(_place_key()):
		join = "" if int(_exact[_place_key()]) == ToolHost.JOIN_NONE else JOINED_TOO
	if join.is_empty() and _paid_extra(p):
		if auto and join_shown() >= 0:
			price_note = JOINED_TOO + " "
		elif join_cost > 0:
			price_note = "Queue and path add about %s. " % ToolText.money(join_cost)
		elif join_cost < 0:
			price_note = NOTE_PENDING + " "
	var hint: String = "" if _touched else "Drag to move it, or tap Turn."
	var then: String = join if not join.is_empty() else (hint if _near_note.is_empty() else "")
	_text = ("%s. %s%s" % [tiles_words(foot.size.x, foot.size.y), price_note, then]).strip_edges()
	if not _near_note.is_empty():
		_text = (_near_note + " " + _text).strip_edges()
	if platform_z() > 0 and p.world.tile_low(s) != platform_z():
		_text += " Station at %d m." % platform_z()
	if not ToolText.clears(_result).is_empty():
		_text += " " + ToolText.clears(_result)
	_text += _path_note()
	_text = _text.replace("  ", " ").strip_edges()
	if not lead.is_empty():
		_text = lead + "\n" + _text


## The gates the check left out at this spot.
func _skipped_now() -> Array:
	if _result == null or not _result.ok:
		return []
	return _result.data.get("skipped", []) as Array


## The look for a way to a path is due (the ghost rested, or the finger lifted, or
## the ghost was just put): it begins, and goes on a slice a frame.
func _look_start(p: Park) -> void:
	_look_due_ms = -1
	if _result == null or not _result.ok or _tile.x < 0:
		return
	var skipped: Array = _skipped_now()
	if not skipped.is_empty():
		_look_note = left_out_words(skipped) + " " + NOTE_RIDE_ONLY
		join_unsure = true
		_look_end(p)
		return
	var t0: int = Time.get_ticks_usec()
	_looks_begin(p)
	# The first look for a design and turn works out where its track lies (a few
	# ms): the first slice of the way search then waits for the next frame.
	if Time.get_ticks_usec() - t0 >= look_slice_us / 4:
		return
	_look_slice(p)


## Runs the look for up to look_slice_us (a piece of a way search at least): a gate's
## way search is stepped inside the frame, and goes on in the next one.
func _look_slice(p: Park) -> void:
	var t0: int = Time.get_ticks_usec()
	while true:
		if _looks_step(p, maxi(0, look_slice_us - (Time.get_ticks_usec() - t0))):
			_look_note = "" if _lk_ok else NOTE_NO_WAY
			join_unsure = not _lk_ok
			join_cost = _lk_extra if _lk_ok else -1
			_look_end(p)
			return
		if Time.get_ticks_usec() - t0 >= look_slice_us:
			return


## The look is over: the card says what it found. Never reached for another tile,
## because every change of tile, turn or height (_recheck) drops the look first.
func _look_end(p: Park) -> void:
	_lk_active = false
	_compose(p)
	changed.emit()


## Runs the look to its end now: Place with a look waiting, tests, scripts.
func finish_look() -> void:
	var p: Park = park()
	if p == null or design == null or searching or _tile.x < 0:
		return
	if _recheck_due:
		_recheck()
	if _look_due_ms >= 0:
		_look_start(p)
	while _lk_active:
		if _looks_step(p):
			_look_note = "" if _lk_ok else NOTE_NO_WAY
			join_unsure = not _lk_ok
			join_cost = _lk_extra if _lk_ok else -1
			_look_end(p)


func _now_ms_of_host() -> int:
	return host.now_ms() if host != null else Time.get_ticks_msec()


## The card's words when the spot may not join a path (join_unsure), in the
## place of the hint on moving it (the buttons say how): left_out_words() for gates
## the check left out, NOTE_NO_WAY for a fit with no way found. The game does not
## know for sure (Connect for me may still find another side), so they say "may".
## The sentence for gates the check left out (its "skipped" list: which gate, and
## the error). Steep ground when every one is out for not being level, else
## something in the way; by its entrance, its exit or both.
static func left_out_words(skipped: Array) -> String:
	var steep: bool = true
	var wall: bool = true
	var queue: bool = true
	var entrance: bool = false
	var exit: bool = false
	for entry: Variant in skipped:
		var item: Dictionary = entry as Dictionary
		var error: String = str(item.get("error", ""))
		steep = steep and error == "not_level"
		wall = wall and error == "wall"
		queue = queue and error == "other_queue"
		if str(item.get("which", "")) == "exit":
			exit = true
		else:
			entrance = true
	var where: String = "gates" if entrance and exit else ("exit" if exit else "entrance")
	if steep:
		return "Steep ground by its %s: it may not join a path." % where
	if wall:
		return "A wall blocks its %s: it may not join a path." % where
	if queue:
		return "Another queue blocks its %s: it may not join a path." % where
	return "Something blocks its %s: it may not join a path." % where


## What to say about the paths at a spot that fits: nothing when a path is
## near, else what is going to be needed.
func _path_note() -> String:
	var p: Park = park()
	if p == null or design == null:
		return ""
	if _home.is_empty():
		return " The park has no path yet. After Place, lay one to its gates."
	if reach_now() > FAR_NOTE:
		return " No path is near. After Place, lay one to its gates."
	return ""


## The sentence for a map with no room: what the layout needs, and what to do.
func no_room_words() -> String:
	var foot: Rect2i = design.footprint(Vector2i.ZERO, 0) if design != null else Rect2i()
	return "There is no free room for %s. It needs %s of your land with no paths on them. Buy land, clear a space, or pick a smaller coaster." % [design.name if design != null else "it", tiles_words(foot.size.x, foot.size.y)]


func _show(ok: bool) -> void:
	if host == null or host.view == null:
		return
	host.view.clear_ghost()
	var s: Vector2i = station_tile()
	var segments: Array[TrackSegment] = plan(design, s, platform_z(), rot)
	host.view.show_ghost_track(segments, ok, design.ride_def)
	host.mark_trees(_result)
	if not ok:
		var spot: Vector2i = _problem_tile()
		if spot.x >= 0:
			host.view.show_build_ring(tile_center(spot), true)


## The tile of the first problem, or (-1, -1) when the refusal names none.
func _problem_tile() -> Vector2i:
	if _result == null or _result.ok:
		return Vector2i(-1, -1)
	var value: Variant = _result.data.get("tile")
	if value is Vector2i:
		return value
	if value is Array and (value as Array).size() == 2:
		return Vector2i(int((value as Array)[0]), int((value as Array)[1]))
	return Vector2i(-1, -1)
