# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiReadyRide
extends RefCounted
## What happens after a ready made coaster is placed (UX 5.10): the game joins
## its entrance, exit and queue to the paths, starts the test, and opens the
## ride when it passes, with a short line at each step and nothing to tap. What
## it can't do by itself it says in one sentence, with the button for it (the
## Connect card, or the test card with the park engineer). The placing, the
## queue and the exit path are one undo step.
## The park screen owns one of these and passes itself in.

## The rides on the way from placed to open: placed, tested, not open yet.
var ids: Array[int] = []
## Every ride placed the easy way in this session, for Undo.
var placed: Array[int] = []
## What the last finish did, for tests: {"joined", "tested", "edit", "why"}.
var last: Dictionary = {}


## Goes on from a placed ride. With edit the builder opens at once and nothing
## else happens: the player changes the track first.
func finish(screen: UiParkScreen, ride_id: int, edit: bool) -> void:
	var park: Park = screen.park
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	last = {"joined": false, "tested": false, "edit": edit, "why": ""}
	if ride == null:
		return
	if not placed.has(ride_id):
		placed.append(ride_id)
	if edit:
		screen.tools.edit_track(ride_id)
		screen.toast("Placed %s. Take pieces off the end or build more on, then close the circuit." % ride.name, 7.0)
		return
	var tools: ToolHost = screen.tools
	var why: String = ""
	# Place joined it already, for the price on its button or less.
	var note: Dictionary = tools.last_placed if int(tools.last_placed.get("ride", 0)) == ride_id else {}
	last["joined"] = bool(note.get("joined", false)) and RideLink.problem(park, ride).is_empty()
	if not RideLink.problem(park, ride).is_empty():
		why = _join(screen, ride)
		last["joined"] = why.is_empty()
		last["why"] = why
		tools.merge_last_undo(ride_id)
	var started: CommandResult = park.execute(RideArea.ride_test(ride_id, true))
	last["tested"] = started.ok
	if started.ok:
		if not ids.has(ride_id):
			ids.append(ride_id)
		if screen.runner.speed == 0:
			screen.set_speed(1)
	var line: String = _words(ride, bool(last["joined"]), why, started, park)
	if bool(note.get("lower", false)) and park.finance != null and park.finance.enabled:
		line += " " + DesignTool.less_words(int(note.get("spent", 0)))
	screen.toast(line, 8.0)
	screen.open_panel.call_deferred("ride", ride_id)
	screen.next_watch.poke()
	if not why.is_empty():
		# The one thing left for the player, with its button: the Connect card.
		screen._on_queue_offered.call_deferred(ride_id)


## _join while the plan still looks.
const LOOKING_JOIN: String = "Still looking for a way to the paths. The next card has the price."
## _join while the join the Place button showed is still being looked for.
const JOINING: String = "Connecting it to the paths..."


## Joins the ride to the paths with the game's own plan. "" when it is joined,
## else why not, in words. Nothing is built when the plan is not whole, or the
## park can't pay for it.
func _join(screen: UiParkScreen, ride: Ride) -> String:
	var made: Dictionary = screen.tools.plan_connect(ride.id)
	var commands: Array[Dictionary] = made["commands"]
	# The plan still looks (ToolHost.plan_connect): no price yet, and nothing said about
	# the way, which may well be there. The Connect card that comes next waits for it.
	if bool(made.get("looking", false)):
		# The price was on the Place button: the join comes by itself (ToolHost._finish_join).
		return JOINING if screen.tools.joining(ride.id) else LOOKING_JOIN
	# Ground to level: never built unseen. The card has the price, and its button pays.
	if int(made.get("levels", 0)) > 0:
		return "Joining it means levelling the ground. The next card has the price."
	if commands.is_empty():
		var said: String = str(made["text"])
		return said if not said.is_empty() else "No path leads to it yet."
	if not screen.park.finance.can_pay(int(made["cost"])):
		var cost: int = int(made["cost"])
		var cash: int = screen.park.finance.cash
		return "Joining it to the paths costs %s. You have %s, %s short." % [UiKit.money(cost), UiKit.money(cash), UiKit.money(cost - cash)]
	return screen.tools.connect_ride(ride.id, made)


## The line after placing: what was done, and what comes next.
static func _words(ride: Ride, joined: bool, why: String, started: CommandResult, park: Park) -> String:
	var line: String = "Placed %s." % ride.name
	if why == LOOKING_JOIN or why == JOINING:
		# Not "no path reaches it": the way may be there, the plan is not done.
		line += " " + why
		if started.ok:
			line += " Testing it now."
		return line
	if not why.is_empty():
		# Not joined: one plain thing to do, and nothing about the test, which
		# can't end in guests until a path reaches it.
		return "%s No path reaches it yet, so guests can't ride it. %s" % [line, plain_why(why)]
	if joined:
		line += " Joined to the paths."
	if started.ok:
		line += " Testing it now. It opens by itself when it passes."
	else:
		line += " %s" % ToolText.reason(park, started)
	return line


## What the planner said when it could not join a ride, as one plain sentence
## with the next thing to do. A sentence about money stays as it is.
static func plain_why(why: String) -> String:
	var said: String = why.strip_edges()
	if said.is_empty():
		return "Lay a path to its entrance, then tap Connect for me on the ride's panel."
	if said.contains("costs $") or said.contains("costs "):
		return said
	# What the ground planner says is in the way (RideLink.ground_words) already says it.
	if said.contains("by its entrance") or said.contains("to its entrance") or said.contains("of its entrance"):
		return said
	if said.contains("too steep"):
		return "The ground by its entrance is too steep. Level it with the Land tool, then tap Connect for me."
	if said.contains("No free spot"):
		return "There is no free tile beside it for an entrance. Clear a tile next to the ride, then tap Connect for me."
	if said.contains("No way") or said.contains("No clear way") or said.contains("leads to the park gate"):
		return "No path from the park gate can reach its entrance. Lay a path toward it, or clear what is in the way, then tap Connect for me."
	return said


## The ride the newest undo step is about, when it was placed the easy way, is
## still in test or open and nobody has ridden it: the player may take the whole
## placing back at once, so Undo closes it first. 0 otherwise.
func closable_for_undo(screen: UiParkScreen) -> int:
	var tools: ToolHost = screen.tools
	if tools == null or screen.park == null:
		return 0
	var id: int = tools.undo_ride()
	var ride: Ride = screen.park.rides.ride(id) if placed.has(id) else null
	if ride == null or ride.riders_total > 0:
		return 0
	return id if ride.state == Ride.State.TESTING or ride.state == Ride.State.OPEN else 0


## Closes that ride (stopping its test), so the Undo that follows works.
func close_for_undo(screen: UiParkScreen) -> void:
	var id: int = closable_for_undo(screen)
	if id != 0:
		screen.park.execute(RideArea.ride_close(id))
		ids.erase(id)


## The Undo button. A fresh ride of this way is closed first and then undone.
## When the undo is refused (a train is out, the builder is open on another
## ride) the ride is put back as it was: open again, or testing again.
func undo(screen: UiParkScreen) -> void:
	var id: int = closable_for_undo(screen)
	var was: int = screen.park.rides.ride(id).state if id != 0 else Ride.State.CLOSED
	close_for_undo(screen)
	screen.tools.undo()
	if id == 0 or screen.park.rides.ride(id) == null:
		return
	# Still there: the undo was refused, and the tools said why.
	if was == Ride.State.OPEN:
		if screen.park.check(RideArea.ride_open(id)).ok:
			screen.park.execute(RideArea.ride_open(id))
	elif was == Ride.State.TESTING:
		var again: CommandResult = screen.park.execute(RideArea.ride_test(id, true))
		if again.ok and not ids.has(id):
			ids.append(id)


## A test result for a ride on this way. Returns true when the screen has
## nothing more to say about the event.
func on_event(screen: UiParkScreen, kind: String, data: Dictionary) -> bool:
	if kind != "ride.test_passed" and kind != "ride.test_failed":
		return false
	var id: int = int(data.get("ride", 0))
	if not ids.has(id):
		return false
	ids.erase(id)
	var ride: Ride = screen.park.rides.ride(id)
	if ride == null:
		return false
	if kind == "ride.test_failed":
		# What went wrong, and the park engineer, on the result card.
		screen._show_result_card(ride)
		return false
	if ride.state == Ride.State.OPEN:
		screen._celebrated[id] = true
		screen._test_celebrated[id] = true
		screen.hud.celebrate("%s passed its test and is open! Guests can ride it now." % ride.name)
		screen.add_news(UiNewsWords.opened(ride.name, screen.park.clock.tick), false)
		return true
	# It passed but did not open: usually no path reaches it. The card says so, with the button.
	screen._show_result_card(ride)
	return false


## The hint line while a ride of this way is under test, or {}.
func testing_line(park: Park) -> Dictionary:
	for i: int in range(ids.size() - 1, -1, -1):
		var ride: Ride = park.rides.ride(ids[i]) if park != null else null
		# A test that was stopped by hand has no result coming: the ride leaves this way.
		if ride == null or ride.track == null or (ride.state == Ride.State.CLOSED and ride.track.test_state == TrackRide.TestState.NONE) \
				or (ride.state != Ride.State.TESTING and ride.state != Ride.State.CLOSED):
			ids.remove_at(i)
			continue
		if ride.state == Ride.State.TESTING:
			return {"id": "ready:%d" % ride.id, "text": "Testing %s. It opens by itself when it passes." % ride.name,
				"button": "", "action": "", "target": ride.id, "def": "", "stage": 3}
	return {}
