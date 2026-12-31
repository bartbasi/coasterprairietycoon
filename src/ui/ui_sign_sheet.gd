# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSignSheet
extends UiDesignNameSheet
## The box that writes the words on a sign (FEATURES F12). Like the rename box
## it keeps clear of the on screen keyboard and shows how many characters are
## left. Unlike it, an empty box is allowed: Done then clears the words.

## True once the box has been offered by itself after the first sign was
## placed. It is offered once for each run of the game, never again.
static var offered: bool = false

var count_label: Label
var _max: int = WorldArea.SIGN_TEXT_MAX


func _init(start_text: String = "") -> void:
	super("Words on the sign", start_text, "Done", "")
	field.max_length = _max
	field.placeholder_text = "Write something short"
	field.text = CommandInput.clean_text(start_text, _max)
	if _extras.size() > 1 and _extras[1] is Label:
		(_extras[1] as Label).text = "Words"
	# No tick beside the word: at large text the word alone needs the room.
	accept_button.icon = &""
	count_label = UiKit.label("", 13.0, UiPal.SOFT)
	body.add_child(count_label)
	body.move_child(count_label, field.get_index() + 1)
	_on_text(field.text)


## The words as they will be sent. Empty clears the sign.
func clean() -> String:
	return CommandInput.clean_text(field.text, _max)


func left() -> int:
	return _max - field.text.length()


func _on_text(_text: String) -> void:
	_problem.visible = false
	accept_button.disabled = false
	if count_label != null:
		var rest: int = left()
		count_label.text = "%d %s left. Leave it empty to clear the sign." % [rest, "character" if rest == 1 else "characters"]


func _accept() -> void:
	chosen.emit(clean())
