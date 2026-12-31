# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name KeyMap
extends RefCounted
## The Windows keys (UX 2.7 for the park screen, UX 4.23 in the track
## builder) as action names. Letter keys are read by position, so they sit
## under the left hand on any keyboard layout. Rebinding (UX 10.5) is not built
## yet; when it is, it replaces these tables.

const PARK: Dictionary[int, String] = {
	KEY_P: "pause",
	KEY_PAUSE: "pause",
	KEY_1: "speed_1",
	KEY_2: "speed_2",
	KEY_3: "speed_4",
	KEY_UP: "pan_up",
	KEY_DOWN: "pan_down",
	KEY_LEFT: "pan_left",
	KEY_RIGHT: "pan_right",
	KEY_EQUAL: "zoom_in",
	KEY_PLUS: "zoom_in",
	KEY_KP_ADD: "zoom_in",
	KEY_PAGEUP: "zoom_in",
	KEY_MINUS: "zoom_out",
	KEY_KP_SUBTRACT: "zoom_out",
	KEY_PAGEDOWN: "zoom_out",
	KEY_COMMA: "rotate_left",
	KEY_PERIOD: "rotate_right",
	KEY_HOME: "home",
	KEY_U: "underground",
	KEY_ESCAPE: "back",
	KEY_F2: "build_menu",
	KEY_F3: "paths",
	KEY_F4: "scenery",
	KEY_F5: "land",
	KEY_F6: "demolish",
	KEY_F7: "views",
	KEY_F: "finance",
	KEY_G: "guests",
	KEY_S: "staff",
	KEY_I: "rides",
	KEY_R: "research",
	KEY_A: "rating",
	KEY_O: "objective",
	KEY_N: "news",
}

## Keys that only mean something with Ctrl held.
const CTRL: Dictionary[int, String] = {
	KEY_Z: "undo",
	KEY_S: "quick_save",
}

## Track builder keys. They win over the park keys while the builder is open.
const BUILDER: Dictionary[int, String] = {
	KEY_SPACE: "build",
	KEY_ENTER: "build",
	KEY_KP_ENTER: "build",
	KEY_Q: "turn_left",
	KEY_W: "straight",
	KEY_E: "turn_right",
	KEY_R: "slope_up",
	KEY_F: "slope_down",
	KEY_A: "lean_left",
	KEY_S: "level",
	KEY_D: "lean_right",
	KEY_L: "lift",
	KEY_X: "extras",
	KEY_V: "elements",
	KEY_TAB: "switch_end",
	KEY_BACKSPACE: "demolish_last",
	KEY_DELETE: "demolish_last",
	KEY_C: "close_circuit",
	KEY_T: "test",
	KEY_HOME: "follow",
	KEY_COMMA: "rotate_left",
	KEY_PERIOD: "rotate_right",
	KEY_P: "pause",
	KEY_PAUSE: "pause",
	KEY_ESCAPE: "back",
}


## The key's code by position when the event has one, else by label.
static func code(event: InputEventKey) -> int:
	if event.physical_keycode != KEY_NONE:
		return event.physical_keycode
	return event.keycode


## The action for a key, "" when it has none. builder is true while the track
## builder is open.
static func action(event: InputEventKey, builder: bool) -> String:
	var key: int = code(event)
	if event.ctrl_pressed or event.meta_pressed:
		return CTRL.get(key, "")
	if builder and BUILDER.has(key):
		return BUILDER[key]
	return PARK.get(key, "")
