# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ParkTool
extends RefCounted
## Base of every tool. A tool keeps only its own interaction state. It
## previews with Park.check() and draws through host.view, and it changes the
## park only through host.run(), which calls Park.execute() (ARCHITECTURE 12).

## The ghost, the cost, the reason or the selection changed.
signal changed

var host: ToolHost


func tool_name() -> String:
	return ""


## Called once when the tool becomes active.
func begin() -> void:
	pass


## Called when the tool closes. Clears its ghost.
func end() -> void:
	if host != null and host.view != null:
		host.view.clear_ghost()


## Paint tools take every one finger drag; two fingers move the camera (UX 2.3).
func paints() -> bool:
	return false


## Non painting tools may take a drag that starts on their ghost.
func wants_drag(_at: Vector2) -> bool:
	return false


## The first finger or the left button went down here. A tap, a long press
## or a drag follows. Most tools wait for those; a tool may show its ghost.
func press(_at: Vector2) -> void:
	pass


## The mouse moved with no button held (Windows). A tool may show where a
## click would build; most do nothing.
func hover(_at: Vector2) -> void:
	pass


func tap(_at: Vector2) -> void:
	pass


func long_press(_at: Vector2) -> void:
	pass


func drag_start(_at: Vector2) -> void:
	pass


func drag_move(_at: Vector2) -> void:
	pass


func drag_end(_at: Vector2) -> void:
	pass


func drag_cancel() -> void:
	pass


func rotate() -> void:
	pass


func confirm() -> void:
	pass


## Cancels what is in progress and returns true. Returns false when nothing
## was in progress, which closes the tool.
func cancel() -> bool:
	return false


## Re-checks the ghost against the park, after any change to the park.
func refresh() -> void:
	pass


## Called every frame while active.
func frame(_now_ms: int) -> void:
	pass


## Same shape as ToolHost.info().
func info() -> Dictionary:
	return {"ok": false, "cost": 0, "refund": 0, "text": "", "can_confirm": false, "can_rotate": false, "label": ""}


# Helpers for every tool.

func park() -> Park:
	return host.park if host != null else null


## What a tap finds, with the ground's layers (ToolHost.pick_at).
func pick(at: Vector2) -> Dictionary:
	if host == null or host.view == null:
		return {}
	return host.pick_at(at)


## The tile under a screen point, or (-1, -1) when the view does not know.
func tile_at(at: Vector2) -> Vector2i:
	var hit: Dictionary = pick(at)
	if hit.get("tile") is Vector2i:
		return hit["tile"]
	if hit.get("ground") is Vector3:
		var g: Vector3 = hit["ground"]
		return Vector2i(floori(g.x / World.TILE), floori(g.z / World.TILE))
	return Vector2i(-1, -1)


## The tile under a screen point on the level y meters up: for a deck or a
## station seen through the Underground view. Without a camera, tile_at().
func tile_at_height(at: Vector2, y: float) -> Vector2i:
	var cam: CameraRig = host.camera() if host != null else null
	if cam == null:
		return tile_at(at)
	var g: Vector3 = cam.ground_point(at, y)
	return Vector2i(floori(g.x / World.TILE), floori(g.z / World.TILE))


## Tile nearest the middle of the free view.
func center_tile() -> Vector2i:
	if host == null:
		return Vector2i.ZERO
	var t: Vector2i = tile_at(host.free_view_center())
	var p: Park = park()
	if p != null and p.world.width > 0 and not p.world.in_map(t):
		t = Vector2i(clampi(t.x, 0, p.world.width - 1), clampi(t.y, 0, p.world.height - 1))
	return t


## Godot world position of a tile's center on the ground.
func tile_center(tile: Vector2i) -> Vector3:
	var p: Park = park()
	var x: float = tile.x * World.TILE + World.TILE * 0.5
	var z: float = tile.y * World.TILE + World.TILE * 0.5
	var y: float = p.world.ground_at(x, z) if p != null and p.world.width > 0 else 0.0
	return Vector3(x, y, z)


func say(text: String, good: bool = false) -> void:
	if host != null and not text.is_empty():
		host.notice.emit(text, good)
