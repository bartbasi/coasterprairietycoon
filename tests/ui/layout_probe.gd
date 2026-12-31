# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers for the layout tests. A test builds a screen, gives it a size for a
## device, and reads where every visible button ended up, without waiting for
## a frame.

## The three sizes the beta is checked at: [name, device pixels, density, touch].
const DEVICES: Array[Array] = [
	["phone", Vector2i(2340, 1080), 3.0, 1],
	["fold", Vector2i(2176, 1812), 2.4, 1],
	["window", Vector2i(1280, 720), 1.0, 0],
]


## Sets the density, touch mode and safe area for a device.
static func use(device: Array) -> void:
	UiScale.density_override = float(device[2])
	UiScale.touch_override = int(device[3])
	UiScale.has_inset_override = device[0] == "phone"
	UiScale.inset_override = Vector4(11, 0, 0, 5) if device[0] == "phone" else Vector4.ZERO
	UiScale.k = float(device[2])
	UiScale.text_scale = 1.0


static func reset() -> void:
	UiScale.density_override = 0.0
	UiScale.touch_override = -1
	UiScale.has_inset_override = false
	UiScale.inset_override = Vector4.ZERO
	UiScale.text_scale = 1.0


## The safe area of a device in logical pixels.
static func safe(device: Array) -> Rect2:
	var px: Vector2i = device[1]
	var inset: Vector4 = UiScale.inset_override * UiScale.k if UiScale.has_inset_override else Vector4.ZERO
	return Rect2(inset.x, inset.y, px.x - inset.x - inset.z, px.y - inset.y - inset.w)


## Puts the control in a holder of the given size in the tree and lays out
## every container from the top down.
static func lay_out(control: Control, holder: Control, size: Vector2) -> void:
	holder.size = size
	if control.get_parent() == null:
		holder.add_child(control)
	sort_tree(holder)


static func sort_tree(node: Node) -> void:
	if node is Container:
		(node as Container).notification(Container.NOTIFICATION_SORT_CHILDREN)
	for child: Node in node.get_children():
		sort_tree(child)


## Every UiButton under the node that is visible all the way up.
static func buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	_collect(node, out)
	return out


static func _collect(node: Node, out: Array[UiButton]) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		_collect(child, out)
