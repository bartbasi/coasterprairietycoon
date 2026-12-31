# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRecordBadge
extends PanelContainer
## A small badge on a ride's Status page: "Park record: fastest ride, tallest
## ride." It shows only while the ride holds one (FEATURES F7), and follows the
## records twice a second. The words carry the meaning, so the gold is only
## decoration.

var label: Label
var _park: Park
var _ride_id: int = 0
var _wait: float = 0.0


## Adds the badge at the top of a page. Always added, hidden when empty.
static func add_to(page: VBoxContainer, shown_park: Park, ride_id: int) -> UiRecordBadge:
	if page == null or shown_park == null:
		return null
	var badge: UiRecordBadge = UiRecordBadge.new(shown_park, ride_id)
	page.add_child(badge)
	page.move_child(badge, 0)
	return badge


func _init(shown_park: Park = null, ride_id: int = 0) -> void:
	_park = shown_park
	_ride_id = ride_id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.GOLD, 8.0, Color(0, 0, 0, 0), 14.0))
	label = UiKit.label("", 14.0, UiPal.INK, true)
	add_child(label)
	set_process(true)
	refresh()


## The words for the kinds a ride holds, or "" for none.
static func words(kinds: PackedStringArray) -> String:
	if kinds.is_empty():
		return ""
	var names: PackedStringArray = PackedStringArray()
	for kind: String in kinds:
		var i: int = ParkRecords.KINDS.find(kind)
		if i >= 0:
			names.append(ParkRecords.NAMES[i].to_lower())
	return "Park record: %s." % ", ".join(names)


func refresh() -> void:
	if _park == null:
		return
	label.text = words(_park.records.held_by(_ride_id))
	visible = not label.text.is_empty()


func _process(delta: float) -> void:
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		refresh()
