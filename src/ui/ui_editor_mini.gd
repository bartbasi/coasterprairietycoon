# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorMini
extends Control
## A small picture of the scenario being made, so the land that is owned, for
## sale or not available can be seen at a glance (the 3D view shows the land
## as one piece while editing). It is painted by UiMapArt from the session's
## own map, at most twice a second, and only when something changed.

const REFRESH_MS: int = 450

var park: Park
var _texture: Texture2D = null
var _version: int = -1
var _last_ms: int = -100000
var _dirty: bool = true


func _init(session: Park = null, height_dp: float = 96.0, width_dp: float = 132.0) -> void:
	park = session
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	clip_contents = true
	set_process(true)


## Something about the land may have changed.
func touch() -> void:
	_dirty = true


func _process(_delta: float) -> void:
	if not visible or not _dirty or park == null:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_ms < REFRESH_MS:
		return
	_last_ms = now
	_dirty = false
	_paint()


## The session as a scenario for the picture: the grids of the map and the
## gate. Nothing is saved or checked.
static func picture_def(session: Park) -> ScenarioDef:
	var w: World = session.world
	var map: Dictionary = ScenarioEditor.map_data(session)
	var def: ScenarioDef = ScenarioDef.new()
	def.id = "editor_mini"
	def.map_size = Vector2i(w.width, w.height)
	def.map = map
	return def


func _paint() -> void:
	var job: UiMapArt = UiMapArt.new(picture_def(park))
	job.finish()
	_texture = job.make_texture()
	queue_redraw()


func _draw() -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiMapArt.SKY_STAGE
	box.set_corner_radius_all(roundi(UiScale.dp(10.0)))
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if _texture == null:
		return
	var pad: float = UiScale.dp(3.0)
	var area: Rect2 = Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
	var tex_size: Vector2 = _texture.get_size()
	var fit: float = minf(area.size.x / tex_size.x, area.size.y / tex_size.y)
	var draw_size: Vector2 = tex_size * fit
	draw_texture_rect(_texture, Rect2(area.position + (area.size - draw_size) * 0.5, draw_size), false)
