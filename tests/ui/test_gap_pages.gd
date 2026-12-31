# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The review gaps: the Rides tabs and sort chips, the guest list and the guests
## behind a thought, the guest Visit tab and the photo booth panel.

var park: Park
var manage: UiManageScreen


func before_each() -> void:
	UiSettings.persist = false
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 78)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))
	var placed: int = 0
	for y: int in range(20, 44, 5):
		for x: int in range(8, 40, 6):
			if placed < 3 and park.execute(RideArea.ride_place("carousel", x, y, 0)).ok:
				placed += 1
	manage = UiManageScreen.new(park, "rides")


func after_each() -> void:
	manage.free()
	UiSettings.persist = true


func _add_guests(count: int) -> void:
	for i: int in count:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.name = "Guest %d" % g.id
		g.inside = true
		g.happiness = (i * 7919) % 1000000
		g.cash = (i * 104729) % 9000
		g.arrived_tick = i
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)


func _find(node: Node, type_name: String, out: Array[Node]) -> void:
	for child: Node in node.get_children():
		if child.get_class() == type_name or (child.get_script() != null and (child.get_script() as Script).get_global_name() == type_name):
			out.append(child)
		_find(child, type_name, out)


# Rides ------------------------------------------------------------------------

func test_rides_sort_by_name_and_riders() -> void:
	var ids: Array[int] = []
	ids.assign(park.rides.ids)
	park.rides.ride(ids[0]).name = "Zebra"
	park.rides.ride(ids[1]).name = "apple"
	park.rides.ride(ids[2]).name = "Mango"
	var names: Array[String] = []
	for id: int in manage.rides_order("name"):
		names.append(park.rides.ride(id).name)
	assert_eq(names, ["apple", "Mango", "Zebra"], "name order ignores case")
	park.rides.ride(ids[2]).riders_this_month = 9
	assert_eq(manage.rides_order("riders")[0], ids[2])


func test_a_ride_never_tested_sorts_last_by_excitement() -> void:
	var ids: Array[int] = []
	ids.assign(park.rides.ids)
	park.rides.ride(ids[0]).excitement = -1
	park.rides.ride(ids[1]).excitement = 300
	park.rides.ride(ids[2]).excitement = 600
	var order: Array[int] = manage.rides_order("excitement")
	assert_eq(order, [ids[2], ids[1], ids[0]])


func test_ride_line_has_profit_and_riders_against_capacity() -> void:
	var r: Ride = park.rides.ride(park.rides.ids[0])
	r.excitement = 500
	r.riders_this_month = 4
	var line: String = manage.ride_line(r)
	assert_true(line.contains("Profit"), line)
	assert_true(line.contains("Excitement 5.00"), line)
	var cap: int = park.rides.capacity_per_month(park, r)
	if cap > 0:
		assert_true(line.contains("This month: 4 so far. Room for %d riders." % cap), line)
	r.riders_last_month = 90
	assert_true(manage.ride_line(r).contains("90 riders last month. This month: 4 so far."), manage.ride_line(r))
	r.riders_last_month = 0
	r.excitement = -1
	assert_false(manage.ride_line(r).contains("Excitement"), "a dash, not a number, before a test")


func test_the_first_days_of_a_month_do_not_read_as_a_fault() -> void:
	assert_eq(UiManageScreen.rider_words(0, 90, 144), "90 riders last month. This month: 0 so far.")
	assert_eq(UiManageScreen.rider_words(0, 0, 144), "This month: 0 so far. Room for 144 riders.")
	assert_eq(UiManageScreen.rider_words(7, 0, 0), "This month: 7 so far.")


func test_the_views_split_rides_stalls_and_facilities() -> void:
	manage._pick_rides_view("facilities")
	assert_eq(manage.rides_view, "facilities")
	assert_eq(manage.stalls_order(true).size(), 0)
	manage._pick_rides_view("stalls")
	assert_eq(manage.stalls_order(false).size(), 0)
	var texts: String = ""
	var labels: Array[Node] = []
	_find(manage._content, "Label", labels)
	for node: Node in labels:
		texts += (node as Label).text + "|"
	assert_true(texts.contains("No stalls or shops yet."), texts)


func test_a_sort_that_only_suits_rides_resets_on_the_stall_view() -> void:
	manage._pick_rides_sort("excitement")
	manage._pick_rides_view("stalls")
	assert_eq(manage.rides_sort, "need")


func test_sort_chips_are_48_dp_tall() -> void:
	var chips: Array[Node] = []
	_find(manage._content, "UiButton", chips)
	assert_true(chips.size() >= 9, "three views and six sorts")
	for node: Node in chips:
		assert_true((node as Control).custom_minimum_size.y >= UiScale.dp(48.0) - 1.0)


# Guest list -------------------------------------------------------------------

func test_a_list_of_two_thousand_builds_only_the_rows_in_view() -> void:
	_add_guests(2000)
	var list: UiGuestList = UiGuestList.new(park)
	assert_eq(list.shown.size(), 2000)
	assert_true(list.row_count() <= UiGuestList.ROWS_IN_VIEW + UiGuestList.SPARE_ROWS * 2)
	assert_true(list.rows_shown() <= list.row_count())
	list.free()


func test_the_list_sorts_by_happiness_cash_and_time() -> void:
	_add_guests(50)
	var list: UiGuestList = UiGuestList.new(park)
	var by_happy: Array[int] = list.guests_for("happy", "")
	assert_true(park.guests.guest(by_happy[0]).happiness <= park.guests.guest(by_happy[1]).happiness, "least happy first")
	var by_cash: Array[int] = list.guests_for("cash", "")
	assert_true(park.guests.guest(by_cash[0]).cash >= park.guests.guest(by_cash[1]).cash, "most cash first")
	var by_time: Array[int] = list.guests_for("time", "")
	assert_true(park.guests.guest(by_time[0]).arrived_tick <= park.guests.guest(by_time[1]).arrived_tick, "longest in the park first")
	list.free()


func test_sorting_two_thousand_guests_is_quick() -> void:
	_add_guests(2000)
	var list: UiGuestList = UiGuestList.new(park)
	var start: int = Time.get_ticks_usec()
	list.refresh()
	var took_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	print("guest list refresh for 2000 guests took %.1f ms" % took_ms)
	assert_true(took_ms < 150.0, "%.1f ms" % took_ms)
	list.free()


func test_a_thought_limits_the_list_to_the_guests_who_have_it() -> void:
	_add_guests(10)
	var ids: Array[int] = []
	ids.assign(park.guests.ids)
	for i: int in 3:
		park.guests.guest(ids[i]).thoughts = [{"id": "T01", "subject": 0, "tick": 0}] as Array[Dictionary]
	var list: UiGuestList = UiGuestList.new(park)
	list.show_thought("T01", "I like it here.")
	assert_eq(list.shown.size(), 3)
	list.show_all()
	assert_eq(list.shown.size(), 10)
	list.free()


func test_a_thought_nobody_has_says_so() -> void:
	_add_guests(4)
	var list: UiGuestList = UiGuestList.new(park)
	list.show_thought("T01", "I like it here.")
	assert_eq(list.shown.size(), 0)
	assert_false(list.scroll_box().visible)
	list.free()


func test_tapping_a_row_asks_for_that_guest() -> void:
	_add_guests(20)
	var list: UiGuestList = UiGuestList.new(park)
	manage.add_child(list)
	var asked: Array[int] = []
	list.guest_chosen.connect(func(id: int) -> void: asked.append(id))
	var rows: Array[Node] = []
	_find(list, "UiButton", rows)
	for node: Node in rows:
		var row: UiButton = node as UiButton
		if row.visible and row.has_meta(&"guest"):
			row.pressed.emit()
			break
	assert_eq(asked.size(), 1)
	assert_eq(asked[0], list.shown[0])
	list.queue_free()


func test_a_row_says_mood_cash_and_time_in_words() -> void:
	var g: Guest = Guest.new()
	g.happiness = 820000
	g.cash = 1250
	g.arrived_tick = 0
	var now: int = 125 * SimClock.TICKS_PER_SECOND
	assert_eq(UiGuestList.row_words(g, now), "Delighted 82%. Cash $12.50. 2 min 5 s in the park.")


func test_the_guests_page_keeps_the_list_choice_when_it_is_built_again() -> void:
	_add_guests(6)
	manage.show_tab("guests")
	var lists: Array[Node] = []
	_find(manage._content, "UiGuestList", lists)
	assert_eq(lists.size(), 1)
	(lists[0] as UiGuestList).set_sort("cash")
	assert_eq(manage.guests_sort, "cash")
	manage.show_tab("goal" if manage._chips.has("goal") else "finance")
	manage.show_tab("guests")
	lists.clear()
	_find(manage._content, "UiGuestList", lists)
	assert_eq((lists[0] as UiGuestList).sort_key, "cash")


# Guest panel, Visit tab -------------------------------------------------------

func test_ridden_rows_list_the_most_ridden_first_and_cap_at_six() -> void:
	var g: Guest = Guest.new()
	var ride_id: int = park.rides.ids[0]
	g.rides_ridden = {ride_id: 3, 900: 1, 901: 1, 902: 1, 903: 1, 904: 1, 905: 2, 906: 1}
	var rows: Array[Array] = UiGuestPanel.ridden_rows(park, g)
	assert_eq(rows.size(), 7, "six and one row for the rest")
	assert_eq(int(rows[0][1]), 3)
	assert_eq(str(rows[6][0]), "2 more rides")


func test_likes_words_say_intensity_and_spinning() -> void:
	var g: Guest = Guest.new()
	g.thrill_class = 2
	g.nausea_class = 0
	assert_eq(UiGuestPanel.likes_words(g), "Likes medium to high intensity. Gets sick easily.")


func test_voucher_words() -> void:
	var g: Guest = Guest.new()
	assert_eq(UiGuestPanel.voucher_words(park, g), "None.")
	g.voucher = "entry:4"
	assert_eq(UiGuestPanel.voucher_words(park, g), "Free entry.")
	g.voucher = "ride:%d:4" % park.rides.ids[0]
	assert_true(UiGuestPanel.voucher_words(park, g).begins_with("One free ride on "))
	g.voucher = "food:burger_stall:4"
	assert_true(UiGuestPanel.voucher_words(park, g).begins_with("A free "))


func test_a_vip_guest_shows_the_wishes_and_other_guests_do_not() -> void:
	var g: Guest = Guest.new()
	g.id = 77
	g.vip = 1
	park.vip.guest_id = 77
	park.vip.demands = [{"kind": "clean", "state": "open"}] as Array[Dictionary]
	assert_eq(UiGuestPanel.vip_wishes(park, g).size(), 1)
	g.vip = 0
	assert_eq(UiGuestPanel.vip_wishes(park, g).size(), 0)


func test_the_visit_tab_builds_for_a_real_guest() -> void:
	_add_guests(1)
	var id: int = park.guests.ids[0]
	var panel: UiGuestPanel = UiGuestPanel.new(id, park, null)
	var all: Array[Node] = []
	_find(panel, "Label", all)
	var text: String = ""
	for node: Node in all:
		text += (node as Label).text + "|"
	assert_true(text.contains("Rides ridden"), text)
	assert_true(text.contains("Likes"), text)
	assert_true(text.contains("Voucher"), text)
	panel.free()


# Photo booth ------------------------------------------------------------------

func _place_burger_stall() -> bool:
	for y: int in range(10, 50, 3):
		for x: int in range(5, 50, 3):
			if park.execute(RideArea.stall_place("burger_stall", x, y, 0)).ok:
				return true
	return false


func test_a_photo_booth_panel_says_which_ride_it_is_linked_to() -> void:
	assert_true(_place_burger_stall())
	# The slice park does not offer the booth, so give the stall its definition.
	var stall: Stall = park.stalls.stall(park.stalls.ids[0])
	stall.def = park.defs.stall("photo_booth")
	var panel: UiStallPanel = UiStallPanel.new(stall.id, park, null)
	assert_not_null(panel._photo_box, "a booth has the linked ride rows")
	assert_eq(panel._photo_ride.text, "None")
	assert_true(panel._photo_note.text.begins_with("Not linked yet."))
	assert_false(panel._photo_open.visible)
	panel.free()


func test_a_plain_stall_has_no_photo_rows() -> void:
	assert_true(_place_burger_stall())
	var panel: UiStallPanel = UiStallPanel.new(park.stalls.ids[0], park, null)
	assert_null(panel._photo_box)
	panel.free()


func test_the_photo_note_for_a_linked_booth() -> void:
	assert_true(UiStallPanel.photo_note(true).contains("buy a photo"))
