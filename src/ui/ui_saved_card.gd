# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSavedCard
extends UiModal
## Asked when Play is tapped on a scenario of the player's that already has a
## saved park. The saved park comes first, as in the campaign. Starting over is
## a second question (the shell's "Start over?" card), so nothing is deleted
## here.

## Open the newest saved park.
signal go_on
## The player wants a new park. The shell asks before it deletes anything.
signal start_over

var go_button: UiButton
var over_button: UiButton
var cancel_button: UiButton


## newest: the newest save's list entry (SaveStore.list_parks()).
func _init(scenario_name: String = "", newest: Dictionary = {}) -> void:
	super(460.0)
	add_title(scenario_name if not scenario_name.is_empty() else "Your scenario", false)
	var bits: PackedStringArray = PackedStringArray()
	if not str(newest.get("date_text", "")).is_empty():
		bits.append(str(newest["date_text"]))
	if newest.has("guests"):
		bits.append("%s guests" % UiKit.number(int(newest["guests"])))
	var line: String = "You have a saved park of this scenario."
	if not bits.is_empty():
		line += " " + ", ".join(bits) + "."
	body.add_child(UiKit.label(line))
	go_button = UiKit.primary("Go on with it", &"play")
	go_button.pressed.connect(func() -> void:
		close()
		go_on.emit())
	body.add_child(go_button)
	over_button = UiKit.button("Start over", UiButton.Look.NORMAL, &"undo", 120.0, 56.0)
	over_button.pressed.connect(func() -> void:
		close()
		start_over.emit())
	body.add_child(over_button)
	cancel_button = UiKit.button("Cancel", UiButton.Look.QUIET, &"", 120.0, 48.0)
	cancel_button.pressed.connect(close)
	body.add_child(cancel_button)
