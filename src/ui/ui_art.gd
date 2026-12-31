# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiArt
extends RefCounted
## Small painted pieces drawn in code: sky gradients, clouds, trees, a coaster.
## The front door and the build menu pictures use them. Everything takes a
## CanvasItem and draws on it, so a screen owns no textures.

const SKY_TOP: Color = Color("4db7f5")
const SKY_LOW: Color = Color("d9f3ff")
const LEAF_A: Color = Color("3fa34d")
const LEAF_B: Color = Color("63bf4b")
const LEAF_C: Color = Color("2e8b57")
const TRACK_RED: Color = Color("f0353f")
const GOLD: Color = Color("ffd02e")


## A vertical gradient over a rectangle.
static func gradient(item: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	item.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


## A flat bottomed cloud made of discs. s is the width.
static func cloud(item: CanvasItem, at: Vector2, s: float, color: Color = Color.WHITE) -> void:
	var shade: Color = Color(0.82, 0.92, 1.0, color.a)
	item.draw_circle(at + Vector2(-0.26, 0.0) * s, s * 0.17, color)
	item.draw_circle(at + Vector2(0.24, 0.0) * s, s * 0.16, color)
	item.draw_circle(at + Vector2(-0.06, -0.1) * s, s * 0.24, color)
	item.draw_circle(at + Vector2(0.14, -0.04) * s, s * 0.19, color)
	item.draw_rect(Rect2(at + Vector2(-0.43, -0.01) * s, Vector2(0.84, 0.17) * s), color)
	item.draw_rect(Rect2(at + Vector2(-0.4, 0.12) * s, Vector2(0.78, 0.05) * s), shade)


## A round tree: trunk and three leaf blobs. h is the full height.
static func tree(item: CanvasItem, base: Vector2, h: float, leaf: Color = LEAF_A) -> void:
	item.draw_rect(Rect2(base + Vector2(-h * 0.04, -h * 0.34), Vector2(h * 0.08, h * 0.34)), Color("b8692e"))
	item.draw_circle(base + Vector2(0.0, -h * 0.62), h * 0.3, leaf.darkened(0.12))
	item.draw_circle(base + Vector2(-h * 0.14, -h * 0.55), h * 0.22, leaf)
	item.draw_circle(base + Vector2(h * 0.14, -h * 0.58), h * 0.22, leaf)
	item.draw_circle(base + Vector2(-h * 0.04, -h * 0.72), h * 0.16, leaf.lightened(0.18))


## A point on a hilly coaster track across a rectangle, u from 0 to 1.
static func track_point(rect: Rect2, u: float) -> Vector2:
	var x: float = rect.position.x + rect.size.x * (0.04 + 0.92 * u)
	var base: float = rect.position.y + rect.size.y * 0.78
	var hill: float = 0.5 + 0.5 * sin(u * PI * 3.0 - 1.2)
	var rise: float = sin(u * PI)
	return Vector2(x, base - rect.size.y * (0.14 + 0.5 * hill * (0.35 + 0.65 * rise)))


## A coaster: supports, the red track and a little train at t (0 to 1). t below
## zero leaves the train out. base is the transform the caller has set, so the
## train can turn and then go back to it.
static func coaster(item: CanvasItem, rect: Rect2, t: float, line: float, track: Color = TRACK_RED, base: Transform2D = Transform2D.IDENTITY) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 49:
		pts.append(track_point(rect, i / 48.0))
	var ground: float = rect.position.y + rect.size.y * 0.9
	for i: int in range(1, pts.size() - 1, 3):
		item.draw_line(pts[i], Vector2(pts[i].x, ground), Color("ffffff"), line * 0.55, true)
	for i: int in range(4, pts.size() - 4, 6):
		item.draw_line(pts[i] + Vector2(0.0, line), Vector2(pts[i + 3].x, minf(ground, pts[i + 3].y + (ground - pts[i + 3].y) * 0.5)), Color(1, 1, 1, 0.8), line * 0.3, true)
	item.draw_polyline(pts, track.darkened(0.25), line * 1.5, true)
	item.draw_polyline(pts, track, line, true)
	if t < 0.0:
		return
	for k: int in 3:
		var u: float = clampf(t - 0.028 * k, 0.0, 1.0)
		var at: Vector2 = track_point(rect, u)
		var ahead: Vector2 = track_point(rect, minf(1.0, u + 0.01))
		item.draw_set_transform_matrix(base * Transform2D((ahead - at).angle(), at))
		var car: Rect2 = Rect2(-line * 1.5, -line * 2.2, line * 3.0, line * 1.7)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = GOLD if k % 2 == 0 else Color("38b6ff")
		box.set_corner_radius_all(maxi(1, roundi(line * 0.7)))
		box.anti_aliasing = true
		item.draw_style_box(box, car)
		item.draw_circle(Vector2(0.0, -line * 2.5), line * 0.55, Color("ff8fc4"))
		item.draw_set_transform_matrix(base)
