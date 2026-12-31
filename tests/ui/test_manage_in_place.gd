# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The management pages update their numbers in place. A page is rebuilt only
## when its list changes, and never while a button on it is held.

var park: Park
var manage: UiManageScreen


func before_each() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 77)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))
	assert_true(park.execute(RideArea.ride_place("carousel", 19, 27, 0)).ok)
	assert_true(park.execute(StaffArea.staff_hire("handyman")).ok)
	manage = UiManageScreen.new(park, "finance")


func after_each() -> void:
	manage.free()


## The first widget under the page: a new one means the page was rebuilt.
func _first() -> Node:
	return manage._content.get_child(0)


func _page_buttons(node: Node, out: Array[UiButton]) -> void:
	for child: Node in node.get_children():
		if child is UiButton:
			out.append(child)
		_page_buttons(child, out)


func test_every_page_keeps_its_widgets_while_numbers_change() -> void:
	for key: String in ["finance", "guests", "staff", "rides", "goal"]:
		manage.show_tab(key)
		var before: Node = _first()
		var ride: Ride = park.rides.ride(park.rides.ids[0])
		park.finance.cash += 12345
		ride.riders_this_month += 3
		for i: int in 5:
			park.clock.tick += 40
			manage.refresh(false)
		assert_true(_first() == before, "%s page was rebuilt for a number" % key)


func test_numbers_show_the_new_values() -> void:
	manage.show_tab("finance")
	var cash: Label = manage._bound["cash"]
	var was: String = cash.text
	park.finance.cash += 100000
	manage.refresh(false)
	assert_ne(cash.text, was, "the cash label moved")
	assert_eq(cash.text, UiKit.money(park.finance.cash))
	manage.show_tab("rides")
	var ride: Ride = park.rides.ride(park.rides.ids[0])
	ride.riders_this_month = 41
	manage.refresh(false)
	var cards: Array[Node] = manage._content.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n is UiRideCard)
	assert_true(cards.size() > 0)
	var first_card: UiRideCard = cards[0] as UiRideCard
	assert_true(first_card.detail_label.text.contains("41 "), first_card.detail_label.text)


func test_a_new_ride_rebuilds_the_rides_page() -> void:
	manage.show_tab("rides")
	var before: Node = _first()
	assert_true(park.execute(RideArea.ride_place("carousel", 24, 27, 0)).ok)
	manage.refresh(false)
	assert_false(_first() == before, "the list changed, so the page is rebuilt")
	var buttons: Array[UiButton] = []
	_page_buttons(manage._content, buttons)
	assert_true(buttons.size() >= 2)


func test_a_held_button_is_never_freed() -> void:
	manage.show_tab("rides")
	var buttons: Array[UiButton] = []
	_page_buttons(manage._content, buttons)
	var held: UiButton = buttons[0]
	held._down = true
	assert_true(park.execute(RideArea.ride_place("carousel", 24, 27, 0)).ok)
	manage.refresh(false)
	assert_true(manage._content.is_ancestor_of(held), "the held button stays")
	held._down = false
	manage.refresh(false)
	assert_false(manage._content.is_ancestor_of(held), "rebuilt once it is let go")


func test_hiring_updates_the_staff_list_and_the_title() -> void:
	manage.show_tab("staff")
	var title: Label = manage._bound["title"]
	assert_eq(title.text, "Your staff (1)")
	assert_true(park.execute(StaffArea.staff_hire("mechanic")).ok)
	manage.refresh(false)
	assert_true(manage._bound["title"].text == "Your staff (2)")
