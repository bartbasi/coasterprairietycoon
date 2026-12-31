# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The guest store's list of full bins always matches the world: when a bin
## fills, is emptied, removed, put back by undo, loses its path, or is loaded.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## Fills the bin to one short of full, then a guest's container fills it.
func _fill_by_guest(park: Park, node: int, edge: int) -> void:
	park.world.paths.node(node).item_fill[edge] = GuestStore.BIN_SIZE - 1
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.container = true
	park.guests._second(park, g, park.clock.tick)
	assert_false(g.container, "the container went in the bin")
	assert_eq(park.world.paths.node(node).item_fill[edge], GuestStore.BIN_SIZE)


## Full bins counted straight from the world.
func _world_full(park: Park) -> int:
	var count: int = 0
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		for edge: int in 4:
			if n.items[edge] != "" and n.item_fill[edge] >= GuestStore.BIN_SIZE:
				count += 1
	return count


func _place_bin(park: Park, node: int) -> void:
	var placed: CommandResult = park.execute(WorldArea.item_place(node, 1, "litter_bin"))
	assert_true(placed.ok, placed.error)


func test_full_bin_count_follows_removal_and_undo() -> void:
	var park: Park = Fixture.make_park()
	var node: int = Fixture.node_at(park, Vector2i(12, 15))
	_place_bin(park, node)
	_fill_by_guest(park, node, 1)
	assert_eq(park.guests.full_bin_count(park), 1)
	var removed: CommandResult = park.execute(WorldArea.item_remove(node, 1))
	assert_true(removed.ok, removed.error)
	assert_eq(park.guests.full_bin_count(park), 0, "right at once, before a tick")
	park.tick()
	assert_eq(park.guests._full_bin_keys.size(), 0, "pruned on the next tick")
	for undo: Dictionary in removed.inverse:
		assert_true(park.execute(undo).ok)
	assert_eq(park.world.paths.node(node).items[1], "litter_bin", "the bin is back")
	park.tick()
	assert_eq(park.guests.full_bin_count(park), _world_full(park))
	assert_eq(park.guests.full_bin_count(park), 0, "a restored bin comes back empty")


func test_full_bin_count_follows_a_removed_path_and_an_emptying() -> void:
	var park: Park = Fixture.make_park()
	var node: int = Fixture.node_at(park, Vector2i(12, 15))
	_place_bin(park, node)
	_fill_by_guest(park, node, 1)
	park.world.paths.node(node).item_fill[1] = 0
	park.tick()
	assert_eq(park.guests._full_bin_keys.size(), 0, "an emptied bin drops out")
	_fill_by_guest(park, node, 1)
	assert_eq(park.guests.full_bin_count(park), 1)
	var removed: CommandResult = park.execute(WorldArea.path_remove([node]))
	assert_true(removed.ok, removed.error)
	park.tick()
	assert_eq(park.guests._full_bin_keys.size(), 0, "gone with its path")
	assert_eq(park.guests.full_bin_count(park), _world_full(park))


func test_full_bin_count_after_load() -> void:
	var park: Park = Fixture.make_park()
	var node: int = Fixture.node_at(park, Vector2i(12, 15))
	_place_bin(park, node)
	_fill_by_guest(park, node, 1)
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(loaded, SaveStore.last_error)
	if loaded == null:
		return
	assert_eq(loaded.guests.full_bin_count(loaded), 1)
	assert_eq(loaded.guests._full_bin_keys.size(), 1)
	assert_eq(loaded.guests.full_bin_count(loaded), _world_full(loaded))
