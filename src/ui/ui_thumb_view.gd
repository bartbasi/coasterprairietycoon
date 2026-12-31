# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiThumbView
extends Control
## The picture on a build card: a soft colored stage with the model drawn on
## it. Until the picture is ready, and for things without a model, it shows the
## friendly icon. A coaster gets a painted track. It ignores the mouse.

const STAGES: Dictionary[String, Color] = {
	"Coasters": Color("cfeaff"), "Thrill": Color("e4dcff"), "Gentle": Color("d3f6e8"),
	"Transport": Color("d9e7ff"), "Water": Color("c9f1f5"), "Food and drink": Color("ffe6c6"),
	"Shops": Color("ffd9ea"), "Facilities": Color("dbeaff"), "Scenery": Color("d9f3c8"),
	"Path items": Color("fff0c2"),
}

## The stage for a lit picture (neon, lamps): a dark night blue.
const NIGHT_STAGE: Color = Color("141a38")

var entry: Dictionary = {}
## A lazy view asks for its picture only when it scrolls into view, so a long
## list of cards never queues a hundred renders at once.
var lazy: bool = false
var _requested: bool = false
var _scroll: ScrollContainer = null
var _texture: Texture2D = null
var _t: float = 0.0


func _init(item: Dictionary = {}, height_dp: float = 110.0) -> void:
	entry = item
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = Vector2(0.0, UiScale.dp(height_dp))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	if lazy:
		set_process(true)
		return
	_request()


## Waits for the view to come near the visible part of the list it sits in.
func _process(_delta: float) -> void:
	if _requested or not is_visible_in_tree():
		return
	if _scroll == null:
		var up: Node = get_parent()
		while up != null and _scroll == null:
			_scroll = up as ScrollContainer
			up = up.get_parent()
		if _scroll == null:
			_request()
			return
	var near: Rect2 = _scroll.get_global_rect().grow(maxf(size.x, size.y))
	if get_global_rect().intersects(near):
		_request()


## True once the picture was asked for (always for a view that is not lazy).
func requested() -> bool:
	return _requested


func _request() -> void:
	_requested = true
	set_process(false)
	var model_id: String = str(entry.get("model", ""))
	if model_id.is_empty() or not UiThumbs.available():
		return
	var params: Dictionary = entry.get("params", {})
	_texture = UiThumbs.texture(self, model_id, params, entry.get("size", Vector3(3, 3, 3)), _night_ok())
	if _texture == null and not UiThumbs.is_failed(model_id, params):
		UiThumbs.service(self).rendered.connect(_on_rendered)


## Scenery and path items may show lit (neon signs, lamps, lanterns).
func _night_ok() -> bool:
	var group: String = str(entry.get("group", ""))
	return group == "Scenery" or group == "Path items"


## True when the picture shown is a lit one: it sits on a dark stage.
func is_lit() -> bool:
	return _texture != null and UiThumbs.lit.has(UiThumbs.key_of(str(entry.get("model", "")), entry.get("params", {})))


func _on_rendered(key: String) -> void:
	var model_id: String = str(entry.get("model", ""))
	var params: Dictionary = entry.get("params", {})
	if key != UiThumbs.key_of(model_id, params):
		return
	if UiThumbs.cache.has(key):
		_texture = UiThumbs.cache[key]
	queue_redraw()


func _exit_tree() -> void:
	if UiThumbs._instance != null and is_instance_valid(UiThumbs._instance) and UiThumbs._instance.rendered.is_connected(_on_rendered):
		UiThumbs._instance.rendered.disconnect(_on_rendered)


func _draw() -> void:
	var stage: Color = STAGES.get(str(entry.get("group", "")), Color("cfeaff"))
	var box: StyleBoxFlat = StyleBoxFlat.new()
	var dark: bool = is_lit()
	if dark:
		stage = NIGHT_STAGE
	box.bg_color = stage
	box.set_corner_radius_all(roundi(UiScale.dp(12.0)))
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	# A soft spot of light behind the thing.
	var mid: Vector2 = size * Vector2(0.5, 0.46)
	var reach: float = minf(size.x, size.y) * 0.5
	for i: int in 4:
		draw_circle(mid, reach * (1.0 - 0.2 * i), Color(0.45, 0.55, 1.0, 0.1) if dark else Color(1, 1, 1, 0.22))
	if _texture != null:
		var pad: float = UiScale.dp(4.0)
		var area: Rect2 = Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
		var tex_size: Vector2 = _texture.get_size()
		var fit: float = minf(area.size.x / tex_size.x, area.size.y / tex_size.y)
		var draw_size: Vector2 = tex_size * fit
		draw_texture_rect(_texture, Rect2(area.position + (area.size - draw_size) * 0.5, draw_size), false)
		return
	if bool(entry.get("tracked", false)):
		UiCoasterArt.paint(self, Rect2(Vector2.ZERO, size), str(entry.get("id", "")), maxf(2.0, size.y * 0.035))
		return
	var side: float = minf(size.x, size.y) * 0.62
	var rect: Rect2 = Rect2(mid - Vector2(side, side) * 0.5, Vector2(side, side))
	var pair: Array[Color] = UiIcons.native(StringName(str(entry.get("icon", "star"))))
	UiIcons.draw(self, StringName(str(entry.get("icon", "star"))), rect, pair[0], 0.0, pair[1])
