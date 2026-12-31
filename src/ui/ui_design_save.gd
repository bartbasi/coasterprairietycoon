# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignSave
extends RefCounted
## Saving a tested tracked ride as a design (DESIGN 4.4, UX 11.1). One place
## for the three doors: the designer's own button, the test result card and the
## ride panel. The button asks for a name in a sheet, then DesignStore writes
## the file. The ride is only read, never changed.


## Why this ride can't be saved yet, in words, or "". The same rules as
## TrackDesign.from_ride, without building the design, so a button can ask
## every second. The real answer comes from from_ride when the sheet opens.
static func quick_problem(park: Park, ride_id: int) -> String:
	var r: Ride = park.rides.ride(ride_id) if park != null else null
	if r == null or r.track == null:
		return "Only a tracked ride can be saved as a design."
	var t: TrackRide = r.track
	if t.loose_count > 0 or t.has_gap():
		return "Join the gap in the track first."
	if not t.is_circuit_complete():
		return "Finish the track first."
	if t.measurements == null or t.excitement < 0 or r.needs_test or r.track_version != t.version:
		return "Test the ride first. A design keeps the results of its last test."
	return ""


## The "Save design" button for a ride. It keeps its own state up to date, and
## opens the name sheet over the park screen it sits in.
static func make_button(park: Park, ride_id: int, min_h_dp: float = 56.0) -> UiDesignSaveButton:
	var button: UiDesignSaveButton = UiDesignSaveButton.new()
	button.park = park
	button.ride_id = ride_id
	button.look = UiButton.Look.NORMAL
	button.icon = &"check"
	button.label = "Save design"
	# At large text the word does not fit beside a stacked icon: the icon goes
	# beside it and the button widens.
	button.inline = UiScale.text_scale > 1.3
	button.custom_minimum_size = Vector2(UiScale.dp(140.0), UiScale.dp(min_h_dp))
	button.update_state()
	button.pressed.connect(func() -> void: open(button, park, ride_id))
	return button


## Opens the name sheet for a ride's design. Returns the sheet, or null with the
## reason shown when the ride can't be saved.
static func open(anchor: Node, park: Park, ride_id: int) -> UiDesignNameSheet:
	var design: TrackDesign = TrackDesign.from_ride(park, ride_id)
	var screen: UiParkScreen = screen_of(anchor)
	if not design.problem.is_empty():
		if screen != null:
			screen.toast(design.problem)
		return null
	var origin: String = screen.design_origin if screen != null else ""
	var origin_name: String = screen.design_origin_name if screen != null else ""
	var start_name: String = design.name
	var sheet: UiDesignNameSheet = UiDesignNameSheet.new("Save design", start_name, "Save", "It keeps the track, the trains and the ratings of the last test. Scenery is not kept.")
	sheet.chosen.connect(func(text: String) -> void:
		var done: String = save(design, text, origin, origin_name)
		if done.is_empty():
			sheet.show_problem(DesignStore.last_error if not DesignStore.last_error.is_empty() else "The design was not saved.")
			return
		sheet.close()
		if screen != null:
			screen.design_saved(done, design.name))
	if screen != null:
		screen.add_layer(sheet)
	elif anchor != null and anchor.is_inside_tree():
		anchor.get_tree().root.add_child(sheet)
	return sheet


## Writes the design under a name. When the design was opened from a saved one
## and the name did not change, the old file is replaced. Returns the new slot
## or "" with DesignStore.last_error set.
static func save(design: TrackDesign, text: String, origin_slot: String, origin_name: String) -> String:
	design.name = TrackDesign.clean_name(text)
	UiDesignWords.forget_listing()
	var old_name: String = ""
	if not origin_slot.is_empty() and not origin_slot.begins_with(DesignStore.BUILT_IN_PREFIX):
		old_name = origin_name
	# Edit then Save with the same name writes over the opened design.
	if not old_name.is_empty() and old_name == design.name and DesignStore.overwrite(origin_slot, design).is_empty():
		return origin_slot
	return DesignStore.save_new(design)


## The park screen a node sits in, or null.
static func screen_of(node: Node) -> UiParkScreen:
	var at: Node = node
	while at != null:
		if at is UiParkScreen:
			return at as UiParkScreen
		at = at.get_parent()
	return null
