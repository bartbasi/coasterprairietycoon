# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Undo of a batch (review 2026-12-24 fix check, H-a). An undo is not a
## purchase: one that brings money back works below zero too, and one that
## costs money is checked once, for its sum. A step refused part way through
## an undo, or through a batch, is rolled back so the park is as it was:
## every undo command has an inverse of its own.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const SIZE: int = 40
const RED: int = -89800


## A park whose execute refuses one chosen call, counted from 1, and can
## hand back one result with its inverse left out.
class Flaky:
	extends Park
	var calls: int = 0
	var fail_at: int = 0
	var strip_at: int = 0

	func _init(library: DefLibrary, seed_value: int) -> void:
		super(library, seed_value)

	func execute(command: Dictionary) -> CommandResult:
		calls += 1
		if fail_at > 0 and calls == fail_at:
			return CommandResult.failure("blocked", {"tile": Vector2i(0, 0)})
		var r: CommandResult = super(command)
		if strip_at > 0 and calls == strip_at:
			r.inverse = []
		return r


var rig: Variant
var park: Flaky
var _tip: String = ""
var host: ToolHost


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


## A flat park with a path line, a tree, a closed carousel without gates,
## and land for sale along the south edge.
func _park() -> void:
	park = Flaky.new(Fx.library(), 11)
	park.world.setup(SIZE, SIZE, 0)
	park.world.set_owned_rect(Rect2i(0, 0, SIZE, SIZE - 5), true)
	park.world.set_sale_rect(Rect2i(0, SIZE - 5, SIZE, 5), 2000)
	park.finance.opening_cash = 100000000
	park.finance.add(park, "L01", 100000000)
	var ids: PackedInt32Array = PackedInt32Array()
	for x: int in range(2, 11):
		var n: PathNode = park.world.add_path(Vector2i(x, 20), 0, -1, PathNode.KIND_PATH, "paved")
		n.paid = 1200
		ids.append(n.id)
	park.world.link_paths(ids)
	assert_true(park.execute(WorldArea.scenery_place("tree_oak", 15, 15, 0)).ok, "the tree")
	assert_true(park.execute(RideArea.ride_place("carousel", 15, 5, 0)).ok, "the carousel")
	rig = Rig.new(park)
	host = rig.host


## The first two free spots beside a ride's body where a gate fits now.
func _gate_spots(r: Ride) -> Array:
	var out: Array = []
	var body: Array[Vector2i] = r.body_tiles()
	for t: Vector2i in body:
		for d: int in 4:
			var at: Vector2i = t + World.DIRS[d]
			if body.has(at) or out.size() >= 2:
				continue
			var taken: bool = false
			for o: Array in out:
				if (o[0] as Vector2i).distance_squared_to(at) <= 2:
					taken = true
			if not taken and park.check(RideArea.ride_gate(r.id, "entrance", at.x, at.y, d)).ok:
				out.append([at, d])
	return out


## One batch with every kind of undoable change in it.
func _batch() -> Array[Dictionary]:
	var tree: int = park.world.scenery_ids[0]
	var carousel: Ride = park.rides.ride(park.rides.ids[0])
	var spots: Array = _gate_spots(carousel)
	assert_eq(spots.size(), 2, "two gate spots")
	var node: int = park.world.paths.nodes_at(Vector2i(3, 20))[0].id
	var list: Array[Dictionary] = [
		WorldArea.scenery_remove(tree),
		WorldArea.path_place([[9, 20, 0, -1], [10, 20, 0, -1], [10, 21, 0, -1], [10, 22, 0, -1]], PathNode.KIND_QUEUE, "paved"),
		WorldArea.item_place(node, 0, "bench"),
		LandArea.paint(Rect2i(20, 2, 3, 3), 2),
		LandArea.raise(Rect2i(25, 25, 2, 2), 1),
		LandArea.buy([Vector2i(1, SIZE - 4), Vector2i(2, SIZE - 4)] as Array[Vector2i]),
		RideArea.ride_place("carousel", 28, 5, 0),
		RideArea.ride_gate(carousel.id, "entrance", spots[0][0].x, spots[0][0].y, spots[0][1]),
		RideArea.ride_gate(carousel.id, "exit", spots[1][0].x, spots[1][0].y, spots[1][1]),
		RideArea.stall_place("burger_stall", 32, 12, 0),
		WorldArea.scenery_place("tree_oak", 32, 30, 0),
	]
	return list


## Everything the batch touches, ids left out, with the cash and the ledger
## lines it books to.
func _content(with_cash: bool = true) -> String:
	var w: World = park.world
	var g: PathGraph = w.paths
	var lines: PackedStringArray = PackedStringArray()
	for id: int in g.ids:
		var n: PathNode = g.node(id)
		var links: String = ""
		for dir: int in 4:
			links += "1" if g.node(n.links[dir]) != null else "0"
		lines.append("path %s %d %d %d %s %s %s %d" % [n.tile, n.z, n.slope, n.kind, n.style, links, ",".join(n.items), n.paid])
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		lines.append("ride %s %s %d %s %d %s %d %d" % [r.def.id, r.tile, r.state, r.entrance, r.entrance_dir, r.exit, r.exit_dir, r.paid])
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.by_id[id]
		lines.append("stall %s %s" % [s.def.id, s.tile])
	for id: int in w.scenery_ids:
		var e: Dictionary = w.scenery[id]
		lines.append("scenery %s %s %d" % [e.get("def", ""), e.get("tile", Vector2i(-1, -1)), int(e.get("paid", 0))])
	var corners: PackedInt32Array = PackedInt32Array()
	for y: int in SIZE + 1:
		for x: int in SIZE + 1:
			corners.append(w.corner(x, y))
	lines.append("corners %d" % hash(corners))
	lines.append("paint %d" % hash(w.paint))
	lines.append("owned %d" % hash(w.owned))
	if with_cash:
		lines.append("cash %d" % park.finance.cash)
		for cat: String in ["L16", "L20", "L21", "L22", "L23", "L24"]:
			lines.append("%s %d" % [cat, park.finance.life_total(cat)])
	lines.sort()
	return "\n".join(lines)


func _diff(a: String, b: String) -> String:
	var la: PackedStringArray = a.split("\n")
	var lb: PackedStringArray = b.split("\n")
	var out: PackedStringArray = PackedStringArray()
	for line: String in la:
		if not lb.has(line):
			out.append("- " + line)
	for line: String in lb:
		if not la.has(line):
			out.append("+ " + line)
	return " | ".join(out)


## Moves the cash to an amount, booked as a loan line so the ledger lines
## the batch uses stay as they were. Returns the shift.
func _set_cash(cents: int) -> int:
	var shift: int = cents - park.finance.cash
	park.finance.add(park, "L01", shift)
	return shift


func _last_notice() -> String:
	return rig.notices[rig.notices.size() - 1] if not (rig.notices as PackedStringArray).is_empty() else ""


func test_the_batch_builds_and_undoes_whole() -> void:
	_park()
	var before: String = _content()
	assert_true(host.run_many(_batch(), "Everything"), _last_notice())
	assert_ne(_content(), before)
	host.undo()
	assert_eq(_diff(before, _content()), "", "undo puts it all back: %s" % _last_notice())
	assert_false(host.can_undo())


## Below zero, an undo that brings money back still works, whole.
func test_every_kind_of_batch_undoes_in_the_red() -> void:
	_park()
	var before: String = _content(false)
	var cash_before: int = park.finance.cash
	assert_true(host.run_many(_batch(), "Everything"), _last_notice())
	var net: int = cash_before - park.finance.cash
	assert_true(net > 0, "the batch cost money")
	# Deep enough that the refunds of the first steps leave it below zero
	# when the steps that charge come.
	_set_cash(RED - net)
	_tip = host.undo_text()
	host.undo()
	assert_eq(_diff(before, _content(false)), "", "undo in the red puts it all back: %s" % _last_notice())
	assert_eq(park.finance.cash, RED, "and brings back what it cost")
	assert_eq(_tip, "Undo: Everything (refund %s)" % ToolText.money(net), "the tooltip said the same before")
	assert_eq(_last_notice(), "Undone: Everything. Refunded %s." % ToolText.money(net), "the notice says what came back in all")
	assert_false(host.can_undo())


## Each kind on its own, in the red.
func test_each_kind_alone_undoes_in_the_red() -> void:
	for i: int in 11:
		after_each()
		_park()
		var one: Array[Dictionary] = [_batch()[i]]
		var before: String = _content(false)
		var cash_before: int = park.finance.cash
		assert_true(host.run_many(one, "One"), "step %d: %s" % [i, _last_notice()])
		var net: int = cash_before - park.finance.cash
		_set_cash(RED)
		host.undo()
		if net >= 0:
			assert_eq(_diff(before, _content(false)), "", "step %d back: %s" % [i, _last_notice()])
			assert_eq(park.finance.cash, RED + net, "step %d cash" % i)
		else:
			# A demolish: its undo costs money, so it waits for the cash.
			assert_true(_last_notice().begins_with("Can't undo: Undoing it costs"), _last_notice())
			assert_true(host.can_undo(), "kept for later")


## The undo of a demolish costs what the demolish paid back: checked once,
## for the sum, and never half done.
func test_the_undo_of_a_demolish_waits_for_the_cash() -> void:
	_park()
	var tree: int = park.world.scenery_ids[0]
	var before: String = _content(false)
	var cash_before: int = park.finance.cash
	assert_true(host.run_many([WorldArea.scenery_remove(tree)] as Array[Dictionary], "Tree"))
	var refund: int = park.finance.cash - cash_before
	assert_true(refund > 0)
	_set_cash(refund - 1)
	var held: String = _content()
	host.undo()
	assert_eq(_last_notice(), "Can't undo: Undoing it costs %s. You have %s." % [ToolText.money(refund), ToolText.money(refund - 1)])
	assert_eq(_content(), held, "nothing ran")
	assert_true(host.can_undo())
	_set_cash(refund)
	host.undo()
	assert_eq(_diff(before, _content(false)), "", "back with the cash: %s" % _last_notice())
	assert_eq(park.finance.cash, 0)


## A refusal at any step of an undo is rolled back: the park is as before the
## tap on Undo, the entry stays, and the next Undo works. In the red too.
func test_a_refusal_at_any_step_of_an_undo_puts_it_all_back() -> void:
	_park()
	var steps: int = 0
	assert_true(host.run_many(_batch(), "Everything"))
	steps = (host._undo[host._undo.size() - 1]["inverse"] as Array).size()
	assert_true(steps >= 10, "many steps: %d" % steps)
	for k: int in range(1, steps + 1):
		after_each()
		_park()
		var before: String = _content(false)
		var cash_before: int = park.finance.cash
		host.run_many(_batch(), "Everything")
		var net: int = cash_before - park.finance.cash
		_set_cash(RED - net)
		var built: String = _content()
		park.fail_at = park.calls + k
		host.undo()
		assert_eq(_diff(built, _content()), "", "refused at step %d of %d, all put back: %s" % [k, steps, _last_notice()])
		assert_true(host.can_undo(), "step %d: the entry stays" % k)
		park.fail_at = 0
		host.undo()
		assert_eq(_diff(before, _content(false)), "", "step %d: the next Undo works" % k)
		assert_eq(park.finance.cash, RED, "step %d: cash" % k)


## A refusal at any step of a batch builds nothing and leaves no entry.
func test_a_refusal_at_any_step_of_a_batch_builds_nothing() -> void:
	for k: int in range(1, 12):
		after_each()
		_park()
		var before: String = _content()
		var list: Array[Dictionary] = _batch()
		park.fail_at = park.calls + k
		assert_false(host.run_many(list, "Everything"), "step %d" % k)
		assert_eq(_diff(before, _content()), "", "refused at step %d, nothing left: %s" % [k, _last_notice()])
		assert_false(host.can_undo(), "step %d: no entry" % k)


## Money coming back is never refused for want of cash. A free build still
## is, below zero (DESIGN 13), but not a free undo.
func test_money_back_is_fine_below_zero() -> void:
	_park()
	_set_cash(RED)
	assert_true(park.finance.can_pay(-500))
	assert_false(park.finance.can_pay(0))
	assert_false(park.finance.can_pay(1))
	# One of the map's own trees: taking it up refunds nothing, so putting
	# it back charges nothing, and that free undo works below zero.
	var tree: int = park.world.add_scenery("tree_oak", Vector2i(30, 30), 1, 0, 0, 8, 4, 4000, 0, true)
	var removed: CommandResult = park.execute(WorldArea.scenery_remove(tree))
	assert_eq(removed.refund, 0)
	var restore: Dictionary = removed.inverse[0]
	assert_eq(int(restore["charge"]), 0)
	assert_true(park.check(restore).ok, "an undo with nothing to charge: %s" % park.check(restore).error)


## A roll back that can't put a step back says so and drops the entry, so
## Undo never claims a whole park it does not have.
func test_a_roll_back_that_is_not_whole_says_so() -> void:
	_park()
	host.run_many(_batch(), "Everything")
	park.strip_at = park.calls + 1
	park.fail_at = park.calls + 3
	host.undo()
	park.fail_at = 0
	assert_true(_last_notice().begins_with("Can't undo Everything: "), _last_notice())
	assert_true(_last_notice().contains(ToolHost.PART_LEFT), _last_notice())
	assert_false(host.can_undo(), "the entry is dropped")


## Review L1: a restore never charges less than taking the same thing up
## again would refund now, and its day is never after today, so putting back
## and taking up never makes money.
func test_a_restore_never_charges_less_than_a_removal_refunds() -> void:
	_park()
	var path: Dictionary = {"type": "path_restore", "charge": 0, "pieces": [{"id": 900, "x": 30, "y": 20, "z": 0, "slope": -1,
		"kind": PathNode.KIND_PATH, "style": "paved", "paid": 999999, "day": 99999999}]}
	assert_eq(park.check(path).error, "bad_value", "a path piece for nothing")
	path["charge"] = 1200
	var before: int = park.finance.cash
	assert_true(park.execute(path).ok)
	assert_true(park.world.paths.node(900).built_day <= WorldArea._today(park), "the day is not in the future")
	park.execute(WorldArea.path_remove([900]))
	assert_eq(park.finance.cash, before, "no money from nothing")
	var node: int = park.world.paths.nodes_at(Vector2i(3, 20))[0].id
	var item: Dictionary = {"type": "item_restore", "node": node, "edge": 0, "def": "bench", "paid": 6000, "day": 99999999, "charge": 0}
	assert_eq(park.check(item).error, "bad_value", "a bench for nothing")
	var tree: Dictionary = {"type": "scenery_restore", "id": 901, "def": "tree_oak", "x": 30, "y": 25, "rot": 0, "paid": 4000, "day": 99999999, "charge": 0}
	assert_eq(park.check(tree).error, "bad_value", "a tree for nothing")
	tree["scen"] = true
	assert_true(park.check(tree).ok, "a map tree is free: %s" % park.check(tree).error)
