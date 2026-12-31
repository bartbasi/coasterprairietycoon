# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## One tap joins a ride to the paths in the layouts a player made on a phone,
## built here by hand (RideLink.plan): stray queue pieces in front of the
## gates, a path that stops short of the park, gates not placed at all. When
## there is really no way, the plan says why and where.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## Runs a plan's commands. Returns the first refusal, or "".
func _build(p: Park, made: Dictionary) -> String:
	for c: Dictionary in made["commands"]:
		var r: CommandResult = p.execute(c)
		if not r.ok:
			return "%s: %s" % [c.get("type", ""), r.error]
	return ""


func _cups_layout(p: Park) -> Ride:
	var w: World = p.world
	var placed: CommandResult = p.execute(RideArea.ride_place("spinning_cups", 5, 4, 0))
	assert_true(placed.ok, "cups placed")
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	assert_true(p.execute(RideArea.ride_gate(ride.id, "entrance", 6, 7, 2)).ok, "entrance placed")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "exit", 5, 7, 2)).ok, "exit placed")
	# A queue bent round in front of both gates, one piece on the exit's step.
	var queue: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in [Vector2i(7, 7), Vector2i(7, 8), Vector2i(6, 8), Vector2i(5, 8)]:
		queue.append(w.add_path(t, 0, -1, PathNode.KIND_QUEUE, "paved").id)
	w.link_paths(queue)
	# A path that heads for the park and stops two tiles short.
	var loose: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in [Vector2i(7, 9), Vector2i(7, 10), Vector2i(7, 11), Vector2i(8, 11), Vector2i(8, 12)]:
		loose.append(w.add_path(t, 0, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(loose)
	return ride


func test_stray_queue_on_the_exit_step_is_laid_again() -> void:
	var p: Park = Fixture.make_park(31)
	var ride: Ride = _cups_layout(p)
	assert_ne(RideLink.problem(p, ride), "", "not joined at the start")
	var made: Dictionary = RideLink.plan(p, ride.id)
	assert_true(bool(made["ok"]), "plan: %s" % made["text"])
	assert_true(int(made["replaced"]) > 0, "it takes up pieces that led nowhere")
	assert_true(str(made["note"]).contains("led nowhere"), "the card says so: %s" % made["note"])
	var cash: int = p.finance.cash
	assert_eq(_build(p, made), "", "every command runs")
	assert_eq(cash - p.finance.cash, int(made["cost"]), "the price shown is the price paid, the pieces laid again too")
	assert_eq(RideLink.problem(p, ride), "", "joined after one tap")
	assert_true(p.execute(RideArea.ride_open(ride.id)).ok, "it opens")


## Review L3: when the connect took up pieces the player paid for, the Undo
## tooltip names what the undo really brings back, the same as the notice.
func test_the_undo_tooltip_names_what_comes_back() -> void:
	var p: Park = Fixture.make_park(31)
	var ride: Ride = _cups_layout(p)
	for id: int in p.world.paths.ids:
		p.world.paths.node(id).paid = 1000
	var rig: Variant = load("res://tests/tools/fakes/rig.gd").new(p)
	var host: ToolHost = rig.host
	var plan: Dictionary = host.plan_connect(ride.id)
	assert_true(int(plan["replaced"]) > 0, "it takes up paid pieces")
	assert_eq(host.connect_ride(ride.id, plan), "")
	var cost: int = int(plan["cost"])
	p.finance.add(p, "L01", -89800 - p.finance.cash)
	assert_eq(host.undo_text(), "Undo: %s queue and exit path (refund %s)" % [ride.name, ToolText.money(cost)])
	host.undo()
	assert_eq(rig.notices[rig.notices.size() - 1], "Undone: %s queue and exit path. Refunded %s." % [ride.name, ToolText.money(cost)])
	assert_eq(p.finance.cash, -89800 + cost)
	rig.free_all()


func test_its_own_queue_over_the_exit_step_is_laid_again_without_moving_a_gate() -> void:
	var p: Park = Fixture.make_park(36)
	var w: World = p.world
	var placed: CommandResult = p.execute(RideArea.ride_place("spinning_cups", 5, 4, 0))
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	assert_true(p.execute(RideArea.ride_gate(ride.id, "entrance", 6, 7, 2)).ok, "entrance placed")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "exit", 5, 7, 2)).ok, "exit placed")
	var line: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in [Vector2i(6, 8), Vector2i(5, 8), Vector2i(5, 9)]:
		line.append(w.add_path(t, 0, -1, PathNode.KIND_QUEUE, "paved").id)
	w.link_paths(line)
	assert_true((p.rides.find_links(p, ride)["queue"] as PackedInt32Array).has(line[1]), "the line runs over the exit's step")
	var made: Dictionary = RideLink.plan(p, ride.id)
	assert_true(bool(made["ok"]), "plan: %s" % made["text"])
	assert_false(str(made["note"]).contains("Moves"), "no gate moves: %s" % made["note"])
	assert_eq(_build(p, made), "", "every command runs")
	assert_eq(RideLink.problem(p, ride), "", "joined after one tap")
	assert_true(p.execute(RideArea.ride_open(ride.id)).ok, "it opens")


func test_a_ride_with_no_gates_gets_both_placed() -> void:
	var p: Park = Fixture.make_park(32)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 15, 4, 0))
	assert_true(placed.ok, "carousel placed")
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	assert_eq(ToolText.connect_label(p, ride), "Place entrance and exit, connect, open", "the button says what one tap does")
	var cash: int = p.finance.cash
	var made: Dictionary = RideLink.plan(p, ride.id)
	assert_true(bool(made["ok"]), "plan: %s" % made["text"])
	assert_true(str(made["note"]).contains("Places the entrance and the exit"), "the card says so: %s" % made["note"])
	assert_eq(_build(p, made), "", "every command runs")
	assert_true(ride.entrance.x >= 0 and ride.exit.x >= 0, "both gates stand")
	assert_eq(RideLink.problem(p, ride), "", "joined after one tap")
	assert_eq(cash - p.finance.cash, int(made["cost"]), "the price shown is the price paid")
	assert_eq(ToolText.connect_label(p, ride), "Connect and open", "both gates stand now")
	assert_true(p.execute(RideArea.ride_open(ride.id)).ok, "it opens")


func test_a_closed_ride_with_a_boxed_in_exit_moves_it() -> void:
	var p: Park = Fixture.make_park(33)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 15, 4, 0))
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	assert_true(p.execute(RideArea.ride_gate(ride.id, "entrance", 18, 5, 1)).ok, "entrance placed")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "exit", 15, 7, 2)).ok, "exit placed")
	_box_in(p, Vector2i(15, 8))
	var made: Dictionary = RideLink.plan(p, ride.id)
	assert_true(bool(made["ok"]), "plan: %s" % made["text"])
	assert_true(str(made["note"]).contains("Moves the exit"), "the card says so: %s" % made["note"])
	assert_eq(_build(p, made), "", "every command runs")
	assert_eq(RideLink.problem(p, ride), "", "joined after one tap")


## Fix check H-a: a connect that moved a gate is undone whole in the red,
## the gate back where it was and the price back in the cash.
func test_a_connect_that_moved_a_gate_undoes_in_the_red() -> void:
	var p: Park = Fixture.make_park(33)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 15, 4, 0))
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	assert_true(p.execute(RideArea.ride_gate(ride.id, "entrance", 18, 5, 1)).ok, "entrance placed")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "exit", 15, 7, 2)).ok, "exit placed")
	_box_in(p, Vector2i(15, 8))
	var rig: Variant = load("res://tests/tools/fakes/rig.gd").new(p)
	var host: ToolHost = rig.host
	var plan: Dictionary = host.plan_connect(ride.id)
	var paths: int = p.world.paths.ids.size()
	assert_eq(host.connect_ride(ride.id, plan), "", "joined")
	assert_ne(ride.exit, Vector2i(15, 7), "the exit moved")
	p.finance.add(p, "L01", -89800 - p.finance.cash)
	host.undo()
	assert_eq(ride.exit, Vector2i(15, 7), "the exit is back: %s" % rig.notices[rig.notices.size() - 1])
	assert_eq(ride.exit_dir, 2)
	assert_eq(p.world.paths.ids.size(), paths, "the new paths are gone")
	assert_eq(p.finance.cash, -89800 + int(plan["cost"]), "the price is back")
	assert_false(host.can_undo())
	rig.free_all()


func test_an_open_ride_with_a_boxed_in_exit_says_where_and_why() -> void:
	var p: Park = Fixture.make_park(34)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 15, 4, 0))
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	assert_true(p.execute(RideArea.ride_gate(ride.id, "entrance", 18, 5, 1)).ok, "entrance placed")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "exit", 15, 7, 2)).ok, "exit placed")
	_box_in(p, Vector2i(15, 8))
	ride.state = Ride.State.OPEN
	var made: Dictionary = RideLink.plan(p, ride.id)
	assert_false(bool(made["ok"]), "no way while it runs")
	assert_true(str(made["text"]).contains("exit"), "names the exit: %s" % made["text"])
	assert_eq(made["spot"], Vector2i(15, 8), "the view goes to the exit's step")
	assert_eq((made["commands"] as Array).size(), 0, "nothing to run")


## Trees on every side of a gate's step but the gate.
func _box_in(p: Park, step: Vector2i) -> void:
	for t: Vector2i in [step + Vector2i(-1, 0), step + Vector2i(1, 0), step + Vector2i(0, 1)]:
		p.world.add_scenery("tree_test", t, 1, 0, 0, 12, 0, 0, 0, false)


func test_the_same_park_plans_the_same_way() -> void:
	var a: Park = Fixture.make_park(35)
	var b: Park = Fixture.make_park(35)
	var ra: Ride = _cups_layout(a)
	var rb: Ride = _cups_layout(b)
	assert_eq(JSON.stringify(RideLink.plan(a, ra.id)["commands"]), JSON.stringify(RideLink.plan(b, rb.id)["commands"]), "same commands")


## A park where the queue and the exit path fit side by side only when they
## are planned together. Below the ride's two gates one lane runs down the
## middle to the park's path, and a longer lane runs down each side. Each way
## on its own takes the middle lane; together, one of them goes round.
func test_the_queue_and_the_exit_are_planned_together() -> void:
	var p: Park = Park.new(Fixture.library(), 41)
	var w: World = p.world
	w.setup(20, 20, 4)
	w.set_owned_rect(Rect2i(0, 0, 20, 20), true)
	p.finance.add(p, "L01", 5000000)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 8, 2, 0))
	assert_true(placed.ok, "carousel placed")
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	var lo: Vector2i = Vector2i(99, 99)
	var hi: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in ride.body_tiles():
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	assert_eq(hi - lo, Vector2i(2, 2), "a body of three by three")
	var mid: int = lo.x + 1
	var row: int = hi.y + 2
	assert_true(p.execute(RideArea.ride_gate(ride.id, "entrance", lo.x, hi.y + 1, 2)).ok, "entrance placed")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "exit", hi.x, hi.y + 1, 2)).ok, "exit placed")
	# Trees: four rows below the steps, all but the middle lane and the two
	# side lanes, and a wall beyond the side lanes.
	for y: int in range(row + 2, row + 6):
		for x: int in range(lo.x - 3, hi.x + 4):
			if x != mid and x != lo.x - 2 and x != hi.x + 2:
				w.add_scenery("tree_test", Vector2i(x, y), 1, 0, 4, 16, 0, 0, 0, false)
	for y: int in range(row - 1, row + 2):
		for x: int in [lo.x - 3, hi.x + 3]:
			w.add_scenery("tree_test", Vector2i(x, y), 1, 0, 4, 16, 0, 0, 0, false)
	# The park's path along the bottom of the lanes, then down to the gate.
	var line: PackedInt32Array = PackedInt32Array()
	for x: int in range(lo.x - 2, hi.x + 3):
		line.append(w.add_path(Vector2i(x, row + 6), 4, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(line)
	var down: PackedInt32Array = PackedInt32Array([line[2]])
	for y: int in range(row + 7, 20):
		down.append(w.add_path(Vector2i(lo.x, y), 4, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(down)
	w.gate_node = down[down.size() - 1]
	w.gate_tile = Vector2i(lo.x, 19)
	w.gate_dir = 2
	var made: Dictionary = RideLink.plan(p, ride.id)
	assert_true(bool(made["ok"]), "plan: %s" % made["text"])
	for c: Dictionary in made["commands"]:
		assert_ne(str(c.get("type", "")), "ride_gate", "the gates stay where they are")
	var queue: Array = made["queue"]
	var exit: Array = made["exit"]
	var middle: int = 0
	for way: Array in [queue, exit]:
		for piece: Array in way:
			if int(piece[0]) == mid and int(piece[1]) == row + 3:
				middle += 1
	assert_eq(middle, 1, "one of them takes the middle lane, the other goes round")
	assert_eq(_build(p, made), "", "every command runs")
	assert_eq(RideLink.problem(p, ride), "", "joined after one tap")
	assert_true(p.execute(RideArea.ride_open(ride.id)).ok, "it opens")


## A park for the path the player is still laying: the ride at the top with
## its gates facing south, the park's path along row 14, and a line of loose
## path pieces along row 11 from the west edge to column last.
func _laying_park(last: int) -> Array:
	var p: Park = Park.new(Fixture.library(), 43)
	var w: World = p.world
	w.setup(20, 20, 4)
	w.set_owned_rect(Rect2i(0, 0, 20, 20), true)
	p.finance.add(p, "L01", 5000000)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 8, 3, 0))
	var ride: Ride = p.rides.ride(int(placed.data["id"]))
	var lo: Vector2i = Vector2i(99, 99)
	var hi: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in ride.body_tiles():
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	assert_true(hi.y + 2 < 11, "the gates' steps are above the line")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "entrance", lo.x, hi.y + 1, 2)).ok, "entrance placed")
	assert_true(p.execute(RideArea.ride_gate(ride.id, "exit", hi.x, hi.y + 1, 2)).ok, "exit placed")
	var home: PackedInt32Array = PackedInt32Array()
	for x: int in range(2, 18):
		home.append(w.add_path(Vector2i(x, 14), 4, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(home)
	var down: PackedInt32Array = PackedInt32Array([home[8]])
	for y: int in range(15, 20):
		down.append(w.add_path(Vector2i(10, y), 4, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(down)
	w.gate_node = down[down.size() - 1]
	w.gate_tile = Vector2i(10, 19)
	w.gate_dir = 2
	var line: PackedInt32Array = PackedInt32Array()
	for x: int in range(0, last + 1):
		line.append(w.add_path(Vector2i(x, 11), 4, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(line)
	return [p, ride, line]


## Review L2: a path that doesn't reach the park gate yet is left whole when
## there is another way, and only taken up, with a word on the card, when
## there is none.
func test_a_path_still_being_laid_is_not_cut_for_the_queue() -> void:
	var made_park: Array = _laying_park(15)
	var p: Park = made_park[0]
	var ride: Ride = made_park[1]
	var line: PackedInt32Array = made_park[2]
	var made: Dictionary = RideLink.plan(p, ride.id)
	assert_true(bool(made["ok"]), "plan: %s" % made["text"])
	assert_false(str(made["note"]).contains("reach the park gate yet"), "nothing to say: %s" % made["note"])
	assert_eq(_build(p, made), "", "every command runs")
	for id: int in line:
		assert_not_null(p.world.paths.node(id), "the line the player is laying stays whole")
	assert_eq(RideLink.problem(p, ride), "", "joined after one tap")
	# Across the whole park, the queue has to cross it.
	var walled: Array = _laying_park(19)
	var p2: Park = walled[0]
	var ride2: Ride = walled[1]
	var line2: PackedInt32Array = walled[2]
	var cut: Dictionary = RideLink.plan(p2, ride2.id)
	assert_true(bool(cut["ok"]), "plan: %s" % cut["text"])
	assert_true(str(cut["note"]).contains("of a path that doesn't reach the park gate yet"), "the card says so: %s" % cut["note"])
	assert_eq(_build(p2, cut), "", "every command runs")
	var gone: int = 0
	for id: int in line2:
		if p2.world.paths.node(id) == null:
			gone += 1
	assert_true(gone >= 1 and gone <= 2, "only where the queue crosses: %d" % gone)
	assert_eq(RideLink.problem(p2, ride2), "", "joined after one tap")
