# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park core: commands as untrusted input, the command log, the clock,
## the random streams, the codec and determinism (ARCHITECTURE 5).

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")


func test_applied_commands_are_logged_with_their_tick() -> void:
	var p: Park = F.park()
	p.clock.tick = 40
	p.submit(WorldArea.path_place(F.stroke([Vector2i(2, 2)]), PathNode.KIND_PATH, "paved"))
	p.submit(WorldArea.path_place(F.stroke([Vector2i(30, 2)]), PathNode.KIND_PATH, "paved"))
	p.tick()
	assert_eq(p.command_log.size(), 1, "a refused command is not logged")
	assert_eq(p.command_log[0]["tick"], 40)
	assert_eq(p.command_log[0]["command"]["type"], "path_place")
	assert_eq(p.clock.tick, 41)


func test_submit_keeps_its_own_copy() -> void:
	var p: Park = F.park()
	var command: Dictionary = WorldArea.path_place(F.stroke([Vector2i(2, 2)]), PathNode.KIND_PATH, "paved")
	p.submit(command)
	command["tiles"][0][0] = 15
	command["style"] = "gold"
	p.apply_pending()
	assert_not_null(F.node_at(p, Vector2i(2, 2)), "the queued command was not changed by the caller")


func test_untrusted_commands_fail_cleanly() -> void:
	var p: Park = F.park()
	var bad: Array[Dictionary] = [
		{},
		{"type": 5},
		{"type": "no_such_command"},
		{"type": "path_place", "tiles": [Vector3(1, 2, 3)], "kind": 0, "style": "paved"},
		{"type": "path_place", "tiles": [[1, 2, INF, -1]], "kind": 0, "style": "paved"},
		{"type": "scenery_place", "def": RefCounted.new(), "x": 0, "y": 0, "rot": 0},
		{"type": "path_place", "nested": _deep(30)},
	]
	for command: Dictionary in bad:
		var checked: CommandResult = p.check(command)
		assert_false(checked.ok)
		var r: CommandResult = p.execute(command)
		assert_false(r.ok, "refused: %s" % str(command.get("type")))
		assert_true(r.error == "bad_command" or r.error == "unknown_command", r.error)
	assert_eq(p.command_log.size(), 0)


func test_queue_has_a_far_ceiling() -> void:
	var p: Park = F.park()
	for i: int in Park.MAX_PENDING + 5:
		p.submit({"type": "nothing"})
	assert_eq(p.pending().size(), Park.MAX_PENDING)


func test_clock_calendar_and_round_trip() -> void:
	var c: SimClock = SimClock.new()
	c.tick = SimClock.TICKS_PER_MONTH * 10 + SimClock.TICKS_PER_DAY * 2
	assert_eq(c.day(), 3)
	assert_eq(c.month(), 0, "March plus 10 months is January")
	assert_eq(c.year(), 2)
	c.tick = SimClock.TICKS_PER_MONTH - 1
	assert_true(c.ends_day() and c.ends_month())
	var d: SimClock = SimClock.new()
	assert_true(d.from_dict(JSON.parse_string(JSON.stringify(c.to_dict()))))
	assert_eq(d.tick, c.tick)
	assert_false(d.from_dict({"tick": -1, "start_month": 2}))
	assert_false(d.from_dict({"tick": 1.5, "start_month": 2}))
	assert_false(d.from_dict({"tick": 5, "start_month": 12}))


func test_random_streams_are_independent_and_round_trip() -> void:
	var a: RngStreams = RngStreams.new(99)
	var b: RngStreams = RngStreams.new(99)
	a.stream(RngStreams.WEATHER).randi()
	assert_eq(a.stream(RngStreams.GUESTS).randi(), b.stream(RngStreams.GUESTS).randi(), "a draw in one stream does not shift another")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(a.to_dict()))
	var c: RngStreams = RngStreams.new(1)
	assert_true(c.from_dict(saved))
	for i: int in RngStreams.COUNT:
		assert_eq(c.stream(i).randi(), a.stream(i).randi())
	saved["states"][3] = "12x"
	assert_false(RngStreams.new(1).from_dict(saved))
	saved["states"][3] = 12.0
	assert_false(RngStreams.new(1).from_dict(saved), "states must be text")
	saved["states"][3] = "99999999999999999999999"
	assert_false(RngStreams.new(1).from_dict(saved), "text past 64 bits is refused")


func test_codec_round_trips_and_refuses_bad_runs() -> void:
	var values: PackedInt32Array = PackedInt32Array([5, 5, 5, 0, 0, 9])
	var runs: Array = SaveCodec.rle(values)
	assert_eq(runs, [5, 3, 0, 2, 9, 1])
	assert_eq(SaveCodec.unrle_ints(JSON.parse_string(JSON.stringify(runs)), 6, 0, 9), values)
	assert_true(SaveCodec.unrle_ints([5, 3, 0, 2], 6, 0, 9).is_empty(), "too short")
	assert_true(SaveCodec.unrle_ints([5, 7], 6, 0, 9).is_empty(), "too long")
	assert_true(SaveCodec.unrle_ints([10, 6], 6, 0, 9).is_empty(), "out of range")
	assert_true(SaveCodec.unrle_ints([5, 1e18], 6, 0, 9).is_empty(), "a huge run")
	var ok: Array = [true]
	assert_eq(SaveCodec.text_int("-9223372036854775808", ok), -9223372036854775808)
	assert_true(ok[0])
	SaveCodec.text_int("1.5", ok)
	assert_false(ok[0])


func test_command_input_checks() -> void:
	assert_true(CommandInput.is_int(3, 0, 5))
	assert_true(CommandInput.is_int(3.0, 0, 5))
	assert_false(CommandInput.is_int(3.5, 0, 5))
	assert_false(CommandInput.is_int(NAN, 0, 5))
	assert_false(CommandInput.is_int("3", 0, 5))
	assert_false(CommandInput.is_int(6, 0, 5))
	assert_true(CommandInput.is_plain({"a": [1, 2.5, "x", null, true, {"b": 1}]}))
	assert_false(CommandInput.is_plain({"a": Vector2i(1, 2)}))
	assert_false(CommandInput.is_plain({1: 2}), "keys must be text")


func test_same_seed_and_commands_give_the_same_park() -> void:
	var a: Park = _scripted(11)
	var b: Park = _scripted(11)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
	var c: Park = _scripted(12)
	assert_ne(SaveStore.state_hash(a), SaveStore.state_hash(c), "the seed matters")


## Calls of the probe for each part of the tick.
var _parts_seen: PackedInt32Array = PackedInt32Array()


func _seen(part: int) -> void:
	_parts_seen[part] += 1


func test_a_probe_sees_every_part_and_changes_nothing() -> void:
	_parts_seen.resize(Park.PROBE_PARTS.size())
	var plain: Park = _scripted(11)
	var probed: Park = _scripted(11, _seen)
	assert_eq(SaveStore.state_hash(probed), SaveStore.state_hash(plain))
	assert_eq(probed.clock.tick, plain.clock.tick)
	for part: int in Park.PROBE_PARTS.size():
		assert_eq(_parts_seen[part], plain.clock.tick, Park.PROBE_PARTS[part])


## A small park driven by commands and ticks only.
func _scripted(seed_value: int, probe: Callable = Callable()) -> Park:
	var p: Park = F.park(seed_value)
	p.probe = probe
	p.submit(WorldArea.path_place(F.stroke(F.row(2, 2, 9)), PathNode.KIND_PATH, "paved"))
	for i: int in 30:
		p.tick()
	p.submit(WorldArea.scenery_place("tree_oak", 5, 5, 1))
	p.submit(WorldArea.item_place(3, 0, "bench"))
	p.world.paths.request(5)
	for i: int in 30:
		p.tick()
	p.submit(WorldArea.path_remove([4]))
	for i: int in 3:
		p.tick()
	return p


func _deep(n: int) -> Dictionary:
	var d: Dictionary = {"leaf": 1}
	for i: int in n:
		d = {"next": d}
	return d
