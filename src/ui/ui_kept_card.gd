# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiKeptCard
extends UiModal
## Asked before anything starts that would replace the scenario that was kept
## when the app stopped. It is never lost without a question. The three
## choices, in this order: go on with it, save it and start the new thing, or
## throw it away. Saving is offered only when the scenario can be saved, and
## says why when it cannot.

## Go on with the kept scenario. The shell opens it.
signal go_on
## The kept scenario was saved or thrown away: do what was asked.
signal proceed

var go_button: UiButton
var save_button: UiButton
var throw_button: UiButton
var note: Label
var defs: DefLibrary
var _kept: Park = null


func _init(library: DefLibrary = null, kept_name: String = "") -> void:
	super(480.0)
	defs = library
	add_title("You have unsaved changes in %s." % kept_name)
	note = UiKit.label("", 14.0, UiPal.RED)
	note.visible = false
	go_button = UiKit.primary("Go on with it", &"build")
	go_button.pressed.connect(func() -> void:
		close()
		go_on.emit())
	body.add_child(go_button)
	save_button = UiKit.button("Save it and start new", UiButton.Look.NORMAL, &"check", 120.0, 56.0)
	save_button.pressed.connect(_save_and_go)
	body.add_child(save_button)
	throw_button = UiKit.button("Throw it away", UiButton.Look.DANGER, &"trash", 120.0, 56.0)
	throw_button.pressed.connect(func() -> void:
		UiEditorWork.discard()
		close()
		proceed.emit())
	body.add_child(throw_button)
	body.add_child(note)
	_check_saveable()


## Saving is offered only when the scenario has nothing missing.
func _check_saveable() -> void:
	var got: Dictionary = UiEditorWork.load_kept(defs)
	_kept = got["park"]
	if _kept == null:
		save_button.disabled = true
		save_button.reason = str(got["problem"])
		return
	var problems: Array[Dictionary] = ScenarioEditor.problems(_kept)
	if not problems.is_empty():
		save_button.disabled = true
		save_button.reason = "It cannot be saved yet: %s" % str(problems[0]["text"])
		note.text = save_button.reason
		note.visible = true


func _save_and_go() -> void:
	if _kept == null:
		return
	var slot: String = ScenarioStore.save_session(_kept)
	if slot.is_empty():
		note.text = ScenarioStore.last_error
		note.visible = true
		return
	UiMapArt.cache.erase(ScenarioStore.id_of(slot))
	UiEditorWork.discard()
	close()
	proceed.emit()
