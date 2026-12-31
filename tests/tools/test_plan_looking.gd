# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every tool that reads ToolHost.plan_connect while the plan still looks
## (RideLink plans in slices, a slice a frame): nothing is offered or paid
## without a price, nothing says the ride can't be joined, a short look
## changes no words (LOOK_QUIET_MS), and the offer comes in place when it
## ends. The hill start of the ground tests needs many slices.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ground: GDScript = preload("res://tests/tools/test_ride_link_ground.gd")
const Setup: GDScript = preload("res://tools/bot/park_setup.gd")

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


func test_a_ride_placed_waits_quietly_then_gets_the_card_not_the_gate_tool() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var offered: Array[int] = []
	host.queue_offered.connect(func(id: int) -> void: offered.append(id))
	host._on_ride_placed(r.id)
	assert_true(RideLink.looking(p, r.id), "the plan looks")
	var frames: int = 0
	# One ms a frame: the look ends well inside LOOK_QUIET_MS.
	while RideLink.looking(p, r.id) and frames < 2000:
		assert_eq(host.tool_name(), "", "no gate tool while it looks")
		assert_eq(offered.size(), 0, "no card before the plan")
		rig.advance(1)
		frames += 1
	assert_true(frames >= 2, "several slices: %d" % frames)
	rig.advance(1)
	assert_eq(offered, [r.id], "the card, once, with the plan")
	assert_eq(host.tool_name(), "")
	assert_true(bool(host.plan_connect(r.id)["ok"]))


func test_a_long_look_shows_the_card_looking_then_it_changes_in_place() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var offered: Array[int] = []
	var ready: Array[int] = []
	var at_once: Array[int] = []
	host.queue_offered.connect(func(id: int) -> void:
		offered.append(id)
		at_once.append(host.offer_now))
	host.connect_plan_ready.connect(func(id: int) -> void: ready.append(id))
	host._on_ride_placed(r.id)
	var waited: int = 0
	while offered.is_empty() and waited < ToolHost.LOOK_QUIET_MS + 100:
		rig.advance(50)
		waited += 50
	assert_eq(offered, [r.id], "past the quiet time the card comes")
	assert_true(waited >= ToolHost.LOOK_QUIET_MS, "not before: %d ms" % waited)
	assert_eq(at_once, [r.id], "the card is told to show at once: no second wait")
	assert_eq(host.offer_now, 0)
	if RideLink.looking(p, r.id):
		# The card says it looks; the end of the look tells it, and nothing more opens.
		var frames: int = 0
		while ready.is_empty() and frames < 2000:
			rig.advance(16)
			frames += 1
		assert_eq(ready.size(), 1)
	assert_eq(offered.size(), 1, "the card once")
	assert_eq(host.tool_name(), "", "no gate tool")


func test_a_tool_opened_while_it_looks_is_left_alone() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	var offered: Array[int] = []
	host.queue_offered.connect(func(id: int) -> void: offered.append(id))
	host._on_ride_placed(r.id)
	host.start_path(false, "")
	for i: int in 200:
		rig.advance(16)
	assert_eq(offered.size(), 0)
	assert_eq(host.tool_name(), "path")


func test_the_queue_tool_keeps_its_words_and_offers_connect_when_the_plan_comes() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	host.start_path(true, "", r.id)
	var path: PathTool = host.path
	var said: String = str(path.info()["text"])
	assert_true(RideLink.looking(p, r.id), "the plan looks")
	assert_false(path.offering(), "no Connect without a price")
	var frames: int = 0
	while RideLink.looking(p, r.id) and frames < 2000:
		assert_eq(str(path.info()["text"]), said, "a short look changes no words")
		assert_false(path.offering())
		rig.advance(1)
		frames += 1
	assert_true(frames >= 2, "several slices: %d" % frames)
	rig.advance(1)
	assert_true(path.offering(), "Connect comes with the plan")
	assert_true(str(path.info()["label"]).begins_with("Connect"), str(path.info()["label"]))


func test_the_queue_tool_says_it_looks_only_after_the_quiet_time() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	host.start_path(true, "", r.id)
	var path: PathTool = host.path
	var seen: Array[String] = []
	# 50 ms frames: the look outlasts the quiet time.
	while RideLink.looking(p, r.id) and seen.size() < 2000:
		rig.advance(50)
		seen.append(str(path.info()["text"]))
	assert_true(seen.size() * 50 > ToolHost.LOOK_QUIET_MS + 100, "a long look: %d frames" % seen.size())
	assert_true(seen.has(PathTool.LOOKING_WORDS), "a long look says so")
	for i: int in seen.size():
		if (i + 1) * 50 < ToolHost.LOOK_QUIET_MS:
			assert_ne(seen[i], PathTool.LOOKING_WORDS, "not within the quiet time")
	rig.advance(50)
	assert_true(path.offering())
	assert_ne(str(path.info()["text"]), PathTool.LOOKING_WORDS, "and the looking words go")


func test_a_design_placed_while_its_plan_looks_gets_the_card() -> void:
	if not _start():
		return
	var tool: DesignTool = DesignTool.new()
	tool.host = rig.host
	assert_eq(tool.after_place(r.id, []), "offer", "the card waits for the plan; no gate tool, no close")
	assert_true(RideLink.looking(p, r.id))


func test_after_a_build_the_connect_words_wait_for_the_plan() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	host.start_path(true, "", r.id)
	var path: PathTool = host.path
	assert_true(RideLink.looking(p, r.id))
	rig.notices.clear()
	path._say_offer(r.id, "with Connect", "without")
	assert_eq(rig.notices.size(), 0, "nothing said while it looks")
	var frames: int = 0
	while RideLink.looking(p, r.id) and frames < 2000:
		rig.advance(1)
		frames += 1
	rig.advance(1)
	assert_eq(Array(rig.notices), ["with Connect"], "the words with Connect, once the plan has a way")
	assert_true(path.offering())


func test_a_long_look_says_the_words_without_then_the_ones_with_connect() -> void:
	if not _start():
		return
	var host: ToolHost = rig.host
	host.start_path(true, "", r.id)
	var path: PathTool = host.path
	rig.notices.clear()
	path._say_offer(r.id, "with Connect", "without")
	var frames: int = 0
	# 100 ms frames: the look outlasts the quiet time.
	while RideLink.looking(p, r.id) and frames < 2000:
		rig.advance(100)
		frames += 1
	rig.advance(100)
	assert_true(frames * 100 > ToolHost.LOOK_QUIET_MS, "a long look: %d frames" % frames)
	assert_eq(Array(rig.notices), ["without", "with Connect"])


func test_the_queue_tool_draws_a_far_way_as_queue_then_path() -> void:
	var far: Variant = preload("res://tests/tools/test_ride_link_far.gd").new()
	var fp: Park = far._meadow()
	var fr: Ride = far._coaster(fp, Vector2i(42, 20), 1, preload("res://tests/tools/test_ride_link_far.gd").COMET)
	if fr == null:
		fail("the coaster by the pond")
		return
	rig = Rig.new(fp)
	var host: ToolHost = rig.host
	host.plan_connect(fr.id, true)
	host.start_path(true, "", fr.id)
	var path: PathTool = host.path
	assert_true(path.offering(), str(path.info()["text"]))
	var queue: Array = path.made_part("queue")
	var further: Array = path.made_part("queue_path")
	assert_false(queue.is_empty())
	assert_false(further.is_empty(), "past its queue tiles the way goes on as path")
	var t: Vector2i = Vector2i(int((further[1] as Array)[0]), int((further[1] as Array)[1]))
	assert_true(path._on_plan(t), "a tap on the path part is a tap on the plan")
	var as_path: bool = false
	var as_queue: bool = false
	for g: Array in rig.view.ghost_paths:
		if g[0] == further:
			as_path = not bool(g[1])
		if g[0] == queue:
			as_queue = bool(g[1])
	assert_true(as_path, "the path part drawn as path, not queue")
	assert_true(as_queue, "the queue part as queue")


func test_leaving_the_park_with_a_look_open_lets_go_of_the_park() -> void:
	if not _start():
		return
	assert_true(bool(rig.host.plan_connect(r.id)["looking"]), "a look under way")
	var gone: WeakRef = weakref(p)
	rig.free_all()
	rig = null
	p = null
	r = null
	assert_null(gone.get_ref(), "the park left behind is freed")


func test_a_new_park_lets_go_of_the_old_ones_look() -> void:
	if not _start():
		return
	assert_true(bool(rig.host.plan_connect(r.id)["looking"]))
	var gone: WeakRef = weakref(p)
	var other: Park = Setup.new_park(5, Setup.SANDBOX)
	rig.host.setup(other, rig.view)
	# The rig's own hold on it goes too, as the screen's would.
	rig.park = other
	p = null
	r = null
	assert_null(gone.get_ref(), "the old park is freed once another is set")


func test_not_now_on_a_look_drops_it_and_its_park_hold() -> void:
	if not _start():
		return
	assert_true(bool(rig.host.plan_connect(r.id)["looking"]))
	rig.host.drop_look(r.id)
	assert_false(RideLink.looking(p, r.id), "the look is dropped")
	assert_false(RideLink.look_on(p), "nothing left to step")
