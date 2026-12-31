# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Fake input events for gesture and tool tests.


static func touch(index: int, at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	return e


static func drag(index: int, at: Vector2) -> InputEventScreenDrag:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = index
	e.position = at
	return e


static func button(index: MouseButton, at: Vector2, pressed: bool) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = index
	e.position = at
	e.pressed = pressed
	return e


static func motion(at: Vector2, mask: int) -> InputEventMouseMotion:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = at
	e.button_mask = mask
	return e


static func key(code: Key, pressed: bool, ctrl: bool = false) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = pressed
	e.ctrl_pressed = ctrl
	return e
