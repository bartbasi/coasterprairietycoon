# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRescale
extends RefCounted
## A card or sheet that stays up while the window changes shape (the Fold opens
## or folds) holds every length in pixels of the old scale: its buttons come out
## 41 dp instead of 56, its gaps too wide. `again` multiplies each length in it
## (minimum sizes, separations, margins, corner radii, shadows, text sizes) by
## the change of scale since it was built or last made again, so it stands as
## though it had been built at the new scale. The layer remembers the scale it
## has in two metadata entries.

const BUILT_K: StringName = &"built_k"
const BUILT_TEXT: StringName = &"built_text"
const CONSTANTS: PackedStringArray = ["separation", "h_separation", "v_separation", "margin_left", "margin_top", "margin_right", "margin_bottom", "scrollbar_h_separation", "scrollbar_v_separation", "line_spacing"]
const BOXES: PackedStringArray = ["panel", "normal", "hover", "pressed", "focus", "disabled", "fill", "background", "scroll", "grabber"]


## Remembers the scale a layer is built at. Does nothing when it already knows.
static func stamp(layer: Object) -> void:
	if layer == null or layer.has_meta(BUILT_K):
		return
	layer.set_meta(BUILT_K, UiScale.k)
	layer.set_meta(BUILT_TEXT, UiScale.text_scale)


## Scales everything in the layer from the scale it was built at to the scale of
## now. True when it changed anything.
static func again(layer: Control) -> bool:
	stamp(layer)
	var from_k: float = float(layer.get_meta(BUILT_K))
	var from_text: float = float(layer.get_meta(BUILT_TEXT))
	if is_equal_approx(from_k, UiScale.k) and is_equal_approx(from_text, UiScale.text_scale):
		return false
	layer.set_meta(BUILT_K, UiScale.k)
	layer.set_meta(BUILT_TEXT, UiScale.text_scale)
	var lengths: float = UiScale.k / maxf(from_k, 0.0001)
	var fonts: float = (UiScale.k * UiScale.text_scale) / maxf(from_k * from_text, 0.0001)
	var seen: Dictionary[int, bool] = {}
	_walk(layer, lengths, fonts, seen)
	return true


## Like `again`, for one control of the layer only (its outer panel), when the
## layer builds the rest again itself (UiConfirm, UiTestCard). The layer's stamp
## moves to the new scale, so call it once, before the rebuild.
static func again_one(layer: Control, only: Control) -> bool:
	stamp(layer)
	var from_k: float = float(layer.get_meta(BUILT_K))
	var from_text: float = float(layer.get_meta(BUILT_TEXT))
	if is_equal_approx(from_k, UiScale.k) and is_equal_approx(from_text, UiScale.text_scale):
		return false
	layer.set_meta(BUILT_K, UiScale.k)
	layer.set_meta(BUILT_TEXT, UiScale.text_scale)
	var lengths: float = UiScale.k / maxf(from_k, 0.0001)
	var fonts: float = (UiScale.k * UiScale.text_scale) / maxf(from_k * from_text, 0.0001)
	var seen: Dictionary[int, bool] = {}
	_scale_one(only, lengths, fonts, seen)
	return true


static func _walk(node: Node, lengths: float, fonts: float, seen: Dictionary[int, bool]) -> void:
	var control: Control = node as Control
	if control != null:
		_scale_one(control, lengths, fonts, seen)
	for child: Node in node.get_children():
		_walk(child, lengths, fonts, seen)


## One control's own lengths, not its children's.
static func _scale_one(control: Control, lengths: float, fonts: float, seen: Dictionary[int, bool]) -> void:
	var need: Vector2 = control.custom_minimum_size
	if need != Vector2.ZERO:
		control.custom_minimum_size = need * lengths
	for name_text: String in CONSTANTS:
		if control.has_theme_constant_override(name_text):
			control.add_theme_constant_override(name_text, roundi(float(control.get_theme_constant(name_text)) * lengths))
	if control.has_theme_font_size_override(&"font_size"):
		control.add_theme_font_size_override(&"font_size", maxi(8, roundi(float(control.get_theme_font_size(&"font_size")) * fonts)))
	for box_name: String in BOXES:
		if not control.has_theme_stylebox_override(box_name):
			continue
		var flat: StyleBoxFlat = control.get_theme_stylebox(box_name) as StyleBoxFlat
		if flat != null and not seen.has(flat.get_instance_id()):
			seen[flat.get_instance_id()] = true
			_scale_box(flat, lengths)


static func _scale_box(box: StyleBoxFlat, lengths: float) -> void:
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		if box.get_content_margin(side as Side) >= 0.0:
			box.set_content_margin(side as Side, box.get_content_margin(side as Side) * lengths)
		box.set_border_width(side as Side, roundi(float(box.get_border_width(side as Side)) * lengths))
		box.set_expand_margin(side as Side, box.get_expand_margin(side as Side) * lengths)
	box.corner_radius_top_left = roundi(float(box.corner_radius_top_left) * lengths)
	box.corner_radius_top_right = roundi(float(box.corner_radius_top_right) * lengths)
	box.corner_radius_bottom_left = roundi(float(box.corner_radius_bottom_left) * lengths)
	box.corner_radius_bottom_right = roundi(float(box.corner_radius_bottom_right) * lengths)
	box.shadow_size = roundi(float(box.shadow_size) * lengths)
	box.shadow_offset = box.shadow_offset * lengths
