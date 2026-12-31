# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Scenery themes as research items (DESIGN 15.3, ROSTER 10): one item per
## theme, its tier from ROSTER, and placing refused while it is locked.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

static var _shared: DefLibrary
var _lib: DefLibrary


func before_each() -> void:
	if _shared == null:
		_shared = DefLoader.new().load_all()
	_lib = _shared


## The slice with a research list. Its "available" list names the Classic
## fairground pieces one by one and no pirate piece.
func _park(research: PackedStringArray, extra_available: PackedStringArray = PackedStringArray(),
		existing: Dictionary = {}) -> Park:
	# A copy, so the shared library stays as the files say.
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"].copy()
	def.research = research
	# The rule without "research_funding": the slice data names a level now.
	def.research_funding = ""
	def.available.append_array(extra_available)
	def.existing = existing
	var p: Park = Park.new(_lib, 3)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, def)
	return p


func _end_day(p: Park) -> void:
	p.clock.tick = (p.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
	p.research.end_day(p)
	p.clock.tick += 1


func test_each_theme_is_one_item_with_its_roster_tier() -> void:
	var p: Park = _park(PackedStringArray())
	var tiers: Dictionary = {"fairground": 200, "western": 200, "pirate": 320, "space": 480, "jungle": 320,
		"castle": 320, "spooky": 320, "candy": 480}
	for theme: String in ["fairground", "western", "pirate", "space", "jungle", "castle", "spooky", "candy"]:
		var id: String = "theme_" + theme
		assert_eq(Research.category_of(p, id), "scenery", id)
		assert_eq(Research.cost_of(p, id), int(tiers[theme]), id)
	assert_eq(Research.name_of(p, "theme_pirate"), "Pirate cove")
	assert_eq(Research.name_of(p, "theme_fairground"), "Classic fairground")
	assert_eq(Research.category_of(p, "theme_nothing"), "", "a theme this game does not have")
	assert_eq(Research.theme_of(p, "pirate_anchor"), "theme_pirate")
	assert_eq(Research.theme_of(p, "bench"), "", "no theme")
	assert_eq(Research.theme_of(p, "carousel"), "", "not scenery")


## Every theme the data uses has a tier and a name.
func test_every_theme_in_the_data_is_known() -> void:
	var ids: Array = _lib.scenery.keys()
	ids.sort()
	for id: Variant in ids:
		var item: SceneryDef = _lib.scenery[id]
		if item.theme != "":
			assert_true(Research.THEME_TIERS.has(item.theme), "%s: theme %s" % [str(id), item.theme])
			assert_true(Research.THEME_NAMES.has(item.theme), "%s: theme %s" % [str(id), item.theme])


func test_a_locked_theme_refuses_its_pieces_with_the_theme_name() -> void:
	var p: Park = _park(PackedStringArray(["theme_pirate"]))
	assert_true(p.research.is_locked(p, "theme_pirate"))
	assert_true(p.research.is_locked(p, "pirate_anchor"), "its pieces are locked too")
	assert_eq(p.research.locked_theme(p, "pirate_anchor"), "theme_pirate")
	assert_false(RideArea.is_available(p, "pirate_anchor"))
	var hash_before: String = SaveStore.state_hash(p)
	var r: CommandResult = p.execute(WorldArea.scenery_place("pirate_anchor", 30, 20, 0))
	assert_false(r.ok)
	assert_eq(r.error, "research")
	assert_eq(str(r.data.get("name", "")), "Pirate cove")
	assert_eq(str(r.data.get("theme", "")), "theme_pirate")
	assert_eq(SaveStore.state_hash(p), hash_before, "a refusal changes nothing")
	# Other scenery is not touched by the pirate lock.
	assert_eq(p.research.locked_theme(p, "fair_booth"), "")
	assert_true(p.execute(WorldArea.scenery_place("fair_booth", 30, 20, 0)).ok)
	assert_true(p.execute(WorldArea.scenery_place("bush_round", 32, 20, 0)).ok)


func test_researching_a_theme_opens_every_piece() -> void:
	var p: Park = _park(PackedStringArray(["theme_pirate"]))
	assert_eq(p.research.current(p), "theme_pirate")
	assert_eq(p.research.funding, Research.Funding.LOW, "a new park starts at Low")
	p.research.funding = Research.Funding.NORMAL
	var prog: Dictionary = p.research.progress(p)
	assert_eq(int(prog["cost"]), 320, "tier 2")
	assert_eq(str(prog["name"]), "Pirate cove")
	assert_eq(str(prog["category"]), "scenery")
	# 24 points a day at Normal: 13 days make 312, the 14th makes 336.
	for i: int in 13:
		_end_day(p)
	assert_true(p.research.is_locked(p, "pirate_anchor"))
	p.events.drain()
	_end_day(p)
	assert_true(p.research.is_done("theme_pirate"))
	assert_eq(p.research.points, 0, "nothing left, so the points stop")
	var names: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		if str(e["kind"]) == "park.research_done":
			names.append(str(e["data"]["name"]))
	assert_eq(names, PackedStringArray(["Pirate cove"]))
	var ids: Array = _lib.scenery.keys()
	ids.sort()
	for id: Variant in ids:
		if _lib.scenery[id].theme == "pirate":
			assert_false(p.research.is_locked(p, str(id)), str(id))
			assert_true(RideArea.is_available(p, str(id)), str(id))
	assert_true(p.execute(WorldArea.scenery_place("pirate_anchor", 30, 20, 0)).ok)


func test_a_theme_given_from_the_start_is_open() -> void:
	# Named as a theme in "available".
	var p: Park = _park(PackedStringArray(["theme_pirate"]), PackedStringArray(["theme_pirate"]))
	assert_false(p.research.is_locked(p, "theme_pirate"))
	assert_false(p.research.is_locked(p, "pirate_anchor"))
	assert_true(RideArea.is_available(p, "pirate_anchor"))
	assert_true(p.execute(WorldArea.scenery_place("pirate_anchor", 30, 20, 0)).ok)
	assert_eq(p.research.current(p), "", "nothing to research")
	# Named piece by piece, as the campaign files do: those pieces stay open
	# even with the theme in research.
	var q: Park = _park(PackedStringArray(["theme_fairground"]))
	assert_true(q.research.is_locked(q, "theme_fairground"))
	assert_false(q.research.is_locked(q, "fair_booth"))
	assert_true(q.execute(WorldArea.scenery_place("fair_booth", 30, 20, 0)).ok)


func test_a_theme_not_in_this_park_is_not_available() -> void:
	var p: Park = _park(PackedStringArray())
	var r: CommandResult = p.check(WorldArea.scenery_place("pirate_anchor", 30, 20, 0))
	assert_eq(r.error, "not_available", "no research and not listed")


func test_a_starting_park_may_hold_pieces_of_a_locked_theme() -> void:
	var existing: Dictionary = {"scenery": [{"def": "pirate_anchor", "x": 30, "y": 20, "rot": 0}]}
	var p: Park = _park(PackedStringArray(["theme_pirate"]), PackedStringArray(), existing)
	assert_eq(p.scenario.start_errors, PackedStringArray(), "placed without errors")
	assert_false(p.research.opening, "the start is over")
	assert_true(p.research.is_locked(p, "pirate_anchor"), "still locked for the player")
	assert_eq(p.check(WorldArea.scenery_place("pirate_anchor", 34, 20, 0)).error, "research")
	var anchors: int = 0
	for id: int in p.world.scenery_ids:
		if str(p.world.scenery_item(id).get("def", "")) == "pirate_anchor":
			anchors += 1
	assert_eq(anchors, 1, "the starting piece is there")


## The test builds open all 20 campaign parks: every piece a park names, and
## every piece of a theme it names, can be placed by the rules.
func test_every_campaign_park_keeps_its_listed_scenery_open() -> void:
	var ids: Array = _lib.scenarios.keys()
	ids.sort()
	for sid: Variant in ids:
		var def: ScenarioDef = _lib.scenarios[sid]
		if def.designer:
			continue
		var p: Park = Park.new(_lib, 5)
		p.guests = Fakes.FakeGuests.new()
		p.scenario.start(p, def)
		for item: String in def.available:
			if _lib.scenery.has(item):
				assert_false(p.research.is_locked(p, item), "%s: %s" % [str(sid), item])
				assert_true(RideArea.is_available(p, item), "%s: %s" % [str(sid), item])
			elif Research.theme_key(item) != "":
				assert_false(p.research.is_locked(p, item), "%s: %s" % [str(sid), item])


func test_a_player_scenario_may_list_a_theme() -> void:
	var loader: DefLoader = DefLoader.new()
	var good: ScenarioDef = loader.read_scenario({"id": "my_themes", "name": "Themes", "research": ["theme_pirate"],
		"available": ["theme_space"]}, _lib)
	assert_eq(loader.errors, PackedStringArray())
	assert_not_null(good)
	var bad: ScenarioDef = loader.read_scenario({"id": "my_themes", "name": "Themes", "research": ["theme_nothing"]}, _lib)
	assert_null(bad, "a theme the game does not have")


func test_the_theme_research_survives_save_and_load() -> void:
	var p: Park = _park(PackedStringArray(["theme_pirate", "theme_space"]))
	# The park plays a copy of the slice with its own research list. The
	# library holds it under its own id, as a file would, so the load merges
	# the saved rules with this list and not with the slice file's own
	# research (ScenarioRules.merged adds what today's file adds).
	p.scenario.def.id = "t_theme_research_save"
	_lib.scenarios[p.scenario.def.id] = p.scenario.def
	p.research.funding = Research.Funding.NORMAL
	for i: int in 14:
		_end_day(p)
	assert_true(p.research.is_done("theme_pirate"))
	var data: Dictionary = SaveStore.park_to_dict(p)
	var q: Park = SaveStore.park_from_dict(data, _lib)
	assert_not_null(q)
	if q == null:
		return
	assert_false(q.research.is_locked(q, "pirate_anchor"))
	assert_true(q.research.is_locked(q, "space_rocket"))
	assert_eq(q.research.current(q), "theme_space")
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
