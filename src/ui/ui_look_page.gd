# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiLookPage
extends VBoxContainer
## The Look page of a ride, a stall or a scenery item. It first shows the
## colors the thing wears, slot by slot, with a Change colors button. That
## opens the picker (UiPaintPicker) inside the page. Every tap shows in the
## park at once. Done keeps the visit as one undo step. Cancel brings back
## what was. Closing the panel with the picker open keeps what is on screen.

## A line for the message area.
signal message(text: String, good: bool)
## The picker was closed, kept or not. Used when the page stands in a tray.
signal closed

var target: UiPaintTarget
var tools: ToolHost
var picker: UiPaintPicker
var session: UiPaintSession
var change_button: UiButton
var _summary: VBoxContainer
## The picture of the thing: the real model in its colors (ModelPreview) when
## it has one, else the build card picture. It stays above the picker, so each
## tap shows on it at once.
var _picture: UiThumbView
var _preview: ModelPreview
## The board with the player's words on the picture of a sign (the model has
## only its posts; the park view draws the board, so this draws it too).
var _board: WordBoard
var _board_key: String = ""
var _picture_node: Control
## The panel this page sits in, while the picker has its buttons pinned there.
var _pinned_in: UiInfoPanel
var _rows_box: VBoxContainer
var _dots: Array[Dot] = []
var _values: Array[Label] = []
var _shown: PackedInt32Array = PackedInt32Array()
var _wait: float = 0.0
## True while the page lives in a tray with no summary: it opens the picker at once.
var _direct: bool = false


## One slot's present color: a dot, drawn the way the picker's chips draw it.
class Dot:
	extends Control
	var color: Color = Color(0, 0, 0, 0):
		set(value):
			color = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(UiScale.dp(26.0), UiScale.dp(26.0))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		UiPaintChip.paint_dot(self, size * 0.5, minf(size.x, size.y), color)


## Adds a Look tab to an info panel when the thing can be painted. Returns the
## page, or null when it has no slots.
static func attach(panel: UiInfoPanel, kind: String) -> UiLookPage:
	if panel == null or panel.park == null:
		return null
	var thing: UiPaintTarget = UiPaintTarget.of(panel.park, kind, panel.object_id)
	if not thing.paintable():
		return null
	var look: UiLookPage = UiLookPage.new(thing, panel.tools)
	look.message.connect(panel.say)
	panel.add_tab("Look").add_child(look)
	return look


## Adds a Look tile to the end of the builder's Extras tray when the ride can
## be painted. show is called with the page to put in the tray. close is called
## when the page is done.
static func add_to_tray(column: VBoxContainer, shown_park: Park, tool_host: ToolHost, ride_id: int, show: Callable, close: Callable) -> void:
	var thing: UiPaintTarget = UiPaintTarget.of(shown_park, "ride", ride_id)
	if column == null or not thing.paintable():
		return
	column.add_child(UiKit.label("Look", 13.0, UiPal.SOFT))
	var tile: UiButton = UiKit.button("Colors", UiButton.Look.TILE, &"land_paint", 150.0, 56.0)
	tile.inline = true
	tile.fit_text = false
	tile.font_sp = 14.0
	tile.custom_minimum_size = Vector2(UiScale.dp(150.0), UiScale.dp(56.0))
	tile.pressed.connect(func() -> void:
		close.call()
		var page: UiLookPage = UiLookPage.new(thing, tool_host, true)
		page.closed.connect(close)
		show.call(page))
	column.add_child(tile)


func _init(thing: UiPaintTarget = null, tool_host: ToolHost = null, open_now: bool = false) -> void:
	target = thing
	tools = tool_host
	_direct = open_now
	add_theme_constant_override(&"separation", roundi(UiScale.dp(8.0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if target == null:
		return
	_summary = UiKit.vbox(8.0)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not _direct:
		_add_picture()
	_summary.add_child(UiKit.label("The colors of %s. Painting is free, and you can undo it." % target.display_name(), 13.0, UiPal.SOFT))
	_rows_box = UiKit.vbox(4.0)
	var names: PackedStringArray = target.slots()
	for i: int in names.size():
		var row: HBoxContainer = UiKit.hbox(8.0)
		var dot: Dot = Dot.new()
		row.add_child(dot)
		_dots.append(dot)
		var left: Label = UiKit.label(names[i], 14.0, UiPal.SOFT)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		var right: Label = UiKit.label("", 14.0, UiPal.INK, true, false)
		right.size_flags_horizontal = Control.SIZE_SHRINK_END
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(right)
		_values.append(right)
		_rows_box.add_child(row)
	_summary.add_child(_rows_box)
	change_button = UiKit.primary("Change colors", &"land_paint")
	change_button.pressed.connect(open_picker)
	_summary.add_child(change_button)
	if target.kind == "ride":
		var cars: UiCarsRow = UiCarsRow.new(target.park, target.id)
		if cars.shown():
			cars.message.connect(func(text: String, good: bool) -> void: message.emit(text, good))
			_summary.add_child(cars)
		else:
			cars.free()
	add_child(_summary)
	show_summary()
	set_process(true)
	if _direct:
		_summary.visible = false
		open_picker()


## The picture goes first on the page, over the summary and the picker.
func _add_picture() -> void:
	var entry: Dictionary = target.picture_entry(target.current())
	var model_id: String = str(entry.get("model", ""))
	if not model_id.is_empty() and UiThumbs.available():
		var stage: PanelContainer = UiKit.card(Color(UiThumbView.STAGES.get(str(entry.get("group", "")), Color("cfeaff"))), 4.0, Color(0, 0, 0, 0), 12.0, false)
		_preview = ModelPreview.new()
		_preview.custom_minimum_size = Vector2(0.0, UiScale.dp(96.0))
		_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(_preview)
		add_child(stage)
		_picture_node = stage
		_preview.set_model(model_id, entry.get("params", {}), target.current())
		return
	_picture = UiThumbView.new(entry, 110.0)
	add_child(_picture)
	_picture_node = _picture


## Shows these colors on the picture.
func _show_on_picture(now: PackedInt32Array) -> void:
	if _preview != null:
		_preview.set_paint(now)
		_sync_board(now)
	elif _picture != null:
		_picture.entry = target.picture_entry(now)
		_picture.queue_redraw()


## Puts the sign's board, in its first color and with its words, on the picture.
## It is built again only when the color or the words changed.
func _sync_board(now: PackedInt32Array) -> void:
	if _preview == null or target.kind != "scenery" or target.def_id() != "text_sign":
		return
	var words: Variant = target.park.world.scenery_item(target.id).get("text", "")
	var text: String = words if words is String else ""
	var first: int = now[0] if not now.is_empty() else PaintPalette.NONE
	var key: String = "%d|%s" % [first, text]
	if key == _board_key and _board != null and is_instance_valid(_board) and _board.get_parent() != null:
		return
	_board_key = key
	if _board != null and is_instance_valid(_board):
		_board.queue_free()
	var color: Color = PaintPalette.color_of(first).srgb_to_linear() if first >= 0 else ModelStyle.hex_lin("#2B5BE3")
	_board = WordBoard.make(text, 3.2, 1.1, color)
	_board.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, 0.0))
	_preview.add_prop(_board)


## Fills the rows from the park.
func show_summary() -> void:
	if target == null or not target.exists():
		return
	var now: PackedInt32Array = target.current()
	_sync_board(now)
	if now == _shown:
		return
	_shown = now.duplicate()
	for i: int in _dots.size():
		_dots[i].color = PaintPalette.color_of(now[i])
		_values[i].text = PaintPalette.name_of(now[i]) if now[i] != PaintPalette.NONE else "Own color"
	_show_on_picture(now)


## Poll twice a second so an undo from outside shows here too.
func _process(delta: float) -> void:
	if session != null or not is_visible_in_tree():
		return
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		show_summary()


## True while the picker is open.
func picking() -> bool:
	return session != null and not session.finished


func open_picker() -> void:
	if target == null or picking() or not target.exists():
		return
	session = UiPaintSession.new(target, tools)
	var host: UiInfoPanel = _panel()
	picker = UiPaintPicker.new(target.slots(), session.current, target.all_words() if _all_offered() else "", target.theme_id(), host != null)
	picker.changed.connect(_on_changed)
	picker.finished.connect(_on_finished)
	picker.all_requested.connect(_on_all)
	_summary.visible = false
	if _picture_node != null:
		_picture_node.visible = false
	add_child(picker)
	if host != null:
		# Cancel and Done stay at the bottom of the panel, and the colors get the room.
		host.pin_footer(picker.footer)
		_pinned_in = host


func _all_offered() -> bool:
	var count: int = target.others().size()
	return count > 0 and count < UiPaintTarget.ALL_LIMIT


func _on_changed(paint: PackedInt32Array) -> void:
	if session == null:
		return
	if not session.preview(paint):
		message.emit(session.problem, false)
		picker.show_paint(session.current)
	_show_on_picture(session.current)


func _on_finished(keep: bool) -> void:
	if session == null:
		return
	if keep:
		if session.commit():
			if session.original != session.current:
				message.emit("New colors for %s." % target.display_name(), true)
		else:
			message.emit(session.problem, false)
	else:
		session.cancel()
	_close_picker()


func _on_all() -> void:
	if session == null:
		return
	var count: int = session.commit_all()
	if count > 0:
		message.emit("New colors for %d %s." % [count, UiPaintTarget.plural(target.kind_name().to_lower())], true)
	else:
		message.emit(session.problem if not session.problem.is_empty() else "Nothing was painted.", false)
	_close_picker()


## The info panel this page is in, or null (the builder tray has none).
func _panel() -> UiInfoPanel:
	var node: Node = get_parent()
	while node != null:
		if node is UiInfoPanel:
			return node as UiInfoPanel
		node = node.get_parent()
	return null


func _unpin() -> void:
	if _pinned_in != null and is_instance_valid(_pinned_in):
		_pinned_in.unpin_footer()
	_pinned_in = null


func _close_picker() -> void:
	_unpin()
	if _picture_node != null:
		_picture_node.visible = true
	if picker != null and is_instance_valid(picker):
		if picker.footer_apart and is_instance_valid(picker.footer):
			picker.footer.queue_free()
		picker.queue_free()
	picker = null
	session = null
	_shown = PackedInt32Array()
	if _summary != null:
		_summary.visible = not _direct
	show_summary()
	closed.emit()


## A panel that closes with the picker open keeps the colors on screen.
func _exit_tree() -> void:
	if session != null and not session.finished and target != null and target.park != null:
		session.commit()
		session = null
