# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The VIP page and the Fireworks page of the manage screen: what they say for
## each phase, a shape and a word for every wish, the Find button, the tabs
## that show only when they have something to show, and the news line that
## opens the VIP page.

const Fixture = preload("res://tests/ui/show_fixture.gd")
const Probe = preload("res://tests/ui/layout_probe.gd")

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fixture.park(2)


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.k = 1.0


func _wishes(states: Array[String]) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var kinds: Array[String] = ["ride", "eat", "queue"]
	for i: int in states.size():
		list.append({"kind": kinds[i], "category": "thrill", "excitement": 400, "item": "", "state": states[i]})
	return list


func _page() -> UiVipPage:
	var page: UiVipPage = UiVipPage.new(park)
	nodes.append(page)
	page.refresh(true)
	return page


func _texts(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if node is Label:
		out.append((node as Label).text)
	if node is UiButton:
		out.append((node as UiButton).label)
	for child: Node in node.get_children():
		out.append_array(_texts(child))
	return out


func _icons(node: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	if node is UiIconView:
		out.append((node as UiIconView).icon)
	for child: Node in node.get_children():
		out.append_array(_icons(child))
	return out


func test_no_visit_says_so_and_has_no_find_button() -> void:
	var page: UiVipPage = _page()
	assert_true(_texts(page).has("No VIP is coming. One may be announced two days before it visits."))
	assert_false(_texts(page).has("Find the VIP"))
	assert_false(UiShowWords.vip_relevant(park))


func test_a_coming_visit_gives_the_date_and_the_open_wishes() -> void:
	park.vip.phase = VipVisit.Phase.COMING
	park.vip.arrive_tick = park.clock.tick + 2 * SimClock.TICKS_PER_DAY
	park.vip.demands = _wishes(["open", "open", "open"])
	assert_true(UiShowWords.vip_relevant(park))
	var page: UiVipPage = _page()
	var words: PackedStringArray = _texts(page)
	var all: String = " ".join(words)
	assert_true(all.contains("in 2 days"), all)
	assert_eq(words.count("Open"), 3, "each wish says Open")
	assert_true(words.has("Find the VIP"))


func test_each_state_has_its_own_word_and_shape() -> void:
	park.vip.phase = VipVisit.Phase.VISITING
	park.vip.arrive_tick = park.clock.tick
	park.vip.demands = _wishes(["met", "open", "failed"])
	var page: UiVipPage = _page()
	var words: PackedStringArray = _texts(page)
	for word: String in ["Met", "Open", "Failed"]:
		assert_eq(words.count(word), 1, word)
	var icons: Array[StringName] = _icons(page)
	for icon: StringName in [&"check", &"wish_open", &"no"]:
		assert_true(icons.has(icon), "shape %s" % icon)
	assert_true(" ".join(words).contains("1 of 3 met so far."))


func test_find_button_works_only_with_a_guest() -> void:
	park.vip.phase = VipVisit.Phase.VISITING
	park.vip.demands = _wishes(["open"])
	park.vip.guest_id = 0
	var page: UiVipPage = _page()
	var find: UiButton = null
	for b: UiButton in Probe.buttons(page):
		if b.label == "Find the VIP":
			find = b
	assert_not_null(find)
	assert_true(find.disabled, "no guest, no find")
	assert_false(find.reason.is_empty(), "and it says why")


func test_last_result_shows_the_words() -> void:
	park.vip.last_result = "praise"
	park.vip.praised = 3
	var page: UiVipPage = _page()
	var all: String = " ".join(_texts(page))
	assert_true(all.contains("loved your park"))
	assert_true(all.contains("Last visit"))
	assert_true(UiShowWords.vip_relevant(park))


func test_the_manage_screen_shows_the_tabs_only_when_useful() -> void:
	var screen: UiManageScreen = UiManageScreen.new(park, "finance")
	nodes.append(screen)
	assert_true(screen._chips.has("fireworks"), "the sandbox can use fireworks")
	assert_false(screen._chips.has("vip"), "no VIP yet")
	park.vip.phase = VipVisit.Phase.COMING
	var later: UiManageScreen = UiManageScreen.new(park, "vip")
	nodes.append(later)
	assert_true(later._chips.has("vip"))
	assert_eq(later.tab, "vip")


func test_fireworks_page_lists_shows_and_asks_for_the_editor() -> void:
	park.execute(FireworksArea.show_add("Night one", park.defs.show_track_ids()[0]))
	var page: UiShowPage = UiShowPage.new(park)
	nodes.append(page)
	page.refresh(true)
	var asked: Array[int] = []
	page.edit_requested.connect(func(slot: int) -> void: asked.append(slot))
	var shows: UiButton = null
	var add: UiButton = null
	for b: UiButton in Probe.buttons(page):
		if b.label == "Night one":
			shows = b
		elif b.label == "New show":
			add = b
	assert_not_null(shows)
	assert_not_null(add)
	shows.pressed.emit()
	add.pressed.emit()
	assert_eq(asked, [1, 0])


func test_fireworks_page_without_a_pad_offers_to_place_one() -> void:
	park = Fixture.park(0)
	var page: UiShowPage = UiShowPage.new(park)
	nodes.append(page)
	page.refresh(true)
	var asked: Array[bool] = [false]
	page.pad_requested.connect(func() -> void: asked[0] = true)
	var go: UiButton = null
	for b: UiButton in Probe.buttons(page):
		if b.label == "Go and place one":
			go = b
	assert_not_null(go)
	go.pressed.emit()
	assert_true(asked[0])
