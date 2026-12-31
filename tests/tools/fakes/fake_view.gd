# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends ParkView
## A view with a flat, square screen mapping: SCALE screen pixels per tile,
## no rotation. Records every ghost call.

const FakeCamera: GDScript = preload("res://tests/tools/fakes/fake_camera.gd")
const SCALE: float = 40.0

var cam: CameraRig = FakeCamera.new()
## Things standing on tiles: tile -> {"kind", "id", "segment"}.
var things: Dictionary[Vector2i, Dictionary] = {}
var ghost_path: Array = []
## Every ghost path drawn since the last clear: [tiles, queue] each.
var ghost_paths: Array = []
var ghost_path_ok: bool = false
var ghost_tiles: Array[Vector2i] = []
var ghost_edges: Array = []
var ghost_edges_ok: bool = false
var ghost_roofs: Array = []
var ghost_roofs_ok: bool = false
var see_inside: bool = false
var ghost_tiles_ok: bool = false
var ghost_model: String = ""
var ghost_model_xf: Transform3D = Transform3D.IDENTITY
var ghost_track_ok: bool = false
var ghost_track_count: int = -1
var clears: int = 0
## True while the track ghost is drawn faint (set_ghost_faint). A new show of the
## ghost is normal again, as in the real view.
var ghost_faint: bool = false


func camera() -> CameraRig:
	return cam


func screen_of(tile: Vector2i) -> Vector2:
	return Vector2((tile.x + 0.5) * SCALE, (tile.y + 0.5) * SCALE)


func pick(screen: Vector2) -> Dictionary:
	var tile: Vector2i = Vector2i(floori(screen.x / SCALE), floori(screen.y / SCALE))
	var out: Dictionary = {
		"ground": Vector3(screen.x / SCALE * World.TILE, 4.0, screen.y / SCALE * World.TILE),
		"tile": tile, "kind": "", "id": 0, "segment": -1,
	}
	if things.has(tile):
		out.merge(things[tile], true)
	return out


func show_ghost_model(model_id: String, _params: Dictionary, xf: Transform3D, _ok: bool, _paint: PackedInt32Array = PackedInt32Array()) -> void:
	ghost_model = model_id
	ghost_model_xf = xf


func set_ghost_faint(on: bool) -> void:
	ghost_faint = on


func show_ghost_track(segments: Array[TrackSegment], ok: bool, _def: RideDef = null) -> void:
	ghost_faint = false
	ghost_track_ok = ok
	ghost_track_count = segments.size()


func show_ghost_path(tiles: Array, queue: bool, ok: bool) -> void:
	ghost_path = tiles
	ghost_paths.append([tiles, queue])
	ghost_path_ok = ok


func show_ghost_edges(pieces: Array, ok: bool, _paint: PackedInt32Array = PackedInt32Array()) -> void:
	ghost_edges = pieces
	ghost_edges_ok = ok


func show_ghost_roofs(pieces: Array, ok: bool, _paint: PackedInt32Array = PackedInt32Array()) -> void:
	ghost_roofs = pieces
	ghost_roofs_ok = ok


func set_see_inside(on: bool) -> void:
	see_inside = on


func see_inside_on() -> bool:
	return see_inside


func show_tiles(tiles: Array[Vector2i], ok: bool) -> void:
	ghost_tiles = tiles
	ghost_tiles_ok = ok


## The last show_track_span(): [ride, from, to], [] after clear_ghost().
var span: Array = []
## The gate ghosts since clear_ghost(): [pos, dir, is_exit, ok].
var ghost_gates: Array = []


func show_track_span(ride_id: int, from: int, to: int) -> void:
	span = [ride_id, from, to]


## The last show_piece(): [ride, segment].
var piece: Array = []


func show_piece(ride_id: int, segment: int) -> void:
	piece = [ride_id, segment]


func show_ghost_gate(pos: Vector3, dir: int, is_exit: bool, ok: bool, _look: String = "") -> void:
	ghost_gates.append([pos, dir, is_exit, ok])


func clear_ghost() -> void:
	clears += 1
	span = []
	ghost_gates = []
	ghost_path = []
	ghost_paths = []
	ghost_tiles = []
	ghost_edges = []
	ghost_roofs = []
	ghost_model = ""
	ghost_track_count = -1




# The Underground view: records what the tools asked for.
var below_on: bool = false
var below_center: Vector3 = Vector3.INF
var below_calls: int = 0


func set_underground_view(on: bool, center: Vector3 = Vector3.INF) -> void:
	below_on = on
	below_center = center
	below_calls += 1


func underground_view_on() -> bool:
	return below_on


## The ride drawn faint (set_ride_faint), or 0.
var faint: int = 0


func set_ride_faint(ride_id: int) -> void:
	faint = ride_id


func faint_ride() -> int:
	return faint
