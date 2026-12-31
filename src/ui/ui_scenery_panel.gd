# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSceneryPanel
extends UiInfoPanel
## The panel for one placed scenery item: what it is, and its Look page when
## the item has colors to change. The park screen opens it with
## open_panel("scenery", id) when the player taps an item.

var _item_line: Label
var words_button: UiButton
var words_line: Label


func _init(item_id: int = 0, shown_park: Park = null, tool_host: ToolHost = null) -> void:
	super("scenery", item_id, shown_park, tool_host, &"scenery")
	if park == null or park.world.scenery_item(item_id).is_empty():
		return
	var thing: UiPaintTarget = UiPaintTarget.of(park, "scenery", item_id)
	title_label.text = thing.kind_name()
	var page: VBoxContainer = add_tab("Item")
	_item_line = UiKit.label("", 13.0, UiPal.SOFT)
	page.add_child(_item_line)
	var def: SceneryDef = park.defs.scenery_item(thing.def_id())
	_item_line.text = "%s. Scenery value %d." % [UiCatalog.theme_words(def.theme) if def != null and not def.theme.is_empty() else "Scenery", def.value if def != null else 0]
	if WorldArea.shows_text(def):
		words_line = UiKit.label("", 14.0, UiPal.INK)
		page.add_child(words_line)
		words_button = UiKit.button("Write on it", UiButton.Look.PRIMARY, &"", 160.0, 56.0)
		words_button.pressed.connect(write_words)
		page.add_child(words_button)
		_show_words()
	if thing.paintable():
		var look: UiLookPage = UiLookPage.new(thing, tools)
		look.message.connect(say)
		page.add_child(look)
	else:
		page.add_child(UiKit.label("This item has no colors to change.", 14.0, UiPal.INK))


## The words now on the sign, or "" for none.
func words() -> String:
	return str(park.world.scenery_item(object_id).get("text", ""))


func _show_words() -> void:
	if words_line == null:
		return
	var now: String = words()
	words_line.text = "It says: %s" % now if not now.is_empty() else "It has no words yet."
	UiRideExtras.set_wrapped(words_button, "Change the words" if not now.is_empty() else "Write on it")


## Opens the box for the words. A confirmed text is sent as the command and
## the sign in the park changes at once.
func write_words() -> void:
	if park == null or words_button == null:
		return
	var sheet: UiSignSheet = UiSignSheet.new(words())
	sheet.chosen.connect(func(text: String) -> void:
		var outcome: CommandResult = park.execute(WorldArea.scenery_text(object_id, text))
		if not outcome.ok:
			sheet.show_problem(UiText.result(park, outcome))
			return
		sheet._close_now()
		say("The sign says: %s" % text if not text.is_empty() else "The sign is clear.", true)
		_show_words())
	layer_requested.emit(sheet)


func gone() -> bool:
	return park == null or park.world.scenery_item(object_id).is_empty()


func position_in_world() -> Vector3:
	return UiPaintTarget.of(park, "scenery", object_id).position_in_world()
