# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiStallPanel
extends UiInfoPanel
## The stall panel (UX 8.3): open or closed, price, sales and income.

var _stall: Stall
var _state: Label
var _toggle: UiButton
var _price: UiStepper
var _hint: Label
var _suggest: UiButton
var _price_box: VBoxContainer
var _queue: Label
var _sold: Label
var _last: Label
var _income: Label
var _cost: Label
var _profit: Label
## A photo booth only: the ride it takes pictures of.
var _photo_box: VBoxContainer
var _photo_ride: Label
var _photo_note: Label
var _photo_open: UiButton


func _init(stall_id: int = 0, shown_park: Park = null, tool_host: ToolHost = null) -> void:
	super("stall", stall_id, shown_park, tool_host, &"stall")
	_stall = park.stalls.stall(stall_id) if park != null else null
	if _stall == null:
		return
	var page: VBoxContainer = add_tab("Stall")
	if UiEditorStartTab.wanted(park):
		UiEditorStartTab.build_stall(self, add_tab("Start"), stall_id)
	_state = UiKit.heading("")
	page.add_child(_state)
	page.add_child(UiKit.label(_stall.def.blurb, 13.0, UiPal.SOFT))
	_toggle = UiKit.primary("Close")
	_toggle.pressed.connect(func() -> void:
		run(RideArea.stall_open(object_id, not _stall.open))
		refresh())
	page.add_child(_toggle)
	_price_box = UiKit.vbox(4.0)
	_price_box.add_child(UiKit.label("Price of %s" % _stall.def.item_name if not _stall.def.item_name.is_empty() else "Price", 14.0, UiPal.SOFT))
	# The Suggest button drops under the stepper when the panel is narrow.
	var row: HFlowContainer = HFlowContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	_price = UiStepper.new()
	_price.setup(0, RideArea.RESTROOM_FEE_MAX if _stall.def.kind == "restroom" else RideArea.RIDE_PRICE_MAX, 10, _stall.price, UiKit.price)
	_price.changed.connect(func(cents: int) -> void:
		run(RideArea.stall_price(object_id, cents))
		refresh())
	row.add_child(_price)
	_suggest = UiKit.button("Suggest", UiButton.Look.NORMAL, &"", 96.0, 48.0)
	_suggest.pressed.connect(func() -> void:
		run(RideArea.stall_price(object_id, park.stalls.suggested_price(park, _stall)))
		refresh())
	row.add_child(_suggest)
	_price_box.add_child(row)
	_hint = UiKit.label("", 13.0, UiPal.SOFT)
	_price_box.add_child(_hint)
	page.add_child(_price_box)
	if _stall.def.service_kind() == "photo":
		_photo_box = UiKit.vbox(4.0)
		_photo_box.add_child(UiKit.divider())
		_photo_ride = value_row(_photo_box, "Linked ride")
		_photo_note = UiKit.label("", 13.0, UiPal.SOFT)
		_photo_box.add_child(_photo_note)
		_photo_open = UiKit.button("Show the ride", UiButton.Look.NORMAL, &"coaster", 120.0, 48.0)
		_photo_open.inline = true
		_photo_open.pressed.connect(func() -> void:
			var ride_id: int = park.services.photo_ride(object_id)
			if ride_id != 0:
				request.emit("ride", ride_id))
		_photo_box.add_child(_photo_open)
		page.add_child(_photo_box)
	page.add_child(UiKit.divider())
	_queue = value_row(page, "Waiting")
	_sold = value_row(page, "Sold this month")
	_last = value_row(page, "Sold last month")
	_income = value_row(page, "Income this month")
	_cost = value_row(page, "Running cost this month")
	_profit = value_row(page, "Profit this month")
	var demolish: UiButton = UiKit.button("Demolish", UiButton.Look.DANGER, &"trash", 120.0, 48.0)
	demolish.pressed.connect(func() -> void:
		var card: UiConfirm = UiConfirm.new("Demolish %s?" % _stall.name, "You get part of the cost back.", "Demolish", "Cancel", true)
		card.accepted.connect(func() -> void:
			if run(RideArea.stall_demolish(object_id)):
				close_requested.emit())
		layer_requested.emit(card))
	page.add_child(demolish)
	UiStallMenu.attach(self)
	UiLookPage.attach(self, "stall")
	refresh()


## Which ride the booth takes pictures of. The park links it by itself: a ride
## with an on-ride photo piece takes the nearest free booth within 5 tiles of
## its exit. There is no command to link one by hand.
func _show_photo() -> void:
	var ride: Ride = park.rides.ride(park.services.photo_ride(object_id))
	_photo_ride.text = ride.name if ride != null else "None"
	_photo_open.visible = ride != null
	_photo_note.text = photo_note(ride != null)


static func photo_note(linked: bool) -> String:
	if linked:
		return "Guests who get off this ride can buy a photo here."
	return "Not linked yet. Add a Photo piece from Extras on a coaster, and put this booth within 5 tiles of its exit."


func gone() -> bool:
	return park == null or park.stalls.stall(object_id) == null


func position_in_world() -> Vector3:
	if _stall == null:
		return Vector3.ZERO
	return Vector3((_stall.tile.x + 0.5) * World.TILE, float(_stall.base_z), (_stall.tile.y + 0.5) * World.TILE)


func refresh() -> void:
	if _stall == null or gone():
		return
	var s: Stall = _stall
	title_label.text = s.name
	_state.text = "Open" if s.open else "Closed"
	_toggle.label = "Close stall" if s.open else "Open stall"
	_toggle.look = UiButton.Look.NORMAL if s.open else UiButton.Look.PRIMARY
	_toggle.disabled = false
	var fee: bool = s.def.kind == "restroom"
	_price_box.visible = fee or s.def.base_price > 0
	_price.set_value(s.price)
	_suggest.label = "Suggest %s" % UiKit.price(park.stalls.suggested_price(park, s))
	_hint.text = UiRidePanel.price_words(park.stalls.suggested_price(park, s), park.stalls.fair_price(park, s))
	if _photo_box != null:
		_show_photo()
	_queue.text = str(s.queue.size())
	_sold.text = UiKit.number(s.sold_this_month)
	_last.text = UiKit.number(s.sold_last_month)
	var income: int = 0
	for category: String in ["L12", "L13", "L14", "L15"]:
		income += park.finance.source_total(category, s.id, 0)
	var cost: int = park.finance.source_total("L26", s.id, 0) + park.finance.source_total("L27", s.id, 0)
	_income.text = UiKit.money(income)
	_cost.text = UiKit.money(-cost)
	_profit.text = UiKit.money(income + cost)
