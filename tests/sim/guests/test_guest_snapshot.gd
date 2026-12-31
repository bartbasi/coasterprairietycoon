# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The guest copy for a save in slices (GuestSnapshot): it lists every Guest
## field, it rebuilds exactly what GuestStore.to_dict() makes, in one go or
## in slices, on a worker while the park goes on, it is never touched by
## what happens after it, a guest gone mid copy breaks it, and taking it
## changes nothing in the park.

const BUSY: String = "res://tests/save/fixtures/format_5_busy.json"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _busy() -> Park:
	var park: Park = SaveStore._load_file(ProjectSettings.globalize_path(BUSY), _defs())
	assert_not_null(park, SaveStore.last_error)
	return park


func _text(v: Variant) -> String:
	return JSON.stringify(v, "", true, true)


func _fields() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in Guest.new().get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.append(p)
	return out


## A value unlike the default for this property, or null for a type the
## copy does not know.
func _odd_value(p: Dictionary, n: int, g: Guest) -> Variant:
	match int(p["type"]):
		TYPE_INT:
			return 1000 + 37 * n
		TYPE_BOOL:
			return not bool(g.get(str(p["name"])))
		TYPE_STRING:
			return "s%d" % n
		TYPE_VECTOR3:
			return Vector3(n, 2.5, -n)
		TYPE_PACKED_INT32_ARRAY:
			return PackedInt32Array([n, 7, -3])
		TYPE_PACKED_INT64_ARRAY:
			return PackedInt64Array([n, 1 << 40])
		TYPE_PACKED_STRING_ARRAY:
			return PackedStringArray(["a%d" % n, "b"])
		TYPE_DICTIONARY:
			var counts: Dictionary[int, int] = {n: 5, 3: n}
			return counts
		TYPE_ARRAY:
			var thoughts: Array[Dictionary] = [{"id": "T%02d" % (n % 90), "subject": n, "tick": 40 + n}, {"id": "T01", "subject": 0, "tick": 3}]
			return thoughts
	return null


func _one_guest_store(g: Guest) -> GuestStore:
	var store: GuestStore = GuestStore.new()
	store.by_id[g.id] = g
	store.ids = PackedInt32Array([g.id])
	return store


func _rebuilt(store: GuestStore) -> Array:
	var snap: GuestSnapshot = GuestSnapshot.new()
	snap.begin(store)
	snap.take_rest(store)
	return snap.guests_out()


func test_every_guest_field_is_in_the_copy_and_comes_back_the_same() -> void:
	var listed: PackedStringArray = PackedStringArray()
	for list: PackedStringArray in [GuestSnapshot.INTS, GuestSnapshot.BOOLS, GuestSnapshot.STRINGS, GuestSnapshot.VECTORS,
			GuestSnapshot.LISTS_32, GuestSnapshot.LISTS_64, GuestSnapshot.LISTS_TEXT, GuestSnapshot.COUNTS]:
		listed.append_array(list)
	listed.append("thoughts")
	var fields: Array[Dictionary] = _fields()
	assert_true(fields.size() > 50, "the guest's fields are found")
	for p: Dictionary in fields:
		assert_true(listed.has(str(p["name"])), "Guest.%s is in GuestSnapshot's lists" % p["name"])
	# One field at a time.
	var n: int = 0
	for p: Dictionary in fields:
		n += 1
		var g: Guest = Guest.new()
		g.id = 5
		var name: String = str(p["name"])
		var value: Variant = _odd_value(p, n, g)
		if value == null:
			fail("no odd value for Guest.%s of type %d" % [name, int(p["type"])])
			continue
		g.set(name, value)
		assert_eq(_text(g.get(name)), _text(value), "Guest.%s took the value" % name)
		var store: GuestStore = _one_guest_store(g)
		var back: Array = _rebuilt(store)
		assert_eq(back.size(), 1)
		if back.size() == 1:
			assert_eq(_text(back[0]), _text(store._guest_out(g)), "Guest.%s" % name)
	# All at once, every value different, so no two fields can swap.
	var all: Guest = Guest.new()
	n = 0
	for p: Dictionary in fields:
		n += 1
		var value: Variant = _odd_value(p, n, all)
		if value != null:
			all.set(str(p["name"]), value)
	assert_true(all.group_id != 0 and all.watch_until >= 0 and all.recipe != "" and all.group_turns > 0, "every optional part is written")
	var whole: GuestStore = _one_guest_store(all)
	var again: Array = _rebuilt(whole)
	assert_eq(_text(again), _text([whole._guest_out(all)]))


func test_the_copy_is_what_to_dict_makes_in_one_go_and_in_slices() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var store: GuestStore = park.guests
	assert_true(store.ids.size() > 20, "a busy park")
	var want: String = _text(store.to_dict())
	var ids_before: PackedInt32Array = store.ids.duplicate()
	for slice: int in [100000, 7, 1]:
		var snap: GuestSnapshot = GuestSnapshot.new()
		snap.begin(store)
		assert_eq(store.ids, ids_before, "the id list is back in place")
		var rounds: int = 0
		while not snap.take(store, slice):
			rounds += 1
		assert_true(snap.is_done() and not snap.broken)
		assert_true(_text(snap.to_dict()) == want, "slices of %d (%d rounds)" % [slice, rounds])
	var unfinished: GuestSnapshot = GuestSnapshot.new()
	unfinished.begin(store)
	unfinished.take(store, 3)
	assert_eq(unfinished.to_dict(), {}, "an unfinished copy gives nothing")


func test_what_happens_after_the_copy_never_reaches_it() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var store: GuestStore = park.guests
	var want: String = _text(store.to_dict())
	var snap: GuestSnapshot = GuestSnapshot.new()
	snap.begin(store)
	snap.take_rest(store)
	for id: int in store.ids:
		var g: Guest = store.by_id[id]
		g.cash += 1
		g.items.append("balloon")
		g.route.append(9)
		g.refusals.append(4)
		g.rides_ridden[999] = 1
		g.thoughts.insert(0, {"id": "T02", "subject": 1, "tick": 5})
		if not g.thoughts.is_empty():
			g.thoughts[g.thoughts.size() - 1]["tick"] = 123456
		g.seg_a.x += 1.0
	store.arrivals_today += 5
	store.left_today["tired"] = 77
	assert_true(_text(snap.to_dict()) == want, "the copy is as it was")


func test_a_guest_gone_while_copying_breaks_the_copy() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var store: GuestStore = park.guests
	var snap: GuestSnapshot = GuestSnapshot.new()
	snap.begin(store)
	snap.take(store, 2)
	var last: int = store.ids[store.ids.size() - 1]
	store.by_id.erase(last)
	snap.take_rest(store)
	assert_true(snap.broken)
	assert_eq(snap.to_dict(), {}, "a broken copy is never saved")
	assert_eq(snap.guests_out(), [])


func test_the_worker_builds_it_while_the_park_goes_on() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var want: String = _text(park.guests.to_dict())
	var snap: GuestSnapshot = GuestSnapshot.new()
	snap.begin(park.guests)
	snap.take_rest(park.guests)
	var worker: Thread = Thread.new()
	assert_eq(worker.start(snap.to_dict), OK)
	for i: int in 60:
		park.tick()
	park.events.drain()
	var got: Variant = worker.wait_to_finish()
	assert_true(_text(got) == want, "the worker's copy is the moment it was taken")


func test_taking_a_copy_changes_nothing_in_the_park() -> void:
	var a: Park = _busy()
	var b: Park = _busy()
	if a == null or b == null:
		return
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
	for round: int in 3:
		var snap: GuestSnapshot = GuestSnapshot.new()
		snap.begin(a.guests)
		while not snap.take(a.guests, 5):
			pass
		snap.to_dict()
		assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "round %d, right after" % round)
		for i: int in 40:
			a.tick()
			b.tick()
		a.events.drain()
		b.events.drain()
		assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "round %d, 40 ticks on" % round)
