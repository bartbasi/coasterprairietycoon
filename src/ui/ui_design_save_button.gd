# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignSaveButton
extends UiButton
## The Save design button. It is off, with the reason, until the ride has a
## finished circuit and a test that matches its track. It checks twice a second,
## so a panel that holds it never has to refresh it.

var park: Park
var ride_id: int = 0
var _wait: float = 0.0


func _init() -> void:
	super._init()
	set_process(true)


func _process(delta: float) -> void:
	_wait += delta
	if _wait < 0.5:
		return
	_wait = 0.0
	update_state()


func update_state() -> void:
	var why: String = UiDesignSave.quick_problem(park, ride_id)
	disabled = not why.is_empty()
	reason = why
	badge = &"no" if disabled else &""
