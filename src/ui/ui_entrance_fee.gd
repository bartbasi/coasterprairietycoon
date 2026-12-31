# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEntranceFee
extends RefCounted
## The entrance fee of a park that charges at the gate: the words that say so on
## the pages where a player looks for a ride price, and the part of the park card
## that sets the fee (a stepper, Suggest, and the fair value, like a ride's price).

## The id the park saves once it has told the gate news (Park.HINTS).
const HINT_ID: String = "gate_fee"


## True where guests pay at the gate and nowhere else on the park: rides are free.
static func gate_only(park: Park) -> bool:
	return park != null and park.finance.admission == "entrance"


## True where guests pay at the gate and on the rides.
static func gate_and_rides(park: Park) -> bool:
	return park != null and park.finance.admission == "both"


## What the ride page says in place of a price, in a gate only park.
static func rides_free_words(park: Park) -> String:
	return "Rides are free here. Guests pay once at the gate: %s." % UiKit.price(park.finance.entrance_fee)


## The short line under a ride's price in a park that charges both.
static func also_words(park: Park) -> String:
	return "Guests also pay %s at the gate." % UiKit.price(park.finance.entrance_fee)


## The one news line the first time a park with a gate fee opens.
static func news_words(park: Park) -> String:
	if gate_only(park):
		return "Rides are free. Tap to set the gate price."
	return "Guests pay at the gate too. Tap to set it."


## True when the news is due: a park that charges at the gate and has not told it.
static func news_due(park: Park) -> bool:
	if park == null or not park.finance.enabled or park.finance.admission == "rides":
		return false
	return not park.hints_told.has(HINT_ID)


## "Entrance fee", the stepper, Suggest, and the fair value, on a card body.
static func add_to(body: VBoxContainer, park: Park) -> void:
	body.add_child(UiKit.label("Entrance fee", 14.0, UiPal.SOFT))
	var row: HFlowContainer = HFlowContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	var fee: UiStepper = UiStepper.new()
	fee.name = &"FeeStepper"
	fee.setup(0, ParkArea.FEE_MAX, ParkArea.FEE_STEP, park.finance.entrance_fee, UiKit.price)
	row.add_child(fee)
	var suggest: UiButton = UiKit.button("Suggest %s" % UiKit.price(ParkArea.suggested_fee(park)), UiButton.Look.NORMAL, &"", 96.0, 48.0)
	suggest.name = &"FeeSuggest"
	row.add_child(suggest)
	body.add_child(row)
	var hint: Label = UiKit.label(hint_words(park), 13.0, UiPal.SOFT)
	hint.name = &"FeeHint"
	body.add_child(hint)
	fee.changed.connect(func(cents: int) -> void:
		park.execute(ParkArea.entrance_fee(cents))
		suggest.label = "Suggest %s" % UiKit.price(ParkArea.suggested_fee(park))
		hint.text = hint_words(park))
	suggest.pressed.connect(func() -> void:
		var cents: int = ParkArea.suggested_fee(park)
		if park.execute(ParkArea.entrance_fee(cents)).ok:
			fee.set_value(cents)
		hint.text = hint_words(park))


## The fair value in words, as for a ride: "Guests like $8.00. Above $9.00 they may
## refuse."
static func hint_words(park: Park) -> String:
	return UiRidePanel.price_words(ParkArea.suggested_fee(park), park.rides.fair_entry(park))
