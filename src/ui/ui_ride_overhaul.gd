# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiRideOverhaul
extends VBoxContainer
## The overhaul of an old ride (FEATURES F5), on the Upkeep page. It shows once
## the ride is 24 months old, and while one is under way. The button asks
## first, because the ride closes at once and earns nothing for three days.
## The park's own check says why the button is off.

## How many game days an overhaul takes.
const DAYS: int = RideStore.OVERHAUL_TICKS / SimClock.TICKS_PER_DAY

var button: UiButton
var note: Label
var _panel: UiInfoPanel
var _ride: Ride
var _wait: float = 0.0


## Adds the block to the end of a page. Returns null when it does not show yet.
static func add_to(page: VBoxContainer, panel: UiInfoPanel, ride: Ride) -> UiRideOverhaul:
	if page == null or panel == null or ride == null or panel.park == null:
		return null
	var block: UiRideOverhaul = UiRideOverhaul.new(panel, ride)
	if block.button == null:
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
	if ride.overhaul_until <= 0 and not UiFeatureGate.shows(panel.park, "overhaul", ride):
		return
	add_child(UiKit.divider())
	add_child(UiKit.label("Overhaul", 14.0, UiPal.SOFT))
	note = UiKit.label("", 13.0, UiPal.SOFT)
	add_child(note)
	button = UiKit.button("", UiButton.Look.NORMAL, &"", 160.0, 48.0)
	button.fit_text = false
	button.pressed.connect(ask)
	add_child(button)
	set_process(true)
	refresh()


## Asks, then sends the overhaul.
func ask() -> void:
	if _panel == null or _ride == null or _panel.park == null:
		return
	var price: int = RideStore.overhaul_price(_ride)
	var card: UiConfirm = UiConfirm.new("Overhaul %s?" % _ride.name, "It costs %s. The ride closes now and earns nothing for %d days. Then it comes back like a ride 3 months old, and stays closed until you open it." % [UiKit.money_whole(price), DAYS], "Overhaul", "Not now")
	card.accepted.connect(send)
	_panel.layer_requested.emit(card)


## Sends the command. The panel says in words when the ride refuses.
func send() -> void:
	if _panel == null or _ride == null:
		return
	_panel.run(RideArea.ride_overhaul(_ride.id))
	refresh()


func refresh() -> void:
	if button == null or _panel == null or _ride == null or _panel.park == null:
		return
	var park: Park = _panel.park
	if _ride.overhaul_until > 0:
		var left: int = maxi(0, _ride.overhaul_until - park.clock.tick)
		var days: int = (left + SimClock.TICKS_PER_DAY - 1) / SimClock.TICKS_PER_DAY
		note.text = "Under overhaul. Back in %d %s." % [days, "day" if days == 1 else "days"]
		UiRideExtras.set_wrapped(button, "Under overhaul")
		button.disabled = true
		button.reason = "The ride is being overhauled. Wait until it is done."
		return
	note.text = "Full condition again, and it counts as 3 months old. Comes back in %d days." % DAYS
	UiRideExtras.set_wrapped(button, "Overhaul for %s" % UiKit.money_whole(RideStore.overhaul_price(_ride)))
	var check: CommandResult = park.check(RideArea.ride_overhaul(_ride.id))
	button.disabled = not check.ok
	button.reason = UiText.result(park, check) if not check.ok else ""


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		refresh()
