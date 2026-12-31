# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiLiveBox
extends VBoxContainer
## A column of cards that shows one part of the park and keeps itself current.
## A subclass says what it is made of in signature() and builds it in build().
## The column is rebuilt only when the signature changes, and never while a
## button on it is held, so a tap or a scroll is never cut short.

## A line for the message strip.
signal said(text: String)
## A question the owner screen should show on top.
signal confirm_requested(card: Control)

## Words for the error codes the loan, research and marketing commands give.
const WORDS: Dictionary[String, String] = {
	"bad_value": "That is not allowed.",
	"money_off": "Money is switched off in this park.",
	"no_loans": "This park has no loans.",
	"loan_limit": "That is over what you may owe.",
	"over_loan": "You owe less than that.",
	"no_cash": "Not enough cash.",
	"research_complete": "Everything is researched.",
	"too_many": "You already run as many of these as allowed.",
	"no_entry_fee": "Set an entrance fee first.",
	"no_ride_prices": "Guests pay at the gate here, so ride vouchers do nothing.",
	"not_open": "That ride is not open.",
	"unknown_id": "Pick one first.",
	"not_sold": "No open stall sells that.",
}

var park: Park
var _sig: String = ""


func _init(shown_park: Park = null) -> void:
	park = shown_park
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", roundi(UiScale.dp(12.0)))


## What the column shows, as text. A change rebuilds the column.
func signature() -> String:
	return ""


## Fills the column.
func build() -> void:
	pass


func refresh(force: bool = false) -> void:
	if park == null:
		return
	var now: String = signature()
	if not force and now == _sig:
		return
	if not force and (_held(self) or UiScrollList.touched(self)):
		return
	_sig = now
	UiKit.clear(self)
	build()


## A new card in the column. Returns the box inside it.
func card_box(pad_dp: float = 10.0, border: Color = Color(0, 0, 0, 0)) -> VBoxContainer:
	var card: PanelContainer = UiKit.card(UiPal.PAPER, pad_dp, border)
	add_child(card)
	var box: VBoxContainer = UiKit.vbox(6.0)
	card.add_child(box)
	return box


static func words(code: String) -> String:
	return WORDS.get(code, code.replace("_", " ").capitalize() + ".")


static func _held(node: Node) -> bool:
	for child: Node in node.get_children():
		var button: UiButton = child as UiButton
		if button != null and button.is_held():
			return true
		if _held(child):
			return true
	return false
