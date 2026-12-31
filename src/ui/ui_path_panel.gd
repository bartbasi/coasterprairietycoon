# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiPathPanel
extends UiInfoPanel
## The panel for a path piece that has items on it (UX 8.5): each bench, bin or
## lamp with its state in words (working or broken), the repair price and who
## will fix it, and how full a bin is. It opens when a notice is tapped.
## Four slots are built once, one for each edge, and refresh() only fills them.

class Slot:
	var card: PanelContainer
	var icon: UiIconView
	var name_label: Label
	var state_label: Label
	var hint_label: Label
	var bar_row: HBoxContainer
	var bar: UiBar
	var bar_text: Label


var slots: Array[Slot] = []
var _head: Label


func _init(node_id: int = 0, shown_park: Park = null, tool_host: ToolHost = null) -> void:
	super("path", node_id, shown_park, tool_host, &"path")
	if park == null or park.world.paths.node(node_id) == null:
		return
	var page: VBoxContainer = add_tab("Path")
	_head = UiKit.label("", 13.0, UiPal.SOFT)
	page.add_child(_head)
	for edge: int in 4:
		var slot: Slot = Slot.new()
		slot.card = UiKit.card(UiPal.PAPER_DIM, 8.0, UiPal.EDGE, 12.0, false)
		var box: VBoxContainer = UiKit.vbox(4.0)
		slot.card.add_child(box)
		var top: HBoxContainer = UiKit.hbox(8.0)
		slot.icon = UiIconView.new(&"bench", 28.0)
		top.add_child(slot.icon)
		slot.name_label = UiKit.label("", 15.0, UiPal.INK, true)
		slot.name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(slot.name_label)
		box.add_child(top)
		slot.state_label = UiKit.label("", 14.0, UiPal.INK, true)
		box.add_child(slot.state_label)
		slot.hint_label = UiKit.label("", 13.0, UiPal.SOFT)
		box.add_child(slot.hint_label)
		slot.bar_row = UiKit.hbox(8.0)
		slot.bar = UiBar.new(14.0)
		slot.bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.bar_row.add_child(slot.bar)
		slot.bar_text = UiKit.label("", 14.0, UiPal.INK, true, false)
		slot.bar_text.custom_minimum_size.x = UiScale.dp(88.0)
		slot.bar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slot.bar_row.add_child(slot.bar_text)
		box.add_child(slot.bar_row)
		slot.card.visible = false
		page.add_child(slot.card)
		slots.append(slot)
	refresh()


func _node() -> PathNode:
	return park.world.paths.node(object_id) if park != null else null


## True when no item stands on the piece any more.
func gone() -> bool:
	var n: PathNode = _node()
	if n == null:
		return true
	for edge: int in 4:
		if n.items[edge] != "":
			return false
	return true


func position_in_world() -> Vector3:
	var n: PathNode = _node()
	return n.center() if n != null else Vector3.ZERO


## The words for an item's state. Color is never the only signal.
static func state_words(broken: bool) -> String:
	return "Broken. Guests can't use it." if broken else "Working"


func refresh() -> void:
	var n: PathNode = _node()
	if n == null or slots.is_empty():
		return
	var count: int = 0
	var broken_count: int = 0
	var first_name: String = ""
	for edge: int in 4:
		var slot: Slot = slots[edge]
		var def_id: String = n.items[edge]
		slot.card.visible = def_id != ""
		if def_id == "":
			continue
		count += 1
		var def: SceneryDef = park.defs.scenery_item(def_id)
		var item_name: String = def.name if def != null and not def.name.is_empty() else "Path item"
		if first_name.is_empty():
			first_name = item_name
		var broken: bool = n.item_broken[edge] != 0
		if broken:
			broken_count += 1
		slot.name_label.text = item_name
		slot.icon.icon = &"warn" if broken else (&"bin" if def != null and def.role == "bin" else (&"bench" if def != null and def.role == "bench" else &"info"))
		slot.state_label.text = state_words(broken)
		slot.hint_label.text = _hint(def, broken)
		slot.hint_label.visible = not slot.hint_label.text.is_empty()
		var is_bin: bool = def != null and def.role == "bin"
		slot.bar_row.visible = is_bin
		if is_bin:
			var percent: int = clampi(n.item_fill[edge] * 100 / StaffStore.BIN_SIZE, 0, 100)
			slot.bar.value = float(percent) / 100.0
			slot.bar_text.text = "%d%% full" % percent
	title_label.text = first_name if count == 1 else "Path items"
	_head.text = "%d %s here. %s" % [count, "item" if count == 1 else "items", ("%d broken." % broken_count) if broken_count > 0 else "All working."]


func _hint(def: SceneryDef, broken: bool) -> String:
	if not broken:
		return ""
	var fee: String = ""
	if park.finance.enabled and def != null:
		fee = " The repair costs %s." % UiKit.money(StaffStore.repair_cost(def, park))
	if UiBrokenNotes.has_fixer(park):
		return "A handyman will fix it.%s" % fee
	return "No handyman is on duty to fix it. Hire one in the staff page.%s" % fee
