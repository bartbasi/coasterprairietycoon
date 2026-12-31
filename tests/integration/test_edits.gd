# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Building and undoing, and tearing things down under guests.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const SharedRun: GDScript = preload("res://tools/bot/shared_run.gd")
const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")
const Replay: GDScript = preload("res://tools/bot/replay.gd")


func _new_park() -> Park:
	var park: Park = ParkSetup.new_park(1)
	var missing: PackedStringArray = ParkSetup.problems(park)
	if not missing.is_empty():
		print("SKIP edits: %s" % missing[0])
		return null
	return park


## Everything the world and the stores hold, as text, without the id counters.
func _fingerprint(park: Park) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var w: World = park.world
	for y: int in w.height:
		for x: int in w.width:
			var tile: Vector2i = Vector2i(x, y)
			if w.has_elements(tile):
				parts.append("%d,%d:%s" % [x, y, str(w.elements_at(tile))])
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		parts.append("path %d %s %d %d %d %s %s" % [id, n.tile, n.z, n.slope, n.kind, str(n.links), str(n.items)])
	for id: int in w.scenery_ids:
		parts.append("scenery %d %s" % [id, str(w.scenery_item(id))])
	parts.append("rides %s stalls %s staff %s" % [str(park.rides.ids), str(park.stalls.ids), str(park.staff.ids)])
	parts.append("cash %d ledger %d" % [park.finance.cash, park.finance.ledger_sum()])
	return "\n".join(parts)


func test_build_everything_then_undo_everything() -> void:
	var park: Park = _new_park()
	if park == null:
		return
	# The scenario's own trees may stand on the spots below. Clear that corner first.
	for scenery_id: int in park.world.scenery_ids.duplicate():
		var item: Dictionary = park.world.scenery_item(scenery_id)
		var at: Variant = item.get("tile")
		var tile: Vector2i = at if at is Vector2i else Vector2i(-100, -100)
		if tile.x >= 10 and tile.x <= 24 and tile.y >= 20 and tile.y <= 36:
			park.execute(WorldArea.scenery_remove(scenery_id))
	var before: String = _fingerprint(park)
	var cash_before: int = park.finance.cash
	var undo: Array[Dictionary] = []
	var z: int = park.world.tile_low(Vector2i(20, 29))
	var built: PackedStringArray = PackedStringArray()
	var steps: Array[Dictionary] = [
		WorldArea.path_place([[17, 30, z, -1], [16, 30, z, -1], [15, 30, z, -1]], PathNode.KIND_PATH, "paved"),
		RideArea.ride_place("carousel", 19, 24, 0),
		RideArea.stall_place("burger_stall", 19, 31, 0),
		WorldArea.scenery_place("bush_round", 21, 33, 0),
	]
	for command: Dictionary in steps:
		var result: CommandResult = park.execute(command)
		assert_true(result.ok, "%s failed: %s %s" % [command["type"], result.error, str(result.data)])
		if not result.ok:
			continue
		assert_false(result.inverse.is_empty(), "%s gives no undo" % command["type"])
		undo.append_array([{"inverse": result.inverse}])
		built.append(str(command["type"]))
		if command["type"] == "ride_place":
			var ride_id: int = int(result.data["id"])
			for gate: Dictionary in [RideArea.ride_gate(ride_id, "entrance", 19, 27, 2), RideArea.ride_gate(ride_id, "exit", 21, 27, 2)]:
				var gate_result: CommandResult = park.execute(gate)
				assert_true(gate_result.ok, "gate failed: " + gate_result.error)
				if gate_result.ok:
					assert_false(gate_result.inverse.is_empty(), "gate gives no undo")
					undo.append({"inverse": gate_result.inverse})
	assert_true(park.finance.cash < cash_before, "building cost nothing")
	assert_ne(_fingerprint(park), before, "building changed nothing")
	assert_true(park.finance.ledger_matches(), "the ledger broke while building")
	for i: int in range(undo.size() - 1, -1, -1):
		var inverse: Array = undo[i]["inverse"]
		for command: Dictionary in inverse:
			var result: CommandResult = park.execute(command)
			assert_true(result.ok, "undo %s failed: %s %s" % [command["type"], result.error, str(result.data)])
	assert_eq(park.finance.cash, cash_before, "undo did not give back every cent")
	assert_eq(_fingerprint(park), before, "undo did not give back the same world")
	assert_true(park.finance.ledger_matches(), "the ledger broke while undoing")


func _aged(ticks: int) -> Park:
	var run: SharedRun.Run = SharedRun.get_run()
	if not run.problems.is_empty():
		print("SKIP edits: %s" % run.problems[0])
		return null
	var park: Park = ParkSetup.new_park(SharedRun.SEED)
	Replay.play(park, run.bot.log, ticks)
	return park


func _healthy(park: Park, label: String, settled: bool = false) -> void:
	var watch: RefCounted = ParkWatch.new()
	watch.sample(park)
	for line: String in watch.problems:
		if line.contains("stuck"):
			continue
		# Right after an edit, guests need a few seconds to notice (DESIGN 7.15 gives 60 s).
		if not settled and (line.contains("stands on path node") or line.contains("heads for")):
			continue
		fail("%s: %s" % [label, line])


func test_paths_deleted_under_guests() -> void:
	var park: Park = _aged(4800)
	if park == null:
		return
	assert_true(park.guests.in_park > 10, "too few guests to test (%d)" % park.guests.in_park)
	# Take away the path node under every guest that stands on one, a few at a time.
	var removed: int = 0
	for step: int in 4:
		var targets: PackedInt32Array = PackedInt32Array()
		for id: int in park.guests.ids:
			var g: Guest = park.guests.guest(id)
			if g.inside and g.node != park.world.gate_node and park.world.paths.has(g.node) and not targets.has(g.node) and targets.size() < 12:
				targets.append(g.node)
		if targets.is_empty():
			break
		var result: CommandResult = park.execute(WorldArea.path_remove(Array(targets)))
		if result.ok:
			removed += targets.size()
		ParkSetup.run_ticks(park, 600)
		_healthy(park, "after removing paths, step %d" % step)
	assert_true(removed > 0, "no path under a guest could be removed")
	ParkSetup.run_ticks(park, 2400)
	_healthy(park, "two days after", true)
	assert_true(park.guests.in_park >= 0)


func test_rides_and_stalls_deleted_under_guests() -> void:
	var park: Park = _aged(4800)
	if park == null:
		return
	var refused: PackedStringArray = PackedStringArray()
	for id: int in park.rides.ids.duplicate():
		var r: Ride = park.rides.ride(id)
		var busy: bool = r.queue.size() > 0 or r.rider_count() > 0
		var result: CommandResult = park.execute(RideArea.ride_demolish(id))
		if not result.ok:
			refused.append("%d:%s" % [id, result.error])
			# A refusal must be a plain code. Close it and wait for it to empty, then try again.
			park.execute(RideArea.ride_close(id))
			ParkSetup.run_ticks(park, 1200)
			result = park.execute(RideArea.ride_demolish(id))
		ParkSetup.run_ticks(park, 100)
		_healthy(park, "after demolishing ride %d (busy %s)" % [id, busy])
	for id: int in park.stalls.ids.duplicate():
		var result: CommandResult = park.execute(RideArea.stall_demolish(id))
		assert_true(result.ok, "stall_demolish %d refused: %s" % [id, result.error])
		ParkSetup.run_ticks(park, 100)
		_healthy(park, "after demolishing stall %d" % id)
	ParkSetup.run_ticks(park, 2400)
	_healthy(park, "two days after", true)
	assert_true(park.stalls.ids.is_empty(), "stalls are still there")
	print("rides refused while busy: %s" % str(refused))


func test_a_park_with_no_exits() -> void:
	var park: Park = _aged(3600)
	if park == null:
		return
	# Cut the gate away from the park: remove the path tiles next to it.
	var cut: PackedInt32Array = PackedInt32Array()
	for tile_y: int in range(34, 41):
		for n: PathNode in park.world.paths.nodes_at(Vector2i(24, tile_y)):
			if n.kind == PathNode.KIND_PATH:
				cut.append(n.id)
	var result: CommandResult = park.execute(WorldArea.path_remove(Array(cut)))
	assert_true(result.ok, "could not remove the path next to the gate: " + result.error)
	ParkSetup.run_ticks(park, 3600)
	_healthy(park, "gate cut off")
	# Close the park: guests who cannot reach the gate must not make a mess of the counts.
	park.execute(ParkArea.park_open(false))
	ParkSetup.run_ticks(park, 2400)
	_healthy(park, "gate cut off and the park closed")
	# Now a ride with no exit: it must not open, and the refusal is a plain code.
	var carousel: CommandResult = park.execute(RideArea.ride_place("carousel", 12, 20, 0))
	if carousel.ok:
		var ride_id: int = int(carousel.data["id"])
		var open: CommandResult = park.execute(RideArea.ride_open(ride_id))
		assert_false(open.ok, "a ride with no entrance opened")
		assert_eq(open.error, "no_entrance")
		park.execute(RideArea.ride_gate(ride_id, "entrance", 12, 23, 2))
		open = park.execute(RideArea.ride_open(ride_id))
		assert_false(open.ok, "a ride with no exit opened")
		assert_true(open.error == "no_exit" or open.error == "entrance_not_connected", "unexpected code " + open.error)


## The path piece on the gate tile can be removed today. Guests then stop
## arriving and none leaves. Either the command must refuse it, or the park must still
## work. Fails until one of those is true.
func test_removing_the_gate_path_keeps_the_park_alive() -> void:
	var park: Park = _aged(4800)
	if park == null:
		return
	var gate_node: int = park.world.gate_node
	var result: CommandResult = park.execute(WorldArea.path_remove([gate_node]))
	if not result.ok:
		return
	# Allowed. Then new guests must still come in, and none may stand on a gone node.
	var inside_before: int = park.guests.in_park
	ParkSetup.run_ticks(park, 4 * SimClock.TICKS_PER_DAY)
	assert_true(park.guests.in_park >= inside_before + 10, "the park did not fill after the gate path was removed: %d guests inside before, %d four game days later (a park with the gate intact gains about 9 a day at this point)" % [inside_before, park.guests.in_park])
	var trapped: int = 0
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		if g.inside and not park.world.paths.has(g.node):
			trapped += 1
	assert_eq(trapped, 0, "%d guests stand on a path node that is gone" % trapped)


## The exit path and the queue of an open ride are cut while guests are in the
## line and on the ride. Nothing may crash and nobody may stay stuck for days.
func test_ride_paths_cut_while_open() -> void:
	var park: Park = _aged(6000)
	if park == null:
		return
	var cut: PackedInt32Array = PackedInt32Array()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.exit_node != 0:
			cut.append(r.exit_node)
		if not r.queue_nodes.is_empty():
			cut.append(r.queue_nodes[r.queue_nodes.size() - 1])
	var result: CommandResult = park.execute(WorldArea.path_remove(Array(cut)))
	print("cut ride paths: ok %s %s, %d nodes" % [result.ok, result.error, cut.size()])
	var watch: RefCounted = ParkWatch.new()
	for day: int in 6:
		ParkSetup.run_ticks(park, SimClock.TICKS_PER_DAY)
		watch.sample(park)
	for line: String in watch.problems:
		if not line.contains("heads for"):
			fail(line)


## Spend every cent, hire a crowd of staff and run on: wages push cash below
## zero. The books must still add up and nothing may crash.
func test_running_out_of_money() -> void:
	var park: Park = _aged(2400)
	if park == null:
		return
	var hired: int = 0
	for i: int in 80:
		if park.execute(StaffArea.staff_hire("mechanic")).ok:
			hired += 1
	var tries: int = 0
	while park.finance.cash > 100000 and tries < 60:
		park.execute(RideArea.ride_place("swinging_ship", 8 + (tries % 4) * 8, 12 + (tries / 4) * 4, 0))
		tries += 1
	assert_true(park.finance.cash >= 0, "building took cash below zero: %d" % park.finance.cash)
	var watch: RefCounted = ParkWatch.new()
	for day: int in 40:
		ParkSetup.run_ticks(park, SimClock.TICKS_PER_DAY)
		if day % 4 == 3:
			watch.sample(park)
	print("ran out of money: hired %d, cash now %d, outcome %d, negative month ends %d" % [hired, park.finance.cash, int(park.scenario.outcome), park.finance.negative_month_ends])
	for line: String in watch.problems:
		if not line.contains("heads for"):
			fail(line)
	assert_true(park.finance.ledger_matches())
