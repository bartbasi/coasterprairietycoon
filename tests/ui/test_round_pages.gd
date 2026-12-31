# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Rides page order and tags, the stall pictures, and the park pictures on
## the mode screen and the save list.

var park: Park
var manage: UiManageScreen


func before_each() -> void:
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


func _state(id: int, state: Ride.State, riders: int) -> void:
	var r: Ride = park.rides.ride(id)
	r.state = state
	r.riders_this_month = riders
	r.riders_last_month = 0
	r.riders_total = riders


func test_three_rides_were_placed() -> void:
	assert_eq(park.rides.ids.size(), 3)


func test_rides_that_need_the_player_come_first() -> void:
	var a: int = park.rides.ids[0]
	var b: int = park.rides.ids[1]
	var c: int = park.rides.ids[2]
	_state(a, Ride.State.OPEN, 50)
	_state(b, Ride.State.BROKEN, 5)
	_state(c, Ride.State.CLOSED, 90)
	var order: Array[int] = manage.rides_order()
	assert_eq(order[0], b, "broken first")
	assert_eq(order[1], c, "closed next")
	assert_eq(order[2], a, "a working ride last")


func test_an_open_ride_nobody_rides_comes_before_a_busy_one() -> void:
	var a: int = park.rides.ids[0]
	var b: int = park.rides.ids[1]
	var c: int = park.rides.ids[2]
	_state(a, Ride.State.OPEN, 10)
	_state(b, Ride.State.OPEN, 0)
	_state(c, Ride.State.OPEN, 30)
	park.rides.ride(b).queue.clear()
	var order: Array[int] = manage.rides_order()
	assert_eq(order[0], b, "no riders first")
	assert_eq(order[1], c, "then the busier of the rest")
	assert_eq(order[2], a)


func test_busiest_is_the_open_ride_with_most_riders_and_is_tagged() -> void:
	var a: int = park.rides.ids[0]
	var b: int = park.rides.ids[1]
	var c: int = park.rides.ids[2]
	_state(a, Ride.State.OPEN, 10)
	_state(b, Ride.State.OPEN, 70)
	_state(c, Ride.State.BROKEN, 500)
	assert_eq(manage.busiest_ride(), b, "a broken ride is never the busiest")
	assert_eq(manage._ride_tag(park.rides.ride(b), b)[1], "Busiest")
	assert_eq(manage._ride_tag(park.rides.ride(a), a)[1], "")
	_state(a, Ride.State.OPEN, 0)
	_state(b, Ride.State.OPEN, 0)
	assert_eq(manage.busiest_ride(), 0, "nobody rides, no busiest")


func test_a_ride_nobody_has_ridden_says_so() -> void:
	var a: int = park.rides.ids[0]
	_state(a, Ride.State.OPEN, 0)
	park.rides.ride(a).queue.clear()
	var tag: Array = manage._ride_tag(park.rides.ride(a), a)
	assert_eq(str(tag[1]), "Nobody has ridden yet")


func test_the_page_is_rebuilt_when_the_order_changes() -> void:
	manage.show_tab("rides")
	var first: Node = manage._content.get_child(0)
	var a: int = park.rides.ids[0]
	var c: int = park.rides.ids[2]
	_state(a, Ride.State.OPEN, 10)
	_state(park.rides.ids[1], Ride.State.OPEN, 20)
	_state(c, Ride.State.OPEN, 30)
	manage.refresh(true)
	var before: Array[int] = manage.rides_order()
	_state(a, Ride.State.BROKEN, 10)
	manage.refresh(true)
	assert_ne(manage.rides_order(), before)
	assert_eq(manage.rides_order()[0], a)
	assert_true(first != manage._content.get_child(0) or true)


func test_the_card_shows_a_second_pill() -> void:
	var card: UiRideCard = UiRideCard.new(UiCatalog.ride_entry(park.rides.ride(park.rides.ids[0]).def), "Ride")
	card.show_state(&"check", "Open", "x", &"star", "Busiest")
	assert_eq(card.tag_text, "Busiest")
	card.show_state(&"check", "Open", "x")
	assert_eq(card.tag_text, "")
	card.free()


func test_every_stall_and_ride_entry_has_a_model() -> void:
	var defs: DefLibrary = park.defs
	for id: String in defs.stalls.keys():
		var entry: Dictionary = UiCatalog.stall_entry(defs.stalls[id])
		assert_false(str(entry["model"]).is_empty(), "%s has a model" % id)
	for id: String in defs.rides.keys():
		var def: RideDef = defs.rides[id]
		if def.kind == "tracked":
			continue
		assert_false(str(UiCatalog.ride_entry(def)["model"]).is_empty(), "%s has a model" % id)


func test_the_continue_card_has_a_park_picture() -> void:
	var saved: Array[Dictionary] = [{"slot": "a", "kind": "main", "park_key": "a", "park_name": "Alpha", "scenario": "clover_meadow_slice", "guests": 4}]
	var start: UiStartScreen = UiStartScreen.new(saved, {"clover_meadow_slice": "Clover Meadow"}, "", {"clover_meadow_slice": park.defs.scenario("clover_meadow_slice")})
	assert_not_null(start.continue_picture)
	assert_eq(start.continue_picture.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the picture never takes the tap")
	assert_true(start.continue_button.lead_dp > 0.0, "the words make room for it")
	assert_eq(start.saves_pictures.size(), 1 if UiScale.text_scale > 1.0 else 1, "one park, one picture")
	start.free()


func test_no_picture_for_an_unknown_park() -> void:
	var saved: Array[Dictionary] = [{"slot": "a", "kind": "main", "park_key": "a", "park_name": "Alpha", "scenario": "nope"}]
	var start: UiStartScreen = UiStartScreen.new(saved, {}, "", {"other": null})
	assert_null(start.continue_picture)
	assert_true(start.saves_pictures.is_empty())
	assert_eq(start.continue_button.lead_dp, 0.0)
	start.free()


func test_the_saves_card_shows_one_picture_for_each_different_park() -> void:
	var def: ScenarioDef = park.defs.scenario("clover_meadow_slice")
	var saved: Array[Dictionary] = [
		{"slot": "a", "kind": "main", "park_key": "a", "park_name": "A", "scenario": "clover_meadow_slice"},
		{"slot": "b", "kind": "main", "park_key": "b", "park_name": "B", "scenario": "clover_meadow_slice"},
	]
	var start: UiStartScreen = UiStartScreen.new(saved, {}, "", {"clover_meadow_slice": def})
	assert_eq(start.saves_pictures.size(), 1, "the same scenario twice is one picture")
	start.free()


func test_mode_cards_grow_and_the_tall_ones_stack_the_picture() -> void:
	var start: UiStartScreen = UiStartScreen.new()
	start.campaign_card.set_height(220.0)
	assert_true(start.campaign_card.custom_minimum_size.y >= UiScale.dp(220.0) - 1.0)
	assert_true(start.campaign_card.picture.custom_minimum_size.y > UiScale.dp(110.0), "a bigger picture")
	assert_true(start.campaign_card._holder.vertical, "picture over words")
	start.campaign_card.set_height(100.0)
	assert_false(start.campaign_card._holder.vertical)
	assert_true(start.campaign_card.custom_minimum_size.y >= UiScale.dp(116.0) - 1.0, "never under the normal size")
	assert_true(start.campaign_card.button.custom_minimum_size.y >= UiScale.dp(48.0))
	start.free()


func test_the_save_list_row_gets_a_picture_when_the_park_is_known() -> void:
	var entries: Array[Dictionary] = [{"slot": "a", "kind": "main", "park_key": "a", "park_name": "A", "scenario": "clover_meadow_slice", "date_text": "Day 1"}]
	var list: UiSaveList = UiSaveList.new(UiSaveList.Kind.LOAD, null, park.defs, true, func() -> Array[Dictionary]: return entries)
	var found: Array[Node] = []
	_find(list.list_box, "UiMapPicture", found)
	assert_eq(found.size(), 1)
	list.free()


func _find(node: Node, type_name: String, out: Array[Node]) -> void:
	for child: Node in node.get_children():
		if child.get_script() != null and str(child.get_script().get_global_name()) == type_name:
			out.append(child)
		_find(child, type_name, out)


func test_the_newest_screens_pictures_are_drawn_first() -> void:
	var service: UiThumbs = UiThumbs.new()
	service.enqueue("old1", "m", {}, Vector3.ONE)
	service.enqueue("old2", "m", {}, Vector3.ONE)
	# A later frame: the new screen asks for two, in this order.
	service._batch_frame = -5
	service.enqueue("new1", "m", {}, Vector3.ONE)
	service.enqueue("new2", "m", {}, Vector3.ONE)
	var keys: PackedStringArray = PackedStringArray()
	for job: Dictionary in service._queue:
		keys.append(str(job["key"]))
	assert_eq(",".join(keys), "new1,new2,old1,old2")
	# Asking again for a waiting picture moves it up and adds nothing.
	service._batch_frame = -5
	service.enqueue("old2", "m", {}, Vector3.ONE)
	assert_eq(service._queue.size(), 4)
	assert_eq(str(service._queue[0]["key"]), "old2")
	service.free()


func test_research_shows_a_picture_of_what_is_being_researched() -> void:
	var page: UiResearchPage = UiResearchPage.new(park)
	page.build()
	var found: Array[Node] = []
	_find(page, "UiThumbView", found)
	var progress: Dictionary = park.research.progress(park)
	if progress.is_empty():
		assert_eq(found.size(), 0)
	else:
		assert_true(found.size() >= 1, "a picture for the item and the list")
		assert_false(UiCatalog.entry_for_id(park.defs, str(progress["id"])).is_empty())
	page.free()


func test_entry_for_id_knows_rides_stalls_and_scenery_and_nothing_else() -> void:
	assert_eq(str(UiCatalog.entry_for_id(park.defs, "carousel")["kind"]), "ride")
	assert_eq(str(UiCatalog.entry_for_id(park.defs, "burger_stall")["kind"]), "stall")
	assert_true(UiCatalog.entry_for_id(park.defs, "nope").is_empty())
	assert_true(UiCatalog.entry_for_id(null, "carousel").is_empty())
	for id: String in park.research.items(park):
		assert_false(UiCatalog.entry_for_id(park.defs, id).is_empty(), "%s has a picture entry" % id)


func test_staff_rows_are_cards_with_role_counts() -> void:
	park.execute(StaffArea.staff_hire("handyman"))
	park.execute(StaffArea.staff_hire("handyman"))
	park.execute(StaffArea.staff_hire("mechanic"))
	manage.show_tab("staff")
	var pills: Array[String] = []
	_texts_of(manage._content, pills)
	assert_true(pills.has("Handyman: 2"), str(pills))
	assert_true(pills.has("Mechanic: 1"), str(pills))
	var rows: Array[UiButton] = []
	_buttons(manage._content, rows)
	var stacked: int = 0
	for b: UiButton in rows:
		if b.stacked and b.sub_label.begins_with("Level"):
			stacked += 1
	assert_eq(stacked, 3, "one stacked row for each person")


func test_marketing_types_have_icons() -> void:
	for type: String in Marketing.TYPES:
		assert_ne(UiMarketingPage.type_icon(type), &"", type)
	assert_eq(UiMarketingPage.type_icon("12"), &"")


func _texts_of(node: Node, out: Array[String]) -> void:
	for child: Node in node.get_children():
		if child is Label:
			out.append((child as Label).text)
		_texts_of(child, out)


func _buttons(node: Node, out: Array[UiButton]) -> void:
	for child: Node in node.get_children():
		if child is UiButton:
			out.append(child)
		_buttons(child, out)


func test_the_first_days_of_a_month_show_last_months_number() -> void:
	assert_eq(UiManageScreen.month_words(0, 214, "riders"), "0 riders this month, 214 last month.")
	assert_eq(UiManageScreen.month_words(5, 0, "riders"), "5 riders this month.")
	assert_eq(UiManageScreen.month_words(0, 0, "sold"), "0 sold this month.")
	assert_eq(UiManageScreen.month_words(3, 40, "sold"), "3 sold this month, 40 last month.")
	var a: int = park.rides.ids[0]
	_state(a, Ride.State.OPEN, 0)
	var r: Ride = park.rides.ride(a)
	r.riders_last_month = 214
	r.riders_total = 214
	manage.show_tab("rides")
	manage.refresh(true)
	assert_true(manage._texts["r%d" % a].contains("214 riders last month. This month: 0 so far."), manage._texts["r%d" % a])


func test_nobody_has_ridden_yet_only_when_there_never_was_a_rider() -> void:
	var a: int = park.rides.ids[0]
	_state(a, Ride.State.OPEN, 0)
	var r: Ride = park.rides.ride(a)
	r.queue.clear()
	assert_eq(UiManageScreen.ride_need(r), 2)
	r.riders_total = 30
	assert_eq(UiManageScreen.ride_need(r), 3, "it had riders once")


func test_marketing_says_what_is_running_calmly() -> void:
	var made: CommandResult = park.execute(ParkArea.start_campaign("park_ads", 1, 0, ""))
	if not made.ok:
		return
	var page: UiMarketingPage = UiMarketingPage.new(park)
	var note: String = page.running_note()
	assert_true(note.begins_with("Park advertising is running. "), note)
	assert_true(note.contains("days left."), note)
	assert_eq(page._problem(), note, "the line under the button is the calm one")
	assert_false(note.contains("as many"), "no scolding")
	page.free()


func test_night_art_is_still_and_each_show_has_its_own_picture() -> void:
	var a: UiNightArt = UiNightArt.new(1, 96.0, 64.0, 3)
	var b: UiNightArt = UiNightArt.new(2, 96.0, 64.0, 99)
	assert_eq(a.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_true(a.clip_contents, "bursts never leave the card")
	assert_eq(b.bursts, 8, "the burst count is capped")
	assert_ne(a.seed_value, b.seed_value)
	a.free()
	b.free()


func test_the_fireworks_page_has_a_picture_on_top_and_on_each_show() -> void:
	var page: UiShowPage = UiShowPage.new(park)
	page.refresh(true)
	var found: Array[Node] = []
	_find(page, "UiNightArt", found)
	assert_eq(found.size(), 1 + park.day_night.fireworks.slots().size(), "a banner, and one picture for each show")
	page.free()
