# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Review round 51, M1: the long search for a way never runs in one frame from a
## tap or a tool. The queue tool's ghost takes its parts from the whole ride's kept
## plan (no plan of its own for a station), a move or a Place whose plan still looks
## leaves the join to the Connect card, and Connect with a plan shown uses the kept
## one. ToolHost.plain_asks counts every plan asked for whole in one call.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ground: GDScript = preload("res://tests/tools/test_ride_link_ground.gd")
const Far: GDScript = preload("res://tests/tools/test_ride_link_far.gd")
const SPOTS: Array[Vector2i] = [
	Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -4), Vector2i(0, 4), Vector2i(-6, -3), Vector2i(6, -3),
	Vector2i(-8, 2), Vector2i(8, 2), Vector2i(-3, -7), Vector2i(3, -7),
]

var rig: Variant
var p: Park
var r: Ride


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null
	RideLink.forget()


func _start() -> bool:
	var made: Array = Ground.new()._hill(Vector2i(20, 28), 1)
	if made.is_empty():
		fail("the hill start")
		return false
	p = made[0]
	r = made[1]
	rig = Rig.new(p)
	return true


## Frames until the look for the ride ends.
func _until_done() -> int:
	var frames: int = 0
	while RideLink.looking(p, r.id) and frames < 4000:
		rig.advance(1)
		frames += 1
	rig.advance(1)
	return frames


## Plans RideLink keeps for one station of ride_id (RideLink.plan), not the whole ride.
static func _station_plans(ride_id: int) -> int:
	var n: int = 0
	for entry: Array in RideLink._memo:
		var key: Array = entry[0]
		if key.size() > 4 and int(key[3]) == ride_id and int(key[4]) >= -1:
			n += 1
	return n


func test_the_queue_ghost_is_the_kept_plan_with_no_search_of_its_own() -> void:
	var far: Variant = Far.new()
	var fp: Park = far._meadow()
	var fr: Ride = far._coaster(fp, Vector2i(42, 20), 1, Far.COMET)
	if fr == null:
		fail("the coaster by the pond")
		return
	p = fp
	r = fr
	rig = Rig.new(fp)
	var host: ToolHost = rig.host
	host.start_path(true, "", fr.id)
	_until_done()
	var path: PathTool = host.path
	assert_true(path.offering(), str(path.info()["text"]))
	assert_eq(host.plain_asks, 0, "no plan asked for whole in one call")
	assert_eq(_station_plans(fr.id), 0, "no plan of a single station")
	assert_false(path.made_part("queue").is_empty())
	assert_false(path.made_part("queue_path").is_empty(), "the far way's path part, from the kept plan")
	# Each way is drawn on its own, and together they are every path piece Connect lays.
	var laid: int = 0
	for c: Dictionary in host.plan_connect(fr.id)["commands"]:
		if str(c.get("type", "")) == "path_place":
			laid += (c["tiles"] as Array).size()
	var drawn: int = 0
	for g: Array in rig.view.ghost_paths:
		drawn += (g[0] as Array).size()
	assert_eq(drawn, laid, "the ghost is what Connect lays")


## A move of the hill ride: the command, or {} when no place fits.
func _move() -> Dictionary:
	var at: Array[int] = RideMove.place_of(r)
	for d: Vector2i in SPOTS:
		var c: Dictionary = RideMove.ride_move(r.id, at[0] + d.x, at[1] + d.y, at[2], at[3])
		if (RideMove.plan_move(p, c)["result"] as CommandResult).ok:
			return c
	fail("no place to move to")
	return {}


func test_a_move_whose_plan_still_looks_is_joined_by_itself_in_the_same_undo_step() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var move: Dictionary = _move()
	if move.is_empty():
		return
	var at: Array[int] = RideMove.place_of(r)
	var steps: int = host._undo.size()
	var cash: int = p.finance.cash
	var out: Dictionary = host.run_joined(move, "Move", r.id, 100000000)
	assert_true(bool(out.get("looking", false)), "the plan looks after the move")
	assert_true(bool(out.get("pending", false)), "the join the button showed is promised")
	assert_false(bool(out["back"]), "the move is kept")
	assert_ne(RideMove.place_of(r), at, "moved")
	assert_true(host.joining(r.id))
	assert_eq(host.plain_asks, 0, "no plan asked for whole in the tap")
	_until_done()
	assert_false(host.joining(r.id))
	assert_true(RideLink.problem(p, r).is_empty(), "joined by itself: %s" % str(host.last_join))
	assert_true(bool(host.last_join["ok"]))
	assert_eq(host.join_counts["later"], 1)
	assert_eq(host._undo.size(), steps + 1, "the join is in the move's undo step")
	assert_eq(host.plain_asks, 0)
	host.undo()
	assert_eq(RideMove.place_of(r), at, "one undo: back where it was")
	assert_false(RideLink.problem(p, r).is_empty(), "and the join gone with it")
	assert_eq(p.finance.cash, cash, "and every cent back")


func test_an_undo_while_it_looks_drops_the_promised_join() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var move: Dictionary = _move()
	if move.is_empty():
		return
	var at: Array[int] = RideMove.place_of(r)
	host.run_joined(move, "Move", r.id, 100000000)
	assert_true(host.joining(r.id))
	host.undo()
	assert_false(host.joining(r.id), "dropped")
	assert_eq(RideMove.place_of(r), at)
	_until_done()
	assert_false(RideLink.problem(p, r).is_empty(), "nothing joined after the undo")


func test_a_join_dearer_than_the_button_is_asked_on_the_card() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var move: Dictionary = _move()
	if move.is_empty():
		return
	var res: CommandResult = RideMove.plan_move(p, move)["result"]
	# The button showed the move and a join of 1 cent.
	host.run_joined(move, "Move", r.id, 1, res.cost - res.refund)
	assert_true(host.joining(r.id))
	_until_done()
	assert_false(host.joining(r.id))
	assert_false(RideLink.problem(p, r).is_empty(), "not joined: it costs more than shown")
	assert_false(bool(host.last_join["ok"]))
	assert_eq(host.join_counts["asked"], 1)
	assert_true(bool(host.plan_connect(r.id)["ok"]), "the card has the price")


func test_with_no_join_price_shown_nothing_is_promised() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var move: Dictionary = _move()
	if move.is_empty():
		return
	host.run_joined(move, "Move", r.id, ToolHost.JOIN_NONE)
	assert_false(host.joining(r.id), "the button showed no join: the card asks")
	_until_done()
	assert_false(RideLink.problem(p, r).is_empty())


func test_the_queue_tool_on_that_ride_drops_the_promised_join() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var move: Dictionary = _move()
	if move.is_empty():
		return
	host.run_joined(move, "Move", r.id, 100000000)
	assert_true(host.joining(r.id))
	host.start_queue(r.id)
	assert_false(host.joining(r.id), "the player joins it by hand")


func test_connect_with_the_plan_shown_uses_the_kept_one() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	host.plan_connect(r.id)
	_until_done()
	var shown: Dictionary = host.plan_connect(r.id)
	assert_true(bool(shown["ok"]), str(shown["text"]))
	assert_eq(host.connect_ride(r.id, shown), "")
	assert_true(RideLink.problem(p, r).is_empty(), "joined")
	assert_eq(host.plain_asks, 0, "the kept plan, no search in the tap")


func test_connect_and_open_with_the_plan_shown_uses_the_kept_one() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	host.plan_connect(r.id)
	_until_done()
	assert_eq(host.connect_and_open(r.id, host.plan_connect(r.id)), "")
	assert_true(RideLink.problem(p, r).is_empty(), "joined")
	assert_eq(host.plain_asks, 0)


func test_connect_after_the_park_changed_builds_nothing_and_looks_again() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	host.plan_connect(r.id)
	_until_done()
	var shown: Dictionary = host.plan_connect(r.id)
	# A stray piece of path far off: the kept plan is not the park's any more.
	var placed: bool = false
	for y: int in range(2, p.world.height - 2):
		for x: int in range(2, 8):
			if not placed and p.execute(WorldArea.path_place([[x, y, p.world.tile_low(Vector2i(x, y)), -1]], PathNode.KIND_PATH, "paved")).ok:
				placed = true
	assert_true(placed, "a stray path")
	var cash: int = p.finance.cash
	var steps: int = host._undo.size()
	assert_eq(host.connect_ride(r.id, shown), ToolHost.LOOK_AGAIN)
	assert_eq(p.finance.cash, cash, "nothing paid")
	assert_eq(host._undo.size(), steps, "nothing built")
	assert_false(RideLink.problem(p, r).is_empty())
	assert_eq(host.plain_asks, 0, "the new look is left to the frames")


## Review round 53, L2: an Undo that is refused (guests in the line) leaves the
## promised join as it was; it is made once the plan is there.
func test_a_refused_undo_keeps_the_promised_join() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var move: Dictionary = _move()
	if move.is_empty():
		return
	host.run_joined(move, "Move", r.id, 100000000)
	assert_true(host.joining(r.id))
	# The step as one the Connect card opened, with a guest in the line: refused.
	var entry: Dictionary = host._undo[host._undo.size() - 1]
	entry["opened"] = r.id
	var was: Ride.State = r.state
	r.state = Ride.State.OPEN
	r.queue.append(1)
	var steps: int = host._undo.size()
	host.undo()
	assert_eq(host._undo.size(), steps, "refused")
	assert_true(host.joining(r.id), "the promise stands")
	r.queue.clear()
	r.state = was
	entry.erase("opened")
	_until_done()
	assert_true(RideLink.problem(p, r).is_empty(), "joined by itself: %s" % str(host.last_join))
