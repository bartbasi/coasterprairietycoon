# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignPicture
extends Control
## A small top-down picture of a track design: the layout drawn as a line from
## the track pieces, the station in a heavier line, taller parts in a thicker
## one. It is made once, when the picture is first on screen, and kept.
## While on screen it asks for the 3D picture of the whole coaster
## (UiThumbs.design_texture()) and draws that in place of the line when it comes.

const MARGIN_DP: float = 6.0
const MAX_STEPS: int = 24

## Lines: each {"points": PackedVector2Array in meters, "heights": PackedFloat32Array, "station": bool}.
var lines: Array[Dictionary] = []
var design: TrackDesign
var built: bool = false
var _tallest: float = 1.0
## The 3D picture once it is ready, and its key, worked out once.
var picture: Texture2D = null
var _key: String = ""
## Pictures made in the current frame, so a long list does not stall one frame.
static var _frame: int = -1
static var _made: int = 0
const PER_FRAME: int = 2


func _init(design_in: TrackDesign = null, width_dp: float = 96.0, height_dp: float = 72.0) -> void:
	design = design_in
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(UiScale.dp(width_dp), UiScale.dp(height_dp))
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if design != null and design.problem.is_empty():
		set_process(true)
	else:
		set_process(false)


func _process(_delta: float) -> void:
	if (built and picture != null) or not is_visible_in_tree():
		return
	if not get_viewport_rect().intersects(get_global_rect()):
		return
	if picture == null:
		if _key.is_empty():
			_key = UiThumbs.design_key(design)
		picture = UiThumbs.design_texture(self, design, _key)
		if picture != null:
			queue_redraw()
	if built:
		return
	var now: int = Engine.get_process_frames()
	if now != _frame:
		_frame = now
		_made = 0
	if _made >= PER_FRAME:
		return
	_made += 1
	build()
	queue_redraw()


## Makes the lines. The track is laid out at the origin facing north.
func build() -> void:
	built = true
	lines.clear()
	if design == null or design.ride_def == null:
		return
	var segments: Array[TrackSegment] = DesignTool.plan(design, Vector2i.ZERO, 0, 0)
	for seg: TrackSegment in segments:
		var steps: int = clampi(ceili(seg.length / 2.0), 2, MAX_STEPS)
		var points: PackedVector2Array = PackedVector2Array()
		var heights: PackedFloat32Array = PackedFloat32Array()
		for i: int in steps + 1:
			var at: Vector3 = seg.position_at(seg.length * float(i) / float(steps))
			points.append(Vector2(at.x, at.z))
			heights.append(at.y)
			_tallest = maxf(_tallest, at.y)
		lines.append({"points": points, "heights": heights, "station": seg.flags & TrackSegment.FLAG_STATION != 0})


func _draw() -> void:
	var back: StyleBoxFlat = UiKit.panel_box(UiThumbs.DESIGN_CARD, 0.0, UiPal.EDGE, 10.0, false)
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	if picture != null:
		# Inside the rounded corners: the picture is opaque, in the card's color.
		var room: Vector2 = size - Vector2.ONE * UiScale.dp(MARGIN_DP) * 2.0
		var fit: float = minf(room.x / picture.get_width(), room.y / picture.get_height())
		var shown: Vector2 = picture.get_size() * fit
		draw_texture_rect(picture, Rect2((size - shown) * 0.5, shown), false)
		return
	if not built or lines.is_empty():
		return
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for line: Dictionary in lines:
		for p: Vector2 in (line["points"] as PackedVector2Array):
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var span: Vector2 = Vector2(maxf(hi.x - lo.x, 1.0), maxf(hi.y - lo.y, 1.0))
	var room: Vector2 = size - Vector2.ONE * UiScale.dp(MARGIN_DP) * 2.0
	var scale: float = minf(room.x / span.x, room.y / span.y)
	var origin: Vector2 = (size - span * scale) * 0.5 - lo * scale
	var thin: float = maxf(1.5, UiScale.dp(2.0))
	for line2: Dictionary in lines:
		var pts: PackedVector2Array = line2["points"]
		var heights2: PackedFloat32Array = line2["heights"]
		var screen: PackedVector2Array = PackedVector2Array()
		for p2: Vector2 in pts:
			screen.append(origin + p2 * scale)
		var top: float = 0.0
		for h: float in heights2:
			top = maxf(top, h)
		var width: float = thin + (thin * 1.2) * clampf(top / maxf(_tallest, 1.0), 0.0, 1.0)
		if bool(line2["station"]):
			draw_polyline(screen, UiPal.ORANGE, thin * 3.0, true)
		else:
			draw_polyline(screen, UiPal.INK, width, true)
	# The station's start, so the direction of the lap reads.
	var first: PackedVector2Array = lines[0]["points"]
	draw_circle(origin + first[0] * scale, thin * 1.6, UiPal.RED)
