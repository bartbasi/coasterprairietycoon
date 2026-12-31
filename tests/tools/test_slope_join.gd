# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## On a hill, where Connect for me levels the ground by a gate first
## (RideLink): the plan looks over frames and nobody gets a price before it
## ends; ready made Place and Move join through the real tools, pay at most
## the button, and one Undo puts the park back.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Ground: GDScript = preload("res://tests/tools/test_ride_link_ground.gd")
const Price: GDScript = preload("res://tests/tools/test_move_price.gd")
const SPOTS: Array[Vector2i] = [Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 4), Vector2i(0, -4), Vector2i(4, 0), Vector2i(-4, 0)]

var rig: Variant


## Where two saved parks differ, the first few paths.
static func _diff(a: Variant, b: Variant, at: String, out: PackedStringArray) -> void:
	if out.size() >= 8:
		return
	if a is Dictionary and b is Dictionary:
		var keys: Array = (a as Dictionary).keys()
		for k: Variant in (b as Dictionary).keys():
			if not keys.has(k):
				keys.append(k)
		keys.sort()
		for k: Variant in keys:
			_diff((a as Dictionary).get(k), (b as Dictionary).get(k), "%s.%s" % [at, k], out)
	elif a is Array and b is Array and (a as Array).size() == (b as Array).size():
		for i: int in (a as Array).size():
			_diff((a as Array)[i], (b as Array)[i], "%s[%d]" % [at, i], out)
	elif JSON.stringify(a) != JSON.stringify(b):
		out.append("%s: %s -> %s" % [at, JSON.stringify(a).left(120), JSON.stringify(b).left(120)])


## The park as saved, as Ground._same has it, less what never goes back by
## design: the next ride id, the track's version count, and each ride's
## cached links (made again on read).
static func _dict(p: Park) -> Dictionary:
	var d: Dictionary = SaveStore.park_to_dict(p)
	d.erase("finance")
	var paths: Dictionary = (d["world"] as Dictionary)["paths"]
	paths.erase("next_id")
	paths.erase("version")
	var rides: Dictionary = d["rides"]
	rides.erase("next_id")
	for item: Variant in rides["rides"]:
		var rd: Dictionary = item
		rd.erase("links")
		# The track's version count only goes on (RideMove).
		rd.erase("track_version")
		if rd.get("track") is Dictionary:
			(rd["track"] as Dictionary).erase("version")
	return d


static func _same(p: Park) -> String:
	return JSON.stringify(_dict(p), "", true, true).sha256_text()


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null
	RideLink.forget()


## The hill start of the ground tests, built and closed: [park, ride] or [].
func _hill() -> Array:
	var g: Variant = Ground.new()
	var made: Array = g._hill(Vector2i(20, 28), 1)
	return made


func test_the_plan_looks_over_frames_and_offers_no_price_until_it_ends() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var ready: Array[int] = []
	host.connect_plan_ready.connect(func(id: int) -> void: ready.append(id))
	var first: Dictionary = host.plan_connect(r.id)
	assert_true(bool(first["looking"]), "the ground by its gate needs a look")
	assert_false(bool(first["ok"]), "no price while it looks")
	var frames: int = 0
	while ready.is_empty() and frames < 400:
		rig.advance(16)
		frames += 1
	assert_eq(ready, [r.id], "the host says when to ask again")
	var plan: Dictionary = host.plan_connect(r.id)
	assert_false(bool(plan["looking"]))
	assert_true(bool(plan["ok"]), str(plan.get("text", "")))
	RideLink.forget()
	var whole: Dictionary = host.plan_connect(r.id, true)
	assert_eq(int(whole["cost"]), int(plan["cost"]), "the same plan as all at once")


func test_move_on_the_hill_pays_at_most_the_button_and_one_undo_puts_it_back() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	# Not joined first: a join levels the ground under the old place after its
	# pieces were priced, and the move's undo then prices them lower (a sim
	# matter, in the report).
	var moves: int = 0
	for d: Vector2i in SPOTS:
		host.start_move(r.id)
		var tool: MoveTool = host.designing as MoveTool
		tool.tap(rig.at(tool._start + d))
		tool.finish_look()
		if not bool(tool.info().get("ok", false)):
			host.close_tool()
			continue
		var before: String = _same(p)
		var before_d: Dictionary = _dict(p)
		var cash: int = p.finance.cash
		var steps: int = host.undo_count()
		var shown: int = Price._button_cents(str(tool.info()["label"]))
		host.confirm()
		if not tool._done:
			# Repriced: the button shows the true price now, and a tap moves it.
			shown = Price._button_cents(str(tool.info()["label"]))
			assert_eq(p.finance.cash, cash, "taken back, nothing paid")
			host.confirm()
		if not tool._done:
			host.close_tool()
			continue
		moves += 1
		var said: String = str(rig.notices[rig.notices.size() - 1]) if not rig.notices.is_empty() else ""
		assert_true(said.contains(MoveTool.LOOKING_PATH) or said.contains("Connect for me"), "no false word about the way: %s" % said)
		var paid: int = cash - p.finance.cash
		assert_true(paid <= shown, "at %s: paid %d, the button %d" % [d, paid, shown])
		assert_eq(host.undo_count(), steps + 1, "one step")
		host.undo()
		assert_eq(p.finance.cash, cash, "every cent back")
		var where: PackedStringArray = PackedStringArray()
		_diff(before_d, _dict(p), "", where)
		assert_eq(_same(p), before, "the park as before the move: %s" % ", ".join(where))
		break
	assert_true(moves > 0, "a move on the hill")


func test_ready_made_place_on_the_hill_pays_at_most_the_button_and_one_undo_takes_it() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	host.set_free_view(Rect2(Vector2(20, 28) * 40.0 - Vector2(320, 320), Vector2(640, 640)))
	var placed: int = 0
	for d: Vector2i in SPOTS:
		host.start_design(p.defs.designs["junior_coaster_meadow_hopper"])
		var design: DesignTool = host.designing
		design.auto = true
		design.finish_search()
		design.tap(rig.at(Vector2i(20, 34) + d))
		design.finish_search()
		design.finish_look()
		if not bool(design.info()["can_confirm"]):
			host.close_tool()
			continue
		var before: String = _same(p)
		var before_d: Dictionary = _dict(p)
		var cash: int = p.finance.cash
		var shown: int = Price._button_cents(str(design.info()["label"]))
		design.confirm()
		if design.placed_id == 0 and design.join_unsure:
			design.confirm()
		if design.placed_id == 0:
			assert_eq(p.finance.cash, cash, "taken back, nothing paid")
			shown = Price._button_cents(str(design.info()["label"]))
			design.confirm()
		if design.placed_id == 0:
			host.close_tool()
			continue
		placed += 1
		var paid: int = cash - p.finance.cash
		assert_true(paid <= shown, "at %s: paid %d, the button %d" % [d, paid, shown])
		host.close_tool()
		host.undo()
		assert_null(p.rides.ride(design.placed_id), "one Undo takes it")
		assert_eq(p.finance.cash, cash, "every cent back")
		var where: PackedStringArray = PackedStringArray()
		_diff(before_d, _dict(p), "", where)
		assert_eq(_same(p), before, "the park as before: %s" % ", ".join(where))
		break
	assert_true(placed > 0, "placed on the hill")


## Frames until the host says the plan is ready, or -1.
func _frames_to_ready(ready: Array[int], most: int) -> int:
	var frames: int = 0
	while ready.is_empty() and frames < most:
		rig.advance(16)
		frames += 1
	return frames if not ready.is_empty() else -1


func test_a_change_mid_look_says_ask_again_and_the_new_look_ends_too() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var ready: Array[int] = []
	host.connect_plan_ready.connect(func(id: int) -> void: ready.append(id))
	assert_true(bool(host.plan_connect(r.id)["looking"]))
	# A path somewhere else: the plan as looked for no longer holds.
	var built: bool = false
	for k: int in range(8, 20):
		for d: Vector2i in [Vector2i(k, 0), Vector2i(-k, 0), Vector2i(0, k), Vector2i(0, -k)]:
			var t: Vector2i = Vector2i(20, 28) + d
			if not built and p.execute(WorldArea.path_place([[t.x, t.y, p.world.tile_low(t), -1]], PathNode.KIND_PATH, "paved")).ok:
				built = true
	assert_true(built, "a path laid")
	rig.advance(16)
	assert_eq(ready, [r.id], "told at once to ask again")
	ready.clear()
	var again: Dictionary = host.plan_connect(r.id)
	assert_true(bool(again["looking"]), "a new look for the park as it is")
	assert_false(bool(again["ok"]), "and still no price")
	assert_true(_frames_to_ready(ready, 400) >= 0, "the new look ends")
	assert_true(bool(host.plan_connect(r.id)["ok"]))


func test_a_ride_gone_mid_look_ends_it_quietly() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var ready: Array[int] = []
	host.connect_plan_ready.connect(func(id: int) -> void: ready.append(id))
	assert_true(bool(host.plan_connect(r.id)["looking"]))
	assert_true(p.execute(RideArea.ride_demolish(r.id)).ok)
	for i: int in 20:
		rig.advance(16)
	assert_eq(ready.size(), 0, "nobody is told about a ride that is gone")
	assert_false(RideLink.look_on(p), "and nothing more is looked for")


func test_a_tap_that_pays_never_pays_while_the_plan_looks() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var shown: Dictionary = host.plan_connect(r.id)
	assert_true(bool(shown["looking"]))
	var cash: int = p.finance.cash
	var steps: int = host.undo_count()
	# The card showed no price: a tap with what it showed builds nothing.
	var why: String = host.connect_ride(r.id, shown)
	assert_ne(why, "", "not joined with a plan that had no price")
	assert_eq(p.finance.cash, cash, "nothing paid")
	assert_eq(host.undo_count(), steps)
	assert_ne(RideLink.problem(p, r), "")


func test_connect_with_no_plan_shown_levels_nothing_and_hands_it_to_the_card() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var offered: Array[int] = []
	host.queue_offered.connect(func(id: int) -> void: offered.append(id))
	var corners: PackedInt32Array = p.world.corners.duplicate()
	var before: String = _same(p)
	var cash: int = p.finance.cash
	var steps: int = host.undo_count()
	var why: String = host.connect_ride(r.id)
	assert_eq(why, ToolHost.LEVEL_FIRST)
	assert_eq(offered, [r.id], "the card shows the price")
	assert_eq(p.world.corners, corners, "no ground changed")
	assert_eq(_same(p), before, "nothing built")
	assert_eq(p.finance.cash, cash)
	assert_eq(host.undo_count(), steps)
	# With the plan the card shows, the same tap joins.
	var plan: Dictionary = host.plan_connect(r.id, true)
	assert_true(int(plan["levels"]) > 0)
	assert_eq(host.connect_ride(r.id, plan), "")
	assert_eq(cash - p.finance.cash, int(plan["cost"]))


func test_a_plan_that_looks_has_no_price_and_never_says_the_park_changed() -> void:
	var made: Array = _hill()
	if made.is_empty():
		fail("the hill start")
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var shown: Dictionary = host.plan_connect(r.id)
	assert_true(bool(shown["looking"]))
	assert_true((shown["commands"] as Array).is_empty(), "nothing to build")
	assert_eq(int(shown["cost"]), 0, "no price")
	var why: String = host.connect_ride(r.id, shown)
	assert_false(why.contains("changed"), why)
	assert_eq(why, str(shown["text"]), "the words the plan had")
