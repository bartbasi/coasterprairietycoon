# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ToolHost
extends Node
## Owns the active tool, the undo stack and the gestures. The park screen adds
## it, passes it input, and its panels call the functions below. Tools change
## the park only through Park.check() and Park.execute().
##
## Notes for the ui-dev (the park screen and the panels):
## - Add this node to the park screen, call setup(park, view), and pass it
##   every event the controls did not take: from _unhandled_input, call
##   handle_input(event). Key events too. Controls must stop the touches that
##   start on them (mouse_filter STOP), and emulate_mouse_from_touch must stay
##   on so they get touches; the host ignores those emulated mouse events.
## - Call set_free_view(rect) whenever the layout changes: the part of the
##   screen not covered by controls, in viewport coordinates. The camera keeps
##   the build point and ghosts in its middle. Call set_px_per_dp() if the
##   theme works out its own dp scale; otherwise the host guesses from the
##   screen DPI.
## - Keep is_paused current (true while the game speed is 0). Everything works
##   while paused; it only changes a test's wording.
## - Signals: picked(kind, id) opens an info panel (kind "" closes it).
##   notice(text, good) is a toast. info_changed: read info() and, in the
##   builder, track.readout(), track.build_label(), track.context_label().
##   tool_changed(name) opens or closes the tool frame. undo_changed: read
##   can_undo() and undo_text(). action_key(action) is a key the host does not
##   handle itself: "pause", "speed_1", "speed_2", "speed_4", "underground",
##   "quick_save", "back", "build_menu", "paths", "scenery", "land",
##   "demolish", "views", "finance", "guests", "staff", "rides", "research",
##   "rating", "objective", "news", "extras", "elements". Esc and Android Back
##   are "back": close your top layer, and when none is open call cancel().
##   queue_offered(ride_id): offer to connect the ride. "Connect for me" calls
##   connect_ride(ride_id), "Draw it myself" calls start_queue(ride_id).
## - info() keys: "ok", "cost", "refund", "text" (the reason or the price
##   line), "can_confirm", "can_rotate", "label" (the primary button's words,
##   such as "Place, $3,200" or "Build 12 of 14 tiles"). The demolish tool adds
##   "card": true when a ride or stall is marked, so show the confirm card.
## - Tool objects for their own chips while active (else null): path (style,
##   queue, height mode, start height stepper), placer, demolisher, gates,
##   track. See each class for its setters.
## - The track builder: see the notes at the top of track_tool.gd for hold to
##   repeat, the context button and the demolish card. follow is the Follow
##   button's state; recenter() is the Follow button and the Home key.
## - Undo: one stack for the HUD and the builder. In the builder can_undo() is
##   false when the newest entry is not on this ride. undo_text() is the long
##   press or hover line.
## - Keys: give the HUD and builder buttons focus_mode NONE, or a focused
##   button eats Space and Enter, which are Build in the builder (UX 4.23).
##   The host already repeats a held Space or Backspace at 400 ms, then every
##   250 ms; the panel only repeats its own held buttons.
## - After the circuit closes and while a gate is missing, track.build() places
##   the suggested entrance, then exit, and track.build_label() says so.
## - The camera: the host pans, zooms, turns and follows through CameraRig. It
##   does not use CameraRig.follow(); it keeps its target at the middle of the
##   free view instead of the middle of the screen.

## The tapped thing changed: "ride", "stall", "guest", "staff", "path",
## "scenery" or "" with its id.
signal picked(kind: String, id: int)
signal tool_changed(tool_name: String)
## A short line for the player.
signal notice(text: String, good: bool)
## The ghost, its cost or its reason text changed. Read info().
signal info_changed
signal undo_changed
## A key with no meaning to the tools. See the notes above.
signal action_key(action: String)
## A flat ride got its entrance and exit: offer a queue from the entrance.
signal queue_offered(ride_id: int)
## The look over the ground for a ride's plan (plan_connect "looking") ended,
## or was dropped because the park changed: ask plan_connect again.
signal connect_plan_ready(ride_id: int)
## A ride's entrance and exit both reach the paths now: offer to open it.
signal ride_connected(ride_id: int)
## The player moved the view: "pan", "zoom" or "rotate". The tutorial listens.
signal looked(kind: String)
## The Underground view went on or off (UX 3.3). The Views list listens.
signal underground_changed(on: bool)

const UNDO_LIMIT: int = 30
## Refusals an undo can never get past: the thing is gone, guests have used
## it, or it has changed. Such an entry is dropped so older ones stay reachable.
const LASTING_REFUSALS: PackedStringArray = ["unknown_id", "undo_blocked", "changed", "gone"]
## Said when a roll back could not put everything back.
const PART_LEFT: String = "Part of it could not be put back."
const FLING_MIN_DP_S: float = 600.0
const FLING_MS: float = 400.0
const EDGE_PUSH_DP: float = 48.0
const EDGE_PUSH_DP_S: float = 600.0
const EDGE_SCROLL_PX: float = 8.0
const KEY_PAN_DP_S: float = 600.0
const KEY_PAN_FAST: float = 2.5
const KEY_ZOOM: float = 1.2
const REPEAT_FIRST_MS: int = 400
const REPEAT_NEXT_MS: int = 250
const PICK_KINDS: PackedStringArray = ["ride", "stall", "guest", "staff", "path", "scenery"]
## The Underground view cuts the ground away this far round its center, in
## tiles (UX 3.3). Taps below the ground count only inside it.
const CUT_TILES: float = 8.0
## How near a tap must come to a figure below the ground, in dp, and to a
## track point, a stall or a path below the ground, in meters.
const BELOW_FIGURE_DP: float = 28.0
const BELOW_REACH_M: float = 1.6
## Said when the Underground view is asked for in a park without it (UX 4.9).
const NO_UNDERGROUND: String = "Underground building isn't available in this park yet."

enum DragOwner { NONE, TOOL, CAMERA }

var park: Park
var view: ParkView
## Set while the track builder is open, else null.
var track: TrackTool
var path: PathTool
var placer: PlaceTool
var demolisher: DemolishTool
var gates: GateTool
## Set while a staff member's patrol zone is being painted, else null.
var zoner: ZoneTool
## Set while the Land tool is open (terrain, water, buying land), else null.
var lander: LandTool
## Set while a saved design is being placed (UX 5.10), else null.
var designing: DesignTool

var gestures: GestureRecognizer = GestureRecognizer.new()
## Follow the build point or the test train (UX 3.2). A pan turns it off.
var follow: bool = false
## The index of the built track piece the last tap with no tool picked, or -1
## when it picked something else (TrackFx, UX 4.22). Read on picked().
var last_pick_segment: int = -1
var is_paused: bool = false
var reduce_motion: bool = false
## Mouse edge scrolling (UX 2.4). The settings screen sets it.
var edge_scroll: bool = false
## Tests set this to drive time; -1 means the real clock.
var now_override: int = -1

var _tool: ParkTool
## {"label": String, "ride": int, "inverse": Array[Dictionary]}, oldest first.
var _undo: Array[Dictionary] = []
## True while start_move closes the builder: no "isn't finished" line then.
var _quiet_close: bool = false
var _screen: Rect2 = Rect2(0, 0, 1920, 1080)
var _free_view: Rect2 = Rect2(0, 0, 1920, 1080)
var _free_view_set: bool = false
var _drag_owner: DragOwner = DragOwner.NONE
## False while a stroke that began near the free view's edge has not left it.
var _push_armed: bool = true
var _fling_velocity: Vector2 = Vector2.ZERO
var _fling_ms: float = 0.0
var _follow_target: Vector3 = Vector3.ZERO
var _has_target: bool = false
var _held_keys: Dictionary[int, String] = {}
var _repeat_code: int = 0
var _repeat_action: String = ""
var _repeat_next_ms: int = 0
var _mouse_pos: Vector2 = Vector2(-1, -1)
var _last_pick_point: Vector3 = Vector3.ZERO
var _has_pick: bool = false
var _last_frame_ms: int = -1
## The builder selection per ride for this session (UX 4.24).
var _selections: Dictionary[int, Dictionary] = {}
## What new track tools ask about pieces. Tests swap in a stand-in.
var track_queries: TrackQueries = TrackQueries.new()
## The last path style used this session.
var _path_style: String = "paved"
## The last queue look picked, and whether painting was on: both kept for
## the session (UX 5.2, 5.3).
var _queue_style: String = "paved"
var _paint_on: bool = false
## Whether wall fronts are turned (EdgeTool.flipped), kept for the session.
var _edge_out: bool = false
## The player's own Underground switch: the Views list and the U key.
var underground_wanted: bool = false
## A tool's build point is under the ground: the view is on by itself
## (UX 4.8), cut round _below_at.
var _below: bool = false
var _below_at: Vector3 = Vector3.INF
var _underground_was: bool = false


func setup(shown_park: Park, park_view: ParkView) -> void:
	close_tool()
	# A plan in slices, and the plans kept, belong to the park left behind: let go of
	# them, so that park can be freed.
	if park != shown_park:
		RideLink.forget()
	park = shown_park
	view = park_view
	_waiting_plans.clear()
	_pending = {}
	_placed_looking = 0
	_placed_since = -1
	_undo.clear()
	_selections.clear()
	underground_wanted = false
	_below = false
	_below_at = Vector3.INF
	_underground_was = false
	follow = false
	_has_target = false
	undo_changed.emit()
	info_changed.emit()


func _ready() -> void:
	get_viewport().size_changed.connect(_on_resized)
	_on_resized()


func _process(_delta: float) -> void:
	step()


## Losing focus or pausing the app drops every held key, repeat, touch and
## unfinished stroke: their release events may never arrive (review M3).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and park != null:
		# The park screen goes (the player left the park): a look under way keeps
		# that park until the next plan, so it is let go of now.
		RideLink.forget()
		park = null
		return
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		release_input()


## Forgets all input in progress. A stroke being painted is cancelled, not built.
func release_input() -> void:
	for g: Gesture in gestures.reset():
		_route(g)
	_drag_owner = DragOwner.NONE
	_held_keys.clear()
	_stop_repeat()
	_fling_ms = 0.0
	_mouse_pos = Vector2(-1, -1)


## Touch and mouse on the world. Controls that took the event never get here.
func handle_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse_pos = (event as InputEventMouse).position
	var was_busy: bool = gestures.is_busy()
	for g: Gesture in gestures.feed(event, _now()):
		_route(g)
	# The first finger or the left button just went down: a tool may show
	# where a tap would build before it lifts (UX 5.3, wall pieces).
	if not was_busy and _tool != null:
		var down: Vector2 = press_point(event)
		if down.x >= 0.0:
			_tool.press(down)
		elif _tool != null and not gestures.is_busy():
			# A mouse moving with no button held (Windows): the same ghost.
			var motion: InputEventMouseMotion = event as InputEventMouseMotion
			if motion != null and motion.button_mask == 0 and motion.device != InputEvent.DEVICE_ID_EMULATION:
				_tool.hover(motion.position)


## Where a first touch or a left click went down, or (-1, -1) for any other
## event. Mouse events made from touches are left out.
static func press_point(event: InputEvent) -> Vector2:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return Vector2(-1, -1)
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed:
		return touch.position
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		return button.position
	return Vector2(-1, -1)


## One frame of the host: long press, held keys, fling, edge push, repeats.
## _process calls it; tests call it with now_override set.
func step() -> void:
	var now: int = _now()
	var dt: float = 0.0 if _last_frame_ms < 0 else clampf((now - _last_frame_ms) / 1000.0, 0.0, 0.1)
	_last_frame_ms = now
	for g: Gesture in gestures.poll(now):
		_route(g)
	_key_pan(dt)
	_fling_step(dt)
	_edge_push(dt)
	_edge_scroll(dt)
	_repeat_step(now)
	if _tool != null:
		_tool.frame(now)
	_step_look()
	_placed_wait(now)


## A plan that looks for this long or less shows no words about looking, so a
## short look never flickers: the reader keeps what it showed, or shows
## nothing new, until the plan comes or this time has passed.
const LOOK_QUIET_MS: int = 250


## The rides whose plan was left looking (plan_connect), oldest first.
## RideLink looks for one ride at a time.
var _waiting_plans: Array[int] = []


## Nobody waits for this ride's plan any more (its card closed while it
## looked): no more slices are taken for it, and when the look under way is
## this ride's it is dropped (RideLink.forget, which clears the kept plans too).
func drop_look(ride_id: int) -> void:
	drop_join(ride_id)
	_waiting_plans.erase(ride_id)
	if _placed_looking == ride_id:
		_placed_looking = 0
	# The look under way is this ride's: let go of it, and of what it holds.
	if park != null and RideLink.looking(park, ride_id):
		RideLink.forget()


## A join promised by a button and left to finish once its plan is there (run_joined):
## {"ride", "paid" (what the command cost), "most" (the button's whole price),
## "key" (_join_key at the tap), "reopen"}, or empty.
var _pending: Dictionary = {}
## How the last promised join ended: {"ride", "ok", "words"}. The card says it.
var last_join: Dictionary = {}
## Promised joins, for tests: "now" joined in the tap, "later" joined by itself
## once the plan came, "asked" left to the card's button (dearer, no way, short of
## cash, the park changed, or dropped).
var join_counts: Dictionary = {"now": 0, "later": 0, "asked": 0}


## Words of a promised join that is under way, for the Connect card.
const CONNECTING: String = "Connecting %s to the paths..."


## True while the join of this ride, promised by the button tapped, waits for its plan.
func joining(ride_id: int) -> bool:
	return ride_id != 0 and int(_pending.get("ride", 0)) == ride_id


## The Connect card of a promised join was put away (closed, or a tap beside it):
## the join goes on; if it then asks after all, the card comes back.
func join_card_away(ride_id: int) -> void:
	if joining(ride_id):
		_pending["away"] = true


## The ride opens again once its promised join is done (a move of an open ride).
func reopen_after_join(ride_id: int) -> void:
	if joining(ride_id):
		_pending["reopen"] = true


## Nobody waits for the promised join any more (Undo, the card closed on purpose,
## the player's own gate or queue tool on that ride): the card asks instead.
func drop_join(ride_id: int = 0, why: String = "dropped") -> void:
	if _pending.is_empty() or (ride_id != 0 and not joining(ride_id)):
		return
	last_join = {"ride": int(_pending["ride"]), "ok": false, "words": "", "why": why}
	var away: bool = bool(_pending.get("away", false))
	_pending = {}
	# The plan asks after all (dearer, no way, short, changed): a card put away comes back.
	if away and why != "dropped" and park != null and park.rides.ride(int(last_join["ride"])) != null:
		offer_queue(int(last_join["ride"]))
	join_counts["asked"] = int(join_counts["asked"]) + 1


func _join_later(ride_id: int, paid: int, most: int) -> void:
	drop_join()
	_pending = {"ride": ride_id, "paid": paid, "most": most, "key": _join_key(ride_id), "reopen": false}


## What a promised join depends on: the undo stack (an Undo, or any new step) and
## what the plan reads of the park. Not the ride's state, which a test changes.
func _join_key(ride_id: int) -> Array:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null:
		return []
	var w: World = park.world
	return [_pushes, _undo.size(), w.shape_version, w.paths.version, w.paths.nodes.size(), w.items_version,
		w.land_version, w.edge_version, w.gate_node, park.rides.ids.size(), w.scenery_ids.size(), w.next_scenery_id,
		r.entrance, r.exit, r.entrance_dir, r.exit_dir, park.finance.enabled]


## The plan of a promised join is there: it is built, merged into the step of the
## tap, when it costs no more than the button showed all told, the park can pay
## and nothing changed since. Otherwise the card asks, with the price. Never waits.
func _finish_join(ride_id: int) -> void:
	if not joining(ride_id):
		return
	var e: Dictionary = _pending
	if _join_key(ride_id) != e["key"]:
		drop_join(0, "changed %s -> %s" % [str(e["key"]), str(_join_key(ride_id))])
		return
	var plan: Dictionary = plan_connect(ride_id)
	if bool(plan.get("looking", false)):
		return
	var commands: Array = plan.get("commands", []) as Array
	var cost: int = int(plan.get("cost", 0))
	if not bool(plan.get("ok", false)) or commands.is_empty():
		drop_join(0, "no way: %s" % str(plan.get("text", "")))
		return
	if int(e["paid"]) + cost > int(e["most"]):
		drop_join(0, "dearer: %d + %d > %d" % [int(e["paid"]), cost, int(e["most"])])
		return
	if not park.finance.can_pay(cost):
		drop_join(0, "short")
		return
	_pending = {}
	var before: int = _pushes
	var why: String = connect_ride(ride_id, plan)
	if not why.is_empty():
		last_join = {"ride": ride_id, "ok": false, "words": why}
		join_counts["asked"] = int(join_counts["asked"]) + 1
		if bool(e.get("away", false)):
			offer_queue(ride_id)
		return
	if _pushes > before:
		merge_last_undo(ride_id)
	var r: Ride = park.rides.ride(ride_id)
	var words: String = "%s is joined to the paths." % r.name
	if bool(e["reopen"]):
		var open: Dictionary = RideArea.ride_open(ride_id)
		if park.check(open).ok and run(open, "Open", ride_id, false).ok:
			mark_reopened(ride_id)
			words += " It is open again."
	last_join = {"ride": ride_id, "ok": true, "words": words}
	notice.emit(words, true)
	join_counts["later"] = int(join_counts["later"]) + 1
	info_changed.emit()


## One step a frame of the look plan_connect left under way (RideLink.look_on).
## When no ride that waits is looked for any more (the look ended, the park
## changed under it, or another ride's look took its place), the oldest is
## told to ask again (connect_plan_ready), one a frame, so two readers never
## take the look from each other in turn. A ride that is gone just leaves.
func _step_look() -> void:
	if _waiting_plans.is_empty() or park == null:
		return
	for i: int in range(_waiting_plans.size() - 1, -1, -1):
		if park.rides.ride(_waiting_plans[i]) == null:
			_waiting_plans.remove_at(i)
	for id: int in _waiting_plans:
		if RideLink.looking(park, id):
			if not RideLink.look_on(park):
				return
			break
	if _waiting_plans.is_empty():
		return
	var id: int = _waiting_plans.pop_front()
	_finish_join(id)
	_placed_plan_ready(id)
	connect_plan_ready.emit(id)


## "" when no tool is active (pan, zoom and tap to select still work).
func tool_name() -> String:
	return _tool.tool_name() if _tool != null else ""


func start_path(queue: bool, style: String, ride_id: int = 0) -> void:
	close_tool()
	var keep_style: String = _queue_style if queue else _path_style
	var tool: PathTool = PathTool.new()
	tool.queue = queue
	tool.ride_id = ride_id
	tool.connected.connect(_on_ride_connected)
	tool.style = style if not style.is_empty() else keep_style
	path = tool
	_set_tool(tool)


## kind: "ride", "stall", "item" or "scenery".
func start_place(kind: String, def_id: String) -> void:
	if kind == "ride" and park != null:
		var def: RideDef = park.defs.ride(def_id)
		if def != null and def.kind == "tracked":
			start_track(def_id)
			return
	close_tool()
	# Walls, fences and hedges stand on tile edges and are drawn in rows.
	# Posters, awnings and neon signs hang on them (F26). A signpost stands
	# on its own, whatever its model's size.
	var sd: SceneryDef = park.defs.scenery_item(def_id) if kind == "scenery" and park != null else null
	var face: bool = sd != null and sd.face
	var edge: bool = sd != null and not face and sd.role != "signpost" and WorldArea.is_edge_def(sd)
	var tool: PlaceTool = FaceTool.new() if face else (EdgeTool.new() if edge else PlaceTool.new())
	if edge:
		(tool as EdgeTool).flipped = _edge_out
	tool.kind = kind
	tool.def_id = def_id
	tool.paint = _paint_on
	tool.ride_placed.connect(_on_ride_placed)
	placer = tool
	_set_tool(tool)


## Look inside (UX 5.3): walls toward the camera drop to a stub and roofs
## hide, so the player sees into buildings. The state lives in the view.
func see_inside() -> bool:
	return view != null and view.see_inside_on()


func set_see_inside(on: bool) -> void:
	if view != null:
		view.set_see_inside(on)
	info_changed.emit()


## True while a scenery tool is open: the strip then shows Look inside.
func can_see_inside() -> bool:
	return placer != null and placer.kind == "scenery"


## The pieces of the set the open scenery item belongs to, for a row of
## chips on the tool bar (UX 5.3, "The set row"): the walls, the door, the
## trim and the roofs of one theme, in that order, as {"id", "name",
## "price", "current"}. Only what the park offers now. Empty for an item of
## no set.
func set_pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if placer == null or placer.kind != "scenery" or park == null:
		return out
	var own: SceneryDef = park.defs.scenery_item(placer.def_id)
	# Wall pieces (F26) have no set row: they hang on any wall.
	if own == null or own.face or own.theme.is_empty() or not (WorldArea.is_edge_def(own) or _is_roof_def(own)):
		return out
	var groups: Array[Array] = [[], [], [], []]
	var ids: Array = park.defs.scenery.keys()
	ids.sort()
	for id: Variant in ids:
		var def: SceneryDef = park.defs.scenery_item(str(id))
		if def == null or def.face or def.theme != own.theme or not RideArea.is_available(park, def.id):
			continue
		var group: int = -1
		if _is_roof_def(def):
			group = 3
		elif WorldArea.is_edge_def(def):
			group = 2 if def.cap else (1 if def.role == "gate" else 0)
		if group >= 0:
			groups[group].append({"id": def.id, "name": def.name, "price": def.build_cost, "current": def.id == own.id})
	for g: Array in groups:
		for entry: Dictionary in g:
			out.append(entry)
	return out


## Picks another piece of the open item's set (set_pieces), keeping which
## way the fronts face. False for an id that is not in the set.
func switch_piece(id: String) -> bool:
	for entry: Dictionary in set_pieces():
		if str(entry["id"]) == id:
			if not bool(entry["current"]):
				start_place("scenery", id)
			return true
	return false


static func _is_roof_def(def: SceneryDef) -> bool:
	return str(def.model_params.get("piece", "")) == "roof"


## True when the open tool places something a player may paint in rows by
## dragging: trees, plants, gardens, fences, walls, lamps, benches, bins
## (PlaceTool.PAINT_PIECES). The UI shows the Paint switch only then.
func can_paint() -> bool:
	return placer != null and placer.can_paint()


## True while a drag paints: the switch is on and the item can be painted.
func painting() -> bool:
	return placer != null and placer.paints()


## The Paint switch. The choice is kept for the session and carried to the
## next item that can be painted.
func set_painting(on: bool) -> void:
	_paint_on = on
	if placer != null:
		placer.paint = on
		placer.refresh()


## Path looks for the path tool's picker (DESIGN 5.7): [{"id", "name",
## "price"}], the plain ones first, then the theme ones. price: cents a flat
## tile, -1 in a park without money.
func path_styles() -> Array[Dictionary]:
	return _styles(PathNode.KIND_PATH)


## The same for queues. Every queue costs the same.
func queue_styles() -> Array[Dictionary]:
	return _styles(PathNode.KIND_QUEUE)


const STYLE_NAMES: Dictionary[String, String] = {
	"gravel": "Gravel", "paved": "Paved", "brick": "Brick", "boardwalk": "Boardwalk",
	"fair": "Fair", "western": "Western", "pirate": "Pirate", "space": "Space",
	"jungle": "Jungle", "castle": "Castle", "spooky": "Spooky", "candy": "Candy",
}


func _styles(kind: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: PackedStringArray = PackedStringArray(["gravel", "paved", "brick", "boardwalk"])
	ids.append_array(WorldArea.THEMED_STYLES)
	for id: String in ids:
		var price: int = -1
		if park != null and park.finance.enabled:
			price = WorldArea.style_cost(park, kind, id)
		out.append({"id": id, "name": STYLE_NAMES.get(id, id.capitalize()), "price": price})
	return out


## The path look in use: the open path tool's, else the last one picked.
func path_style() -> String:
	return path.style if path != null and not path.queue else _path_style


func queue_style() -> String:
	return path.style if path != null and path.queue else _queue_style


## Picks the path look for the open path tool and the next ones. An unknown
## id is ignored.
func set_path_style(id: String) -> void:
	if not WorldArea.style_ok(id):
		return
	_path_style = id
	if path != null and not path.queue:
		path.set_style(id)


func set_queue_style(id: String) -> void:
	if not WorldArea.style_ok(id):
		return
	_queue_style = id
	if path != null and path.queue:
		path.set_style(id)


## Places a ride's entrance, then its exit.
func start_gates(ride_id: int) -> void:
	close_tool()
	var tool: GateTool = GateTool.new()
	tool.ride_id = ride_id
	tool.finished.connect(_on_gates_finished)
	tool.all_placed.connect(_on_gates_all_placed)
	gates = tool
	_set_tool(tool)


## Paints a staff member's patrol zone (UX 5.9).
func start_zone(staff_id: int) -> void:
	close_tool()
	var tool: ZoneTool = ZoneTool.new()
	tool.staff_id = staff_id
	zoner = tool
	_set_tool(tool)


## The Land tool: shape the ground, set water, buy land (UX 5.4 to 5.6).
func start_land() -> void:
	close_tool()
	var tool: LandTool = LandTool.new()
	lander = tool
	_set_tool(tool)


func start_demolish() -> void:
	close_tool()
	var tool: DemolishTool = DemolishTool.new()
	demolisher = tool
	_set_tool(tool)


## A saved design: its whole layout as one ghost to move, turn and place.
## With sliced the spot search for the ghost runs a few ms a frame and the bar
## says "Looking for a good spot..."; else it is done before this returns.
func start_design(design: TrackDesign, sliced: bool = false) -> void:
	close_tool()
	var tool: DesignTool = DesignTool.new()
	tool.design = design
	tool.sliced = sliced
	designing = tool
	_set_tool(tool)


## Moves a whole ride (UX 5.11): its own ghost starts where it stands. A
## ride that is not empty yet waits, and the strip says for what. With
## from_builder, Move and Cancel go back to the track builder.
## The ride the ride page just closed for a move (Close and move): the move
## tool opens it again after the move, or when it is left. 0 for none.
var move_reopen: int = 0


func start_move(ride_id: int, from_builder: bool = false) -> void:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null:
		notice.emit("That ride isn't there any more.", false)
		return
	# The builder closes without its "isn't finished" line: the ride is in hand.
	_quiet_close = true
	close_tool()
	_quiet_close = false
	var tool: MoveTool = MoveTool.new()
	tool.ride_id = ride_id
	tool.from_builder = from_builder
	tool.reopen = move_reopen == ride_id and not from_builder
	move_reopen = 0
	tool.sliced = true
	designing = tool
	_set_tool(tool)


## What the button showed for the queue and paths, for run_joined().
const JOIN_NONE: int = -1
## Not known yet (the look for a way was still running): no join, no check.
const JOIN_UNKNOWN: int = -2


## Runs a command that puts a ride somewhere (a move, a ready made coaster)
## and joins its queue and exit path in the same undo step, for exactly the
## price the button showed. join is that price for the queue and paths
## (cents), JOIN_NONE when the button showed none, or JOIN_UNKNOWN to run
## the command alone. The game's own plan (plan_connect) prices the join once
## the ride stands there. A lower price is taken as it is. A higher one, or
## no way where the button showed one, or a way where it showed none, keeps
## nothing: the command is taken back and no money changes. Returns
## {"result", "joined", "back", "join"}: back is true when it was taken back,
## join the true price of the join there (JOIN_NONE when there is no way).
func run_joined(command: Dictionary, label: String, ride_id: int, join: int, most: int = MOST_ANY) -> Dictionary:
	var out: Dictionary = {"result": null, "joined": false, "back": false, "join": JOIN_NONE, "dearer": false}
	if park == null:
		out["result"] = CommandResult.failure("not_built")
		return out
	# The stack as it was: a step taken back leaves it so, the oldest step too.
	var keep: Array[Dictionary] = _undo.duplicate()
	var res: CommandResult = park.execute(command.duplicate(true))
	out["result"] = res
	if not res.ok:
		notice.emit(ToolText.reason(park, res), false)
		info_changed.emit()
		return out
	var id: int = ride_id if ride_id != 0 else int(res.data.get("id", 0))
	# Dearer than the check the button showed: nothing is kept.
	if res.cost - res.refund > most:
		_take_back([] as Array[Dictionary], res, keep)
		out["back"] = true
		out["dearer"] = true
		return out
	var ride: Ride = park.rides.ride(id)
	if join == JOIN_UNKNOWN or ride == null:
		_keep_step(label, id, res)
		return out
	var need: bool = not RideLink.problem(park, ride).is_empty()
	# Never a long search in this frame: a plan still looked for after the tap is
	# left to the Connect card, which says it looks and changes in place.
	var plan: Dictionary = plan_connect(id) if need else {}
	if need and bool(plan.get("looking", false)):
		_keep_step(label, id, res)
		out["looking"] = true
		# The button showed a join price: the promise is kept. The join comes by
		# itself, in this same undo step, once the plan is there (_finish_join).
		if join >= 0:
			_join_later(id, res.cost - res.refund, most + join if most < MOST_ANY - join else MOST_ANY)
			out["pending"] = true
		return out
	var actual: int = 0
	if need:
		var commands: Array = plan.get("commands", []) as Array
		actual = int(plan["cost"]) if bool(plan.get("ok", false)) and not commands.is_empty() else JOIN_NONE
	# Joined already, or no way, as shown: nothing more is charged.
	if (not need and join <= 0) or (actual == JOIN_NONE and join == JOIN_NONE):
		_keep_step(label, id, res)
		return out
	out["join"] = actual
	if actual >= 0 and join >= 0 and actual <= join:
		_keep_step(label, id, res)
		var before: int = _pushes
		if connect_ride(id, plan).is_empty():
			if _pushes > before:
				merge_last_undo(id)
			out["joined"] = true
			join_counts["now"] = int(join_counts["now"]) + 1
			return out
		# Words back, but the join may have built and paid and still left the
		# ride unjoined: whatever it kept goes back too, before the command.
		var left: Array[Dictionary] = []
		if _pushes > before and not _undo.is_empty():
			left = _undo[_undo.size() - 1]["inverse"]
		_take_back(left, res, keep)
		out["back"] = true
		out["join"] = JOIN_NONE
		return out
	# Not the price shown: the command goes back, and the money with it.
	_take_back([] as Array[Dictionary], res, keep)
	out["back"] = true
	return out


## Undo steps pushed so far: a full stack keeps its size, so run_joined counts
## these to see whether a join left a step.
var _pushes: int = 0


## The last ready made coaster placed the easy way: {"ride", "joined",
## "lower", "spent"}: joined is true when Place joined its queue, lower when
## it cost less than its button showed, spent what left the cash (below zero
## when money came back). UiReadyRide says so.
var last_placed: Dictionary = {}


## No ceiling on the command's own price (run_joined).
const MOST_ANY: int = 1 << 62


## The command of run_joined stays: its undo step, as run() pushes it.
func _keep_step(label: String, ride_id: int, res: CommandResult) -> void:
	if not res.inverse.is_empty():
		_push_undo(label, ride_id, res.inverse.duplicate(), res.cost - res.refund)
	info_changed.emit()


## Takes back what run_joined did: first the inverse of what a join left,
## then the command; the undo stack is put back as it was.
func _take_back(left: Array[Dictionary], res: CommandResult, keep: Array[Dictionary]) -> void:
	for command: Dictionary in left:
		park.execute(_sum_checked(command))
	var done: Array[CommandResult] = [res]
	_roll_back(done)
	_undo = keep
	undo_changed.emit()
	info_changed.emit()


## A new coaster (station placement first), or an existing one.
func start_track(def_id: String) -> void:
	close_tool()
	var tool: TrackTool = TrackTool.new()
	tool.queries = track_queries
	tool.def_id = def_id
	track = tool
	_set_tool(tool)


## Opens the builder on a ride. A finished track with no entrance or exit
## goes on to placing them, unless gates is false: Fix it myself after a
## failed test (ui_park_screen.gd) opens the track alone.
func edit_track(ride_id: int, gates: bool = true) -> void:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null:
		notice.emit("That ride isn't there any more.", false)
		return
	close_tool()
	var tool: TrackTool = TrackTool.new()
	tool.queries = track_queries
	tool.def_id = ride.def.id if ride.def != null else ""
	tool.ride_id = ride_id
	if _selections.has(ride_id):
		tool.selection = _selections[ride_id].duplicate()
	track = tool
	_set_tool(tool)
	if ride.track != null and ride.track.is_circuit_complete():
		var missing: bool = ride.entrance.x < 0 or ride.exit.x < 0
		if missing and gates:
			tool._start_gates()


## The whole plan for joining a ride: every station not joined yet, worked
## out at once, without building anything (RideLink.plan_ride has the keys:
## ok, commands, cost, note, text, spot, stations, missing, count). Planned
## once while the park stays the same, so the card and the tap agree.
## Where the ground by a gate must be levelled the plan needs a look over the
## ground (95 to 307 ms on the dev PC): it then says "looking" (ok false, no
## price yet), step() takes the look on a step a frame, and connect_plan_ready
## says when to ask again. Nobody offers or charges while it looks. wait runs
## the whole look at once, for the tap that pays (run_joined, connect_ride).
func plan_connect(ride_id: int, wait: bool = false) -> Dictionary:
	if park == null:
		return {"ok": false, "commands": [] as Array[Dictionary], "cost": 0, "note": "", "text": "", "spot": Vector2i(-1, -1),
			"stations": [] as Array[int], "missing": [] as Array[int], "count": 0, "replaced": 0, "looking": false}
	if wait:
		plain_asks += 1
	var made: Dictionary = RideLink.plan_ride(park, ride_id, wait)
	if bool(made.get("looking", false)):
		# No price and nothing to build until the look ends.
		made["commands"] = [] as Array[Dictionary]
		made["cost"] = 0
		if not _waiting_plans.has(ride_id):
			_waiting_plans.append(ride_id)
	return made


## connect_ride when the plan shown is not kept any more (the park changed since):
## nothing is built, and the card or the queue tool looks for it anew.
const LOOK_AGAIN: String = "The park changed. Looking for the way again; its price comes in a moment."


## Plain asks that wait for a whole plan in one call (plan_connect(id, true)),
## for tests: the tools never make one.
var plain_asks: int = 0


## connect_ride with no plan shown, where the join would level ground first.
const LEVEL_FIRST: String = "The ground by its gate has to be levelled first. The card shows what it costs."


## Brings a ride's stations into reach with one tap: places or moves gates
## where needed, takes up loose pieces in the way, and lays the queues and
## the exit paths (plan_connect). shown is the plan the card showed: when the
## park has changed since, nothing is built and the new price is said. All of
## it is one undo step, and all or nothing: a refused step takes everything
## back. Stations that can't be joined are left, and said why. Returns ""
## when the ride is connected now, else why not, in words; the view then
## goes to the spot that is in the way.
func connect_ride(ride_id: int, shown: Dictionary = {}) -> String:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null:
		return "That ride isn't there any more."
	if RideLink.problem(park, ride).is_empty():
		return ""
	# A plan shown while it still looked had no price: nothing is built on it.
	if bool(shown.get("looking", false)):
		return str(shown.get("text", "Looking for a way to the paths."))
	# The plan shown is the one kept; a park changed since needs a new look, which
	# is never done in this frame: the Connect card waits for it and shows the price.
	# No plan shown is only a test's call (every tap shows its plan first): it waits.
	var made: Dictionary = plan_connect(ride_id, shown.is_empty())
	if bool(made.get("looking", false)):
		return LOOK_AGAIN
	var commands: Array[Dictionary] = made["commands"]
	var cost: int = int(made["cost"])
	# Levelling ground is never done unseen: with no plan shown, the Connect
	# card shows the price first and builds nothing now.
	if shown.is_empty() and int(made.get("levels", 0)) > 0:
		offer_queue(ride_id)
		return LEVEL_FIRST
	if not shown.is_empty() and (int(shown.get("cost", 0)) != cost or JSON.stringify(shown.get("commands", [])) != JSON.stringify(commands)):
		return "The park changed since. It now costs %s." % ToolText.money(cost)
	var why: String = str(made["text"])
	if commands.is_empty() or not park.finance.can_pay(cost):
		if why.is_empty():
			why = "It still isn't joined to a path that leads to the park gate."
		_focus_spot(made.get("spot", Vector2i(-1, -1)))
		return why
	var done: Array[CommandResult] = []
	for command: Dictionary in commands:
		var r: CommandResult = park.execute(command.duplicate(true))
		if not r.ok:
			# All or nothing: what ran is taken back, so the park and the
			# cash are as before the tap.
			why = ToolText.reason(park, r)
			if not _roll_back(done):
				why += " " + PART_LEFT
			done.clear()
			info_changed.emit()
			break
		done.append(r)
	# Built and still not joined at the entrance: never keep that, nor the
	# money. Everything is taken back and the words say so.
	if why.is_empty() and not done.is_empty() and RideLink.problem(park, ride) in ["entrance_not_connected", "path_cut_off"]:
		why = "Connect could not join %s to a path that leads to the park gate, so nothing was built and you were not charged. Lay a path nearer, or clear the way." % ride.name
		if not _roll_back(done):
			why += " " + PART_LEFT
		done.clear()
		info_changed.emit()
	if not done.is_empty():
		var inverse: Array[Dictionary] = []
		for i: int in range(done.size() - 1, -1, -1):
			inverse.append_array(done[i].inverse)
		if not inverse.is_empty():
			_push_undo("%s queue and exit path" % ride.name, ride_id if track != null else 0, inverse, _net(done))
		info_changed.emit()
	if _tool != null:
		_tool.refresh()
	if not why.is_empty():
		_focus_spot(made.get("spot", Vector2i(-1, -1)))
		return why
	return "" if RideLink.problem(park, ride).is_empty() else "It still isn't joined to a path that leads to the park gate."


## Sends the view to a tile that is in the way, and stops following.
func _focus_spot(spot: Vector2i) -> void:
	if park == null or not park.world.in_map(spot):
		return
	var at: Vector3 = Vector3((spot.x + 0.5) * World.TILE, 0.0, (spot.y + 0.5) * World.TILE)
	at.y = park.world.ground_at(at.x, at.z)
	follow_to(at, true)
	follow = false


## A queue path from a ride's entrance (offered after the gates are placed).
## The tool shows a ready made connection first; a drag draws another one.
func start_queue(ride_id: int) -> void:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	# No gates yet ("Place them myself" on the card after placing): the
	# entrance and the exit come first, then the queue offer as always.
	if ride != null and ride.track == null and (ride.entrance.x < 0 or ride.exit.x < 0):
		start_gates(ride_id)
		return
	start_path(true, "", ride_id)
	if ride != null and ride.entrance.x >= 0:
		var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
		follow_to(Vector3(front.x * World.TILE + 2.0, park.world.ground_at(front.x * World.TILE + 2.0, front.y * World.TILE + 2.0), front.y * World.TILE + 2.0), true)
		follow = false


## The turn button, and the confirm button of placement tools.
func rotate_ghost() -> void:
	if _tool != null:
		_tool.rotate()


func confirm() -> void:
	if _tool != null:
		_tool.confirm()


## Cancels what is in progress; with nothing in progress, closes the tool.
func cancel() -> void:
	if _tool == null:
		return
	if not _tool.cancel():
		close_tool()


func close_tool() -> void:
	if _tool == null:
		return
	var old: ParkTool = _tool
	if old == track and track.ride_id != 0:
		_selections[track.ride_id] = track.selection.duplicate()
		var ride: Ride = park.rides.ride(track.ride_id)
		if ride != null and ride.track != null and not ride.track.is_circuit_complete() and not _quiet_close:
			notice.emit("%s isn't finished. Tap it to keep building." % ride.name, false)
	if placer is EdgeTool:
		_edge_out = (placer as EdgeTool).flipped
	if path != null:
		if path.queue:
			_queue_style = path.style
		else:
			_path_style = path.style
	if old.changed.is_connected(_on_tool_changed):
		old.changed.disconnect(_on_tool_changed)
	_tool = null
	track = null
	path = null
	placer = null
	demolisher = null
	gates = null
	zoner = null
	lander = null
	designing = null
	_drag_owner = DragOwner.NONE
	_stop_repeat()
	old.end()
	show_below(false)
	tool_changed.emit("")
	info_changed.emit()


func undo() -> void:
	if _undo.is_empty():
		notice.emit("Nothing to undo.", false)
		return
	var entry: Dictionary = _undo[_undo.size() - 1]
	if not _undo_allowed_here(entry):
		notice.emit("The last change was not on this ride.", false)
		return
	var inverse: Array[Dictionary] = entry["inverse"]
	var label: String = str(entry["label"])
	# An undo is not a purchase. Only when the whole of it costs money (the
	# undo of a demolish) is the cash checked, once, for the sum. Each step
	# then skips its own cash check, so an undo that brings money back works
	# below zero too.
	var short: String = _undo_short(entry)
	if not short.is_empty():
		notice.emit("Can't undo: %s" % short, false)
		return
	# The commands run one after another, each checked by the park right
	# before it runs, so a later one sees what the earlier ones did: the new
	# pieces of a batch go before the old ones come back on the same tile.
	# A ride the move tool opened again after its move (Close and move) is
	# closed for the undo, which only moves a closed ride, and opened again
	# after, where it then stands: as it was before the move began.
	# What can be known before closing is checked first, and refused with
	# nothing touched: closing sends its whole line away.
	# A ride the Connect card joined and opened in the same tap ("opened")
	# is closed the same way, and stays closed: as it was before the tap.
	var reopened: int = int(entry.get("reopened", 0))
	var opened: int = int(entry.get("opened", 0))
	var closed_for_undo: bool = false
	var reopen_words: String = ""
	var closed_words: String = ""
	if opened != 0:
		var joined: Ride = park.rides.ride(opened)
		if joined != null and joined.state == Ride.State.OPEN:
			if guests_at(joined):
				notice.emit("Can't undo: %s" % guests_on_words(joined), false)
				info_changed.emit()
				return
			if park.execute(RideArea.ride_close(opened)).ok:
				closed_for_undo = true
				closed_words = "%s is closed again." % joined.name
		reopened = 0
	if reopened != 0:
		var shut: Ride = park.rides.ride(reopened)
		if shut != null and shut.state == Ride.State.OPEN:
			var block: CommandResult = _reopened_block(shut, inverse)
			if block != null:
				var said: String = _block_words(block, shut)
				if block.error == "undo_blocked" or block.error in LASTING_REFUSALS:
					_undo.pop_back()
					undo_changed.emit()
					notice.emit("Can't undo %s: %s Undo now goes to the change before it." % [label, said], false)
				else:
					notice.emit("Can't undo: %s" % said, false)
				info_changed.emit()
				return
			if park.execute(RideArea.ride_close(reopened)).ok:
				closed_for_undo = true
	var refund: int = 0
	var cost: int = 0
	var done: Array[CommandResult] = []
	var failed: CommandResult = null
	var failed_type: String = ""
	var open_joined: Array[int] = _open_and_joined()
	for command: Dictionary in inverse:
		var r: CommandResult = park.execute(_sum_checked(command))
		if not r.ok:
			failed = r
			failed_type = str(command.get("type", ""))
			break
		done.append(r)
		refund += r.refund
		cost += r.cost
	# Never an open ride left with no way in or out: the undo goes back whole
	# and says to close the ride first.
	var cut: Ride = null if failed != null else _cut_off_since(open_joined)
	if cut != null:
		failed = CommandResult.failure("cut_open_ride", {"ride": cut.id})
		failed_type = "cut_open_ride"
	if failed != null:
		# Put back what ran, newest first, so the undo happens as a whole or
		# not at all. An entry that can never pass now, or could not be put
		# back whole, is dropped so older changes stay reachable.
		var whole: bool = _roll_back(done)
		if closed_for_undo:
			reopen_words = _open_if_can(reopened if reopened != 0 else opened)
		# A move's undo has its own words (moved since, ridden since).
		var why: String = ToolText.move_reason(park, failed) if failed_type == "ride_move" else ToolText.reason(park, failed)
		if failed_type == "cut_open_ride":
			why = "It would leave %s open with no way in or out. Close it first, then Undo." % cut.name
		var tail: String = "" if reopen_words.is_empty() else " " + reopen_words
		if not whole:
			_undo.pop_back()
			undo_changed.emit()
			notice.emit("Can't undo %s: %s %s Undo now goes to the change before it.%s" % [label, why, PART_LEFT, tail], false)
		elif failed.error in LASTING_REFUSALS:
			_undo.pop_back()
			undo_changed.emit()
			notice.emit("Can't undo %s: %s Undo now goes to the change before it.%s" % [label, why, tail], false)
		else:
			notice.emit("Can't undo: %s%s" % [why, tail], false)
		if _tool != null:
			_tool.refresh()
		info_changed.emit()
		return
	_undo.pop_back()
	# The Undo ran: a join promised for the step it took back is not made.
	drop_join()
	undo_changed.emit()
	if closed_for_undo and reopened != 0:
		reopen_words = _open_if_can(reopened)
	elif closed_for_undo:
		reopen_words = closed_words
	# What came back in all: a batch may pay back for new pieces and charge
	# for old ones put back.
	var money: String = ""
	if park.finance.enabled and refund > cost:
		money = " Refunded %s." % ToolText.money(refund - cost)
	elif park.finance.enabled and cost > refund:
		money = " Paid %s." % ToolText.money(cost - refund)
	notice.emit("Undone: %s.%s%s" % [label, money, "" if reopen_words.is_empty() else " " + reopen_words], true)
	if _tool != null:
		_tool.refresh()
	info_changed.emit()




## Guests aboard or in the line of a ride, or its train or cycle out on its
## run: an undo that would close it is refused (undo()). Reads only.
static func guests_at(r: Ride) -> bool:
	var busy: bool = r.rider_count() > 0 or r.queue.size() > 0
	for phase: int in r.train_phase:
		busy = busy or phase == Ride.Phase.RUNNING
	if r.track != null:
		for tr: TrackTrain in r.track.trains:
			busy = busy or tr.frozen or absf(tr.speed) > 0.01
	elif r.phase == Ride.Phase.RUNNING:
		busy = true
	return busy


## "Guests are on Hedge Maze 1. Close it first, then Undo."
static func guests_on_words(r: Ride) -> String:
	return "Guests are on %s. Close it first, then Undo." % r.name


## The open rides with nothing missing (RideLink.problem), by id. Reads only.
func _open_and_joined() -> Array[int]:
	var out: Array[int] = []
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN and RideLink.problem(park, r).is_empty():
			out.append(id)
	return out


## The first of these rides that is open still and no longer joined, or null.
func _cut_off_since(ids: Array[int]) -> Ride:
	for id: int in ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN and not RideLink.problem(park, r).is_empty():
			return r
	return null
const RIDDEN_SINCE: String = "Guests have ridden it since it moved, so it stays."


## What riders_total was when the move in these undo commands was made, -1
## when they hold no move.
static func _move_riders(inverse: Array[Dictionary]) -> int:
	for command: Dictionary in inverse:
		if str(command.get("type", "")) == "ride_move" and CommandInput.is_int(command.get("riders"), 0, 1 << 40):
			return int(command["riders"])
	return -1


## Opens a ride when the park allows it, with no undo step. "" when it
## opened, else the sentence that it stays closed and what opens it.
func _open_if_can(ride_id: int) -> String:
	var open: Dictionary = RideArea.ride_open(ride_id)
	var can: CommandResult = park.check(open)
	if can.ok and park.execute(open).ok:
		return ""
	return MoveTool.closed_words(park, can)


## Why the undo of a move can't pass, asked while the ride the move tool
## opened again is still open, so nothing is closed for an undo that is then
## refused: riders aboard or a train or the ride out on its run ("not_empty"),
## and everything else a move back checks (RideMove.check_as_closed: built on
## since, ridden since, moved since). null when it can go on. Reads only.
func _reopened_block(r: Ride, inverse: Array[Dictionary]) -> CommandResult:
	var back: Dictionary = {}
	for command: Dictionary in inverse:
		if str(command.get("type", "")) == "ride_move":
			back = command
			break
	if back.is_empty():
		return null
	var at_move: int = _move_riders(inverse)
	if at_move >= 0 and r.riders_total > at_move:
		return CommandResult.failure("undo_blocked", {"ride": r.id})
	if guests_at(r):
		return CommandResult.failure("not_empty", {"ride": r.id})
	var as_closed: CommandResult = RideMove.check_as_closed(park, _sum_checked(back))
	return null if as_closed.ok else as_closed


## The words of a refusal from _reopened_block.
func _block_words(block: CommandResult, r: Ride) -> String:
	match block.error:
		"undo_blocked":
			return RIDDEN_SINCE
		"not_empty":
			return guests_on_words(r)
	return ToolText.move_reason(park, block)


## The Connect card's "Connect and open": connect_ride with the plan it
## showed, then the ride opens, and the one undo step takes both back (its
## undo closes the ride first, and refuses while guests are on it or in its
## line). "" when it is joined (open, or closed when the park says it
## can't open), else why not, in words.
func connect_and_open(ride_id: int, shown: Dictionary) -> String:
	var before: int = _pushes
	var was: Ride = park.rides.ride(ride_id) if park != null else null
	# Only a ride closed before the tap is closed again by its Undo.
	var was_closed: bool = was != null and was.state == Ride.State.CLOSED
	var why: String = connect_ride(ride_id, shown)
	if not why.is_empty():
		return why
	var open: Dictionary = RideArea.ride_open(ride_id)
	if not was_closed or park.rides.ride(ride_id) == null or not park.check(open).ok or not park.execute(open).ok:
		return ""
	if _pushes > before and not _undo.is_empty():
		_undo[_undo.size() - 1]["opened"] = ride_id
		undo_changed.emit()
	info_changed.emit()
	return ""


## Marks the newest undo step, when it is this ride's, as one after which the
## move tool opened the ride again: its undo closes the ride first (undo()).
func mark_reopened(ride_id: int) -> void:
	if _undo.is_empty() or ride_id == 0:
		return
	var entry: Dictionary = _undo[_undo.size() - 1]
	if int(entry["ride"]) == ride_id:
		entry["reopened"] = ride_id


## Runs the inverse of each result, newest first, so the park is as before
## the first. False when it could not be done whole: a step with no inverse,
## or an inverse refused. A roll back is never a purchase (WorldArea).
func _roll_back(done: Array[CommandResult]) -> bool:
	var whole: bool = true
	for i: int in range(done.size() - 1, -1, -1):
		if done[i].inverse.is_empty():
			whole = false
			continue
		for command: Dictionary in done[i].inverse:
			if not park.execute(_sum_checked(command)).ok:
				whole = false
	return whole


## A copy of an undo command marked as checked for the whole undo, so it
## skips its own cash check (WorldArea.sum_checked).
static func _sum_checked(command: Dictionary) -> Dictionary:
	var c: Dictionary = command.duplicate(true)
	c["sum_checked"] = true
	return c


## What the results cost in all, less what they paid back, in cents.
static func _net(done: Array[CommandResult]) -> int:
	var net: int = 0
	for r: CommandResult in done:
		net += r.cost - r.refund
	return net


## Why an undo entry can't be paid for now, or "": the undo of a change that
## paid money back costs that money again, checked once for the sum.
func _undo_short(entry: Dictionary) -> String:
	var need: int = _undo_need(entry)
	if park.finance.enabled and need > 0 and not park.finance.can_pay(need):
		return "Undoing it costs %s. You have %s." % [ToolText.money(need), ToolText.money(park.finance.cash)]
	return ""


## What undoing an entry costs in all, less what it brings back, in cents
## (below zero when it brings money back). When every step passes its check
## now, the steps don't wait on each other and their checks give the true
## sum: several rides demolished in one stroke, some still waiting for their
## riders (free to call off) and some gone (their refund charged back). When
## a step can't pass yet because it waits on the ones before it (a connect
## lays new pieces where old ones come back), the change's own net is what
## comes back.
func _undo_need(entry: Dictionary) -> int:
	var inverse: Array[Dictionary] = entry["inverse"]
	var need: int = 0
	for command: Dictionary in inverse:
		var c: CommandResult = park.check(_sum_checked(command))
		if not c.ok:
			return -int(entry.get("net", 0))
		need += c.cost - c.refund
	return need


## How many steps the undo stack holds.
func undo_count() -> int:
	return _undo.size()


func can_undo() -> bool:
	if _undo.is_empty():
		return false
	return _undo_allowed_here(_undo[_undo.size() - 1])


## The long press or hover line for Undo (UX 6).
func undo_text() -> String:
	if _undo.is_empty():
		return "Nothing to undo"
	var entry: Dictionary = _undo[_undo.size() - 1]
	if not _undo_allowed_here(entry):
		return "The last change was not on this ride."
	var inverse: Array[Dictionary] = entry["inverse"]
	var short: String = _undo_short(entry)
	if not short.is_empty():
		return "Can't undo: %s" % short
	# Only the first command can be checked against the park as it is now:
	# each later one waits on the ones before it (undo runs them in turn).
	var refused: CommandResult = park.check(_sum_checked(inverse[0])) if not inverse.is_empty() else null
	if refused != null and refused.ok:
		refused = null
	# Open only because the move tool opened it again: the undo closes it
	# first, unless what undo() checks before closing says no.
	var reopened: int = int(entry.get("reopened", 0))
	var opened: Ride = park.rides.ride(int(entry.get("opened", 0)))
	if opened != null and opened.state == Ride.State.OPEN:
		if guests_at(opened):
			return "Can't undo: %s" % guests_on_words(opened)
		# Closed first by the undo: the commands after it are checked then.
		refused = null
	if refused != null and refused.error == "not_closed" and reopened != 0 and park.rides.ride(reopened) != null:
		var shut: Ride = park.rides.ride(reopened)
		var block: CommandResult = _reopened_block(shut, inverse)
		if block != null and (block.error == "undo_blocked" or block.error in LASTING_REFUSALS):
			return "Can't undo %s: %s Undo skips it." % [str(entry["label"]), _block_words(block, shut)]
		if block != null:
			return "Can't undo: %s" % _block_words(block, shut)
		refused = null
	if refused != null:
		if refused.error in LASTING_REFUSALS:
			return "Can't undo %s: %s Undo skips it." % [str(entry["label"]), ToolText.reason(park, refused)]
		return "Can't undo: %s" % ToolText.reason(park, refused)
	# What it brings back in all, or costs: the number the notice says after.
	var need: int = _undo_need(entry)
	if park.finance.enabled and need < 0:
		return "Undo: %s (refund %s)" % [str(entry["label"]), ToolText.money(-need)]
	if park.finance.enabled and need > 0:
		return "Undo: %s (costs %s)" % [str(entry["label"]), ToolText.money(need)]
	return "Undo: %s" % str(entry["label"])


## {"ok": bool, "cost": int, "refund": int, "text": String,
##  "can_confirm": bool, "can_rotate": bool} plus "label" and the tool's own keys.
func info() -> Dictionary:
	if _tool == null:
		return {"ok": false, "cost": 0, "refund": 0, "text": "", "can_confirm": false, "can_rotate": false, "label": ""}
	return _tool.info()


# Services for the tools.

## Executes one command for a tool. A refusal becomes a notice in words. An
## undoable result goes on the undo stack under label, tagged with a ride id
## so the builder's Undo knows it belongs to that ride.
func run(command: Dictionary, label: String, ride_id: int = 0, undoable: bool = true) -> CommandResult:
	if park == null:
		return CommandResult.failure("not_built")
	# A copy, so a tool clearing its own lists later never changes a sent command.
	var result: CommandResult = park.execute(command.duplicate(true))
	if not result.ok:
		notice.emit(ToolText.reason(park, result), false)
	elif undoable and not result.inverse.is_empty():
		_push_undo(label, ride_id, result.inverse.duplicate(), result.cost - result.refund)
	info_changed.emit()
	return result


## Executes several commands as one action, with one undo entry. All or
## nothing: when one is refused, the ones before it are taken back and the
## reason is said. With partial, a refused one is skipped and the rest still
## run (a paint stroke over a tile that is taken). Returns true when any ran.
func run_many(commands: Array[Dictionary], label: String, ride_id: int = 0, partial: bool = false) -> bool:
	if park == null or commands.is_empty():
		return false
	var done: Array[CommandResult] = []
	var first_reason: String = ""
	if not partial:
		# The whole price first, from the checks that pass now (a later
		# command may wait on an earlier one), so a short purse stops it
		# before anything is built.
		var sum: int = 0
		for command: Dictionary in commands:
			var c: CommandResult = park.check(command)
			if c.ok or c.error == "no_cash":
				sum += c.cost - c.refund
		if park.finance.enabled and sum > 0 and not park.finance.can_pay(sum):
			notice.emit("Costs %s. You have %s." % [ToolText.money(sum), ToolText.money(park.finance.cash)], false)
			info_changed.emit()
			return false
	for command: Dictionary in commands:
		var r: CommandResult = park.execute(command.duplicate(true))
		if r.ok:
			done.append(r)
			continue
		if first_reason.is_empty():
			first_reason = ToolText.reason(park, r)
		if not partial:
			if not _roll_back(done):
				first_reason += " " + PART_LEFT
			done.clear()
			break
	var inverse: Array[Dictionary] = []
	for i: int in range(done.size() - 1, -1, -1):
		inverse.append_array(done[i].inverse)
	if not inverse.is_empty():
		_push_undo(label, ride_id, inverse, _net(done))
	if not first_reason.is_empty():
		if done.is_empty():
			notice.emit(first_reason, false)
		else:
			notice.emit("Did %d of %d. %s" % [done.size(), commands.size(), first_reason], false)
	info_changed.emit()
	return not done.is_empty()


## The newest undo entry tagged with one ride id gets another (a new station
## learns its ride id only after it is built).
func retag_undo(from_ride: int, to_ride: int) -> void:
	if not _undo.is_empty() and int(_undo[_undo.size() - 1]["ride"]) == from_ride:
		_undo[_undo.size() - 1]["ride"] = to_ride


## The ride the newest undo step is about, or 0 (no step, or one about no ride).
func undo_ride() -> int:
	return int(_undo[_undo.size() - 1]["ride"]) if not _undo.is_empty() else 0


## The ride the newest undo step closes first ("opened" by Connect and open,
## or "reopened" after a move), whose guests can refuse it (guests_at); 0 for
## none.
func undo_closes() -> int:
	if _undo.is_empty():
		return 0
	var entry: Dictionary = _undo[_undo.size() - 1]
	return int(entry.get("opened", 0)) if int(entry.get("opened", 0)) != 0 else int(entry.get("reopened", 0))


## True when one Undo takes back the step that built this ride: the newest
## step is about it and takes it down (the station alone, or with what was
## joined to its step). With pieces built after it, one Undo takes off only
## the last piece. The track tool then says "Undo, then place it somewhere
## else." Pure.
func undo_takes_ride(ride_id: int) -> bool:
	if ride_id == 0 or _undo.is_empty():
		return false
	var entry: Dictionary = _undo[_undo.size() - 1]
	if int(entry["ride"]) != ride_id:
		return false
	var inverse: Array[Dictionary] = entry["inverse"]
	for command: Dictionary in inverse:
		if str(command.get("type", "")) == "ride_demolish" and int(command.get("ride", 0)) == ride_id:
			return true
	return false


## Joins the newest undo step to the one before it, when the older is about
## ride_id and the newer is about it or about no ride: one Undo then takes both
## back, the newer first. Returns whether it did. A placed ride and the queue
## laid after it become one step.
func merge_last_undo(ride_id: int) -> bool:
	if _undo.size() < 2 or ride_id == 0:
		return false
	var newer: Dictionary = _undo[_undo.size() - 1]
	var older: Dictionary = _undo[_undo.size() - 2]
	if int(older["ride"]) != ride_id or (int(newer["ride"]) != ride_id and int(newer["ride"]) != 0):
		return false
	var inverse: Array[Dictionary] = []
	inverse.append_array(newer["inverse"])
	inverse.append_array(older["inverse"])
	older["inverse"] = inverse
	older["net"] = int(older.get("net", 0)) + int(newer.get("net", 0))
	older["label"] = "%s and its queue" % str(older["label"])
	_undo.pop_back()
	undo_changed.emit()
	return true


func camera() -> CameraRig:
	return view.camera() if view != null else null


func paused() -> bool:
	return is_paused


func set_free_view(rect: Rect2) -> void:
	_free_view = rect
	_free_view_set = true


func free_view() -> Rect2:
	return _free_view


func free_view_center() -> Vector2:
	return _free_view.get_center()


func set_px_per_dp(value: float) -> void:
	gestures.px_per_dp = clampf(value, 0.25, 16.0)


func px_per_dp() -> float:
	return gestures.px_per_dp


## Sets the follow target. With follow on, or when forced, or when the target
## left the free view, the camera moves to it and follow turns on (UX 3.2).
func follow_to(point: Vector3, force: bool = false) -> void:
	_follow_target = point
	_has_target = true
	if force or follow or not _in_free_view(point, 1.0):
		follow = true
		_focus(point)


## Keeps a moving target inside the middle half of the free view.
func keep_in_view(point: Vector3) -> void:
	_follow_target = point
	_has_target = true
	if follow and not _in_free_view(point, 0.5):
		_focus(point)


## The Follow button and the Home key.
func recenter() -> void:
	if _has_target:
		follow = true
		_focus(_follow_target)
	elif _has_pick:
		_focus(_last_pick_point)
	info_changed.emit()


## Moves the camera to a point only when it is outside the middle of the free
## view. Follow is left as it was. The tutorial uses it to show its target.
## Marks, under the ghost, the map's own trees and plants a placing check
## would clear (TreeClearing: "clear" holds their ids). The strip says how
## many (ToolText.clears).
func mark_trees(result: CommandResult) -> void:
	if result != null and result.ok and result.data.get("clear") is Array:
		mark_tree_ids(result.data["clear"])


## The same for a list of tree ids (a Connect plan's "clear").
func mark_tree_ids(ids: Array) -> void:
	if view == null:
		return
	var tiles: Array[Vector2i] = tree_tiles(park, ids)
	if not tiles.is_empty():
		if view.has_method("show_clears"):
			view.show_clears(tiles)
		else:
			view.show_tiles(tiles, true)


## The tiles of the trees and plants with these ids, or none.
static func tree_tiles(shown: Park, ids: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if shown == null:
		return out
	for v: Variant in ids:
		if not (v is int or v is float):
			continue
		var item: Dictionary = shown.world.scenery_item(int(v))
		if item.is_empty() or not (item.get("tile") is Vector2i):
			continue
		for t: Vector2i in shown.world.footprint_tiles(item["tile"], int(item.get("size", 1))):
			if not out.has(t):
				out.append(t)
	return out


func bring_into_view(point: Vector3, part: float = 0.7) -> void:
	if not _in_free_view(point, part):
		_focus(point)


## Brings both ends of a drag into the middle part of the free view, zooming
## out only as far as it takes (the tutorial's drag hints).
func bring_span_into_view(a: Vector3, b: Vector3, part: float = 0.55) -> void:
	var cam: CameraRig = camera()
	if cam == null or cam.camera() == null or not cam.camera().is_inside_tree():
		return
	var c3d: Camera3D = cam.camera()
	if not c3d.is_position_behind(a) and not c3d.is_position_behind(b):
		var span: Vector2 = (c3d.unproject_position(a) - c3d.unproject_position(b)).abs()
		var room: Vector2 = _free_view.size * part
		var k: float = 1.0
		if span.x > room.x:
			k = minf(k, room.x / span.x)
		if span.y > room.y:
			k = minf(k, room.y / span.y)
		if k < 1.0:
			cam.set_zoom(cam.zoom_dp * k)
	if not _in_free_view(a, part) or not _in_free_view(b, part):
		_focus(a.lerp(b, 0.5))


## Zooms in until a tile edge is at least this many dp long on screen.
func zoom_at_least(dp_per_tile: float) -> void:
	var cam: CameraRig = camera()
	if cam != null and cam.zoom_dp < dp_per_tile:
		cam.set_zoom(dp_per_tile)


func offer_queue(ride_id: int) -> void:
	queue_offered.emit(ride_id)


# Underground view (DESIGN 5.9 and 22.1, UX 3.3, 4.8 and 7.6) ------------------

## True when the park allows underground building, so the view can cut.
func underground_allowed() -> bool:
	return Underground.allowed(park)


## True while the view is cut away: the player's switch, or a build point
## under the ground.
func underground_on() -> bool:
	return underground_allowed() and (underground_wanted or _below)


## The player's switch (the Views list, the U key).
func set_underground(on: bool) -> void:
	underground_wanted = on and underground_allowed()
	_apply_underground()


func toggle_underground() -> void:
	if not underground_allowed():
		notice.emit(NO_UNDERGROUND, false)
		return
	set_underground(not underground_wanted)


## Tools call this as their build point moves: below is true while the point
## is under the ground. The view turns on by itself and cuts round the point,
## and goes back to the player's switch when the point comes up (UX 4.8).
func show_below(below: bool, at: Vector3 = Vector3.INF) -> void:
	below = below and underground_allowed() and at.is_finite()
	if below == _below and (not below or at.distance_to(_below_at) < 0.25):
		return
	_below = below
	_below_at = at if below else Vector3.INF
	_apply_underground()


## True while a tool's build point holds the view on.
func build_point_below() -> bool:
	return _below


## Where the cut is centered: the build point, else the middle of the
## screen. Vector3.INF while the view is off.
func underground_center() -> Vector3:
	if not underground_on():
		return Vector3.INF
	if _below:
		return _below_at
	var cam: CameraRig = camera()
	return cam.focus if cam != null else Vector3.INF


## What a tap finds (ParkView.pick), with the ground's two layers (UX 3.3,
## DESIGN 1.x layers). With the Underground view on, what is below the ground
## inside the cut wins, since the surface there is cut away. Otherwise a tap
## finds only what is on the surface: a guest in a tunnel is not picked
## through the hill above.
func pick_at(at: Vector2) -> Dictionary:
	var hit: Dictionary = view.pick(at) if view != null else {}
	if view == null or not underground_allowed():
		return hit
	if underground_on():
		var below: Dictionary = _pick_below(at)
		if not below.is_empty():
			var out: Dictionary = hit.duplicate()
			out.merge(below, true)
			return out
	if _hidden_below(hit):
		hit = hit.duplicate()
		hit["kind"] = ""
		hit["id"] = 0
		hit["segment"] = -1
	return hit


## True for a point under the ground, not in a tunnel mouth.
func _is_below(p: Vector3) -> bool:
	var w: World = park.world
	var t: Vector2i = Vector2i(floori(p.x / World.TILE), floori(p.z / World.TILE))
	return w.in_map(t) and p.y < w.ground_at(p.x, p.z) - 0.5


## True for a point inside the Underground view's cut.
func _in_cut(p: Vector3) -> bool:
	var c: Vector3 = underground_center()
	return c.is_finite() and Vector2(p.x - c.x, p.z - c.z).length() <= CUT_TILES * World.TILE


## A picked guest, staff member or piece of track that is below the ground
## where the view does not show it.
func _hidden_below(hit: Dictionary) -> bool:
	var kind: String = str(hit.get("kind", ""))
	var id: int = int(hit.get("id", 0))
	var p: Vector3 = Vector3.INF
	match kind:
		"guest":
			var g: Guest = park.guests.by_id.get(id)
			p = g.position_at(park.clock.tick) + Vector3(0, 0.9, 0) if g != null else Vector3.INF
		"staff":
			var s: StaffMember = park.staff.by_id.get(id)
			p = s.position_at(park.clock.tick) + Vector3(0, 0.9, 0) if s != null else Vector3.INF
		"track":
			var r: Ride = park.rides.ride(id)
			var si: int = int(hit.get("segment", -1))
			if r == null or r.track == null or si < 0 or si >= r.track.segments.size():
				return false
			var seg: TrackSegment = r.track.segments[si]
			if not Underground.fully_below(park.world, seg):
				return false
			p = seg.frame_at(seg.length * 0.5).origin
		_:
			return false
	if not p.is_finite() or not _is_below(p):
		return false
	return not (underground_on() and _in_cut(p))


## The nearest thing below the ground inside the cut under a screen point:
## a guest or staff member first, then track, a stall or a tunnel path, the
## one nearest the touch. {"kind", "id", "segment", "tile", "ground"}, or
## empty when there is none.
func _pick_below(at: Vector2) -> Dictionary:
	var cam: CameraRig = camera()
	var c: Vector3 = underground_center()
	if cam == null or not c.is_finite():
		return {}
	var w: World = park.world
	var ray: Array[Vector3] = cam.ray(at)
	var origin: Vector3 = ray[0]
	var dir: Vector3 = ray[1].normalized()
	var best: Dictionary = {}
	# Figures by their distance on the screen.
	var best_px: float = BELOW_FIGURE_DP * px_per_dp()
	for id: int in park.guests.ids:
		var g: Guest = park.guests.by_id.get(id)
		if g == null or not g.is_on_path():
			continue
		var p: Vector3 = g.position_at(park.clock.tick) + Vector3(0, 0.9, 0)
		var d: float = cam.to_screen(p).distance_to(at)
		if d < best_px and _is_below(p) and _in_cut(p):
			best_px = d
			best = _below_hit("guest", id, -1, p)
	for id: int in park.staff.ids:
		var s: StaffMember = park.staff.by_id.get(id)
		if s == null:
			continue
		var p: Vector3 = s.position_at(park.clock.tick) + Vector3(0, 0.9, 0)
		var d: float = cam.to_screen(p).distance_to(at)
		if d < best_px and _is_below(p) and _in_cut(p):
			best_px = d
			best = _below_hit("staff", id, -1, p)
	if not best.is_empty():
		return best
	# Track, stalls and tunnel paths by their distance from the touch's ray.
	var best_m: float = BELOW_REACH_M
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.track == null:
			continue
		for si: int in r.track.segments.size():
			var seg: TrackSegment = r.track.segments[si]
			var steps: int = maxi(2, int(seg.length / 1.5))
			for k: int in steps + 1:
				var p: Vector3 = seg.frame_at(seg.length * float(k) / float(steps)).origin
				var d: float = _ray_distance(origin, dir, p)
				if d < best_m and _is_below(p + Vector3(0, 0.5, 0)) and _in_cut(p):
					best_m = d
					best = _below_hit("track", id, si, p)
	var cut: int = ceili(CUT_TILES)
	var ct: Vector2i = Vector2i(floori(c.x / World.TILE), floori(c.z / World.TILE))
	var rect: Rect2i = Rect2i(ct - Vector2i(cut, cut), Vector2i(cut * 2 + 1, cut * 2 + 1))
	for id: int in Underground.stalls_below(park, rect):
		var st: Stall = park.stalls.stall(id)
		var p: Vector3 = Vector3((st.tile.x + 0.5) * World.TILE, st.base_z + 1.5, (st.tile.y + 0.5) * World.TILE)
		var d: float = _ray_distance(origin, dir, p) - 0.5
		if d < best_m and _in_cut(p):
			best_m = d
			best = _below_hit("stall", id, -1, p)
	if not best.is_empty():
		return best
	for id: int in Underground.paths_below(w, rect):
		var n: PathNode = w.paths.node(id)
		var p: Vector3 = Vector3((n.tile.x + 0.5) * World.TILE, n.z + (1.0 if n.slope >= 0 else 0.0), (n.tile.y + 0.5) * World.TILE)
		var d: float = _ray_distance(origin, dir, p)
		if d < best_m and _in_cut(p):
			best_m = d
			best = _below_hit("path", id, -1, p)
	return best


func _below_hit(kind: String, id: int, segment: int, p: Vector3) -> Dictionary:
	return {"kind": kind, "id": id, "segment": segment, "ground": p,
		"tile": Vector2i(floori(p.x / World.TILE), floori(p.z / World.TILE))}


## How far a point is from a ray, in meters.
static func _ray_distance(origin: Vector3, dir: Vector3, p: Vector3) -> float:
	var t: float = maxf(0.0, (p - origin).dot(dir))
	return (origin + dir * t).distance_to(p)


func _apply_underground() -> void:
	var on: bool = underground_on()
	if view != null:
		view.set_underground_view(on, _below_at if _below else Vector3.INF)
	if on != _underground_was:
		_underground_was = on
		underground_changed.emit(on)
		info_changed.emit()


## The tools' clock in ms: the real one, or now_override in tests.
func now_ms() -> int:
	return _now()


# Inside.

func _now() -> int:
	return now_override if now_override >= 0 else Time.get_ticks_msec()


## Starts a tool made elsewhere (the scenario editor's map tool). It becomes
## the open tool and the one before it closes.
func start_tool(tool: ParkTool) -> void:
	_set_tool(tool)


func _set_tool(tool: ParkTool) -> void:
	close_tool()
	if park == null:
		return
	# The player joins the ride by hand: the promised join is not made for them.
	if (tool is GateTool or tool is PathTool or tool is MoveTool) and tool.get("ride_id") != null and joining(int(tool.get("ride_id"))):
		drop_join()
	_tool = tool
	tool.host = self
	tool.changed.connect(_on_tool_changed)
	tool.begin()
	tool_changed.emit(tool.tool_name())
	info_changed.emit()


func _on_tool_changed() -> void:
	info_changed.emit()


## Right after placing: when the one tap can place the gates and lay the
## queue and the exit path, offer it at once ("Connect for me"). Placing the
## gates by hand stays one tap away beside it. The tutorial park teaches the
## gates by hand, and a ride the plan cannot join gets the gate tool as before.
func _on_ride_placed(ride_id: int) -> void:
	if ride_id == 0:
		return
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	var asks: bool = ride != null and not Tutorial.is_tutorial(park) and not RideLink.problem(park, ride).is_empty()
	var plan: Dictionary = plan_connect(ride_id) if asks else {}
	if asks and bool(plan.get("ok", false)):
		close_tool()
		offer_queue(ride_id)
		return
	if asks and bool(plan.get("looking", false)):
		# Nothing opens until the plan says which comes: the card when it
		# finds a way, else the gate tool. A look longer than LOOK_QUIET_MS
		# gets the card at once, which says it looks and changes in place.
		close_tool()
		_placed_looking = ride_id
		_placed_since = -1
		return
	start_gates(ride_id)


## The ride just placed whose plan was still looking (_on_ride_placed), and
## when the wait began (-1: from the next frame).
var _placed_looking: int = 0
var _placed_since: int = -1


## The plan of the ride just placed came: on as _on_ride_placed decides, unless
## the player has opened a tool since.
func _placed_plan_ready(ride_id: int) -> void:
	if ride_id != _placed_looking:
		return
	_placed_looking = 0
	if _tool == null and park != null and park.rides.ride(ride_id) != null:
		_on_ride_placed(ride_id)


## A frame of the wait after placing: past LOOK_QUIET_MS the card comes,
## looking; a tool the player opened meanwhile ends the wait.
func _placed_wait(now: int) -> void:
	if _placed_looking == 0:
		return
	if _tool != null or park == null or park.rides.ride(_placed_looking) == null:
		_placed_looking = 0
		return
	if _placed_since < 0:
		_placed_since = now
	elif now - _placed_since >= LOOK_QUIET_MS:
		var id: int = _placed_looking
		_placed_looking = 0
		# The quiet time is over already: the card shows at once.
		offer_now = id
		offer_queue(id)
		offer_now = 0


## While queue_offered is emitted by _placed_wait: the ride whose card shows
## at once, looking, since the quiet time is used up. 0 otherwise.
var offer_now: int = 0


## Deferred: the path tool is still in the middle of its build.
func _on_ride_connected(ride_id: int) -> void:
	if path != null and path.ride_id == ride_id:
		close_tool.call_deferred()
	ride_connected.emit.call_deferred(ride_id)


## The gates were placed while the gate tool was open, not by it (the
## Connect card's Connect for me): joined, the step just ends; else as after
## a placed exit.
func _on_gates_all_placed(ride_id: int) -> void:
	if gates == null or _tool != gates:
		return
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride != null and not RideLink.problem(park, ride).is_empty():
		_on_gates_finished(ride_id)
		return
	close_tool()


func _on_gates_finished(ride_id: int) -> void:
	notice.emit("Entrance and exit placed.", true)
	close_tool()
	offer_queue(ride_id)


## net is what the change cost in all, less what it paid back: its undo
## brings that much back, or costs it when it is below zero.
func _push_undo(label: String, ride_id: int, inverse: Array[Dictionary], net: int = 0) -> void:
	_pushes += 1
	_undo.append({"label": label, "ride": ride_id, "inverse": inverse, "net": net})
	while _undo.size() > UNDO_LIMIT:
		_undo.pop_front()
	undo_changed.emit()


func _undo_allowed_here(entry: Dictionary) -> bool:
	if track == null or track.ride_id == 0:
		return true
	return int(entry["ride"]) == track.ride_id


func _route(g: Gesture) -> void:
	match g.kind:
		Gesture.Kind.TAP:
			if _tool != null:
				_tool.tap(g.pos)
			else:
				_select(g.pos)
		Gesture.Kind.LONG_PRESS:
			if _tool != null:
				_tool.long_press(g.pos)
			else:
				_select(g.pos)
		Gesture.Kind.DRAG_START:
			_fling_ms = 0.0
			if _tool != null and (_tool.paints() or _tool.wants_drag(g.start_pos)):
				_drag_owner = DragOwner.TOOL
				# A stroke begun by the edge does not push the view until the
				# finger has been out of the edge once.
				_push_armed = _edge_strength(g.start_pos, _free_view, EDGE_PUSH_DP * gestures.px_per_dp) == Vector2.ZERO
				_tool.drag_start(g.start_pos)
			else:
				_drag_owner = DragOwner.CAMERA
		Gesture.Kind.DRAG_MOVE:
			if _drag_owner == DragOwner.TOOL and _tool != null:
				_tool.drag_move(g.pos)
			elif _drag_owner == DragOwner.CAMERA:
				_pan(g.delta)
		Gesture.Kind.DRAG_END:
			if _drag_owner == DragOwner.TOOL and _tool != null:
				_tool.drag_end(g.pos)
			elif _drag_owner == DragOwner.CAMERA and not reduce_motion:
				if g.velocity.length() >= FLING_MIN_DP_S * gestures.px_per_dp:
					_fling_velocity = g.velocity
					_fling_ms = FLING_MS
			_drag_owner = DragOwner.NONE
		Gesture.Kind.DRAG_CANCEL:
			if _drag_owner == DragOwner.TOOL and _tool != null:
				_tool.drag_cancel()
			_drag_owner = DragOwner.NONE
		Gesture.Kind.PAN:
			_pan(g.delta)
		Gesture.Kind.ZOOM:
			var cam: CameraRig = camera()
			if cam != null:
				cam.zoom_by(g.factor, free_view_center() if follow and _has_target else g.pos)
				looked.emit("zoom")
		Gesture.Kind.TWIST:
			_rotate_view(g.steps)
		Gesture.Kind.SECONDARY_CLICK:
			cancel()
		Gesture.Kind.KEY:
			_key(g.key)


func _select(at: Vector2) -> void:
	var hit: Dictionary = pick_at(at)
	var kind: String = str(hit.get("kind", ""))
	var id: int = int(hit.get("id", 0))
	# The piece of coaster track a tap found, for its effects card (UX 4.22).
	last_pick_segment = int(hit.get("segment", -1)) if kind == "track" else -1
	if kind == "track":
		kind = "ride"
	# A guest aboard a ride, or inside a walk-through, is part of the ride:
	# the tap opens the ride's page (a full maze is mostly guests). In a queue
	# or on a path a guest is picked.
	if kind == "guest" and park != null and park.guests != null:
		var g: Guest = park.guests.by_id.get(id)
		if g != null and g.state == Guest.State.RIDING and park.rides.ride(g.goal_id) != null:
			kind = "ride"
			id = g.goal_id
	if not PICK_KINDS.has(kind) or id == 0:
		kind = ""
		id = 0
	if hit.get("ground") is Vector3 and kind != "":
		_last_pick_point = hit["ground"]
		_has_pick = true
	picked.emit(kind, id)


func _pan(delta: Vector2) -> void:
	var cam: CameraRig = camera()
	if cam == null or delta == Vector2.ZERO:
		return
	cam.pan_pixels(delta)
	looked.emit("pan")
	if follow:
		follow = false
		info_changed.emit()


func _rotate_view(steps: int) -> void:
	var cam: CameraRig = camera()
	if cam == null or steps == 0:
		return
	cam.rotate_quarter(steps)
	looked.emit("rotate")
	if follow and _has_target:
		_focus(_follow_target)


## Moves the camera so a point sits at the middle of the free view, which is
## not the middle of the screen when controls cover one side.
func _focus(point: Vector3) -> void:
	var cam: CameraRig = camera()
	if cam == null:
		return
	var offset: Vector3 = cam.ground_point(_screen.get_center(), point.y) - cam.ground_point(free_view_center(), point.y)
	cam.focus_on(point + offset, reduce_motion)


## True when a point projects inside the middle part of the free view.
func _in_free_view(point: Vector3, part: float) -> bool:
	var cam: CameraRig = camera()
	if cam == null or cam.camera() == null or not cam.camera().is_inside_tree():
		return true
	var c3d: Camera3D = cam.camera()
	if c3d.is_position_behind(point):
		return false
	var at: Vector2 = c3d.unproject_position(point)
	var box: Rect2 = _free_view.grow_individual(
		-_free_view.size.x * (1.0 - part) * 0.5, -_free_view.size.y * (1.0 - part) * 0.5,
		-_free_view.size.x * (1.0 - part) * 0.5, -_free_view.size.y * (1.0 - part) * 0.5)
	return box.has_point(at)


func _key(event: InputEventKey) -> void:
	var code: int = KeyMap.code(event)
	if not event.pressed:
		_held_keys.erase(code)
		if code == _repeat_code:
			_stop_repeat()
		return
	var action: String = KeyMap.action(event, track != null)
	if action.is_empty():
		return
	_held_keys[code] = action
	match action:
		"undo":
			undo()
		"pan_up", "pan_down", "pan_left", "pan_right":
			pass
		"zoom_in", "zoom_out":
			var cam: CameraRig = camera()
			if cam != null:
				cam.zoom_by(KEY_ZOOM if action == "zoom_in" else 1.0 / KEY_ZOOM, free_view_center())
				looked.emit("zoom")
		"rotate_left", "rotate_right":
			if _tool is PlaceTool and _tool.info().get("can_rotate", false):
				for i: int in (1 if action == "rotate_right" else 3):
					_tool.rotate()
			else:
				_rotate_view(1 if action == "rotate_right" else -1)
		"home", "follow":
			recenter()
		"underground":
			toggle_underground()
		_:
			if track != null and _track_key(action):
				if action == "build" or action == "demolish_last":
					_repeat_code = code
					_repeat_action = action
					_repeat_next_ms = _now() + REPEAT_FIRST_MS
				return
			action_key.emit(action)


## Builder keys (UX 4.23). Returns false for keys the panel handles.
func _track_key(action: String) -> bool:
	match action:
		"build":
			track.build()
		"demolish_last":
			track.demolish_last()
		"turn_left":
			track.select("turn", -1)
		"straight":
			track.select("turn", 0)
		"turn_right":
			track.select("turn", 1)
		"slope_up":
			track.step_slope(1)
		"slope_down":
			track.step_slope(-1)
		"lean_left":
			track.select("bank", -1)
		"level":
			track.select("bank", 0)
		"lean_right":
			track.select("bank", 1)
		"lift":
			track.select("modifier", "lift")
		"switch_end":
			track.switch_end()
		"close_circuit":
			# The button is Cancel while a finish is looked for or shown: the key
			# is the same tap, with the same 400 ms guard.
			if track.context_action() == "cancel_route":
				track.run_context()
			else:
				track.close_circuit()
		"test":
			if track.context_action() == "stop_test":
				track.stop_test()
			else:
				track.start_test()
		_:
			return false
	return true


func _stop_repeat() -> void:
	_repeat_code = 0
	_repeat_action = ""


func _repeat_step(now: int) -> void:
	if _repeat_action.is_empty() or track == null or now < _repeat_next_ms:
		return
	_repeat_next_ms = now + REPEAT_NEXT_MS
	if _repeat_action == "build":
		if track.can_repeat():
			track.build()
		else:
			_stop_repeat()
	elif _repeat_action == "demolish_last":
		track.demolish_last()


func _key_pan(dt: float) -> void:
	if dt <= 0.0 or _held_keys.is_empty():
		return
	var dir: Vector2 = Vector2.ZERO
	for code: int in _held_keys:
		match _held_keys[code]:
			"pan_up":
				dir.y += 1.0
			"pan_down":
				dir.y -= 1.0
			"pan_left":
				dir.x += 1.0
			"pan_right":
				dir.x -= 1.0
	if dir == Vector2.ZERO:
		return
	var speed: float = KEY_PAN_DP_S * gestures.px_per_dp
	if Input.is_key_pressed(KEY_SHIFT):
		speed *= KEY_PAN_FAST
	_pan(dir.normalized() * speed * dt)


func _fling_step(dt: float) -> void:
	if _fling_ms <= 0.0 or dt <= 0.0:
		return
	var left: float = _fling_ms / FLING_MS
	_fling_ms = maxf(_fling_ms - dt * 1000.0, 0.0)
	var cam: CameraRig = camera()
	if cam != null:
		cam.pan_pixels(_fling_velocity * left * dt)


## During a paint or move drag, a finger near the free view's edge pans the
## view toward that edge (UX 2.2), and the tool hears the new ground under it.
func _edge_push(dt: float) -> void:
	if dt <= 0.0 or _drag_owner != DragOwner.TOOL or _tool == null or not gestures.is_dragging():
		return
	var at: Vector2 = gestures.drag_position()
	var push: Vector2 = _edge_strength(at, _free_view, EDGE_PUSH_DP * gestures.px_per_dp)
	if push == Vector2.ZERO:
		_push_armed = true
		return
	if not _push_armed:
		return
	var cam: CameraRig = camera()
	if cam == null:
		return
	cam.pan_pixels(push * EDGE_PUSH_DP_S * gestures.px_per_dp * dt)
	_tool.drag_move(at)


func _edge_scroll(dt: float) -> void:
	if not edge_scroll or dt <= 0.0 or _mouse_pos.x < 0.0 or gestures.is_busy():
		return
	var push: Vector2 = _edge_strength(_mouse_pos, _screen, EDGE_SCROLL_PX)
	if push != Vector2.ZERO:
		_pan(push.sign() * KEY_PAN_DP_S * gestures.px_per_dp * dt)


## How strongly a point near a rectangle's edge pushes the view, -1 to 1 per
## axis. Positive x moves the view's content right, which shows more on the left.
static func _edge_strength(at: Vector2, rect: Rect2, margin: float) -> Vector2:
	if margin <= 0.0 or not rect.grow(margin).has_point(at):
		return Vector2.ZERO
	var out: Vector2 = Vector2.ZERO
	var left: float = at.x - rect.position.x
	var right: float = rect.end.x - at.x
	var top: float = at.y - rect.position.y
	var bottom: float = rect.end.y - at.y
	if left < margin:
		out.x += clampf(1.0 - left / margin, 0.0, 1.0)
	elif right < margin:
		out.x -= clampf(1.0 - right / margin, 0.0, 1.0)
	if top < margin:
		out.y += clampf(1.0 - top / margin, 0.0, 1.0)
	elif bottom < margin:
		out.y -= clampf(1.0 - bottom / margin, 0.0, 1.0)
	return out


func _on_resized() -> void:
	# A touch at the moment the window changes size is cancelled (UX 2.3).
	for g: Gesture in gestures.cancel():
		_route(g)
	_stop_repeat()
	if not is_inside_tree():
		return
	var vp: Viewport = get_viewport()
	_screen = vp.get_visible_rect()
	if not _free_view_set:
		_free_view = _screen
	var dpi: float = float(DisplayServer.screen_get_dpi())
	var per_inch: float = 160.0 if OS.has_feature("mobile") else 96.0
	var device_px_per_dp: float = dpi / per_inch if dpi > 0.0 else 1.0
	var stretch: float = vp.get_final_transform().get_scale().x
	set_px_per_dp(device_px_per_dp / stretch if stretch > 0.0 else device_px_per_dp)
	if follow and _has_target:
		_focus(_follow_target)
