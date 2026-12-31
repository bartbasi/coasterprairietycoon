# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The guest panel's group line, the editor's groups rule and the words for a
## ride that is not for small children.

var defs: DefLibrary


func before_each() -> void:
	UiSettings.persist = false
	defs = DefLoader.new().load_all()


func _info(kind: String, others: Array[int], waiting: bool) -> Dictionary:
	return {"kind": kind, "others": PackedInt32Array(others), "waiting": waiting, "leader": 1, "waiting_for": PackedInt32Array()}


func test_group_words() -> void:
	assert_eq(UiGuestPanel.group_words({}), "")
	assert_eq(UiGuestPanel.group_words(_info("family", [2, 3, 4], false)), "With a family of 4.")
	assert_eq(UiGuestPanel.group_words(_info("teens", [2, 3], false)), "With 2 friends.")
	assert_eq(UiGuestPanel.group_words(_info("teens", [2], false)), "With 1 friend.")
	assert_eq(UiGuestPanel.group_words(_info("couple", [2], false)), "With a partner.")
	assert_eq(UiGuestPanel.group_words(_info("family", [2, 3], true)), "With a family of 3. Waiting for the others.")


func test_a_tap_steps_round_the_group() -> void:
	# Members 4, 7 and 9. Each one's info lists the other two.
	assert_eq(UiGuestPanel.next_member(4, _info("family", [7, 9], false)), 7)
	assert_eq(UiGuestPanel.next_member(7, _info("family", [4, 9], false)), 9)
	assert_eq(UiGuestPanel.next_member(9, _info("family", [4, 7], false)), 4)
	assert_eq(UiGuestPanel.next_member(3, {}), 0)


func test_the_editor_shows_the_groups_rule() -> void:
	var found: bool = false
	for t: Array in UiEditorWords.TOGGLES:
		if t[0] == "groups":
			found = true
			assert_eq(t[1], "Guests come in groups")
			assert_eq(t[2], "Families, couples and friends stay together.")
	assert_true(found)


func test_a_ride_for_big_riders_says_so() -> void:
	var park: Park = Park.new(defs, 3)
	park.scenario.start(park, defs.scenario("sandbox_meadow"))
	var entries: Array[Dictionary] = UiCatalog.build_entries(park, defs)
	var said: int = 0
	var plain: int = 0
	for e: Dictionary in entries:
		if e["kind"] != "ride":
			continue
		var def: RideDef = defs.rides[str(e["id"])]
		if def.small_riders:
			assert_false(str(e["stat"]).contains("Not for small children"), def.id)
			plain += 1
		else:
			assert_true(str(e["stat"]).contains("Not for small children"), def.id)
			said += 1
	assert_true(said > 0 and plain > 0, "said %d plain %d" % [said, plain])
