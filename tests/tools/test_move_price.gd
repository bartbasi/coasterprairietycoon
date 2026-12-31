# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Never more than the button showed (UX 5.10 and 5.11). Move and the easy
## Place of a ready made coaster show the whole sum, the queue and paths
## included when the game joins them at once; the cash goes down by that
## number or less, over many places and rides (a lower true price of the join
## is said). Where the join would cost more, or has no way after all, nothing
## is kept and the button shows the true price.
## A ride set to open after its test is closed again when it opens, so the
## move goes on.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Setup: GDScript = preload("res://tools/bot/park_setup.gd")
const LeakyHost: GDScript = preload("res://tests/tools/fakes/leaky_host.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const SPOTS: Array[Vector2i] = [
	Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -4), Vector2i(0, 4), Vector2i(-6, -3), Vector2i(6, -3),
	Vector2i(-8, 2), Vector2i(8, 2), Vector2i(-3, -7), Vector2i(3, -7), Vector2i(-10, -6), Vector2i(10, -6),
]

var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


## Small designs of the library, the hopper first, for the many-rides runs.
func _designs(p: Park, most: int) -> Array[String]:
	var out: Array[String] = [HOPPER]
	var ids: Array = p.defs.designs.keys()
	ids.sort()
	for id: Variant in ids:
		var d: TrackDesign = p.defs.designs[id]
		if out.size() < most and str(id) != HOPPER and d.piece_count() <= 40 and not d.gates.is_empty():
			out.append(str(id))
	return out


## A ready made coaster placed near the park gate and joined to the paths.
func _joined(p: Park, design_id: String) -> Ride:
	var host: ToolHost = rig.host
	var gate: Vector2 = (Vector2(p.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
	host.set_free_view(Rect2(gate - Vector2(320.0, 600.0), Vector2(640.0, 640.0)))
	host.start_design(p.defs.designs[design_id])
	var design: DesignTool = host.designing
	design.finish_search()
	design.finish_look()
	design.confirm()
	var id: int = design.placed_id
	host.close_tool()
	if id == 0:
		return null
	var r: Ride = p.rides.ride(id)
	host.connect_ride(r.id)
	return r if RideLink.problem(p, r).is_empty() else null


## The number on a Move or Place button, in cents: "free" is 0, "$40 back"
## is -4000.
static func _button_cents(label: String) -> int:
	var at: int = label.find("$")
	if label.ends_with("free"):
		return 0
	if at < 0:
		return 0
	var digits: String = ""
	for ch: String in label.substr(at + 1):
		if ch == " ":
			break
		if ch != ",":
			digits += ch
	var cents: int = roundi(digits.to_float() * 100.0)
	return -cents if label.ends_with("back") else cents


func test_move_charges_exactly_what_the_button_shows() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var moves: int = 0
	var joined: int = 0
	var backs: int = 0
	var exact: int = 0
	var lower: int = 0
	var later: int = 0
	var asked: int = 0
	var unshown: int = 0
	for design_id: String in _designs(p, 3):
		var r: Ride = _joined(p, design_id)
		if r == null:
			continue
		# Opened once, so moving it costs a tenth.
		p.execute(RideArea.ride_open(r.id))
		p.execute(RideArea.ride_close(r.id))
		for d: Vector2i in SPOTS:
			host.start_move(r.id)
			var tool: MoveTool = host.designing as MoveTool
			if tool == null or tool.waiting:
				continue
			tool.tap(rig.at(tool._tile + d))
			tool.finish_search()
			tool.finish_look()
			if not bool(tool.info().get("ok", false)):
				host.close_tool()
				continue
			var place: Array[int] = RideMove.place_of(r)
			var label: String = str(tool.info()["label"])
			var shown: int = _button_cents(label)
			assert_eq(shown, tool.price_shown(), "%s: the label is the sum: %s" % [design_id, label])
			var cash: int = p.finance.cash
			var join_was: int = tool.join_shown()
			tool.confirm()
			if RideMove.place_of(r) == place:
				# Taken back: no money changed, and the button shows the true price.
				backs += 1
				assert_eq(p.finance.cash, cash, "%s: taken back, nothing charged" % design_id)
				var again: int = _button_cents(str(tool.info()["label"]))
				tool.confirm()
				if RideMove.place_of(r) == place:
					fail("%s: the second Move held too: %s" % [design_id, tool.info()["text"]])
					host.close_tool()
					continue
				assert_eq(cash - p.finance.cash, again, "%s: the second Move, as the button now shows" % design_id)
			elif not RideLink.problem(p, r).is_empty():
				# Still looked for after the tap (review round 51, M1): the move now, and
				# the join the button showed by itself once its plan is there.
				var said_left: String = str(rig.notices[rig.notices.size() - 1])
				assert_false(said_left.contains("less than shown"), said_left)
				var promised: bool = host.joining(r.id)
				assert_eq(promised, join_was >= 0, "%s at %s: the join is promised when the button showed its price (%d): %s" % [design_id, d, join_was, said_left])
				var frames: int = 0
				while host.joining(r.id) and frames < 4000:
					rig.advance(1)
					frames += 1
				var paid_all: int = cash - p.finance.cash
				assert_true(paid_all <= shown, "%s at %s: never more than the button (%s), paid %d" % [design_id, d, label, paid_all])
				if RideLink.problem(p, r).is_empty():
					later += 1
				elif promised:
					asked += 1
					print("      asked: %s at %s: %s" % [design_id, d, str(host.last_join)])
				else:
					unshown += 1
			else:
				var paid: int = cash - p.finance.cash
				assert_true(paid <= shown, "%s at %s: never more than the button (%s), paid %d" % [design_id, d, label, paid])
				if paid < shown:
					lower += 1
					var said: String = str(rig.notices[rig.notices.size() - 1])
					assert_true(said.contains("It cost %s, less than shown." % ToolText.money(paid)), said)
				else:
					exact += 1
			moves += 1
			if RideLink.problem(p, r).is_empty():
				joined += 1
			host.close_tool()
			host.undo()
			assert_eq(RideMove.place_of(r), place, "undo puts it back")
			assert_true(RideLink.problem(p, r).is_empty(), "%s: one undo takes the move and its join back" % design_id)
	assert_true(moves >= 6, "moved %d times" % moves)
	assert_true(joined >= 2, "joined again %d times" % joined)
	print("    move prices: %d moves, %d joined, %d as shown, %d less than shown, %d taken back, %d joined by itself after the tap, %d asked on the card, %d with no join price shown" % [moves, joined, exact, lower, backs, later, asked, unshown])
	print("    host joins: %s" % str(host.join_counts))
	assert_eq(asked, 0, "no second tap where the button showed the price")


func test_a_tap_while_it_looks_charges_the_move_alone() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var r: Ride = _joined(p, HOPPER)
	if r == null:
		fail("joined")
		return
	for d: Vector2i in SPOTS:
		host.start_move(r.id)
		var tool: MoveTool = host.designing as MoveTool
		tool.tap(rig.at(tool._tile + d))
		tool.finish_search()
		if not bool(tool.info().get("ok", false)):
			host.close_tool()
			continue
		# The look for a way has not run yet: the move alone.
		assert_eq(tool.join_shown(), ToolHost.JOIN_UNKNOWN)
		assert_true(str(tool.info()["text"]).contains(MoveTool.LOOKING_WAY), str(tool.info()["text"]))
		var shown: int = _button_cents(str(tool.info()["label"]))
		var cash: int = p.finance.cash
		var place: Array[int] = RideMove.place_of(r)
		tool.confirm()
		assert_ne(RideMove.place_of(r), place, "moved")
		assert_eq(cash - p.finance.cash, shown, "only the shown price")
		assert_ne(RideLink.problem(p, r), "", "the join waits as its own offer")
		return
	fail("no place fit")


func test_the_easy_place_charges_exactly_what_the_button_shows() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var gate: Vector2 = (Vector2(p.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
	host.set_free_view(Rect2(gate - Vector2(320.0, 600.0), Vector2(640.0, 640.0)))
	var placed: int = 0
	var joined: int = 0
	var backs: int = 0
	var exact: int = 0
	var later: int = 0
	var asked: int = 0
	var unknown: int = 0
	for design_id: String in _designs(p, 4):
		for d: Vector2i in SPOTS:
			host.start_design(p.defs.designs[design_id])
			var design: DesignTool = host.designing
			design.auto = true
			design.finish_search()
			design.tap(rig.at(design._tile + d))
			design.finish_search()
			design.finish_look()
			if not bool(design.info()["can_confirm"]):
				host.close_tool()
				continue
			var label: String = str(design.info()["label"])
			var shown: int = _button_cents(label)
			var cash: int = p.finance.cash
			design.confirm()
			if design.placed_id == 0 and design.join_unsure:
				# The first tap shows the warning; the second places.
				design.confirm()
			if design.placed_id == 0:
				backs += 1
				assert_eq(p.finance.cash, cash, "%s: taken back, nothing charged" % design_id)
				shown = _button_cents(str(design.info()["label"]))
				design.confirm()
			if design.placed_id == 0:
				host.close_tool()
				continue
			var r: Ride = p.rides.ride(design.placed_id)
			# What the park screen does next (UiReadyRide): it joins only with
			# the game's own plan. Nothing may be left for it to charge.
			var tap_joined: bool = RideLink.problem(p, r).is_empty()
			var note: Dictionary = host.last_placed.duplicate()
			var paid: int = cash - p.finance.cash
			var looked: bool = host.joining(r.id)
			if looked:
				# Still looked for after the tap (review round 51, M1): the join the
				# button showed comes by itself once its plan is there.
				var frames: int = 0
				while host.joining(r.id) and frames < 4000:
					rig.advance(1)
					frames += 1
				var paid_all: int = cash - p.finance.cash
				assert_true(paid_all <= shown, "%s at %s: never more than the button (%s), paid %d" % [design_id, d, label, paid_all])
				if RideLink.problem(p, r).is_empty():
					later += 1
				else:
					asked += 1
					print("      asked: %s at %s: %s" % [design_id, d, str(host.last_join)])
			elif RideLink.looking(p, r.id):
				unknown += 1
			elif not tap_joined:
				var plan: Dictionary = host.plan_connect(r.id)
				assert_true((plan["commands"] as Array).is_empty(), "%s: no join left to charge for: %s" % [design_id, plan["cost"]])
			else:
				joined += 1
			assert_true(paid <= shown, "%s at %s: never more than the button (%s), paid %d" % [design_id, d, label, paid])
			if paid == shown:
				exact += 1
			# The note for the park screen's line after it (UiReadyRide), as at the tap.
			assert_eq(int(note.get("ride", 0)), r.id)
			assert_eq(bool(note.get("joined", false)), tap_joined, "joined, as the line will say")
			assert_eq(bool(note.get("lower", false)), paid < shown and not looked, "a lower price is noted")
			assert_eq(int(note.get("spent", 0)), paid)
			placed += 1
			host.close_tool()
			host.undo()
			assert_null(p.rides.ride(r.id), "undo takes it away")
	assert_true(placed >= 6, "placed %d times" % placed)
	assert_true(joined >= 2, "joined %d times" % joined)
	print("    place prices: %d placed, %d joined in the tap, %d as shown, %d taken back, %d joined by itself after the tap, %d asked on the card, %d with no price shown" % [placed, joined, exact, backs, later, asked, unknown])
	print("    host joins: %s" % str(host.join_counts))
	assert_eq(asked, 0, "no second tap where the button showed the price")


func test_a_ride_set_to_open_after_its_test_is_moved_all_the_same() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var r: Ride = _joined(p, HOPPER)
	if r == null:
		fail("joined")
		return
	assert_true(p.execute(RideArea.ride_test(r.id, true)).ok, "test started, open after")
	host.start_move(r.id)
	var tool: MoveTool = host.designing as MoveTool
	assert_true(tool.waiting, "it waits for the test")
	assert_eq(str(tool.info()["text"]), MoveTool.WAIT_TEST)
	var opened: bool = false
	var n: int = 0
	while n < 20 * 900 and tool.waiting:
		p.tick()
		opened = opened or r.state == Ride.State.OPEN
		if n % 10 == 0:
			rig.advance(16)
		n += 1
	rig.advance(16)
	assert_false(tool.waiting, "the ghost came after %d ticks" % n)
	assert_ne(r.state, Ride.State.OPEN, "closed again, not left open")
	assert_false(r.needs_test, "it passed its test")
	assert_false(str(tool.info()["text"]).begins_with("Close"), str(tool.info()["text"]))
	# Leaving without a move: it opens again, as the player had set it.
	host.close_tool()
	assert_eq(r.state, Ride.State.OPEN, "open again after Cancel")


## Review round 41, M1 and L1: a join that builds and pays and still leaves
## the ride unjoined is taken back with the move. Cash, the park and the undo
## stack are as before, the oldest step of a full stack too.
func test_a_join_that_leaves_the_ride_unjoined_keeps_nothing() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined(p, HOPPER)
	if r == null:
		fail("joined")
		return
	var leaky: ToolHost = LeakyHost.new()
	leaky.setup(p, rig.view)
	leaky.set_free_view(Rect2(0, 0, 640, 640))
	rig.host.free()
	rig.host = leaky
	# A free tile for the stray path.
	var found: bool = false
	for y: int in range(2, p.world.height - 2):
		for x: int in range(2, p.world.width - 2):
			if not found and p.check(WorldArea.path_place([[x, y, p.world.tile_low(Vector2i(x, y)), -1]], PathNode.KIND_PATH, "paved")).ok:
				leaky.set("stray", Vector2i(x, y))
				found = true
	assert_true(found, "a tile for the stray path")
	# A place the ride can move to.
	var at: Array[int] = RideMove.place_of(r)
	var move: Dictionary = {}
	for d: Vector2i in SPOTS:
		var c: Dictionary = RideMove.ride_move(r.id, at[0] + d.x, at[1] + d.y, at[2], at[3])
		if (RideMove.plan_move(p, c)["result"] as CommandResult).ok:
			move = c
			break
	if move.is_empty():
		fail("no place to move to")
		return
	for i: int in ToolHost.UNDO_LIMIT:
		leaky._push_undo("old %d" % i, 0, [] as Array[Dictionary], 0)
	var labels: Array = []
	for e: Dictionary in leaky._undo:
		labels.append(e["label"])
	var cash: int = p.finance.cash
	var hash0: String = _state(p)
	var out: Dictionary = leaky.run_joined(move, "Move", r.id, 100)
	assert_true(bool(out["back"]), "taken back")
	assert_false(bool(out["joined"]))
	assert_eq(RideMove.place_of(r), at, "the ride where it was")
	assert_eq(p.finance.cash, cash, "no money spent")
	assert_eq(_state(p), hash0, "the park as before")
	var now: Array = []
	for e: Dictionary in leaky._undo:
		now.append(e["label"])
	assert_eq(now, labels, "the undo stack as before, the oldest step too")


## Review round 41, L3: a move dearer at the tap than the check the button
## showed keeps nothing.
func test_a_dearer_move_at_the_tap_keeps_nothing() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var r: Ride = _joined(p, HOPPER)
	if r == null:
		fail("joined")
		return
	p.execute(RideArea.ride_open(r.id))
	p.execute(RideArea.ride_close(r.id))
	var at: Array[int] = RideMove.place_of(r)
	for d: Vector2i in SPOTS:
		var c: Dictionary = RideMove.ride_move(r.id, at[0] + d.x, at[1] + d.y, at[2], at[3])
		var res: CommandResult = RideMove.plan_move(p, c)["result"]
		if not res.ok or res.cost - res.refund < 0:
			continue
		var cash: int = p.finance.cash
		var steps: int = rig.host.undo_count()
		var out: Dictionary = rig.host.run_joined(c, "Move", r.id, ToolHost.JOIN_UNKNOWN, res.cost - res.refund - 1)
		assert_true(bool(out["dearer"]) and bool(out["back"]))
		assert_eq(RideMove.place_of(r), at)
		assert_eq(p.finance.cash, cash)
		assert_eq(rig.host.undo_count(), steps)
		return
	fail("no place")


## The park's save as a hash, less what any build and its undo move on (a
## path laid and taken up again moves them too): the list of recent payments,
## the count of payments in the month, the path counters, the rides' track
## versions and their worked out links.
static func _state(p: Park) -> String:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	(d["finance"] as Dictionary).erase("recent")
	for month: Variant in (d["finance"] as Dictionary).get("months", []):
		if month is Dictionary:
			(month as Dictionary).erase("cnt")
	for ride: Variant in (d["rides"] as Dictionary).get("rides", []):
		if ride is Dictionary:
			(ride as Dictionary).erase("links")
			if (ride as Dictionary).get("track") is Dictionary:
				((ride as Dictionary)["track"] as Dictionary).erase("version")
	((d["world"] as Dictionary)["paths"] as Dictionary).erase("next_id")
	((d["world"] as Dictionary)["paths"] as Dictionary).erase("version")
	return JSON.stringify(d, "", true, true).sha256_text()



## Review round 45: the design's own price fell between the look and the tap
## (here the shown price is raised by hand to stand in for it). The lower
## price said after is what left the cash, nothing worked out from the button.
func test_a_lower_price_is_what_the_cash_paid() -> void:
	var p: Park = Setup.new_park(5, Setup.SANDBOX)
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var gate: Vector2 = (Vector2(p.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
	host.set_free_view(Rect2(gate - Vector2(320.0, 600.0), Vector2(640.0, 640.0)))
	host.start_design(p.defs.designs[HOPPER])
	var design: DesignTool = host.designing
	design.auto = true
	design.finish_search()
	design.finish_look()
	if not bool(design.info()["can_confirm"]):
		fail("no spot: %s" % design.info()["text"])
		return
	design.result().cost += 5000
	var shown: int = design.price_shown()
	var cash: int = p.finance.cash
	design.confirm()
	if design.placed_id == 0:
		fail("not placed: %s" % design.info()["text"])
		return
	var spent: int = cash - p.finance.cash
	assert_true(spent < shown, "paid %d, less than the %d shown" % [spent, shown])
	assert_true(bool(host.last_placed.get("lower", false)))
	assert_eq(int(host.last_placed.get("spent", 0)), spent, "the line names what left the cash")


## Review round 46: the lower price line when nothing was paid, and when money
## came back (a move to shorter supports). Through the words, because a real
## move needs both a refund and a cheaper join than shown to reach them.
func test_the_lower_price_line_for_nothing_and_money_back() -> void:
	assert_eq(DesignTool.less_words(46300), "It cost $463, less than shown.")
	assert_eq(DesignTool.less_words(0), "It cost nothing.")
	assert_eq(DesignTool.less_words(-4000), "You got $40 back.")
