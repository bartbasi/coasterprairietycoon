# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The pick a coaster list and the card after a test (UX 4.2 and 4.20). Every
## featured type has a card with a picture, a line, ratings in words, a price
## and a height. Beginners see the easy types first. A locked type says what
## unlocks it. The after-test card tells the truth in words.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")


func after_each() -> void:
	Probe.reset()
	UiScale.k = 1.0


func _coaster_entries(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in UiCatalog.build_entries(park, Fx.library()):
		if str(entry.get("group", "")) == "Coasters":
			out.append(entry)
	return out


## Every coaster type has a card with all five facts.
func test_every_featured_type_has_a_full_card() -> void:
	var park: Park = Fx.park(32)
	var entries: Array[Dictionary] = _coaster_entries(park)
	var ids: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		ids.append(str(entry["id"]))
		assert_false(str(entry.get("character", "")).is_empty(), "%s: a line of character" % entry["id"])
		# A type that has no table row yet shows no ratings line, and the rest of its card stands.
		if UiCoasterInfo.TABLE.has(str(entry["id"])):
			assert_true(str(entry.get("ratings", "")).begins_with("Usually excitement"), "%s: ratings in words" % entry["id"])
		assert_true(str(entry.get("facts", "")).contains("a meter"), "%s: price per meter" % entry["id"])
		assert_true(str(entry.get("facts", "")).contains("m high"), "%s: height" % entry["id"])
	assert_true(ids.has("vertical_drop_coaster"), "ready now, offered")
	for id: Variant in Fx.library().rides.keys():
		var def: RideDef = Fx.library().rides[id]
		if def.category == "coaster":
			assert_true(ids.has(def.id), "%s has a card" % def.id)
			assert_true(UiCoasterArt.look_of(def.id).has("color"), "%s has a picture" % def.id)


## Easy types come first.
func test_beginners_see_the_easy_types_first() -> void:
	assert_eq(UiCoasterInfo.group_of("junior_coaster"), 0)
	assert_eq(UiCoasterInfo.group_of("looping_coaster"), 0)
	assert_true(UiCoasterInfo.group_of("launched_coaster") > UiCoasterInfo.group_of("wooden_coaster"))
	assert_eq(UiCoasterInfo.GROUPS[0], "Good first coasters")
	var park: Park = Fx.park(32)
	var wrapper: VBoxContainer = UiCoasterCards.build(_coaster_entries(park), 900.0, func(_e: Dictionary) -> void: pass)
	var texts: PackedStringArray = PackedStringArray()
	_collect_labels(wrapper, texts)
	assert_true(texts.find("Good first coasters") >= 0)
	assert_true(texts.find("Good first coasters") < texts.find("Giants"))
	wrapper.free()


func _collect_labels(node: Node, out: PackedStringArray) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_labels(child, out)


## A type waiting on research is locked and says what unlocks it.
func test_a_locked_type_says_what_unlocks_it() -> void:
	var park: Park = Fx.park(32)
	var def: ScenarioDef = ScenarioDef.new()
	def.research = PackedStringArray(["corkscrew_coaster"])
	park.scenario.def = def
	var found: bool = false
	for entry: Dictionary in _coaster_entries(park):
		if entry["id"] == "corkscrew_coaster":
			found = true
			assert_true(bool(entry.get("locked", false)), "locked")
			assert_false(str(entry.get("unlock", "")).is_empty(), "says what unlocks it")
	assert_true(found)


## Touch targets on the list are at least 48 dp, at 200% text too.
func test_the_card_buttons_are_big_enough() -> void:
	var park: Park = Fx.park(32)
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		for scale_value: float in [1.0, 2.0]:
			UiScale.text_scale = scale_value
			var wrapper: VBoxContainer = UiCoasterCards.build(_coaster_entries(park), Probe.safe(device).size.x - 80.0, func(_e: Dictionary) -> void: pass)
			var holder: Control = Control.new()
			wrapper.size = Vector2(Probe.safe(device).size.x - 80.0, 100.0)
			Probe.lay_out(wrapper, holder, wrapper.size)
			var seen: int = 0
			for button: UiButton in Probe.buttons(wrapper):
				seen += 1
				var high: float = maxf(button.size.y, button.get_combined_minimum_size().y)
				assert_true(high >= UiScale.dp(48.0) - 1.0, "%s %.0f%%: %s is %.0f px high" % [device[0], scale_value * 100.0, button.label, high])
			assert_true(seen >= 17, "a button per type")
			holder.free()
	Probe.reset()


# The after-test card.

func test_the_verdict_matches_the_numbers() -> void:
	assert_eq(UiTestCard.verdict(700, 500, 300)["title"], "A great ride!")
	assert_true(bool(UiTestCard.verdict(700, 500, 300)["good"]))
	assert_eq(UiTestCard.verdict(500, 500, 300)["title"], "A good ride")
	assert_eq(UiTestCard.verdict(350, 400, 200)["title"], "A fine ride")
	assert_eq(UiTestCard.verdict(200, 300, 100)["title"], "A bit dull")
	assert_eq(UiTestCard.verdict(700, 1044, 300)["title"], "Too intense")
	assert_false(bool(UiTestCard.verdict(700, 1044, 300)["good"]))
	assert_eq(UiTestCard.verdict(700, 500, 800)["title"], "It makes most guests sick")
	assert_eq(UiTestCard.verdict(700, 900, 300)["title"], "Only daredevils")
	assert_eq(UiTestCard.verdict(700, 500, 600)["title"], "A bit sickening")
	# What is really wrong comes before the dullness (a ride that is wild and dull).
	assert_eq(UiTestCard.verdict(258, 863, 457)["title"], "Too wild for most guests")
	assert_eq(UiTestCard.verdict(258, 300, 457)["title"], "A bit dull")
	assert_eq(UiTestCard.verdict(258, 300, 800)["title"], "It makes most guests sick")
	assert_true(str(UiTestCard.verdict(258, 863, 457, true)["text"]).contains("launch speed"), "offers the launch speed")
	assert_false(str(UiTestCard.verdict(258, 863, 457, false)["text"]).contains("launch speed"))


func test_the_best_moment_names_what_stands_out() -> void:
	var m: RideMeasurements = RideMeasurements.new()
	assert_eq(UiTestCard.best_moment(m), "", "nothing stands out")
	m.inversions = 3
	assert_eq(UiTestCard.best_moment(m), "3 upside down parts")
	m.inversions = 0
	m.biggest_drop = 40.0
	assert_eq(UiTestCard.best_moment(m), "a 40 m drop")
	m.airtime = 6.0
	assert_true(UiTestCard.best_moment(m).contains("floating"))
	assert_eq(UiTestCard.best_moment(null), "")


func test_a_warning_comes_with_advice() -> void:
	assert_true(UiTestCard.is_warning("Lateral forces too high (3.2 g)"))
	assert_false(UiTestCard.is_warning("Big drop (31 m)"))
	assert_false(UiTestCard.fix_for("Lateral forces too high (3.2 g)").is_empty())
	assert_true(UiTestCard.failed_advice("The train rolled back on a hill.").contains("lift"))
	assert_true(UiTestCard.failed_advice("The train stalled.").contains("lift"))
	assert_true(UiTestCard.failed_advice("The train crashed").contains("brakes"))
	assert_eq(UiTestCard.failed_advice("Something odd."), "Fix the track and test again.")


func _card(passed: bool, gates: bool) -> UiTestCard:
	var park: Park = Fx.park(32)
	var ride: Ride = Ride.new()
	ride.id = 1
	ride.track = TrackRide.new()
	ride.track.measurements = RideMeasurements.new()
	if passed:
		ride.track.test_state = TrackRide.TestState.PASSED
		ride.excitement = 700
		ride.intensity = 500
		ride.nausea = 300
		ride.why = PackedStringArray(["Lateral forces too high (1.9 g)"])
	else:
		ride.track.test_state = TrackRide.TestState.FAILED
		ride.test_fail = "The train rolled back on a hill."
		ride.track.hazard_segment = 2
	if gates:
		ride.entrance = Vector2i(2, 2)
		ride.exit = Vector2i(3, 3)
	return UiTestCard.new(park, ride, false)


func _texts(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	_collect_labels(node, out)
	for button: UiButton in Probe.buttons(node):
		out.append(button.label)
	return out


func test_a_passed_card_has_the_buttons_and_words() -> void:
	var card: UiTestCard = _card(true, true)
	var texts: PackedStringArray = _texts(card)
	assert_true(texts.has("A great ride!"), str(texts))
	assert_true(texts.has("Open and ride"), "a closed ride is opened first")
	assert_true(texts.has("Just open"))
	assert_true(texts.has("Ride panel"))
	assert_true(texts.has("Keep building"))
	var joined: String = " ".join(texts)
	assert_true(joined.contains("Best moment"), joined)
	assert_true(joined.contains("Lean the curves"), "advice for the warning")
	card.free()


func test_a_failed_card_says_why_and_offers_the_piece() -> void:
	var card: UiTestCard = _card(false, true)
	var texts: PackedStringArray = _texts(card)
	assert_true(texts.has("Test failed"), str(texts))
	assert_true(texts.has("The train rolled back on a hill."))
	assert_true(texts.has("Show piece"))
	assert_true(texts.has("Keep building"))
	assert_false(texts.has("Ride it"))
	card.free()


func test_the_advice_names_only_what_the_type_can_have() -> void:
	var lib: DefLibrary = load("res://tests/track/track_fixtures.gd").library()
	var flume: RideDef = lib.rides["log_flume"]
	var karts: RideDef = lib.rides["go_karts"]
	var launched: RideDef = lib.rides["launched_coaster"]
	var dull_flume: String = str(UiTestCard.verdict(150, 100, 100, false, flume)["text"])
	assert_true(dull_flume.contains("splash pool") and dull_flume.contains("drop"), dull_flume)
	assert_false(dull_flume.contains("loop"), dull_flume)
	var dull_karts: String = str(UiTestCard.verdict(150, 100, 100, false, karts)["text"])
	assert_true(dull_karts.contains("curves") and dull_karts.contains("laps"), dull_karts)
	assert_false(dull_karts.contains("drop") or dull_karts.contains("loop"), dull_karts)
	var wild_karts: String = str(UiTestCard.verdict(500, 800, 100, false, karts)["text"])
	assert_false(wild_karts.contains("brakes") or wild_karts.contains("launch"), wild_karts)
	assert_true(wild_karts.contains("vehicle speed"), wild_karts)
	var wild_launch: String = str(UiTestCard.verdict(258, 863, 457, true, launched)["text"])
	assert_true(wild_launch.contains("launch speed"), wild_launch)
	# A helix is a flat spiral: nobody is upside down on a junior coaster.
	var dull_junior: String = str(UiTestCard.verdict(246, 300, 100, false, lib.rides["junior_coaster"])["text"])
	assert_true(dull_junior.contains("helix"), dull_junior)
	assert_false(dull_junior.contains("inversion") or dull_junior.contains("loop"), dull_junior)
	# A flume has no lift advice once it has one, and none of brakes.
	assert_false(UiTestCard.failed_advice("The train crashed", flume, false).contains("brakes"))
	assert_true(UiTestCard.failed_advice("A train stalled on piece 2.", flume, false).contains("Add a lift"))
	var after_lift: String = UiTestCard.failed_advice("A train stalled on piece 2.", flume, true)
	assert_false(after_lift.contains("Add a lift"), after_lift)
	assert_true(after_lift.contains("lift speed"), after_lift)
	assert_false(UiTestCard.failed_advice("A train stalled on piece 2.", karts, false).contains("lift"), "karts have no lift")


func test_a_calm_ride_is_judged_as_one() -> void:
	var lib: DefLibrary = load("res://tests/track/track_fixtures.gd").library()
	for id: String in ["monorail", "mini_railway", "chairlift"]:
		var v: Dictionary = UiTestCard.verdict(100, 50, 20, false, lib.rides[id])
		assert_eq(v["title"], "A calm ride with a view", id)
		assert_true(bool(v["good"]))
		var text: String = str(v["text"])
		assert_true(text.to_lower().contains("scenery") and text.contains("longer route"), text)
		assert_false(text.contains("get around") or text.contains("travel"), text)
		assert_false(text.contains("drop") or text.contains("loop"), text)
	var railway: String = str(UiTestCard.verdict(100, 50, 20, false, lib.rides["mini_railway"])["text"])
	assert_true(railway.contains("another station"), railway)
	assert_eq(UiTestCard.verdict(100, 800, 20, false, lib.rides["monorail"])["title"], "Too rough for a calm ride")


func test_a_force_warning_says_what_it_costs_and_a_good_ride_gets_a_tip() -> void:
	var lib: DefLibrary = load("res://tests/track/track_fixtures.gd").library()
	var m: RideMeasurements = RideMeasurements.new()
	m.top_speed = 22.0
	m.average_speed = 12.0
	m.biggest_drop = 25.0
	m.g_lateral = 1.9
	m.g_vertical_max = 3.0
	m.length = 400.0
	m.lap_time = 70.0
	m.drops = 3
	var def: RideDef = lib.rides["looping_coaster"]
	var pct: int = UiRideAdvice.cost_percent("Lateral forces too high (1.9 g)", m, def)
	assert_true(pct >= 20 and pct <= 30, "1.9 g costs about a quarter: %d" % pct)
	assert_eq(UiRideAdvice.cost_percent("Big drop (25 m)", m, def), 0)
	var ride: Ride = Ride.new()
	ride.def = def
	ride.track = TrackRide.new()
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.track.measurements = m
	ride.excitement = 720
	ride.intensity = 600
	ride.nausea = 300
	ride.why = PackedStringArray(["Big drop (25 m)", "Lateral forces too high (1.9 g)"])
	var card: UiTestCard = UiTestCard.new(null, ride, false)
	var found: String = ""
	for label: Label in _labels(card):
		if label.text.contains("Lateral forces"):
			found = label.text
	card.free()
	assert_true(found.begins_with("Tip: "), found)
	assert_true(found.contains("costs about"), found)
	ride.excitement = 200
	var card2: UiTestCard = UiTestCard.new(null, ride, false)
	var found2: String = ""
	for label2: Label in _labels(card2):
		if label2.text.contains("Lateral forces"):
			found2 = label2.text
	card2.free()
	assert_false(found2.begins_with("Tip:"), found2)


func _labels(root: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in root.get_children():
		if child is Label:
			out.append(child)
		out.append_array(_labels(child))
	return out


func test_without_gates_the_gates_come_first() -> void:
	var card: UiTestCard = _card(true, false)
	var texts: PackedStringArray = _texts(card)
	assert_true(texts.has("Place entrance and exit, connect, open"), str(texts))
	assert_false(texts.has("Just open"), "nothing to open yet")
	assert_false(texts.has("Open and ride"))
	assert_false(texts.has("Ride it"))
	assert_true(texts.has("Keep building"))
	card.free()


func test_at_large_text_the_new_track_button_is_under_the_name() -> void:
	var entry: Dictionary = {"id": "junior_coaster", "name": "Junior Coaster", "character": "Fast.", "ratings": "Thrilling", "facts": "$10 a meter", "locked": false, "cgroup": 0}
	for scale: float in [1.0, 2.0]:
		UiScale.text_scale = scale
		var card: PanelContainer = UiCoasterCards.card(entry, func(_e: Dictionary) -> void: pass)
		var go: UiButton = null
		for node: Node in card.find_children("*", "UiButton", true, false):
			if (node as UiButton).label == "New track":
				go = node as UiButton
		assert_not_null(go)
		# The buttons sit in one flow box: it is the part that moves.
		var at: int = go.get_parent().get_index()
		if scale > 1.3:
			assert_true(at <= 1, "right under the name at large text")
		else:
			assert_true(at > 1, "at the end of the card at normal text")
		card.free()
	UiScale.text_scale = 1.0
