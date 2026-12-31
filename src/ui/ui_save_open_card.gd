# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSaveOpenCard
extends UiModal
## Asked when a saved park is chosen while another park is open and has
## changes since its last save. The park is never lost without a question: save
## it and open the other, open the other without saving, or stay. Saving is
## offered only when the park can be saved.

## Save the open park, then open the chosen one.
signal save_then_open
## Open the chosen one and let go of the open park's changes.
signal open_anyway

var save_button: UiButton
var anyway_button: UiButton
var cancel_button: UiButton


func _init(message: String = "", can_save: bool = true) -> void:
	super(480.0)
	# Its buttons never sit on the fold's crease (UX 2.6).
	avoid_hinge = true
	add_title("Leave this park?", false)
	body.add_child(UiKit.label(message))
	if can_save:
		save_button = UiKit.primary("Save it, then open", &"check")
		save_button.pressed.connect(func() -> void:
			close()
			save_then_open.emit())
		body.add_child(save_button)
	anyway_button = UiKit.button("Open without saving", UiButton.Look.DANGER, &"", 120.0, 56.0)
	anyway_button.pressed.connect(func() -> void:
		close()
		open_anyway.emit())
	body.add_child(anyway_button)
	if can_save:
		body.add_child(UiKit.hint("Without saving, what you did since your last save is lost."))
	cancel_button = UiKit.button("Stay here", UiButton.Look.NORMAL, &"", 120.0, 56.0)
	cancel_button.pressed.connect(close)
	body.add_child(cancel_button)
