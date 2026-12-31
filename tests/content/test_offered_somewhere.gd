# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every ride, coaster, stall and scenery item can be built somewhere in the
## campaign: it stands in the "available" or "research" list of at least one
## scenario, or it belongs to a theme ("theme_pirate" and so on) that at least
## one scenario opens or researches. A scenario with an empty "available" list
## (the sandbox) opens everything and so proves nothing; it is left out.


func test_every_item_is_offered_by_some_scenario() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var listed: Dictionary[String, bool] = {}
	var scenario_ids: Array[String] = []
	for id: String in lib.scenarios.keys():
		scenario_ids.append(id)
	scenario_ids.sort()
	var counted: int = 0
	for id: String in scenario_ids:
		var def: ScenarioDef = lib.scenarios[id]
		if def.available.is_empty():
			continue
		counted += 1
		for item: String in def.available:
			listed[item] = true
		for item: String in def.research:
			listed[item] = true
	assert_true(counted >= 20, "campaign scenarios with a list: %d" % counted)
	var missing: Array[String] = []
	var ids: Array[String] = []
	for id: String in lib.rides.keys():
		ids.append(id)
	for id: String in lib.stalls.keys():
		ids.append(id)
	ids.sort()
	for id: String in ids:
		if not listed.has(id):
			missing.append(id)
	var scenery_ids: Array[String] = []
	for id: String in lib.scenery.keys():
		scenery_ids.append(id)
	scenery_ids.sort()
	for id: String in scenery_ids:
		if listed.has(id):
			continue
		var item: SceneryDef = lib.scenery[id]
		var theme: String = Research.THEME_PREFIX + item.theme
		if Research.THEME_TIERS.has(item.theme) and listed.has(theme):
			continue
		missing.append(id)
	assert_true(missing.is_empty(), "offered by no scenario: %s" % ", ".join(missing))
