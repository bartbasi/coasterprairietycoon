# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Tutorial
extends RefCounted
## The steps of First Gates (UX 14, SCENARIOS 2) and which one the player is
## on. Plain data and pure checks: it reads the park and never changes it.
##
## Each step has parts. A part is done when its check holds on the park, or,
## for the few things only the screen knows (the view moved, a guest panel
## opened), when the screen noted it with note(). A step is done when all its
## parts are. The step shown is the first one not done, so a step the player
## already did some other way is passed over, and undoing a thing sends the
## card back to the step that built it.
##
## Some steps stay done once done ("latch"), because their check is a moment
## and not a thing: opening a ride, the first rider, a panel opened. A latch is
## dropped when a step it needs goes back to not done, so a carousel built
## again has to be opened again.
##
## The UI reads step(), parts() and the step's "targets" and "marks", and
## calls update() a few times a second. Progress is saved with TutorialRecord.

const SCENARIO_ID: String = "s00_first_gates"

## The marked spots on the map, in tiles.
const RIDE_SPOT: Rect2i = Rect2i(8, 22, 3, 3)
const STALL_TILES: Array[Vector2i] = [Vector2i(15, 24), Vector2i(15, 25)]
## Path items go on the edges of these path tiles, facing east (direction 1).
const ITEM_TILES: Array[Vector2i] = [Vector2i(14, 22), Vector2i(14, 23)]
const PATH_SPOT: Rect2i = Rect2i(15, 20, 5, 1)
## A path that reaches this far east counts as the path to the coaster site.
const PATH_REACH_X: int = 19
## The station faces north with 15 tiles of the park's land in front of it, so
## a lift held up to 3 pieces long and a medium turn at its top still stay on
## the land (the fence is at y 2), and the closing turn behind the station
## still has room before the fence and the pond. Rows 16 to 19 all close with
## 0 to 3 extra lift pieces; 18 is in the middle.
const STATION_SPOT: Rect2i = Rect2i(22, 18, 1, 6)
const STATION_DIR: int = 0
## The dotted route of the suggested coaster, tile by tile corners.
const ROUTE: Array[Vector2i] = [Vector2i(22, 17), Vector2i(22, 9), Vector2i(24, 7), Vector2i(26, 7), Vector2i(27, 9), Vector2i(27, 19)]
## How high the lift should get, in meters above the station.
const LIFT_MIN_M: int = 6
## The drop is done when the open end is this close to the station's height.
const GROUND_M: int = 2

## Each step: "id", "title", "text" (touch words), "mouse" (mouse words, when
## they differ), "stuck" (a more direct line after a while), "latch",
## "needs" (step ids), "marks" (a key for marks()), and "parts": each part has
## "text", "check" and "targets" (where the screen points, first match wins).
## "stuck_mouse" is the stuck line in mouse words, for every line that says Tap
## or finger. Two more keys are optional. "gone" (and "gone_mouse") is the card's text when
## what the step speaks of is closed (the builder, a card, a panel) and the
## finger points at the ride on the map instead: it says how to get back. It
## shows only while the finger is on one of GONE_WORDS, see gone_text().
## "choice" is a second way through the step, a button on the card:
## {"label", "action", "targets"}. The targets are tried first once it was
## pressed. The screen knows the actions.
##
## Target words, for the UI: "hud:<button>", "speed:<n>", "chip:<group>",
## "card:<def id>", "bar:confirm", "confirm:accept", "ride:<button>" (the
## open ride panel), "track:<control>", "manage:<tab>", "hire:<kind>",
## "scenery_item:<def id>", "mark" (the step's marks), "flat_ride",
## "coaster", "guest", "drag:queue", "look", "design:place" (the ready made
## coaster in hand), "ready:place" (a card of the Ready to ride strip).
const STEPS: Array[Dictionary] = [
	{
		"id": "look", "title": "Look around", "latch": true, "needs": [], "marks": "",
		"text": "Drag one finger to move the view. Pinch to zoom in and out.",
		"mouse": "Drag with the left mouse button to move the view. Turn the wheel to zoom.",
		"stuck": "Put one finger on the grass and slide it. Then pinch two fingers apart.",
		"stuck_mouse": "Put the mouse on the grass, hold the left button and drag. Then turn the wheel to zoom.",
		"parts": [
			{"text": "Move the view", "check": "note:pan", "targets": ["look"]},
			{"text": "Zoom", "check": "note:zoom", "targets": ["look"]},
		],
	},
	{
		"id": "ride", "title": "Build a carousel", "latch": false, "needs": [], "marks": "ride",
		"text": "Tap Build, pick Gentle, then Place on the carousel. Put it on the marked spot and tap Place.",
		"mouse": "Click Build, pick Gentle, then Place on the carousel. Put it on the marked spot and click Place.",
		"stuck": "Start with the Build button at the bottom of the screen.",
		"gone": "Tap your carousel. Its page has Place entrance and Place exit.",
		"gone_mouse": "Click your carousel. Its page has Place entrance and Place exit.",
		"parts": [
			{"text": "Place the carousel", "check": "ride_placed", "targets": ["card:carousel", "chip:Gentle", "bar:confirm", "hud:build"]},
			{"text": "Place its entrance", "check": "ride_entrance", "targets": ["bar:confirm", "ride:entrance", "flat_ride"]},
			{"text": "Place its exit", "check": "ride_exit", "targets": ["bar:confirm", "ride:exit", "flat_ride"]},
		],
	},
	{
		"id": "connect", "title": "Connect it to the path", "latch": false, "needs": ["ride"], "marks": "",
		"text": "Guests need a queue to get in and a path out. Tap Connect for me, or drag from the entrance to the path.",
		"mouse": "Guests need a queue to get in and a path out. Click Connect for me, or drag from the entrance to the path.",
		"stuck": "Tap Connect for me. Or tap the carousel and use Connect for me in its panel.",
		"stuck_mouse": "Click Connect for me. Or click the carousel and use Connect for me in its panel.",
		"gone": "Tap your carousel, then tap Connect.",
		"gone_mouse": "Click your carousel, then click Connect.",
		"parts": [
			{"text": "Queue and exit path", "check": "ride_connected", "targets": ["confirm:accept", "ride:connect", "drag:queue", "bar:confirm", "flat_ride"]},
		],
	},
	{
		"id": "open", "title": "Open the carousel", "latch": true, "needs": ["ride", "connect"], "marks": "",
		"text": "Rides start closed. Open it so guests can ride.",
		"stuck": "Tap Open it. Or tap the carousel, then Open in its panel.",
		"stuck_mouse": "Click Open it. Or click the carousel, then Open in its panel.",
		"gone": "Tap your carousel, then tap Open.",
		"gone_mouse": "Click your carousel, then click Open.",
		"parts": [
			{"text": "Open the carousel", "check": "ride_open", "targets": ["confirm:accept", "ride:open", "flat_ride"]},
		],
	},
	{
		"id": "rider", "title": "Here come the guests", "latch": true, "needs": ["ride"], "marks": "",
		"text": "Guests walk in through the gate. Watch the first one get on. Tap 2x to hurry them up.",
		"mouse": "Guests walk in through the gate. Watch the first one get on. Click 2x to hurry them up.",
		"stuck": "Make sure time is running. The play and 2x buttons are at the top.",
		"parts": [
			{"text": "First guest rides", "check": "ride_rider", "targets": ["speed:2", "speed:1"]},
		],
	},
	{
		"id": "thoughts", "title": "Meet a guest", "latch": true, "needs": [], "marks": "",
		"text": "Tap a guest to see what they are doing and how they feel. As they walk around, their thoughts tell you what to build next.",
		"mouse": "Click a guest to see what they are doing and how they feel. As they walk around, their thoughts tell you what to build next.",
		"stuck": "Zoom in on the path and tap one of the people walking.",
		"stuck_mouse": "Zoom in on the path and click one of the people walking.",
		"parts": [
			{"text": "Open a guest", "check": "note:guest_panel", "targets": ["guest"]},
		],
	},
	{
		"id": "stalls", "title": "Food and drink", "latch": false, "needs": [], "marks": "stalls",
		"text": "Hungry guests spend money. Place a burger stall and a drink stall beside the path. They start at a price guests accept.",
		"stuck": "Tap Build, then Food and drink.",
		"stuck_mouse": "Click Build, then Food and drink.",
		"parts": [
			{"text": "Burger stall", "check": "food", "targets": ["card:burger_stall", "chip:Food and drink", "bar:confirm", "hud:build"]},
			{"text": "Drink stall", "check": "drink", "targets": ["card:soft_drink_stall", "chip:Food and drink", "bar:confirm", "hud:build"]},
		],
	},
	{
		"id": "tidy", "title": "Bins and benches", "latch": false, "needs": [], "marks": "items",
		"text": "Tired guests like a bench and litter goes in bins. Tap Scenery, then Path items, and put one of each beside the path.",
		"mouse": "Tired guests like a bench and litter goes in bins. Click Scenery, then Path items, and put one of each beside the path.",
		"stuck": "Tap Scenery at the bottom. The bin and the bench are under Path items.",
		"stuck_mouse": "Click Scenery at the bottom. The bin and the bench are under Path items.",
		"parts": [
			{"text": "A bin", "check": "bin", "targets": ["card:litter_bin", "chip:Path items", "bar:confirm", "hud:scenery"]},
			{"text": "A bench", "check": "bench", "targets": ["card:bench", "chip:Path items", "bar:confirm", "hud:scenery"]},
		],
	},
	{
		"id": "staff", "title": "Hire staff", "latch": false, "needs": [], "marks": "",
		"text": "A handyman sweeps up. A mechanic fixes rides that break. Tap Guests, then Staff, and hire one of each.",
		"mouse": "A handyman sweeps up. A mechanic fixes rides that break. Click Guests, then Staff, and hire one of each.",
		"stuck": "The Guests button is at the top, next to your cash.",
		"parts": [
			{"text": "A handyman", "check": "handyman", "targets": ["hire:handyman", "manage:staff", "hud:guests"]},
			{"text": "A mechanic", "check": "mechanic", "targets": ["hire:mechanic", "manage:staff", "hud:guests"]},
		],
	},
	{
		"id": "path", "title": "A path to the coaster", "latch": false, "needs": [], "marks": "path",
		"text": "Your coaster goes on the right. Tap Paths, then Path, and drag a path along the marked tiles.",
		"mouse": "Your coaster goes on the right. Click Paths, then Path, and drag a path along the marked tiles.",
		"stuck": "Tap Paths, then Path. Start your drag on the end of the path by the gate.",
		"stuck_mouse": "Click Paths, then Path. Start your drag on the end of the path by the gate.",
		"parts": [
			{"text": "Path to the marked tiles", "check": "path_east", "targets": ["popover:Path", "mark", "hud:paths"]},
		],
	},
	{
		"id": "station", "title": "Your first coaster", "latch": false, "needs": [], "marks": "station",
		"text": "Now the fun part. Build one by hand: tap Build, Coasters, then New track on the junior coaster. Tap the marked spot, turn it with the arrows to match the marks, then Build station. Or tap Ready to ride for a coaster that is already made.",
		"mouse": "Now the fun part. Build one by hand: click Build, Coasters, then New track on the junior coaster. Click the marked spot, turn it with the arrows to match the marks, then Build station. Or click Ready to ride for a coaster that is already made.",
		"stuck": "Tap Build, then the Coasters chip.",
		"stuck_mouse": "Click Build, then the Coasters chip.",
		"choice": {"label": "Ready to ride", "action": "ready_coasters", "targets": ["design:place", "ready:place"]},
		"parts": [
			{"text": "Build the station", "check": "coaster", "targets": ["design:place", "card:junior_coaster", "chip:Coasters", "track:build", "hud:build"]},
		],
	},
	{
		"id": "lift", "title": "Up the lift hill", "latch": false, "needs": ["station"], "marks": "route",
		"text": "Tap the up arrow. Lift lights up by itself: the chain pulls the train up. Hold Build and watch it climb to about 10 m. Then tap the flat arrow and build once.",
		"mouse": "Click the up arrow. Lift lights up by itself: the chain pulls the train up. Hold Build or Space and watch it climb to about 10 m. Then click the flat arrow and build once.",
		"stuck": "Press and hold the big Build button. Let go when the strip says about 10 m.",
		"gone": "Tap your coaster's station, then tap Keep building.",
		"gone_mouse": "Click your coaster's station, then click Keep building.",
		"parts": [
			{"text": "Climb to about 10 m", "check": "lift", "targets": ["track:s1", "track:lift", "track:build", "ride:keep", "coaster"]},
			{"text": "Level out at the top", "check": "lift_top", "targets": ["track:s0", "track:build", "ride:keep", "coaster"]},
		],
	},
	{
		"id": "drop", "title": "Turn and drop", "latch": false, "needs": ["station"], "marks": "route",
		"text": "Tap Right and build until the track points back. Then tap Straight, then the down arrow, and build down to the ground.",
		"mouse": "Click Right and build until the track points back. Then click Straight, then the down arrow, and build down to the ground.",
		"stuck": "Near the ground, tap the flat arrow and build once more.",
		"stuck_mouse": "Near the ground, click the flat arrow and build once more.",
		"gone": "Tap your coaster's station, then tap Keep building.",
		"gone_mouse": "Click your coaster's station, then click Keep building.",
		"parts": [
			{"text": "Turn back", "check": "turned", "targets": ["track:t1", "track:build", "ride:keep", "coaster"]},
			{"text": "Down to the ground", "check": "drop", "targets": ["track:t0", "track:s-1", "track:s0", "track:build", "ride:keep", "coaster"]},
		],
	},
	{
		"id": "close", "title": "Finish the coaster", "latch": false, "needs": ["station"], "marks": "",
		"text": "Tap Finish it for me. The game finds the simplest way back to the station. Then tap Build to lay it.",
		"mouse": "Click Finish it for me or press C. The game finds the simplest way back to the station. Then click Build.",
		"stuck": "Finish it for me is the wide button above the arrows.",
		"gone": "Tap your coaster's station, then tap Keep building.",
		"gone_mouse": "Click your coaster's station, then click Keep building.",
		"parts": [
			{"text": "Circuit closed", "check": "closed", "targets": ["track:context", "track:build", "ride:keep", "coaster"]},
		],
	},
	{
		"id": "test", "title": "Test it", "latch": false, "needs": ["station"], "marks": "",
		"text": "Tap Test. An empty train goes round and the ride gets its ratings.",
		"mouse": "Click Test. An empty train goes round and the ride gets its ratings.",
		"stuck": "Test is the wide button above the arrows. Time must be running.",
		"gone": "Tap your coaster's station, then tap Test.",
		"gone_mouse": "Click your coaster's station, then click Test.",
		"parts": [
			{"text": "Test passed", "check": "tested", "targets": ["track:context", "ride:test", "coaster", "speed:1"]},
		],
	},
	{
		"id": "open_coaster", "title": "Open your coaster", "latch": true, "needs": ["station", "test"], "marks": "",
		"text": "Place the entrance and exit, connect them to the path, then open it. It starts at the suggested price.",
		"stuck": "Tap Build to place the entrance and exit. Then Connect for me, and Open.",
		"stuck_mouse": "Click Build to place the entrance and exit. Then Connect for me, and Open.",
		"gone": "Tap your coaster's station. Its page has the gates, Connect and Open.",
		"gone_mouse": "Click your coaster's station. Its page has the gates, Connect and Open.",
		"parts": [
			{"text": "Entrance and exit", "check": "coaster_gates", "targets": ["track:build", "bar:confirm", "ride:entrance", "coaster"]},
			{"text": "Connect it", "check": "coaster_connected", "targets": ["confirm:accept", "ride:connect", "coaster"]},
			{"text": "Open it", "check": "coaster_open", "targets": ["confirm:accept", "track:close", "ride:open", "coaster"]},
		],
	},
	{
		"id": "ride_along", "title": "Ride it!", "latch": true, "needs": ["station"], "marks": "",
		"text": "Your coaster is open. Tap it, then Ride it, and sit in the front car.",
		"mouse": "Your coaster is open. Click it, then Ride it, and sit in the front car.",
		"stuck": "Tap the coaster's track or station to open its panel.",
		"stuck_mouse": "Click the coaster's track or station to open its panel.",
		"gone": "Tap your coaster's station, then tap Ride it.",
		"gone_mouse": "Click your coaster's station, then click Ride it.",
		"parts": [
			{"text": "Ride along", "check": "note:rode", "targets": ["ride:ride_it", "coaster"]},
		],
	},
	{
		"id": "money", "title": "Check your money", "latch": true, "needs": [], "marks": "",
		"text": "Tap your cash. You can see this month's income, costs and profit.",
		"mouse": "Click your cash. You can see this month's income, costs and profit.",
		"stuck": "Your cash is at the top left.",
		"parts": [
			{"text": "Open the money page", "check": "note:finance", "targets": ["manage:finance", "hud:cash"]},
		],
	},
	{
		"id": "goal", "title": "Your goal", "latch": true, "needs": [], "marks": "",
		"text": "Tap the goal to see what you are aiming for.",
		"mouse": "Click the goal to see what you are aiming for.",
		"stuck": "The goal is under your cash.",
		"parts": [
			{"text": "Open the goal", "check": "note:goal", "targets": ["manage:goal", "hud:objective"]},
		],
	},
]

## The target words that mean "find it on the map": the thing the step speaks of
## is not on screen, and the finger points at the ride to tap.
const GONE_WORDS: PackedStringArray = ["flat_ride", "coaster"]

## Things only the screen knows about.
const NOTES: PackedStringArray = ["pan", "zoom", "rotate", "guest_panel", "rode", "finance", "goal"]

## Index of the step on screen. STEPS.size() when every step is done.
var current: int = 0
## Steps that stay done, by id.
var latched: Dictionary[String, bool] = {}
## Steps the player skipped, by id.
var skipped: Dictionary[String, bool] = {}
## Screen notes, by name.
var notes: Dictionary[String, bool] = {}
## The player ended the tutorial. Nothing shows after that.
var ended: bool = false


static func count() -> int:
	return STEPS.size()


static func index_of(id: String) -> int:
	for i: int in STEPS.size():
		if str(STEPS[i]["id"]) == id:
			return i
	return -1


## True when the scenario is the tutorial's.
static func is_tutorial(park: Park) -> bool:
	return park != null and park.scenario != null and park.scenario.def != null and park.scenario.def.id == SCENARIO_ID


## The step on screen, or {} when every step is done or the tutorial ended.
func step() -> Dictionary:
	if ended or current < 0 or current >= STEPS.size():
		return {}
	return STEPS[current]


func finished() -> bool:
	return current >= STEPS.size()


## Something only the screen can see happened. Unknown names are ignored.
func note(what: String) -> void:
	if NOTES.has(what):
		notes[what] = true


## Works out the step on screen from the park. Returns true when it changed.
func update(park: Park) -> bool:
	var before: int = current
	# A latch whose needs went back to not done is dropped.
	for i: int in STEPS.size():
		var id: String = str(STEPS[i]["id"])
		if latched.has(id) and not _needs_met(i, park):
			latched.erase(id)
	# Latch what is done now, wherever it is in the list.
	for i: int in STEPS.size():
		if bool(STEPS[i]["latch"]) and _needs_met(i, park) and _parts_done(i, park):
			latched[str(STEPS[i]["id"])] = true
	current = STEPS.size()
	for i: int in STEPS.size():
		if not is_done(i, park):
			current = i
			break
	return before != current


## True when step i counts as done: skipped, latched, its parts all done, or
## it needs a skipped step that never got done.
func is_done(i: int, park: Park) -> bool:
	var id: String = str(STEPS[i]["id"])
	if skipped.has(id) or latched.has(id):
		return true
	for need: Variant in STEPS[i]["needs"]:
		var k: int = index_of(str(need))
		if k >= 0 and skipped.has(str(need)) and not _parts_done(k, park):
			return true
	return _parts_done(i, park)


## The parts of step i with "done" filled in: {"text", "check", "targets", "done"}.
func parts(i: int, park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if i < 0 or i >= STEPS.size():
		return out
	for part: Dictionary in STEPS[i]["parts"]:
		var copy: Dictionary = part.duplicate()
		copy["done"] = check(str(part["check"]), park)
		out.append(copy)
	return out


## The first part of step i not done yet, or {} when all are.
func open_part(i: int, park: Park) -> Dictionary:
	for part: Dictionary in parts(i, park):
		if not bool(part["done"]):
			return part
	return {}


## The card's words when the finger points at a ride on the map, because the
## thing the step speaks of is closed: how to get back. "" when the step has no
## such text or the finger is elsewhere. touch is false for mouse words.
static func gone_text(shown: Dictionary, word: String, touch: bool) -> String:
	if not GONE_WORDS.has(word.get_slice(":", 0)) or not shown.has("gone"):
		return ""
	if not touch and shown.has("gone_mouse"):
		return str(shown["gone_mouse"])
	return str(shown["gone"])


## The step's more direct line for this device: "" when it has none.
static func stuck_text(shown: Dictionary, touch: bool) -> String:
	if not touch and shown.has("stuck_mouse"):
		return str(shown["stuck_mouse"])
	return str(shown.get("stuck", ""))


## Skips the step on screen. Returns its id, or "" when there was none.
func skip_step() -> String:
	var shown: Dictionary = step()
	if shown.is_empty():
		return ""
	skipped[str(shown["id"])] = true
	return str(shown["id"])


func end() -> void:
	ended = true


func _parts_done(i: int, park: Park) -> bool:
	for part: Dictionary in STEPS[i]["parts"]:
		if not check(str(part["check"]), park):
			return false
	return true


func _needs_met(i: int, park: Park) -> bool:
	for need: Variant in STEPS[i]["needs"]:
		var k: int = index_of(str(need))
		if k >= 0 and not skipped.has(str(need)) and not latched.has(str(need)) and not _parts_done(k, park):
			return false
	return true


# The checks. Pure reads of the park. ------------------------------------------

func check(what: String, park: Park) -> bool:
	if what.begins_with("note:"):
		return notes.has(what.substr(5))
	if park == null:
		return false
	var ride: Ride = flat_ride(park)
	var coaster: Ride = coaster_ride(park)
	match what:
		"ride_placed":
			return ride != null
		"ride_entrance":
			return ride != null and ride.entrance.x >= 0
		"ride_exit":
			return ride != null and ride.exit.x >= 0
		"ride_connected":
			return ride != null and ride.entrance.x >= 0 and ride.exit.x >= 0 and RideLink.problem(park, ride).is_empty()
		"ride_open":
			return ride != null and _is_open(ride)
		"ride_rider":
			return ride != null and ride.riders_total > 0
		"food":
			return _has_stall(park, "food")
		"drink":
			return _has_stall(park, "drink")
		"bin":
			return _has_item(park, "litter_bin")
		"bench":
			return _has_item(park, "bench")
		"handyman":
			return park.staff.count_of("handyman") > 0
		"mechanic":
			return park.staff.count_of("mechanic") > 0
		"path_east":
			return path_reaches_east(park)
		"coaster":
			return coaster != null and coaster.track != null
		"lift":
			return coaster != null and coaster.track != null and (_closed(coaster) or (_has_lift(coaster) and _height_above_station(coaster) >= LIFT_MIN_M))
		"lift_top":
			return coaster != null and coaster.track != null and (_closed(coaster) or (_height_above_station(coaster) >= LIFT_MIN_M and int(coaster.track.end_state(true)["slope"]) <= 0))
		"turned":
			return coaster != null and coaster.track != null and (_closed(coaster) or turned_back(coaster))
		"drop":
			return coaster != null and coaster.track != null and (_closed(coaster) or (_height_above_station(coaster) >= LIFT_MIN_M and _end_near_ground(coaster)))
		"closed":
			return coaster != null and _closed(coaster)
		"tested":
			return coaster != null and _closed(coaster) and coaster.excitement >= 0
		"coaster_gates":
			return coaster != null and coaster.entrance.x >= 0 and coaster.exit.x >= 0
		"coaster_connected":
			return coaster != null and coaster.entrance.x >= 0 and coaster.exit.x >= 0 and RideLink.problem(park, coaster).is_empty()
		"coaster_open":
			return coaster != null and _is_open(coaster)
	return false


## The first ride that is not a tracked one (lowest id), or null.
static func flat_ride(park: Park) -> Ride:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and not r.is_tracked():
			return r
	return null


## The first tracked ride (lowest id), or null.
static func coaster_ride(park: Park) -> Ride:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.is_tracked():
			return r
	return null


## True when a plain path that guests can walk to from the gate reaches the
## marked end, or anywhere as far east as it.
static func path_reaches_east(park: Park) -> bool:
	var home: Dictionary[int, bool] = RideLink.reachable(park)
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n == null or n.kind != PathNode.KIND_PATH or not home.has(id):
			continue
		if n.tile.x >= PATH_REACH_X and n.tile.y >= PATH_SPOT.position.y - 6 and n.tile.y <= PATH_SPOT.position.y + 6:
			return true
	return false


static func _is_open(r: Ride) -> bool:
	return r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN


static func _has_stall(park: Park, kind: String) -> bool:
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s != null and s.def != null and s.def.kind == kind:
			return true
	return false


static func _has_item(park: Park, def_id: String) -> bool:
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n != null and n.items.has(def_id):
			return true
	return false


static func _closed(r: Ride) -> bool:
	return r.track != null and r.track.is_circuit_complete()


static func _has_lift(r: Ride) -> bool:
	for seg: TrackSegment in r.track.segments:
		if seg.flags & TrackSegment.FLAG_LIFT:
			return true
	return false


static func _height_above_station(r: Ride) -> float:
	return r.track.top() - float(r.track.station_z)


## True when the open end points the opposite way to the station.
static func turned_back(r: Ride) -> bool:
	return int(r.track.end_state(true)["dir"]) == (r.track.station_dir + 2) % 4


static func _end_near_ground(r: Ride) -> bool:
	var e: Dictionary = r.track.end_state(true)
	return int(e["z"]) <= r.track.station_z + GROUND_M and int(e["slope"]) == 0


# Saving -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"latched": _sorted(latched), "skipped": _sorted(skipped), "notes": _sorted(notes), "ended": ended,
	}


## Takes back what to_dict() wrote. Unknown ids and names are dropped.
func from_dict(data: Dictionary) -> void:
	latched = _ids_from(data.get("latched"))
	skipped = _ids_from(data.get("skipped"))
	notes = {}
	var list: Variant = data.get("notes")
	if list is Array:
		for item: Variant in (list as Array).slice(0, 32):
			if item is String and NOTES.has(item):
				notes[item] = true
	ended = data.get("ended") is bool and bool(data["ended"])


static func _ids_from(list: Variant) -> Dictionary[String, bool]:
	var out: Dictionary[String, bool] = {}
	if not (list is Array):
		return out
	for item: Variant in (list as Array).slice(0, 64):
		if item is String and index_of(item) >= 0:
			out[item] = true
	return out


static func _sorted(set_of: Dictionary[String, bool]) -> Array[String]:
	var out: Array[String] = []
	for key: String in set_of.keys():
		out.append(key)
	out.sort()
	return out
