# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A sign with your own words (FEATURES F12): scenery_text, cleaning, the
## 24 character limit, undo, remove and restore, save and load.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _sign(park: Park) -> int:
	var r: CommandResult = park.execute(WorldArea.scenery_place("text_sign", 4, 12, 0))
	assert_true(r.ok, "sign: %s" % r.error)
	return int(r.data.get("id", 0))


func test_the_words_are_cleaned_and_cut() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _sign(park)
	var cash: int = park.finance.cash
	var r: CommandResult = park.execute(WorldArea.scenery_text(id, "Welcome\nto\t\u0007Grandpa's   Park and more words"))
	assert_true(r.ok, r.error)
	var text: String = str(park.world.scenery_item(id).get("text", ""))
	assert_eq(text, "Welcome to Grandpa's Par")
	assert_eq(text.length(), WorldArea.SIGN_TEXT_MAX)
	assert_eq(park.finance.cash, cash, "free")


func test_undo_gives_the_old_words_back() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _sign(park)
	park.execute(WorldArea.scenery_text(id, "Coasters this way"))
	var r: CommandResult = park.execute(WorldArea.scenery_text(id, "Food"))
	for c: Dictionary in r.inverse:
		var undo: Dictionary = c.duplicate()
		undo["sum_checked"] = true
		assert_true(park.execute(undo).ok)
	assert_eq(str(park.world.scenery_item(id).get("text", "")), "Coasters this way")
	park.execute(WorldArea.scenery_text(id, "   "))
	assert_false(park.world.scenery_item(id).has("text"), "empty keeps no text")


func test_only_signs_take_words() -> void:
	var park: Park = Fixture.make_park()
	var tree: CommandResult = park.execute(WorldArea.scenery_place("tree_oak", 6, 12, 0))
	assert_true(tree.ok)
	var r: CommandResult = park.execute(WorldArea.scenery_text(int(tree.data["id"]), "Hi"))
	assert_eq(r.error, "not_a_sign")
	assert_false(park.check({"type": "scenery_text", "id": _sign(park), "text": 5}).ok, "text must be text")


func test_words_survive_remove_and_undo() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _sign(park)
	park.execute(WorldArea.scenery_text(id, "Hello"))
	var gone: CommandResult = park.execute(WorldArea.scenery_remove(id))
	assert_true(gone.ok)
	for c: Dictionary in gone.inverse:
		var undo: Dictionary = c.duplicate()
		undo["sum_checked"] = true
		assert_true(park.execute(undo).ok)
	assert_eq(str(park.world.scenery_item(id).get("text", "")), "Hello")


func test_save_and_load_keep_the_words_and_clean_them_again() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _sign(park)
	park.execute(WorldArea.scenery_text(id, "Night Owl this way"))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))
	var back: Park = SaveStore.park_from_dict(data, Fixture.library())
	assert_not_null(back, SaveStore.last_error)
	assert_eq(str(back.world.scenery_item(id).get("text", "")), "Night Owl this way")
	assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(park))
	# A tampered save: too long, with a control character.
	for item: Variant in data["world"]["scenery"]:
		if int(item["id"]) == id:
			item["text"] = "A\u0001B" + "x".repeat(500)
	var tampered: Park = SaveStore.park_from_dict(data, Fixture.library())
	assert_not_null(tampered)
	var text: String = str(tampered.world.scenery_item(id).get("text", ""))
	assert_eq(text.length(), WorldArea.SIGN_TEXT_MAX)
	assert_false(text.contains("\u0001"))


func test_an_old_save_without_words_loads() -> void:
	var park: Park = Fixture.make_park()
	var id: int = _sign(park)
	var back: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park))), Fixture.library())
	assert_not_null(back)
	assert_false(back.world.scenery_item(id).has("text"))
