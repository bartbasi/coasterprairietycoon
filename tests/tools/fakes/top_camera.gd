# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/tools/fakes/fake_camera.gd"
## The fake camera looking straight down, so rays and screen points agree
## with the fake view's 40 pixels per tile at every height.


func ray(screen: Vector2) -> Array[Vector3]:
	return [Vector3(screen.x / 40.0 * World.TILE, 200.0, screen.y / 40.0 * World.TILE), Vector3(0, -1, 0)]


func to_screen(p: Vector3) -> Vector2:
	return Vector2(p.x / World.TILE * 40.0, p.z / World.TILE * 40.0)
