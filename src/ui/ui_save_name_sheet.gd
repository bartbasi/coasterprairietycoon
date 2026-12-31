# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSaveNameSheet
extends UiDesignNameSheet
## Asks for the name of a manual save. It is the design name sheet (text field
## above the keyboard, Save and Cancel, a line for a problem that keeps it
## open) with the save name rules of SaveStore.clean_save_name.


func _init(start_name: String = "", hint_text: String = "") -> void:
	super("Save as", start_name, "Save", hint_text)
	field.max_length = SaveStore.MAX_SAVE_NAME
	field.placeholder_text = "Name this save"
	field.text = SaveStore.clean_save_name(start_name)
	_on_text(field.text)


## The name as it will be saved.
func clean() -> String:
	return SaveStore.clean_save_name(field.text)
