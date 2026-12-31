# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The campaign screen: the 20 parks in four groups, what opens a group, the
## cards and the details sheet, the pictures of the land, recording a win, and
## the cards at the end of a park.


static var PROGRESS_PATH: String = SaveStore.settings_path().get_base_dir().path_join("campaign_ui_test_pictures.json")
const FIRST: String = "clover_meadow_slice"
const SECOND: String = "s02_brookside_commons"
const THIRD: String = "s03_pinecone_hollow"
const FOURTH: String = "s04_harbor_lights_pier"
const SIXTH: String = "s06_saltmarsh_flats"
var defs: DefLibrary
var progress: CampaignProgress
var nodes: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	CampaignProgress.path_override = PROGRESS_PATH
	CampaignProgress.open_all = false
	_clean()
	defs = DefLoader.new().load_all()
	progress = CampaignProgress.new()
	UiMapArt.cache.clear()
	UiMapPicture._line.clear()
	UiMapPicture._job = null


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	_clean()
	CampaignProgress.path_override = ""
	CampaignProgress.open_all = false
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()
	UiScale.text_scale = 1.0
	UiMapArt.cache.clear()
	UiMapPicture._line.clear()
	UiMapPicture._job = null


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PROGRESS_PATH + suffix):
			DirAccess.remove_absolute(PROGRESS_PATH + suffix)


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _book() -> UiCampaignBook:
	return UiCampaignBook.new(defs, progress)


func _win(id: String, value: int = 100000) -> void:
	progress.record_win(id, 1, 5, 6, value, 3)


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var item: Node = stack.pop_back()
		if item is UiButton:
			out.append(item)
		stack.append_array(item.get_children())
	return out


func _button(node: Node, label: String) -> UiButton:
	for button: UiButton in _buttons(node):
		if button.label == label:
			return button
	return null


func _labels(node: Node) -> String:
	var words: PackedStringArray = PackedStringArray()
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var item: Node = stack.pop_back()
		if item is Label:
			words.append((item as Label).text)
		stack.append_array(item.get_children())
	return " | ".join(words)


func _screen(id: String) -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	_keep(screen)
	assert_eq(screen.start_new(defs, defs.scenario(id), null), "")
	return screen


# The shell -----------------------------------------------------------------------
func _shell() -> UiAppShell:
	var shell: UiAppShell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = defs
	shell._setup(false)
	_keep(shell)
	return shell


# The park screen -----------------------------------------------------------------
func _won(screen: UiParkScreen, milestones: int = 3) -> void:
	var state: ScenarioState = screen.park.scenario
	state.outcome = ScenarioState.Outcome.WON
	state.end_tick = 3 * SimClock.TICKS_PER_MONTH + 7
	state.won_value = 123400
	for i: int in mini(milestones, state.milestones_done.size()):
		state.milestones_done[i] = true


func _record_now(screen: UiParkScreen) -> void:
	UiParkScreen.saving_enabled = true
	screen._slow_checks()
	UiParkScreen.saving_enabled = false


# The pictures --------------------------------------------------------------------
func test_a_picture_paints_in_slices_and_is_the_same_every_time() -> void:
	var def: ScenarioDef = defs.scenario("s13_marigold_isles")
	var job: UiMapArt = UiMapArt.new(def)
	var slices: int = 0
	while not job.advance(50):
		slices += 1
		assert_true(slices < 100000, "it ends")
	assert_true(slices > 3, "a big map takes several slices: %d" % slices)
	assert_true(job.is_done())
	var again: UiMapArt = UiMapArt.new(def)
	again.finish()
	assert_eq(job.image.get_data(), again.image.get_data(), "same recipe, same picture")
	var seen_water: bool = false
	var seen_land: bool = false
	var seen_gate: bool = false
	for y: int in range(0, job.image.get_height(), 2):
		for x: int in range(0, job.image.get_width(), 2):
			var c: Color = job.image.get_pixel(x, y)
			if c.a > 0.5 and c.b > 0.7 and c.r < 0.2:
				seen_water = true
			if c.is_equal_approx(UiMapArt.OWNED_A) or c.is_equal_approx(UiMapArt.OWNED_B):
				seen_land = true
			if c.is_equal_approx(UiMapArt.GATE_BAR):
				seen_gate = true
	assert_true(seen_water, "water shows")
	assert_true(seen_land, "owned land shows")
	assert_true(seen_gate, "the gate shows")


func test_every_campaign_park_gets_a_picture() -> void:
	for item: Dictionary in _book().entries:
		var job: UiMapArt = UiMapArt.new(item["def"])
		var image: Image = job.finish()
		assert_true(image.get_width() > 100 and image.get_height() > 60, "%s picture size" % item["id"])
		var opaque: int = 0
		for y: int in range(0, image.get_height(), 3):
			for x: int in range(0, image.get_width(), 3):
				if image.get_pixel(x, y).a > 0.9:
					opaque += 1
		assert_true(opaque > 300, "%s has land in it" % item["id"])


func test_pictures_are_painted_one_at_a_time_and_cached() -> void:
	UiMapArt.defs = null
	var first: UiMapPicture = UiMapPicture.new(defs.scenario(FIRST))
	var second: UiMapPicture = UiMapPicture.new(defs.scenario(SECOND))
	var twin: UiMapPicture = UiMapPicture.new(defs.scenario(FIRST))
	for picture: UiMapPicture in [first, second, twin]:
		_keep(picture)
		picture._ready()
	assert_eq(UiMapPicture._line.size(), 3)
	assert_false(first.is_ready())
	var frames: int = 0
	while UiMapPicture._line.size() > 0 and frames < 5000:
		for picture: UiMapPicture in [first, second, twin]:
			picture._process(0.016)
		frames += 1
	assert_true(first.is_ready() and second.is_ready() and twin.is_ready())
	assert_true(UiMapArt.cache.has(FIRST) and UiMapArt.cache.has(SECOND))
	var late: UiMapPicture = UiMapPicture.new(defs.scenario(FIRST))
	_keep(late)
	late._ready()
	assert_true(late.is_ready(), "a cached picture is there at once")
	assert_eq(UiMapPicture._line.size(), 0)
