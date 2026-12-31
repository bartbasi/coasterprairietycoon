# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends CameraRig
## Records what the tools asked of the camera.

var panned: Vector2 = Vector2.ZERO
var pan_calls: int = 0
var zoom: float = 1.0
var zoom_anchor: Vector2 = Vector2.ZERO
var focused: Array[Vector3] = []


func pan_pixels(by: Vector2) -> void:
	panned += by
	pan_calls += 1


func zoom_by(factor: float, anchor: Vector2) -> void:
	zoom *= factor
	zoom_anchor = anchor


func rotate_quarter(steps: int) -> void:
	quarter = posmod(quarter + steps, 4)


func focus_on(point: Vector3, _instant: bool = false) -> void:
	focused.append(point)
	focus = point


## 40 screen pixels per tile, the same mapping as the fake view.
func ground_point(screen: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(screen.x / 40.0 * World.TILE, height, screen.y / 40.0 * World.TILE)


## No real camera: the tools then skip screen projection.
func camera() -> Camera3D:
	return null
