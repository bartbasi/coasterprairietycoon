# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The guest panel says so when a guest has nothing on their mind.

const Fixture = preload("res://tests/ui/show_fixture.gd")


func test_an_empty_thought_list_says_so() -> void:
	var park: Park = Fixture.park(0)
	var guest_id: int = 0
	for chunk: int in 12:
		for i: int in 700:
			park.tick()
		for id: int in park.guests.ids:
			if park.guests.guest(id).inside:
				guest_id = id
				break
		if guest_id != 0:
			break
	assert_true(guest_id != 0, "a guest came in")
	park.guests.guest(guest_id).thoughts = []
	var panel: UiGuestPanel = UiGuestPanel.new(guest_id, park, null)
	panel.refresh()
	var found: bool = false
	for node: Node in panel._thought_box.get_children():
		if node is Label and (node as Label).text == "Nothing on their mind right now.":
			found = true
	assert_true(found, "the empty list has its line")
	panel.free()
