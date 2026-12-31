# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Operation page runs in the order of what matters: how the ride runs
## (trains, cars, speeds, laps, waits, the program), then the extras, then
## the music. The music is one row with Change, and Listen stays in reach.
## The profit chart keeps the loss figure off its own bar.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Short: GDScript = preload("res://tests/tools/test_track_short_block.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var park: Park
var rig: Variant
var host: ToolHost
var nodes: Array[Node] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fx.park(96)
	rig = Rig.new(park)
	host = rig.host
	UiScale.text_scale = 1.0


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	rig.free_all()
	UiScale.text_scale = 1.0


func _panel(id: int) -> UiRidePanel:
	host.view = null
	var p: UiRidePanel = UiRidePanel.new(id, park, host)
	nodes.append(p)
	p.refresh()
	return p


func _operation(p: UiRidePanel) -> VBoxContainer:
	return p.pages[2] as VBoxContainer


## Index of the first child that is a UiRideStyle holding this section key, or -1.
func _style_at(page: VBoxContainer, key: String) -> int:
	for i: int in page.get_child_count():
		var style: UiRideStyle = page.get_child(i) as UiRideStyle
		if style == null:
			continue
		for section: Dictionary in style.sections:
			if section["key"] == key:
				return i
	return -1


func _extras_at(page: VBoxContainer) -> int:
	for i: int in page.get_child_count():
		if page.get_child(i) is UiRideExtras:
			return i
	return -1


func test_a_coaster_page_has_trains_then_extras_then_music() -> void:
	var r: Ride = Short.layout(park, 1)
	assert_not_null(r)
	if r == null:
		return
	var page: VBoxContainer = _operation(_panel(r.id))
	var trains: int = page.get_children().find(page.get_parent().find_child("TrainsNote", true, false))
	var music: int = _style_at(page, "music")
	var extras: int = _extras_at(page)
	assert_true(trains >= 0, "the trains row is on the page")
	assert_true(music > trains, "music after trains: %d, %d" % [music, trains])
	if extras >= 0:
		assert_true(extras > trains and extras < music, "extras between: %d" % extras)
	# The page opens on how it runs, not on the tunes.
	assert_true(page.get_child(0) is Label or page.get_child(0) is UiStepper, "the first thing is a control of the run, not the music")
	assert_false(page.get_child(0) is UiRideStyle)


func test_a_flat_ride_page_has_its_waits_then_the_program_then_the_music() -> void:
	var made: CommandResult = null
	for at: Vector2i in [Vector2i(30, 30), Vector2i(40, 30), Vector2i(50, 30), Vector2i(30, 40)]:
		made = park.execute(RideArea.ride_place("carousel", at.x, at.y, 0))
		if made.ok:
			break
	assert_true(made.ok, "a carousel")
	if not made.ok:
		return
	var id: int = int(made.data.get("id", 0))
	var p: UiRidePanel = _panel(id)
	var page: VBoxContainer = _operation(p)
	var waits: int = page.get_children().find(p._op_max)
	var program: int = _style_at(page, "power")
	var music: int = _style_at(page, "music")
	assert_true(waits >= 0)
	assert_true(program > waits, "the program comes after the waits")
	assert_true(music > program, "the music comes last")
	assert_eq(page.get_child_count() - 1, music, "nothing after the music")


func test_the_music_is_one_row_with_change_and_listen_and_the_list_opens_on_change() -> void:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
	assert_true(made.ok)
	if not made.ok:
		return
	var id: int = int(made.data.get("id", 0))
	park.execute(RideArea.ride_set(id, "music", 1))
	var p: UiRidePanel = _panel(id)
	var page: VBoxContainer = _operation(p)
	var block: UiRideStyle = page.get_child(_style_at(page, "music")) as UiRideStyle
	var row: Control = block.find_child("MusicRow", true, false) as Control
	var change: UiButton = block.find_child("MusicChange", true, false) as UiButton
	var listen: UiButton = block.find_child("MusicListen", true, false) as UiButton
	assert_not_null(row)
	assert_not_null(change)
	assert_not_null(listen)
	assert_true(listen.visible, "Listen is on the row for the chosen tune")
	assert_eq(block._music_title.text, "Sunny Waltz")
	assert_false(block._music_list.visible, "the list is closed")
	assert_eq(change.label, "Change")
	change.pressed.emit()
	assert_true(block._music_list.visible, "Change opens the list")
	assert_eq(change.label, "Close list")
	# Picking a tune sends it and closes the list.
	block.choose("music", 3)
	assert_eq(int(park.rides.ride(id).music), 3)
	assert_false(block._music_list.visible)
	assert_eq(block._music_title.text, "Star Drift")
	# No tune: no Listen on the row.
	block.choose("music", -1)
	assert_false(listen.visible)
	assert_eq(block._music_title.text, "None")


# The profit chart -------------------------------------------------------------------

func _chart(values: Array, width_dp: float) -> UiTrendBars:
	var bars: UiTrendBars = UiTrendBars.new(120.0)
	nodes.append(bars)
	bars.amount_text = func(cents: int) -> String: return UiKit.money_exact(cents)
	var names: PackedStringArray = PackedStringArray()
	for i: int in values.size():
		names.append("M%d" % i)
	bars.set_data(PackedInt64Array(values), names)
	bars.size = Vector2(UiScale.dp(width_dp), bars.custom_minimum_size.y)
	return bars


func _assert_clear(bars: UiTrendBars, what: String) -> void:
	var layout: Dictionary = bars.plan()
	var amount: Rect2 = layout["amount"]
	for bar: Rect2 in layout["bars"]:
		assert_false(bar.intersects(amount), "%s: the figure is on a bar %s %s" % [what, bar, amount])
	assert_true(Rect2(Vector2.ZERO, bars.size).encloses(amount), "%s: the figure is inside the chart %s" % [what, amount])


func test_a_loss_figure_is_not_printed_over_its_bar() -> void:
	_assert_clear(_chart([-661124], 300.0), "one loss")
	_assert_clear(_chart([250000, -100000, -661124], 300.0), "newest loss, deeper than the rest")
	_assert_clear(_chart([-900000, -100000, -50000], 300.0), "newest loss shallower")
	_assert_clear(_chart([250000, 400000, 100000], 300.0), "gains")


func test_many_months_and_large_text_keep_the_figure_clear() -> void:
	var many: Array = []
	for i: int in 24:
		many.append(300000 if i % 2 == 0 else -250000)
	many[23] = -1234567
	_assert_clear(_chart(many, 300.0), "24 months")
	UiScale.text_scale = 2.0
	_assert_clear(_chart(many, 300.0), "24 months at 200 percent")
	_assert_clear(_chart([250000, -100000, -661124], 260.0), "three months at 200 percent")
	_assert_clear(_chart([-661124], 260.0), "one loss at 200 percent")


func test_the_figure_reads_at_4_5_to_1() -> void:
	assert_true(UiPal.contrast(UiPal.INK, UiPal.PAPER) >= 4.5, "ink on the card")
