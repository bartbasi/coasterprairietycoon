# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The research reads that go over the whole list (current, remaining) use
## lookup sets so a long list stays quick. They must give exactly what the
## plain way gives: is_locked() on every item, in order.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A sandbox researched from scratch: every ride, stall, theme and feature.
func _park() -> Park:
	var def: ScenarioDef = ScenarioDef.make_sandbox({"research": "scratch", "generator": 1})
	ScenarioState.fill_sandbox_research(_defs(), def)
	var p: Park = Park.new(_defs(), 5)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, def)
	return p


## The plain way: is_locked() item by item.
func _plain_remaining(p: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for id: String in p.research.items(p):
		if p.research.is_locked(p, id):
			out.append(id)
	return out


func _plain_current(p: Park) -> String:
	var any_on: bool = false
	for on: bool in p.research.priorities:
		any_on = any_on or on
	for id: String in p.research.items(p):
		if p.research.is_locked(p, id) and (not any_on or p.research.priorities[Research.CATEGORIES.find(Research.category_of(p, id))]):
			return id
	return ""


func _ids(list: Array[Dictionary]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for d: Dictionary in list:
		out.append(str(d["id"]))
	return out


func _same(p: Park, label: String) -> void:
	assert_eq(_ids(p.research.remaining(p)), _plain_remaining(p), "remaining, %s" % label)
	assert_eq(p.research.current(p), _plain_current(p), "current, %s" % label)


func test_the_quick_reads_match_the_plain_way() -> void:
	var p: Park = _park()
	var items: PackedStringArray = p.research.items(p)
	assert_true(items.size() > 100, "a long list: %d items" % items.size())
	_same(p, "at the start")
	# Some done, some named open, a theme or two done, a few repeats.
	for i: int in items.size():
		if i % 3 == 0:
			p.research.done.append(items[i])
		elif i % 7 == 0:
			p.scenario.def.available.append(items[i])
	_same(p, "part way")
	p.scenario.def.research.append(items[1])
	_same(p, "with a repeat in the list")
	# Scenery items of themes, some with their theme done or open.
	var keys: Array = _defs().scenery.keys()
	keys.sort()
	var added: int = 0
	for key: String in keys:
		if Research.theme_of(p, key) != "" and added < 12:
			p.scenario.def.research.append(key)
			if added % 3 == 1:
				p.scenario.def.available.append(key)
			added += 1
	assert_true(added > 0, "themed scenery to test")
	_same(p, "with themed scenery in the list")
	p.research.priorities = [false, true, false, true, false, false, true]
	_same(p, "some categories off")
	p.research.priorities = [false, false, false, false, false, false, false]
	_same(p, "all off")
	p.research.opening = true
	_same(p, "while the scenario's own park is laid out")
	p.research.opening = false
	for id: String in items:
		if not p.research.done.has(id):
			p.research.done.append(id)
	_same(p, "everything done")
	assert_eq(p.research.current(p), "")
