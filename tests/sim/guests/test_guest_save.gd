# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guest store save, load, and the continuation rule (ARCHITECTURE 5.8, 11).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## A busy little park: a carousel, a burger stall, a bin and a bench, staff,
## and a few game minutes of arrivals.
func _busy_park(seed_value: int) -> Park:
	var park: Park = Fixture.make_park(seed_value)
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	if placed.ok:
		var id: int = int(placed.data["id"])
		park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2))
		park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2))
		park.execute(RideArea.ride_open(id))
	park.execute(RideArea.stall_place("burger_stall", 11, 13, 1))
	park.world.set_item(Fixture.node_at(park, Vector2i(12, 16)), 1, "litter_bin", true, 0, 0)
	park.world.set_item(Fixture.node_at(park, Vector2i(8, 14)), 0, "bench", false, 0, 0)
	park.execute(StaffArea.staff_hire("handyman"))
	park.execute(StaffArea.staff_hire("mechanic"))
	for i: int in 30:
		park.guests._spawn(park, 0)
	return park


func _text(data: Dictionary) -> String:
	return JSON.stringify(data, "", true, true)


func test_guest_store_round_trips_through_json() -> void:
	var park: Park = _busy_park(5)
	Fixture.run(park, 3000)
	assert_true(park.guests.ids.size() > 0)
	var text: String = _text(park.guests.to_dict())
	var copy: GuestStore = GuestStore.new()
	assert_true(copy.from_dict(park, JSON.parse_string(text)))
	assert_eq(_text(copy.to_dict()), text)


func test_continuation_matches_the_park_that_was_never_saved() -> void:
	var a: Park = _busy_park(9)
	Fixture.run(a, 2417)
	var text: String = _text(SaveStore.park_to_dict(a))
	var b: Park = SaveStore.park_from_dict(JSON.parse_string(text), a.defs)
	assert_not_null(b, "loaded: %s" % SaveStore.last_error)
	if b == null:
		return
	assert_eq(_text(b.guests.to_dict()), _text(a.guests.to_dict()), "guests equal after load")
	assert_eq(_text(b.staff.to_dict()), _text(a.staff.to_dict()), "staff equal after load")
	for i: int in 3000:
		a.tick()
		b.tick()
	assert_eq(_text(b.guests.to_dict()), _text(a.guests.to_dict()), "guests equal after running on")
	assert_eq(_text(b.staff.to_dict()), _text(a.staff.to_dict()), "staff equal after running on")
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a), "whole park equal after running on")


func test_same_seed_same_guests() -> void:
	var a: Park = _busy_park(21)
	var b: Park = _busy_park(21)
	Fixture.run(a, 4000)
	Fixture.run(b, 4000)
	assert_eq(_text(a.guests.to_dict()), _text(b.guests.to_dict()))


func test_bad_guest_data_is_refused_or_dropped() -> void:
	var park: Park = Fixture.make_park()
	var store: GuestStore = GuestStore.new()
	assert_false(store.from_dict(park, {"guests": 5}), "guests must be a list")
	var ok: bool = store.from_dict(park, {"guests": [
		{"id": 1, "state": 99, "hunger": 1e300, "cash": -5, "thoughts": [{"id": "T999", "subject": 0, "tick": 0}], "seg_a": [1e30, 0, 0]},
		{"id": 1},
		{"id": "two"},
		{"id": 3, "name": "x".repeat(1000), "wake_tick": 40, "inside": true},
	], "wheel": [[40, [3, 3, 7]], ["a", []]], "next_id": -4})
	assert_true(ok)
	assert_eq(store.ids, PackedInt32Array([1, 3]), "duplicate and bad ids dropped")
	var g: Guest = store.guest(1)
	assert_eq(g.state, Guest.State.WANDERING, "bad state falls back")
	assert_eq(g.hunger, 0)
	assert_eq(g.cash, 0)
	assert_eq(g.thoughts.size(), 0, "unknown thought dropped")
	assert_eq(g.seg_a, Vector3.ZERO, "far position refused")
	assert_eq(store.guest(3).name, "Guest", "overlong name refused")
	assert_eq(store.next_id, 4)
	assert_eq(store.in_park, 1)
