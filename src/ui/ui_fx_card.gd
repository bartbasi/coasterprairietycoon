# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiFxCard
extends UiModal
## The effects card for one built piece of coaster track (UX 4.20a). A title
## line with the count, five buttons (water jets, fog, confetti, light tunnel,
## sound effect) that each show a price or "On" and the running cost a month,
## and under them the reason a greyed button is greyed. A tap sets the effect
## in one command and one undo entry. The card reads TrackFx and sends the
## command through ToolHost.run; it never changes the park itself.

var park: Park
var tools: ToolHost
var ride_id: int = 0
var segment: int = -1
var buttons: Array[UiButton] = []
var remove_button: UiButton
var cut_button: UiButton
var _title: Label
var _grid: GridContainer
var _why: Label
var _sound: Label
var _wide: bool = false


## wide is true on the Fold inner screen: five buttons in one row.
func _init(park_in: Park = null, tool_host: ToolHost = null, ride_in: int = 0, segment_in: int = -1, wide: bool = false) -> void:
	super._init(620.0 if wide else 460.0)
	park = park_in
	tools = tool_host
	ride_id = ride_in
	segment = segment_in
	_wide = wide
	name = &"FxCard"
	_title = UiKit.heading("")
	body.add_child(_title)
	# Cut out begins here (UX 4.18): the piece is the first one of the span.
	cut_button = UiKit.button("Cut out from here to...", UiButton.Look.PRIMARY, &"trash", 120.0, 48.0)
	cut_button.name = &"CutButton"
	cut_button.pressed.connect(_cut)
	body.add_child(cut_button)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	_grid.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_grid)
	_why = UiKit.label("", 13.0, UiPal.SOFT)
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_why)
	_sound = UiKit.label("", 14.0, UiPal.INK, true)
	body.add_child(_sound)
	remove_button = UiKit.button("Remove", UiButton.Look.NORMAL, &"trash", 120.0, 48.0)
	remove_button.name = &"RemoveButton"
	remove_button.pressed.connect(_press.bind(TrackSegment.FX_NONE))
	body.add_child(remove_button)
	var done: UiButton = UiKit.button("Done", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	done.name = &"DoneButton"
	done.pressed.connect(close)
	body.add_child(done)
	_fill()


## Builds the buttons again from what the track says now.
func _fill() -> void:
	UiKit.clear(_grid)
	buttons.clear()
	var options: Array[Dictionary] = TrackFx.options(park, ride_id, segment)
	_title.text = TrackFx.count_line(park, ride_id)
	_grid.columns = 1 if UiScale.text_scale > 1.6 else (2 if UiScale.text_scale > 1.3 else (5 if _wide else 3))
	var whys: PackedStringArray = PackedStringArray()
	var sound_on: bool = false
	for option: Dictionary in options:
		var kind: int = int(option["kind"])
		var on: bool = bool(option["on"])
		var why: String = str(option["why"])
		var cost_words: String = "On" if on else UiKit.money(int(option["cost"]))
		var button: UiButton = UiKit.button(str(option["name"]), UiButton.Look.NORMAL, &"", 120.0, 64.0)
		button.name = StringName("Fx%d" % kind)
		button.sub_label = "%s, %s a month" % [cost_words, UiKit.money(int(option["run"]))]
		button.inline = true
		button.active = on
		button.tick = on
		if not why.is_empty() and not on:
			button.disabled = true
			button.reason = why
			button.badge = &"no"
			if not whys.has(why):
				whys.append(why)
		button.pressed.connect(_press.bind(kind))
		_grid.add_child(button)
		buttons.append(button)
		if on and kind == TrackSegment.FX_SOUND:
			sound_on = true
	var piece: TrackSegment = _segment()
	cut_button.visible = piece != null and piece.flags & TrackSegment.FLAG_STATION == 0 and segment >= 1
	_why.text = " ".join(whys)
	_why.visible = not whys.is_empty()
	_sound.visible = sound_on
	remove_button.visible = sound_on
	if sound_on:
		var seg: TrackSegment = _segment()
		_sound.text = "Sound: %s. Tap Sound effect for the next one." % TrackFx.SOUNDS[seg.fx_sound % TrackFx.SOUNDS.size()] if seg != null else ""


## Starts Cut out with this piece chosen, and closes the card.
func _cut() -> void:
	var track: TrackTool = tools.track if tools != null else null
	if track == null or track.ride_id != ride_id:
		return
	track.selected_segment = segment
	close()
	track.start_cut()


func _segment() -> TrackSegment:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null or ride.track == null or segment < 0 or segment >= ride.track.segments.size():
		return null
	return ride.track.segments[segment]


## A tap on a button (kind FX_NONE is the Remove button). The label is read
## before the command runs, because it names what the tap will do.
func _press(kind: int) -> void:
	if park == null or tools == null:
		return
	var command: Dictionary = TrackFx.command(park, ride_id, segment, kind)
	if command.is_empty():
		return
	var label: String = TrackFx.label(park, ride_id, segment, kind)
	tools.run(command, label, ride_id)
	_fill()
