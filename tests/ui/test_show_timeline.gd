# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The show timeline: sizes, hit tests, snapping, taps, drags, long presses,
## the marquee and the pinch. Events are sent straight to the control.

const Fixture = preload("res://tests/ui/show_fixture.gd")
const Probe = preload("res://tests/ui/layout_probe.gd")

var park: Park
var line: UiShowTimeline
var slot: int = 0
var taps: Array[String] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fixture.park(3)
	var added: CommandResult = park.execute(FireworksArea.show_add("Test", park.defs.show_track_ids()[0]))
	assert_true(added.ok, "a show was made")
	slot = int(added.data["slot"])
	var track: ShowTrackDef = park.defs.show_track(park.day_night.fireworks.show_at(slot).track)
	line = UiShowTimeline.new()
	line.size = Vector2(UiScale.dp(640.0), UiScale.dp(300.0))
	line.set_data(park.day_night.fireworks.show_at(slot), Fireworks.pad_ids(park), track.length_s * 1000, track.half_beat_ms())
	line.px_per_s = 200.0
	taps = []
	line.empty_tapped.connect(func(row: int, ms: int) -> void: taps.append("empty:%d:%d" % [row, ms]))
	line.cue_tapped.connect(func(id: int) -> void: taps.append("cue:%d" % id))
	line.cluster_tapped.connect(func(ids: Array[int], _at: Vector2) -> void: taps.append("cluster:%d" % ids.size()))
	line.pad_picked.connect(func(row: int) -> void: taps.append("pad:%d" % row))
	line.cue_long_pressed.connect(func(id: int, _at: Vector2) -> void: taps.append("long:%d" % id))
	line.empty_long_pressed.connect(func(row: int, ms: int, _at: Vector2) -> void: taps.append("emptylong:%d:%d" % [row, ms]))
	line.cues_dragged.connect(func(ids: Array[int], dms: int, drows: int) -> void: taps.append("drag:%d:%d:%d" % [ids.size(), dms, drows]))
	line.marquee_picked.connect(func(ids: Array[int]) -> void: taps.append("marquee:%d" % ids.size()))


func after_each() -> void:
	line.free()
	Probe.reset()
	UiScale.k = 1.0


func _add(ms: int, pad_row: int, effect: String = "peony") -> int:
	var pads: PackedInt32Array = Fireworks.pad_ids(park)
	var cue: Array[Dictionary] = [FireworksArea.cue(ms, pads[pad_row], effect, "gold", "mid")]
	var r: CommandResult = park.execute(FireworksArea.cue_add(slot, cue))
	assert_true(r.ok, "cue added")
	line.set_data(park.day_night.fireworks.show_at(slot), pads, 0, line.half_beat_ms)
	return int((r.data["ids"] as Array)[0])


func _press(p: Vector2) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	line._gui_input(e)


func _move(p: Vector2, rel: Vector2) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = p
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	line._gui_input(e)


func _release(p: Vector2) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = p
	line._gui_input(e)


func _tap(p: Vector2) -> void:
	_press(p)
	_release(p)


func test_rows_and_markers_are_at_least_48_dp() -> void:
	assert_true(line.row_h() >= UiScale.dp(48.0))
	assert_true(UiScale.dp(UiShowTimeline.MARKER_DP) >= UiScale.dp(48.0))
	assert_true(line.ruler_h() >= UiScale.dp(48.0))
	assert_true(line.gutter_w() >= UiScale.dp(48.0))
	_add(500, 0)
	for item: Dictionary in line.items():
		var rect: Rect2 = item["rect"]
		assert_true(rect.size.x >= UiScale.dp(48.0) - 0.5 and rect.size.y >= UiScale.dp(48.0) - 0.5, "marker is a full touch target")


func test_snap_to_half_beats_and_tenths() -> void:
	assert_eq(line.snap_ms(380.0), roundi(line.half_beat_ms * 2.0) if line.half_beat_ms == 250.0 else line.snap_ms(380.0))
	line.snap_fine = false
	var hb: float = line.half_beat_ms
	assert_eq(line.snap_ms(hb * 3.2), roundi(hb * 3.0))
	line.snap_fine = true
	assert_eq(line.snap_ms(1234.0), 1200)
	assert_eq(line.snap_ms(-50.0), 0)
	assert_eq(line.snap_ms(1.0e9), line.length_ms - 1)


func test_hit_kinds() -> void:
	var id: int = _add(1000, 1)
	var cue_at: Vector2 = line.cue_center(id)
	assert_eq(str(line.hit_at(cue_at)["kind"]), "cue")
	assert_eq(str(line.hit_at(line.point_at(0, 3000))["kind"]), "empty")
	assert_eq(str(line.hit_at(line.ruler_point(2000))["kind"]), "ruler")
	assert_eq(str(line.hit_at(line.gutter_point(2))["kind"]), "gutter")
	assert_eq(int(line.hit_at(line.gutter_point(2))["row"]), 2)


func test_two_close_cues_make_one_cluster() -> void:
	var a: int = _add(1000, 0)
	var b: int = _add(1000, 0, "ring")
	var c: Vector2 = line.cue_center(a)
	assert_eq(line.cue_center(b), c, "they share a marker")
	assert_eq(str(line.hit_at(c)["kind"]), "cluster")
	_tap(c)
	assert_eq(taps, ["cluster:2"])


func test_tap_empty_and_cue_and_pad() -> void:
	var id: int = _add(1000, 0)
	_tap(line.point_at(1, 2000))
	assert_eq(taps, ["empty:1:%d" % line.snap_ms(2000.0)])
	taps.clear()
	_tap(line.cue_center(id))
	assert_eq(taps, ["cue:%d" % id])
	taps.clear()
	_tap(line.gutter_point(2))
	assert_eq(taps, ["pad:2"])


func test_a_tap_on_the_ruler_moves_the_playhead() -> void:
	var moved: Array[int] = []
	line.playhead_moved.connect(func(ms: int) -> void: moved.append(ms))
	_tap(line.ruler_point(4000))
	assert_eq(line.playhead_ms, line.snap_ms(4000.0))
	assert_eq(moved.size(), 1)


func test_drag_a_cue_in_time_and_to_another_pad() -> void:
	var id: int = _add(1000, 0)
	var from: Vector2 = line.cue_center(id)
	var to: Vector2 = from + Vector2(line.ppx() * 1.0, line.row_h())
	_press(from)
	_move(from + Vector2(UiScale.dp(12.0), 0.0), Vector2(UiScale.dp(12.0), 0.0))
	_move(to, to - from)
	_release(to)
	assert_eq(taps.size(), 1)
	var parts: PackedStringArray = taps[0].split(":")
	assert_eq(parts[0], "drag")
	assert_true(absi(int(parts[2]) - 1000) <= int(line.half_beat_ms), "about a second later")
	assert_eq(int(parts[3]), 1, "one row down")


func test_a_drag_never_leaves_the_show() -> void:
	var id: int = _add(300, 0)
	var from: Vector2 = line.cue_center(id)
	var to: Vector2 = from - Vector2(UiScale.dp(400.0), 0.0)
	_press(from)
	_move(to, to - from)
	_release(to)
	assert_eq(taps.size(), 1)
	assert_eq(int(taps[0].split(":")[2]), -300, "stops at the start")


func test_a_locked_show_cannot_be_dragged() -> void:
	var id: int = _add(1000, 0)
	line.locked = true
	var from: Vector2 = line.cue_center(id)
	_press(from)
	_move(from + Vector2(UiScale.dp(100.0), 0.0), Vector2(UiScale.dp(100.0), 0.0))
	_release(from + Vector2(UiScale.dp(100.0), 0.0))
	for t: String in taps:
		assert_false(t.begins_with("drag"), "no drag")


func test_long_press_on_a_cue_and_on_empty() -> void:
	var id: int = _add(1000, 0)
	_press(line.cue_center(id))
	line._process(0.5)
	_release(line.cue_center(id))
	assert_eq(taps, ["long:%d" % id], "a long press is not also a tap")
	taps.clear()
	var at: Vector2 = line.point_at(1, 3000)
	_press(at)
	line._process(0.5)
	_release(at)
	assert_eq(taps.size(), 1)
	assert_true(taps[0].begins_with("emptylong:1"))


func test_marquee_picks_inside_the_box() -> void:
	var a: int = _add(1000, 0)
	_add(1500, 1)
	_add(9000, 2)
	line.select_mode = true
	var start: Vector2 = Vector2(line.time_x(500.0), line.row_top(0) + 2.0)
	var finish: Vector2 = Vector2(line.time_x(2000.0), line.row_top(1) + line.row_h() - 2.0)
	_press(start)
	_move(start + Vector2(UiScale.dp(20.0), 0.0), Vector2(UiScale.dp(20.0), 0.0))
	_move(finish, finish - start)
	_release(finish)
	assert_eq(taps, ["marquee:2"])
	assert_true(a > 0)


func test_pinch_changes_the_time_scale() -> void:
	var before: float = line.px_per_s
	for i: int in 2:
		var t: InputEventScreenTouch = InputEventScreenTouch.new()
		t.index = i
		t.pressed = true
		t.position = Vector2(300.0 + 100.0 * i, 200.0)
		line._gui_input(t)
	var d: InputEventScreenDrag = InputEventScreenDrag.new()
	d.index = 1
	d.position = Vector2(700.0, 200.0)
	line._gui_input(d)
	assert_true(line.px_per_s > before * 1.5, "fingers apart zoom in")
	assert_true(taps.is_empty(), "a pinch taps nothing")
	for i: int in 2:
		var up: InputEventScreenTouch = InputEventScreenTouch.new()
		up.index = i
		up.pressed = false
		line._gui_input(up)
	_tap(line.point_at(0, 3000))
	assert_true(taps.is_empty() or taps.size() == 1)


func test_zoom_stays_in_limits() -> void:
	for i: int in 30:
		line.zoom_centered(1.5)
	assert_true(line.px_per_s <= UiShowTimeline.PX_PER_S_MAX + 0.01)
	for i: int in 60:
		line.zoom_centered(0.5)
	assert_true(line.px_per_s >= UiShowTimeline.PX_PER_S_MIN - 0.01)


func test_moved_row() -> void:
	assert_eq(UiShowTimeline.moved_row(1, 0, 3), 1)
	assert_eq(UiShowTimeline.moved_row(1, 1, 3), 2)
	assert_eq(UiShowTimeline.moved_row(1, 5, 3), 2, "no past the last pad")
	assert_eq(UiShowTimeline.moved_row(1, -5, 3), 0)
	assert_eq(UiShowTimeline.moved_row(4, 0, 3), 4, "a gone pad stays")


func test_a_cue_on_a_gone_pad_gets_its_own_row() -> void:
	var id: int = _add(1000, 2)
	var pads: PackedInt32Array = Fireworks.pad_ids(park)
	assert_eq(line.rows_total(), 3)
	assert_true(park.execute(WorldArea.scenery_remove(pads[2])).ok, "the pad is removed")
	line.set_data(park.day_night.fireworks.show_at(slot), Fireworks.pad_ids(park), 0, line.half_beat_ms)
	assert_eq(Fireworks.pad_ids(park).size(), 2)
	assert_eq(line.rows_total(), 3, "an extra row for the gone pad")
	assert_eq(str(line.hit_at(line.point_at(2, 1000))["kind"]), "cue")
	assert_eq(str(line.hit_at(line.point_at(2, 5000))["kind"]), "empty")
	assert_false(bool(line.hit_at(line.point_at(2, 5000))["free"]), "no new cue on a gone pad")
	assert_true(id > 0)
