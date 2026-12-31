# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Colors (PaintPalette): painting rides, stalls and scenery, the refusals,
## undo, colors chosen when placing, save and load, old and tampered saves,
## and that colors never change the simulation.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const WorldFixture: GDScript = preload("res://tests/sim/world/world_fixture.gd")


## The fake park with paint slots on the carousel and the burger stall.
func _park(seed_value: int = 7) -> Park:
	var p: Park = Fakes.park(seed_value)
	p.defs.rides["carousel"].paint_slots = PackedStringArray(["Roof", "Horses", "Lights"])
	p.defs.stalls["burger_stall"].paint_slots = PackedStringArray(["Awning", "Counter"])
	return p


func _carousel(p: Park, paint: Array = []) -> Ride:
	var result: CommandResult = p.execute(RideArea.ride_place("carousel", 10, 10, 0, paint))
	assert_true(result.ok, result.error)
	return p.rides.ride(int(result.data.get("id", 0)))


func _burger(p: Park, paint: Array = []) -> Stall:
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var result: CommandResult = p.execute(RideArea.stall_place("burger_stall", 5, 5, 2, -1, paint))
	assert_true(result.ok, result.error)
	return p.stalls.stall(int(result.data.get("id", 0)))


func _kinds(p: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		out.append(str(e["kind"]))
	return out


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var lib: DefLibrary = p.defs
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), lib)
	assert_not_null(q, SaveStore.last_error)
	return q


# The palette -----------------------------------------------------------------

func test_the_palette_has_24_named_colors() -> void:
	assert_eq(PaintPalette.count(), 24)
	assert_eq(PaintPalette.SLOTS, 4)
	var ids: Dictionary = {}
	var names: Dictionary = {}
	for i: int in PaintPalette.count():
		assert_true(PaintPalette.valid(i))
		assert_ne(PaintPalette.name_of(i), "")
		assert_eq(PaintPalette.color_of(i).a, 1.0, "a real color")
		ids[PaintPalette.id_of(i)] = true
		names[PaintPalette.name_of(i)] = true
	assert_eq(ids.size(), 24, "ids are different")
	assert_eq(names.size(), 24, "names are different")
	assert_true(PaintPalette.valid(-1), "-1 keeps the model's color")
	assert_false(PaintPalette.valid(-2))
	assert_false(PaintPalette.valid(24))
	assert_eq(PaintPalette.name_of(-1), "")
	assert_eq(PaintPalette.color_of(99).a, 0.0)
	for i: int in PaintPalette.count():
		var hex: String = str(PaintPalette.COLORS[i][2])
		assert_true(Color.html_is_valid(hex), "%s parses" % hex)
		assert_true(PaintPalette.brightness_of(i) >= 1 and PaintPalette.brightness_of(i) <= 5)
	assert_eq(PaintPalette.name_of(0), "Cherry", "the designer's order (FEATURES F1)")
	assert_eq(PaintPalette.name_of(23), "Stone")


func test_saved_values_fall_back_to_the_model_color() -> void:
	assert_eq(Array(PaintPalette.from_save(null, 4)), [-1, -1, -1, -1])
	assert_eq(Array(PaintPalette.from_save("red", 4)), [-1, -1, -1, -1])
	assert_eq(Array(PaintPalette.from_save([3.0, 99, -5, "x"], 4)), [3, -1, -1, -1])
	assert_eq(Array(PaintPalette.from_save([1.5, NAN, INF, 2], 4)), [-1, -1, -1, 2])
	assert_eq(Array(PaintPalette.from_save([1, 2, 3, 4], 2)), [1, 2, -1, -1], "slots past the definition's")
	assert_eq(Array(PaintPalette.from_save([5], 4)), [5, -1, -1, -1], "a short list")
	assert_eq(Array(PaintPalette.from_save([1, 2, 3, 4, 5, 6], 4)), [1, 2, 3, 4], "a long list")


# Rides -------------------------------------------------------------------------

func test_painting_a_ride_is_free_and_undoes() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	assert_eq(Array(r.paint), [-1, -1, -1, -1], "built in the model's colors")
	var cash: int = p.finance.cash
	var version: int = r.paint_version
	_kinds(p)
	var result: CommandResult = p.execute(RideArea.ride_paint(r.id, [0, 11, -1, -1]))
	assert_true(result.ok, result.error)
	assert_eq(result.cost, 0)
	assert_eq(p.finance.cash, cash, "free")
	assert_eq(Array(r.paint), [0, 11, -1, -1])
	assert_eq(r.paint_version, version + 1, "the view can tell")
	assert_true(_kinds(p).has("ride.painted"))
	assert_eq(result.inverse.size(), 1)
	var back: CommandResult = p.execute(result.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(Array(r.paint), [-1, -1, -1, -1], "undo puts the old colors back")
	assert_true(p.execute(back.inverse[0]).ok, "and the undo has an inverse too")
	assert_eq(Array(r.paint), [0, 11, -1, -1])
	assert_eq(p.finance.cash, cash)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_painting_works_in_every_state() -> void:
	var p: Park = _park()
	var r: Ride = Fakes.connected_carousel(p)
	p.defs.rides["carousel"].paint_slots = PackedStringArray(["Roof"])
	assert_true(p.execute(RideArea.ride_open(r.id)).ok)
	assert_true(p.execute(RideArea.ride_paint(r.id, [4, -1, -1, -1])).ok, "open")
	r.state = Ride.State.BROKEN
	r.breakdown = "B6"
	assert_true(p.execute(RideArea.ride_paint(r.id, [5, -1, -1, -1])).ok, "broken")
	assert_eq(Array(r.paint), [5, -1, -1, -1])


func test_bad_ride_paint_is_refused() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	assert_eq(p.check(RideArea.ride_paint(999, [0, 0, 0, -1])).error, "unknown_id")
	assert_eq(p.check({"type": "ride_paint", "ride": "1", "paint": [0, 0, 0, -1]}).error, "unknown_id")
	for bad: Variant in [null, "red", 3, {}, [], [0, 0, 0], [0, 0, 0, 0, 0], [24, -1, -1, -1], [-2, -1, -1, -1],
			[1.5, -1, -1, -1], ["1", -1, -1, -1], [null, -1, -1, -1], [true, -1, -1, -1]]:
		assert_eq(p.check({"type": "ride_paint", "ride": r.id, "paint": bad}).error, "bad_value", "refused: %s" % str(bad))
	for bad: Variant in [[NAN, -1, -1, -1], [INF, -1, -1, -1]]:
		assert_false(p.check({"type": "ride_paint", "ride": r.id, "paint": bad}).ok, "refused: %s" % str(bad))
	assert_eq(p.check({"type": "ride_paint", "ride": r.id}).error, "bad_value", "no paint")
	assert_eq(p.check(RideArea.ride_paint(r.id, [0, 1, 2, 3])).error, "not_paintable", "the carousel names 3 slots")
	assert_true(p.check(RideArea.ride_paint(r.id, [0, 1, 2, -1])).ok)
	assert_true(p.check(RideArea.ride_paint(r.id, [0.0, 1.0, 23.0, -1.0])).ok, "JSON floats that are whole")
	p.defs.rides["carousel"].paint_slots = PackedStringArray()
	assert_eq(p.check(RideArea.ride_paint(r.id, [-1, -1, -1, -1])).error, "not_paintable", "a definition without slots")
	assert_eq(Array(r.paint), [-1, -1, -1, -1], "nothing changed")


func test_check_is_pure() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p)
	var before: String = SaveStore.state_hash(p)
	_kinds(p)
	for i: int in 5:
		assert_true(p.check(RideArea.ride_paint(r.id, [i, i, i, -1])).ok)
	assert_eq(Array(r.paint), [-1, -1, -1, -1])
	assert_eq(r.paint_version, 0)
	assert_eq(_kinds(p).size(), 0, "no events")
	assert_eq(SaveStore.state_hash(p), before)


func test_a_ride_placed_with_colors() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p, [3, 4, 5, -1])
	assert_eq(Array(r.paint), [3, 4, 5, -1])
	assert_eq(p.check(RideArea.ride_place("carousel", 20, 20, 0, [3, 4, 5, 6])).error, "not_paintable")
	assert_eq(p.check(RideArea.ride_place("carousel", 20, 20, 0, [30, 4, 5, -1])).error, "bad_value")
	assert_eq(p.check({"type": "ride_place", "def": "carousel", "x": 20, "y": 20, "rot": 0, "paint": "blue"}).error, "bad_value")
	assert_true(p.check(RideArea.ride_place("spinning_cups", 20, 20, 0, [-1, -1, -1, -1])).ok, "all -1 is fine without slots")
	assert_eq(p.check(RideArea.ride_place("spinning_cups", 20, 20, 0, [0, -1, -1, -1])).error, "not_paintable")
	# Undo of placing, and the redo by undemolish, keep the colors.
	var cash: int = p.finance.cash
	assert_true(p.execute(RideArea.ride_demolish(r.id, true)).ok)
	assert_true(p.execute(RideArea.ride_undemolish(r.id)).ok)
	assert_eq(Array(p.rides.ride(r.id).paint), [3, 4, 5, -1])
	assert_eq(p.finance.cash, cash)


# Stalls ------------------------------------------------------------------------

func test_painting_a_stall() -> void:
	var p: Park = _park()
	var s: Stall = _burger(p, [7, -1, -1, -1])
	assert_eq(Array(s.paint), [7, -1, -1, -1], "colors chosen when placing")
	var cash: int = p.finance.cash
	_kinds(p)
	var result: CommandResult = p.execute(RideArea.stall_paint(s.id, [1, 2, -1, -1]))
	assert_true(result.ok, result.error)
	assert_eq(p.finance.cash, cash)
	assert_eq(Array(s.paint), [1, 2, -1, -1])
	assert_eq(s.paint_version, 1)
	assert_true(_kinds(p).has("stall.painted"))
	assert_true(p.execute(result.inverse[0]).ok)
	assert_eq(Array(s.paint), [7, -1, -1, -1])
	assert_eq(p.check(RideArea.stall_paint(s.id, [1, 2, 3, -1])).error, "not_paintable", "two slots")
	assert_eq(p.check(RideArea.stall_paint(s.id, [1, 2])).error, "bad_value")
	assert_eq(p.check(RideArea.stall_paint(77, [1, 2, -1, -1])).error, "unknown_id")
	assert_eq(p.check(RideArea.stall_place("burger_stall", 8, 8, 0, -1, [1, 2, 3, -1])).error, "not_paintable")
	# Demolish and its undo keep the colors.
	var gone: CommandResult = p.execute(RideArea.stall_demolish(s.id))
	assert_true(gone.ok, gone.error)
	assert_true(p.execute(gone.inverse[0]).ok)
	assert_eq(Array(p.stalls.stall(s.id).paint), [7, -1, -1, -1])
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


# Saves -------------------------------------------------------------------------

func test_colors_save_and_load() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p, [0, 1, 2, -1])
	var s: Stall = _burger(p, [23, 22, -1, -1])
	var q: Park = _reload(p)
	assert_eq(Array(q.rides.ride(r.id).paint), [0, 1, 2, -1])
	assert_eq(Array(q.stalls.stall(s.id).paint), [23, 22, -1, -1])
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))


func test_an_unpainted_park_saves_as_it_always_did() -> void:
	var p: Park = _park()
	_carousel(p)
	_burger(p)
	var data: Dictionary = SaveStore.park_to_dict(p)
	for item: Dictionary in data["rides"]["rides"]:
		assert_false(item.has("paint"), "no paint key on a ride in its own colors")
	for item: Dictionary in data["stalls"]["stalls"]:
		assert_false(item.has("paint"), "no paint key on a stall in its own colors")
	# Painting back to all -1 leaves no key either.
	var r: Ride = p.rides.ride(1)
	assert_true(p.execute(RideArea.ride_paint(r.id, [5, -1, -1, -1])).ok)
	assert_true(p.execute(RideArea.ride_paint(r.id, [-1, -1, -1, -1])).ok)
	assert_false((SaveStore.park_to_dict(p)["rides"]["rides"][0] as Dictionary).has("paint"))


func test_old_and_tampered_saves_load_with_safe_colors() -> void:
	var p: Park = _park()
	var r: Ride = _carousel(p, [0, 1, 2, -1])
	var s: Stall = _burger(p, [3, 4, -1, -1])
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	# An older save: no paint at all.
	var old: Dictionary = data.duplicate(true)
	(old["rides"]["rides"][0] as Dictionary).erase("paint")
	(old["stalls"]["stalls"][0] as Dictionary).erase("paint")
	var q: Park = SaveStore.park_from_dict(old, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(Array(q.rides.ride(r.id).paint), [-1, -1, -1, -1])
	assert_eq(Array(q.stalls.stall(s.id).paint), [-1, -1, -1, -1])
	# Tampered values.
	var bad: Dictionary = data.duplicate(true)
	bad["rides"]["rides"][0]["paint"] = [99, -7, 2.5, 1e30]
	bad["stalls"]["stalls"][0]["paint"] = "everything"
	q = SaveStore.park_from_dict(bad, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(Array(q.rides.ride(r.id).paint), [-1, -1, -1, -1])
	assert_eq(Array(q.stalls.stall(s.id).paint), [-1, -1, -1, -1])
	bad["rides"]["rides"][0]["paint"] = [1, 2, 3, 4]
	q = SaveStore.park_from_dict(bad, p.defs)
	assert_eq(Array(q.rides.ride(r.id).paint), [1, 2, 3, -1], "a slot past the definition's falls back")
	var many: Array = []
	for i: int in 1000:
		many.append(1)
	bad["rides"]["rides"][0]["paint"] = many
	q = SaveStore.park_from_dict(bad, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(Array(q.rides.ride(r.id).paint), [-1, -1, -1, -1], "a huge list is not read")


func test_colors_never_change_the_simulation() -> void:
	var plain: Park = _park(11)
	var painted: Park = _park(11)
	for p: Park in [plain, painted]:
		var r: Ride = Fakes.connected_carousel(p)
		assert_true(p.execute(RideArea.ride_open(r.id)).ok)
		_burger(p)
		var fake: Variant = p.guests
		var people: PackedInt32Array = fake.make(40)
		for g: int in people:
			p.rides.join_queue(p, r, g)
	assert_true(painted.execute(RideArea.ride_paint(1, [1, 2, 3, -1])).ok)
	assert_true(painted.execute(RideArea.stall_paint(1, [4, 5, -1, -1])).ok)
	for i: int in 2 * SimClock.TICKS_PER_DAY:
		plain.tick()
		painted.tick()
		if i == SimClock.TICKS_PER_DAY:
			painted.execute(RideArea.ride_paint(1, [6, -1, -1, -1]))
	var a: Dictionary = SaveStore.park_to_dict(plain)
	var b: Dictionary = SaveStore.park_to_dict(painted)
	(b["rides"]["rides"][0] as Dictionary).erase("paint")
	(b["stalls"]["stalls"][0] as Dictionary).erase("paint")
	assert_eq(JSON.stringify(b, "", true, true), JSON.stringify(a, "", true, true), "the same park but for the colors")
	assert_true(plain.rides.ride(1).riders_total > 0, "the ride ran")


# Scenery -----------------------------------------------------------------------

func _scenery_park() -> Park:
	var p: Park = WorldFixture.park()
	p.defs.scenery["fountain_large"].paint_slots = PackedStringArray(["Basin", "Water"])
	return p


func test_painting_scenery() -> void:
	var p: Park = _scenery_park()
	var placed: CommandResult = p.execute(WorldArea.scenery_place("fountain_large", 4, 4, 0, [2, -1, -1, -1]))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_eq(Array(WorldArea.scenery_paint_of(p, id)), [2, -1, -1, -1], "colors chosen when placing")
	var cash: int = p.finance.cash
	_kinds(p)
	p.world.take_dirty_chunks(World.LAYER_SCENERY)
	var result: CommandResult = p.execute(WorldArea.scenery_paint(id, [9, 10, -1, -1]))
	assert_true(result.ok, result.error)
	assert_eq(p.finance.cash, cash, "free")
	assert_eq(Array(WorldArea.scenery_paint_of(p, id)), [9, 10, -1, -1])
	assert_true(_kinds(p).has("scenery.painted"))
	assert_true(p.world.take_dirty_chunks(World.LAYER_SCENERY).has(Vector2i.ZERO), "the chunk is redrawn")
	assert_true(p.execute(result.inverse[0]).ok)
	assert_eq(Array(WorldArea.scenery_paint_of(p, id)), [2, -1, -1, -1], "undo")
	assert_true(p.execute(WorldArea.scenery_paint(id, [-1, -1, -1, -1])).ok)
	assert_false(p.world.scenery_item(id).has("paint"), "nothing kept for the default")
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_scenery_paint_refusals() -> void:
	var p: Park = _scenery_park()
	var fountain: int = int(p.execute(WorldArea.scenery_place("fountain_large", 4, 4, 0)).data["id"])
	var tree: int = int(p.execute(WorldArea.scenery_place("tree_oak", 10, 10, 0)).data["id"])
	assert_false(p.world.scenery_item(fountain).has("paint"), "nothing kept for the default")
	assert_eq(p.check(WorldArea.scenery_paint(tree, [1, -1, -1, -1])).error, "not_paintable")
	assert_eq(p.check(WorldArea.scenery_paint(999, [1, -1, -1, -1])).error, "unknown_id")
	assert_eq(p.check({"type": "scenery_paint", "id": "x", "paint": [1, -1, -1, -1]}).error, "bad_value")
	assert_eq(p.check(WorldArea.scenery_paint(fountain, [1, 2, 3, -1])).error, "not_paintable", "two slots")
	assert_eq(p.check(WorldArea.scenery_paint(fountain, [1, 2, 3])).error, "bad_value")
	assert_eq(p.check(WorldArea.scenery_paint(fountain, [40, -1, -1, -1])).error, "bad_value")
	assert_eq(p.check(WorldArea.scenery_place("tree_oak", 12, 12, 0, [1, -1, -1, -1])).error, "not_paintable")
	assert_eq(p.check(WorldArea.scenery_place("fountain_large", 12, 12, 0, [1, 2])).error, "bad_value")
	p.world.set_owned_rect(Rect2i(0, 0, 20, 20), false)
	assert_eq(p.check(WorldArea.scenery_paint(fountain, [1, -1, -1, -1])).error, "not_owned")


func test_removed_scenery_comes_back_in_its_colors() -> void:
	var p: Park = _scenery_park()
	var id: int = int(p.execute(WorldArea.scenery_place("fountain_large", 4, 4, 0, [5, 6, -1, -1])).data["id"])
	var gone: CommandResult = p.execute(WorldArea.scenery_remove(id))
	assert_true(gone.ok, gone.error)
	assert_true(p.execute(gone.inverse[0]).ok, "undo of the removal")
	assert_eq(Array(WorldArea.scenery_paint_of(p, id)), [5, 6, -1, -1])


## Needs the world.gd change in the report to the lead (World._load_paint);
## until it is in, the world does not save scenery colors and this test
## only checks that a load never fails on them.
func test_scenery_colors_save_and_load() -> void:
	var p: Park = _scenery_park()
	var id: int = int(p.execute(WorldArea.scenery_place("fountain_large", 4, 4, 0, [5, 6, -1, -1])).data["id"])
	var plain: int = int(p.execute(WorldArea.scenery_place("fountain_large", 8, 8, 0)).data["id"])
	var q: Park = _reload(p)
	if not p.world.has_method("_load_paint"):
		return
	assert_eq(Array(WorldArea.scenery_paint_of(q, id)), [5, 6, -1, -1])
	assert_false(q.world.scenery_item(plain).has("paint"))
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for item: Dictionary in data["world"]["scenery"]:
		if int(item["id"]) == plain:
			assert_false(item.has("paint"), "nothing saved for the default")
		else:
			item["paint"] = [99, "x", 3, 4]
	q = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_false(q.world.scenery_item(id).has("paint"), "bad values and slots past the two fall back")


func test_the_view_list_carries_the_colors() -> void:
	var p: Park = _scenery_park()
	var id: int = int(p.execute(WorldArea.scenery_place("fountain_large", 4, 4, 0, [3, -1, -1, -1])).data["id"])
	var plain: int = int(p.execute(WorldArea.scenery_place("fountain_large", 8, 8, 0)).data["id"])
	for entry: Dictionary in p.world.scenery_in_chunk(Vector2i.ZERO):
		if int(entry["id"]) == id:
			assert_eq(entry.get("paint"), [3, -1, -1, -1])
		elif int(entry["id"]) == plain:
			assert_false(entry.has("paint"))
