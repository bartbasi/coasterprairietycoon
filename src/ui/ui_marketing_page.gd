# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiMarketingPage
extends UiLiveBox
## The Marketing page: the campaigns that are running, and a card to start one.
## The monthly cost shows before the Start button is tapped.

var _type: String = Marketing.TYPES[0]
var _months: int = 1
var _ride: int = 0
var _item: String = ""
var _total_label: Label


func signature() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%s|%d|%d|%s" % [_type, _months_cap(), _ride, _item])
	for c: Dictionary in park.marketing.list(park):
		parts.append("%d:%d" % [int(c["id"]), int(c["days_left"])])
	for id: int in _open_rides():
		parts.append("r%d" % id)
	parts.append(",".join(_items_sold()))
	parts.append(_problem())
	parts.append(str(Marketing.month_cost(park, _type)))
	return "|".join(parts)


func build() -> void:
	_total_label = null
	_months = clampi(_months, 1, _months_cap())
	var running: Array[Dictionary] = park.marketing.list(park)
	if not running.is_empty():
		var list: VBoxContainer = card_box()
		list.add_child(UiKit.label("Running now", 16.0, UiPal.INK, true))
		for c: Dictionary in running:
			_add_running(list, c)
	_add_starter()


func _add_running(list: VBoxContainer, c: Dictionary) -> void:
	list.add_child(UiKit.divider())
	var row: HBoxContainer = UiKit.hbox(8.0)
	var glyph: UiIconView = UiIconView.new(type_icon(str(c.get("type", ""))) if type_icon(str(c.get("type", ""))) != &"" else &"megaphone", 36.0)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	var words_box: VBoxContainer = UiKit.vbox(0.0)
	words_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words_box.add_child(UiKit.label(str(c["name"]), 15.0, UiPal.INK, true))
	var target: String = _target_name(c)
	if not target.is_empty():
		words_box.add_child(UiKit.label(target, 13.0, UiPal.SOFT))
	words_box.add_child(UiKit.label("%d days left. %s a month." % [int(c["days_left"]), UiKit.money_whole(int(c["cost"]))], 13.0, UiPal.SOFT))
	row.add_child(words_box)
	var stop: UiButton = UiKit.button("Stop", UiButton.Look.DANGER, &"", 80.0, 48.0)
	stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var id: int = int(c["id"])
	stop.pressed.connect(func() -> void:
		var card: UiConfirm = UiConfirm.new("Stop this campaign?", "It ends now. Nothing is paid back.", "Stop it", "Keep it", true)
		card.accepted.connect(_stop.bind(id))
		confirm_requested.emit(card))
	row.add_child(stop)
	list.add_child(row)


func _add_starter() -> void:
	var box: VBoxContainer = card_box()
	box.add_child(UiKit.label("Start a campaign", 16.0, UiPal.INK, true))
	box.add_child(_chips(Array(Marketing.TYPES), _type, _pick_type, Marketing.type_name))
	box.add_child(UiKit.label(_blurb(_type), 13.0, UiPal.SOFT))
	if _type == "ride_ads" or _type == "free_ride":
		box.add_child(UiKit.label("Which ride", 14.0, UiPal.INK, true))
		var rides: Array = []
		for id: int in _open_rides():
			rides.append(str(id))
		if rides.is_empty():
			box.add_child(UiKit.label("No ride is open yet.", 13.0, UiPal.SOFT))
		else:
			box.add_child(_chips(rides, str(_ride), _pick_ride, _ride_name))
	elif _type == "food_vouchers":
		box.add_child(UiKit.label("Which food or drink", 14.0, UiPal.INK, true))
		var items: Array = Array(_items_sold())
		if items.is_empty():
			box.add_child(UiKit.label("No food or drink stall is open yet.", 13.0, UiPal.SOFT))
		else:
			box.add_child(_chips(items, _item, _pick_item, _item_name))
	var length: HBoxContainer = UiKit.hbox(8.0)
	var length_label: Label = UiKit.label("Months", 14.0, UiPal.INK, true, false)
	length_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	length_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	length.add_child(length_label)
	var stepper: UiStepper = UiStepper.new()
	stepper.setup(1, _months_cap(), 1, _months, func(v: int) -> String: return str(v))
	stepper.changed.connect(func(v: int) -> void:
		_months = v
		_update_total())
	length.add_child(stepper)
	box.add_child(length)
	_total_label = UiKit.label("", 13.0, UiPal.SOFT)
	box.add_child(_total_label)
	_update_total()
	var start: UiButton = UiKit.primary("Start")
	var problem: String = _problem()
	if not problem.is_empty():
		start.disabled = true
		start.reason = problem
		# Already running as many as allowed, and a ride or food still to pick,
		# are not mistakes: they get a calm line. Cash and the like stay red.
		var calm: bool = _problem_code() == "too_many" or problem.begins_with("Pick a")
		box.add_child(UiKit.label(problem, 13.0, UiPal.SOFT if calm else UiPal.RED, not calm))
	start.pressed.connect(_start)
	box.add_child(start)


## The cost is shown before the tap: the monthly charge, taken now and at each
## month end, and what the whole run adds up to.
func _update_total() -> void:
	if _total_label == null:
		return
	var cost: int = Marketing.month_cost(park, _type)
	if park.finance.enabled:
		_total_label.text = "Costs %s a month, charged now and at each month end. %d %s: %s." % [
			UiKit.money_whole(cost), _months, "month" if _months == 1 else "months", UiKit.money_whole(cost * _months)]
	else:
		_total_label.text = "Free here, because money is switched off."


## A row of choices that wrap. Each is a button; the chosen one is marked.
func _chips(values: Array, chosen: String, picked: Callable, namer: Callable) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v: Variant in values:
		var key: String = str(v)
		var chip: UiButton = UiKit.button(str(namer.call(key)), UiButton.Look.CHIP, type_icon(key), 72.0, 48.0)
		chip.active = key == chosen
		chip.inline = type_icon(key) != &""
		chip.pressed.connect(picked.bind(key))
		flow.add_child(chip)
	return flow


## The icon of a campaign type. Other choices (a ride, a food) have none.
static func type_icon(key: String) -> StringName:
	match key:
		"park_ads":
			return &"megaphone"
		"ride_ads":
			return &"ride"
		"free_entry":
			return &"guests"
		"free_ride":
			return &"carousel"
		"food_vouchers":
			return &"burger"
	return &""


func _pick_type(type: String) -> void:
	_type = type
	_ride = 0
	_item = ""
	refresh(true)


func _pick_ride(id_text: String) -> void:
	_ride = int(id_text)
	refresh(true)


func _pick_item(item: String) -> void:
	_item = item
	refresh(true)


func _start() -> void:
	var outcome: CommandResult = park.execute(ParkArea.start_campaign(_type, _months, _ride, _item))
	if outcome.ok:
		said.emit("%s started." % Marketing.type_name(_type))
	else:
		said.emit(words(outcome.error))
	refresh(true)


func _stop(id: int) -> void:
	var outcome: CommandResult = park.execute(ParkArea.stop_campaign(id))
	said.emit("The campaign ended." if outcome.ok else words(outcome.error))
	refresh(true)


## "" when Start would work, else the reason in plain words.
func _problem() -> String:
	if (_type == "ride_ads" or _type == "free_ride") and _ride <= 0:
		return "Pick a ride first."
	if _type == "food_vouchers" and _item.is_empty():
		return "Pick a food or drink first."
	var code: String = _problem_code()
	if code == "too_many":
		return running_note()
	return words(code) if not code.is_empty() else ""


## The simulation's own code for why Start would not work, or "".
func _problem_code() -> String:
	var data: Dictionary = {}
	return park.marketing.check_start(park, _type, _months, _ride, _item, data)


## Said when the chosen kind is already running as often as allowed: what is
## running and for how long, and a kind that can start now, if there is one.
func running_note() -> String:
	var text: String = ""
	for c: Dictionary in park.marketing.list(park):
		if str(c["type"]) == _type:
			text = "%s is running. %d days left." % [Marketing.type_name(_type), int(c["days_left"])]
			break
	if text.is_empty():
		text = "%s is running." % Marketing.type_name(_type)
	for t: String in Marketing.TYPES:
		if t != _type and _can_start(t):
			return "%s You can start %s now." % [text, Marketing.type_name(t)]
	return text


## True when a campaign of this kind could start for one month right now, with
## the first ride or food that fits.
func _can_start(type: String) -> bool:
	var ride: int = 0
	var item: String = ""
	if type == "ride_ads" or type == "free_ride":
		var open: Array[int] = _open_rides()
		if open.is_empty():
			return false
		ride = open[0]
	elif type == "food_vouchers":
		var sold: PackedStringArray = _items_sold()
		if sold.is_empty():
			return false
		item = sold[0]
	var data: Dictionary = {}
	return park.marketing.check_start(park, type, 1, ride, item, data).is_empty()


func _months_cap() -> int:
	return Marketing.MAX_MONTHS[maxi(0, Marketing.TYPES.find(_type))]


func _open_rides() -> Array[int]:
	var out: Array[int] = []
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN:
			out.append(id)
	return out


## Def ids of food and drink stalls that are open, once each, in a fixed order.
func _items_sold() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s != null and s.open and s.def != null and (s.def.kind == "food" or s.def.kind == "drink") and not out.has(s.def.id):
			out.append(s.def.id)
	return out


func _ride_name(id_text: String) -> String:
	var r: Ride = park.rides.ride(int(id_text))
	return r.name if r != null else "Ride"


func _item_name(item: String) -> String:
	var def: StallDef = park.defs.stall(item)
	return def.name if def != null else item


func _target_name(c: Dictionary) -> String:
	if int(c["ride"]) > 0:
		return "For %s" % _ride_name(str(int(c["ride"])))
	if not str(c["item"]).is_empty():
		return "For %s" % _item_name(str(c["item"]))
	return ""


static func _blurb(type: String) -> String:
	match type:
		"park_ads":
			return "More guests come to the park."
		"ride_ads":
			return "Guests who arrive hear about one ride."
		"free_entry":
			return "Some arriving guests get in free."
		"free_ride":
			return "Some arriving guests get a free go on one ride."
		"food_vouchers":
			return "Some arriving guests get a free bite or drink."
	return ""
