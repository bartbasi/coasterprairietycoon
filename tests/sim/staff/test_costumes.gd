# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Entertainer costumes (DESIGN 12.5, 18.6): the theme most common in the
## zone at hiring, else the plain bear; a command to change it; saved.

const Costumes: GDScript = preload("res://src/models/staff/costumes.gd")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
		_lib.scenario("clover_meadow_slice").available = PackedStringArray()
	return _lib


func _park() -> Park:
	var p: Park = Park.new(_defs(), 8)
	p.scenario.start(p, _defs().scenario("clover_meadow_slice"))
	p.finance.add(p, "L01", 100000000)
	return p


func _place(p: Park, def_id: String, tiles: Array[Vector2i]) -> void:
	for t: Vector2i in tiles:
		var r: CommandResult = p.execute(WorldArea.scenery_place(def_id, t.x, t.y, 0))
		assert_true(r.ok, "%s at %s: %s" % [def_id, t, r.error])


func _hire(p: Park, kind: String = "entertainer") -> StaffMember:
	var r: CommandResult = p.execute(StaffArea.staff_hire(kind))
	assert_true(r.ok, r.error)
	return p.staff.member(int(r.data.get("id", 0)))


func test_the_list_matches_the_costume_models() -> void:
	assert_eq(Array(StaffStore.COSTUMES), Array(Costumes.IDS))
	assert_eq(StaffStore.COSTUME_THEMES.size(), StaffStore.COSTUMES.size())
	var themes: Dictionary = {}
	for def_id: String in _defs().scenery.keys():
		themes[_defs().scenery[def_id].theme] = true
	for theme: String in StaffStore.COSTUME_THEMES:
		assert_true(theme == "" or themes.has(theme), "%s is a scenery theme" % theme)
	assert_eq(StaffStore.COSTUME_THEMES[0], "", "the bear is plain")
	assert_eq(StaffStore.PLAIN_COSTUME, StaffStore.COSTUMES[0])


func test_hired_in_the_theme_most_common_in_the_park_or_plain() -> void:
	var p: Park = _park()
	assert_eq(_hire(p).costume, "costume_bear", "no themed scenery: plain")
	assert_eq(_hire(p, "handyman").costume, StaffStore.PLAIN_COSTUME)
	_place(p, "pirate_chest", [Vector2i(30, 33), Vector2i(31, 33)])
	_place(p, "space_beacon", [Vector2i(30, 35), Vector2i(31, 35)])
	assert_eq(_hire(p).costume, "costume_robot", "a tie goes to the earlier costume")
	_place(p, "pirate_anchor", [Vector2i(32, 33)])
	assert_eq(_hire(p).costume, "costume_pirate", "three pirate items beat two space items")
	var zone: PackedInt32Array = PackedInt32Array([StaffStore.cell_of(Vector2i(30, 35))])
	var here: String = StaffStore.costume_for(p, zone)
	assert_true(here == "costume_robot" or here == "costume_pirate", "a zone counts only its own cells")
	assert_eq(StaffStore.costume_for(p, PackedInt32Array([0])), "costume_bear", "a corner cell with nothing themed")


func test_the_command_changes_it_and_refuses_the_rest() -> void:
	var p: Park = _park()
	var e: StaffMember = _hire(p)
	var h: StaffMember = _hire(p, "handyman")
	var ok: CommandResult = p.execute(StaffArea.staff_costume(e.id, "costume_wizard"))
	assert_true(ok.ok, ok.error)
	assert_eq(ok.cost, 0, "free")
	assert_eq(e.costume, "costume_wizard")
	assert_eq(p.execute(StaffArea.staff_costume(h.id, "costume_wizard")).error, "wrong_kind")
	assert_eq(p.execute(StaffArea.staff_costume(9999, "costume_wizard")).error, "unknown_id")
	assert_eq(p.execute(StaffArea.staff_costume(e.id, "costume_dragon")).error, "bad_value")
	assert_eq(p.execute({"type": "staff_costume", "id": e.id, "costume": 3}).error, "bad_value")
	assert_eq(p.execute({"type": "staff_costume", "id": "1", "costume": "costume_duck"}).error, "unknown_id")
	assert_eq(e.costume, "costume_wizard", "nothing changed")


func test_saved_loaded_and_older_saves_wear_the_bear() -> void:
	var p: Park = _park()
	var e: StaffMember = _hire(p)
	p.execute(StaffArea.staff_costume(e.id, "costume_cupcake"))
	var h: StaffMember = _hire(p, "handyman")
	for i: int in 200:
		p.tick()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var q: Park = SaveStore.park_from_dict(data.duplicate(true), _defs())
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_eq(q.staff.member(e.id).costume, "costume_cupcake")
	for entry: Dictionary in (data["staff"] as Dictionary)["members"]:
		assert_eq(entry.has("costume"), int(entry["id"]) == e.id, "only entertainers save one")
	for bad: Variant in [null, "costume_dragon", 7, ["costume_duck"]]:
		var old: Dictionary = data.duplicate(true)
		for entry: Dictionary in (old["staff"] as Dictionary)["members"]:
			if bad == null:
				entry.erase("costume")
			elif int(entry["id"]) == e.id:
				entry["costume"] = bad
		var r: Park = SaveStore.park_from_dict(old, _defs())
		assert_not_null(r, SaveStore.last_error)
		if r != null:
			assert_eq(r.staff.member(e.id).costume, "costume_bear", str(bad))
			assert_eq(r.staff.member(h.id).costume, StaffStore.PLAIN_COSTUME)


func test_same_seed_same_park() -> void:
	var a: Park = _park()
	var b: Park = _park()
	for p: Park in [a, b]:
		_place(p, "space_beacon", [Vector2i(30, 35)])
		_hire(p)
		for i: int in 100:
			p.tick()
	assert_eq(a.staff.member(1).costume, "costume_robot")
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
