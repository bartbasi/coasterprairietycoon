# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRenameSheet
extends UiDesignNameSheet
## The one box that renames a ride (UX 8.1), and later a stall, a staff member
## or a sign. The name is filled in and selected, the on screen keyboard keeps
## clear of it (UiDesignNameSheet), the limit is shown under the field, and a
## coaster can ask for a suggested name. attach() makes a panel's title and a
## pencil beside it open the box and send the new name as a command.

## Made up for this game (VOICE 4). A suggestion starts at the ride's id and
## goes on to the next on each tap, skipping a name the park already uses.
const COASTER_NAMES: PackedStringArray = [
	"Thistle Twister", "Copper Comet", "Hilltop Hurry", "Brookside Bolt", "Pinecone Plunge",
	"Lantern Loop", "Meadowlark", "Gristmill Run", "Saltmarsh Swoop", "Quarry Drop",
	"Windmill Whirl", "Redrock Rattler", "Frostline Flyer", "Marigold Rush", "Garden Gallop",
	"Downs Dash", "Cinder Streak", "Lagoon Leap", "Glassridge Glide", "Driftwood Dive",
	"Starlight Sprint", "Clover Corkscrew", "Puffin Express", "Sparrow Swing", "Bramble Bounce",
	"Kestrel Climb", "Juniper Jump", "Ember Arrow", "Moonbeam Rally", "Pebble Rocket",
	"Hazel Hurricane", "Otter Slide", "Bumblebee Bend", "Foxglove Flight", "Riverbend Racer",
	"Tumbleweed", "Sunflower Spin", "Nightjar", "Skylark Scramble", "Willow Whip",
]

var max_chars: int = 40
var suggest_button: UiButton
var count_label: Label
var _thing_id: int = 0
var _taken: PackedStringArray = PackedStringArray()
var _taps: int = 0


## suggest_for is the ride id that a suggestion starts from, or -1 for a box
## with no Suggest button. taken lists names already in use.
func _init(title_text: String = "Rename", start_name: String = "", max_length: int = 40, suggest_for: int = -1, taken: PackedStringArray = PackedStringArray()) -> void:
	super(title_text, start_name, "Done", "")
	max_chars = max_length
	_thing_id = suggest_for
	_taken = taken
	field.max_length = max_chars
	field.placeholder_text = "Type a name"
	field.text = CommandInput.clean_text(start_name, max_chars)
	count_label = UiKit.label("", 13.0, UiPal.SOFT)
	body.add_child(count_label)
	body.move_child(count_label, field.get_index() + 1)
	if suggest_for >= 0:
		suggest_button = UiKit.button("Suggest a name", UiButton.Look.NORMAL, &"star", 150.0, 56.0)
		suggest_button.pressed.connect(suggest)
		var row: Control = body.get_child(body.get_child_count() - 1) as Control
		row.add_child(suggest_button)
		row.move_child(suggest_button, 1)
	_on_text(field.text)


## The name as it will be sent.
func clean() -> String:
	return CommandInput.clean_text(field.text, max_chars)


func _on_text(text: String) -> void:
	super(text)
	if count_label != null:
		count_label.text = "%d of %d letters" % [field.text.length(), max_chars]


## Puts the next suggested name in the field. Returns it.
func suggest() -> String:
	for step: int in COASTER_NAMES.size():
		var pick: String = COASTER_NAMES[(_thing_id + _taps + step) % COASTER_NAMES.size()]
		if _taken.has(pick):
			continue
		_taps += step + 1
		field.text = pick
		field.caret_column = pick.length()
		_on_text(pick)
		return pick
	return ""


## A small pencil on a button, so the name can be seen to be tappable. It
## opens the same box as a tap on the title.
class Pencil:
	extends UiButton

	func _init() -> void:
		super("Rename", &"", 48.0, 48.0)
		look = UiButton.Look.QUIET
		icon_only = true
		fit_text = false
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		super._draw()
		var s: float = minf(size.x, size.y)
		var o: Vector2 = (size - Vector2(s, s)) * 0.5
		var w: float = s * 0.17
		# The body, a tip and the rubber.
		draw_line(o + Vector2(s * 0.34, s * 0.66), o + Vector2(s * 0.66, s * 0.34), UiPal.INK, w, true)
		draw_line(o + Vector2(s * 0.66, s * 0.34), o + Vector2(s * 0.74, s * 0.26), UiPal.CORAL, w, true)
		draw_colored_polygon(PackedVector2Array([o + Vector2(s * 0.24, s * 0.76), o + Vector2(s * 0.27, s * 0.58), o + Vector2(s * 0.42, s * 0.73)]), UiPal.ORANGE)


## Makes the title of an info panel, and a pencil beside it, open the box.
## make_command turns the new name into the command to send. coaster adds the
## Suggest button. Returns the pencil.
static func attach(panel: UiInfoPanel, make_command: Callable, max_length: int, coaster: bool = false) -> Pencil:
	if panel == null or panel.park == null or panel.title_label == null:
		return null
	var open: Callable = func() -> void: _open(panel, make_command, max_length, coaster)
	panel.title_label.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.title_label.tooltip_text = "Tap to rename"
	panel.title_label.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			open.call())
	var pencil: Pencil = Pencil.new()
	pencil.pressed.connect(open)
	var bar: Node = panel.title_label.get_parent().get_parent()
	bar.add_child(pencil)
	bar.move_child(pencil, panel.title_label.get_parent().get_index() + 1)
	return pencil


static func _open(panel: UiInfoPanel, make_command: Callable, max_length: int, coaster: bool) -> void:
	var taken: PackedStringArray = PackedStringArray()
	for id: int in panel.park.rides.ids:
		var other: Ride = panel.park.rides.ride(id)
		if other != null and id != panel.object_id:
			taken.append(other.name)
	var sheet: UiRenameSheet = UiRenameSheet.new("Rename", panel.title_label.text, max_length, panel.object_id if coaster else -1, taken)
	sheet.chosen.connect(func(text: String) -> void:
		var outcome: CommandResult = panel.park.execute(make_command.call(text))
		if not outcome.ok:
			sheet.show_problem(UiText.result(panel.park, outcome))
			return
		sheet._close_now()
		panel.say("Renamed to %s." % text, true)
		panel.refresh())
	panel.layer_requested.emit(sheet)
