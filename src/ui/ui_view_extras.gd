# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiViewExtras
extends Control
## The extra views of the Views popover (UX 7.6): Ride heights, one overlay at
## a time, and the legend chip at the bottom of the free view that says what
## the overlay's second signal is. It also hands the settings that belong to
## the park view (overlay palette, edge scrolling) to the view and the tools.
## The drawing is ParkView's: set_overlay, set_heights_view and
## set_high_contrast. A view that lacks one of them is left alone.

## The overlays, in the popover's order. "second" is the second signal in
## words (UX 15.1). "none" has no legend.
const OVERLAYS: Array[Dictionary] = [
	{"kind": &"", "label": "No overlay", "second": ""},
	{"kind": &"happiness", "label": "Guest happiness", "second": "Faces show mood"},
	{"kind": &"litter", "label": "Litter and vomit", "second": "Badges count litter, a drop marks a sick guest"},
	{"kind": &"queues", "label": "Queue waits", "second": "N min at the line, a dash if closed"},
	{"kind": &"zones", "label": "Patrol zones", "second": "Stripes and initials show who"},
	{"kind": &"scenery", "label": "Scenery value", "second": "Numbers near, dots far"},
	{"kind": &"land", "label": "Land ownership", "second": "Coin: for sale. Crossed: not available"},
	{"kind": &"lit", "label": "Lit paths", "second": "Lamps: lit. Stripes: dark"},
]

signal changed

var view: ParkView
var tools: ToolHost
var overlay: StringName = &""
var heights_on: bool = false
var legend: UiButton = null
## The HUD, so the legend can sit clear of its buttons (the speed bar sits low
## on a tall screen).
var hud: UiHud = null
## The designer's first-steps card, or null in any other mode.
var hint: UiDesignerHint = null


func _init(view_in: ParkView = null, tools_in: ToolHost = null) -> void:
	view = view_in
	tools = tools_in
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# The track designer's empty field tells the player where to begin.
	if tools != null and tools.park != null and tools.park.scenario.def != null and tools.park.scenario.def.designer:
		hint = UiDesignerHint.new(tools)
		add_child(hint)


## The entry of an overlay kind, an empty Dictionary for an unknown one.
static func entry(kind: StringName) -> Dictionary:
	for item: Dictionary in OVERLAYS:
		if item["kind"] == kind:
			return item
	return {}


## Rows for the Views popover: Ride heights, then the overlays, one active.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"label": "Ride heights", "icon": "up", "active": heights_on,
		"call": func() -> void: set_heights(not heights_on)})
	for item: Dictionary in OVERLAYS:
		var kind: StringName = item["kind"]
		out.append({"label": str(item["label"]), "icon": "", "active": kind == overlay,
			"call": func() -> void: set_overlay(kind)})
	return out


func set_overlay(kind: StringName) -> void:
	if entry(kind).is_empty():
		kind = &""
	overlay = kind
	refresh()
	changed.emit()


func set_heights(on: bool) -> void:
	heights_on = on
	refresh()
	changed.emit()


## Hands everything to the view and the tools, and redraws the legend. Safe to
## call at any time, and after the settings changed.
func refresh() -> void:
	if view != null and is_instance_valid(view):
		if view.has_method(&"set_high_contrast"):
			view.call(&"set_high_contrast", UiSettings.high_contrast)
		if view.has_method(&"set_overlay"):
			view.call(&"set_overlay", overlay)
		if view.has_method(&"set_heights_view"):
			view.call(&"set_heights_view", heights_on)
	if tools != null and is_instance_valid(tools):
		tools.edge_scroll = UiSettings.edge_scroll_active()
	_build_legend()


func _build_legend() -> void:
	if legend != null and is_instance_valid(legend):
		legend.queue_free()
	legend = null
	var item: Dictionary = entry(overlay)
	if item.is_empty() or overlay == &"":
		return
	legend = UiKit.button(str(item["label"]), UiButton.Look.CHIP, &"close", 280.0, 56.0)
	legend.stacked = true
	legend.sub_label = str(item["second"])
	legend.tooltip_text = "Tap to turn the overlay off"
	legend.pressed.connect(func() -> void: set_overlay(&""))
	add_child(legend)
	_place_legend.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place_legend()


## Bottom middle of the free view, above the bottom bar.
func _place_legend() -> void:
	if legend == null or not is_instance_valid(legend):
		return
	var words: float = 0.0
	for text: String in [legend.label, legend.sub_label]:
		words = maxf(words, UiFont.bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(14.0)).x)
	var wide: float = clampf(words + UiScale.dp(88.0), UiScale.dp(200.0), maxf(UiScale.dp(200.0), size.x - UiScale.dp(24.0)))
	var high: float = maxf(legend.get_combined_minimum_size().y, UiScale.dp(56.0))
	legend.size = Vector2(wide, high)
	legend.position = Vector2((size.x - wide) * 0.5, size.y - high - UiScale.dp(74.0))
	# Clear of the HUD: move up above any button or the speed bar it would cover.
	var rects: Array[Rect2] = _hud_rects()
	for pass_index: int in 4:
		var moved: bool = false
		for r: Rect2 in rects:
			if Rect2(legend.global_position, legend.size).intersects(r):
				legend.global_position.y = r.position.y - high - UiScale.dp(6.0)
				moved = true
		if not moved:
			break


## Where the visible HUD buttons are, with the speed buttons as one block.
func _hud_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if hud == null or not is_instance_valid(hud) or not hud.is_visible_in_tree():
		return out
	for key: Variant in hud.buttons.keys():
		var button: UiButton = hud.buttons[key] as UiButton
		if button != null and button.is_visible_in_tree():
			out.append(button.get_global_rect().grow(UiScale.dp(2.0)))
	var speeds: Rect2 = Rect2()
	var first: bool = true
	for key: Variant in hud.speed_buttons.keys():
		var speed: UiButton = hud.speed_buttons[key] as UiButton
		if speed == null or not speed.is_visible_in_tree():
			continue
		speeds = speed.get_global_rect() if first else speeds.merge(speed.get_global_rect())
		first = false
	if not first:
		out.append(speeds.grow(UiScale.dp(8.0)))
	return out
