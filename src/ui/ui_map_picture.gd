# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiMapPicture
extends Control
## The picture of a scenario's land on a card (UiMapArt). Until it is painted it
## shows a plain sky stage. Pictures are painted one at a time, a few
## milliseconds a frame, so the screen never waits. A locked park's picture is
## faded with a lock over it. It ignores the mouse.

## Milliseconds of painting a frame may spend.
const BUDGET_USEC: int = 4000

## The picture is on the card.
signal painted

## The pictures still waiting, first in line first.
static var _line: Array[UiMapPicture] = []
static var _job: UiMapArt = null

var def: ScenarioDef
var locked: bool = false:
	set(value):
		locked = value
		queue_redraw()
var _texture: Texture2D = null


func _init(scenario: ScenarioDef = null, height_dp: float = 90.0, width_dp: float = 0.0) -> void:
	def = scenario
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	if width_dp <= 0.0:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_process(false)


func _ready() -> void:
	if def == null:
		return
	if UiMapArt.cache.has(def.id):
		_texture = UiMapArt.cache[def.id]
		painted.emit()
		return
	_line.append(self)
	set_process(true)


func _exit_tree() -> void:
	_line.erase(self)
	# The last picture leaves: the job in the middle of its work has a worker
	# task that reads scenery. The engine crashed on exit (code 139) when the
	# app closed a few frames after the mode screen opened, with that task
	# still running. So wait for it here, then let the job go.
	if _line.is_empty():
		forget_all()


## Lets go of the pictures still waiting and the half painted job, and waits
## for the worker tasks they started.
static func forget_all() -> void:
	_line.clear()
	if _job != null:
		_job.wait_for_tasks()
		_job = null
	UiMapArt.finish_all()


## True once the picture is on the card.
func is_ready() -> bool:
	return _texture != null


func _process(_delta: float) -> void:
	if def == null:
		set_process(false)
		return
	if UiMapArt.cache.has(def.id):
		_texture = UiMapArt.cache[def.id]
		_line.erase(self)
		set_process(false)
		queue_redraw()
		painted.emit()
		return
	if _line.is_empty() or _line[0] != self:
		return
	if _job == null or _job.def != def:
		_job = UiMapArt.new(def)
		_job.dots = true
	if _job.advance(BUDGET_USEC):
		_texture = _job.make_texture()
		_job = null
		_line.erase(self)
		set_process(false)
		queue_redraw()
		painted.emit()


func _draw() -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiMapArt.SKY_STAGE
	box.set_corner_radius_all(roundi(UiScale.dp(12.0)))
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	for i: int in 3:
		draw_circle(size * Vector2(0.5, 0.5), minf(size.x, size.y) * (0.5 - 0.12 * i), Color(1, 1, 1, 0.22))
	if _texture != null:
		var pad: float = UiScale.dp(4.0)
		var area: Rect2 = Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
		var tex_size: Vector2 = _texture.get_size()
		var fit: float = minf(area.size.x / tex_size.x, area.size.y / tex_size.y)
		var draw_size: Vector2 = tex_size * fit
		var tint: Color = Color(1, 1, 1, 0.4) if locked else Color.WHITE
		draw_texture_rect(_texture, Rect2(area.position + (area.size - draw_size) * 0.5, draw_size), false, tint)
	if locked:
		var side: float = minf(minf(size.x, size.y) * 0.5, UiScale.dp(36.0))
		var rect: Rect2 = Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))
		draw_circle(rect.get_center(), side * 0.72, Color(1, 1, 1, 0.9))
		var pair: Array[Color] = UiIcons.native(&"lock")
		UiIcons.draw(self, &"lock", rect, pair[0], 0.0, pair[1])
