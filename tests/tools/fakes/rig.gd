# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## A small park, a fake view and a tool host wired together, with helpers that
## feed fake touches tile by tile. Tests read fake members through Variant.

const FakePark: GDScript = preload("res://tests/tools/fakes/fake_park.gd")
const FakeView: GDScript = preload("res://tests/tools/fakes/fake_view.gd")
const FakeQueries: GDScript = preload("res://tests/tools/fakes/fake_queries.gd")
const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")

var park: Variant = FakePark.new()
var view: Variant = FakeView.new()
var cam: Variant
var host: ToolHost = ToolHost.new()
var notices: PackedStringArray = PackedStringArray()
var picks: Array = []
var now: int = 1000


func _init(real_park: Park = null) -> void:
	if real_park != null:
		park = real_park
	cam = view.cam
	host.setup(park, view)
	host.set_free_view(Rect2(0, 0, 640, 640))
	host.now_override = now
	host.notice.connect(_on_notice)
	host.picked.connect(_on_picked)


func free_all() -> void:
	host.free()
	view.cam.free()
	view.free()


func _on_notice(text: String, _good: bool) -> void:
	notices.append(text)


func _on_picked(kind: String, id: int) -> void:
	picks.append([kind, id])


func at(tile: Vector2i) -> Vector2:
	return view.screen_of(tile)


func advance(ms: int) -> void:
	now += ms
	host.now_override = now
	host.step()


func tap(tile: Vector2i) -> void:
	host.handle_input(Ev.touch(0, at(tile), true))
	advance(60)
	host.handle_input(Ev.touch(0, at(tile), false))


func long_press(tile: Vector2i) -> void:
	host.handle_input(Ev.touch(0, at(tile), true))
	advance(500)
	host.handle_input(Ev.touch(0, at(tile), false))


## Presses on the first tile, moves through the rest, and lifts unless told not to.
func drag(tiles: Array, lift: bool = true) -> void:
	host.handle_input(Ev.touch(0, at(tiles[0]), true))
	advance(30)
	for i: int in range(1, tiles.size()):
		host.handle_input(Ev.drag(0, at(tiles[i])))
		advance(30)
	if lift:
		host.handle_input(Ev.touch(0, at(tiles[tiles.size() - 1]), false))


func key(code: Key, pressed: bool = true, ctrl: bool = false) -> void:
	host.handle_input(Ev.key(code, pressed, ctrl))
