# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRideExtras
extends VBoxContainer
## Extras for a ride (FEATURES F4 and F27): a card for each one this ride takes
## (RideStore.extras_for: a flat ride's from its definition, a coaster's three
## of its own), with the price, one line on what it does, and a button to fit it. A
## fitted extra says "Fitted". A ride takes three at most, each bought once,
## and none comes off again. It shows once the ride has been open a full month
## (UiFeatureGate). The park's own check says why a button is off.

## One line on what each extra does, by RideStore.EXTRA_IDS.
const WORDS: Dictionary[String, String] = {
	"lights": "Bulbs that chase at night. A little more fun, and 10 percent more appeal after dark.",
	"effects": "A short burst of steam, bells, sparkles or bubbles each ride. A little more fun.",
	"seats": "Thicker seats. Guests feel less queasy and the ride is a bit gentler.",
	"splash": "Water jets along the ride. A little more fun, and the warm day lift starts at 22 degrees.",
	"track_lights": "Lights along the whole track. A little more fun, and more appeal after dark. The price follows the length of the track.",
	"station_front": "A themed front for the station. It adds scenery value around the station.",
	"photo_plus": "A better ride camera. More guests buy their photo.",
}
## Said on the better camera's row when it is fitted but does nothing yet.
const PHOTO_NOTE: String = "Waits for a photo piece on the track."
const INTRO: String = "Up to three, each bought once. Each one adds $5 a month to the running cost. An extra cannot be taken off."

## One row for each extra: {"id", "button", "state"}.
var rows: Array[Dictionary] = []
var _panel: UiInfoPanel
var _ride: Ride
var _wait: float = 0.0


## Adds the block to a page when the ride can take extras and they show yet.
static func add_to(page: VBoxContainer, panel: UiInfoPanel, ride: Ride) -> UiRideExtras:
	if page == null or panel == null or ride == null or panel.park == null:
		return null
	var block: UiRideExtras = UiRideExtras.new(panel, ride)
	if block.rows.is_empty():
		block.free()
		return null
	page.add_child(block)
	return block


func _init(panel: UiInfoPanel = null, ride: Ride = null) -> void:
	_panel = panel
	_ride = ride
	add_theme_constant_override(&"separation", roundi(UiScale.dp(6.0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if panel == null or ride == null or panel.park == null or ride.def == null:
		return
	var allowed: int = RideStore.extras_for(ride)
	var gate: String = "coaster_extras" if ride.is_tracked() else "extras"
	if allowed == 0 or not UiFeatureGate.shows(panel.park, gate, ride):
		return
	add_child(UiKit.label("Extras", 14.0, UiPal.SOFT))
	add_child(UiKit.label(INTRO, 13.0, UiPal.SOFT))
	for i: int in RideStore.EXTRA_IDS.size():
		var id: String = RideStore.EXTRA_IDS[i]
		if allowed & RideStore.extra_bit(id) == 0:
			continue
		rows.append(_card(id, RideStore.EXTRA_NAMES[i]))
	set_process(true)
	refresh()


func _card(id: String, title_text: String) -> Dictionary:
	var holder: PanelContainer = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 14.0, false)
	var column: VBoxContainer = UiKit.vbox(4.0)
	column.add_child(UiKit.label(title_text, 15.0, UiPal.INK, true))
	column.add_child(UiKit.label(WORDS[id], 13.0, UiPal.SOFT))
	var button: UiButton = UiKit.button("", UiButton.Look.PRIMARY, &"", 160.0, 48.0)
	button.fit_text = false
	button.pressed.connect(fit.bind(id))
	column.add_child(button)
	# The better camera needs a photo piece on the track. Without one it does nothing.
	var note: Label = null
	if id == "photo_plus":
		note = UiKit.label(PHOTO_NOTE, 13.0, UiPal.INK, true)
		note.name = &"PhotoNote"
		note.visible = false
		column.add_child(note)
	holder.add_child(column)
	add_child(holder)
	return {"id": id, "button": button, "note": note}


## Sets the words of a button that fills its row, wrapping them to as many
## lines as the text size needs. Only touches the button when the words change.
static func set_wrapped(button: UiButton, text: String) -> void:
	if button.label == text:
		return
	button.label = text
	UiKit.fit_wrapped(button, UiScale.dp(250.0))


## Fits an extra. The panel says in words when the ride refuses.
func fit(id: String) -> void:
	if _panel == null or _ride == null:
		return
	_panel.run(RideArea.ride_extra(_ride.id, id))
	refresh()


## What the button says and whether it is on, from the ride as it is now.
func refresh() -> void:
	if _panel == null or _ride == null or _panel.park == null:
		return
	var park: Park = _panel.park
	for row: Dictionary in rows:
		var id: String = str(row["id"])
		var button: UiButton = row["button"]
		var note: Label = row.get("note")
		if note != null:
			note.visible = RideStore.has_extra(_ride, id) and not RideStore.has_photo_piece(_ride)
		if RideStore.has_extra(_ride, id):
			set_wrapped(button, "Fitted")
			button.look = UiButton.Look.NORMAL
			button.tick = true
			button.active = true
			button.disabled = false
			button.reason = ""
			continue
		button.active = false
		button.look = UiButton.Look.PRIMARY
		var cost: int = RideStore.extra_price_for(_ride, id)
		set_wrapped(button, "Fit it for %s" % UiKit.money_whole(cost))
		var check: CommandResult = park.check(RideArea.ride_extra(_ride.id, id))
		button.disabled = not check.ok
		button.reason = UiText.result(park, check) if not check.ok else ""


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		refresh()
