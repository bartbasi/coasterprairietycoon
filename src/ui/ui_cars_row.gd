# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCarsRow
extends VBoxContainer
## The "Cars" row on the Look page of a coaster that lists two or more train
## looks (RideArea.train_styles): a small picture and a short name for each,
## the chosen one marked by a tick. A tap sends ride_train_look, which is
## free and can be undone. The row follows the ride, so a look changed
## elsewhere (an undo) shows at once.

signal message(text: String, good: bool)

var park: Park
var ride_id: int = 0
var styles: PackedStringArray = PackedStringArray()
var cards: Dictionary[String, UiButton] = {}
var _shown: String = "?"
var _wait: float = 0.0


func _init(shown_park: Park = null, shown_ride: int = 0) -> void:
	park = shown_park
	ride_id = shown_ride
	add_theme_constant_override(&"separation", roundi(UiScale.dp(6.0)))
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null or ride.def == null or ride.track == null:
		return
	styles = RideArea.train_styles(ride.def)
	if styles.size() < 2:
		styles = PackedStringArray()
		return
	add_child(UiKit.label("Cars", 13.0, UiPal.SOFT))
	# The cards wrap, so a big text size shows every look without sideways scrolling.
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", roundi(UiScale.dp(8.0)))
	row.add_theme_constant_override("v_separation", roundi(UiScale.dp(8.0)))
	for id: String in styles:
		var card: VBoxContainer = UiKit.vbox(2.0)
		var picture: UiCarPicture = UiCarPicture.new()
		picture.custom_minimum_size = Vector2(UiScale.dp(84.0), UiScale.dp(44.0))
		picture.show_look(ride.def, id)
		card.add_child(picture)
		var button: UiButton = UiKit.button(UiCarNames.name_of(id), UiButton.Look.CHIP, &"", 84.0, 48.0)
		button.pressed.connect(choose.bind(id))
		card.add_child(button)
		cards[id] = button
		row.add_child(card)
	add_child(row)
	show_choice()
	set_process(true)


## False when the ride offers no choice and the row is empty.
func shown() -> bool:
	return not styles.is_empty()


## The look the ride has now: its choice, or the first of the list.
func current() -> String:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null or ride.train_look.is_empty() or not styles.has(ride.train_look):
		return styles[0] if not styles.is_empty() else ""
	return ride.train_look


## Sends the choice. A refusal is said in plain words.
func choose(id: String) -> void:
	if park == null or not styles.has(id) or id == current():
		return
	var outcome: CommandResult = park.execute(RideArea.ride_train_look(ride_id, id))
	if not outcome.ok:
		message.emit(UiText.result(park, outcome), false)
		return
	message.emit("The cars are now %s." % UiCarNames.name_of(id).to_lower(), true)
	show_choice()


## Marks the chosen card. Cheap: it only redraws when the choice changed.
func show_choice() -> void:
	var now: String = current()
	if now == _shown:
		return
	_shown = now
	for id: String in cards:
		cards[id].active = id == now
		cards[id].tick = id == now


func _process(delta: float) -> void:
	if styles.is_empty() or not is_visible_in_tree():
		return
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		show_choice()
