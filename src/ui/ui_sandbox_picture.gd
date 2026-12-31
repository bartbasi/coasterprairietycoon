# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSandboxPicture
extends Control
## The small picture of a sandbox map seen from above, on the sandbox setup
## page. It follows the choices: size, land and seed. It draws with UiMapArt a
## few milliseconds a frame (no thread, nothing to wait for), after a short
## pause so a finger running along the chips does not start a picture for each
## chip. The old picture stays up until the new one is ready. Nothing is cached:
## the map of every choice is its own. It ignores the mouse.

## Milliseconds of painting a frame may spend.
const BUDGET_USEC: int = 3000
## Seconds the choices must stay still before a picture starts.
const SETTLE_S: float = 0.15

var def: ScenarioDef = null
## The map choices the shown (or building) picture is for: "size|terrain|seed".
var key: String = ""
var _texture: Texture2D = null
var _shown_key: String = ""
var _job: UiMapArt = null
var _wanted: String = ""
var _wanted_def: ScenarioDef = null
var _wait: float = 0.0
## The longest single step of the last picture, in microseconds, for tests.
var slowest_step_usec: int = 0


func _init(height_dp: float = 120.0, width_dp: float = 0.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	if width_dp <= 0.0:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_process(false)


## The part of the choices the map depends on.
static func key_of(choices: Dictionary) -> String:
	return "%s|%s|%s" % [str(choices.get("size", "")), str(choices.get("terrain", "")), str(choices.get("seed", ""))]


## Asks for the picture of these choices. `at_once` skips the pause (the first
## picture of a page, and tests).
func show_choices(choices: Dictionary, at_once: bool = false) -> void:
	var clean: Dictionary = ScenarioDef.sandbox_choices(choices)
	var wanted: String = key_of(clean)
	if wanted == _wanted:
		return
	_wanted = wanted
	_wanted_def = ScenarioDef.make_sandbox(clean)
	_wait = 0.0 if at_once else SETTLE_S
	set_process(true)
	queue_redraw()


## True when the picture on show is the one the last choices asked for.
func is_ready() -> bool:
	return _texture != null and _shown_key == _wanted


## True while a picture is waiting or being painted.
func is_busy() -> bool:
	return _wanted != _shown_key


func _process(delta: float) -> void:
	if _wanted == _shown_key:
		set_process(false)
		return
	if _job != null and _job.def != _wanted_def:
		# The choices moved on while it was painting: start over from the new ones.
		_drop_job()
	if _job == null:
		_wait -= delta
		if _wait > 0.0:
			return
		UiMapArt._reap()
		_job = UiMapArt.new(_wanted_def)
		_job.threaded = true
		key = _wanted
	var before: int = Time.get_ticks_usec()
	var done: bool = _job.advance(BUDGET_USEC)
	slowest_step_usec = maxi(slowest_step_usec, Time.get_ticks_usec() - before)
	if not done:
		return
	if _job.image != null:
		_texture = ImageTexture.create_from_image(_job.image)
	_shown_key = key
	_job = null
	queue_redraw()


## The screen ends: a worker task that still runs on the picture is waited for,
## because the engine crashes on exit while a worker still runs script code.
func _exit_tree() -> void:
	if _job != null:
		_job.wait_for_tasks()
		_job = null
	UiMapArt.finish_all()


## Lets go of the picture being painted. A worker task that still runs on it is
## left to end by itself.
func _drop_job() -> void:
	if _job != null:
		_job.release()
	_job = null


## Paints at once, for tests and tools. Returns when the picture is shown.
func finish_now() -> void:
	if _wanted_def == null:
		return
	_job = UiMapArt.new(_wanted_def)
	key = _wanted
	_job.finish()
	_texture = ImageTexture.create_from_image(_job.image)
	_shown_key = key
	_job = null
	queue_redraw()


func _draw() -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiMapArt.SKY_STAGE
	box.set_corner_radius_all(roundi(UiScale.dp(12.0)))
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	for i: int in 3:
		draw_circle(size * Vector2(0.5, 0.5), minf(size.x, size.y) * (0.5 - 0.12 * i), Color(1, 1, 1, 0.22))
	if _texture == null:
		return
	var pad: float = UiScale.dp(4.0)
	var area: Rect2 = Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
	var tex_size: Vector2 = _texture.get_size()
	var fit: float = minf(area.size.x / tex_size.x, area.size.y / tex_size.y)
	var draw_size: Vector2 = tex_size * fit
	var tint: Color = Color.WHITE if is_ready() else Color(1, 1, 1, 0.55)
	draw_texture_rect(_texture, Rect2(area.position + (area.size - draw_size) * 0.5, draw_size), false, tint)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
	elif what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PREDELETE:
		_drop_job()
