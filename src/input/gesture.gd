# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Gesture
extends RefCounted
## One recognized gesture (UX 2.2). Positions are in the viewport's own
## coordinates, the same ones the input events use.

enum Kind {
	TAP,
	LONG_PRESS,
	## One finger or left mouse drag. START comes with the press point in
	## start_pos, then MOVE events whose deltas add up from that point, so the
	## first 8 dp are not lost.
	DRAG_START,
	DRAG_MOVE,
	DRAG_END,
	## The drag was dropped (a second finger, a window size change). Commit nothing.
	DRAG_CANCEL,
	## Camera pan from two fingers or a right or middle mouse drag. delta is
	## how far the fingers moved on screen.
	PAN,
	## Pinch or wheel. factor above 1 zooms in, about pos.
	ZOOM,
	## A locked twist passed a step. steps is +1 for each clockwise quarter.
	TWIST,
	## Right click with no drag: cancel (UX 2.4).
	SECONDARY_CLICK,
	## A key went down or up. key holds the event.
	KEY,
}

var kind: Kind = Kind.TAP
var pos: Vector2 = Vector2.ZERO
var start_pos: Vector2 = Vector2.ZERO
var delta: Vector2 = Vector2.ZERO
var factor: float = 1.0
var steps: int = 0
## Pixels per second at the end of a drag, for fling.
var velocity: Vector2 = Vector2.ZERO
## True when it came from a mouse, not a finger.
var mouse: bool = false
var key: InputEventKey


static func make(gesture_kind: Kind, at: Vector2) -> Gesture:
	var g: Gesture = Gesture.new()
	g.kind = gesture_kind
	g.pos = at
	g.start_pos = at
	return g


func _to_string() -> String:
	return "Gesture(%s at %s)" % [Kind.keys()[kind], pos]
