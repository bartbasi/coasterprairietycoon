# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiConnectCard
extends UiConfirm
## The card that offers to join a ride to the paths with one tap, from the game's own
## plan of the whole ride (ToolHost.plan_connect). The words and the buttons come from
## the plan: the price, the tiles of ground it levels, why no way was found and the one
## help that is there ("Move" or "Buy land"). While the plan is still looking for a way
## over the ground the card is up with its words and a grey button, and it changes in
## place when the plan comes.

const LOOKING_WORDS: String = "Looking for a way to the paths."
const DEFAULT_WORDS: String = "Guests need a queue to the entrance and a path from the exit."

var screen: UiParkScreen
var ride_id: int = 0
## What the card shows now (see read).
var state: Dictionary = {}
var _signature: String = ""
## The card opened on a plan still looking stays unseen this long
## (ToolHost.LOOK_QUIET_MS), so a short look never shows words that change at
## once: it comes up with the plan, or past that time saying it looks.
## quiet is true while it is unseen; quiet_since the time it began (-1: from
## the next frame).
var quiet: bool = false
var quiet_since: int = -1
## A look that goes on past LIVING_MS (far rides on a big map: seconds) shows a small
## bar under the words with a block that slides to and fro, so the card is seen to be at
## work. No percent: the planner does not know how far it is.
const LIVING_MS: int = 1000
## One trip of the block, there and back.
const SWING_MS: int = 1400
var living_bar: Control = null
var bar_block: ColorRect = null
var _look_since: int = 0


func _init(owner_screen: UiParkScreen = null, ride: int = 0, plan: Dictionary = {}) -> void:
	screen = owner_screen
	ride_id = ride
	var park: Park = screen.park if screen != null else null
	var made: Dictionary = plan if not plan.is_empty() else (screen.tools.plan_connect(ride_id) if screen != null else {})
	state = _state_of(park, made, park.rides.ride(ride_id) if park != null else null)
	state["made"] = made
	super(("Connect %s" % park.rides.ride(ride_id).name) if park != null and park.rides.ride(ride_id) != null else "Connect",
		str(state["words"]), str(state["accept"]), str(state["cancel"]))
	_signature = _sign(made)
	_grey_when_looking()
	# Unseen (hidden, so it takes no touch) for a short look, unless the host's own
	# quiet time is used up already (ToolHost.offer_now).
	var at_once: bool = screen != null and screen.tools != null and screen.tools.offer_now == ride_id
	if bool(state["looking"]) and not at_once:
		quiet = true
		visible = false
	accepted.connect(_on_accepted)
	cancel_button.pressed.connect(_on_cancel)
	closed.connect(_on_closed)
	if screen != null and screen.tools != null:
		screen.tools.connect_plan_ready.connect(_on_plan_ready)
	_look_since = Time.get_ticks_msec()
	_cash_seen = park.finance.cash if park != null and park.finance != null else 0


## read(), and while the join the tapped button promised waits for its plan
## (ToolHost.joining): "Connecting..." with no button to press, as it comes by itself.
func _state_of(park: Park, made: Dictionary, ride: Ride) -> Dictionary:
	var out: Dictionary = read(park, made, ride)
	out["joining"] = false
	if bool(out["looking"]) and ride != null and screen != null and screen.tools != null and screen.tools.joining(ride_id):
		out["joining"] = true
		# The join goes on when the card is put away, so the button does not say "Not now".
		out["cancel"] = "Hide"
		out["words"] = ToolHost.CONNECTING % ride.name
	return out


## What the card says and offers for this plan. Pure.
## words: the question. accept, cancel: the two buttons. easy: one tap builds the plan.
## opens: the same tap opens the ride. looking: the plan is not whole yet. help: "move",
## "land" or "" (the one help for ground that cannot be crossed). tile: where the help is.
static func read(park: Park, made: Dictionary, ride: Ride) -> Dictionary:
	var out: Dictionary = {"words": "", "accept": "Connect for me", "cancel": "Not now", "easy": false, "opens": false,
		"looking": false, "help": "", "tile": Vector2i(-1, -1), "gates_missing": false}
	if made.is_empty() or ride == null:
		return out
	if bool(made.get("looking", false)):
		out["looking"] = true
		out["words"] = str(made.get("text", LOOKING_WORDS)) if not str(made.get("text", "")).is_empty() else LOOKING_WORDS
		return out
	var commands: Array = made.get("commands", [])
	var cost: int = int(made.get("cost", 0))
	var missing: Array = made.get("missing", [])
	# A way, but not the money for it: the planner's words as they are ("Costs $874.
	# You have $500, $374 short."), and a grey button that says the same.
	if not commands.is_empty() and not park.finance.can_pay(cost):
		var said: String = str(made.get("text", ""))
		out["words"] = said if said.begins_with("Costs ") else "Costs %s. You have %s, %s short." % [
			UiKit.money(cost), UiKit.money(park.finance.cash), UiKit.money(cost - park.finance.cash)]
		out["short"] = true
		return out
	var easy: bool = not commands.is_empty() and park.finance.can_pay(cost)
	out["easy"] = easy
	out["gates_missing"] = ride.entrance.x < 0 or ride.exit.x < 0
	var note: String = str(made.get("note", ""))
	var levels: int = int(made.get("levels", 0))
	var text: String = str(made.get("text", ""))
	var ground: String = str(made.get("ground_why", ""))
	if easy:
		var words: String = note
		if levels > 0:
			words = "Levels %s. %s" % [ToolText.count(levels, "tile", "tiles"), note if not note.is_empty() else "Adds a queue and a path."]
		elif words.is_empty():
			words = DEFAULT_WORDS
		if park.finance.enabled and cost > 0:
			words = "%s It costs %s." % [words, UiKit.money(cost)]
		if not missing.is_empty():
			words = "%s %s The other stations are joined anyway." % [words, text]
		var opens: bool = missing.is_empty() and ride.state == Ride.State.CLOSED and not (ride.is_tracked() and (ride.needs_test or ride.excitement < 0))
		if opens:
			words = "%s Then it opens." % words
		out["opens"] = opens
		out["words"] = words
		out["accept"] = "Connect and open" if opens else ("Connect for me" if missing.is_empty() else "Connect what I can")
		out["cancel"] = "Draw it myself"
		return out
	# No way was found.
	var base: String = note if not note.is_empty() else DEFAULT_WORDS
	if not ground.is_empty() and not text.is_empty():
		# The ground words say what is in the way: they are not turned into the old Land advice.
		out["words"] = text
		var help: String = str(made.get("ground_help", ""))
		var tile: Vector2i = made.get("ground_tile", Vector2i(-1, -1))
		if help == "land" and park.world.in_map(tile) and park.world.is_for_sale(tile):
			out["help"] = "land"
			out["tile"] = tile
			out["accept"] = "Buy land"
		elif help == "move":
			out["help"] = "move"
			out["accept"] = "Move"
		else:
			out["accept"] = "Draw it"
		return out
	# The planner's own sentence says what is in the way and what to do: as it is, and
	# Move where moving the ride is the way ("Water lies beside ... Move it so ...").
	if text.contains(" Move it so "):
		out["words"] = text
		out["help"] = "move"
		out["accept"] = "Move"
		return out
	if text.begins_with("Only one tile beside "):
		out["words"] = text
		out["accept"] = "Draw it"
		return out
	out["words"] = ("%s %s" % [base, UiReadyRide.plain_why(text) if not text.is_empty() else ""]).strip_edges()
	out["accept"] = "Draw it"
	return out


func _sign(made: Dictionary) -> String:
	var joining: bool = screen != null and screen.tools != null and screen.tools.joining(ride_id)
	return "%s|%s|%s|%s|%s|%s|%s" % [str(joining), str(made.get("looking", false)), str(made.get("cost", 0)), str(made.get("levels", 0)),
		str(made.get("text", "")), str(made.get("ground_help", "")), JSON.stringify(made.get("commands", [])).hash()]


func _grey_when_looking() -> void:
	var looking: bool = bool(state["looking"])
	var short: bool = bool(state.get("short", false))
	accept_button.disabled = looking or short
	accept_button.reason = "Still looking for a way. It takes a moment." if looking else (str(state["words"]) if short else "")
	accept_button.badge = &"no" if looking or short else &""
	accept_button.visible = not bool(state.get("joining", false))


func _process(_delta: float) -> void:
	if bool(state.get("short", false)):
		short_watch(Time.get_ticks_msec())
	var looking: bool = bool(state["looking"])
	if not quiet and not looking:
		if living_bar != null and is_instance_valid(living_bar):
			living_bar.visible = false
		return
	if screen != null and screen.park != null and screen.park.rides.ride(ride_id) == null:
		# The ride went (an Undo) while the card was unseen or looked: it goes too.
		quiet = false
		super.close()
		return
	var now: int = Time.get_ticks_msec()
	if quiet:
		if quiet_since < 0:
			quiet_since = now
		elif now - quiet_since >= ToolHost.LOOK_QUIET_MS:
			_show_now()
		return
	living(now)


## How often a card with too little money looks at the cash again (ms).
const CASH_MS: int = 250
var _cash_seen: int = 0
var _cash_at: int = -CASH_MS


## A card short of money wakes when the cash changes: the plan is asked again (the
## kept one, so no new search while the park is as it was), with the new numbers,
## and the button turns blue once there is enough. Checked at most every CASH_MS.
func short_watch(now: int) -> void:
	if screen == null or screen.park == null or screen.park.finance == null or screen.tools == null:
		return
	if now - _cash_at < CASH_MS:
		return
	_cash_at = now
	var cash: int = screen.park.finance.cash
	if cash == _cash_seen:
		return
	_cash_seen = cash
	if screen.park.rides.ride(ride_id) != null:
		# The words name the cash, so they are laid out again even when the plan is the same.
		_signature = ""
		apply_plan(screen.tools.plan_connect(ride_id))


## The sliding bar of a long look, from LIVING_MS on, on a line of its own under the
## words, so they never wrap anew.
func living(now: int) -> void:
	# A join under way shows its bar at once: it is the only thing on the card that moves.
	if now - _look_since < LIVING_MS and not bool(state.get("joining", false)):
		return
	if living_bar == null or not is_instance_valid(living_bar):
		# Made again when the card is laid out anew (UiConfirm.relayout frees the body).
		living_bar = ColorRect.new()
		(living_bar as ColorRect).color = UiPal.EDGE
		living_bar.custom_minimum_size = Vector2(UiScale.dp(160.0), UiScale.dp(8.0))
		living_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		living_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_block = ColorRect.new()
		bar_block.color = UiPal.BLUE
		bar_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		living_bar.add_child(bar_block)
		body.add_child(living_bar)
		body.move_child(living_bar, message_label.get_index() + 1)
	living_bar.visible = true
	var track: Vector2 = living_bar.custom_minimum_size
	var block_w: float = track.x * 0.3
	var phase: float = float((now - _look_since - LIVING_MS) % SWING_MS) / float(SWING_MS)
	var t: float = phase * 2.0 if phase < 0.5 else 2.0 - phase * 2.0
	bar_block.size = Vector2(block_w, track.y)
	bar_block.position = Vector2(t * (track.x - block_w), 0.0)


## "Not now" (or any close) while the plan still looks: the look is dropped, nobody waits.
func _on_closed() -> void:
	if screen == null or screen.tools == null:
		return
	if bool(state.get("joining", false)) and screen.tools.joining(ride_id):
		# Put away, not refused: the promised join goes on and says when it is done.
		screen.tools.join_card_away(ride_id)
		return
	if bool(state["looking"]):
		screen.tools.drop_look(ride_id)


func _show_now() -> void:
	quiet = false
	visible = true


## A card nobody has seen is not closed (Back, say): it shows instead.
func close() -> void:
	if quiet:
		_show_now()
		return
	super.close()


## The tool host takes the look a step a frame and says when it ends: the card asks once
## more and changes in place.
func _on_plan_ready(id: int) -> void:
	if id != ride_id or screen == null:
		return
	var ride: Ride = screen.park.rides.ride(ride_id)
	if bool(state.get("joining", false)) and ride != null and RideLink.problem(screen.park, ride).is_empty():
		# The promised join is done (ToolHost._finish_join, whose notice says so): the card goes.
		state["looking"] = false
		state["joining"] = false
		quiet = false
		super.close()
		return
	apply_plan(screen.tools.plan_connect(ride_id))


## Shows a new plan in place: the same card, the same buttons, new words.
func apply_plan(made: Dictionary) -> void:
	var now: String = _sign(made)
	if now == _signature:
		return
	_signature = now
	var ride: Ride = screen.park.rides.ride(ride_id)
	state = _state_of(screen.park, made, ride)
	state["made"] = made
	set_words(str(state["words"]), str(state["accept"]), str(state["cancel"]))
	_grey_when_looking()
	if not bool(state["looking"]):
		_show_now()


func _on_cancel() -> void:
	if screen == null or bool(state.get("looking", false)):
		return
	if bool(state["easy"]):
		# "Draw it myself".
		_draw()


func _draw() -> void:
	if bool(state["gates_missing"]):
		screen._draw_myself[ride_id] = true
		screen.tools.start_gates(ride_id)
	else:
		screen.tools.start_queue(ride_id)


func _on_accepted() -> void:
	if screen == null or bool(state.get("looking", false)):
		return
	var park: Park = screen.park
	var r: Ride = park.rides.ride(ride_id)
	if r == null:
		return
	if not bool(state["easy"]):
		match str(state["help"]):
			"move":
				screen._on_panel_request("move", ride_id)
			"land":
				_buy_land(state["tile"])
			_:
				_draw()
		return
	var made: Dictionary = state.get("made", {})
	if made.is_empty():
		made = screen.tools.plan_connect(ride_id)
	# Connect and open is one undo step: its Undo closes the ride and takes the paths back.
	var why: String = screen.tools.connect_and_open(ride_id, made) if bool(state["opens"]) else screen.tools.connect_ride(ride_id, made)
	if why == ToolHost.LOOK_AGAIN:
		# The plan is looked for anew: the card comes back, waiting for it.
		screen._on_queue_offered.call_deferred(ride_id)
		return
	if why.begins_with("The park changed since"):
		# The price moved: the card comes back with the new one.
		screen._on_queue_offered.call_deferred(ride_id)
		return
	if not why.is_empty():
		screen.toast(why)
	elif bool(state["opens"]) and r.state == Ride.State.OPEN:
		screen.toast("%s is connected and open." % r.name)
		screen.next_watch.poke()
	else:
		screen._on_ride_connected.call_deferred(ride_id)


## The Land tool in Buy mode with the tile in the way marked.
func _buy_land(tile: Vector2i) -> void:
	screen.tools.start_land()
	var lander: LandTool = screen.tools.lander
	if lander == null:
		return
	lander.set_mode(LandTool.Mode.BUY)
	lander.marked.append(tile)
	lander.refresh()
