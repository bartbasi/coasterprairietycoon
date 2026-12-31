# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiShowTimeline
extends Control
## The timeline of the fireworks show editor (UX 13): a ruler with bars and
## times, one row for each launch pad, and the cues as 48 dp markers. It draws
## and reads touch, and it changes nothing. Everything the player does comes out
## as a signal and the editor sends the command.
##
## Time runs left to right. A tap on an empty spot in a row asks for a cue
## there. A drag on empty space scrolls, two fingers pinch the time scale, and
## the wheel scrolls (with Ctrl it zooms). A tap on a cue selects it, a drag
## moves it (with the whole selection when it is part of one), a long press
## asks for the menu. Cues closer together than a marker stack into one marker
## with a count. The ruler holds the playhead: a tap or a drag sets it. The
## pad numbers on the left pick which pad the next cue goes to.

signal empty_tapped(row: int, ms: int)
signal cue_tapped(id: int)
## Cues that stack into one marker: their ids and where the marker is (global).
signal cluster_tapped(ids: Array[int], at: Vector2)
signal cue_long_pressed(id: int, at: Vector2)
signal empty_long_pressed(row: int, ms: int, at: Vector2)
## Selected cues dragged to a new time and row. The editor applies it.
signal cues_dragged(ids: Array[int], delta_ms: int, row_delta: int)
signal playhead_moved(ms: int)
signal pad_picked(row: int)
signal marquee_picked(ids: Array[int])
signal view_changed

const ROW_DP: float = 52.0
const RULER_DP: float = 48.0
const GUTTER_DP: float = 52.0
const MARKER_DP: float = 48.0
## Room left of time zero and right of the end.
const MARGIN_DP: float = 30.0
const PX_PER_S_MIN: float = 16.0
const PX_PER_S_MAX: float = 640.0
const LONG_PRESS_S: float = 0.45
const EDGE_SCROLL_DP: float = 44.0

enum Mode { NONE, CUE, CLUSTER, EMPTY, RULER, GUTTER, DRAG, PAN, MARQUEE, PINCH, IGNORE }

var show_data: Fireworks.Show = null
## The launch pad ids, one for each row. Row n is pad n + 1.
var pads: PackedInt32Array = PackedInt32Array()
var length_ms: int = 60000
var half_beat_ms: float = 250.0
var snap_fine: bool = false
var select_mode: bool = false
var selected: Dictionary[int, bool] = {}
var playhead_ms: int = 0
var picked_row: int = 0
## While the preview plays the timeline is read only, except the ruler and the view.
var playing: bool = false
var locked: bool = false
## Dp of screen for each second of show, and the time at the left edge.
var px_per_s: float = 200.0
var scroll_s: float = 0.0
var scroll_px: float = 0.0
## A line of text for an empty show.
var empty_hint: String = "Tap a row to add a firework."

var _mode: int = Mode.NONE
var _down: Vector2 = Vector2.ZERO
var _last: Vector2 = Vector2.ZERO
var _travel: float = 0.0
var _held_s: float = 0.0
var _long_done: bool = false
var _hit: Dictionary = {}
## The cues being dragged, where they would land, and the pad row shift.
var _drag_ids: Array[int] = []
var _drag_ms: int = 0
var _drag_rows: int = 0
var _touches: Dictionary[int, Vector2] = {}
var _pinch_dist: float = 1.0
var _pinch_px_per_s: float = 200.0
var _marquee: Rect2 = Rect2()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_process(false)


func _get_minimum_size() -> Vector2:
	return Vector2(UiScale.dp(GUTTER_DP + 160.0), UiScale.dp(RULER_DP + ROW_DP * 1.4))


# Setup and geometry -----------------------------------------------------------

## Gives the timeline a show and its pads. A zero length keeps the old one.
func set_data(shown: Fireworks.Show, pad_ids: PackedInt32Array, length: int, half_beat: float) -> void:
	show_data = shown
	pads = pad_ids
	if length > 0:
		length_ms = length
	half_beat_ms = maxf(1.0, half_beat)
	_clamp_view()
	queue_redraw()


## The first zoom for a track. With bars and the width in dp that the time
## area has, about that many bars fill it (a bar is eight half beats). Without,
## a half beat is 56 dp wide, so neighbours fit.
func default_zoom(bars: float = 0.0, width_dp: float = 0.0) -> float:
	if bars > 0.0 and width_dp > 0.0:
		var bar_s: float = half_beat_ms * 8.0 / 1000.0
		var shown: float = minf(bars, maxf(1.0, float(length_ms) / (half_beat_ms * 8.0)))
		return clampf(width_dp / (shown * bar_s), PX_PER_S_MIN, PX_PER_S_MAX)
	return clampf(56.0 / (half_beat_ms / 1000.0), 60.0, 320.0)


## The width in dp the time area has, for a timeline this many dp wide.
static func time_width_dp(total_dp: float) -> float:
	return maxf(0.0, total_dp - GUTTER_DP - MARGIN_DP * 2.0)


## Scrolls so the time is in the middle of the area.
func center_on(ms: int) -> void:
	var span_s: float = (size.x - lead_x() - UiScale.dp(MARGIN_DP)) / maxf(1.0, ppx())
	scroll_s = float(ms) / 1000.0 - span_s * 0.5
	_clamp_view()
	view_changed.emit()
	queue_redraw()


## The time the area shows, from its left edge to its right edge, in ms.
func visible_range_ms() -> Vector2:
	return Vector2(maxf(0.0, x_time(lead_x())), minf(float(length_ms), x_time(size.x - UiScale.dp(MARGIN_DP))))


func ppx() -> float:
	return px_per_s * UiScale.k


func row_h() -> float:
	return UiScale.dp(ROW_DP)


func ruler_h() -> float:
	return UiScale.dp(RULER_DP)


func gutter_w() -> float:
	return UiScale.dp(GUTTER_DP)


func lead_x() -> float:
	return gutter_w() + UiScale.dp(MARGIN_DP)


func time_x(ms: float) -> float:
	return lead_x() + (ms / 1000.0 - scroll_s) * ppx()


func x_time(x: float) -> float:
	return ((x - lead_x()) / ppx() + scroll_s) * 1000.0


func row_top(row: int) -> float:
	return ruler_h() + float(row) * row_h() - scroll_px


## True when some cue sits on a pad that is gone (it gets a last row).
func has_gone_row() -> bool:
	if show_data == null:
		return false
	for c: Dictionary in show_data.cues:
		if not pads.has(int(c["pad"])):
			return true
	return false


func rows_total() -> int:
	return pads.size() + (1 if has_gone_row() else 0)


func cue_row(c: Dictionary) -> int:
	var at: int = pads.find(int(c["pad"]))
	return at if at >= 0 else pads.size()


func _row_at_y(y: float) -> int:
	if y < ruler_h():
		return -1
	var row: int = floori((y - ruler_h() + scroll_px) / row_h())
	return row if row >= 0 and row < rows_total() else -1


func _max_scroll_px() -> float:
	return maxf(0.0, float(rows_total()) * row_h() - (size.y - ruler_h()))


func _max_scroll_s() -> float:
	var view_s: float = (size.x - lead_x() - UiScale.dp(MARGIN_DP)) / maxf(1.0, ppx())
	return maxf(0.0, float(length_ms) / 1000.0 - view_s)


func _min_scroll_s() -> float:
	return -UiScale.dp(MARGIN_DP * 0.5) / maxf(1.0, ppx())


func _clamp_view() -> void:
	px_per_s = clampf(px_per_s, PX_PER_S_MIN, PX_PER_S_MAX)
	scroll_s = clampf(scroll_s, _min_scroll_s(), maxf(_min_scroll_s(), _max_scroll_s()))
	scroll_px = clampf(scroll_px, 0.0, _max_scroll_px())


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_clamp_view()
		queue_redraw()


## The nearest time on the grid: a half beat, or a tenth of a second.
func snap_ms(ms: float) -> int:
	var snapped_ms: float
	if snap_fine:
		snapped_ms = roundf(ms / 100.0) * 100.0
	else:
		snapped_ms = roundf(roundf(ms / half_beat_ms) * half_beat_ms)
	return clampi(int(snapped_ms), 0, maxi(0, length_ms - 1))


## Scrolls so the time is on screen, with room around it.
func ensure_visible(ms: int) -> void:
	var x: float = time_x(float(ms))
	var left: float = lead_x()
	var right: float = size.x - UiScale.dp(MARGIN_DP)
	if x < left:
		scroll_s += (x - left) / ppx() - 0.5
	elif x > right:
		scroll_s += (x - right) / ppx() + 0.5
	else:
		return
	_clamp_view()
	view_changed.emit()
	queue_redraw()


func ensure_row_visible(row: int) -> void:
	if row < 0 or row >= rows_total():
		return
	var top: float = float(row) * row_h()
	var room: float = size.y - ruler_h()
	if top < scroll_px:
		scroll_px = top
	elif top + row_h() > scroll_px + room:
		scroll_px = top + row_h() - room
	_clamp_view()
	queue_redraw()


func zoom_at(factor: float, anchor_x: float) -> void:
	var anchor_ms: float = x_time(anchor_x)
	px_per_s = clampf(px_per_s * factor, PX_PER_S_MIN, PX_PER_S_MAX)
	scroll_s = anchor_ms / 1000.0 - (anchor_x - lead_x()) / ppx()
	_clamp_view()
	view_changed.emit()
	queue_redraw()


func zoom_centered(factor: float) -> void:
	zoom_at(factor, lead_x() + (size.x - lead_x()) * 0.5)


# What is where ----------------------------------------------------------------

## The markers: cues in one row closer than a marker stack into one. Cues in
## skip are left out. Each: {"rect", "ids", "row", "first"}.
func items(skip: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if show_data == null:
		return out
	var rows: Array[Array] = []
	for r: int in rows_total():
		rows.append([])
	for c: Dictionary in show_data.cues:
		if skip.has(int(c["id"])):
			continue
		rows[cue_row(c)].append(c)
	var marker: float = UiScale.dp(MARKER_DP)
	for r: int in rows.size():
		var list: Array = rows[r]
		var i: int = 0
		while i < list.size():
			var first: Dictionary = list[i]
			var x0: float = time_x(float(int(first["ms"])))
			var ids: Array[int] = [int(first["id"])]
			var j: int = i + 1
			while j < list.size() and time_x(float(int((list[j] as Dictionary)["ms"]))) - x0 < marker:
				ids.append(int((list[j] as Dictionary)["id"]))
				j += 1
			var cy: float = row_top(r) + row_h() * 0.5
			out.append({"rect": Rect2(x0 - marker * 0.5, cy - marker * 0.5, marker, marker), "ids": ids, "row": r, "first": first})
			i = j
	return out


## What is under a local point: {"kind": "cue" | "cluster" | "empty" | "ruler"
## | "gutter" | "none", and "id", "ids", "row", "ms"}.
func hit_at(p: Vector2) -> Dictionary:
	if p.y < ruler_h():
		if p.x < gutter_w():
			return {"kind": "none"}
		return {"kind": "ruler", "ms": snap_ms(x_time(p.x))}
	var row: int = _row_at_y(p.y)
	if row < 0:
		return {"kind": "none"}
	if p.x < gutter_w():
		return {"kind": "gutter" if row < pads.size() else "none", "row": row}
	for item: Dictionary in items():
		if (item["rect"] as Rect2).has_point(p):
			var ids: Array[int] = item["ids"]
			if ids.size() == 1:
				return {"kind": "cue", "id": ids[0], "ids": ids, "row": int(item["row"])}
			return {"kind": "cluster", "ids": ids, "row": int(item["row"])}
	return {"kind": "empty", "row": row, "ms": snap_ms(x_time(p.x)), "free": row < pads.size()}


## The middle of a cue's marker in local coordinates, or an invalid point.
func cue_center(id: int) -> Vector2:
	for item: Dictionary in items():
		if (item["ids"] as Array).has(id):
			return (item["rect"] as Rect2).get_center()
	return Vector2(-1.0, -1.0)


## A point in a row at a time, for taps. Local coordinates.
func point_at(row: int, ms: int) -> Vector2:
	return Vector2(time_x(float(ms)), row_top(row) + row_h() * 0.5)


func ruler_point(ms: int) -> Vector2:
	return Vector2(time_x(float(ms)), ruler_h() * 0.5)


func gutter_point(row: int) -> Vector2:
	return Vector2(gutter_w() * 0.5, row_top(row) + row_h() * 0.5)


# Touch --------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		_on_touch(touch)
		accept_event()
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		_on_touch_drag(drag)
		accept_event()
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		_on_button(button)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		if _mode != Mode.NONE and _mode != Mode.IGNORE and _mode != Mode.PINCH:
			_on_motion(motion.position, motion.relative)
		accept_event()


## Two fingers pinch the time scale. The first finger also arrives as the mouse,
## so a second finger cancels what the first one had started.
func _on_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		_touches[touch.index] = touch.position
		if _touches.size() == 2:
			_cancel_gesture()
			_mode = Mode.PINCH
			var pts: Array = _touches.values()
			_pinch_dist = maxf(1.0, (pts[0] as Vector2).distance_to(pts[1]))
			_pinch_px_per_s = px_per_s
	else:
		_touches.erase(touch.index)
		if _mode == Mode.PINCH and _touches.size() < 2:
			# The finger that is left must not start a tap or a drag.
			_mode = Mode.IGNORE


func _on_touch_drag(drag: InputEventScreenDrag) -> void:
	if not _touches.has(drag.index):
		return
	_touches[drag.index] = drag.position
	if _mode != Mode.PINCH or _touches.size() < 2:
		return
	var pts: Array = _touches.values()
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	var mid: float = (a.x + b.x) * 0.5
	var anchor_ms: float = x_time(mid)
	px_per_s = clampf(_pinch_px_per_s * a.distance_to(b) / _pinch_dist, PX_PER_S_MIN, PX_PER_S_MAX)
	scroll_s = anchor_ms / 1000.0 - (mid - lead_x()) / ppx()
	_clamp_view()
	view_changed.emit()
	queue_redraw()


func _on_button(button: InputEventMouseButton) -> void:
	match button.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if not button.pressed:
				return
			var up: bool = button.button_index == MOUSE_BUTTON_WHEEL_UP
			if button.ctrl_pressed:
				zoom_at(1.18 if up else 1.0 / 1.18, button.position.x)
			elif button.shift_pressed:
				scroll_px -= (1.0 if up else -1.0) * row_h()
				_clamp_view()
				queue_redraw()
			else:
				scroll_s -= (1.0 if up else -1.0) * 120.0 / ppx()
				_clamp_view()
				view_changed.emit()
				queue_redraw()
		MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press(button.position)
			else:
				_release(button.position)


func _press(at: Vector2) -> void:
	if _touches.size() >= 2:
		_mode = Mode.IGNORE
		return
	_down = at
	_last = at
	_travel = 0.0
	_held_s = 0.0
	_long_done = false
	_drag_ids = []
	_hit = hit_at(at)
	var kind: String = str(_hit.get("kind", "none"))
	match kind:
		"cue":
			_mode = Mode.CUE if not playing else Mode.PAN
		"cluster":
			_mode = Mode.CLUSTER if not playing else Mode.PAN
		"empty":
			_mode = Mode.EMPTY if not playing else Mode.PAN
		"ruler":
			_mode = Mode.RULER
			playhead_ms = int(_hit["ms"])
			playhead_moved.emit(playhead_ms)
			queue_redraw()
		"gutter":
			_mode = Mode.GUTTER
		_:
			_mode = Mode.PAN
	set_process(true)


func _on_motion(at: Vector2, rel: Vector2) -> void:
	_travel = maxf(_travel, at.distance_to(_down))
	_last = at
	var dead: float = UiScale.dp(8.0)
	match _mode:
		Mode.RULER:
			var ms: int = snap_ms(x_time(at.x))
			if ms != playhead_ms:
				playhead_ms = ms
				playhead_moved.emit(ms)
				queue_redraw()
		Mode.CUE:
			if _travel >= dead and not locked:
				_begin_drag()
			elif _travel >= dead:
				_mode = Mode.PAN
		Mode.CLUSTER, Mode.EMPTY, Mode.GUTTER:
			if _travel >= dead:
				if _mode == Mode.EMPTY and select_mode:
					_mode = Mode.MARQUEE
				else:
					_mode = Mode.PAN
		Mode.DRAG:
			_update_drag(at)
		Mode.MARQUEE:
			_marquee = Rect2(_down, at - _down).abs()
			queue_redraw()
		Mode.PAN:
			scroll_s -= rel.x / ppx()
			scroll_px -= rel.y
			_clamp_view()
			view_changed.emit()
			queue_redraw()


func _begin_drag() -> void:
	var id: int = int(_hit["id"])
	_drag_ids = []
	if selected.has(id):
		for c: Dictionary in show_data.cues:
			if selected.has(int(c["id"])):
				_drag_ids.append(int(c["id"]))
	else:
		_drag_ids.append(id)
	_drag_ms = 0
	_drag_rows = 0
	_mode = Mode.DRAG
	_update_drag(_last)


## Works out where the dragged cues would land. The cue under the finger snaps
## to the grid and the rest keep their distance from it. No cue leaves the
## show, and none leaves the rows.
func _update_drag(at: Vector2) -> void:
	var lead: Dictionary = _cue(int(_hit["id"]))
	if lead.is_empty():
		return
	var want: int = snap_ms(float(int(lead["ms"])) + x_time(at.x) - x_time(_down.x))
	var delta: int = want - int(lead["ms"])
	var low: int = -length_ms
	var high: int = length_ms
	for id: int in _drag_ids:
		var c: Dictionary = _cue(id)
		low = maxi(low, -int(c["ms"]))
		high = mini(high, length_ms - 1 - int(c["ms"]))
	_drag_ms = clampi(delta, low, maxi(low, high))
	# The cue under the finger decides the rows, and stays on a pad row.
	var lead_row: int = cue_row(lead)
	var up: int = -lead_row
	var down: int = maxi(0, pads.size() - 1 - lead_row)
	var want_rows: int = roundi((at.y - _down.y) / row_h())
	_drag_rows = clampi(want_rows, mini(up, 0), down)
	if lead_row >= pads.size() and want_rows >= 0:
		_drag_rows = 0
	queue_redraw()


## The row a dragged cue lands in. With no row shift it stays where it was,
## even on a pad that is gone. With one it lands on a real pad row.
static func moved_row(row: int, rows: int, pad_count: int) -> int:
	if rows == 0 or pad_count <= 0:
		return row
	return clampi(row + rows, 0, pad_count - 1)


func _cue(id: int) -> Dictionary:
	if show_data == null:
		return {}
	var at: int = show_data.cue_index(id)
	return show_data.cues[at] if at >= 0 else {}


func _release(at: Vector2) -> void:
	var mode: int = _mode
	var was_long: bool = _long_done
	_mode = Mode.NONE
	set_process(false)
	if mode == Mode.NONE or mode == Mode.IGNORE or mode == Mode.PINCH:
		return
	var tap: bool = _travel < UiScale.dp(8.0) and not was_long
	match mode:
		Mode.CUE:
			if tap:
				cue_tapped.emit(int(_hit["id"]))
		Mode.CLUSTER:
			if tap:
				var rect: Rect2 = Rect2()
				for item: Dictionary in items():
					if (item["ids"] as Array) == (_hit["ids"] as Array):
						rect = item["rect"]
				cluster_tapped.emit(_hit["ids"], get_global_transform() * rect.get_center())
		Mode.EMPTY:
			if tap:
				empty_tapped.emit(int(_hit["row"]), int(_hit["ms"]))
		Mode.GUTTER:
			if tap:
				pad_picked.emit(int(_hit["row"]))
		Mode.DRAG:
			var ids: Array[int] = _drag_ids
			var delta: int = _drag_ms
			var rows: int = _drag_rows
			_drag_ids = []
			queue_redraw()
			if delta != 0 or rows != 0:
				cues_dragged.emit(ids, delta, rows)
		Mode.MARQUEE:
			var found: Array[int] = []
			var every: Array[Dictionary] = show_data.cues if show_data != null else ([] as Array[Dictionary])
			for c: Dictionary in every:
				var centre: Vector2 = point_at(cue_row(c), int(c["ms"]))
				if _marquee.has_point(centre):
					found.append(int(c["id"]))
			_marquee = Rect2()
			queue_redraw()
			marquee_picked.emit(found)
	if mode == Mode.RULER:
		queue_redraw()


func _process(delta: float) -> void:
	if _mode == Mode.NONE or _mode == Mode.IGNORE or _mode == Mode.PINCH:
		set_process(false)
		return
	_held_s += delta
	if not _long_done and _held_s >= LONG_PRESS_S and _travel < UiScale.dp(8.0) and (_mode == Mode.CUE or _mode == Mode.CLUSTER or _mode == Mode.EMPTY):
		_long_done = true
		var global: Vector2 = get_global_transform() * _down
		if _mode == Mode.EMPTY:
			empty_long_pressed.emit(int(_hit["row"]), int(_hit["ms"]), global)
		elif _mode == Mode.CUE:
			cue_long_pressed.emit(int(_hit["id"]), global)
		else:
			cluster_tapped.emit(_hit["ids"], global)
	# Near the edge a dragged cue scrolls the time on.
	if _mode == Mode.DRAG:
		var edge: float = UiScale.dp(EDGE_SCROLL_DP)
		var push: float = 0.0
		if _last.x > size.x - edge:
			push = 1.0
		elif _last.x < gutter_w() + edge:
			push = -1.0
		if push != 0.0:
			scroll_s += push * delta * 2.5
			_clamp_view()
			_update_drag(_last)
			view_changed.emit()
			queue_redraw()


## Stops whatever a finger or the mouse had started.
func _cancel_gesture() -> void:
	_mode = Mode.NONE
	_drag_ids = []
	_marquee = Rect2()
	set_process(false)
	queue_redraw()


# Drawing ------------------------------------------------------------------------

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	draw_rect(Rect2(0.0, 0.0, w, h), UiPal.PAPER_DIM)
	var rows: int = rows_total()
	var k: float = UiScale.k
	# Rows, in two shades, and the past-the-end shade.
	for r: int in rows:
		var top: float = row_top(r)
		if top > h or top + row_h() < 0.0:
			continue
		var shade: Color = UiPal.WHITE if r % 2 == 0 else UiPal.PAPER
		if r >= pads.size():
			shade = Color("fde8d0")
		draw_rect(Rect2(0.0, top, w, row_h()), shade)
	var end_x: float = time_x(float(length_ms))
	if end_x < w:
		draw_rect(Rect2(maxf(end_x, 0.0), ruler_h(), w - maxf(end_x, 0.0), maxf(0.0, h - ruler_h())), Color(UiPal.INK, 0.12))
	_draw_grid()
	_draw_cues()
	if _marquee.size.x > 0.0 or _marquee.size.y > 0.0:
		draw_rect(_marquee, Color(UiPal.SKY, 0.25))
		draw_rect(_marquee, UiPal.INK, false, maxf(1.0, 1.5 * k))
	if show_data != null and show_data.cues.is_empty() and rows > 0:
		var font: Font = UiFont.regular()
		var fs: int = UiScale.sp(14.0)
		draw_multiline_string(font, Vector2(lead_x() + UiScale.dp(8.0), ruler_h() + (row_h() - font.get_height(fs)) * 0.5 + font.get_ascent(fs)), empty_hint, HORIZONTAL_ALIGNMENT_LEFT, maxf(40.0, w - lead_x() - UiScale.dp(8.0)), fs, 2, UiPal.SOFT)
	_draw_gutter()
	_draw_ruler()
	_draw_corner()
	_draw_playhead()


## Beat lines in the rows. Bars are stronger. When beats crowd together only
## every second, fourth, eighth line is drawn.
func _draw_grid() -> void:
	var beat_px: float = half_beat_ms * 2.0 / 1000.0 * ppx()
	var step: int = 1
	while beat_px * float(step) < UiScale.dp(10.0) and step < 64:
		step *= 2
	var first: int = maxi(0, floori(x_time(gutter_w()) / (half_beat_ms * 2.0)) - 1)
	var last: int = ceili(x_time(size.x) / (half_beat_ms * 2.0)) + 1
	var line: float = maxf(1.0, UiScale.dp(1.0))
	var bottom: float = size.y
	for beat: int in range(first - first % step, last + 1, step):
		var ms: float = float(beat) * half_beat_ms * 2.0
		if ms > float(length_ms):
			break
		var x: float = time_x(ms)
		if x < gutter_w() or x > size.x:
			continue
		var bar: bool = beat % 4 == 0
		draw_line(Vector2(x, ruler_h()), Vector2(x, bottom), Color(UiPal.INK, 0.22 if bar else 0.09), line * (1.6 if bar else 1.0))
		# A faint half beat line when there is room.
		if step == 1 and not snap_fine and beat_px >= UiScale.dp(60.0):
			var xh: float = time_x(ms + half_beat_ms)
			if xh <= size.x:
				draw_line(Vector2(xh, ruler_h()), Vector2(xh, bottom), Color(UiPal.INK, 0.05), line)
	if snap_fine:
		var tenth_px: float = 0.1 * ppx()
		if tenth_px >= UiScale.dp(12.0):
			var t0: int = maxi(0, floori(x_time(gutter_w()) / 100.0))
			for t: int in range(t0, ceili(x_time(size.x) / 100.0) + 1):
				if t * 100 > length_ms:
					break
				var xt: float = time_x(float(t * 100))
				if xt >= gutter_w() and xt <= size.x and t % 5 != 0:
					draw_line(Vector2(xt, ruler_h()), Vector2(xt, bottom), Color(UiPal.INK, 0.05), line)


func _draw_ruler() -> void:
	var rh: float = ruler_h()
	draw_rect(Rect2(0.0, 0.0, size.x, rh), UiPal.PAPER_DEEP)
	draw_line(Vector2(0.0, rh), Vector2(size.x, rh), Color(UiPal.INK, 0.35), maxf(1.0, UiScale.dp(1.5)))
	var font: Font = UiFont.regular()
	var bold: Font = UiFont.bold()
	var fs: int = UiScale.sp(12.0)
	var two_lines: bool = font.get_height(fs) * 2.0 + UiScale.dp(4.0) <= rh
	var bar_ms: float = half_beat_ms * 8.0
	var bar_px: float = bar_ms / 1000.0 * ppx()
	var step: int = 1
	while bar_px * float(step) < UiScale.dp(54.0) and step < 256:
		step *= 2
	var first: int = maxi(0, floori(x_time(gutter_w()) / bar_ms) - 1)
	var last: int = ceili(x_time(size.x) / bar_ms) + 1
	var tick_h: float = UiScale.dp(8.0)
	for bar: int in range(first - first % step, last + 1, step):
		var ms: float = float(bar) * bar_ms
		if ms > float(length_ms):
			break
		var x: float = time_x(ms)
		if x < gutter_w() - 1.0 or x > size.x:
			continue
		draw_line(Vector2(x, rh - tick_h), Vector2(x, rh), UiPal.INK, maxf(1.0, UiScale.dp(1.5)))
		var top_y: float = (UiScale.dp(2.0) + bold.get_ascent(fs)) if two_lines else (rh - bold.get_height(fs)) * 0.5 + bold.get_ascent(fs)
		draw_string(bold, Vector2(x + UiScale.dp(4.0), top_y), str(bar + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK)
		if two_lines:
			draw_string(font, Vector2(x + UiScale.dp(4.0), UiScale.dp(2.0) + font.get_height(fs) + font.get_ascent(fs)), UiShowWords.clock_text(roundi(ms)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.SOFT)
	# The end of the music.
	var ex: float = time_x(float(length_ms))
	if ex >= gutter_w() and ex <= size.x + 1.0:
		draw_line(Vector2(ex, 0.0), Vector2(ex, size.y), UiPal.INK, maxf(1.5, UiScale.dp(2.0)))
		var tag: String = "End"
		var tw: float = bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(bold, Vector2(ex - tw - UiScale.dp(4.0), rh - UiScale.dp(4.0)), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK)


func _draw_gutter() -> void:
	var gw: float = gutter_w()
	draw_rect(Rect2(0.0, 0.0, gw, size.y), UiPal.PAPER_DEEP)
	draw_line(Vector2(gw, 0.0), Vector2(gw, size.y), Color(UiPal.INK, 0.35), maxf(1.0, UiScale.dp(1.5)))
	var font: Font = UiFont.bold()
	var fs: int = UiScale.sp(16.0)
	for r: int in rows_total():
		var top: float = row_top(r)
		if top > size.y or top + row_h() < ruler_h():
			continue
		var chip: Rect2 = Rect2(UiScale.dp(3.0), top + UiScale.dp(2.0), gw - UiScale.dp(6.0), row_h() - UiScale.dp(4.0))
		var gone: bool = r >= pads.size()
		var on: bool = r == picked_row and not gone
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = UiPal.GOLD if on else (UiPal.PAPER if not gone else Color("fde8d0"))
		box.set_corner_radius_all(roundi(UiScale.dp(10.0)))
		box.anti_aliasing = true
		if on:
			box.border_color = UiPal.INK
			box.set_border_width_all(maxi(2, roundi(UiScale.dp(2.0))))
		draw_style_box(box, chip)
		if gone:
			UiIcons.draw(self, &"warn", Rect2(chip.position + chip.size * 0.18, chip.size * 0.64), UiPal.INK, 0.0, UiPal.INK)
			continue
		var label: String = str(r + 1)
		var tw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var mid_y: float = chip.position.y + chip.size.y * 0.5
		draw_string(font, Vector2(chip.position.x + (chip.size.x - tw) * 0.5, mid_y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK)


## The corner over the first row's gutter: what the column is.
func _draw_corner() -> void:
	var gw: float = gutter_w()
	draw_rect(Rect2(0.0, 0.0, gw, ruler_h()), UiPal.PAPER_DEEP)
	draw_line(Vector2(gw, 0.0), Vector2(gw, ruler_h()), Color(UiPal.INK, 0.35), maxf(1.0, UiScale.dp(1.5)))
	var corner_font: Font = UiFont.regular()
	var cs: int = UiScale.sp(12.0)
	var corner_w: float = corner_font.get_string_size("Pads", HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
	draw_string(corner_font, Vector2((gw - corner_w) * 0.5, (ruler_h() + corner_font.get_height(cs)) * 0.5 - corner_font.get_descent(cs)), "Pads", HORIZONTAL_ALIGNMENT_LEFT, -1, cs, UiPal.INK)


func _draw_cues() -> void:
	var skip: Dictionary = {}
	for id: int in _drag_ids:
		skip[id] = true
	for item: Dictionary in items(skip):
		var rect: Rect2 = item["rect"]
		if rect.end.x < gutter_w() or rect.position.x > size.x or rect.end.y < ruler_h() or rect.position.y > size.y:
			continue
		var ids: Array[int] = item["ids"]
		var first: Dictionary = item["first"]
		var on: bool = false
		for id: int in ids:
			if selected.has(id):
				on = true
		_draw_marker(rect, first, on, int(item["row"]) >= pads.size(), ids.size())
	# The cues being dragged, where they would land, and where they were.
	for id: int in _drag_ids:
		var c: Dictionary = _cue(id)
		if c.is_empty():
			continue
		var from_rect: Rect2 = Rect2(point_at(cue_row(c), int(c["ms"])) - Vector2.ONE * UiScale.dp(MARKER_DP) * 0.5, Vector2.ONE * UiScale.dp(MARKER_DP))
		draw_rect(from_rect.grow(-UiScale.dp(4.0)), Color(UiPal.INK, 0.35), false, maxf(1.0, UiScale.dp(1.5)))
		var to_row: int = moved_row(cue_row(c), _drag_rows, pads.size())
		var to_rect: Rect2 = Rect2(point_at(to_row, int(c["ms"]) + _drag_ms) - Vector2.ONE * UiScale.dp(MARKER_DP) * 0.5, Vector2.ONE * UiScale.dp(MARKER_DP))
		_draw_marker(to_rect, c, true, false, 1)


## One marker: the color, the effect icon, the color's mark and the height's
## letter. A ring and a tick mark it as picked. A count shows for a stack.
func _draw_marker(rect: Rect2, c: Dictionary, on: bool, dim: bool, count: int) -> void:
	var color: String = str(c["color"])
	var effect: String = str(c["effect"])
	if count > 1:
		UiSwatchButton.paint(self, Rect2(rect.position + Vector2(UiScale.dp(4.0), -UiScale.dp(3.0)), rect.size).grow(-UiScale.dp(2.0)), color, false, dim)
	UiSwatchButton.paint(self, rect.grow(-UiScale.dp(2.0)), color, on, dim)
	var ink: Color = UiShowWords.SWATCH_TEXT.get(color, UiPal.INK)
	var inner: Rect2 = rect.grow(-UiScale.dp(5.0))
	# The marker is a fixed 48 dp, so its letters stop growing with the text size.
	var fs: int = mini(UiScale.sp(12.0), roundi(UiScale.dp(15.0)))
	var font: Font = UiFont.bold()
	var text_h: float = font.get_height(fs)
	var icon_side: float = clampf(inner.size.y - text_h - UiScale.dp(1.0), UiScale.dp(14.0), UiScale.dp(28.0))
	var icon_rect: Rect2 = Rect2(inner.position.x + (inner.size.x - icon_side) * 0.5, inner.position.y, icon_side, icon_side)
	UiIcons.draw(self, UiShowIcons.of_effect(effect), icon_rect, ink, 0.0, ink)
	var base: float = inner.end.y - font.get_descent(fs)
	# The color's mark, bottom left: a dot, ring, triangle, diamond, plus or bar.
	var mark_side: float = clampf(text_h, UiScale.dp(11.0), UiScale.dp(16.0))
	var mark_box: Rect2 = Rect2(inner.position.x, inner.end.y - mark_side - font.get_descent(fs) * 0.5, mark_side, mark_side)
	UiShowIcons.draw_mark(self, mark_box, color, ink, maxf(1.5, UiScale.dp(1.6)))
	var hl: String = UiShowWords.HEIGHT_LETTERS.get(str(c["height"]), "")
	var hw: float = font.get_string_size(hl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(inner.end.x - hw, base), hl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	if count > 1:
		var label: String = "x%d" % count
		var tw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pill: Rect2 = Rect2(rect.end.x - tw - UiScale.dp(10.0), rect.position.y - UiScale.dp(2.0), tw + UiScale.dp(8.0), text_h + UiScale.dp(2.0))
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = UiPal.INK
		box.set_corner_radius_all(roundi(pill.size.y * 0.5))
		box.anti_aliasing = true
		draw_style_box(box, pill)
		draw_string(font, Vector2(pill.position.x + UiScale.dp(4.0), pill.end.y - font.get_descent(fs) - UiScale.dp(1.0)), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.PAPER)


func _draw_playhead() -> void:
	var x: float = time_x(float(playhead_ms))
	if x < gutter_w() - 1.0 or x > size.x + 1.0:
		return
	var w: float = maxf(2.0, UiScale.dp(2.5))
	draw_line(Vector2(x, ruler_h() * 0.4), Vector2(x, size.y), UiPal.INK, w + 2.0)
	draw_line(Vector2(x, ruler_h() * 0.4), Vector2(x, size.y), UiPal.ORANGE, w)
	var half: float = UiScale.dp(10.0)
	var top: float = UiScale.dp(1.0)
	var tip: float = ruler_h() * 0.62
	var tri: PackedVector2Array = PackedVector2Array([Vector2(x - half, top), Vector2(x + half, top), Vector2(x, tip)])
	draw_colored_polygon(tri, UiPal.ORANGE)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), UiPal.INK, maxf(1.5, UiScale.dp(1.5)), true)
